local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Widget = BUILib.Widget
local Skin = BUI.Skinning
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local IsSecret = BUI.Tools.IsSecretValue
local sharedMedia = LibStub('LibSharedMedia-3.0')

local WINDOW_FONT = 'LIBRARY'
local FLAT_CARD = 'FLAT'
local FLAT_TEXTURE = 'Interface\\Buttons\\WHITE8X8'
local CHECK_ATLAS = 'ui-questtracker-tracker-check'
local WOWHEAD_URL = 'https://www.wowhead.com/%s=%d'
local BAR_LABEL_SIZE = 11
local BACKDROP_INSET = 1
local FONT_STEPS = { caption = -1, line = 0, title = 1, header = 2, timer = 8 }

local CARD = { left = 22, right = 10, top = 6, tint = { 0.18, 0.19, 0.21 } }
local HEADER = { title = 'Objectives', textInset = 11, buttonSize = 15, chevronSize = 10, countGap = 6, countAlpha = 0.7 }
local GLYPH = { size = 12, gap = 7 }
local QUEST_ICON = { size = 22, artSize = 32, offset = -10 }
local BAR = { height = 4, labelGap = 3, iconSize = 20, iconGap = 6 }

local MEDIA = BUI.C.MEDIA_PATH
local GLYPHS = {
	campaign = { texture = MEDIA .. 'tracker_campaign', color = { 0.96, 0.65, 0.14 } },
	recipe = { texture = MEDIA .. 'tracker_recipe', color = { 0.71, 0.55, 1 } },
}
local GLYPH_BY_TRACKER = { CampaignQuestObjectiveTracker = 'campaign', ProfessionsRecipeTracker = 'recipe' }

local QuestClass = Enum.QuestClassification
local CLASS_LABELS = {
	[QuestClass.Normal] = '|cffe8e8f0Standard|r',
	[QuestClass.Questline] = '|cff4fd0c0Questline|r',
	[QuestClass.Campaign] = '|cffffd140Campaign|r',
	[QuestClass.Calling] = '|cffffd140Calling|r',
	[QuestClass.Important] = '|cffff6060Important|r',
	[QuestClass.Legendary] = '|cffff9b33Legendary|r',
	[QuestClass.Meta] = '|cffc07fffMeta|r',
	[QuestClass.Recurring] = '|cff5fb0ffRecurring|r',
	[QuestClass.WorldQuest] = '|cff5fb0ffWorld Quest|r',
	[QuestClass.BonusObjective] = '|cff5fb0ffBonus Objective|r',
	[QuestClass.Threat] = '|cffff6060Threat|r',
}
local FREQUENCY_LABELS = {
	[Enum.QuestFrequency.Daily] = '|cff5fb0ffDaily|r',
	[Enum.QuestFrequency.Weekly] = '|cff5fb0ffWeekly|r',
}

local NORMAL_ICON = { shape = 'UI-QuestPoi-QuestNumber', turnIn = 'UI-QuestIcon-TurnIn-Normal' }
local CLASS_ICONS = {
	[QuestClass.Recurring] = { shape = 'UI-QuestPoiRecurring-QuestNumber', turnIn = 'UI-QuestPoiRecurring-QuestBangTurnIn' },
	[QuestClass.Important] = { shape = 'UI-QuestPoiImportant-QuestNumber', turnIn = 'UI-QuestPoiImportant-QuestBangTurnIn' },
	[QuestClass.Meta] = { shape = 'UI-QuestPoiWrapper-QuestNumber', turnIn = 'UI-QuestPoiWrapper-QuestBangTurnIn' },
	[QuestClass.Legendary] = { shape = 'UI-QuestPoiLegendary-QuestNumber', turnIn = 'UI-QuestPoiLegendary-QuestBangTurnIn' },
}

-- true when our list takes over what is in it
local TRACKERS = {
	ScenarioObjectiveTracker = false,
	UIWidgetObjectiveTracker = false,
	CampaignQuestObjectiveTracker = true,
	QuestObjectiveTracker = true,
	AdventureObjectiveTracker = true,
	AchievementObjectiveTracker = true,
	MonthlyActivitiesObjectiveTracker = true,
	ProfessionsRecipeTracker = true,
	BonusObjectiveTracker = true,
	WorldQuestObjectiveTracker = true,
	InitiativeTasksObjectiveTracker = true,
}

local QUEST_EVENTS = {
	'QUEST_LOG_UPDATE', 'QUEST_WATCH_LIST_CHANGED', 'QUEST_ACCEPTED', 'QUEST_REMOVED', 'QUEST_TURNED_IN', 'PLAYER_ENTERING_WORLD',
}

local MODIFIER_KEYS = {
	LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true, RMETA = true,
}

-- the compact list. QuestList.lua fills it in
local List = {}
Skin.TrackerList = List

local Tracker = { Glyphs = GLYPHS, QuestIconScale = QUEST_ICON.size / QUEST_ICON.artSize, DOCK_LIST_LEVEL = 60 }
Skin.Tracker = Tracker

local Dock = { awayOffset = 20000 }
local Placement = {}
local LineCounts = { lines = {}, aligned = {} }
local QuestItem = { positionKey = 'trackerquestitem', size = 40, sampleIcon = 'Interface/Icons/INV_Misc_QuestionMark' }
Tracker.QuestItem = QuestItem
local QuestInfo = {}
local Scenario = { headers = {} }

local fontStrings = {}
local fontGeneration = 1
local titleWraps, objectiveWraps = {}, {}
local dashes = {}
local checkIcons = {}
local hiddenTextures = {}
local ownParts = {}
local headerColors, headerRoles = {}, {}
local sectionCounts, sectionRules = {}, {}
local chevrons = {}
local blockGlyphs = {}
local questButtons = {}
local barBackdrops = {}
local thinBarHeights = {}
local styleKeys = {}
local readyByQuest = {}
local finishedByQuest = {}

local card, topStrip, cog
local isSkinned = false
local stashScale
local isFadedOut, isWritingAlpha = false, false
local menuQuestID, flashQuestID

local context = Skin.Define('objectivetracker', {
	name = 'Objective Tracker',
	description = 'A dark panel behind the tracker, flat bars and square quest items.',
	icon = 'Interface\\Icons\\INV_Misc_Book_07',
	page = 'objectivetracker',
})
local Enabled, Hook, Guard = context.Enabled, context.Hook, context.Guard
Tracker.Enabled = Enabled

local function Settings()
	return BUI.GetDB().skinning.objectivetrackerSettings
end
Tracker.Settings = Settings

local function IsOffScreen()
	return stashScale ~= nil or isFadedOut
end

local function IsFiniteNumber(value)
	return type(value) == 'number' and not IsSecret(value) and value == value and math.abs(value) ~= math.huge
end

local function EachTracker(callback)
	for name in pairs(TRACKERS) do callback(_G[name]) end
end

local function EachBlock(callback)
	EachTracker(function(tracker)
		for _, blocks in pairs(tracker.usedBlocks) do
			for _, block in pairs(blocks) do callback(block) end
		end
	end)
end

function Tracker.FontPath()
	local font = Settings().font
	if font == BUI.C.GLOBAL_OPTION then return BUI.GetGlobalFont() end
	if font == WINDOW_FONT then return BUI.WindowFont() or BUILib.Font end
	return BUI.FetchFont(font) or BUILib.Font
end

function Tracker.FontSize(role)
	return Settings().fontSize + FONT_STEPS[role]
end

function Tracker.FontFlags()
	return Settings().fontOutline and 'OUTLINE' or ''
end

local function ApplyFont(fontString, role)
	local entry = fontStrings[fontString]
	if not entry then
		local font, size, flags = fontString:GetFont()
		local shadowX, shadowY = fontString:GetShadowOffset()
		entry = { font = font, size = size, flags = flags, shadowX = shadowX, shadowY = shadowY }
		fontStrings[fontString] = entry
	elseif entry.role == role and entry.generation == fontGeneration then
		return
	end

	entry.role, entry.generation = role, fontGeneration
	Pixel.ApplyFont(fontString, Tracker.FontSize(role), Tracker.FontPath(), Tracker.FontFlags())
	fontString:SetShadowOffset(0, 0)
end

-- straight to the widget's own SetText, past whatever sits on top of it
local function SetRawText(fontString, text)
	getmetatable(fontString).__index.SetText(fontString, text)
end

local function RoleColor(role)
	local red, green, blue = Painter.Color(role)
	return { red, green, blue }
end

local function PickedColor(color, role)
	if color then return color[1], color[2], color[3], color[4] or 1 end
	return Painter.Color(role)
end

function Tracker.PanelColor(key, role)
	return PickedColor(Settings()[key], role)
end

local function CardTint(settings, isFlat)
	local tint = settings.cardTextureColor
	if not tint and isFlat then
		local red, green, blue = BUI.Premade.Look.DefaultBackground()
		return red, green, blue
	end
	tint = tint or CARD.tint
	return tint[1], tint[2], tint[3]
end

local function CardTexture(panel)
	if panel.cardTexture then return panel.cardTexture end

	local inset = Pixel.PixelSize(1)
	local texture = panel:CreateTexture(nil, 'BACKGROUND', nil, 1)
	texture:SetPoint('TOPLEFT', panel, 'TOPLEFT', inset, -inset)
	texture:SetPoint('BOTTOMRIGHT', panel, 'BOTTOMRIGHT', -inset, inset)
	panel.cardTexture = texture
	return texture
end

function Tracker.ApplyPanelStyle(panel)
	local settings = Settings()
	local opacity = settings.cardOpacity / 100
	local path = settings.cardTexture ~= FLAT_CARD and sharedMedia:Fetch('statusbar', settings.cardTexture, true)
	if path then
		local texture = CardTexture(panel)
		local red, green, blue = CardTint(settings, false)
		texture:SetTexture(path)
		texture:SetVertexColor(red, green, blue, opacity)
		texture:Show()
		opacity = 0
	elseif panel.cardTexture then
		panel.cardTexture:Hide()
	end

	local red, green, blue = CardTint(settings, true)
	panel:SetBackdropColor(red, green, blue, opacity)

	local borderRed, borderGreen, borderBlue, borderAlpha = Tracker.PanelColor('cardBorderColor', 'skinBorder')
	if settings.cardBorder == false then borderAlpha = 0 end
	panel:SetBackdropBorderColor(borderRed, borderGreen, borderBlue, borderAlpha)
end

local function ApplyCardStyle()
	if card then Tracker.ApplyPanelStyle(card) end
	List.Repaint()
end

local function PaintRules()
	for _, rule in pairs(sectionRules) do rule:SetColorTexture(Tracker.PanelColor('separatorColor', 'skinLine')) end
end

local function IsListChosen()
	return Enabled() and Settings().questList ~= false
end

function Tracker.Docked()
	return Dock.isActive == true
end

function Tracker.Card()
	return card
end

function Tracker.CardBounds()
	if not card or not card:IsShown() then return nil end
	return card:GetRight(), card:GetTop(), card:GetWidth()
end

function Dock.Hides(module)
	return Dock.isActive and TRACKERS[module:GetName()]
end

function Dock.ShownHeight(trackerFrame)
	local total, shownCount = 0, 0
	for _, module in ipairs(trackerFrame.modules) do
		local height = module:GetContentsHeight()
		if height > 0 and not Dock.Hides(module) then
			if shownCount > 0 then total = total + trackerFrame.moduleSpacing end
			total = total + height + module.bottomSpacing
			shownCount = shownCount + 1
		end
	end
	if shownCount == 0 then return Dock.isActive and trackerFrame.topModulePadding or 0 end
	return trackerFrame.topModulePadding + total + trackerFrame.bottomModulePadding
end

-- see-through they still catch the mouse, so off the screen they go
function Dock.PlaceModules()
	local offset = Dock.isActive and Dock.awayOffset or 0
	for name, isListed in pairs(TRACKERS) do
		if isListed then
			local module = _G[name]
			module.Header:SetPoint('TOPLEFT', offset, 0)
			module.ContentsFrame:SetPoint('LEFT', offset, 0)
			module.ContentsFrame:SetPoint('RIGHT', offset, 0)
		end
	end
end

-- the reward pop-up hangs off its quest, and that one is off the screen
function Dock.PlaceToast(manager, _, module, block)
	if not Dock.Hides(module) or not manager:HasRewardsToastForBlock(block) then return end
	for toast in manager.rewardsToastPool:EnumerateActive() do
		if toast.block == block then
			toast:ClearAllPoints()
			toast:SetPoint('TOPRIGHT', card, 'BOTTOMLEFT')
		end
	end
end

local function PlaceCard()
	if not card then return end

	local trackerFrame = ObjectiveTrackerFrame
	local top = Pixel.PixelSize(CARD.top)
	card:ClearAllPoints()
	card:SetPoint('TOPLEFT', trackerFrame, 'TOPLEFT', -Pixel.PixelSize(CARD.left), top)
	card:SetPoint('TOPRIGHT', trackerFrame, 'TOPRIGHT', Pixel.PixelSize(CARD.right), top)
	if trackerFrame:IsCollapsed() then
		card:SetPoint('BOTTOM', trackerFrame.Header, 'BOTTOM', 0, -top)
	else
		card:SetHeight(Dock.ShownHeight(trackerFrame) + top * 2)
	end
	if Dock.isActive then List.RefreshSoon() end
end

function Dock.Set(isActive)
	if isActive == Tracker.Docked() then return end

	Dock.isActive = isActive
	Dock.PlaceModules()
	PlaceCard()
	List.Dock()
end

function Skin.PlaceTrackerStrip()
	if cog then cog:SetShown(Enabled()) end
	if not topStrip then return end

	local isShown = Skin.IsSkinEnabled('questoverlay') and not Enabled()
	topStrip:SetShown(isShown)
	if not isShown then return end

	local offset = Pixel.PixelSize(CARD.top) + Pixel.PixelSize(1)
	topStrip:ClearAllPoints()
	topStrip:SetPoint('BOTTOMLEFT', ObjectiveTrackerFrame, 'TOPLEFT', -Pixel.PixelSize(CARD.left), offset)
	topStrip:SetPoint('BOTTOMRIGHT', ObjectiveTrackerFrame, 'TOPRIGHT', Pixel.PixelSize(CARD.right), offset)
	Tracker.ApplyPanelStyle(topStrip)
end

function Skin.AttachTrackerStrip(frame)
	topStrip = frame
	Pixel.SetTemplate(frame, 0, 0, 0, 0, 0, 0, 0, 0, 1)
	Skin.PlaceTrackerStrip()
	return Pixel.PixelSize(CARD.left) - Pixel.Scale(HEADER.textInset) - Pixel.PixelSize(1)
end

local function SyncCard()
	if card then card:SetShown(Enabled() and not IsOffScreen() and ObjectiveTrackerFrame:IsVisible()) end
end

-- the tracker and our list sit in the same saved spot
function Placement.Position()
	if not Enabled() then return nil end
	local settings = Settings()
	if IsListChosen() then settings.sharedSpot = true end
	return settings.sharedSpot and settings.listPosition or nil
end

-- only the part you see has to stay on the screen, Blizzard's frame can be as tall as all of it
function Placement.KeepOnScreen(position)
	local width, height = card:GetSize()
	local screenWidth, screenHeight = UIParent:GetSize()
	return math.clamp(position.x, math.min(width - screenWidth, 0), 0), math.clamp(position.y, math.min(height - screenHeight, 0), 0)
end

function Placement.MoveTo(position)
	local trackerFrame = ObjectiveTrackerFrame
	local parent = trackerFrame:GetParent()
	local parentRight, parentTop = parent:GetRight(), parent:GetTop()
	if not IsFiniteNumber(parentRight) or not IsFiniteNumber(parentTop) then return end

	local x, y = Placement.KeepOnScreen(position)
	local screenScale = UIParent:GetEffectiveScale()
	local parentScale = parent:GetEffectiveScale()
	local trackerScale = trackerFrame:GetEffectiveScale()
	local right = (UIParent:GetRight() + x - Pixel.PixelSize(CARD.right)) * screenScale
	local top = (UIParent:GetTop() + y - Pixel.PixelSize(CARD.top)) * screenScale
	trackerFrame:SetClampedToScreen(false)
	trackerFrame:ClearAllPointsBase()
	trackerFrame:SetPointBase('TOPRIGHT', parent, 'TOPRIGHT', (right - parentRight * parentScale) / trackerScale, (top - parentTop * parentScale) / trackerScale)
	Placement.isMoved = true
end

function Placement.Restore()
	local home = Placement.home
	if not home then return end

	local trackerFrame = ObjectiveTrackerFrame
	local scale = trackerFrame:GetScale()
	trackerFrame:SetClampedToScreen(true)
	trackerFrame:ClearAllPointsBase()
	trackerFrame:SetPointBase(home.point, home.relativeTo, home.relativePoint, home.x / scale, home.y / scale)
	Placement.isMoved = false
end

function Placement.Apply()
	local position = Placement.Position()
	-- logging in during a key gets here before there is a card
	if not card or stashScale or Placement.isEditing then return end
	if not position and not Placement.isMoved then return end
	if not ObjectiveTrackerFrame:CanChangeProtectedState() then
		return BUI.Events:AfterCombat(Placement.Apply, 'Skinning.TrackerPlacement')
	end

	if position then
		Placement.MoveTo(position)
	else
		Placement.Restore()
	end
end

-- where it sits right now, nil when there is nothing on screen to measure
function Placement.Measure()
	if not Enabled() or stashScale then return nil end
	local right, top, width = Tracker.CardBounds()
	if not right then return nil end
	return { x = right - UIParent:GetRight(), y = top - UIParent:GetTop(), width = width }
end

function Placement.SaveSpot()
	local spot = Placement.Measure()
	if not spot then return nil end

	local settings = Settings()
	settings.listPosition = settings.listPosition or { width = spot.width }
	settings.listPosition.x, settings.listPosition.y = spot.x, spot.y
	settings.sharedSpot = true
	return settings.listPosition
end

function Placement.Spot()
	return Placement.Position() or Placement.Measure()
end

function Placement.PlaceBoth()
	Placement.Apply()
	if IsListChosen() and List.panel then List.Place() end
end

function Placement.Nudge(axis, offset)
	local position = Placement.Position() or Placement.SaveSpot()
	position[axis] = offset
	Placement.PlaceBoth()
end

function Tracker.SetSpot(x, y)
	local position = Placement.Position() or Placement.SaveSpot()
	position.x, position.y = x, y
	Placement.PlaceBoth()
end

function Tracker.ForgetSpot()
	Settings().listPosition = nil
	Placement.PlaceBoth()
end
Tracker.Spot, Tracker.Place = Placement.Spot, Placement.PlaceBoth

function Placement.StopDrag(handle)
	handle:SetScript('OnUpdate', nil)
	-- pulled past the edge it stops there, so that's the spot to keep
	Placement.SaveSpot()
	if IsListChosen() and List.panel then List.Place() end
end

function Placement.DragStep(handle)
	local position = Placement.Position()
	if not position or not ObjectiveTrackerFrame:CanChangeProtectedState() then return Placement.StopDrag(handle) end

	local scale = UIParent:GetEffectiveScale()
	local cursorX, cursorY = GetCursorPosition()
	position.x = handle.startX + (cursorX - handle.cursorX) / scale
	position.y = handle.startY + (cursorY - handle.cursorY) / scale
	Placement.MoveTo(position)
end

function Placement.StartDrag(handle)
	if InCombatLockdown() then return end
	local position = Placement.Position() or Placement.SaveSpot()
	if not position then return end

	handle.cursorX, handle.cursorY = GetCursorPosition()
	handle.startX, handle.startY = position.x, position.y
	handle:SetScript('OnUpdate', Placement.DragStep)
end

function Placement.NewHandle(header)
	local handle = CreateFrame('Frame', nil, header)
	handle:SetAllPoints()
	handle:SetFrameLevel(header:GetFrameLevel())
	handle:EnableMouse(true)
	handle:RegisterForDrag('LeftButton')
	handle:SetScript('OnDragStart', Placement.StartDrag)
	handle:SetScript('OnDragStop', Placement.StopDrag)
end

function Placement.OnEditModeDrag(trackerFrame)
	if stashScale or not trackerFrame.isDragging then return end
	Placement.isEditing = true
	trackerFrame:SetClampedToScreen(false)
end

function Placement.OnEditModeDrop()
	if not Placement.isEditing then return end
	Placement.isEditing = false
	Placement.SaveSpot()
	Placement.Apply()
end

function Placement.OnEditModeReset()
	if stashScale then return end
	Settings().listPosition = nil
	Placement.Apply()
end

function Placement.OnBlizzardPoint(trackerFrame)
	local point, relativeTo, relativePoint, offsetX, offsetY = trackerFrame:GetPoint(1)
	if not IsFiniteNumber(offsetX) or not IsFiniteNumber(offsetY) then return end

	local scale = trackerFrame:GetScale()
	Placement.home = { point = point, relativeTo = relativeTo, relativePoint = relativePoint, x = offsetX * scale, y = offsetY * scale }
	Placement.isMoved = false
	Placement.Apply()
end

-- folding a quest header makes Blizzard lay the tracker out again without us touching the tracker
local RequestLayout = BUI.Dispatcher.New(function()
	for index = 1, C_QuestLog.GetNumQuestLogEntries() do
		local info = C_QuestLog.GetInfo(index)
		if info and info.isHeader and not info.isHidden then
			if info.isCollapsed then
				ExpandQuestHeader(index)
				CollapseQuestHeader(index)
			else
				CollapseQuestHeader(index)
				ExpandQuestHeader(index)
			end
			return
		end
	end
end)

local function SetTrackerAlpha(alpha)
	isWritingAlpha = true
	ObjectiveTrackerFrame:SetAlpha(alpha)
	isWritingAlpha = false
end

-- the tracker shrinks to nothing instead of hiding. text measured that small comes out wrong, so it grows back for each layout
local Stash = { scale = 0.01, isMeasuring = false }

function Stash.GrowForLayout()
	if not stashScale or not ObjectiveTrackerFrame:CanChangeProtectedState() then return end
	Stash.isMeasuring = true
	ObjectiveTrackerFrame:SetScaleBase(stashScale)
end

function Stash.ShrinkAfterLayout()
	if not Stash.isMeasuring then return end
	Stash.isMeasuring = false
	ObjectiveTrackerFrame:SetScaleBase(Stash.scale)
end

function Stash.Away()
	stashScale = ObjectiveTrackerFrame:GetScale()
	ObjectiveTrackerFrame:SetScaleBase(Stash.scale)
	SetTrackerAlpha(0)
end

function Stash.Back()
	ObjectiveTrackerFrame:SetScaleBase(stashScale)
	Placement.isMoved = true
	SetTrackerAlpha((isFadedOut or BUI.Visibility.InPetBattle()) and 0 or 1)
	stashScale = nil
	Widget.RefreshHairlines()
	Tracker.SkinSkippedBlocks()
	Scenario.FitStageText(ScenarioObjectiveTracker.StageBlock.Stage)
	RequestLayout()
end

function Stash.Set(isStashed)
	if isStashed == (stashScale ~= nil) then return end
	if isStashed then
		Stash.Away()
	else
		Stash.Back()
	end
	SyncCard()
end

function Tracker.Sync()
	if InCombatLockdown() then
		Skin.PlaceTrackerStrip()
		return BUI.Events:AfterCombat(Tracker.Sync, 'Skinning.TrackerHidden')
	end

	local isHidden = Settings().trackerHidden == true
	local isListUp = List.enabled and List.panel ~= nil
	local isDocked = card ~= nil and Enabled() and isListUp and not isHidden and C_Scenario.IsInScenario()
	Stash.Set(Enabled() and (isHidden or (isListUp and not isDocked)))
	Dock.Set(isDocked)
	Placement.Apply()
	Skin.PlaceTrackerStrip()
end

local function OnTrackerAlpha(_, alpha)
	if isWritingAlpha or IsSecret(alpha) then return end

	local isOut = alpha == 0
	if stashScale and not isOut then SetTrackerAlpha(0) end
	if isOut == isFadedOut then return end

	isFadedOut = isOut
	SyncCard()
	if not IsOffScreen() then Tracker.SkinSkippedBlocks() end
	List.SetFaded(isOut)
end

local function CreateCard(trackerFrame)
	card = CreateFrame('Frame', 'BUI_TrackerPanel', UIParent, 'BackdropTemplate')
	card:SetFrameStrata('LOW')
	card:SetFrameLevel(0)
	Pixel.SetTemplate(card, 0, 0, 0, 0, 0, 0, 0, 0, 1)
	card:Hide()
	-- it can grow past the bottom
	card:HookScript('OnSizeChanged', Placement.Apply)

	Hook(trackerFrame, 'SetCollapsed', PlaceCard)
	Hook(trackerFrame, 'SetAlpha', OnTrackerAlpha)
	Hook(trackerFrame, 'SetPoint', Placement.OnBlizzardPoint)
	Hook(trackerFrame, 'OnDragStart', Placement.OnEditModeDrag)
	Hook(trackerFrame, 'OnDragStop', Placement.OnEditModeDrop)
	Hook(trackerFrame, 'ResetToDefaultPosition', Placement.OnEditModeReset)
	Hook(trackerFrame.NineSlice, 'SetPoint', PlaceCard)
	Hook(trackerFrame.NineSlice, 'SetAlpha', function(border, alpha)
		if alpha ~= 0 then border:SetAlpha(0) end
	end)
	trackerFrame:HookScript('OnShow', SyncCard)
	trackerFrame:HookScript('OnHide', SyncCard)
	trackerFrame.Header:HookScript('OnShow', Guard(function(header)
		if Settings().showHeaderRow == false then header:Hide() end
	end))
end

local function Color(key)
	local color = Settings().colors[key]
	return color[1], color[2], color[3], 1
end

local BLIZZARD_STYLES = { title = 'Header', hover = 'HeaderHighlight', objective = 'Normal', completed = 'Complete', ready = 'Complete', timeLeft = 'TimeLeft' }

function Tracker.TextColor(key)
	if Settings().customColors ~= false then return Color(key) end
	local style = OBJECTIVE_TRACKER_COLOR[BLIZZARD_STYLES[key]]
	return style.r, style.g, style.b, 1
end

local function MapBlizzardStyles()
	local colors = OBJECTIVE_TRACKER_COLOR
	styleKeys[colors.Header] = 'title'
	styleKeys[colors.HeaderHighlight] = 'hover'
	styleKeys[colors.Normal] = 'objective'
	styleKeys[colors.NormalHighlight] = 'hover'
	styleKeys[colors.Complete] = 'completed'
	styleKeys[colors.TimeLeft] = 'timeLeft'
	styleKeys[colors.TimeLeftHighlight] = 'hover'
end

local function PaintFromStyle(fontString, style)
	local key = style and styleKeys[style]
	if key then fontString:SetTextColor(Color(key)) end
end

local function IsReady(block)
	return block.poiQuestID and readyByQuest[block.poiQuestID] == true
end

function Tracker.SplitCount(text)
	if type(text) ~= 'string' or IsSecret(text) then return nil end
	local count, rest = text:match('^(%d+/%d+)%s+(.+)$')
	if count then return count, rest end
	return text:match('^(%d+%%)%s+(.+)$')
end

function LineCounts.Paint(count, style)
	if not style or styleKeys[style] ~= 'completed' then
		count:SetTextColor(Painter.Color('skinLabel'))
	elseif Settings().customColors == false then
		count:SetTextColor(style.r, style.g, style.b)
	else
		count:SetTextColor(Color('completed'))
	end
end

function LineCounts.Ensure(line)
	if not line.__buiCount then
		local count = line:CreateFontString(nil, 'ARTWORK')
		count:SetJustifyH('RIGHT')
		count:SetPoint('TOPRIGHT', line, 'TOPRIGHT', 0, 0)
		ApplyFont(count, 'line')
		line.__buiCount = count
	end
	return line.__buiCount
end

function LineCounts.Clear(line)
	line.__buiCountRest = nil
	if not line.__buiCount then return end
	line.__buiCount:Hide()
	line.Text:SetPoint('RIGHT', line, 'RIGHT', 0, 0)
	LineCounts.lines[line] = nil
end

function LineCounts.Apply(line, text, style)
	local countText, rest = Tracker.SplitCount(text)
	if not countText then return LineCounts.Clear(line) end

	local fontString = line.Text
	local oldHeight = fontString:GetHeight()
	local count = LineCounts.Ensure(line)
	count:SetText(countText)
	LineCounts.Paint(count, style)
	count:Show()
	fontString:SetPoint('RIGHT', count, 'LEFT', -Pixel.Scale(HEADER.countGap), 0)
	SetRawText(fontString, rest)

	-- Blizzard already gave the line its height, so an extra row would run into the next one
	if fontString:GetHeight() > oldHeight + 0.5 then
		SetRawText(fontString, text)
		return LineCounts.Clear(line)
	end
	LineCounts.lines[line] = text
	line.__buiCountRest = rest
end

function LineCounts.Sync(line)
	local text = line.Text:GetText()
	if text == nil or IsSecret(text) or text == line.__buiCountRest then return end
	LineCounts.Apply(line, text, line.Text.colorStyle)
end

function LineCounts.AlignUnderTitle(line)
	if not line.Dash or line.Icon or LineCounts.aligned[line] then return end
	LineCounts.aligned[line] = true
	line.Text:SetPoint('LEFT', line, 'LEFT', 0, 0)
end

function LineCounts.Restore()
	for line, text in pairs(LineCounts.lines) do
		SetRawText(line.Text, text)
		LineCounts.Clear(line)
	end
	for line in pairs(LineCounts.aligned) do line.Text:SetPoint('LEFT', line.Dash, 'RIGHT', 0, 0) end
	wipe(LineCounts.aligned)
end

local function OnSetStringText(block, fontString, text, _, style, isHighlighted)
	if IsOffScreen() then return end

	local isTitle = fontString == block.HeaderText
	if not isTitle then
		local line = fontString:GetParent()
		if line and line.Text == fontString then LineCounts.Apply(line, text, style) end
	end
	if Settings().customColors == false then return end

	if isTitle and IsReady(block) then return fontString:SetTextColor(Color(isHighlighted and 'hover' or 'ready')) end
	style = style or OBJECTIVE_TRACKER_COLOR.Normal
	PaintFromStyle(fontString, isHighlighted and style.reverse or style)
end

local function PaintBlock(block)
	if IsOffScreen() or Settings().customColors == false then return end

	local title = block.HeaderText
	if title then
		local key = IsReady(block) and 'ready' or 'title'
		title:SetTextColor(Color(block.isHighlighted and 'hover' or key))
	end
	if not block.usedLines then return end
	for _, line in pairs(block.usedLines) do PaintFromStyle(line.Text, line.Text.colorStyle) end
end

local function RestoreTextColor(fontString)
	local style = fontString.colorStyle
	if style then fontString:SetTextColor(style.r, style.g, style.b) end
end

local function RestoreBlockColors(block)
	if block.HeaderText then RestoreTextColor(block.HeaderText) end
	if not block.usedLines then return end
	for _, line in pairs(block.usedLines) do RestoreTextColor(line.Text) end
end

local function ApplyColors()
	EachBlock(Settings().customColors == false and RestoreBlockColors or PaintBlock)
	List.Repaint()
end

local function PaintItemBorder(button)
	local red, green, blue = Painter.Color('skinBorder')
	Pixel.ApplyBorder(button, 1, red, green, blue, 1)
end

local function SquareItemButton(button, icon, highlight)
	if not icon:GetAtlas() then Skin.CropIcon(icon) end
	highlight:SetColorTexture(1, 1, 1, 0.22)
	Painter.Custom(button, PaintItemBorder)
end

function QuestItem.UpdateCooldown()
	local button = QuestItem.button
	if not button or not button.logIndex or not button:IsShown() then return end
	local start, duration, enable = GetQuestLogSpecialItemCooldown(button.logIndex)
	if start then CooldownFrame_Set(button.cooldown, start, duration, enable) end
end

function QuestItem.ShowTip(button)
	if not button.logIndex then return end
	GameTooltip:SetOwner(button, 'ANCHOR_LEFT')
	GameTooltip:SetQuestLogSpecialItem(button.logIndex)
	local red, green, blue = Painter.Color('skinLabel')
	GameTooltip:AddLine('Ctrl+drag to move', red, green, blue)
	GameTooltip:Show()
end

function QuestItem.StartDrag(button)
	if IsControlKeyDown() and not InCombatLockdown() then button:StartMoving() end
end

function QuestItem.StopDrag(button)
	button:StopMovingOrSizing()
	Skin.SavePosition(button, QuestItem.positionKey)
end

function QuestItem.NewText(button, point, offsetY)
	local text = button:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, BAR_LABEL_SIZE, BUILib.Font, 'OUTLINE')
	text:SetPoint(point, button, point, -Pixel.Scale(2), Pixel.Scale(offsetY))
	return text
end

function QuestItem.Create()
	local button = CreateFrame('Button', 'BUI_TrackerQuestItemButton', UIParent, 'SecureActionButtonTemplate')
	button:SetAttribute('type', 'item')
	button:RegisterForClicks('AnyUp', 'AnyDown')
	button:RegisterForDrag('LeftButton')
	button:SetMovable(true)
	button:SetClampedToScreen(true)

	button.icon = button:CreateTexture(nil, 'ARTWORK')
	button.icon:SetAllPoints(button)
	button.cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
	button.cooldown:SetAllPoints(button)
	button.hotkey = QuestItem.NewText(button, 'TOPRIGHT', -3)
	button.count = QuestItem.NewText(button, 'BOTTOMRIGHT', 3)

	local highlight = button:CreateTexture(nil, 'HIGHLIGHT')
	highlight:SetAllPoints(button)
	SquareItemButton(button, button.icon, highlight)

	button:SetScript('OnEnter', QuestItem.ShowTip)
	button:SetScript('OnLeave', GameTooltip_Hide)
	button:SetScript('OnDragStart', QuestItem.StartDrag)
	button:SetScript('OnDragStop', QuestItem.StopDrag)
	return button
end

-- where you left it, or under the middle of the screen
function QuestItem.PutAtSpot(frame)
	frame:ClearAllPoints()
	frame:SetSize(Pixel.Scale(QuestItem.size), Pixel.Scale(QuestItem.size))
	if not Skin.RestorePosition(frame, QuestItem.positionKey) then frame:SetPoint('CENTER', UIParent, 'CENTER', 0, -200) end
end

-- a key alone still needs a button to press, so that one waits off screen
function QuestItem.Place(button, isVisible)
	if button.isPlacedVisible == isVisible then return end
	button.isPlacedVisible = isVisible
	button:ClearAllPoints()
	button:SetAlpha(isVisible and 1 or 0)
	button:EnableMouse(isVisible)
	if not isVisible then
		button:SetSize(1, 1)
		button:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', -50, -50)
		return
	end

	QuestItem.PutAtSpot(button)
end

function QuestItem.FindClosest()
	local bestLink, bestLogIndex
	local bestDistance = math.huge
	for watchIndex = 1, C_QuestLog.GetNumQuestWatches() do
		local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(watchIndex)
		local logIndex = questID and C_QuestLog.GetLogIndexForQuestID(questID)
		if logIndex then
			local link, _, _, showWhenComplete = GetQuestLogSpecialItemInfo(logIndex)
			if link and (showWhenComplete or not C_QuestLog.IsComplete(questID)) then
				-- no distance for quests in other zones, those go last
				local distance = C_QuestLog.GetDistanceSqToQuest(questID) or math.huge
				if not bestLink or distance < bestDistance then
					bestDistance, bestLink, bestLogIndex = distance, link, logIndex
				end
			end
		end
	end
	return bestLink, bestLogIndex
end

function QuestItem.IsWanted()
	return Enabled() and Settings().showQuestItemButton == true
end

function QuestItem.Update()
	local settings = Settings()
	local key = settings.questItemKey
	local wantsKey = Enabled() and key and key ~= 'NONE'
	local wantsButton = QuestItem.IsWanted()
	if not QuestItem.button and not wantsKey and not wantsButton then return end
	if InCombatLockdown() then return BUI.Events:AfterCombat(QuestItem.Update, 'Skinning.TrackerItemKey') end

	QuestItem.button = QuestItem.button or QuestItem.Create()
	local button = QuestItem.button
	ClearOverrideBindings(button)

	local link, logIndex
	if wantsKey or wantsButton then link, logIndex = QuestItem.FindClosest() end
	button:SetAttribute('item', link)
	button.logIndex = logIndex
	QuestItem.Place(button, wantsButton)
	button:SetShown(not wantsButton or link ~= nil)
	if not link then return end

	if wantsKey then SetOverrideBindingClick(button, true, key, 'BUI_TrackerQuestItemButton') end
	local _, texture, charges = GetQuestLogSpecialItemInfo(logIndex)
	button.icon:SetTexture(texture)
	button.count:SetText(charges and charges > 1 and charges or '')
	button.hotkey:SetText(wantsKey and BUI.Keybinds.Format(key) or '')
	QuestItem.UpdateCooldown()
end

-- after the saved spot changed. only the spot, the keys and the item stay as they are
function QuestItem.PlaceAgain()
	local button = QuestItem.button
	if QuestItem.sample then QuestItem.PutAtSpot(QuestItem.sample) end
	if not button then return end
	button.isPlacedVisible = nil
	if InCombatLockdown() then return BUI.Events:AfterCombat(QuestItem.Update, 'Skinning.TrackerItemKey') end
	QuestItem.Place(button, QuestItem.IsWanted())
end

function QuestItem.Reset()
	BUI.GetDB().framePositions[QuestItem.positionKey] = nil
	QuestItem.PlaceAgain()
end

-- edit mode puts its box around this one, the real button is only there while a quest has an item
function QuestItem.Sample()
	if QuestItem.sample then return QuestItem.sample end

	local sample = CreateFrame('Frame', nil, UIParent)
	sample.icon = sample:CreateTexture(nil, 'ARTWORK')
	sample.icon:SetAllPoints(sample)
	Skin.CropIcon(sample.icon)
	Painter.Custom(sample, PaintItemBorder)
	sample:Hide()
	QuestItem.sample = sample
	QuestItem.PutAtSpot(sample)
	return sample
end

function QuestItem.ShowSample(isShown)
	local sample, button = QuestItem.Sample(), QuestItem.button
	local hasItem = button and button:IsShown() and button.logIndex ~= nil
	sample.icon:SetTexture(hasItem and button.icon:GetTexture() or QuestItem.sampleIcon)
	sample:SetShown(isShown)
end

-- edit mode counts from the middle of the screen to the middle of the button
function QuestItem.Spot()
	local x, y = QuestItem.Sample():GetCenter()
	local screenX, screenY = UIParent:GetCenter()
	return x - screenX, y - screenY
end

function QuestItem.SetSpot(x, y)
	local sample = QuestItem.Sample()
	sample:ClearAllPoints()
	sample:SetPoint('CENTER', UIParent, 'CENTER', x, y)
	Skin.SavePosition(sample, QuestItem.positionKey)
	QuestItem.PlaceAgain()
end

local function WithModifiers(key)
	return (IsAltKeyDown() and 'ALT-' or '') .. (IsControlKeyDown() and 'CTRL-' or '') .. (IsShiftKeyDown() and 'SHIFT-' or '') .. key
end

function QuestItem.BuildKeyPicker(ui, row)
	local settings = Settings()
	local holder = CreateFrame('Frame', nil, row)
	local isListening = false
	local button

	local function Label()
		if isListening then return 'Press a key' end
		local key = settings.questItemKey
		if not key or key == 'NONE' then return 'Set key' end
		return BUI.Keybinds.Format(key)
	end

	local function Listen(on)
		isListening = on
		holder:EnableKeyboard(on)
		button:SetText(Label())
	end

	button = ui.Button(holder, Label(), 'secondary', function()
		if not InCombatLockdown() then Listen(not isListening) end
	end)
	button:SetPoint('RIGHT')
	button:HookScript('OnEnter', function() Widget.ShowTip(button, 'Click, then press a key. Escape clears it.') end)
	button:HookScript('OnLeave', Widget.HideTip)

	holder:SetSize(120, button:GetHeight())
	holder:SetScript('OnKeyDown', function(_, key)
		if MODIFIER_KEYS[key] then return end
		settings.questItemKey = key == 'ESCAPE' and 'NONE' or WithModifiers(key)
		Listen(false)
		QuestItem.Update()
	end)
	holder:SetScript('OnHide', function()
		if isListening then Listen(false) end
	end)
	return holder
end

local function AddWowheadButton(menu, kind, id)
	if not id then return end
	menu:CreateButton('Copy Wowhead Link', function()
		BUI.Modals.Input({
			title = 'Wowhead Link',
			message = 'Press Ctrl+C to copy.',
			defaultText = WOWHEAD_URL:format(kind, id),
			confirmText = 'Done',
		})
	end)
end

local function QuestMap(questID)
	local mapID = GetQuestUiMapID(questID)
	if not mapID or mapID == 0 then mapID = C_Map.GetBestMapForUnit('player') end
	return mapID ~= 0 and mapID or nil
end

local function FindWaypoint(questID)
	local nextMapID, nextX, nextY = C_QuestLog.GetNextWaypoint(questID)
	if nextMapID then return nextMapID, nextX, nextY end

	local mapID = QuestMap(questID)
	if not mapID then return nil end
	local x, y = C_QuestLog.GetNextWaypointForMap(questID, mapID)
	if x then return mapID, x, y end

	for _, quest in ipairs(C_QuestLog.GetQuestsOnMap(mapID) or {}) do
		if quest.questID == questID and quest.x and quest.y then return mapID, quest.x, quest.y end
	end

	x, y = C_TaskQuest.GetQuestLocation(questID, mapID)
	if x and y then return mapID, x, y end
end

local function AddTomTomButton(menu)
	local TomTom = _G.TomTom
	local questID = menuQuestID
	if not TomTom or not TomTom.AddWaypoint or not questID then return end

	menu:CreateButton('TomTom Waypoint', function()
		local mapID, x, y = FindWaypoint(questID)
		if not mapID then return BUI.Print('No map location available for that quest.') end
		local title = C_QuestLog.GetTitleForQuestID(questID) or ('Quest ' .. questID)
		TomTom:AddWaypoint(mapID, x, y, { title = title, persistent = false, minimap = true, world = true })
	end)
end

-- the quest menu doesn't say which quest it is for, hence menuQuestID
local function AddMenuButtons()
	Menu.ModifyMenu('MENU_QUEST_OBJECTIVE_TRACKER', Guard(function(_, menu)
		AddTomTomButton(menu)
		AddWowheadButton(menu, 'quest', menuQuestID)
	end))
	Menu.ModifyMenu('MENU_BONUS_OBJECTIVE_TRACKER', Guard(function(_, menu, block)
		AddWowheadButton(menu, 'quest', block and block.id)
	end))
	Menu.ModifyMenu('MENU_ACHIEVEMENT_TRACKER', Guard(function(_, menu, block)
		AddWowheadButton(menu, 'achievement', block and block.id)
	end))
end

local function WrapsTitles()
	return Settings().singleLineTitles ~= true
end

local function WrapsObjectives()
	return Settings().singleLineObjectives ~= true
end

local function ApplyWrap(wraps, isWrapped)
	for fontString in pairs(wraps) do
		wraps[fontString] = isWrapped
		fontString:SetWordWrap(isWrapped)
	end
end

local function ApplyWraps()
	ApplyWrap(titleWraps, not Enabled() or WrapsTitles())
	ApplyWrap(objectiveWraps, not Enabled() or WrapsObjectives())
	RequestLayout()
	List.Refresh()
end

function QuestInfo.RewardRow(texture, name, amount, quality)
	local red, green, blue = C_Item.GetItemQualityColor(quality or 1)
	return {
		left = ('|T%s:14:14:0:0:64:64:5:59:5:59|t %s'):format(texture, name),
		right = amount and amount > 1 and BreakUpLargeNumbers(amount) or nil,
		leftColor = { red, green, blue },
	}
end

function QuestInfo.AddItems(rows, count, GetReward, questID)
	for index = 1, count do
		local name, texture, amount, quality = GetReward(index, questID)
		if name then table.insert(rows, QuestInfo.RewardRow(texture, name, amount, quality)) end
	end
end

function QuestInfo.RewardRows(questID)
	local rows = {}
	local _, baseXP = GetQuestLogRewardXP(questID)
	if baseXP and baseXP > 0 then table.insert(rows, { left = BreakUpLargeNumbers(baseXP) .. ' XP' }) end

	local money = GetQuestLogRewardMoney(questID)
	if money and money > 0 then table.insert(rows, { left = GetMoneyString(money, true) }) end

	QuestInfo.AddItems(rows, GetNumQuestLogRewards(questID), GetQuestLogRewardInfo, questID)
	for _, currency in ipairs(C_QuestLog.GetQuestRewardCurrencies(questID)) do
		local info = C_CurrencyInfo.GetCurrencyInfo(currency.currencyID)
		table.insert(rows, QuestInfo.RewardRow(currency.texture, currency.name, currency.totalRewardAmount, info and info.quality))
	end

	local choiceCount = GetNumQuestLogChoices(questID)
	if choiceCount > 0 then
		table.insert(rows, { left = 'Choose one:', leftColor = RoleColor('skinLabel') })
		QuestInfo.AddItems(rows, choiceCount, GetQuestLogChoiceInfo, questID)
	end
	return rows
end

function QuestInfo.MetaLine(questID)
	local parts = {}
	local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
	local info = logIndex and C_QuestLog.GetInfo(logIndex)
	if info and info.level then table.insert(parts, '|cffe8e8f0' .. info.level .. '|r') end
	table.insert(parts, CLASS_LABELS[C_QuestInfoSystem.GetQuestClassification(questID)])
	if info then
		table.insert(parts, FREQUENCY_LABELS[info.frequency])
		if info.suggestedGroup and info.suggestedGroup > 0 then table.insert(parts, ('Group %d'):format(info.suggestedGroup)) end
	end

	local mapID = GetQuestUiMapID(questID)
	local map = mapID and mapID ~= 0 and C_Map.GetMapInfo(mapID)
	if map and map.name then table.insert(parts, '|cff7fb0ff' .. map.name .. '|r') end
	if #parts == 0 then return nil end
	return table.concat(parts, ' \194\183 ')
end

function QuestInfo.ObjectiveRow(objective)
	local colors = Settings().colors
	local text = objective.text
	if #text > 46 then text = text:sub(1, 46) .. '...' end
	if objective.finished then return { left = text, leftColor = colors.completed } end
	return { left = text:gsub('^(%d+/%d+)', '|cffffd140%1|r'), leftColor = colors.objective }
end

function QuestInfo.Rows(questID)
	local rows = {}
	local meta = QuestInfo.MetaLine(questID)
	if meta then
		table.insert(rows, { left = meta, right = tostring(questID), rightColor = RoleColor('skinLabel') })
		table.insert(rows, { space = true })
	end
	for _, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do
		if objective.text and objective.text ~= '' then table.insert(rows, QuestInfo.ObjectiveRow(objective)) end
	end
	if readyByQuest[questID] then
		table.insert(rows, { left = '|A:UI-QuestIcon-TurnIn-Normal:14:14|a Ready to turn in', leftColor = Settings().colors.ready })
	end

	local rewards = QuestInfo.RewardRows(questID)
	if #rewards > 0 then
		table.insert(rows, { space = true })
		table.insert(rows, { left = 'Rewards', leftColor = RoleColor('skinLabel') })
		tAppendAll(rows, rewards)
	end
	return rows
end

function Tracker.ShowQuestTip(owner, questID, inset)
	if Settings().questTooltip == false then return end
	local title = C_QuestLog.GetTitleForQuestID(questID)
	if not title then return end
	local rows = QuestInfo.Rows(questID)
	if #rows == 0 then return end

	local side = owner:GetCenter() < UIParent:GetWidth() / 2 and 'RIGHT' or 'LEFT'
	inset = inset or Pixel.PixelSize(side == 'LEFT' and CARD.left or CARD.right)
	Widget.ShowTipRows(owner, title, rows, { anchor = side, gap = inset + 8 })
end

function Tracker.HideTip()
	Widget.HideTip()
end

local function OnQuestTitleEnter(_, block, questID, isInGroup)
	if not isInGroup and block and questID then Tracker.ShowQuestTip(block, questID) end
end

local function AnnounceObjectives(questID)
	local before = finishedByQuest[questID]
	local finished = {}
	for index, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do
		finished[index] = objective.finished
		if objective.finished and before and before[index] == false and objective.text and objective.text ~= '' then
			UIErrorsFrame:AddMessage('Objective complete: ' .. objective.text, Color('completed'))
		end
	end
	return finished
end

local function AnnounceReady(questID)
	local title = C_QuestLog.GetTitleForQuestID(questID)
	if title then UIErrorsFrame:AddMessage(title .. ' complete', Color('ready')) end
end

local function RefreshQuests()
	if not Enabled() then return end

	local announces = Settings().completionMessage == true
	local ready, finished = {}, {}
	local isAnyReadyNow, hasChanged = false, false
	for watchIndex = 1, C_QuestLog.GetNumQuestWatches() do
		local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(watchIndex)
		if questID then
			local isReady = C_QuestLog.IsComplete(questID)
			if isReady and readyByQuest[questID] == false then
				isAnyReadyNow = true
				if announces then AnnounceReady(questID) end
			elseif announces and not isReady then
				finished[questID] = AnnounceObjectives(questID)
			end
			if readyByQuest[questID] ~= isReady then hasChanged = true end
			ready[questID] = isReady
		end
	end

	readyByQuest, finishedByQuest = ready, finished
	if hasChanged then EachBlock(PaintBlock) end
	QuestItem.Update()
	if isAnyReadyNow then BUI.PlaySoundByName(Settings().completionSound) end
end

local RefreshQuestsSoon = BUI.Dispatcher.New(RefreshQuests)

local function FlashProgress()
	local questID = flashQuestID
	flashQuestID = nil
	if not questID or not Enabled() then return end

	local flashed
	EachBlock(function(block)
		if block.poiQuestID == questID then flashed = block end
	end)
	if not flashed or not flashed.usedLines then return end

	local red, green, blue = Painter.Color('skinTitle')
	for _, line in pairs(flashed.usedLines) do line.Text:SetTextColor(red, green, blue, 1) end
	C_Timer.After(0.7, function()
		if Enabled() then ApplyColors() end
	end)
end

local FlashProgressSoon = BUI.Dispatcher.NewDelayed(FlashProgress, 0.15)

local function OnQuestProgress(_, questID)
	if not questID then return end
	flashQuestID = questID
	FlashProgressSoon()
end

local function ShowsQuestIcons()
	return Enabled() and Settings().showQuestIcons ~= false
end

function Tracker.QuestIconAtlases(questID, isComplete, isFollowed)
	if C_QuestLog.IsWorldQuest(questID) then
		local tagInfo = C_QuestLog.GetQuestTagInfo(questID)
		if tagInfo then return nil, QuestUtil.GetWorldQuestAtlasInfo(questID, tagInfo, false) end
	end
	if C_QuestLog.IsQuestTask(questID) then
		return isFollowed and 'worldquest-questmarker-epic-supertracked' or 'worldquest-questmarker-epic', 'Bonus-Objective-Star'
	end

	local icon = CLASS_ICONS[C_QuestInfoSystem.GetQuestClassification(questID)] or NORMAL_ICON
	local shape = isFollowed and icon.shape .. '-SuperTracked' or icon.shape
	if isComplete then return shape, icon.turnIn end
	return shape, isFollowed and 'Quest-In-Progress-Icon-Brown' or 'Quest-In-Progress-Icon-yellow'
end

local function QuestButtonScale(button)
	local width = button.NormalTexture:GetWidth()
	if width <= 0 then width = QUEST_ICON.artSize end
	return Pixel.Scale(QUEST_ICON.size) / width
end

local function ApplyQuestButton(button)
	button:SetAlpha(Enabled() and 0 or 1)
	button:EnableMouse(not Enabled() or ShowsQuestIcons())
end

local function BlockGlyph(block)
	if not block.__buiGlyph then
		local glyph = block:CreateTexture(nil, 'ARTWORK')
		glyph:SetSize(Pixel.Scale(GLYPH.size), Pixel.Scale(GLYPH.size))
		glyph:SetPoint('TOPRIGHT', block.HeaderText, 'TOPLEFT', -Pixel.Scale(GLYPH.gap), 0)
		block.__buiGlyph = glyph
		table.insert(blockGlyphs, glyph)
	end
	return block.__buiGlyph
end

local function ApplyGlyph(block)
	if not block.HeaderText then return end

	local isShown = ShowsQuestIcons()
	local look = isShown and block.parentModule and GLYPHS[GLYPH_BY_TRACKER[block.parentModule:GetName()]]
	local questButton = block.poiButton
	if questButton and questButtons[questButton] and Enabled() then questButton:SetAlpha(isShown and not look and 1 or 0) end
	if not look then
		if block.__buiGlyph then block.__buiGlyph:Hide() end
		return
	end

	local glyph = BlockGlyph(block)
	glyph:SetTexture(look.texture)
	glyph:SetVertexColor(unpack(look.color))
	glyph:Show()
end

local function ApplyQuestIcons()
	for button in pairs(questButtons) do ApplyQuestButton(button) end
	if Enabled() then
		EachBlock(ApplyGlyph)
	else
		for _, glyph in ipairs(blockGlyphs) do glyph:Hide() end
	end
	List.Refresh()
end

local function CountBlocks(tracker)
	local count = 0
	for _, blocks in pairs(tracker.usedBlocks) do
		for _ in pairs(blocks) do count = count + 1 end
	end
	return count
end

local function PlaceSectionCount(header)
	local count = sectionCounts[header]
	if not count then return end
	count:ClearAllPoints()
	count:SetPoint('LEFT', header.Text, 'LEFT', header.Text:GetUnboundedStringWidth() + Pixel.Scale(HEADER.countGap), 0)
end

local function PaintSectionCount(count)
	local red, green, blue = Painter.Color('skinLabel')
	count:SetTextColor(red, green, blue, HEADER.countAlpha)
end

local function UpdateSections()
	if IsOffScreen() then return end

	local isFirst = true
	for _, tracker in ipairs(ObjectiveTrackerFrame.modules) do
		local header = tracker.Header
		local isShown = tracker:GetContentsHeight() > 0
		if header and sectionCounts[header] then
			local blockCount = TRACKERS[tracker:GetName()] and CountBlocks(tracker) or 0
			sectionRules[header]:SetShown(isShown and not isFirst)
			sectionCounts[header]:SetText(blockCount > 0 and blockCount or '')
			PlaceSectionCount(header)
		end
		if isShown then isFirst = false end
	end
end

local function ApplyDashes()
	for dash in pairs(dashes) do dash:SetAlpha(Enabled() and 0 or 1) end
end

local function WriteTitle(trackerFrame)
	SetRawText(trackerFrame.Header.Text, Enabled() and HEADER.title or trackerFrame.headerText)
end

local function ApplyHeaderRow()
	ObjectiveTrackerFrame.Header:SetShown(not Enabled() or Settings().showHeaderRow ~= false)
	WriteTitle(ObjectiveTrackerFrame)
	List.Refresh()
end

local function KeepHidden(texture)
	if texture.__buiReasserting or not texture.__buiHidden then return end
	texture.__buiReasserting = true
	texture:SetTexture(nil)
	texture:SetAlpha(0)
	texture.__buiReasserting = nil
end

local function HideTexture(texture)
	if not texture or texture.__buiHidden then return end
	texture.__buiHidden = true
	texture.__buiOldAlpha = texture:GetAlpha()
	texture.__buiOldAtlas = texture:GetAtlas()
	if not texture.__buiOldAtlas then texture.__buiOldTexture = texture:GetTexture() end
	table.insert(hiddenTextures, texture)
	KeepHidden(texture)
	Hook(texture, 'SetAtlas', KeepHidden)
	Hook(texture, 'SetTexture', KeepHidden)
end

local function RestoreTexture(texture)
	if texture.__buiOldAtlas then
		texture:SetAtlas(texture.__buiOldAtlas)
	elseif texture.__buiOldTexture then
		texture:SetTexture(texture.__buiOldTexture)
	end
	texture:SetAlpha(texture.__buiOldAlpha)
end

local function HideTextures(frame)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType('Texture') then HideTexture(region) end
	end
end

local function PaintChevron(chevron, isBright)
	chevron:SetVertexColor(Painter.Color(isBright and 'skinText' or 'skinLabel'))
end

local function TurnChevron(header, isCollapsed)
	header.MinimizeButton.__buiChevron:SetRotation(isCollapsed and 0 or math.pi)
end

local function SkinMinimizeButton(header)
	local button = header.MinimizeButton
	HideTexture(button:GetNormalTexture())
	HideTexture(button:GetPushedTexture())
	HideTexture(button:GetHighlightTexture())
	button:SetSize(Pixel.PixelSize(HEADER.buttonSize), Pixel.PixelSize(HEADER.buttonSize))

	local chevron = button:CreateTexture(nil, 'OVERLAY')
	chevron:SetTexture(BUILib.GetLibMedia('dropdown'))
	chevron:SetPoint('CENTER', 0, 0)
	chevron:SetSize(Pixel.Scale(HEADER.chevronSize), Pixel.Scale(HEADER.chevronSize))
	PaintChevron(chevron, false)
	button.__buiChevron = chevron
	table.insert(ownParts, chevron)
	table.insert(chevrons, chevron)

	button:HookScript('OnEnter', function()
		if Enabled() then PaintChevron(chevron, true) end
	end)
	button:HookScript('OnLeave', function() PaintChevron(chevron, false) end)
	TurnChevron(header, header.isCollapsed)
	Hook(header, 'SetCollapsed', TurnChevron)
end

local function AddSectionParts(header, inset)
	local rule = header:CreateTexture(nil, 'ARTWORK')
	rule:SetHeight(Pixel.PixelSize(1))
	rule:SetPoint('TOPLEFT', header, 'TOPLEFT', inset, 0)
	rule:SetPoint('TOPRIGHT', header, 'TOPRIGHT', 0, 0)
	sectionRules[header] = rule
	table.insert(ownParts, rule)

	local count = header:CreateFontString(nil, 'ARTWORK')
	ApplyFont(count, 'line')
	count:SetJustifyH('LEFT')
	PaintSectionCount(count)
	sectionCounts[header] = count
	table.insert(ownParts, count)
	PlaceSectionCount(header)
end

local function SkinHeader(header, isMain)
	if header.__buiSkinned then return end
	header.__buiSkinned = true

	local text = header.Text
	local inset = -Pixel.Scale(HEADER.textInset)
	headerColors[text] = { text:GetTextColor() }
	headerRoles[text] = isMain and 'skinTitle' or 'skinLabel'
	HideTextures(header)
	text:ClearAllPoints()
	text:SetPoint('LEFT', header, 'LEFT', inset, 0)
	text:SetTextColor(Painter.Color(headerRoles[text]))
	SkinMinimizeButton(header)

	if isMain then
		ApplyFont(text, 'header')
		text:SetWidth(0)
		cog = List.NewCog(header, text)
		Skin.PlaceTrackerStrip()
		Placement.NewHandle(header)
	else
		ApplyFont(text, 'line')
		AddSectionParts(header, inset)
	end
end

local function PaintHeaders()
	for text, role in pairs(headerRoles) do text:SetTextColor(Painter.Color(role)) end
	for _, chevron in ipairs(chevrons) do PaintChevron(chevron, false) end
	for _, count in pairs(sectionCounts) do PaintSectionCount(count) end
end

local function NewBackdrop(frame)
	local backdrop = BUILib.Skin.ChildBackdrop(frame, { bg = Skin.PALETTE.card, border = Skin.PALETTE.edge })
	barBackdrops[frame] = backdrop
	return backdrop
end

local function NewBarTrack(bar)
	local track = bar:CreateTexture(nil, 'BACKGROUND', nil, -8)
	track:SetAllPoints(bar)
	Painter.Fill(track, 'skinBorder')
	barBackdrops[bar] = track
	return track
end

local function PaintProgressBar(bar)
	bar:SetStatusBarColor(Painter.Color('accent'))
end

local function PaintTimerBar(bar)
	bar:SetStatusBarColor(Painter.Color('skinLabel'))
end

local function ThinBar(bar)
	thinBarHeights[bar] = thinBarHeights[bar] or bar:GetHeight()
	bar:SetHeight(Pixel.Scale(BAR.height))

	local label = bar.Label
	if not label then return end
	ApplyFont(label, 'line')
	label:ClearAllPoints()
	label:SetPoint('BOTTOMRIGHT', bar, 'TOPRIGHT', 0, Pixel.Scale(BAR.labelGap))
	label:SetJustifyH('RIGHT')
	label:SetTextColor(Painter.Color('skinLabel'))
end

local function RestoreThinBar(bar, height)
	bar:SetHeight(height)
	local label = bar.Label
	if not label then return end
	label:ClearAllPoints()
	label:SetPoint('CENTER', bar, 'CENTER', 0, -1)
	label:SetJustifyH('LEFT')
	label:SetTextColor(1, 1, 1)
end

local function CenterBarLabel(bar)
	local label = bar.Label
	if not label then return end
	Pixel.ApplyFont(label, BAR_LABEL_SIZE, BUILib.Font, 'OUTLINE')
	label:ClearAllPoints()
	label:SetPoint('CENTER', bar, 'CENTER', 0, 0)
end

local function SquareBarIcon(bar)
	local icon = bar.Icon
	if not icon then return end
	icon:SetMask('')
	if not icon:GetAtlas() then Skin.CropIcon(icon) end
	icon:SetSize(Pixel.Scale(BAR.iconSize), Pixel.Scale(BAR.iconSize))
	icon:ClearAllPoints()
	icon:SetPoint('LEFT', bar, 'RIGHT', Pixel.Scale(BAR.iconGap), 0)
end

local function SkinBar(bar, isProgress)
	if bar.__buiSkinned then return end
	bar.__buiSkinned = true

	BUILib.Skin.StripTextures(bar)
	bar:SetStatusBarTexture(FLAT_TEXTURE)
	Painter.Custom(bar, isProgress and PaintProgressBar or PaintTimerBar)
	local backdrop = isProgress and NewBarTrack(bar) or NewBackdrop(bar)
	bar:HookScript('OnShow', function() backdrop:SetShown(Enabled()) end)
	backdrop:SetShown(Enabled() and bar:IsShown())
	if isProgress then
		ThinBar(bar)
	else
		CenterBarLabel(bar)
	end
	SquareBarIcon(bar)
end

local function SkinItemButton(button)
	if button.__buiSkinned then return end
	button.__buiSkinned = true

	HideTexture(button:GetNormalTexture())
	HideTexture(button:GetPushedTexture())
	button.icon:ClearAllPoints()
	button.icon:SetAllPoints(button)
	SquareItemButton(button, button.icon, button:GetHighlightTexture())

	local outset = Pixel.PixelSize(2)
	Painter.Fill(button.Glow, 'skinTitle')
	button.Glow:ClearAllPoints()
	button.Glow:SetPoint('TOPLEFT', button, 'TOPLEFT', -outset, outset)
	button.Glow:SetPoint('BOTTOMRIGHT', button, 'BOTTOMRIGHT', outset, -outset)
	Pixel.ApplyFont(button.Count, BAR_LABEL_SIZE, BUILib.Font, 'OUTLINE')
end

local function PaintCheck(icon)
	if icon.__buiCheck then icon:SetVertexColor(Color('completed')) end
end

local function ShowCheck(icon, atlas)
	icon.__buiCheck = atlas ~= nil and atlas:lower() == CHECK_ATLAS
	if icon.__buiCheck then
		Widget.SetGlyph(icon, BUILib.GetLibMedia('check'))
		PaintCheck(icon)
	else
		icon:SetVertexColor(1, 1, 1)
	end
end

local function RestoreCheck(icon)
	if not icon.__buiCheck then return end
	icon.__buiCheck = false
	icon:SetAtlas(CHECK_ATLAS, false)
	icon:SetVertexColor(1, 1, 1)
end

local function SkinCheck(line)
	local icon = line.Icon
	if not icon or checkIcons[icon] then return end
	checkIcons[icon] = true
	HideTexture(line.CheckGlow)
	ShowCheck(icon, icon:GetAtlas())
	Painter.Custom(icon, PaintCheck)
	Hook(icon, 'SetAtlas', ShowCheck)
end

local function SkinText(fontString, role, wraps, isWrapped)
	ApplyFont(fontString, role)
	if wraps[fontString] == nil then RequestLayout() end
	if wraps[fontString] == isWrapped then return end
	wraps[fontString] = isWrapped
	fontString:SetWordWrap(isWrapped)
end

local function SkinTitle(block)
	if block.HeaderText then SkinText(block.HeaderText, 'title', titleWraps, WrapsTitles()) end
end

local function SkinDash(dash)
	if not dash or dashes[dash] then return end
	dashes[dash] = true
	dash:SetAlpha(Enabled() and 0 or 1)
end

local function SkinLine(line, isWrapped)
	SkinCheck(line)
	SkinText(line.Text, 'line', objectiveWraps, isWrapped)
	LineCounts.AlignUnderTitle(line)
	LineCounts.Sync(line)
	SkinDash(line.Dash)
end

local function PlaceQuestButton(block)
	local button = block.poiButton
	if not button or not block.HeaderText then return end
	button:ClearAllPoints()
	button:SetPoint('RIGHT', block.HeaderText, 'LEFT', QUEST_ICON.offset, 0)
end

local function SkinQuestButton(button)
	if not button or questButtons[button] then return end
	questButtons[button] = true
	button:SetScale(QuestButtonScale(button))
	ApplyQuestButton(button)
end

-- frame levels wait until we're out of combat
local function SkinBlockRegions(block)
	if not block.addedRegions then return end
	local canRaise = not InCombatLockdown()
	local level = block:GetFrameLevel() + 5
	for region in pairs(block.addedRegions) do
		if region.SetUp == QuestObjectiveItemButtonMixin.SetUp then SkinItemButton(region) end
		if canRaise and region.SetFrameLevel and region:GetFrameLevel() ~= level then region:SetFrameLevel(level) end
	end
end

local function HookBlock(block)
	if block.__buiHooked then return end
	block.__buiHooked = true
	if block.AddPOIButton then Hook(block, 'AddPOIButton', PlaceQuestButton) end
	if block.SetStringText then Hook(block, 'SetStringText', OnSetStringText) end
	if block.UpdateHighlight then Hook(block, 'UpdateHighlight', PaintBlock) end
	block:HookScript('OnMouseDown', function() menuQuestID = block.poiQuestID or block.id end)
	PaintBlock(block)
end

-- fonts change the size of a block, so those go on even while the tracker is out of sight
local function SkinBlockFonts(block)
	SkinTitle(block)
	if not block.usedLines then return end
	for _, line in pairs(block.usedLines) do SkinText(line.Text, 'line', objectiveWraps, WrapsObjectives()) end
end

local function SkinBlock(block)
	if IsOffScreen() then return SkinBlockFonts(block) end

	SkinBlockRegions(block)
	HideTexture(block.HeaderGlow)
	SkinTitle(block)
	if block.usedLines then
		for _, line in pairs(block.usedLines) do SkinLine(line, WrapsObjectives()) end
	end
	SkinQuestButton(block.poiButton)
	ApplyGlyph(block)
	HookBlock(block)
end

function Tracker.SkinSkippedBlocks()
	if not Enabled() then return end
	EachBlock(SkinBlock)
	EachBlock(PaintBlock)
	UpdateSections()
end

-- text too long for the stage shrinks in small steps until it fits
function Scenario.FitStageText(stage)
	if stashScale then return end
	local percent = 100
	stage:SetTextScale(1)
	while stage:IsTruncated() and percent > 70 do
		percent = percent - 5
		stage:SetTextScale(percent / 100)
	end
end

function Scenario.HeaderOverhang(widget, bottom)
	local lowest = bottom
	for _, key in ipairs({ 'SpellContainer', 'CurrencyContainer', 'RewardFrame' }) do
		local child = widget[key]
		if child and child:IsShown() then lowest = math.min(lowest, child:GetBottom() or lowest) end
	end
	return lowest < bottom and bottom - lowest + 4 or 0
end

function Scenario.FitHeaderBackdrop(widget)
	local bottom = widget:GetBottom()
	if not bottom then return false end

	local backdrop = barBackdrops[widget]
	local overhang = Scenario.HeaderOverhang(widget, bottom)
	if backdrop.overhang == overhang then return true end
	backdrop.overhang = overhang
	backdrop:ClearAllPoints()
	backdrop:SetPoint('TOPLEFT', widget, 'TOPLEFT', BACKDROP_INSET, -BACKDROP_INSET)
	backdrop:SetPoint('BOTTOMRIGHT', widget, 'BOTTOMRIGHT', -BACKDROP_INSET, BACKDROP_INSET - overhang)
	return true
end

function Scenario.SkinHeader(widget)
	if not barBackdrops[widget] then NewBackdrop(widget) end
	if not Scenario.FitHeaderBackdrop(widget) then
		C_Timer.After(0, function() Scenario.FitHeaderBackdrop(widget) end)
	end
	ApplyFont(widget.HeaderText, 'title')
	widget.HeaderText:SetTextColor(Color('title'))

	local timerBar = widget.TimerBar
	if not timerBar then return end
	SkinBar(timerBar)
	timerBar:SetStatusBarTexture(FLAT_TEXTURE)
	PaintTimerBar(timerBar)
	ApplyFont(widget.Timer.Text, 'timer')
end

function Scenario.ApplyHeader(widget)
	Scenario.headers[widget] = true
	local alpha = Enabled() and 0 or 1
	widget.Frame:SetAlpha(alpha)
	widget.ThemeOverlay:SetAlpha(alpha)
	widget.DecorationBottomLeft:SetAlpha(alpha)
	if Enabled() then Scenario.SkinHeader(widget) end
	if barBackdrops[widget] then barBackdrops[widget]:SetShown(Enabled() and widget:IsShown()) end
end

function Scenario.ApplyHeaders()
	for widget in pairs(Scenario.headers) do Scenario.ApplyHeader(widget) end
end

function Scenario.FindHeaders()
	local widgets = ScenarioObjectiveTracker.StageBlock.WidgetContainer.widgetFrames
	if not widgets then return end
	for _, widget in pairs(widgets) do
		if not Scenario.headers[widget] and widget.Frame and widget.HeaderText then
			Scenario.headers[widget] = true
			Hook(widget, 'Setup', Scenario.ApplyHeader)
		end
	end
	Scenario.ApplyHeaders()
end

function Scenario.StageTextBottom(stageBlock)
	local lowest
	for _, text in ipairs({ stageBlock.Stage, stageBlock.Name, stageBlock.CompleteLabel }) do
		if text:IsShown() and (text:GetText() or '') ~= '' then
			local bottom = text:GetBottom()
			if bottom and (not lowest or bottom < lowest) then lowest = bottom end
		end
	end
	return lowest
end

function Scenario.FitStageBackdrop(stageBlock)
	local top = stageBlock:GetTop()
	if not top then return false end

	local height = stageBlock:GetHeight()
	local textBottom = Scenario.StageTextBottom(stageBlock)
	if textBottom then height = math.min(height, top - textBottom + 8) end
	height = math.floor(height + 0.5)

	local backdrop = barBackdrops[stageBlock]
	if backdrop.fittedHeight == height then return true end
	backdrop.fittedHeight = height
	backdrop:ClearAllPoints()
	backdrop:SetPoint('TOPLEFT', stageBlock, 'TOPLEFT', BACKDROP_INSET, -BACKDROP_INSET)
	backdrop:SetPoint('TOPRIGHT', stageBlock, 'TOPRIGHT', -BACKDROP_INSET, -BACKDROP_INSET)
	backdrop:SetHeight(math.max(1, height - BACKDROP_INSET * 2))
	return true
end

function Scenario.SyncStage(stageBlock)
	local backdrop = barBackdrops[stageBlock]
	local parent = stageBlock:GetParent()
	if backdrop:GetParent() ~= parent then
		backdrop:SetParent(parent)
		backdrop:SetFrameLevel(math.max(0, stageBlock:GetFrameLevel() - 1))
	end

	local isShown = Enabled() and stageBlock:IsShown() and not stageBlock.widgetSetID
	backdrop:SetShown(isShown)
	if not isShown or Scenario.FitStageBackdrop(stageBlock) then return end
	C_Timer.After(0, function()
		if backdrop:IsShown() then Scenario.FitStageBackdrop(stageBlock) end
	end)
end

function Scenario.SkinStage()
	local stageBlock = ScenarioObjectiveTracker.StageBlock
	if stageBlock.__buiSkinned then return end
	stageBlock.__buiSkinned = true

	HideTexture(stageBlock.NormalBG)
	HideTexture(stageBlock.ThemeOverlay)
	HideTexture(stageBlock.FinalBG)
	HideTexture(stageBlock.GlowTexture)

	NewBackdrop(stageBlock)
	stageBlock:HookScript('OnShow', Scenario.SyncStage)
	stageBlock:HookScript('OnHide', Scenario.SyncStage)
	Hook(stageBlock, 'UpdateWidgetRegistration', Scenario.SyncStage)
	Hook(stageBlock, 'SetupStageTransition', Scenario.SyncStage)
	Scenario.SyncStage(stageBlock)

	ApplyFont(stageBlock.Stage, 'header')
	ApplyFont(stageBlock.Name, 'title')
	ApplyFont(stageBlock.CompleteLabel, 'header')
	stageBlock.Stage:SetTextColor(Color('title'))
	stageBlock.Name:SetTextColor(Color('title'))
	Hook(stageBlock.Stage, 'ScaleTextToFit', Scenario.FitStageText)
	Scenario.FitStageText(stageBlock.Stage)
end

local function ApplyFonts()
	fontGeneration = fontGeneration + 1
	for fontString, entry in pairs(fontStrings) do ApplyFont(fontString, entry.role) end
	RequestLayout()
	for header in pairs(sectionCounts) do PlaceSectionCount(header) end
	ApplyCardStyle()
	List.Refresh()
end

local function RestoreFont(fontString, entry)
	if entry.font then Pixel.SetPlainFont(fontString, entry.font, entry.size, entry.flags) end
	fontString:SetShadowOffset(entry.shadowX, entry.shadowY)
	entry.generation = nil
end

local function HookTracker(tracker)
	Hook(tracker, 'BeginLayout', Stash.GrowForLayout)
	Hook(tracker, 'EndLayout', Stash.ShrinkAfterLayout)
	Hook(tracker, 'AddBlock', function(_, block) SkinBlock(block) end)
	Hook(tracker, 'GetProgressBar', function(_, key) SkinBar(tracker.usedProgressBars[key].Bar, true) end)
	Hook(tracker, 'GetTimerBar', function(_, key) SkinBar(tracker.usedTimerBars[key].Bar) end)
	Hook(tracker, 'OnBlockHeaderLeave', Tracker.HideTip)
	Hook(tracker, 'SetHeader', function() PlaceSectionCount(tracker.Header) end)
end

local function Repaint()
	ApplyCardStyle()
	PaintRules()
	PaintHeaders()
	List.Refresh()
end

local function Install(trackerFrame)
	MapBlizzardStyles()
	Hook(UIWidgetTemplateScenarioHeaderDelvesMixin, 'Setup', Scenario.ApplyHeader)
	Hook(UIWidgetTemplateScenarioHeaderTimerMixin, 'Setup', Scenario.ApplyHeader)
	Hook(UIWidgetTemplateScenarioHeaderCurrenciesAndBackgroundMixin, 'Setup', Scenario.ApplyHeader)
	AddMenuButtons()
	EventRegistry:RegisterCallback('OnQuestBlockHeader.OnEnter', Guard(OnQuestTitleEnter), context)

	Hook(trackerFrame, 'Init', WriteTitle)
	Hook(trackerFrame, 'Update', UpdateSections)
	Hook(ObjectiveTrackerManager, 'ShowRewardsToast', Dock.PlaceToast)
	CreateCard(trackerFrame)
	EachTracker(HookTracker)

	for _, event in ipairs(QUEST_EVENTS) do BUI.Events:Register(event, 'Skinning.TrackerQuestCache', Guard(RefreshQuestsSoon)) end
	BUI.Events:Register('QUEST_WATCH_UPDATE', 'Skinning.TrackerProgress', Guard(OnQuestProgress))
	BUI.Events:Register('ZONE_CHANGED_NEW_AREA', 'Skinning.TrackerItemKey', Guard(QuestItem.Update))
	BUI.Events:Register('BAG_UPDATE_COOLDOWN', 'Skinning.TrackerItemCooldown', Guard(QuestItem.UpdateCooldown))
	Painter.OnRepaint('Skin.ObjectiveTracker', Guard(Repaint))
end

local function SkinTracker(trackerFrame)
	isSkinned = true
	Scenario.FindHeaders()
	Scenario.SkinStage()
	SkinHeader(trackerFrame.Header, true)
	EachTracker(function(tracker) SkinHeader(tracker.Header) end)
	trackerFrame.NineSlice:SetAlpha(0)
	HideTextures(trackerFrame.NineSlice)

	for _, part in ipairs(ownParts) do part:Show() end
	for bar, backdrop in pairs(barBackdrops) do backdrop:SetShown(bar:IsShown()) end
	for button in pairs(questButtons) do button:SetScale(QuestButtonScale(button)) end
	for _, texture in ipairs(hiddenTextures) do KeepHidden(texture) end
	for icon in pairs(checkIcons) do ShowCheck(icon, icon:GetAtlas()) end
	for bar in pairs(thinBarHeights) do ThinBar(bar) end
	Scenario.SyncStage(ScenarioObjectiveTracker.StageBlock)

	ApplyQuestIcons()
	ApplyDashes()
	ApplyWraps()
	ApplyFonts()
	UpdateSections()
	PaintRules()
	PaintHeaders()
	ApplyColors()
	PlaceCard()
	SyncCard()
	ApplyHeaderRow()
	Tracker.Sync()
	RefreshQuestsSoon()
	List.Sync()
end

local function RestoreTracker()
	if not isSkinned then return end
	isSkinned = false

	for _, part in ipairs(ownParts) do part:Hide() end
	for _, backdrop in pairs(barBackdrops) do backdrop:Hide() end
	card:Hide()
	for button in pairs(questButtons) do
		button:SetScale(1)
		button:ClearAllPoints()
	end
	for _, texture in ipairs(hiddenTextures) do RestoreTexture(texture) end
	for icon in pairs(checkIcons) do RestoreCheck(icon) end
	for fontString, entry in pairs(fontStrings) do RestoreFont(fontString, entry) end
	for text, color in pairs(headerColors) do text:SetTextColor(unpack(color)) end
	LineCounts.Restore()
	for bar, height in pairs(thinBarHeights) do RestoreThinBar(bar, height) end

	ObjectiveTrackerFrame.NineSlice:SetAlpha(ObjectiveTrackerManager.backgroundAlpha)
	ApplyWraps()
	ApplyHeaderRow()
	Tracker.HideTip()
	Scenario.ApplyHeaders()
	ApplyQuestIcons()
	ApplyDashes()
	Tracker.Sync()
	EachBlock(RestoreBlockColors)
	QuestItem.Update()
	List.Sync()
end

context.Window('ObjectiveTrackerFrame', { install = Install, skin = SkinTracker })
context.OnDisable(RestoreTracker)

BUI.Visibility.OnPetBattle('ObjectiveTracker', function(isActive)
	if not stashScale and Enabled() then ObjectiveTrackerFrame:SetAlpha(isActive and 0 or 1) end
end)

local function Value(from, key)
	return function() return from[key] end
end

local function OnUnlessOff(from, key)
	return function() return from[key] ~= false end
end

local function OffUnlessOn(from, key)
	return function() return from[key] == true end
end

local function BuildBoards(ui, parent, width)
	local settings = Settings()
	local factory = BUI.FactoryOf(settings)

	local function Store(key, apply)
		return function(value)
			settings[key] = value
			if apply then apply() end
		end
	end

	local function Switch(label, key, apply)
		return { label = label, get = OffUnlessOn(settings, key), set = Store(key, apply), default = OffUnlessOn(factory, key) }
	end

	local function TextColor(label, key)
		local function Read(from)
			return function()
				local color = from.colors[key]
				return color[1], color[2], color[3], 1
			end
		end
		return { kind = 'swatch', label = label, get = Read(settings), default = Read(factory), set = function(red, green, blue)
			settings.colors[key] = { red, green, blue }
		end }
	end

	local function LineColor(tooltip, key, role)
		return {
			kind = 'swatch',
			tooltip = tooltip,
			opacity = true,
			get = function() return PickedColor(settings[key], role) end,
			set = function(red, green, blue, alpha) settings[key] = { red, green, blue, alpha } end,
			default = function() return PickedColor(factory[key], role) end,
		}
	end

	local function CardColor(from)
		return function()
			local red, green, blue = CardTint(from, settings.cardTexture == FLAT_CARD)
			return red, green, blue, 1
		end
	end

	-- counted from the top right corner, the side it doesn't grow from
	local function Distance(label, axis, room)
		return BUI.OptionsKit.Pixels({
			label = label, min = 0, max = room, step = 1,
			disabled = function() return Placement.Spot() == nil end,
			get = function()
				local spot = Placement.Spot()
				return spot and -spot[axis]
			end,
			set = function(distance) Placement.Nudge(axis, -distance) end,
		})
	end

	local function SoundName(from)
		return function() return from.completionSound or 'None' end
	end

	local function NewBoard(title, description)
		return BUI.ResetLinkBoard(ui, ui.Board(parent, width, { title = title, description = description }), 'Reset all')
	end

	local fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	table.insert(fonts, 1, { value = WINDOW_FONT, text = 'Window font' })
	local textures = BUI.BuildTextureDropdownItems()
	table.insert(textures, 1, { value = FLAT_CARD, text = 'Flat' })

	local wrapTitles = Switch('Single-line titles', 'singleLineTitles', ApplyWraps)
	wrapTitles.separator = true

	local text = NewBoard('Text', 'The font on quest titles and objectives, and the colors they use.')
	text:AddTools('Font', 'Typeface, size, outline and line wrapping', {
		{ icon = 'text', tooltip = 'Font, size, outline and wrapping', title = 'Font', options = {
			{ label = 'Font', entries = fonts, get = Value(settings, 'font'), set = Store('font'), default = Value(factory, 'font') },
			{ label = 'Size', min = 8, max = 16, step = 1, get = Value(settings, 'fontSize'), set = Store('fontSize'), default = Value(factory, 'fontSize') },
			Switch('Outlined text', 'fontOutline'),
			wrapTitles,
			Switch('Single-line objectives', 'singleLineObjectives', ApplyWraps),
		} },
	}, Guard(ApplyFonts))
	text:AddTools('Colors', "Your own colors for quests and objectives, off keeps Blizzard's", {
		{ icon = 'palette', tooltip = 'Pick the colors', title = 'Colors', options = {
			TextColor('Quest title', 'title'),
			TextColor('Title on hover', 'hover'),
			TextColor('Objective', 'objective'),
			TextColor('Completed objective', 'completed'),
			TextColor('Ready to turn in', 'ready'),
			TextColor('Time left', 'timeLeft'),
		} },
		{ get = OnUnlessOff(settings, 'customColors'), set = Store('customColors'), default = OnUnlessOff(factory, 'customColors') },
	}, Guard(ApplyColors))

	local panel = NewBoard('Panel', 'The dark card behind the tracker and the lines inside it.')
	panel:AddTools('Background', 'Texture, tint and opacity', {
		{ kind = 'swatch', tooltip = 'Background color', get = CardColor(settings), default = CardColor(factory), set = function(red, green, blue)
			settings.cardTextureColor = { red, green, blue }
		end },
		{ entries = textures, get = Value(settings, 'cardTexture'), set = Store('cardTexture'), default = Value(factory, 'cardTexture') },
		{ tooltip = 'Opacity', title = 'Background', options = {
			{ label = 'Opacity', min = 0, max = 100, step = 1, get = Value(settings, 'cardOpacity'), set = Store('cardOpacity'), default = Value(factory, 'cardOpacity') },
		} },
	}, ApplyCardStyle)
	panel:AddTools('Lines', 'Border and separator colors, the switch shows the border', {
		LineColor('Border color', 'cardBorderColor', 'skinBorder'),
		LineColor('Separator color', 'separatorColor', 'skinLine'),
		{ get = OnUnlessOff(settings, 'cardBorder'), set = Store('cardBorder'), default = OnUnlessOff(factory, 'cardBorder') },
	}, function()
		ApplyCardStyle()
		PaintRules()
	end)

	panel:AddTools('Position', 'How far it sits from the edge of the screen, you can also drag it by its header', {
		BUI.OptionsKit.Position({
			Distance('From the right', 'x', UIParent:GetWidth()),
			Distance('From the top', 'y', UIParent:GetHeight()),
		}),
	})

	local quests = NewBoard('Quests', 'What the tracker shows and how it tells you about progress.')
	quests:AddSwitch('Objectives header', OnUnlessOff(settings, 'showHeaderRow'), Store('showHeaderRow', ApplyHeaderRow), 'The Objectives title row above the list')
	quests:AddSwitch('Compact list', OnUnlessOff(settings, 'questList'), Store('questList', function()
		List.Sync()
		Tracker.Sync()
	end), 'One line per quest, the quest you follow on top')
	quests:AddSwitch('Quest type icons', OnUnlessOff(settings, 'showQuestIcons'), Store('showQuestIcons', ApplyQuestIcons), 'A small mark for campaign, repeating and crafting')
	quests:AddSwitch('Quest tooltips', OnUnlessOff(settings, 'questTooltip'), Store('questTooltip'), 'Quest details when you hover a quest')
	quests:AddSwitch('Completion messages', OffUnlessOn(settings, 'completionMessage'), Store('completionMessage'), 'Say on screen when an objective or quest is done')
	quests:AddSwitch('Hide the tracker', OffUnlessOn(settings, 'trackerHidden'), Store('trackerHidden', function()
		Tracker.Sync()
		List.Sync()
	end), 'Hide the objective tracker completely')
	quests:AddTools('Completion sound', 'Plays when a quest is ready to turn in', {
		{ entries = BUI.BuildSoundDropdownItems(), get = SoundName(settings), set = Store('completionSound'), default = SoundName(factory) },
		{ icon = 'play', tooltip = 'Hear it', onClick = function() BUI.PlaySoundByName(settings.completionSound) end },
	})
	quests:AddTools('Quest item', "A key for your closest quest's item, the switch adds a button you can drag", {
		{ kind = 'custom', build = function(row) return QuestItem.BuildKeyPicker(ui, row) end },
		{ icon = 'reset', tooltip = 'Put the button back where it started', onClick = QuestItem.Reset },
		{ get = OffUnlessOn(settings, 'showQuestItemButton'), set = Store('showQuestItemButton') },
	}, QuestItem.Update)

	return { text, panel, quests }
end

context.info.buildBoards = BuildBoards
