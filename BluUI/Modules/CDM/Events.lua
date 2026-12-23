local _, BUI = ...

local pairs, ipairs, next, wipe = pairs, ipairs, next, wipe
local GetTime = GetTime

local CDM = BUI.CDM
local Tools = BUI.Tools
local Events = BUI.Events
local IconEngine = BUI.IconEngine
local IsSecret, SafeNum, SafeBool = Tools.IsSecretValue, Tools.SafeNum, Tools.SafeBool

local COOLDOWN_VIEWERS = { 'essential', 'utility' }

-- anything shorter is the global cooldown
local SHORTEST = 1.5
local POLL_EVERY = 0.5
-- the game can be a hair late, so look a bit after the end
local GRACE = 0.1

-- what "show only on cooldown" keeps an eye on, by spell and by item
local spells, items = {}, {}
local isWatching = false
local poller

local function IsChargeSpellUsedUp(spellID)
	local charges = C_Spell.GetSpellCharges(spellID)
	local current = charges and SafeNum(charges.currentCharges)
	if current then return current == 0 end

	-- the count is secret, but Blizzard's own icon may know
	local icon = CDM.FindIconForSpell(spellID, true)
	local fromCharges = icon and SafeBool(icon.wasSetFromCharges)
	if fromCharges then return false end
	if fromCharges == false then
		local isGray, isRunning = SafeBool(icon.cooldownDesaturated), SafeBool(icon.isOnActualCooldown)
		if isGray ~= nil then return isGray end
		if isRunning ~= nil then return isRunning end
	end
	return Tools.IsSpellOnCooldown(spellID) == true
end

local function IsSpellInUse(spellID)
	if Tools.IsChargeSpell(spellID) then return IsChargeSpellUsedUp(spellID) end
	if (Tools.GetAuraStacks(spellID) or 0) > 0 then return true end
	local cooldown = CDM.GetCachedSpellCooldown(spellID)
	return cooldown ~= nil and cooldown.isActive and not cooldown.isOnGCD
end

local function ItemEnd(itemID)
	local start, duration = IconEngine.ItemCooldownState(itemID)
	if duration >= SHORTEST and start + duration > GetTime() then return start + duration end
end

-- nil when it's only the global one or the game won't say
local function CooldownEnd(cooldown)
	if not cooldown or IsSecret(cooldown.startTime) or IsSecret(cooldown.duration) or cooldown.duration <= SHORTEST then return nil end
	return cooldown.startTime + cooldown.duration
end

local function SetActive(watch, active)
	if watch.active == active then return end
	watch.active = active
	for key in pairs(watch.viewers) do CDM.MarkLayoutDirty(key) end
end

local function ForgetEnd(watch)
	watch.endsAt, watch.isGuess = nil, nil
	if watch.timer then watch.timer:Cancel() end
	watch.timer = nil
end

local CheckAll

local function OnTimeUp(watch)
	ForgetEnd(watch)
	CheckAll()
end

local function SetEnd(watch, endsAt, isGuess)
	watch.endsAt, watch.isGuess = endsAt, isGuess
	Tools.ReplaceTimer(watch, 'timer', endsAt - GetTime() + GRACE, OnTimeUp, watch)
end

local function CheckSpell(spellID, watch)
	local now = GetTime()
	local isSure = watch.endsAt and now < watch.endsAt and not watch.isGuess
	local active = isSure or IsSpellInUse(spellID)
	if watch.endsAt and (not active or now >= watch.endsAt) then ForgetEnd(watch) end

	local endsAt = active and not Tools.IsChargeSpell(spellID) and CooldownEnd(CDM.GetCachedSpellCooldown(spellID))
	if endsAt and endsAt > now and endsAt ~= watch.endsAt then SetEnd(watch, endsAt) end
	SetActive(watch, active)
end

local function CheckItem(itemID, watch)
	local endsAt = ItemEnd(itemID)
	if not endsAt then
		ForgetEnd(watch)
	elseif endsAt ~= watch.endsAt then
		SetEnd(watch, endsAt)
	end
	SetActive(watch, endsAt ~= nil)
end

local function HasUnknownEnd(watches)
	for _, watch in pairs(watches) do
		if watch.active and not watch.endsAt then return true end
	end
	return false
end

-- only for the ones that won't tell when they end
local function UpdatePolling()
	local isNeeded = HasUnknownEnd(spells) or HasUnknownEnd(items)
	if isNeeded and not poller then
		poller = C_Timer.NewTicker(POLL_EVERY, CheckAll)
	elseif poller and not isNeeded then
		poller:Cancel()
		poller = nil
	end
end

function CheckAll()
	for spellID, watch in pairs(spells) do CheckSpell(spellID, watch) end
	for itemID, watch in pairs(items) do CheckItem(itemID, watch) end
	UpdatePolling()
end

local CheckSoon = BUI.Dispatcher.New(CheckAll)

-- a talent can swap the spell, so a cast of its twin counts too
local twins = {}
local twinsConfig

local function FindTwins()
	wipe(twins)
	twinsConfig = C_ClassTalents.GetActiveConfigID()
	for spellID in pairs(spells) do
		for _, twin in ipairs(Tools.GetChoiceAlternatives(spellID) or {}) do twins[twin.spellID] = spellID end
	end
end

local function OnChargeCast(spellID, watch)
	CheckAll()
	local charges = C_Spell.GetSpellCharges(spellID)
	local start, duration = charges and SafeNum(charges.cooldownStartTime), charges and SafeNum(charges.cooldownDuration)
	if start and duration and duration > 0 and start + duration > GetTime() then SetEnd(watch, start + duration) end
end

local function OnCast(_, _, _, spellID)
	if not spells[spellID] and twinsConfig ~= C_ClassTalents.GetActiveConfigID() then FindTwins() end
	local watch = spells[spellID] or spells[twins[spellID]]
	if not watch then return end
	if Tools.IsChargeSpell(spellID) then return OnChargeCast(spellID, watch) end

	local now = GetTime()
	local endsAt = CooldownEnd(C_Spell.GetSpellCooldown(spellID))
	local isGuess = not endsAt
	if isGuess then
		local base = (GetSpellBaseCooldown(spellID) or 0) / 1000
		endsAt = base > SHORTEST and now + base or now
	end
	if endsAt > now then SetEnd(watch, endsAt, isGuess) end
	SetActive(watch, true)
	UpdatePolling()
end

-- which list it goes in, and the id to look for
local function Resolve(id)
	local slot = IconEngine.GetTrinketSlotNumber(id)
	if slot then return items, IconEngine.ResolveTrinketSlot(slot) end
	slot = IconEngine.GetRacialSlotNumber(id)
	if slot then return spells, CDM.ResolveRacialSlot(slot) end

	local number = IconEngine.EntryNumber(id)
	local isItem = IconEngine.GetCustomKeyID(id) and not C_SpellBook.IsSpellKnown(number) and C_Item.GetItemInfoInstant(number)
	return isItem and items or spells, number
end

local function CollectWatched()
	for _, list in ipairs({ spells, items }) do
		for _, watch in pairs(list) do ForgetEnd(watch) end
		wipe(list)
	end
	for _, key in ipairs(COOLDOWN_VIEWERS) do
		local settings = CDM.GetSettings(key)
		for id in pairs(settings.enabled and CDM.GetShowOnlyOnCD(settings) or {}) do
			local list, watchedID = Resolve(id)
			if watchedID then GetOrCreateTableEntry(list, watchedID, { viewers = {} }).viewers[key] = true end
		end
	end
	for spellID, watch in pairs(spells) do watch.active = IsSpellInUse(spellID) end
	for itemID, watch in pairs(items) do watch.active = ItemEnd(itemID) ~= nil end
end

function CDM.UpdateShowOnlyOnCDWatcher()
	CollectWatched()
	UpdatePolling()
	FindTwins()

	local isNeeded = next(spells) ~= nil or next(items) ~= nil
	if isNeeded == isWatching then return end
	isWatching = isNeeded
	if not isNeeded then return Events:UnregisterAll('CDM.ShowOnlyOnCD') end
	Events:Register('SPELL_UPDATE_COOLDOWN', 'CDM.ShowOnlyOnCD', CheckSoon)
	Events:Register('SPELL_UPDATE_CHARGES', 'CDM.ShowOnlyOnCD', CheckSoon)
	Events:Register('BAG_UPDATE_COOLDOWN', 'CDM.ShowOnlyOnCD', CheckSoon)
	Events:RegisterUnit('UNIT_SPELLCAST_SUCCEEDED', 'player', 'CDM.ShowOnlyOnCD', OnCast)
end

function CDM.IsShowOnlyOnCDActive(id)
	local spell, item = spells[id], items[id]
	return spell and spell.active or item and item.active or false
end

-- the swipe ran out, so the end we had for it is wrong
function CDM.OnCooldownWidgetDone(cooldown)
	if not isWatching then return end
	local icon = cooldown:GetParent()
	local iconData = CDM.FrameData[icon]
	local id = CDM.GetStableSpellID(icon) or iconData and (iconData.knownBaseID or iconData.knownOverrideID)
	if id then
		local watch = spells[id] or spells[twins[id]]
		if watch then ForgetEnd(watch) end
	else
		for _, watch in pairs(spells) do ForgetEnd(watch) end
	end
	CheckSoon()
end

local function HidesAtZero(key)
	local settings = CDM.GetSettings(key)
	return settings.enabled and next(CDM.GetHideWhenZero(settings)) ~= nil
end

local OnCountsChanged = BUI.Dispatcher.New(function()
	for _, key in ipairs(COOLDOWN_VIEWERS) do
		if HidesAtZero(key) and CDM.HideWhenZeroChanged(key) then CDM.MarkLayoutDirty(key) end
	end
end)

function CDM.UpdateHideWhenZeroWatcher()
	Events:UnregisterAll('CDM.HideWhenZero')
	if not HidesAtZero('essential') and not HidesAtZero('utility') then return end
	Events:Register('SPELL_UPDATE_CHARGES', 'CDM.HideWhenZero', OnCountsChanged)
	Events:Register('BAG_UPDATE_DELAYED', 'CDM.HideWhenZero', OnCountsChanged)
end

-- a refresh saves the layout, and that sends the event again. so one at a time, never in a fight
local isRefreshing = false
local waiting
local lastLayout

local RefreshLayout

function CDM.FlushPendingLayoutRefresh()
	if not waiting then return end
	local force = waiting == 'force'
	waiting = nil
	RefreshLayout(force)
end

local function RunRefresh()
	isRefreshing = true
	CDM.RefreshAll(true)
	C_Timer.After(0.2, function()
		isRefreshing = false
		CDM.FlushPendingLayoutRefresh()
	end)
end

function RefreshLayout(force)
	local isEditing = EditModeManagerFrame:IsShown()
	if isRefreshing or isEditing or InCombatLockdown() then
		waiting = (force or isEditing or waiting == 'force') and 'force' or 'check'
		if InCombatLockdown() then Events:AfterCombatSettled(CDM.FlushPendingLayoutRefresh, 'CDM.LayoutPending') end
		return
	end

	if not force then
		local layout = C_EditMode.GetLayouts().activeLayout
		if layout == lastLayout then return end
		lastLayout = layout
	end
	waiting = nil
	CDM.ForgetEditModeAnchors()
	C_Timer.After(0, RunRefresh)
end

local function OnTalents()
	Tools.InvalidateOverrideCache()
	Tools.InvalidateSpellBookIconCache()
	CDM.InvalidateClassSpellCache()
	CDM.MarkAllDirty()
	CDM.UpdateShowOnlyOnCDWatcher()
	CDM.UpdateHideWhenZeroWatcher()
end

function CDM.RegisterEvents()
	Events:OnTalentBurst('CDM', OnTalents)
	Events:Register('COOLDOWN_VIEWER_DATA_LOADED', 'CDM', function()
		CDM.InvalidateSkinCache()
		CDM.MarkAllDirty()
	end)
	Events:Register('EDIT_MODE_LAYOUTS_UPDATED', 'CDM.Layout', function() RefreshLayout() end)
	CDM.Custom.RegisterEvents()
end
