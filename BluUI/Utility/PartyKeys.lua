local _, BUI = ...

local PartyKeys = {}
BUI.PartyKeys = PartyKeys

local GetUnitName            = GetUnitName
local GetNormalizedRealmName = GetNormalizedRealmName
local UnitExists             = UnitExists
local IsSecret               = BUI.Tools.IsSecretValue

local PARTY_UNITS = { 'player', 'party1', 'party2', 'party3', 'party4' }
PartyKeys.UNITS = PARTY_UNITS

local keys = {}
local listeners = {}
local library

local function NameKey(name)
	if type(name) ~= 'string' or IsSecret(name) or name == '' then return nil end
	if name:find('-', 1, true) then return name end
	local realm = GetNormalizedRealmName()
	if type(realm) ~= 'string' or realm == '' then return name end
	return name .. '-' .. realm
end

local function Receive(level, mapID, score, sender)
	local key = NameKey(sender)
	if not key then return end
	local entry = keys[key]
	if not entry then
		entry = {}
		keys[key] = entry
	end
	entry.level, entry.mapID, entry.score = level, mapID, score
	for _, listener in pairs(listeners) do listener() end
end

function PartyKeys.Request()
	if not library then
		library = LibStub('LibKeystone')
		library.Register(PartyKeys, Receive)
	end
	library.Request('PARTY')
end

function PartyKeys.Listen(name, callback)
	listeners[name] = callback
end

local own = {}

function PartyKeys.Own()
	own.level = C_MythicPlus.GetOwnedKeystoneLevel() or 0
	own.mapID = C_MythicPlus.GetOwnedKeystoneChallengeMapID() or 0
	return own
end

function PartyKeys.ForUnit(unit)
	if unit == 'player' then return PartyKeys.Own() end
	local key = NameKey(GetUnitName(unit, true))
	return key and keys[key]
end

local function LeadsGroup(unit)
	if unit == 'player' and not IsInGroup() then return true end
	return UnitIsGroupLeader(unit)
end

function PartyKeys.LevelFor(mapID)
	local fallback, fallbackUnit
	for _, unit in ipairs(PARTY_UNITS) do
		local entry = UnitExists(unit) and PartyKeys.ForUnit(unit)
		if entry and entry.mapID == mapID and entry.level > 0 then
			if LeadsGroup(unit) then return entry.level, unit end
			if not fallback then fallback, fallbackUnit = entry.level, unit end
		end
	end
	return fallback, fallbackUnit
end
