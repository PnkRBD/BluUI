local _, BUI = ...

local Reputation = BUI.ReputationManager
local ProgressText = Reputation.ProgressText
local COLORS = Reputation.COLORS
local Skin = BUI.Skinning
local Painter = BUI.Painter
local PanelText = BUI.Datatext.PanelText
local Scale = BUI.Pixel.Scale
local PoolGet, PoolHideFrom = BUI.Tools.PoolGet, BUI.Tools.PoolHideFrom

local WIDTH = 260
local PADDING = 12
local HEADER_HEIGHT = 44
local LINE_HEIGHT = 16
-- more than this and it scrolls
local MAX_LINES = 25

-- the square in front, bigger for the one you're on
local MARKS = {
	past = { size = 6, Color = function() return Painter.Color('positive') end },
	current = { size = 8, Color = function() return unpack(COLORS.paragon) end },
	future = { size = 4, Color = function() return Painter.Color('skinBorder') end },
}

local Journey = {}
Reputation.Journey = Journey

local window
local lines, lineCount = {}, 0
local currentLine = 0

local function When(rank, current)
	if rank == current then return 'current' end
	return rank < current and 'past' or 'future'
end

local function CloseOutside()
	if not window:IsMouseOver() then window:Hide() end
end

local function NewTitle(role)
	local text = window:CreateFontString(nil, 'OVERLAY')
	Skin.TipFont(text, role)
	text:SetJustifyH('LEFT')
	return text
end

local function BuildList()
	local area = CreateFrame('Frame', nil, window)
	area:SetPoint('TOPLEFT', Scale(PADDING), Scale(-HEADER_HEIGHT))
	area:SetPoint('BOTTOMRIGHT', Scale(-PADDING), Scale(PADDING))
	window.scroll, window.list = Skin.CreateScrollArea(area, LINE_HEIGHT, 0)
end

local function BuildWindow()
	window = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
	window:SetWidth(Scale(WIDTH))
	window:SetFrameStrata('TOOLTIP')
	window:SetClampedToScreen(true)
	window:Hide()
	Painter.Custom(window, Skin.PaintPanelBackdrop)
	window.title = NewTitle('title')
	window.title:SetPoint('TOPLEFT', Scale(PADDING), Scale(-PADDING))
	window.title:SetPoint('TOPRIGHT', Scale(-PADDING - 16), Scale(-PADDING))
	window.subtitle = NewTitle('label')
	window.subtitle:SetPoint('TOPLEFT', window.title, 'BOTTOMLEFT', 0, Scale(-2))
	window.subtitle:SetPoint('TOPRIGHT', window.title, 'BOTTOMRIGHT', 0, Scale(-2))

	BuildList()

	local close = BUI.BUILibClient.Controls.Icon(window, { preset = 'clear', size = Scale(16), onClick = Journey.Close })
	close:SetPoint('TOPRIGHT', Scale(-6), Scale(-6))
	window:SetScript('OnShow', function() BUI.Events:Register('GLOBAL_MOUSE_DOWN', 'RepManager.Journey', CloseOutside) end)
	window:SetScript('OnHide', function() BUI.Events:Unregister('GLOBAL_MOUSE_DOWN', 'RepManager.Journey') end)
end

local function NewLine()
	local line = CreateFrame('Frame', nil, window.list)
	line:SetHeight(Scale(LINE_HEIGHT))
	line.mark = line:CreateTexture(nil, 'ARTWORK')
	line.mark:SetPoint('LEFT', Scale(8), 0)
	line.value = PanelText(line, 10, 'skinLabel')
	line.value:SetPoint('RIGHT', Scale(-8), 0)
	line.label = PanelText(line, 11)
	line.label:SetPoint('LEFT', line.mark, 'RIGHT', Scale(8), 0)
	line.label:SetPoint('RIGHT', line.value, 'LEFT', Scale(-6), 0)
	line.label:SetJustifyH('LEFT')
	return line
end

local function AddLine(when, label, color, value)
	local top = -Scale(lineCount * LINE_HEIGHT)
	lineCount = lineCount + 1
	if when == 'current' then currentLine = lineCount end
	local line, mark = PoolGet(lines, lineCount, NewLine), MARKS[when]
	line:SetPoint('TOPLEFT', 0, top)
	line:SetPoint('TOPRIGHT', 0, top)
	line.mark:SetSize(Scale(mark.size), Scale(mark.size))
	line.mark:SetColorTexture(mark.Color())

	local red, green, blue, alpha = Painter.Color('skinLabel')
	if when == 'current' then red, green, blue, alpha = unpack(color) end
	line.label:SetTextColor(red, green, blue, when == 'future' and 0.6 or alpha)
	line.label:SetText(label)
	line.value:SetText(when == 'current' and value or '')
	line:Show()
end

local function AddParagon(paragon)
	AddLine('current', paragon.label, paragon.color, ProgressText(paragon.current, paragon.max))
end

local function AddRenown(factionID, renown)
	local level = renown.renownLevel
	local isMax = C_MajorFactions.HasMaximumRenown(factionID)
	local paragon = isMax and Reputation.Paragon(factionID)
	local value = isMax and 'Max' or ProgressText(renown.renownReputationEarned, renown.renownLevelThreshold)
	for rank = 1, math.max(#C_MajorFactions.GetRenownLevels(factionID), level) do
		-- with a paragon even the last level is behind you
		local when = paragon and rank == level and 'past' or When(rank, level)
		AddLine(when, RENOWN_LEVEL_LABEL:format(rank), COLORS.renown, value)
	end
	if paragon then AddParagon(paragon) end
end

local function AddFriendship(factionID, friend)
	local current, max = Reputation.FriendshipProgress(friend)
	local value = max > 0 and ProgressText(current, max) or 'Max'
	local ranks = C_GossipInfo.GetFriendshipReputationRanks(factionID)
	if ranks.maxLevel <= 0 then
		AddLine('current', friend.reaction, COLORS.friendship, value)
		return
	end
	-- only the rank you're on has a name
	for rank = 1, ranks.maxLevel do
		local label = rank == ranks.currentLevel and friend.reaction or 'Rank ' .. rank
		AddLine(When(rank, ranks.currentLevel), label, COLORS.friendship, value)
	end
end

local function AddStandings(faction)
	local start = faction.currentReactionThreshold
	local max = faction.nextReactionThreshold - start
	local value = faction.reaction == Reputation.EXALTED and 'Max'
	if max > 0 then value = ProgressText(faction.currentStanding - start, max) end
	for reaction = 1, Reputation.EXALTED do
		AddLine(When(reaction, faction.reaction), Reputation.StandingName(reaction), Reputation.StandingColor(reaction), value)
	end
	local paragon = Reputation.Paragon(faction.factionID)
	if paragon then AddParagon(paragon) end
end

-- a long one opens with your level in the middle
local function FitWindow()
	local shown = math.min(lineCount, MAX_LINES)
	window:SetHeight(Scale(HEADER_HEIGHT + shown * LINE_HEIGHT + PADDING))
	window.list:SetHeight(Scale(lineCount * LINE_HEIGHT))
	local above = math.clamp(currentLine - math.ceil(shown / 2), 0, lineCount - shown)
	window.scroll:SetVerticalScroll(Scale(above * LINE_HEIGHT))
end

local function PlaceAtCursor()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	window:ClearAllPoints()
	window:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', x / scale + 8, y / scale)
end

function Journey.Open(faction, standing)
	if not window then BuildWindow() end
	window.title:SetText(faction.name)
	window.subtitle:SetText((faction.isAccountWide and '|cff8cd9ffWarband|r  ' or '') .. standing.label)

	lineCount = 0
	local renown, friend = Reputation.Renown(faction.factionID), Reputation.Friendship(faction.factionID)
	if renown then
		AddRenown(faction.factionID, renown)
	elseif friend then
		AddFriendship(faction.factionID, friend)
	else
		AddStandings(faction)
	end
	PoolHideFrom(lines, lineCount + 1)
	FitWindow()
	PlaceAtCursor()
	window:Show()
end

function Journey.Close()
	if window then window:Hide() end
end
