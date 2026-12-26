local _, BUI = ...

local KeySummary = BUI.KeySummary

local PEOPLE = {
	{ name = 'Shadowfang', class = 'ROGUE', before = 3291, after = 3305, damage = 378e3, healing = 11e3, interrupts = 14, dispels = 0, avoidable = 2.95e6 },
	{ name = 'Pyrobelle', class = 'MAGE', before = 3167, after = 3188, damage = 334e3, healing = 15e3, interrupts = 13, dispels = 0, avoidable = 5e5 },
	{ name = 'Brickwall', class = 'DRUID', before = 3208, after = 3217, damage = 140e3, healing = 53e3, interrupts = 19, dispels = 6, avoidable = 0 },
	{ name = 'Lightmender', class = 'PRIEST', before = 3240, after = 3240, damage = 60e3, healing = 135e3, interrupts = 0, dispels = 11, avoidable = 2.8e5 },
}
local ME = { before = 3138, after = 3152, damage = 324e3, healing = 19e3, interrupts = 6, dispels = 0, avoidable = 1.09e6 }

local isFailed = true

local function SampleNumbers(people, seconds, share)
	local fight = { seconds = seconds, numbers = {} }
	for index, person in ipairs(people) do
		local from = PEOPLE[index] or ME
		-- everybody is good at something else, or it looks the same on every boss
		local luck = share == 1 and 1 or 0.8 + (index * 7 + math.floor(share * 100)) % 5 / 10
		fight.numbers[person.guid] = {
			damage = from.damage * seconds * luck,
			healing = from.healing * seconds * luck,
			interrupts = math.floor(from.interrupts * share),
			dispels = math.floor(from.dispels * share),
			avoidable = from.avoidable * share,
		}
	end
	return fight
end

local function SamplePeople(maps)
	local people = {}
	for index, person in ipairs(PEOPLE) do
		people[index] = { guid = person.name, name = person.name, class = person.class, before = person.before, after = person.after }
	end
	table.insert(people, { guid = 'me', isMe = true, name = UnitName('player'), class = UnitClassBase('player'), before = ME.before, after = ME.after })
	for index, person in ipairs(people) do person.keyMap, person.keyLevel = maps[index % #maps + 1], 13 + index end
	-- something you wear, so the names are real
	people[1].loot = { GetInventoryItemLink('player', INVSLOT_CHEST) }
	people[5].loot = { GetInventoryItemLink('player', INVSLOT_FEET) }
	return people
end

-- some trash and then the boss, everybody gets the same share of the run
local function SampleFights(people, instance, seconds)
	local fights, bosses = {}, BUI.Tools.BossNames(instance)
	local share = 1 / #bosses

	local function Add(from, till, name)
		local fight = SampleNumbers(people, (till - from) * seconds, till - from)
		fight.from, fight.till, fight.name = from * seconds, till * seconds, name
		table.insert(fights, fight)
	end

	for index, name in ipairs(bosses) do
		local start = (index - 1) * share
		Add(start + share * 0.04, start + share * 0.58)
		Add(start + share * 0.62, start + share, name)
	end
	return fights
end

local function SampleDeath(fights, fight, who, by)
	return { at = (fights[fight].from + fights[fight].till) / 2, fight = fight, who = who, by = by }
end

function KeySummary.Sample()
	local maps = C_ChallengeMode.GetMapTable()
	local people, map = SamplePeople(maps), maps[1]
	local _, _, limit, _, _, instance = C_ChallengeMode.GetMapUIInfo(map)
	local seconds = limit * (isFailed and 1.04 or 0.73)
	local fights = SampleFights(people, instance, seconds)
	local run = {
		map = map, level = 16, seconds = seconds, isTimed = not isFailed, upgrades = 2,
		best = { seconds = limit * 0.79, level = 15 }, deathCount = 2, timeLost = 30,
		oldRating = ME.before, rating = isFailed and ME.before or ME.after,
		people = people, fights = fights, whole = SampleNumbers(people, seconds * 0.93, 1),
		deaths = { SampleDeath(fights, 2, 'Pyrobelle', 'Fire'), SampleDeath(fights, 4, 'me', 'Falling') },
	}
	if isFailed then
		for _, person in ipairs(people) do person.after = person.before end
	end
	return run
end

-- one that made it, then one that didn't
function KeySummary.Try()
	isFailed = not isFailed
	KeySummary.Show(KeySummary.Sample(), true)
end
