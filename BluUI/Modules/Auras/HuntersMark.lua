local _, BUI = ...

local Auras = BUI.Auras
local Events = BUI.Events
local Pixel = BUI.Pixel

local HuntersMark = {}
Auras.HuntersMark = HuntersMark

local EVENT_KEY = 'HuntersMark'
local SPELL = 257284
local WINDOW = { width = 420, height = 60 }
-- the container is 1 wide while the target has no mark and SLIDE wide once it does
local SLIDE = 10000
local EMPTY_WIDTH = 1
local GAP = 2

local EVENTS = {
	'PLAYER_REGEN_DISABLED', 'PLAYER_REGEN_ENABLED', 'PLAYER_UPDATE_RESTING', 'ZONE_CHANGED_NEW_AREA',
	'GROUP_ROSTER_UPDATE', 'PLAYER_DEAD', 'PLAYER_ALIVE', 'PLAYER_UNGHOST',
}

local isHunter = select(2, UnitClass('player')) == 'HUNTER'

local frame, clip, container
local callout, text, icon, pulse
local tracking, wantsTracking = false, false
local targetDead

local function GetDB() return BUI.GetDB().auras end

-- reads markPosX and friends as posX
local place = BUI.Anchor.PrefixedSettings(GetDB, 'mark')
local function Place() return place end

local function NeedsMark()
	local db = GetDB()
	if UnitIsDeadOrGhost('player') then return false end
	if db.markCombatOnly and not InCombatLockdown() then return false end
	if db.markGroupOnly and not IsInGroup() then return false end
	if db.markHideInTown and BUI.Tools.IsInTown() then return false end
	return UnitExists('target') and UnitCanAttack('player', 'target') and not UnitIsDeadOrGhost('target')
end

local function Update()
	callout:SetShown(not GetDB().markLocked or NeedsMark())
end

local UpdateSoon = BUI.Dispatcher.New(Update)

local function OnTarget()
	targetDead = UnitIsDeadOrGhost('target')
	if tracking then container:UpdateAllAuras() end
	Update()
end

local function OnTargetHealth()
	local dead = UnitIsDeadOrGhost('target')
	if dead == targetDead then return end
	targetDead = dead
	UpdateSoon()
end

local function BindContainer()
	if not container or tracking == wantsTracking then return end
	tracking = wantsTracking
	if tracking then
		container:Show()
		BUI.AuraEngine.BindUnit(container, 'target')
	else
		BUI.AuraEngine.BindUnit(container, nil)
		container:Hide()
	end
end

local function SetTracking(wanted)
	wantsTracking = wanted
	Events:AfterCombat(BindContainer, 'Auras.MarkBind')
end

-- target auras can be secret, so we never ask. the mark makes the container
-- wide and that pushes the callout out of the window
local function BuildContainer()
	clip = CreateFrame('Frame', nil, frame)
	clip:SetAllPoints()
	clip:SetClipsChildren(true)
	clip:EnableMouse(false)
	clip._buiSkipMouseWalk = true

	container = BUI.AuraEngine.NewContainer(clip, true, 1)
	container:SetPoint('TOPRIGHT', clip, 'TOPLEFT', -GAP, 0)
	container:SetFlowLayoutAnchorPoint('TOPLEFT')
	container:EnableMouse(false)
	container:SetUnit('target')
	container:AddAuraGroup('markMissing', 'HARMFUL', {
		maxFrameCount = 1,
		candidateFilters = { includeSpellIDs = { [SPELL] = true } },
		layout = { elementWidth = SLIDE, elementHeight = WINDOW.height },
		initializeFrame = function(button)
			button:SetAlpha(0)
			button:EnableMouse(false)
		end,
	})
	BUI.AuraEngine.BindUnit(container, nil)
	container:Hide()
end

local function BuildCallout()
	callout = CreateFrame('Frame', nil, clip, 'DisableUntrustedLayoutScriptsTemplate')
	callout:SetSize(WINDOW.width, WINDOW.height)
	callout:SetFrameLevel(clip:GetFrameLevel() + 5)
	callout:EnableMouse(false)

	text = callout:CreateFontString(nil, 'OVERLAY')
	text:SetJustifyH('CENTER')

	icon = callout:CreateTexture(nil, 'ARTWORK')
	icon:SetTexture(C_Spell.GetSpellTexture(SPELL))
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	pulse = icon:CreateAnimationGroup()
	pulse:SetLooping('BOUNCE')
	local fade = pulse:CreateAnimation('Alpha')
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.4)
	fade:SetDuration(0.5)
end

local function Build()
	frame = CreateFrame('Frame', 'BUI_MarkWarning', UIParent)
	frame:SetSize(WINDOW.width, WINDOW.height)
	frame:SetFrameStrata('HIGH')
	frame:SetFrameLevel(98)
	frame:Hide()
	BuildContainer()
	BuildCallout()
	BUI.Dragging.MakeAnchoredAlert(frame, {
		settings = Place,
		isLocked = function() return GetDB().markLocked end,
		onRightClick = function() HuntersMark.SetLocked(true) end,
	})
end

local function Style()
	local db = GetDB()
	local color = db.markColor
	Pixel.ApplyFont(text, db.markFontSize, BUI.GetFontByName(db.markFont))
	text:SetText(db.markText)
	text:SetTextColor(color.r, color.g, color.b, color.a)
	icon:SetSize(db.markIconSize, db.markIconSize)

	local iconOnly = db.markShowIcon and db.markIconOnly
	icon:SetShown(db.markShowIcon)
	text:SetShown(not iconOnly)
	icon:ClearAllPoints()
	text:ClearAllPoints()
	if iconOnly then
		icon:SetPoint('CENTER')
	elseif db.markShowIcon then
		text:SetPoint('CENTER', math.floor(db.markIconSize / 2) + 3, 0)
		icon:SetPoint('RIGHT', text, 'LEFT', -6, 0)
	else
		text:SetPoint('CENTER')
	end
	if db.markPulse and db.markShowIcon then pulse:Play() else pulse:Stop() end

	callout:ClearAllPoints()
	if db.markLocked then
		callout:SetPoint('TOPLEFT', container, 'TOPLEFT', GAP + EMPTY_WIDTH, 0)
	else
		callout:SetPoint('TOPLEFT')
	end
end

local function WatchEvents()
	Events:Register('PLAYER_TARGET_CHANGED', EVENT_KEY, OnTarget)
	Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, OnTarget)
	Events:RegisterUnit('UNIT_HEALTH', 'target', EVENT_KEY, OnTargetHealth)
	Events:RegisterUnit('UNIT_FACTION', 'target', EVENT_KEY, UpdateSoon)
	Events:RegisterUnit('UNIT_TARGETABLE_CHANGED', 'target', EVENT_KEY, UpdateSoon)
	for _, event in ipairs(EVENTS) do Events:Register(event, EVENT_KEY, UpdateSoon) end
end

function HuntersMark.Disable()
	Events:UnregisterAll(EVENT_KEY)
	SetTracking(false)
	if not frame then return end
	frame:Hide()
	pulse:Stop()
end

function HuntersMark.Refresh()
	local db = GetDB()
	if not isHunter or not db.markWarning then return HuntersMark.Disable() end
	if not frame then
		if InCombatLockdown() then
			Events:AfterCombat(HuntersMark.Refresh, 'Auras.MarkBuild')
			return
		end
		Build()
	end

	Style()
	BUI.Anchor.ApplyPosition(frame, place)
	BUI.Dragging.SetLocked(frame, db.markLocked)
	WatchEvents()
	frame:Show()
	SetTracking(db.markLocked)
	Update()
end

Auras.Add('markWarning', HuntersMark, { settings = 'auras', key = 'markLocked' })

BUI.Anchor.Follow('Auras.Mark', function() return GetDB().markWarning and frame end, Place)
