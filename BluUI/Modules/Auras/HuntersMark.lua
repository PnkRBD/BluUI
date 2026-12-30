local _, BUI = ...

local Auras = BUI.Auras
local Engine = BUI.AuraEngine
local Events = BUI.Events
local Pixel = BUI.Pixel

local HuntersMark = {}
Auras.HuntersMark = HuntersMark

local EVENT_KEY = 'HuntersMark'
local SPELL = 257284
local WINDOW = { width = 420, height = 60 }
local TARGET = { 'target' }

local EVENTS = {
	'PLAYER_REGEN_DISABLED', 'PLAYER_REGEN_ENABLED', 'PLAYER_UPDATE_RESTING', 'ZONE_CHANGED_NEW_AREA',
	'GROUP_ROSTER_UPDATE', 'PLAYER_DEAD', 'PLAYER_ALIVE', 'PLAYER_UNGHOST',
}

local isHunter = select(2, UnitClass('player')) == 'HUNTER'

local frame, window
local text, icon, pulse
local targetDead

local function GetDB() return BUI.GetDB().auras end

-- reads markPosX and friends as posX
local place = BUI.Anchor.PrefixedSettings(GetDB, 'mark')
function HuntersMark.Spot() return place end

local function NeedsMark()
	local db = GetDB()
	if UnitIsDeadOrGhost('player') then return false end
	if db.markCombatOnly and not InCombatLockdown() then return false end
	if db.markGroupOnly and not IsInGroup() then return false end
	if db.markHideInTown and BUI.Tools.IsInTown() then return false end
	return UnitExists('target') and UnitCanAttack('player', 'target') and not UnitIsDeadOrGhost('target')
end

local function Update()
	window.callout:SetShown(HuntersMark.IsPlacing() or NeedsMark())
end

local UpdateSoon = BUI.Dispatcher.New(Update)

local function OnTarget()
	targetDead = UnitIsDeadOrGhost('target')
	if not HuntersMark.IsPlacing() then Engine.WatchMissing(window, TARGET) end
	Update()
end

local function OnTargetHealth()
	local dead = UnitIsDeadOrGhost('target')
	if dead == targetDead then return end
	targetDead = dead
	UpdateSoon()
end

local function BuildCallout()
	window = Engine.NewMissingWindow(frame, SPELL, 'HARMFUL')
	window:SetAllPoints()
	window.callout:SetSize(WINDOW.width, WINDOW.height)

	text = window.callout:CreateFontString(nil, 'OVERLAY')
	text:SetJustifyH('CENTER')

	icon = window.callout:CreateTexture(nil, 'ARTWORK')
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
	BuildCallout()
	frame.icon, frame.text = icon, text
	BUI.Dragging.MakeAnchoredAlert(frame, {
		settings = HuntersMark.Spot,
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
	if not frame then return end
	Engine.StopMissing(window)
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
	if HuntersMark.IsPlacing() then Engine.StopMissing(window) end
	OnTarget()
end

Auras.Add('markWarning', HuntersMark, { settings = 'auras', key = 'markLocked' })

BUI.Anchor.Follow('Auras.Mark', function() return GetDB().markWarning and frame end, HuntersMark.Spot)
