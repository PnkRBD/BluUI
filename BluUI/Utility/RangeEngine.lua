local _, BUI = ...

local Range = {}
BUI.Range = Range

Range.POLL_SECONDS = 1

local ATTACK_RANGE = 40
local GREEN, YELLOW, RED = '|cff2bff62', '|cffffd100', '|cffff4040'

local rangeCheck = LibStub('LibRangeCheck-3.0')
local texts = {}

-- the library only knows brackets, like 25 to 30, and no max means further than it can tell
function Range.SpellBracket(unit)
	return rangeCheck:GetRange(unit, false, false, 0.1)
end

function Range.InAttackRange(unit)
	local minYards, maxYards = Range.SpellBracket(unit)
	if not minYards then return true end
	return maxYards ~= nil and maxYards <= ATTACK_RANGE
end

local function BuildText(minYards, maxYards)
	local color = YELLOW
	if maxYards and maxYards <= ATTACK_RANGE then
		color = GREEN
	elseif minYards >= ATTACK_RANGE then
		color = RED
	end
	return color .. minYards .. (maxYards and '-' .. maxYards or '+') .. '|r'
end

function Range.DisplayText(unit)
	if UnitIsUnit(unit, 'player') then return '' end
	local minYards, maxYards = Range.SpellBracket(unit)
	if not minYards or not maxYards and minYards <= 0 then return '' end

	local byMax = GetOrCreateTableEntry(texts, minYards)
	local key = maxYards or 'open'
	byMax[key] = byMax[key] or BuildText(minYards, maxYards)
	return byMax[key]
end
