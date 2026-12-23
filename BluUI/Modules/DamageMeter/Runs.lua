local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Fights = DamageMeter.Fights
local Events = BUI.Events
local IsSecret = BUI.Tools.IsSecretValue
local Meter = C_DamageMeter

local OVERALL = Enum.DamageMeterSessionType.Overall
local KEPT_RUNS = 3
local MOST_SPELLS = 40
-- the game needs a moment to roll the whole key into one fight
local SETTLE = 2
-- 30 seconds for the game to give up everybody's name
local NAME_TRIES = 15

local PLAYER_FIELDS = { 'name', 'sourceGUID', 'sourceCreatureID', 'classFilename', 'totalAmount', 'amountPerSecond', 'isLocalPlayer', 'deathTimeSeconds' }
local SPELL_FIELDS = { 'spellID', 'totalAmount', 'amountPerSecond', 'creatureName' }
local UNIT_FIELDS = { 'unitName', 'unitClassFilename' }

-- clearing wipes the game's own fights, so a finished run gets copied here first
local Runs = {}
DamageMeter.Runs = Runs

-- spec icons are always secret and can't be saved, after a reload it's class icons
local specIcons = {}

function Runs.List()
	local character = BUI.db.char
	character.damageRuns = character.damageRuns or {}
	return character.damageRuns
end

function Runs.Find(id)
	for _, run in ipairs(Runs.List()) do
		if run.id == id then return run end
	end
end

function Runs.Forget()
	BUI.db.char.damageRuns = nil
	Runs.last = nil
end

local function Copy(from, fields)
	local copy = {}
	for _, field in ipairs(fields) do
		if not IsSecret(from[field]) then copy[field] = from[field] end
	end
	return copy
end

-- no fight number is the overall list
local function ReadPlayers(fight, list)
	if fight then return Meter.GetCombatSessionFromID(fight, list).combatSources end
	return Meter.GetCombatSessionFromType(OVERALL, list).combatSources
end

local function ReadSpells(fight, list, source)
	local guid, creatureID = source.sourceGUID, source.sourceCreatureID
	if fight then return Meter.GetCombatSessionSourceFromID(fight, list, guid, creatureID).combatSpells end
	return Meter.GetCombatSessionSourceFromType(OVERALL, list, guid, creatureID).combatSpells
end

local function KeyFor(guid, creatureID)
	return tostring(guid or creatureID)
end

local function CopySpells(spells)
	local copies = {}
	for index = 1, math.min(#spells, MOST_SPELLS) do
		local copy = Copy(spells[index], SPELL_FIELDS)
		copy.combatSpellDetails = Copy(spells[index].combatSpellDetails, UNIT_FIELDS)
		copies[index] = copy
	end
	return copies
end

local function CopyList(fight, kind)
	local saved = { players = {}, spells = {} }
	for _, source in ipairs(ReadPlayers(fight, kind.type)) do
		local player = Copy(source, PLAYER_FIELDS)
		player.isSaved = true
		-- never leave anybody out, a class says enough
		player.name = player.name or LOCALIZED_CLASS_NAMES_MALE[player.classFilename] or UNKNOWN
		table.insert(saved.players, player)
		if player.sourceGUID or player.sourceCreatureID then
			local key = KeyFor(player.sourceGUID, player.sourceCreatureID)
			specIcons[key] = source.specIconID
			-- dps and hps have the same spells as damage and healing
			if not kind.plain and not kind.times then saved.spells[key] = CopySpells(ReadSpells(fight, kind.type, player)) end
		end
	end
	return saved
end

-- a key ends up as one long fight, newest first or it finds the key before this one.
-- too short and it's just the last boss, then overall has to do
local function WholeKey(seconds)
	local fights = Meter.GetAvailableCombatSessions()
	for index = #fights, 1, -1 do
		local length = fights[index].durationSeconds
		if length and length > seconds / 2 then return fights[index].sessionID, length end
	end
end

local function Save(name, keySeconds)
	local fight, length
	if keySeconds then fight, length = WholeKey(keySeconds) end
	if not fight then length = Meter.GetSessionDurationSeconds(OVERALL) or 0 end

	local run = { id = 'run' .. GetServerTime(), name = name, length = Fights.Clock(length), lists = {} }
	for kindName, kind in pairs(Fights.KINDS) do run.lists[kindName] = CopyList(fight, kind) end
	local runs = Runs.List()
	table.insert(runs, 1, run)
	runs[KEPT_RUNS + 1] = nil
	return run
end

local function Most(kindName, entries)
	local most = 0
	for _, entry in ipairs(entries) do most = math.max(most, Fights.Measure(kindName, entry)) end
	return most
end

function Runs.Players(run, kindName)
	local players = run.lists[kindName].players
	return players, Most(kindName, players)
end

function Runs.Spells(run, kindName, player)
	local saved = run.lists[Fights.KINDS[kindName].plain or kindName]
	local spells = saved.spells[KeyFor(player.guid, player.creatureID)] or {}
	return spells, Most(kindName, spells)
end

function Runs.SpecIcon(source)
	return specIcons[KeyFor(source.sourceGUID, source.sourceCreatureID)]
end

local finished

-- some names stay hidden a while longer than the numbers
local function HidesNames(players)
	for _, player in ipairs(players) do
		if IsSecret(player.name) or IsSecret(player.sourceGUID) then return true end
	end
	return false
end

local SaveAndClear

local function Wait()
	Events:AfterCombat(function() C_Timer.After(SETTLE, SaveAndClear) end, 'DamageMeter.Run')
end

function SaveAndClear()
	local players = ReadPlayers(nil, Fights.KINDS.damage.type)
	local first = players[1]
	-- still hidden while somebody is fighting
	if InCombatLockdown() or first and IsSecret(first.totalAmount) then
		Wait()
		return
	end
	if finished.tries < NAME_TRIES and HidesNames(players) then
		finished.tries = finished.tries + 1
		Wait()
		return
	end
	if first then Runs.last = Save(finished.name, finished.seconds) end
	finished = nil
	Meter.ResetAllCombatSessions()
end

function Runs.Finish(event)
	if finished then return end
	if event == 'CHALLENGE_MODE_COMPLETED' then
		local key = C_ChallengeMode.GetChallengeCompletionInfo()
		local dungeon = C_ChallengeMode.GetMapUIInfo(key.mapChallengeModeID)
		finished = { name = ('%s +%d'):format(dungeon, key.level), seconds = key.time / 1000 }
	else
		finished = { name = (GetInstanceInfo()) }
	end
	finished.tries = 0
	Wait()
end
