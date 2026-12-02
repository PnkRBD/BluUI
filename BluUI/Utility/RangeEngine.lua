local _, BUI = ...

BUI.Range = {}
local Range = BUI.Range

local CACHE_DURATION = 0.1
local ATTACK_RANGE = 40
local COLOR_IN_RANGE, COLOR_EDGE, COLOR_OUT_OF_RANGE = '|cff2bff62', '|cffffd100', '|cffff4040'

Range.POLL_SECONDS = 1

local rangeCheck = LibStub('LibRangeCheck-3.0')

function Range.SpellBracket(unit)
    return rangeCheck:GetRange(unit, false, false, CACHE_DURATION)
end

function Range.InAttackRange(unit)
    local minYards, maxYards = Range.SpellBracket(unit)
    if minYards == nil then return true end
    return maxYards ~= nil and maxYards <= ATTACK_RANGE
end

local function Colorize(text, minYards, maxYards)
    local color
    if maxYards and maxYards <= ATTACK_RANGE then
        color = COLOR_IN_RANGE
    elseif minYards and minYards >= ATTACK_RANGE then
        color = COLOR_OUT_OF_RANGE
    else
        color = COLOR_EDGE
    end
    return color .. text .. '|r'
end

local bracketTexts, openTexts = {}, {}

local function BracketText(minYards, maxYards)
    local byMax = bracketTexts[minYards]
    if not byMax then
        byMax = {}
        bracketTexts[minYards] = byMax
    end
    local text = byMax[maxYards]
    if not text then
        text = Colorize(minYards .. '-' .. maxYards, minYards, maxYards)
        byMax[maxYards] = text
    end
    return text
end

local function OpenText(minYards)
    local text = openTexts[minYards]
    if not text then
        text = Colorize(minYards .. '+', minYards, nil)
        openTexts[minYards] = text
    end
    return text
end

function Range.DisplayText(unit)
    if UnitIsUnit(unit, 'player') then return '' end
    local minYards, maxYards = Range.SpellBracket(unit)
    if minYards == nil then return '' end
    if maxYards then return BracketText(minYards, maxYards) end
    if minYards > 0 then return OpenText(minYards) end
    return ''
end
