local _, BUI = ...

local Pixel = BUI.Pixel
local Events = BUI.Events
local BUILib = BUI.BUILibClient

local CombatLogging = {}
BUI.CombatLogging = CombatLogging

local DOT_SIZE = 12
local DOT_GAP = 5

-- which switch decides, by the kind of place. dungeons and scenarios go by difficulty
local SWITCHES = { raid = 'raids', arena = 'arenas', pvp = 'battlegrounds', party = 'otherDungeons' }
local DIFFICULTY_SWITCHES = {
	party = { [8] = 'mythicPlus', [23] = 'mythicPlus' },
	scenario = { [208] = 'delves' },
}

local indicator

local function Settings()
	return BUI.GetDB().combatLogging
end

local function WantsLog()
	local _, place, difficulty = GetInstanceInfo()
	local special = DIFFICULTY_SWITCHES[place]
	local switch = special and special[difficulty] or SWITCHES[place]
	return switch ~= nil and Settings()[switch]
end

local function Announce(active)
	if not Settings().chatMessage then return end
	if not active then
		BUI.Print('Combat logging |cffff4040OFF|r')
		return
	end
	local name, _, _, difficulty = GetInstanceInfo()
	if difficulty ~= '' then name = name .. ' - ' .. difficulty end
	BUI.Print(('Combat logging |cff40ff40ON|r (%s)'):format(name))
end

local function BuildDot()
	local dot = CreateFrame('Frame', nil, indicator)
	dot:SetSize(Pixel.Scale(DOT_SIZE), Pixel.Scale(DOT_SIZE))
	dot:SetPoint('LEFT')
	local fill = dot:CreateTexture(nil, 'ARTWORK')
	fill:SetTexture(BUILib.GetLibMedia('round6'))
	fill:SetVertexColor(1, 0.25, 0.25)
	fill:SetAllPoints()
	local edge = dot:CreateTexture(nil, 'ARTWORK', nil, 1)
	edge:SetTexture(BUILib.GetLibMedia('outline6'))
	edge:SetVertexColor(0, 0, 0)
	edge:SetAllPoints()

	local pulse = dot:CreateAnimationGroup()
	pulse:SetLooping('BOUNCE')
	local fade = pulse:CreateAnimation('Alpha')
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.1)
	fade:SetDuration(0.55)
	pulse:Play()
	return dot
end

local function LockIndicator()
	Settings().showAnchor = false
	CombatLogging.Refresh()
	BUI.NotifyModuleChange('combatLogging')
end

local function BuildIndicator()
	indicator = CreateFrame('Frame', 'BUI_CombatLogIndicator', UIParent)
	indicator:SetFrameStrata('MEDIUM')
	indicator:SetFrameLevel(10)
	indicator:SetClampedToScreen(true)
	indicator.text = indicator:CreateFontString(nil, 'OVERLAY')
	indicator.text:SetPoint('LEFT', BuildDot(), 'RIGHT', Pixel.Scale(DOT_GAP), 0)

	BUI.Dragging.MakeDraggable(indicator, {
		showHint = true,
		showUnlockedBg = true,
		isLocked = function() return not Settings().showAnchor end,
		onRightClick = LockIndicator,
		onPositionChanged = function(x, y)
			local settings = Settings()
			settings.posX, settings.posY = x, y
		end,
	})
end

-- edit mode asks for one that hangs on something, before it was ever shown
function CombatLogging.Place()
	if not indicator then return end

	local settings = Settings()
	indicator:ClearAllPoints()
	indicator:SetPoint('CENTER', settings.posX, settings.posY)
end

local function StyleIndicator()
	local text = indicator.text
	Pixel.ApplyFont(text, 13)
	text:SetText('LIVE')
	indicator:SetSize(Pixel.Scale(DOT_SIZE) + Pixel.Scale(DOT_GAP) + text:GetStringWidth(), Pixel.Scale(16))
	CombatLogging.Place()
	indicator:RefreshDragState()
end

local function UpdateIndicator()
	local settings = Settings()
	local isPlacing = settings.showAnchor or BUI.Dragging.HasSample('combatLogging')
	local shown = isPlacing or settings.showIndicator and C_ChatInfo.IsLoggingCombat()
	if shown and not indicator then
		BuildIndicator()
		StyleIndicator()
	end
	if indicator then indicator:SetShown(shown) end
end

local function TurnOnAdvanced()
	if Settings().advancedLogging and not C_CVar.GetCVarBool('advancedCombatLogging') then
		C_CVar.SetCVar('advancedCombatLogging', '1')
	end
end

local function StartLog(saved, logging)
	TurnOnAdvanced()
	-- already on means you started it
	if logging then return end
	LoggingCombat(true)
	if not saved.startedCombatLog then Announce(true) end
	saved.startedCombatLog = true
end

local function StopLog(saved, logging)
	if saved.startedCombatLog and logging then
		LoggingCombat(false)
		Announce(false)
	end
	saved.startedCombatLog = nil
end

local function ApplyLogging()
	-- saved, the log keeps running through a reload. LoggingCombat() goes quiet when you ask too often
	local saved, logging = BUI.db.global, C_ChatInfo.IsLoggingCombat()
	if Settings().enabled and WantsLog() then
		StartLog(saved, logging)
	else
		StopLog(saved, logging)
	end
	UpdateIndicator()
end

-- zoning in fires a bunch of these at once
local ApplySoon = BUI.Dispatcher.New(ApplyLogging)

local function Watch()
	local settings = Settings()
	Events:UnregisterAll('CombatLogging')
	if settings.enabled then
		for _, event in ipairs({ 'PLAYER_ENTERING_WORLD', 'ZONE_CHANGED_NEW_AREA', 'UPDATE_INSTANCE_INFO', 'CHALLENGE_MODE_START', 'PLAYER_DIFFICULTY_CHANGED' }) do
			Events:Register(event, 'CombatLogging', ApplySoon)
		end
	end
	if settings.showIndicator then Events:Register('PLAYER_REGEN_DISABLED', 'CombatLogging', UpdateIndicator) end
end

function CombatLogging.Refresh()
	if indicator then StyleIndicator() end
	Watch()
	ApplyLogging()
end

Events:OnLogin('CombatLogging', function()
	-- /combatlog and other addons flip it too
	hooksecurefunc('LoggingCombat', function(state)
		if state ~= nil then UpdateIndicator() end
	end)
	CombatLogging.Refresh()
end)
