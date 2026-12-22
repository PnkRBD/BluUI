local _, BUI = ...

local function SpellSet(...)
	return tInvert({ ... })
end

-- a new id for a raid buff goes here or it shows up on every frame
local FLAT_RAID_BUFFS = SpellSet(
	1126, 21562, 6673, 462854, 1459,
	381732, 381741, 381746, 381748, 381749, 381750, 381751,
	381752, 381753, 381754, 381756, 381757, 381758
)

-- by spec: resto druid, disc, holy, resto shaman, holy paladin, mistweaver, preservation
local HEALER_HOTS = {
	[105] = {
		{ id = 774,    color = { 0.85, 0.35, 0.85 } },
		{ id = 155777, color = { 0.55, 0.30, 0.90 } },
		{ id = 33763,  color = { 0.35, 0.90, 0.35 } },
		{ id = 8936,   color = { 0.15, 0.65, 0.35 } },
		{ id = 48438,  color = { 0.95, 0.60, 0.15 } },
		{ id = 102351, color = { 0.95, 0.85, 0.30 } },
	},
	[256] = {
		{ id = 194384, color = { 0.95, 0.85, 0.50 } },
		{ id = 17,     color = { 0.85, 0.85, 0.85 } },
		{ id = 41635,  color = { 0.40, 0.75, 0.95 } },
		{ id = 139,    color = { 0.40, 0.85, 0.40 } },
	},
	[257] = {
		{ id = 139,    color = { 0.40, 0.85, 0.40 } },
		{ id = 41635,  color = { 0.40, 0.75, 0.95 } },
		{ id = 77489,  color = { 0.85, 0.95, 0.60 } },
		{ id = 17,     color = { 0.85, 0.85, 0.85 } },
	},
	[264] = {
		{ id = 61295,  color = { 0.25, 0.65, 1.00 } },
		{ id = 974,    color = { 0.70, 0.50, 0.25 }, also = { 383648 } },
	},
	[65] = {
		{ id = 53563,  color = { 1.00, 0.85, 0.30 } },
		{ id = 156910, color = { 1.00, 0.65, 0.20 } },
		{ id = 200025, color = { 1.00, 0.95, 0.55 } },
		{ id = 156322, color = { 1.00, 0.50, 0.20 } },
		{ id = 287280, color = { 0.95, 0.95, 0.80 } },
	},
	[270] = {
		{ id = 119611, color = { 0.35, 0.95, 0.75 } },
		{ id = 124682, color = { 0.25, 0.75, 0.55 } },
		{ id = 115175, color = { 0.65, 0.95, 0.90 } },
	},
	[1468] = {
		{ id = 364343, color = { 0.45, 0.95, 0.75 } },
		{ id = 366155, color = { 0.30, 0.85, 0.95 }, also = { 367364 } },
		{ id = 355941, color = { 0.40, 0.55, 0.95 }, also = { 376788 } },
		{ id = 373267, color = { 0.95, 0.45, 0.40 } },
		{ id = 363502, color = { 0.60, 0.45, 0.95 } },
	},
}

BUI.GroupFrames.AuraRegistry = {
	satedIDs = SpellSet(57723, 57724, 80354, 95809, 160455, 264689, 390435),
	deserterIDs = SpellSet(26013, 71041),
	skyridingIDs = SpellSet(427490, 447959, 447960),
	debuffBlacklist = SpellSet(206151, 374609),
	-- blizzard leaves these open too: battleground deserter, stagger, time trial practice, arcane empowerment
	otherOpenDebuffs = SpellSet(1313593, 124255, 308312, 1254550),
	flatRaidBuffs = FLAT_RAID_BUFFS,
	healerHots = HEALER_HOTS,
}
