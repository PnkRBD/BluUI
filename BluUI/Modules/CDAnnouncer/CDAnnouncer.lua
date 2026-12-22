local _, BUI = ...

local CDAnnouncer = BUI.CDAnnouncer
local Events = BUI.Events
local Rows = CDAnnouncer.Rows
local Scheduler = BUI.Scheduler

local KEY = 'CDAnnouncer'
local ITEM_EVENTS = { 'BAG_UPDATE_COOLDOWN', 'SPELL_UPDATE_COOLDOWN' }
local LIFE_EVENTS = { 'PLAYER_DEAD', 'PLAYER_ALIVE', 'PLAYER_UNGHOST' }

local previewed, previewTimer

local function IsEnabled() return BUI.GetDB().cdAnnouncer.enabled end

local function Wake()
	Scheduler.SetUpdateEnabled(KEY, true)
end

local function Tick()
	if not IsEnabled() and not CDAnnouncer.isPreviewing then return end

	local isBusy = CDAnnouncer.isPreviewing or BUI.GetDB().cdAnnouncer.showAnchor
	for index, entry in ipairs(CDAnnouncer.GetSpells()) do
		if entry.enabled then CDAnnouncer.Update(entry, index) end
		isBusy = isBusy or CDAnnouncer.IsBusy(entry)
	end
	Rows.Render()
	if not isBusy then Scheduler.SetUpdateEnabled(KEY, false) end
end

local function Start(entry, index)
	local cooldown = CDAnnouncer.Cooldown(entry)
	local hasCharges = CDAnnouncer.Charges(entry) ~= nil
	if hasCharges then
		cooldown.rechargeFrom = cooldown.rechargeFrom or GetTime()
	else
		if not InCombatLockdown() then CDAnnouncer.LearnDuration(entry) end
		local duration = CDAnnouncer.Duration(entry)
		if not duration or duration <= 0 then return end
		cooldown.castAt, cooldown.onCooldown, cooldown.remaining = CDAnnouncer.Now(), true, duration
		CDAnnouncer.GetCasts()[entry.spellID] = cooldown.castAt
	end
	cooldown.preview, cooldown.readyUntil = nil, nil
	Rows.Get(index):StopReady()
	if hasCharges then CDAnnouncer.Update(entry, index) end
	Wake()
	Rows.Render()
end

local function OnCast(_, _, _, spellID)
	if BUI.Tools.IsSecretValue(spellID) then return end
	local entry, index = CDAnnouncer.FindEntry(spellID)
	if entry and entry.enabled and entry.kind ~= 'item' then Start(entry, index) end
end

-- items skip OnCast, their own cooldown says when they were used
local function ScanItems()
	for _, entry in ipairs(CDAnnouncer.GetSpells()) do
		if entry.kind == 'item' and entry.enabled then
			local start, duration, hasStarted = C_Container.GetItemCooldown(entry.spellID)
			local castAt = start and CDAnnouncer.Now() - GetTime() + start
			local cooldown = CDAnnouncer.Cooldown(entry)
			if hasStarted == 1 and duration > 1.5 and cooldown.castAt ~= castAt and not cooldown.preview then
				cooldown.castAt, cooldown.onCooldown, cooldown.remaining = castAt, true, duration
				entry.duration = duration
				CDAnnouncer.GetCasts()[entry.spellID] = castAt
				Wake()
			end
		end
	end
end
local QueueItemScan = BUI.Dispatcher.New(ScanItems)

local function OnTalents()
	CDAnnouncer.ForgetTalents()
	if not InCombatLockdown() then
		for _, entry in ipairs(CDAnnouncer.GetSpells()) do
			if entry.enabled then CDAnnouncer.LearnDuration(entry) end
		end
	end
	Rows.Restyle()
	Rows.Render()
end

local function HasItems()
	return ContainsIf(CDAnnouncer.GetSpells(), function(entry) return entry.kind == 'item' and entry.enabled end)
end

local function ListenForEvents()
	if not IsEnabled() then return Events:UnregisterAll(KEY) end

	Events:RegisterUnit('UNIT_SPELLCAST_SUCCEEDED', 'player', KEY, OnCast)
	for _, event in ipairs(LIFE_EVENTS) do Events:Register(event, KEY, Rows.Render) end
	local hasItems = HasItems()
	for _, event in ipairs(ITEM_EVENTS) do
		if hasItems then Events:Register(event, KEY, QueueItemScan) else Events:Unregister(event, KEY) end
	end
end

function CDAnnouncer.Refresh()
	Rows.Refresh()
	ListenForEvents()
	if IsEnabled() then ScanItems() end
	Scheduler.SetUpdateEnabled(KEY, CDAnnouncer.isPreviewing or IsEnabled() and #CDAnnouncer.GetSpells() > 0)
	Rows.Render()
end

local function StopPreviewTimer()
	if previewTimer then previewTimer:Cancel() end
	previewTimer = nil
end

local function EndPreview()
	if not previewed then return end
	local spellID = previewed
	previewed = nil
	StopPreviewTimer()
	Rows.SetPreviewing(false)
	Rows.StopEffects()
	local entry = CDAnnouncer.FindEntry(spellID)
	if not entry then
		CDAnnouncer.Forget(spellID)
	elseif CDAnnouncer.Cooldown(entry).preview then
		-- go back to the real cooldown if there was one
		local castAt = CDAnnouncer.GetCasts()[spellID]
		CDAnnouncer.Forget(spellID)
		if castAt then CDAnnouncer.Resume(entry, castAt) end
	end
	CDAnnouncer.Refresh()
end

local function ShowPreview()
	Rows.SetPreviewing(true)
	Wake()
	Rows.Render()
end

-- castAt counts back from the full cooldown so the end lands where we want it
local function Rewind(entry, cooldown, remaining)
	cooldown.castAt = CDAnnouncer.Now() + remaining - (CDAnnouncer.Duration(entry) or remaining)
	cooldown.onCooldown, cooldown.remaining, cooldown.readyUntil = true, remaining, nil
end

function CDAnnouncer.PreviewSpell(spellID, seconds)
	local entry, index = CDAnnouncer.FindEntry(spellID)
	if not CDAnnouncer.Duration(entry) then return end

	EndPreview()
	previewed = spellID
	local cooldown = CDAnnouncer.Cooldown(entry)
	Rows.Get(index):StopEffects()
	Rewind(entry, cooldown, seconds)
	cooldown.preview = 'once'
	previewTimer = C_Timer.NewTimer(seconds + entry.glowDuration + 1, EndPreview)
	ShowPreview()
end

-- the settings page calls this every frame with where its own preview is at
function CDAnnouncer.DriveLivePreview(spellID, phase, remaining)
	if previewed ~= spellID then EndPreview() end
	previewed = spellID
	StopPreviewTimer()
	local entry, index = CDAnnouncer.FindEntry(spellID)
	local cooldown = CDAnnouncer.Cooldown(entry)
	local wasReady = cooldown.pageReady
	cooldown.preview = 'page'
	cooldown.pageReady = phase == 'ready'

	if cooldown.pageReady then
		cooldown.castAt, cooldown.onCooldown, cooldown.remaining = nil, false, nil
		cooldown.readyUntil = entry.readyMode ~= 'persist' and GetTime() + 0.3 or nil
		if not wasReady then CDAnnouncer.AnnounceReady(entry, index) end
	else
		if wasReady then Rows.Get(index):StopReady() end
		Rewind(entry, cooldown, remaining)
	end
	ShowPreview()
end

CDAnnouncer.StopLivePreview = EndPreview

-- also runs when you switch profiles
function CDAnnouncer.Initialize()
	EndPreview()
	for _, entry in ipairs(CDAnnouncer.GetSpells()) do CDAnnouncer.ApplyEntryDefaults(entry) end
	for spellID, castAt in pairs(CDAnnouncer.GetCasts()) do
		local entry = CDAnnouncer.FindEntry(spellID)
		local isRunning = entry and entry.enabled and (CDAnnouncer.Cooldown(entry).onCooldown or CDAnnouncer.Resume(entry, castAt))
		if not isRunning then CDAnnouncer.GetCasts()[spellID] = nil end
	end

	Rows.Build()
	Scheduler.RegisterUpdate(KEY, Tick, 0.1, IsEnabled())
	Events:OnTalentBurst(KEY, OnTalents)
	BUI.Visibility.Register(KEY, Rows.UpdateOpacity, true)
	BUI.Pixel.OnScaleChange(KEY, CDAnnouncer.Refresh)
	CDAnnouncer.Refresh()
end

Events:OnLogin(KEY, CDAnnouncer.Initialize)
