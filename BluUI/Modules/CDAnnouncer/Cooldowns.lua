local _, BUI = ...

local CDAnnouncer = BUI.CDAnnouncer
local Rows = CDAnnouncer.Rows
local TTS = BUI.TTS
local IsSecret = BUI.Tools.IsSecretValue
local SafeNum = BUI.Tools.SafeNum

-- the voice takes a moment to start talking
local COUNT_LEAD = 0.35
local PHRASE_LEAD = 1

local cooldowns = {}
-- GetTime starts over when the computer does, saved casts need a real clock
local clockStart = time() - GetTime()

local function Now() return clockStart + GetTime() end
CDAnnouncer.Now = Now

function CDAnnouncer.Cooldown(entry)
	return (GetOrCreateTableEntry(cooldowns, entry.spellID))
end

function CDAnnouncer.Forget(spellID)
	cooldowns[spellID] = nil
	CDAnnouncer.GetCasts()[spellID] = nil
end

function CDAnnouncer.IsBusy(entry)
	local cooldown = CDAnnouncer.Cooldown(entry)
	if cooldown.onCooldown or cooldown.rechargeFrom or cooldown.preview then return true end
	return cooldown.readyUntil ~= nil and cooldown.readyUntil > GetTime()
end

-- false once a saved cast has run out
function CDAnnouncer.Resume(entry, castAt)
	local duration = CDAnnouncer.Duration(entry)
	local remaining = duration and castAt + duration - Now() or 0
	if remaining <= 0 then return false end
	cooldowns[entry.spellID] = { castAt = castAt, onCooldown = true, remaining = remaining }
	CDAnnouncer.GetCasts()[entry.spellID] = castAt
	return true
end

-- nothing for spells without charges
function CDAnnouncer.Charges(entry)
	local spellID = CDAnnouncer.ActiveID(entry)
	if entry.kind == 'item' or not BUI.Tools.IsChargeSpell(spellID) then return end
	local charges = C_Spell.GetSpellCharges(spellID)
	if charges and not IsSecret(charges.maxCharges) then return charges end
end

local function IsRecharging(charges)
	local current = SafeNum(charges.currentCharges)
	if current and current >= charges.maxCharges then return false end
	return charges.isActive == true
end

-- nil when the game won't say
local function IsRunning(entry)
	if entry.kind == 'item' then
		local start, duration = C_Container.GetItemCooldown(entry.spellID)
		return start and start > 0 and duration > 1.5
	end
	local spell = C_Spell.GetSpellCooldown(CDAnnouncer.ActiveID(entry))
	if not spell or IsSecret(spell.isActive) or IsSecret(spell.isOnGCD) then return end
	if not spell.isActive then return false end
	if spell.isOnGCD == false then return true end
end

local function Finish(entry, cooldown)
	cooldown.onCooldown, cooldown.remaining, cooldown.castAt = false, nil, nil
	-- a preview running out says nothing about the real one
	if not cooldown.preview then CDAnnouncer.GetCasts()[entry.spellID] = nil end
end

-- true when a charge came back
local function UpdateCharges(entry, cooldown, charges)
	if not IsRecharging(charges) then
		Finish(entry, cooldown)
		cooldown.rechargeFrom, cooldown.charges = nil, nil
		return false
	end

	local now = GetTime()
	local duration = CDAnnouncer.Duration(entry) or 0
	local start, length = SafeNum(charges.cooldownStartTime), SafeNum(charges.cooldownDuration)
	if start and length and length > 0 then
		cooldown.rechargeFrom, duration = start, length
	else
		cooldown.rechargeFrom = cooldown.rechargeFrom or now
	end

	local current = SafeNum(charges.currentCharges)
	local gained = current ~= nil and cooldown.charges ~= nil and current > cooldown.charges
	cooldown.charges = current or cooldown.charges
	-- combat hides the count, so go by the clock
	if duration > 0 and now >= cooldown.rechargeFrom + duration then
		cooldown.rechargeFrom = cooldown.rechargeFrom + math.floor((now - cooldown.rechargeFrom) / duration) * duration
		gained = gained or not current
	end
	cooldown.onCooldown = true
	cooldown.remaining = math.max(0, cooldown.rechargeFrom + duration - now)
	return gained
end

local function UpdateTimer(entry, cooldown)
	-- a talent swap can take the charges away
	cooldown.rechargeFrom = nil
	local duration = CDAnnouncer.Duration(entry)
	if not cooldown.castAt or not duration then
		cooldown.onCooldown, cooldown.remaining = false, nil
		return
	end

	local elapsed = Now() - cooldown.castAt
	local isRunning
	if not cooldown.preview then isRunning = IsRunning(entry) end
	local isDone = elapsed >= duration
	if isRunning then
		isDone = elapsed > duration * 2
	elseif isRunning == false and elapsed > 0.5 then
		isDone = true
	end
	if isDone then return Finish(entry, cooldown) end
	cooldown.onCooldown, cooldown.remaining = true, math.max(0, duration - elapsed)
end

local function Speak(entry, phrase, seconds)
	local look = CDAnnouncer.Look(entry)
	TTS.Speak(CDAnnouncer.Fill(phrase, look and look.name or '', seconds))
end

local function CountAloud(entry, cooldown)
	local seconds = math.ceil(cooldown.remaining - COUNT_LEAD)
	if not cooldown.hasSpoken then
		cooldown.hasSpoken = true
		seconds = math.min(entry.lowThreshold, seconds)
		if seconds < 1 then return end
		cooldown.lastSpoken = seconds
		Speak(entry, entry.countdownText, seconds)
	elseif seconds >= 1 and seconds < (cooldown.lastSpoken or entry.lowThreshold) then
		cooldown.lastSpoken = seconds
		TTS.Stop()
		TTS.Speak(tostring(seconds))
	end
end

local function WarnLow(entry, cooldown)
	local remaining = cooldown.remaining
	if not entry.lowPhase or not remaining or remaining > entry.lowThreshold + PHRASE_LEAD then
		cooldown.hasWarned, cooldown.hasSpoken, cooldown.lastSpoken = nil, nil, nil
		return
	end

	if entry.countdownLow then CountAloud(entry, cooldown) end
	if remaining > entry.lowThreshold or cooldown.hasWarned then return end
	cooldown.hasWarned = true
	BUI.PlaySoundByName(entry.soundLow)
end

function CDAnnouncer.AnnounceReady(entry, index)
	Rows.Get(index):FlashReady(entry)
	BUI.PlaySoundByName(entry.soundReady)
	if entry.tts then Speak(entry, entry.ttsText) end
end

function CDAnnouncer.Update(entry, index)
	local cooldown = CDAnnouncer.Cooldown(entry)
	local wasOnCooldown = cooldown.onCooldown
	local charges = not cooldown.preview and CDAnnouncer.Charges(entry)
	local isReady
	if charges then isReady = UpdateCharges(entry, cooldown, charges) else UpdateTimer(entry, cooldown) end

	local now = GetTime()
	if wasOnCooldown and not cooldown.onCooldown then
		-- the last charge can come back twice, once by the clock and once for real
		isReady = not (cooldown.readyAt and now - cooldown.readyAt < 1)
	end
	-- keep counting while dead, just not out loud
	if not cooldown.preview and UnitIsDeadOrGhost('player') then return end

	if isReady and entry.readyPhase and cooldown.preview ~= 'page' then
		cooldown.readyUntil = entry.readyMode ~= 'persist' and now + entry.glowDuration or nil
		cooldown.readyAt = now
		CDAnnouncer.AnnounceReady(entry, index)
	end
	WarnLow(entry, cooldown)
end
