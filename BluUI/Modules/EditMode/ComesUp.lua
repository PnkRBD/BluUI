local _, BUI = ...

local EditMode = BUI.EditMode

local RAID = 'unitFrame.raid'
local STATS = 'alert.secondaryStats'

-- from when to when in the test fight, in seconds
local COMES_UP = {
	['alert.combatMessage'] = { { 0.2, 2.4 }, { 15.2, 17.6 } },
	['alert.markWarning'] = { { 0.4, 3 } },
	['alert.misdirectAlert'] = { { 0.6, 3.2 } },
	['alert.Bloodlust'] = { { 1, 4.5 } },
	['alert.CooldownFlash'] = { { 2.5, 4 }, { 11, 12.5 } },
	['alert.paladinInfusionOfLight'] = { { 3, 6 }, { 10, 13 } },
	['actionBar.extra'] = { { 4, 13 } },
	['alert.paladinEmpyreanLegacy'] = { { 5, 8 } },
	['alert.privateWarning'] = { { 6, 9 } },
	['alert.gatewayAlert'] = { { 7, 10 } },
	['alert.cdAnnouncer'] = { { 7.5, 10 } },
	['alert.paladinHandOfDivinity'] = { { 8, 11 } },
	['alert.lowHp'] = { { 9.5, 12.5 } },
	['alert.combatRes'] = { { 10, 15 } },
	['toast.lootrolls'] = { { 15, 18 } },
	['toast.alerts'] = { { 15.8, 18 } },
	['toast.bonusroll'] = { { 16.2, 18 } },
	['toast.bnet'] = { { 16.6, 18 } },
}
-- all the other alerts take turns
local TURNS = { first = 2, last = 13, step = 2.2, length = 3 }

local ALWAYS_UP = { [STATS] = true, ['alert.combatTimer'] = true, ['alert.combatLogging'] = true, ['alert.crosshair'] = true, ['alert.gcdHistory'] = true }
local NOT_IN_FIGHT = {
	[RAID] = true, ['actionBar.vehicle'] = true, ['alert.talentReminder'] = true, ['alert.durabilityWarning'] = true,
	['alert.keystoneReminder'] = true, ['alert.keyReroll'] = true, tooltip = true,
}

local turns = {}

-- a bar of your own with nothing on it isn't there in a fight
function EditMode.IsInFight(thing)
	return not NOT_IN_FIGHT[thing.key] and not (thing.IsEmpty ~= nil and thing:IsEmpty())
end

function EditMode.ComesAndGoes(thing)
	return COMES_UP[thing.key] ~= nil or thing.group == 'Alerts' and not ALWAYS_UP[thing.key]
end

-- the ones you also see while you try out a layout
function EditMode.IsPartOfLayout(thing)
	if thing.key == RAID or thing.key == STATS then return true end
	return thing.group ~= 'Alerts' and not COMES_UP[thing.key] and EditMode.IsInFight(thing)
end

function EditMode.GiveTurns()
	wipe(turns)
	local start = TURNS.first
	for _, thing in ipairs(EditMode.things) do
		if thing:IsOn() and EditMode.IsInFight(thing) and EditMode.ComesAndGoes(thing) and not COMES_UP[thing.key] then
			turns[thing.key] = { { start, start + TURNS.length } }
			start = start + TURNS.step
			if start > TURNS.last then start = start - TURNS.last + TURNS.first end
		end
	end
end

function EditMode.IsUpAt(thing, time)
	-- there to look at. it's in nobody's way, you never have it and the party at once
	if thing.key == RAID then return true end
	if not EditMode.IsInFight(thing) then return false end
	if not EditMode.ComesAndGoes(thing) then return true end
	-- one you turned on after the fight began has no turn
	local times = COMES_UP[thing.key] or turns[thing.key]
	if not times then return false end
	for _, turn in ipairs(times) do
		if time >= turn[1] and time < turn[2] then return true end
	end
	return false
end
