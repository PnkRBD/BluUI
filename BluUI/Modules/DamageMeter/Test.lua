local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Fights = DamageMeter.Fights
local Motion = BUI.BUILibClient.Motion

local DEATHS = 3

-- a made-up fight that starts over when it gets long, by then nobody passes anybody anymore
local FIGHT = { start = 25, longest = 80, warmUp = 1, step = 0.1 }
-- how hard somebody hits next to what they usually do, how many seconds till that changes and how fast they get there
local PACE = { low = 0.1, high = 2.4, every = 5, ease = 0.5 }
local SLIDE_TIME = 0.35
local SLIDE = { easing = Motion.Ease.outCubic }

-- share is what they usually do next to the first one
local PLAYERS = {
	{ name = 'Thornwick', class = 'MAGE', spec = 63, share = 1 },
	{ name = 'Duskara', class = 'WARLOCK', spec = 265, share = 0.93 },
	{ isMe = true, share = 0.86 },
	{ name = 'Moonpaw', class = 'DRUID', spec = 103, share = 0.8 },
	{ name = 'Grimbolt', class = 'HUNTER', spec = 253, share = 0.71 },
	{ name = 'Kaelis', class = 'DEMONHUNTER', spec = 577, share = 0.62 },
	{ name = 'Oakenheart', class = 'WARRIOR', spec = 73, share = 0.48 },
	{ name = 'Brindle', class = 'SHAMAN', spec = 262, share = 0.37 },
	{ name = 'Silkwing', class = 'EVOKER', spec = 1468, share = 0.2 },
	{ name = 'Emberly', class = 'PRIEST', spec = 257, share = 0.12 },
}
-- these split everyone's damage between them
local ENEMIES = { { name = 'Big Test Dummy', share = 0.74 }, { name = 'Small Test Dummy', share = 0.26 } }
local HEALTH = 820000
-- how they died, the last hit first like the game has it
local LAST_HITS = {
	{ event = 'SPELL_DAMAGE', spellId = 133, spellName = 'Fireball', sourceName = 'Big Test Dummy', amount = 342000, currentHP = 151000, timestamp = 0 },
	{ event = 'SWING_DAMAGE', sourceName = 'Small Test Dummy', amount = 96000, currentHP = 247000, timestamp = -0.8 },
	{ event = 'SPELL_DAMAGE', spellId = 116, spellName = 'Frostbolt', sourceName = 'Big Test Dummy', amount = 218000, currentHP = 465000, timestamp = -1.9 },
	{ event = 'SPELL_DAMAGE', spellId = 133, spellName = 'Fireball', sourceName = 'Big Test Dummy', amount = 355000, currentHP = HEALTH, timestamp = -3.4 },
}
local SPELLS = { { id = 133, share = 0.42 }, { id = 116, share = 0.25 }, { id = 20271, share = 0.18 }, { id = 35395, share = 0.1 }, { id = 585, share = 0.05 } }

-- what the first one gets in this many seconds
local MOST_IN = 204
local Kind = Enum.DamageMeterType
local MOST = {
	[Kind.DamageDone] = 24600000,
	[Kind.Dps] = 24600000,
	[Kind.HealingDone] = 19300000,
	[Kind.Hps] = 19300000,
	[Kind.Absorbs] = 5200000,
	[Kind.DamageTaken] = 9800000,
	[Kind.AvoidableDamageTaken] = 1400000,
	[Kind.EnemyDamageTaken] = 150000000,
	[Kind.Interrupts] = 14,
	[Kind.Dispels] = 9,
	[Kind.Deaths] = 1,
}

local isTesting = false
local seconds = 0

local function Play(time)
	for _, fake in ipairs(PLAYERS) do
		if math.random() < time / PACE.every then fake.goal = math.lerp(PACE.low, PACE.high, math.random()) end
		fake.pace = math.lerp(fake.pace, fake.goal, time * PACE.ease)
		fake.done = fake.done + time * fake.share * fake.pace
	end
	seconds = seconds + time
end

-- so far in this fight
local function Share(fake)
	return fake.done / seconds
end

for _, fake in ipairs(PLAYERS) do fake.done, fake.pace, fake.goal = 0, 1, 1 end
while seconds < FIGHT.start do Play(FIGHT.warmUp) end

-- only the clock and the numbers go back, so the bars don't jump
local function StartOver()
	for _, fake in ipairs(PLAYERS) do fake.done = Share(fake) * FIGHT.start end
	seconds = FIGHT.start
end

local function ByRate(kind)
	return kind == Kind.Dps or kind == Kind.Hps
end

local function Amounts(kind, share)
	local amount = math.ceil(MOST[kind] * share * seconds / MOST_IN)
	return amount, amount / seconds
end

local function SpecIcon(spec)
	return spec and select(4, GetSpecializationInfoByID(spec)) or 0
end

local function Me()
	return UnitName('player'), UnitClassBase('player'), PlayerUtil.GetCurrentSpecID()
end

local function Source(kind, fake, index)
	local name, class, spec = fake.name, fake.class or '', fake.spec
	if fake.isMe then name, class, spec = Me() end
	local amount, rate = Amounts(kind, fake.done and Share(fake) or fake.share)
	return {
		name = name,
		sourceGUID = name,
		classFilename = class,
		specIconID = SpecIcon(spec),
		totalAmount = amount,
		amountPerSecond = rate,
		isLocalPlayer = fake.isMe == true,
		deathTimeSeconds = 7 * index,
		hits = LAST_HITS,
		maxHealth = HEALTH,
	}
end

-- by name when it's a tie, or they'd keep trading places
local function MoreDone(one, other)
	if one.totalAmount == other.totalAmount then return one.name < other.name end
	return one.totalAmount > other.totalAmount
end

local function Session(_, kind)
	local sources = {}
	for index, fake in ipairs(kind == Kind.EnemyDamageTaken and ENEMIES or PLAYERS) do
		if kind == Kind.Deaths and index > DEATHS then break end
		sources[index] = Source(kind, fake, index)
	end
	if kind ~= Kind.Deaths then table.sort(sources, MoreDone) end
	local most = ByRate(kind) and sources[1].amountPerSecond or sources[1].totalAmount
	return { combatSources = sources, maxAmount = most, totalAmount = 0 }
end

-- for the preview on the options page
function DamageMeter.TestTime()
	return Fights.Clock(seconds)
end

function DamageMeter.TestPlayers(kind)
	local session = Session(nil, Fights.KINDS[kind].type)
	return session.combatSources, session.maxAmount, session.totalAmount
end

local function Spell(kind, id, share, unit)
	local amount, rate = Amounts(kind, share)
	return { spellID = id, creatureName = '', totalAmount = amount, amountPerSecond = rate, combatSpellDetails = unit }
end

-- an enemy's list is who hit it
local function Hitters(enemy)
	local hits = {}
	for index, fake in ipairs(PLAYERS) do
		local source = Source(Kind.DamageDone, fake, index)
		hits[index] = Spell(Kind.DamageDone, SPELLS[1].id, Share(fake) * enemy.share, { unitName = source.name, unitClassFilename = source.classFilename, specIconID = source.specIconID })
	end
	table.sort(hits, function(one, other) return one.totalAmount > other.totalAmount end)
	return hits
end

local function ShareOf(guid)
	for _, fake in ipairs(PLAYERS) do
		if fake.name == guid or fake.isMe and guid == UnitGUID('player') then return Share(fake) end
	end
end

local function SourceSession(_, kind, guid)
	local spells = {}
	if kind == Kind.EnemyDamageTaken then
		spells = Hitters(ENEMIES[1].name == guid and ENEMIES[1] or ENEMIES[2])
	else
		local share = ShareOf(guid)
		for index, spell in ipairs(SPELLS) do spells[index] = Spell(kind, spell.id, spell.share * share, { unitName = '' }) end
	end
	local most = ByRate(kind) and spells[1].amountPerSecond or spells[1].totalAmount
	return { combatSpells = spells, maxAmount = most, totalAmount = 0 }
end

-- answers like the game's own meter, so nothing else has to know it's fake
local TestMeter = {
	GetCombatSessionFromType = Session,
	GetCombatSessionFromID = Session,
	GetCombatSessionSourceFromType = SourceSession,
	GetCombatSessionSourceFromID = SourceSession,
	GetSessionDurationSeconds = function() return seconds end,
	GetAvailableCombatSessions = function() return { { sessionID = 1, name = 'Test fight', durationSeconds = seconds } } end,
	ResetAllCombatSessions = function() DamageMeter.SetTesting(false) end,
}

local function Offset(row)
	return (select(5, row:GetPoint(1)))
end

-- a row hangs on both sides, so both have to move
Motion.RegisterProperty('rowOffset', Offset, function(row, offset)
	for index = 1, 2 do
		local point, body, corner, x = row:GetPoint(index)
		row:SetPoint(point, body, corner, x, offset)
	end
end)

local function Spots(window)
	local spots = {}
	for _, row in ipairs(window.rows) do
		if row:IsShown() and row.source then spots[row.source.name] = { row = row, offset = Offset(row) } end
	end
	return spots
end

-- whoever got passed slides over instead of jumping
function DamageMeter.DrawTest(window)
	if window.player then return window:Draw() end

	local settings, spots = window:Settings(), Spots(window)
	window:Draw()
	for position, row in ipairs(window.rows) do
		local home, goal = DamageMeter.RowOffset(position, settings), Motion.Goal(row, 'rowOffset')
		local before = row.source and spots[row.source.name]
		if before and before.row ~= row then
			SLIDE.from = before.offset
			Motion.To(row, 'rowOffset', home, SLIDE_TIME, SLIDE)
		elseif goal and (goal ~= home or not before) then
			Motion.To(row, 'rowOffset', home, 0)
		end
	end
end

local ticker

-- the preview on the options page plays the same fight
local function Step()
	if seconds > FIGHT.longest then StartOver() else Play(FIGHT.step) end
	for _, window in ipairs(DamageMeter.OpenWindows()) do DamageMeter.DrawTest(window) end
	BUI.NotifyModuleChange('damageMeterTest')
end

function DamageMeter.IsTesting()
	return isTesting
end

function DamageMeter.PlayTest(isPlaying)
	if ticker then ticker:Cancel() end
	ticker = isPlaying and C_Timer.NewTicker(FIGHT.step, Step) or nil
end

-- edit mode only plays it during its test fight, or it's drawing the whole time you're in there
function DamageMeter.SetTesting(value)
	if value == isTesting or value and InCombatLockdown() then return end
	isTesting = value
	Fights.UseMeter(value and TestMeter or C_DamageMeter)
	DamageMeter.PlayTest(value and not BUI.EditMode.isOpen)
	for _, window in ipairs(DamageMeter.OpenWindows()) do window:ShowSpan() end
	DamageMeter.UpdateShown()
	BUI.NotifyModuleChange('damageMeterLook')
end
