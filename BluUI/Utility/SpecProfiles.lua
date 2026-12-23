local _, BUI = ...

local SpecProfiles = {}
BUI.SpecProfiles = SpecProfiles

local function Store()
	local character = BUI.db.char
	character.specProfiles = character.specProfiles or { enabled = false, map = {} }
	return character.specProfiles
end

local function Announce()
	BUI.Print('Spec profile: |cff' .. BUI.C.COLOR_PINK .. BUI.db:GetCurrentProfile() .. '|r')
end

local function Apply()
	local store = Store()
	local specID = PlayerUtil.GetCurrentSpecID()
	local wanted = store.enabled and specID and store.map[specID]
	if not wanted or wanted == BUI.db:GetCurrentProfile() then return false end
	-- somebody deleted it
	if not tContains(BUI.db:GetProfiles(), wanted) then
		store.map[specID] = nil
		return false
	end
	BUI.db:SetProfile(wanted)
	return true
end

local function ApplyAndAnnounce()
	if Apply() then Announce() end
end

function SpecProfiles.IsEnabled()
	return Store().enabled
end

function SpecProfiles.SetEnabled(enabled)
	local store = Store()
	store.enabled = enabled and true or false
	if not store.enabled then return end
	local specID = PlayerUtil.GetCurrentSpecID()
	if specID and not store.map[specID] then store.map[specID] = BUI.db:GetCurrentProfile() end
	ApplyAndAnnounce()
end

function SpecProfiles.SetSpecProfile(specID, profileName)
	Store().map[specID] = profileName
	ApplyAndAnnounce()
end

function SpecProfiles.GetProfileForSpec(specID)
	return Store().map[specID]
end

function SpecProfiles.GetPlayerSpecs()
	local specs = {}
	for index = 1, GetNumSpecializations() do
		local specID, name, _, icon = C_SpecializationInfo.GetSpecializationInfo(index)
		if specID then table.insert(specs, { index = index, id = specID, name = name, icon = icon }) end
	end
	return specs
end

-- LibDualSpec did this before us
local function TakeFromLibDualSpec(store, old)
	store.enabled = old.enabled and true or false
	for _, spec in ipairs(SpecProfiles.GetPlayerSpecs()) do
		local profile = old[spec.index]
		if type(profile) == 'string' then store.map[spec.id] = profile end
	end
end

-- older BluUI kept one list for the whole account
local function TakeFromAccount(store, old)
	store.enabled = old.enabled and true or false
	for specID, profile in pairs(old.map) do
		if type(profile) == 'string' then store.map[specID] = profile end
	end
end

local function TakeOldSettings(store)
	local characterKey = UnitName('player') .. ' - ' .. GetRealmName()
	local namespace = BluUI_DB.namespaces and BluUI_DB.namespaces['LibDualSpec-1.0']
	local dualSpec = namespace and namespace.char and namespace.char[characterKey]
	local account = BUI.db.global.specProfiles
	if type(dualSpec) == 'table' then
		TakeFromLibDualSpec(store, dualSpec)
	elseif type(account) == 'table' and type(account.map) == 'table' then
		TakeFromAccount(store, account)
	end
end

function SpecProfiles.ApplyOnLogin()
	if not BUI.db.char.specProfiles and GetNumSpecializations() > 0 then TakeOldSettings(Store()) end

	-- too early sometimes, the game doesn't know your spec yet
	if not PlayerUtil.GetCurrentSpecID() then
		BUI.Events:Once('PLAYER_ENTERING_WORLD', 'SpecProfiles.LateLogin', ApplyAndAnnounce)
		return
	end

	-- nothing is loaded yet, so nobody needs to hear about the switch
	BUI._suppressProfileCallback = true
	local switched = Apply()
	BUI._suppressProfileCallback = false
	if not switched then return end
	BUI.MigrateProfile(BUI.GetDB())
	BUI.Skinning.SeedSkinStates()
	Announce()
end

BUI.Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'SpecProfiles', function()
	BUI.Events:AfterCombat(ApplyAndAnnounce, 'SpecProfiles.Apply')
end)
