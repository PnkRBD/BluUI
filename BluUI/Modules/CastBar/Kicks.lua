local _, BUI = ...

local CastBar = BUI.CastBar
local Pixel = BUI.Pixel

local UnitCanAttack = UnitCanAttack
local EvaluateColorValueFromBoolean = C_CurveUtil.EvaluateColorValueFromBoolean
local IsSecret = BUI.Tools.IsSecretValue

local WHITE = 'Interface\\Buttons\\WHITE8X8'
local POLL = { key = 'CastBar.Kicks', seconds = 0.1 }
local EVENT_KEY = 'CastBar.Kicks'
local PET_BOOK = Enum.SpellBookSpellBank.Pet
local CLASS_KICKS = {
	DEATHKNIGHT = { 47528 },
	DEMONHUNTER = { 183752 },
	DRUID = { 106839, 78675, 38675 },
	EVOKER = { 351338 },
	HUNTER = { 147362, 187707 },
	MAGE = { 2139 },
	MONK = { 116705 },
	PALADIN = { 96231, 31935 },
	PRIEST = { 15487 },
	ROGUE = { 1766 },
	SHAMAN = { 57994 },
	WARLOCK = { 89766, 119910, 132409, 1276467, 19647, 115781, 119909 },
	WARRIOR = { 6552 },
}

local playerClass = select(2, UnitClass('player'))
local classKicks = CLASS_KICKS[playerClass]
local knownKicks = {}
local cooldowns = {}
local tracked = {}
-- combat hides the real cooldown, this is our own guess for the "kick soon" voice
local kickReadyAt = 0

local function ReadCooldowns()
	for index, spellID in ipairs(knownKicks) do
		cooldowns[index] = C_Spell.GetSpellCooldownDuration(spellID, true)
	end
end

local function IsReady(cooldown)
	return not cooldown or cooldown:IsZero()
end

local function IsKnownTrue(value)
	return not IsSecret(value) and value
end

local function SetPolling()
	BUI.Scheduler.SetUpdateEnabled(POLL.key, #knownKicks > 0 and next(tracked) ~= nil)
end

local function EmptyBar(castbar)
	local bar = CreateFrame('StatusBar', nil, castbar)
	bar:SetStatusBarTexture(WHITE)
	bar:GetStatusBarTexture():SetAlpha(0)
	return bar
end

-- cooldowns are secret in combat, so two empty bars end to end find the spot for the line:
-- the first is as long as the cast so far, the second as long as the cooldown left
function CastBar.AddKickMarks(castbar)
	local kick = {
		readyFills = {},
		lockedFill = castbar:CreateTexture(nil, 'ARTWORK', nil, 4),
		window = castbar:CreateTexture(nil, 'ARTWORK', nil, 5),
		line = castbar:CreateTexture(nil, 'OVERLAY', nil, 6),
		castSoFar = EmptyBar(castbar),
		cooldownLeft = EmptyBar(castbar),
	}
	kick.castSoFar:SetAllPoints(castbar)

	local mask = castbar:CreateMaskTexture()
	mask:SetTexture(WHITE, 'CLAMPTOBLACKADDITIVE', 'CLAMPTOBLACKADDITIVE')
	mask:SetAllPoints(castbar)
	for _, mark in ipairs({ kick.window, kick.line }) do
		mark:SetTexture(WHITE)
		mark:AddMaskTexture(mask)
		mark:Hide()
	end

	castbar.kick = kick
	castbar.PostCastInterruptible = CastBar.RetimeKicks
	castbar.PostCastUpdate = CastBar.RetimeKicks
end

local function StretchMark(mark, castbar, near, edge, far)
	mark:ClearAllPoints()
	mark:SetPoint('TOP', castbar, 'TOP')
	mark:SetPoint('BOTTOM', castbar, 'BOTTOM')
	mark:SetPoint(near, edge, far)
end

-- the kick preview uses this too
function CastBar.PlaceKickMarks(castbar, settings, drains)
	local kick = castbar.kick
	local near, far = 'LEFT', 'RIGHT'
	if drains then near, far = far, near end
	kick.castSoFar:SetReverseFill(drains)
	kick.cooldownLeft:SetReverseFill(drains)
	kick.cooldownLeft:SetSize(castbar:GetSize())

	local cooldownEdge = kick.cooldownLeft:GetStatusBarTexture()
	StretchMark(kick.cooldownLeft, castbar, near, kick.castSoFar:GetStatusBarTexture(), far)
	StretchMark(kick.line, castbar, near, cooldownEdge, far)
	StretchMark(kick.window, castbar, near, cooldownEdge, far)
	kick.window:SetPoint(far, castbar, far)

	kick.line:SetColorTexture(unpack(settings.interruptTickColor))
	kick.line:SetWidth(Pixel.PixelSize(settings.interruptTickWidth))
	kick.window:SetColorTexture(unpack(settings.interruptWindowColor))
end

local function CoverFill(cover, castbar, color)
	local fill = castbar:GetStatusBarTexture()
	cover:SetTexture(fill:GetTexture())
	cover:SetVertexColor(unpack(color))
	cover:SetAllPoints(fill)
end

local function PaintFills(castbar)
	local kick = castbar.kick
	local settings = kick.settings
	castbar:SetStatusBarColor(unpack(#knownKicks > 0 and settings.interruptOnCDColor or kick.color))
	for index = 1, #knownKicks do
		local readyFill = kick.readyFills[index] or castbar:CreateTexture(nil, 'ARTWORK', nil, 2)
		kick.readyFills[index] = readyFill
		CoverFill(readyFill, castbar, settings.interruptReadyColor)
	end
	CoverFill(kick.lockedFill, castbar, settings.interruptColor)
end

local function TimeMarks(castbar)
	local kick = castbar.kick
	kick.lockedFill:SetAlphaFromBoolean(castbar.notInterruptible, 1, 0)
	kick.fade = EvaluateColorValueFromBoolean(castbar.notInterruptible, 0, 1)

	local cooldown = knownKicks[1] and cooldowns[1]
	if not cooldown then return end
	local cast = castbar:GetTimerDuration()
	local length = cast:GetTotalDuration()
	kick.castSoFar:SetMinMaxValues(0, length)
	kick.castSoFar:SetValue(cast:GetElapsedDuration())
	kick.cooldownLeft:SetMinMaxValues(0, length)
	kick.cooldownLeft:SetValue(cooldown:GetRemainingDuration())
end

local function ShowReady(kick)
	for index, readyFill in ipairs(kick.readyFills) do
		readyFill:SetAlphaFromBoolean(index <= #knownKicks and IsReady(cooldowns[index]), 1, 0)
	end
end

local function FadeMarks(kick)
	local settings, cooldown = kick.settings, knownKicks[1] and cooldowns[1]
	kick.line:SetShown(cooldown and settings.interruptTick or false)
	kick.window:SetShown(cooldown and settings.interruptWindow or false)
	if not cooldown then return end

	-- once it hits zero it stays there for the rest of the cast
	kick.fade = EvaluateColorValueFromBoolean(cooldown:IsZero(), 0, kick.fade)
	kick.line:SetAlpha(kick.fade)
	kick.window:SetAlpha(kick.fade)
end

local function SpeakKick(castbar)
	local kick = castbar.kick
	local settings = kick.settings
	if kick.saidReady or #knownKicks == 0 or IsKnownTrue(castbar.notInterruptible) then return end

	if IsKnownTrue(IsReady(cooldowns[1])) then
		kick.saidReady = true
		if settings.interruptTTS then BUI.TTS.Speak(settings.interruptTTSText) end
		return
	end
	if kick.saidSoon or not settings.interruptTTSSoon then return end
	local left = kickReadyAt - GetTime()
	if left > 0 and left <= settings.interruptTTSSoonWindow then
		kick.saidSoon = true
		BUI.TTS.Speak(settings.interruptTTSSoonText)
	end
end

local function UpdateKicks(castbar)
	ShowReady(castbar.kick)
	FadeMarks(castbar.kick)
	SpeakKick(castbar)
end

function CastBar.RepaintKicks(castbar)
	if not tracked[castbar] then return end
	ReadCooldowns()
	PaintFills(castbar)
	CastBar.PlaceKickMarks(castbar, castbar.kick.settings, castbar.channeling == true)
	TimeMarks(castbar)
	UpdateKicks(castbar)
end

function CastBar.RetimeKicks(castbar)
	if not tracked[castbar] then return end
	ReadCooldowns()
	TimeMarks(castbar)
	FadeMarks(castbar.kick)
end

function CastBar.ForgetKicks(castbar)
	local kick = castbar.kick
	for _, readyFill in ipairs(kick.readyFills) do readyFill:SetAlpha(0) end
	kick.lockedFill:SetAlpha(0)
	kick.line:Hide()
	kick.window:Hide()
	tracked[castbar] = nil
	SetPolling()
end

function CastBar.TrackKicks(castbar, settings, color, unit)
	local attackable = UnitCanAttack('player', unit)
	if not IsSecret(attackable) and not attackable then
		CastBar.ForgetKicks(castbar)
		castbar:SetStatusBarColor(unpack(color))
		return
	end

	local kick = castbar.kick
	kick.settings, kick.color = settings, color
	kick.saidReady, kick.saidSoon = nil, nil
	tracked[castbar] = true
	SetPolling()
	CastBar.RepaintKicks(castbar)
end

BUI.Scheduler.RegisterUpdate(POLL.key, function()
	ReadCooldowns()
	for castbar in pairs(tracked) do
		if castbar:IsShown() then UpdateKicks(castbar) else CastBar.ForgetKicks(castbar) end
	end
end, POLL.seconds, false)

local function FindKnownKicks()
	local knownBefore = #knownKicks
	wipe(knownKicks)
	for _, spellID in ipairs(classKicks) do
		if C_SpellBook.IsSpellKnownOrInSpellBook(spellID) or C_SpellBook.IsSpellKnownOrInSpellBook(spellID, PET_BOOK) then
			knownKicks[#knownKicks + 1] = spellID
		end
	end
	if #knownKicks == knownBefore then return end
	SetPolling()
	for castbar in pairs(tracked) do CastBar.RepaintKicks(castbar) end
end

BUI.Events:Register('PLAYER_LOGIN', EVENT_KEY, FindKnownKicks)
BUI.Events:Register('SPELLS_CHANGED', EVENT_KEY, FindKnownKicks)
-- only demons kick for you
if playerClass == 'WARLOCK' then
	BUI.Events:Register('PET_BAR_UPDATE', EVENT_KEY, FindKnownKicks)
	BUI.Events:RegisterUnit('UNIT_PET', 'player', EVENT_KEY, FindKnownKicks)
end

BUI.Events:RegisterUnit('UNIT_SPELLCAST_SUCCEEDED', { 'player', 'pet' }, EVENT_KEY, function(_, _, _, spellID)
	if not tContains(classKicks, spellID) then return end
	local cooldown = GetSpellBaseCooldown(spellID)
	if cooldown and cooldown > 0 then kickReadyAt = GetTime() + cooldown / 1000 end
end)
