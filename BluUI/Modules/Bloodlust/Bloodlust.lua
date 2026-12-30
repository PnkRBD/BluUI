local _, BUI = ...
local Events = BUI.Events
local Pixel = BUI.Pixel
local Scheduler = BUI.Scheduler
local TimeFormat = BUI.TimeFormat
local IsSecret = BUI.Tools.IsSecretValue

local Bloodlust = {}
BUI.Bloodlust = Bloodlust

local KEY = 'Bloodlust'
local SPELL = 2825
local SPELL_NAME = 'Bloodlust'
local BUFF_LENGTH = 40
local DECIMALS_BELOW = 10
local TICK = 0.1
local SCAN_EVERY = 1
local WARMUP = 5
local CLEAR_TICKS = 10

-- the debuffs that lock you out of the next lust
local LOCKOUTS = GetKeysArray(BUI.GroupFrames.AuraRegistry.satedIDs)

local NEXT_PHASE = { used = 'active', active = 'cd', cd = 'ready' }
local PREVIEW_LENGTH = { active = 5, cd = 3 }

local frame, text, flash, flashTimer
local tile, icon, swipe, countdown
local iconPrefix = ''
local iconLook = false
local shownState, shownBucket

local lockout, lockoutID
local nextScan = 0
local clearTicks = 0
local warmupUntil = 0
local wasLockedOut, seenClear = false, false
local warned, warnedForReal = false, false
local usedUntil, readyUntil = 0, 0
local wakeTimer
local preview

local function Settings() return BUI.GetDB().bloodlust end

local function Sleep()
	Scheduler.SetUpdateEnabled(KEY, false)
end

local function Wake()
	if not (preview or Settings().enabled) then return end
	nextScan = 0
	Scheduler.SetUpdateEnabled(KEY, true)
end

local function SleepFor(seconds)
	Sleep()
	if wakeTimer then wakeTimer:Cancel() end
	wakeTimer = C_Timer.NewTimer(seconds, Wake)
end

local function FindLockout()
	for _, spellID in ipairs(LOCKOUTS) do
		local aura = C_UnitAuras.GetPlayerAuraBySpellID(spellID)
		if aura then return aura end
	end
end

local function LockoutExpired(now)
	return lockout and not IsSecret(lockout.expirationTime) and now >= lockout.expirationTime
end

local function ScanLockout(now)
	if now < nextScan and not LockoutExpired(now) then return end
	nextScan = now + SCAN_EVERY
	lockout = FindLockout()
	lockoutID = lockout and not IsSecret(lockout.auraInstanceID) and lockout.auraInstanceID
end

local function LockoutStart()
	if IsSecret(lockout.expirationTime) or IsSecret(lockout.duration) then return end
	return lockout.expirationTime - lockout.duration
end

local function Build()
	frame = CreateFrame('Frame', 'BUI_BloodlustFrame', UIParent)
	frame:SetFrameStrata('MEDIUM')
	frame:Hide()

	text = frame:CreateFontString(nil, 'OVERLAY')
	frame.text = text
	text:SetPoint('CENTER')
	text:SetJustifyH('CENTER')
	text:SetWordWrap(false)

	flash = frame:CreateAnimationGroup()
	flash:SetLooping('BOUNCE')
	local fade = flash:CreateAnimation('Alpha')
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.25)
	fade:SetDuration(0.3)
	fade:SetSmoothing('IN_OUT')
end

local function BuildTile()
	tile = CreateFrame('Frame', nil, frame)
	tile:SetAllPoints()

	icon = tile:CreateTexture(nil, 'ARTWORK')
	icon:SetTexture(C_Spell.GetSpellTexture(SPELL))
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	swipe = CreateFrame('Cooldown', nil, tile, 'CooldownFrameTemplate')
	swipe:SetAllPoints(icon)
	swipe:SetDrawEdge(false)
	swipe:SetDrawBling(false)
	swipe:SetHideCountdownNumbers(true)
	swipe:SetSwipeColor(0, 0, 0, 0.65)

	-- or the swipe covers the numbers
	local overlay = CreateFrame('Frame', nil, tile)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(swipe:GetFrameLevel() + 2)

	countdown = overlay:CreateFontString(nil, 'OVERLAY')
	countdown:SetPoint('CENTER')
end

local function LayoutTile(settings)
	if not tile then BuildTile() end
	local size = Pixel.Scale(settings.tileSize)
	frame:SetSize(size, size)
	Pixel.ApplyBorder(tile)
	local edge = Pixel.GetBorderSize(tile)
	icon:ClearAllPoints()
	icon:SetPoint('TOPLEFT', edge, -edge)
	icon:SetPoint('BOTTOMRIGHT', -edge, edge)
	Pixel.ApplyFont(countdown, settings.fontSize, BUI.GetModuleFont(settings))
end

local function LayoutText(settings)
	local size = math.max(settings.iconSize, settings.fontSize + 4)
	frame:SetSize(size, size)
	Pixel.ApplyFont(text, settings.fontSize, BUI.GetModuleFont(settings))
	iconPrefix = ''
	if settings.showIcon then
		iconPrefix = ('|T%s:%d:%d:0:0:64:64:5:59:5:59|t  '):format(C_Spell.GetSpellTexture(SPELL), settings.iconSize, settings.iconSize)
	end
end

local function Layout()
	local settings = Settings()
	iconLook = settings.style == 'icon'
	if iconLook then LayoutTile(settings) else LayoutText(settings) end
	if tile then tile:SetShown(iconLook) end
	text:SetShown(not iconLook)
	BUI.Anchor.ApplyPosition(frame, settings)
	shownState, shownBucket = nil, nil
end

local function PaintTile(state, color, time, start, length)
	if state ~= shownState then
		icon:SetDesaturated(state == 'cd')
		if start then swipe:SetCooldown(start, length) else swipe:Clear() end
	end
	countdown:SetText(time)
	countdown:SetTextColor(unpack(color))
end

local function PaintText(words, color, time)
	text:SetText(iconPrefix .. words:gsub('%[spell%]', SPELL_NAME):gsub('%[time%]', time))
	text:SetTextColor(unpack(color))
end

-- no start means there's nothing to count down
local function Show(settings, state, start, length)
	local remaining = start and length - (GetTime() - start)
	local bucket = remaining and TimeFormat.Bucket(remaining, DECIMALS_BELOW)
	if state == shownState and bucket == shownBucket and frame:IsShown() then return end

	local color = settings[state .. 'Color']
	local time = remaining and TimeFormat.Format(remaining, DECIMALS_BELOW) or ''
	if iconLook then
		PaintTile(state, color, time, start, length)
	else
		PaintText(settings[state .. 'Format'], color, time)
	end
	shownState, shownBucket = state, bucket
	frame:Show()
end

local function AllowedHere(hideInTown, dungeonOnly)
	if hideInTown and BUI.Tools.IsInTown() then return false end
	return not dungeonOnly or select(2, IsInInstance()) == 'party'
end

local function StopFlash()
	if flashTimer then flashTimer:Cancel() end
	flash:Stop()
	frame:SetAlpha(1)
end

local function PlayFlash(seconds)
	StopFlash()
	flash:Play()
	flashTimer = C_Timer.NewTimer(seconds, StopFlash)
end

local function Speak(words)
	BUI.TTS.Speak((words:gsub('%[spell%]', SPELL_NAME)))
end

local function AnnounceUsed(settings)
	usedUntil = GetTime() + settings.usedHoldDuration
	if settings.flashOnUsed then PlayFlash(math.min(settings.flashDuration, settings.usedHoldDuration)) end
	BUI.PlaySoundByName(settings.soundOnUsed)
	if settings.ttsOnUsed then Speak(settings.ttsUsedText) end
end

local function AnnounceReady(settings)
	readyUntil = GetTime() + settings.readyHoldDuration
	if settings.flashOnReady then PlayFlash(math.min(settings.flashReadyDuration, settings.readyHoldDuration)) end
	BUI.PlaySoundByName(settings.soundOnReady)
	if settings.ttsOnReady then Speak(settings.ttsReadyText) end
end

local function WarnIfDue(settings, remaining)
	if warned or settings.warnBeforeReady <= 0 or remaining > settings.warnBeforeReady then return end
	warned = true
	BUI.PlaySoundByName(settings.soundOnWarn)
	if settings.ttsOnWarn then Speak(settings.ttsWarnText) end
end

local function NextPreviewPhase(settings)
	local phase = NEXT_PHASE[preview.phase]
	if phase == 'cd' and not settings.showWhenCD then phase = 'ready' end
	if phase == 'ready' then AnnounceReady(settings) end
	preview = { phase = phase, start = GetTime() }
end

local function TickPreview(settings)
	local length = PREVIEW_LENGTH[preview.phase] or settings.usedHoldDuration
	if preview.phase ~= 'ready' and GetTime() - preview.start >= length then NextPreviewPhase(settings) end

	local phase, start = preview.phase, preview.start
	length = PREVIEW_LENGTH[phase]
	if phase == 'used' then
		Show(settings, 'used')
	elseif phase == 'active' then
		if settings.showWhenActive then Show(settings, 'active', start, length) else frame:Hide() end
	elseif phase == 'cd' then
		Show(settings, 'cd', start, length)
		WarnIfDue(settings, length - (GetTime() - start))
	elseif settings.showWhenReady or GetTime() - start < settings.readyHoldDuration then
		Show(settings, 'ready')
	else
		Bloodlust.StopPreview()
	end
end

-- no timer to look at, but the warning still has to come
local function HideUntilWarning(settings, remaining, allowed)
	frame:Hide()
	if allowed and not warned and settings.warnBeforeReady > 0 then
		SleepFor(remaining - settings.warnBeforeReady)
	else
		Sleep()
	end
end

-- false once its time is up
local function ShowLockout(settings, now)
	local start = LockoutStart()
	local buffRunning = start and now < start + BUFF_LENGTH
	if now < usedUntil then
		Show(settings, 'used', buffRunning and start, BUFF_LENGTH)
		return true
	end
	if buffRunning then
		if settings.showWhenActive then Show(settings, 'active', start, BUFF_LENGTH) else frame:Hide() end
		return true
	end
	-- times are secret, leave up whatever is there
	if not start then return true end

	local remaining = lockout.expirationTime - now
	if remaining <= 0 then return false end
	local allowed = AllowedHere(settings.cdHideInTown, settings.cdDungeonOnly)
	if allowed then WarnIfDue(settings, remaining) end
	if allowed and settings.showWhenCD then
		Show(settings, 'cd', start, lockout.duration)
		-- nothing changes on screen until the next full second
		if remaining > DECIMALS_BELOW then SleepFor(remaining % 1) end
	else
		HideUntilWarning(settings, remaining, allowed)
	end
	return true
end

local function ShowReady(settings, now)
	if now < readyUntil or (settings.showWhenReady and AllowedHere(settings.readyHideInTown, settings.readyDungeonOnly)) then
		Show(settings, 'ready')
	else
		frame:Hide()
	end
end

local function Tick()
	local settings = Settings()
	if BUI.Dragging.HasSample(KEY) then
		Show(settings, 'ready')
		return
	end
	if preview then
		TickPreview(settings)
		return
	end
	if not settings.enabled then
		frame:Hide()
		-- could be locked out already when it comes back on
		wasLockedOut, seenClear = false, false
		clearTicks = 0
		warned = false
		Sleep()
		return
	end

	local now = GetTime()
	local warmingUp = now < warmupUntil
	ScanLockout(now)
	if lockout then
		clearTicks = 0
		if seenClear and not wasLockedOut and not warmingUp then AnnounceUsed(settings) end
		if ShowLockout(settings, now) then
			wasLockedOut = true
			return
		end
	else
		clearTicks = clearTicks + 1
	end

	-- one empty look isn't enough, it has to stay gone
	local settled = clearTicks >= CLEAR_TICKS and not warmingUp
	if settled then
		if wasLockedOut then AnnounceReady(settings) end
		wasLockedOut = false
		warned = false
		seenClear = true
	end
	ShowReady(settings, now)
	if settled and now >= readyUntil then Sleep() end
end

local function OnPlayerAura(_, _, updateInfo)
	local unreadable, addedSpellIDs, changedIDs = BUI.Tools.ReadAuraUpdate(updateInfo)
	if unreadable then
		if BUI.Tools.AuraQueriesBlocked() or (FindLockout() ~= nil) ~= wasLockedOut then Wake() end
		return
	end
	if lockoutID and tContains(changedIDs, lockoutID) then
		Wake()
		return
	end
	for _, spellID in ipairs(addedSpellIDs) do
		if tContains(LOCKOUTS, spellID) then
			Wake()
			return
		end
	end
end

-- a debuff showing up right after a loading screen is old news
local function OnWorld()
	warmupUntil = GetTime() + WARMUP
	Wake()
end

local function WatchEvents()
	if not Settings().enabled then
		Events:Unregister('UNIT_AURA', KEY)
		Events:Unregister('PLAYER_UPDATE_RESTING', KEY)
		return
	end
	Events:RegisterUnit('UNIT_AURA', 'player', KEY, OnPlayerAura)
	Events:Register('PLAYER_UPDATE_RESTING', KEY, Wake)
end

function Bloodlust.StartPreview()
	Layout()
	StopFlash()
	preview = { phase = 'used', start = GetTime() }
	warnedForReal, warned = warned, false
	Scheduler.SetUpdateEnabled(KEY, true)
	Tick()
	AnnounceUsed(Settings())
end

function Bloodlust.StopPreview()
	preview = nil
	warned = warnedForReal
	usedUntil, readyUntil = 0, 0
	StopFlash()
	Scheduler.SetUpdateEnabled(KEY, Settings().enabled)
	Tick()
	BUI.NotifyModuleChange('bloodlust')
end

function Bloodlust.IsPreviewing() return preview ~= nil end

function Bloodlust.Refresh()
	Layout()
	WatchEvents()
	Scheduler.SetUpdateEnabled(KEY, preview ~= nil or Settings().enabled)
	Tick()
end

Events:OnLogin(KEY, function()
	Build()
	Layout()
	WatchEvents()
	Events:Register('PLAYER_ENTERING_WORLD', KEY, OnWorld)
	Scheduler.RegisterUpdate(KEY, Tick, TICK, Settings().enabled)
	BUI.Anchor.Follow(KEY, function() return Settings().enabled and frame end, Settings)
	BUI.Tools.OnAuraQueriesUnblocked(Wake)
end)
