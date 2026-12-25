local _, BUI = ...

local DamageMeter = {}
BUI.DamageMeter = DamageMeter

local Fights = {}
DamageMeter.Fights = Fights

local IsSecret = BUI.Tools.IsSecretValue
local Meter = C_DamageMeter

-- rates: has a per second number, byRate: that number is the one it sorts by
-- plain is the same list by amount, its percents add up
-- units: opening one lists who hit it, not spells
Fights.KINDS = {
	damage = { name = 'Damage', type = Enum.DamageMeterType.DamageDone, rates = true, rateName = 'DPS', targets = true },
	dps = { name = 'DPS', type = Enum.DamageMeterType.Dps, rates = true, rateName = 'DPS', byRate = true, targets = true, plain = 'damage' },
	taken = { name = 'Damage taken', type = Enum.DamageMeterType.DamageTaken, rates = true, rateName = 'Per sec' },
	avoidable = { name = 'Avoidable damage', type = Enum.DamageMeterType.AvoidableDamageTaken, rates = true, rateName = 'Per sec' },
	enemies = { name = 'Enemy damage taken', type = Enum.DamageMeterType.EnemyDamageTaken, rates = true, rateName = 'DPS', units = true },
	healing = { name = 'Healing', type = Enum.DamageMeterType.HealingDone, rates = true, rateName = 'HPS' },
	hps = { name = 'HPS', type = Enum.DamageMeterType.Hps, rates = true, rateName = 'HPS', byRate = true, plain = 'healing' },
	absorbs = { name = 'Absorbs', type = Enum.DamageMeterType.Absorbs, rates = true, rateName = 'Per sec' },
	interrupts = { name = 'Interrupts', type = Enum.DamageMeterType.Interrupts },
	dispels = { name = 'Dispels', type = Enum.DamageMeterType.Dispels },
	deaths = { name = 'Deaths', type = Enum.DamageMeterType.Deaths, times = true },
}

Fights.KIND_GROUPS = {
	{ 'damage', 'dps', 'taken', 'avoidable', 'enemies' },
	{ 'healing', 'hps', 'absorbs' },
	{ 'interrupts', 'dispels', 'deaths' },
}

Fights.SPANS = {
	current = { name = 'Current fight', type = Enum.DamageMeterSessionType.Current },
	overall = { name = 'Overall', type = Enum.DamageMeterSessionType.Overall },
}
Fights.SPAN_ORDER = { 'current', 'overall' }

-- the test bars bring their own
function Fights.UseMeter(meter)
	Meter = meter
end

-- the game builds the whole list again every time you ask, so windows on the same one share it
local shared

function Fights.StartSharing()
	shared = {}
end

function Fights.StopSharing()
	shared = nil
end

local function ReadSession(list, span)
	local live = Fights.SPANS[span]
	if live then return Meter.GetCombatSessionFromType(live.type, list) end
	return Meter.GetCombatSessionFromID(span, list)
end

local function SharedSession(list, span)
	if not shared then return ReadSession(list, span) end
	shared[list] = shared[list] or {}
	shared[list][span] = shared[list][span] or ReadSession(list, span)
	return shared[list][span]
end

-- span is current, overall, the number of an old fight, or a saved run
function Fights.Players(kind, span)
	local run = DamageMeter.Runs.Find(span)
	if run then return DamageMeter.Runs.Players(run, kind) end
	local session = SharedSession(Fights.KINDS[kind].type, span)
	return session.combatSources, session.maxAmount, session.totalAmount
end

function Fights.Spells(kind, span, player)
	local run = DamageMeter.Runs.Find(span)
	if run then return DamageMeter.Runs.Spells(run, kind, player) end
	local list, live = Fights.KINDS[kind].type, Fights.SPANS[span]
	local session
	if live then
		session = Meter.GetCombatSessionSourceFromType(live.type, list, player.guid, player.creatureID)
	else
		session = Meter.GetCombatSessionSourceFromID(span, list, player.guid, player.creatureID)
	end
	return session.combatSpells, session.maxAmount, session.totalAmount
end

local function IsNamed(name)
	return not IsSecret(name) and name ~= nil and name ~= ''
end

-- pets and whoever hit you go in brackets, but a secret name can't be checked for blank
function Fights.SpellName(spell)
	local name = C_Spell.GetSpellName(spell.spellID)
	local owner = spell.creatureName
	if not IsNamed(owner) then owner = spell.combatSpellDetails.unitName end
	if not IsNamed(owner) then return name end
	owner = Ambiguate(owner, 'short')
	return name and ('%s (%s)'):format(name, owner) or owner
end

local function DamageFrom(player, spells)
	local amount, rate = 0, 0
	for _, spell in ipairs(spells) do
		local name = spell.combatSpellDetails.unitName
		if IsNamed(name) and Ambiguate(name, 'short') == player.name then
			amount = amount + spell.totalAmount
			rate = rate + spell.amountPerSecond
		end
	end
	return amount, rate
end

-- the game only lists who hit each enemy, so ask every enemy about this player
function Fights.Targets(span, player)
	local targets = {}
	for _, enemy in ipairs((Fights.Players('enemies', span))) do
		local target = Fights.PlayerFrom(enemy)
		if target then
			local amount, rate = DamageFrom(player, (Fights.Spells('enemies', span, target)))
			if amount > 0 then targets[#targets + 1] = { name = target.name, totalAmount = amount, amountPerSecond = rate } end
		end
	end
	table.sort(targets, function(left, right) return left.totalAmount > right.totalAmount end)
	return targets
end

-- the game leaves anything under 1000 with all its decimals
local STEPS = {
	{ from = 1e10, letter = 'B', cut = 1e9, decimals = 1 },
	{ from = 1e9, letter = 'B', cut = 1e8, decimals = 10 },
	{ from = 1e7, letter = 'M', cut = 1e6, decimals = 1 },
	{ from = 1e6, letter = 'M', cut = 1e5, decimals = 10 },
	{ from = 1e4, letter = 'K', cut = 1e3, decimals = 1 },
	{ from = 1e3, letter = 'K', cut = 100, decimals = 10 },
	{ from = 1, letter = '', cut = 1, decimals = 1 },
}

-- longer is one more digit, 81.3M instead of 81M
local function NumberStyle(isLonger)
	local breakpoints = {}
	for index, step in ipairs(STEPS) do
		local extra = isLonger and step.letter ~= '' and 10 or 1
		breakpoints[index] = {
			breakpoint = step.from,
			abbreviation = step.letter,
			significandDivisor = step.cut / extra,
			fractionDivisor = step.decimals * extra,
			abbreviationIsGlobal = false,
		}
	end
	return { breakpointData = breakpoints }
end

local SHORT_NUMBERS = NumberStyle(false)
local LONGER_NUMBERS = NumberStyle(true)

function Fights.Short(number, isLonger)
	-- under 1 isn't on the list, and a secret can't be rounded
	if not IsSecret(number) then number = math.round(number) end
	return AbbreviateNumbers(number, isLonger and LONGER_NUMBERS or SHORT_NUMBERS)
end

-- can't divide secrets, so no percent until the fight is over
function Fights.Share(amount, total)
	if IsSecret(amount) or IsSecret(total) or total == 0 then return '' end
	return ('%.1f%%'):format(amount / total * 100)
end

local function Clock(seconds)
	return ('%d:%02d'):format(math.floor(seconds / 60), math.floor(seconds % 60))
end
Fights.Clock = Clock

function Fights.Length(span)
	local seconds = Meter.GetSessionDurationSeconds(Fights.SPANS[span].type)
	return seconds and Clock(seconds) or ''
end

function Fights.NameOf(session)
	return IsNamed(session.name) and session.name or 'Fight ' .. session.sessionID
end

local PAST_FIGHTS = 15

-- newest first
function Fights.Past()
	local fights = {}
	local sessions = Meter.GetAvailableCombatSessions()
	for index = #sessions, math.max(#sessions - PAST_FIGHTS + 1, 1), -1 do
		local session = sessions[index]
		local seconds = session.durationSeconds
		local length = not IsSecret(seconds) and seconds and Clock(seconds) or ''
		fights[#fights + 1] = { id = session.sessionID, name = Fights.NameOf(session), length = length }
	end
	return fights
end

-- mid-fight the time is a secret, can't turn it into minutes until it's over
local function DeathTime(seconds)
	-- -1 on the overall list
	if IsSecret(seconds) or seconds < 0 then return '' end
	return 'at ' .. Clock(seconds)
end

function Fights.Amount(kind, entry, isLonger)
	if Fights.KINDS[kind].times then return DeathTime(entry.deathTimeSeconds) end
	return Fights.Short(entry.totalAmount, isLonger)
end

-- your own number for the list under the title, deaths just get counted
function Fights.Own(kind, span, isLonger)
	local deaths = 0
	for _, source in ipairs((Fights.Players(kind, span))) do
		if source.isLocalPlayer then
			if not Fights.KINDS[kind].times then return Fights.Short(Fights.Measure(kind, source), isLonger) end
			deaths = deaths + 1
		end
	end
	return deaths > 0 and deaths or ''
end

-- what the bar is as long as
function Fights.Measure(kind, entry)
	if Fights.KINDS[kind].byRate then return entry.amountPerSecond end
	return entry.totalAmount
end

function Fights.Total(kind, entries)
	local total = 0
	for _, entry in ipairs(entries) do
		local measure = Fights.Measure(kind, entry)
		if IsSecret(measure) then return measure end
		total = total + measure
	end
	return total
end

-- for the total bar. mid-fight nothing can be added up, so the game's own total is all there is
function Fights.Sum(kind, entries, gameTotal)
	if Fights.KINDS[kind].times then return #entries end
	local amount, rate = 0, 0
	for _, entry in ipairs(entries) do
		if IsSecret(entry.totalAmount) then return gameTotal end
		amount = amount + entry.totalAmount
		rate = rate + entry.amountPerSecond
	end
	return amount, rate
end

-- nil while the game hides who it is, your own always works
function Fights.PlayerFrom(source)
	if source.isLocalPlayer then
		return { guid = UnitGUID('player'), name = UnitName('player'), class = source.classFilename }
	end
	local guid, creatureID, name = source.sourceGUID, source.sourceCreatureID, source.name
	if IsSecret(guid) or IsSecret(creatureID) or IsSecret(name) then return end
	return { guid = guid, creatureID = creatureID, name = Ambiguate(name, 'short'), class = source.classFilename }
end

function Fights.Clear()
	Meter.ResetAllCombatSessions()
end
