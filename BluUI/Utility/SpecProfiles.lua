local _, BUI = ...

local SpecProfiles = {}
BUI.SpecProfiles = SpecProfiles

-- characters are named the way AceDB saves them, "Name - Realm"
local function Saved(character)
	local everything = BUI.db.sv.char[character]
	return everything and everything.specProfiles
end

-- only for writing. just looking would make one, and then nobody picks up the old settings
local function Store(character)
	local everyone = BUI.db.sv.char
	everyone[character] = everyone[character] or {}
	local everything = everyone[character]
	everything.specProfiles = everything.specProfiles or { enabled = false, map = {} }
	return everything.specProfiles
end

local function Exists(name)
	return tContains(BUI.db:GetProfiles(), name)
end

local function Announce()
	BUI.Print('Spec profile: |cff' .. BUI.C.COLOR_PINK .. BUI.db:GetCurrentProfile() .. '|r')
end

local function Apply()
	local store = Store(BUI.db.keys.char)
	local specID = PlayerUtil.GetCurrentSpecID()
	local wanted = store.enabled and specID and store.map[specID]
	if not wanted or wanted == BUI.db:GetCurrentProfile() then return false end
	-- somebody deleted it
	if not Exists(wanted) then
		store.map[specID] = nil
		return false
	end
	BUI.db:SetProfile(wanted)
	return true
end

local function ApplyAndAnnounce()
	if Apply() then Announce() end
end

local function ApplyIfMine(character)
	if character == BUI.db.keys.char then ApplyAndAnnounce() end
end

-- class and last login, nothing if it hasn't been on in ages
function SpecProfiles.Known(character)
	local name, realm = character:match('^(.-) %- (.+)$')
	local seen = BUI.db.global.altOverview[name .. '-' .. realm]
	if seen then return seen.class, seen.lastSeen end

	-- taken off the Dashboard, the gold list still has it
	local gold = BUI.db.global.datatextGold[realm]
	local other = gold and gold[name]
	if other then return other.class, other.seen end
end

function SpecProfiles.SpecsOf(character)
	local specs = {}
	local class = SpecProfiles.Known(character)
	for _, classID in ipairs(C_SpecializationInfo.GetAllClassIDs()) do
		if C_CreatureInfo.GetClassInfo(classID).classFile == class then
			for index = 1, C_SpecializationInfo.GetNumSpecializationsForClassID(classID) do
				local specID, name = GetSpecializationInfoForClassID(classID, index)
				specs[index] = { id = specID, name = name }
			end
		end
	end
	return specs
end

function SpecProfiles.IsOn(character)
	local store = Saved(character)
	return store ~= nil and store.enabled
end

function SpecProfiles.ProfileFor(character, specID)
	local name = Saved(character).map[specID]
	return name and Exists(name) and name or BUI.db.sv.profileKeys[character]
end

function SpecProfiles.Uses(character, name)
	if not SpecProfiles.IsOn(character) then return BUI.db.sv.profileKeys[character] == name end
	for _, spec in ipairs(SpecProfiles.SpecsOf(character)) do
		if SpecProfiles.ProfileFor(character, spec.id) == name then return true end
	end
	return false
end

-- every spec keeps what it had last time, the rest start on the profile it's on now
function SpecProfiles.Start(character)
	local store = Store(character)
	for _, spec in ipairs(SpecProfiles.SpecsOf(character)) do
		store.map[spec.id] = SpecProfiles.ProfileFor(character, spec.id)
	end
	store.enabled = true
	ApplyIfMine(character)
end

function SpecProfiles.Give(character, specID, name)
	Store(character).map[specID] = name
	ApplyIfMine(character)
end

-- one profile for all its specs
function SpecProfiles.Use(character, name)
	Store(character).enabled = false
	if character == BUI.db.keys.char then
		BUI.db:SetProfile(name)
	else
		BUI.db.sv.profileKeys[character] = name
	end
end

-- your spec takes it too, or the next login puts the old one back
function SpecProfiles.SwitchTo(name)
	local character = BUI.db.keys.char
	if SpecProfiles.IsOn(character) then Store(character).map[PlayerUtil.GetCurrentSpecID()] = name end
	BUI.db:SetProfile(name)
end

-- LibDualSpec did this before us
local function TakeFromLibDualSpec(store, old)
	store.enabled = old.enabled and true or false
	for index = 1, GetNumSpecializations() do
		local specID = C_SpecializationInfo.GetSpecializationInfo(index)
		if specID and type(old[index]) == 'string' then store.map[specID] = old[index] end
	end
end

-- older BluUI kept one list for the whole account
local function TakeFromAccount(store, old)
	store.enabled = old.enabled and true or false
	for specID, profile in pairs(old.map) do
		if type(profile) == 'string' then store.map[specID] = profile end
	end
end

local function TakeOldSettings(character)
	local store = Store(character)
	local namespace = BluUI_DB.namespaces and BluUI_DB.namespaces['LibDualSpec-1.0']
	local dualSpec = namespace and namespace.char and namespace.char[character]
	local account = BUI.db.global.specProfiles
	if type(dualSpec) == 'table' then
		TakeFromLibDualSpec(store, dualSpec)
	elseif type(account) == 'table' and type(account.map) == 'table' then
		TakeFromAccount(store, account)
	end
end

function SpecProfiles.ApplyOnLogin()
	if not BUI.db.char.specProfiles and GetNumSpecializations() > 0 then TakeOldSettings(BUI.db.keys.char) end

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
