local _, BUI = ...

local PartyKeys = {}
BUI.PartyKeys = PartyKeys

PartyKeys.UNITS = { 'player', 'party1', 'party2', 'party3', 'party4' }

local keys = {}
local listeners = {}
local own = {}
local library

-- people from your own realm come without one
local function FullName(name)
	if type(name) ~= 'string' or BUI.Tools.IsSecretValue(name) or name == '' then return nil end
	if name:find('-', 1, true) then return name end
	local realm = GetNormalizedRealmName()
	if not realm or realm == '' then return name end
	return name .. '-' .. realm
end

local function Receive(level, mapID, score, sender)
	local name = FullName(sender)
	if not name then return end
	keys[name] = keys[name] or {}
	local key = keys[name]
	key.level, key.mapID, key.score = level, mapID, score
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

function PartyKeys.ForUnit(unit)
	if unit == 'player' then
		own.level = C_MythicPlus.GetOwnedKeystoneLevel() or 0
		own.mapID = C_MythicPlus.GetOwnedKeystoneChallengeMapID() or 0
		return own
	end
	local name = FullName(GetUnitName(unit, true))
	return name and keys[name]
end

-- the game only knows some of them, the rest comes along with their key
function PartyKeys.Score(unit)
	local summary = C_PlayerInfo.GetPlayerMythicPlusRatingSummary(unit)
	local score = summary and summary.currentSeasonScore
	if not BUI.Tools.IsSecretValue(score) and score and score > 0 then return score end
	local key = PartyKeys.ForUnit(unit)
	if key and key.score and key.score > 0 then return key.score end
end

local function LeadsGroup(unit)
	return unit == 'player' and not IsInGroup() or UnitIsGroupLeader(unit)
end

-- the leader's key wins over everybody else's
function PartyKeys.LevelFor(mapID)
	local level, owner
	for _, unit in ipairs(PartyKeys.UNITS) do
		local key = UnitExists(unit) and PartyKeys.ForUnit(unit)
		if key and key.mapID == mapID and key.level > 0 then
			if LeadsGroup(unit) then return key.level, unit end
			if not level then level, owner = key.level, unit end
		end
	end
	return level, owner
end
