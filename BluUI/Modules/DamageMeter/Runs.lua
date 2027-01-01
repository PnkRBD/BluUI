local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Fights = DamageMeter.Fights
local Events = BUI.Events
local IsSecret = BUI.Tools.IsSecretValue
local Meter = C_DamageMeter
local Encoding = C_EncodingUtil

local OVERALL = Enum.DamageMeterSessionType.Overall
local KEPT_RUNS = 3
local MOST_SPELLS = 40
local MOST_PULLS = 25
-- seconds, anything under this is one stray mob
local SHORTEST_PULL = 10
-- the game needs a moment to roll the whole key into one fight
local SETTLE = 2
-- 30 seconds for the game to give up everybody's name
local NAME_TRIES = 15
-- milliseconds a frame. a long fight has a lot to copy, all of it at once is a hitch
local COPY_TIME = 1

local PLAYER_FIELDS = { 'name', 'sourceGUID', 'sourceCreatureID', 'classFilename', 'totalAmount', 'amountPerSecond', 'isLocalPlayer', 'deathTimeSeconds' }
local SPELL_FIELDS = { 'spellID', 'totalAmount', 'amountPerSecond', 'creatureName' }
local UNIT_FIELDS = { 'unitName', 'unitClassFilename' }
local HIT_FIELDS = { 'event', 'spellId', 'spellName', 'sourceName', 'environmentalType', 'amount', 'currentHP', 'timestamp' }

-- clearing wipes the game's own fights, so a finished run gets copied here first
local Runs = {}
DamageMeter.Runs = Runs

-- spec icons are always secret and can't be saved, after a reload it's class icons
local specIcons = {}
-- unpacked once, then it stays open
local opened = {}
-- the run that's waiting to get saved
local finished
-- fights it's halfway through copying
local halfway = {}

function Runs.List()
	local character = BUI.db.char
	character.damageRuns = character.damageRuns or {}
	return character.damageRuns
end

function Runs.Find(id)
	if Fights.SPANS[id] then return end
	for _, run in ipairs(Runs.List()) do
		if run.id == id then return run end
		for _, pull in ipairs(run.pulls or {}) do
			if pull.id == id then return pull end
		end
	end
end

-- the run you're on, or the one your pull is from
function Runs.Holds(run, id)
	if run.id == id then return true end
	for _, pull in ipairs(run.pulls or {}) do
		if pull.id == id then return true end
	end
	return false
end

function Runs.Forget()
	BUI.db.char.damageRuns = nil
	Runs.last = nil
end

local function Pulls()
	local character = BUI.db.char
	character.damagePulls = character.damagePulls or {}
	return character.damagePulls
end

function Runs.ForgetPulls()
	BUI.db.char.damagePulls = nil
	BUI.db.char.damageSeen = nil
	wipe(halfway)
end

-- whatever is on the list by now has nothing to do with the next key
function Runs.SkipOld()
	Runs.ForgetPulls()
	local fights = Meter.GetAvailableCombatSessions()
	local newest = fights[#fights]
	if newest then BUI.db.char.damageSeen = { number = newest.sessionID, seconds = newest.durationSeconds } end
end

-- trash adds up in one fight, so an old one that got longer still counts
local function IsOld(session)
	local seen = BUI.db.char.damageSeen
	if not seen or session.sessionID > seen.number then return false end
	return session.sessionID < seen.number or session.durationSeconds == seen.seconds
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

local function CopyHits(player, source)
	local hits, maxHealth = Fights.LastHits(source)
	if IsSecret(maxHealth) then return end
	player.hits, player.maxHealth = {}, maxHealth
	for index, hit in ipairs(hits) do player.hits[index] = Copy(hit, HIT_FIELDS) end
end

local function CopyPlayers(fight, kind)
	local players = {}
	local sources = ReadPlayers(fight, kind.type)
	if kind.times then sources = Fights.RealDeaths(sources) end
	for _, source in ipairs(sources) do
		local player = Copy(source, PLAYER_FIELDS)
		player.isSaved = true
		-- never leave anybody out, a class says enough
		player.name = player.name or LOCALIZED_CLASS_NAMES_MALE[player.classFilename] or UNKNOWN
		if kind.times then CopyHits(player, source) end
		table.insert(players, player)
		if player.sourceGUID or player.sourceCreatureID then
			specIcons[KeyFor(player.sourceGUID, player.sourceCreatureID)] = source.specIconID
		end
	end
	return players
end

-- one player's spells is one job
local function QueueSpells(copy, saved, kind)
	for _, player in ipairs(saved.players) do
		if player.sourceGUID or player.sourceCreatureID then
			table.insert(copy.jobs, function()
				local key = KeyFor(player.sourceGUID, player.sourceCreatureID)
				saved.spells[key] = CopySpells(ReadSpells(copy.fight, kind.type, player))
			end)
		end
	end
end

-- and so is the players of one list
local function QueueList(copy, name, kind)
	-- dps and hps have the same spells as damage and healing. without the meter nobody gets to see them
	local hasSpells = not kind.plain and not kind.times and BUI.IsModuleEnabled('damageMeter')
	table.insert(copy.jobs, function()
		local saved = { players = CopyPlayers(copy.fight, kind), spells = {} }
		copy.lists[name] = saved
		if hasSpells then QueueSpells(copy, saved, kind) end
	end)
end

local function NewCopy(fight, seconds)
	local copy = { fight = fight, seconds = seconds, lists = {}, jobs = {} }
	for name, kind in pairs(Fights.KINDS) do QueueList(copy, name, kind) end
	return copy
end

-- a bit each frame, nil until the last of it is in.
-- a key has a lot of pulls, plain tables would bloat the settings file
local function CopyLists(fight, seconds)
	local key = fight or 'overall'
	local copy = halfway[key]
	-- the fight got longer since, what's copied so far is from before
	if not copy or copy.seconds ~= seconds then copy = NewCopy(fight, seconds) end
	halfway[key] = copy
	local deadline = debugprofilestop() + COPY_TIME
	while copy.jobs[1] do
		table.remove(copy.jobs)()
		if debugprofilestop() > deadline then return end
	end
	halfway[key] = nil
	return Encoding.EncodeBase64(Encoding.CompressString(Encoding.SerializeCBOR(copy.lists)))
end

function Runs.Unpack(saved)
	return Encoding.DeserializeCBOR(Encoding.DecompressString(Encoding.DecodeBase64(saved.packed)))
end

local function ListsOf(saved)
	-- runs from before the packing
	if saved.lists then return saved.lists end
	opened[saved.id] = opened[saved.id] or Runs.Unpack(saved)
	return opened[saved.id]
end

-- a key ends up as one long fight, newest first or it finds the key before this one.
-- too short and it's just the last boss, too long and the game's clock is off, then overall has to do
local function WholeKey(seconds)
	local fights = Meter.GetAvailableCombatSessions()
	for index = #fights, 1, -1 do
		local length = fights[index].durationSeconds
		if length and length > seconds / 2 and length < seconds * 2 then return fights[index].sessionID, length end
	end
end

-- no fight number means the overall list
function Runs.Everything(keySeconds)
	local fight, length
	if keySeconds then fight, length = WholeKey(keySeconds) end
	return fight, length or Meter.GetSessionDurationSeconds(OVERALL) or 0
end

-- some names stay hidden a while longer than the numbers
local function HidesNames(players)
	for _, player in ipairs(players) do
		if IsSecret(player.name) or IsSecret(player.sourceGUID) then return true end
	end
	return false
end

local function IsCopied(session)
	for _, pull in ipairs(Pulls()) do
		if pull.number == session.sessionID and pull.seconds == session.durationSeconds then return true end
	end
	return false
end

local function IsReady(session, takesHidden)
	local players = ReadPlayers(session.sessionID, Fights.KINDS.damage.type)
	local first = players[1]
	if not first or IsSecret(first.totalAmount) then return false end
	return takesHidden or not HidesNames(players)
end

local function NextPull(takesHidden)
	local whole = finished and finished.seconds and WholeKey(finished.seconds)
	for _, session in ipairs(Meter.GetAvailableCombatSessions()) do
		local seconds = session.durationSeconds
		local isPull = session.sessionID ~= whole and seconds and not IsSecret(seconds) and seconds >= SHORTEST_PULL
		if isPull and not IsOld(session) and not IsCopied(session) and IsReady(session, takesHidden) then return session end
	end
end

local function CopyPull(session)
	local packed = CopyLists(session.sessionID, session.durationSeconds)
	if not packed then return end
	local pulls = Pulls()
	local last = pulls[#pulls]
	-- the clock runs on a bit after a fight, the longer copy replaces the first one
	if last and last.number == session.sessionID then table.remove(pulls) end
	table.insert(pulls, {
		number = session.sessionID,
		name = Fights.NameOf(session),
		seconds = session.durationSeconds,
		length = Fights.LengthText(session.durationSeconds),
		packed = packed,
	})
end

-- every frame till they're all in
local function CopyPulls()
	-- you're dead but the rest fights on, half a pull is no good
	if InCombatLockdown() or BUI.Tools.IsGroupInCombat() then return end
	local session = NextPull(false)
	if not session then return end
	CopyPull(session)
	C_Timer.After(0, CopyPulls)
end

local CopyNow = BUI.Dispatcher.New(CopyPulls)
-- again for the names that weren't open yet
local CopyLate = BUI.Dispatcher.NewDelayed(CopyPulls, SETTLE)

-- once the key is done the game might only have the whole thing left, so grab every pull on the way
function Runs.FightEnded()
	local _, instanceType, _, _, _, _, _, map = GetInstanceInfo()
	if instanceType ~= 'party' then return end
	-- left the last dungeon halfway
	if Pulls().map ~= map then BUI.db.char.damagePulls = { map = map } end
	CopyNow()
	CopyLate()
end

-- newest first like the runs, the short ones go when there's too many
local function TakePulls(runID)
	local pulls = Pulls()
	Runs.ForgetPulls()
	pulls.map = nil
	table.sort(pulls, function(left, right) return left.seconds > right.seconds end)
	for index = #pulls, MOST_PULLS + 1, -1 do pulls[index] = nil end
	table.sort(pulls, function(left, right) return left.number > right.number end)
	for index, pull in ipairs(pulls) do pull.id = runID .. '/' .. index end
	return pulls
end

-- nil while it's still copying
local function Save(name, keySeconds)
	local fight, length = Runs.Everything(keySeconds)
	local packed = CopyLists(fight, length)
	if not packed then return end
	local id = 'run' .. GetServerTime()
	local run = { id = id, name = name, seconds = length, length = Fights.LengthText(length), packed = packed, pulls = TakePulls(id) }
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
	local players = ListsOf(run)[kindName].players
	return players, Most(kindName, players)
end

function Runs.Spells(run, kindName, player)
	local saved = ListsOf(run)[Fights.KINDS[kindName].plain or kindName]
	local spells = saved.spells[KeyFor(player.guid, player.creatureID)] or {}
	return spells, Most(kindName, spells)
end

function Runs.SpecIcon(source)
	return specIcons[KeyFor(source.sourceGUID, source.sourceCreatureID)]
end

-- still hidden while somebody is fighting
function Runs.IsHidden()
	local first = ReadPlayers(nil, Fights.KINDS.damage.type)[1]
	return InCombatLockdown() or first and IsSecret(first.totalAmount)
end

-- the summary after a key wants its numbers saved, the meter might want to keep its fights
local function CleanUp()
	if BUI.IsModuleEnabled('damageMeter') and BUI.GetDB().damageMeter.clearOnFinish then
		Meter.ResetAllCombatSessions()
	else
		Runs.SkipOld()
	end
end

local SaveAndClear

local function Wait()
	Events:AfterCombat(function() C_Timer.After(SETTLE, SaveAndClear) end, 'DamageMeter.Run')
end

function SaveAndClear()
	if Runs.IsHidden() then
		Wait()
		return
	end
	local players = ReadPlayers(nil, Fights.KINDS.damage.type)
	if finished.tries < NAME_TRIES and HidesNames(players) then
		finished.tries = finished.tries + 1
		Wait()
		return
	end
	-- whatever didn't get copied on the way
	local pull = NextPull(true)
	if pull then
		CopyPull(pull)
		C_Timer.After(0, SaveAndClear)
		return
	end
	if players[1] then
		local run = Save(finished.name, finished.seconds)
		if not run then
			C_Timer.After(0, SaveAndClear)
			return
		end
		Runs.last = run
		BUI.NotifyModuleChange('damageRunSaved')
	end
	finished = nil
	CleanUp()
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
