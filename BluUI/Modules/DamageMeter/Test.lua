local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Fights = DamageMeter.Fights

local LENGTH = 204
local DEATHS = 3

-- share is how they do next to the first one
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
local SPELLS = { { id = 133, share = 0.42 }, { id = 116, share = 0.25 }, { id = 20271, share = 0.18 }, { id = 35395, share = 0.1 }, { id = 585, share = 0.05 } }

-- what the first one gets in the whole fight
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

local function ByRate(kind)
	return kind == Kind.Dps or kind == Kind.Hps
end

local function Amounts(kind, share)
	local amount = math.ceil(MOST[kind] * share)
	return amount, amount / LENGTH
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
	local amount, rate = Amounts(kind, fake.share)
	return {
		name = name,
		sourceGUID = name,
		classFilename = class,
		specIconID = SpecIcon(spec),
		totalAmount = amount,
		amountPerSecond = rate,
		isLocalPlayer = fake.isMe == true,
		deathTimeSeconds = 40 * index,
	}
end

local function Session(_, kind)
	local sources = {}
	for index, fake in ipairs(kind == Kind.EnemyDamageTaken and ENEMIES or PLAYERS) do
		if kind == Kind.Deaths and index > DEATHS then break end
		sources[index] = Source(kind, fake, index)
	end
	local most = ByRate(kind) and sources[1].amountPerSecond or sources[1].totalAmount
	return { combatSources = sources, maxAmount = most, totalAmount = 0 }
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
		hits[index] = Spell(Kind.DamageDone, SPELLS[1].id, fake.share * enemy.share, { unitName = source.name, unitClassFilename = source.classFilename, specIconID = source.specIconID })
	end
	return hits
end

local function SourceSession(_, kind, guid)
	local spells = {}
	if kind == Kind.EnemyDamageTaken then
		spells = Hitters(ENEMIES[1].name == guid and ENEMIES[1] or ENEMIES[2])
	else
		for index, spell in ipairs(SPELLS) do spells[index] = Spell(kind, spell.id, spell.share, { unitName = '' }) end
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
	GetSessionDurationSeconds = function() return LENGTH end,
	GetAvailableCombatSessions = function() return { { sessionID = 1, name = 'Test fight', durationSeconds = LENGTH } } end,
	ResetAllCombatSessions = function() DamageMeter.SetTesting(false) end,
}

function DamageMeter.IsTesting()
	return isTesting
end

function DamageMeter.SetTesting(value)
	if value and InCombatLockdown() then return end
	isTesting = value
	Fights.UseMeter(value and TestMeter or C_DamageMeter)
	for _, window in ipairs(DamageMeter.OpenWindows()) do window:ShowSpan() end
	DamageMeter.UpdateShown()
	BUI.NotifyModuleChange('damageMeterLook')
end
