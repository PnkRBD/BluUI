local _, BUI = ...

local Events = BUI.Events
local PartyKeys = BUI.PartyKeys
local Fights, Runs = BUI.DamageMeter.Fights, BUI.DamageMeter.Runs
local IsSecret = BUI.Tools.IsSecretValue

local KeySummary = {}
BUI.KeySummary = KeySummary

local KEY = 'KeySummary'
local RUNNING_KEY = 'KeySummary.Running'
local DONE_KEY = 'KeySummary.Done'
-- by their names on the damage meter
local KINDS = { 'damage', 'healing', 'interrupts', 'dispels', 'avoidable' }
-- seconds, combat starts just before the boss does and that's no pull
local BLINK = 3
-- the death count goes up a bit before anybody is flagged as dead
local FLAG_WAIT = 0.3
-- the game needs a moment after the key, and so do other people's keys
local SETTLE = 3
local KEY_TRIES = 3

-- the key you're on, or the one you just finished
local run
-- a finished one that still waits for the damage meter
local unsorted
local pulledAt
local wasDead = {}

local function KeyClock()
	for _, timer in ipairs({ GetWorldElapsedTimers() }) do
		local _, elapsed, kind = GetWorldElapsedTime(timer)
		if kind == Enum.WorldElapsedTimerTypes.ChallengeMode then return elapsed end
	end
end

local function ReadGroup()
	local people = {}
	for _, unit in ipairs(PartyKeys.UNITS) do
		if UnitExists(unit) then
			local key = PartyKeys.ForUnit(unit)
			table.insert(people, {
				guid = UnitGUID(unit),
				name = GetUnitName(unit, true),
				class = UnitClassBase(unit),
				isMe = unit == 'player',
				before = PartyKeys.Score(unit),
				hadMap = key and key.mapID,
			})
		end
	end
	return people
end

local function ReadBest(map)
	local timed, late = C_MythicPlus.GetSeasonBestForMap(map)
	local best = timed or late
	if best and not IsSecret(best.level) then return { seconds = best.durationSec, level = best.level } end
end

local function CountDeaths()
	local count, lost = C_ChallengeMode.GetDeathCount()
	run.deathCount, run.timeLost = count or 0, lost or 0
end

local function NewRun(map)
	run = { map = map, best = ReadBest(map), people = ReadGroup(), fights = {}, deaths = {} }
	CountDeaths()
end

local function OpenFight(name)
	table.insert(run.fights, { name = name, from = KeyClock() })
end

-- trash has no name. the pulls between two bosses are one fight, like on the damage meter
local function OnCombat()
	pulledAt = KeyClock()
	local last = run.fights[#run.fights]
	local isBossDone = last and last.name and last.till
	if not last or isBossDone then OpenFight() end
end

local function OnCombatEnd()
	local last = run.fights[#run.fights]
	if last and not last.name then last.till = KeyClock() end
	pulledAt = nil
	Runs.FightEnded()
end

local function EndTrash()
	local trash = run.fights[#run.fights]
	if not trash or trash.name then return end
	local now = KeyClock()
	if pulledAt and now - pulledAt > BLINK then
		trash.till = now
	elseif not trash.till then
		table.remove(run.fights)
	end
end

local function OnBossStart(_, _, name)
	EndTrash()
	OpenFight(name)
end

-- the last one can take the key's clock with it, that gets filled in at the end
local function OnBossEnd()
	local boss = run.fights[#run.fights]
	-- turned on halfway through the fight
	if boss and boss.name then boss.till = KeyClock() end
end

local function NewlyDead()
	local dead = {}
	for _, unit in ipairs(PartyKeys.UNITS) do
		local guid = UnitExists(unit) and UnitGUID(unit)
		if guid then
			local isDead = UnitIsDeadOrGhost(unit) and not UnitIsFeignDeath(unit)
			if isDead and not wasDead[guid] then table.insert(dead, guid) end
			wasDead[guid] = isDead
		end
	end
	return dead
end

local function FindDead(deaths)
	local dead = NewlyDead()
	for _, death in ipairs(deaths) do
		if not death.who then death.who = table.remove(dead, 1) end
	end
end

local function OnDeath()
	CountDeaths()
	for _ = #run.deaths + 1, run.deathCount do
		table.insert(run.deaths, { at = KeyClock(), fight = #run.fights })
	end
	local deaths = run.deaths
	C_Timer.After(FLAG_WAIT, function() FindDead(deaths) end)
end

-- the game hides who they are for a while, but never what they play
local function PersonFor(people, source)
	local guid = source.sourceGUID
	local isHidden = IsSecret(guid) or not guid
	local suspects = {}
	for _, person in ipairs(people) do
		if source.isLocalPlayer and person.isMe then return person end
		if not isHidden and person.guid == guid then return person end
		if person.class == source.classFilename and not person.isMe then table.insert(suspects, person) end
	end
	if isHidden and #suspects == 1 then return suspects[1] end
end

local function AddNumbers(people, fight, Players)
	fight.numbers = fight.numbers or {}
	for _, kind in ipairs(KINDS) do
		for _, source in ipairs((Players(kind))) do
			local person = PersonFor(people, source)
			if person then
				local own = fight.numbers[person.guid] or {}
				fight.numbers[person.guid] = own
				own[kind] = (own[kind] or 0) + source.totalAmount
			end
		end
	end
end

-- the names take up to half a minute, this has most of them right away
local function ReadWhole()
	if not unsorted or Runs.IsHidden() then return end
	local fight, seconds = Runs.Everything(unsorted.seconds)
	unsorted.whole = { seconds = seconds }
	AddNumbers(unsorted.people, unsorted.whole, function(kind) return Fights.Players(kind, fight or 'overall') end)
	KeySummary.Repaint()
end

-- bosses go by name, anything else is the trash that comes next
local function FightFor(fights, pull, first)
	local trash
	for index = first, #fights do
		local name = fights[index].name
		if name and pull.name:find(name, 1, true) then return index end
		if not name then trash = trash or index end
	end
	return trash
end

local function AddDeaths(people, players, killed)
	table.sort(players, function(left, right) return (left.deathTimeSeconds or 0) < (right.deathTimeSeconds or 0) end)
	for _, source in ipairs(players) do
		local person = PersonFor(people, source)
		if person then table.insert(killed, { who = person.guid, by = Fights.Amount('deaths', source) }) end
	end
end

local function NameKillers(deaths, killed)
	for _, death in ipairs(deaths) do
		for index, known in ipairs(killed) do
			if not death.who or death.who == known.who then
				death.who, death.by = known.who, known.by
				table.remove(killed, index)
				break
			end
		end
	end
end

-- one a frame, all of them at once is a hitch
local function SortPulls(sorted, pulls)
	local killed, first, left = {}, 1, #pulls

	local function TakeNext()
		local pull = pulls[left]
		if not pull then
			NameKillers(sorted.deaths, killed)
			KeySummary.Repaint()
			return
		end

		left = left - 1
		local index = FightFor(sorted.fights, pull, first)
		if index then
			local fight, lists = sorted.fights[index], Runs.Unpack(pull)
			if fight.name then first = index + 1 end
			fight.seconds = (fight.seconds or 0) + pull.seconds
			AddNumbers(sorted.people, fight, function(kind) return lists[kind].players end)
			AddDeaths(sorted.people, lists.deaths.players, killed)
		end
		C_Timer.After(0, TakeNext)
	end

	TakeNext()
end

local function TakeSaved()
	if not unsorted then return end
	local sorted, saved = unsorted, Runs.last
	unsorted = nil
	local lists = Runs.Unpack(saved)
	sorted.whole = { seconds = saved.seconds }
	AddNumbers(sorted.people, sorted.whole, function(kind) return lists[kind].players end)
	KeySummary.Repaint()
	SortPulls(sorted, saved.pulls)
end

local function PersonWith(guid)
	for _, person in ipairs(run.people) do
		if person.guid == guid then return person end
	end
end

local function ReadKey(person, unit)
	local key, map, level, score = PartyKeys.ForUnit(unit), person.keyMap, person.keyLevel, person.after
	if key and key.level > 0 then person.keyMap, person.keyLevel = key.mapID, key.level end
	-- it can take a moment to go up, it never goes down
	person.after = math.max(score or 0, PartyKeys.Score(unit) or 0)
	return person.keyMap ~= map or person.keyLevel ~= level or person.after ~= score
end

-- your bags change all the time after a key, mostly it's nothing new
local function ReadKeys()
	local isNew = false
	for _, unit in ipairs(PartyKeys.UNITS) do
		local person = UnitExists(unit) and PersonWith(UnitGUID(unit))
		if person and ReadKey(person, unit) then isNew = true end
	end
	if isNew then KeySummary.Repaint() end
end

local function AskForKeys(tries)
	-- left the dungeon before the last try
	if not run then return end
	PartyKeys.Request()
	ReadKeys()
	if tries > 1 then C_Timer.After(SETTLE, function() AskForKeys(tries - 1) end) end
end

local function OnLoot(_, _, _, link, _, name)
	for _, person in ipairs(run.people) do
		if person.name == Ambiguate(name, 'none') then
			person.loot = person.loot or {}
			table.insert(person.loot, link)
		end
	end
	KeySummary.Repaint()
end

local RUNNING = {
	PLAYER_REGEN_DISABLED = OnCombat,
	PLAYER_REGEN_ENABLED = OnCombatEnd,
	ENCOUNTER_START = OnBossStart,
	ENCOUNTER_END = OnBossEnd,
	CHALLENGE_MODE_DEATH_COUNT_UPDATED = OnDeath,
}

local DONE = {
	ENCOUNTER_LOOT_RECEIVED = OnLoot,
	BAG_UPDATE_DELAYED = ReadKeys,
}

local function Listen(key, events)
	for event, callback in pairs(events) do Events:Register(event, key, callback) end
end

local function OnKeyStart()
	if not BUI.GetDB().keySummary.enabled then return end
	-- the event sends the dungeon's own number, the finish goes by the key's
	NewRun(C_ChallengeMode.GetActiveChallengeMapID())
	pulledAt = nil
	wipe(wasDead)
	Runs.SkipOld()
	-- a reload halfway shouldn't lose it
	BUI.db.char.keyRunning = run
	Listen(RUNNING_KEY, RUNNING)
end

local function CloseRun(result)
	run.level, run.seconds = result.level, result.time / 1000
	run.isTimed, run.upgrades = result.onTime, result.keystoneUpgradeLevels
	run.oldRating, run.rating = result.oldOverallDungeonScore, result.newOverallDungeonScore
	for _, fight in ipairs(run.fights) do fight.till = fight.till or run.seconds end
	for _, person in ipairs(run.people) do
		if person.isMe then person.before, person.after = run.oldRating or person.before, run.rating end
	end
	BUI.db.char.keySummary, BUI.db.char.keyRunning = run, nil
end

local function OnKeyDone(event)
	Events:UnregisterAll(RUNNING_KEY)
	local result = C_ChallengeMode.GetChallengeCompletionInfo()
	if not BUI.GetDB().keySummary.enabled or result.practiceRun then return end
	-- only turned on after the start
	if not run or run.map ~= result.mapChallengeModeID then NewRun(result.mapChallengeModeID) end
	CloseRun(result)
	unsorted = run
	Runs.Finish(event)
	Events:AfterCombat(function() C_Timer.After(SETTLE, ReadWhole) end, KEY)

	Listen(DONE_KEY, DONE)
	PartyKeys.Listen(KEY, ReadKeys)
	AskForKeys(KEY_TRIES)
	KeySummary.Show(run, true)
	KeySummary.SayInChat(run)
end

-- you can leave a key and come back to it
local function OnWorld()
	Events:UnregisterAll(RUNNING_KEY)
	Events:UnregisterAll(DONE_KEY)
	PartyKeys.Listen(KEY, nil)
	local saved = BUI.db.char.keyRunning
	run = saved and C_ChallengeMode.GetActiveChallengeMapID() == saved.map and saved or nil
	if run then Listen(RUNNING_KEY, RUNNING) end
	C_MythicPlus.RequestMapInfo()
end

BUI.OnModuleChange('damageRunSaved', TakeSaved)

Events:OnLogin(KEY, function()
	Events:Register('CHALLENGE_MODE_START', KEY, OnKeyStart)
	Events:Register('CHALLENGE_MODE_COMPLETED', KEY, OnKeyDone)
	Events:Register('PLAYER_ENTERING_WORLD', KEY, OnWorld)
	Events:Register('DAMAGE_METER_RESET', KEY, Runs.ForgetPulls)
end)
