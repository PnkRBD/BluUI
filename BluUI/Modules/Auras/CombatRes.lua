local _, BUI = ...

local Auras = BUI.Auras
local Events = BUI.Events
local Pixel = BUI.Pixel
local Tools = BUI.Tools

local CombatRes = {}
BUI.CombatRes = CombatRes

local EVENT_KEY = 'CombatRes'
-- every class can read the shared charges off this one
local REBIRTH = 20484
local TEXT_MARGIN = 2
local PREVIEW = { charges = 1, remaining = 272, duration = 600 }
local RAID_DIFFICULTIES = { [14] = true, [15] = true, [16] = true, [17] = true, [33] = true, [233] = true, [250] = true }
local EVENTS = {
	'PLAYER_ENTERING_WORLD', 'ZONE_CHANGED_NEW_AREA',
	'CHALLENGE_MODE_START', 'CHALLENGE_MODE_COMPLETED', 'CHALLENGE_MODE_RESET',
	'ENCOUNTER_START', 'ENCOUNTER_END',
}

local frame, icon, cooldown, timerText, chargesText
local charges, rechargeStart, rechargeDuration
local shownSwipe
local Update

local function GetDB() return BUI.GetDB().combatRes end

-- whether there are charges here at all, and whether they're running right now
local function PoolState()
	local _, instanceType, difficulty = GetInstanceInfo()
	if RAID_DIFFICULTIES[difficulty] then return true, C_InstanceEncounter.IsEncounterInProgress() end
	local inKey = instanceType == 'party' and C_ChallengeMode.IsChallengeModeActive()
	return inKey, inKey
end

local function ReadCharges()
	charges, rechargeStart, rechargeDuration = 0, nil, nil
	local present, running = PoolState()
	if not running then return present end

	local info = C_Spell.GetSpellCharges(REBIRTH)
	charges = info and Tools.SafeNum(info.currentCharges) or 0
	if not info or not info.isActive then return present end

	local start, duration = Tools.SafeNum(info.cooldownStartTime), Tools.SafeNum(info.cooldownDuration)
	if start and duration and start > 0 and start + duration > GetTime() then
		rechargeStart, rechargeDuration = start, duration
	end
	return present
end

local function ReadPreview()
	charges = PREVIEW.charges
	rechargeStart = GetTime() - (PREVIEW.duration - PREVIEW.remaining)
	rechargeDuration = PREVIEW.duration
	return true
end

local function PaintTimer()
	local remaining = rechargeStart and rechargeStart + rechargeDuration - GetTime() or 0
	if remaining <= 0 then
		remaining = 0
		if rechargeStart then Update() end
	end
	local seconds = math.round(remaining)
	timerText:SetText(('%d:%02d'):format(math.floor(seconds / 60), seconds % 60))
end

local function PaintCharges()
	local db = GetDB()
	local color = charges == 0 and db.emptyColor or db.textColor
	icon:SetDesaturated(charges == 0)
	chargesText:SetText(charges)
	chargesText:SetTextColor(color.r, color.g, color.b)

	local swipe = db.showIcon and db.showSwipe and rechargeStart or nil
	if swipe == shownSwipe then return end
	shownSwipe = swipe
	if swipe then cooldown:SetCooldown(swipe, rechargeDuration) else cooldown:Clear() end
end

local function Refresh()
	local db = GetDB()
	if not db.enabled then return end
	local active
	if CombatRes.IsPlacing() then active = ReadPreview() else active = ReadCharges() end

	if active or IsInInstance() then
		Events:Register('SPELL_UPDATE_CHARGES', EVENT_KEY, Update)
	else
		Events:Unregister('SPELL_UPDATE_CHARGES', EVENT_KEY)
	end
	frame:SetShown(active)
	BUI.Scheduler.SetUpdateEnabled(EVENT_KEY, active and rechargeStart ~= nil)
	PaintCharges()
	PaintTimer()
end

Update = BUI.Dispatcher.New(Refresh)

local function Build()
	if frame then return end
	frame = CreateFrame('Frame', 'BUI_CombatRes', UIParent)
	frame:SetFrameStrata('HIGH')
	frame:Hide()

	icon = frame:CreateTexture(nil, 'ARTWORK')
	icon:SetTexture(C_Spell.GetSpellTexture(REBIRTH))
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	cooldown = CreateFrame('Cooldown', nil, frame, 'CooldownFrameTemplate')
	cooldown:SetAllPoints(icon)
	cooldown:SetDrawSwipe(true)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetHideCountdownNumbers(true)
	cooldown:SetSwipeColor(0, 0, 0, 0.65)

	-- text has to sit above the swipe
	local overlay = CreateFrame('Frame', nil, frame)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(cooldown:GetFrameLevel() + 2)
	timerText = overlay:CreateFontString(nil, 'OVERLAY')
	chargesText = overlay:CreateFontString(nil, 'OVERLAY')

	BUI.Dragging.MakeAnchoredAlert(frame, {
		settings = GetDB,
		onRightClick = function() CombatRes.SetLocked(true) end,
	})
	BUI.Scheduler.RegisterUpdate(EVENT_KEY, PaintTimer, 1, false)
end

-- key is timer or charges, the settings are named after them
local function StyleText(text, key)
	local db = GetDB()
	local point, relativePoint, x, y, justify = Tools.ResolvePlacement(db[key .. 'Position'], TEXT_MARGIN, TEXT_MARGIN)
	Pixel.ApplyFont(text, db[key .. 'Size'], BUI.GetModuleFont(db))
	text:SetJustifyH(justify)
	text:ClearAllPoints()
	text:SetPoint(point, frame, relativePoint, Pixel.Scale(x + db[key .. 'OffsetX']), Pixel.Scale(y + db[key .. 'OffsetY']))
end

local function Style()
	local db = GetDB()
	local size = Pixel.Scale(db.size)
	local border = db.borderColor
	frame:SetSize(size, size)
	Pixel.ApplyBorder(frame, 1, border.r, border.g, border.b, db.showIcon and 1 or 0)
	local edge = Pixel.GetBorderSize(frame)
	icon:ClearAllPoints()
	icon:SetPoint('TOPLEFT', edge, -edge)
	icon:SetPoint('BOTTOMRIGHT', -edge, edge)
	icon:SetShown(db.showIcon)

	StyleText(timerText, 'timer')
	timerText:SetTextColor(db.textColor.r, db.textColor.g, db.textColor.b)
	timerText:SetShown(db.showTimer)
	StyleText(chargesText, 'charges')
	chargesText:SetShown(db.showCharges)
end

function CombatRes.Disable()
	Events:UnregisterAll(EVENT_KEY)
	BUI.Scheduler.SetUpdateEnabled(EVENT_KEY, false)
	if frame then frame:Hide() end
end

function CombatRes.Refresh()
	local db = GetDB()
	if not db.enabled then return CombatRes.Disable() end

	Build()
	Style()
	BUI.Anchor.ApplyPosition(frame, db)
	BUI.Dragging.SetLocked(frame, db.locked)
	for _, event in ipairs(EVENTS) do Events:Register(event, EVENT_KEY, Update) end
	Refresh()
end

Auras.Add('combatRes', CombatRes, { settings = 'combatRes' })

BUI.Anchor.Follow('CombatRes', function() return GetDB().enabled and frame end, GetDB)
