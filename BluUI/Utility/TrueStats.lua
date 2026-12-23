local _, BUI = ...

local TrueStats = {}
BUI.TrueStats = TrueStats

local SafeNum = BUI.Tools.SafeNum

-- raw is the percent your rating would buy, gain is the percent you really get
local SECONDARY_CURVE = {
	{ raw = 0, gain = 0 },
	{ raw = 30, gain = 30 },
	{ raw = 40, gain = 39 },
	{ raw = 50, gain = 47 },
	{ raw = 60, gain = 54 },
	{ raw = 80, gain = 66 },
	{ raw = 200, gain = 126 },
}

local TERTIARY_CURVE = {
	{ raw = 0, gain = 0 },
	{ raw = 10, gain = 10 },
	{ raw = 15, gain = 14 },
	{ raw = 20, gain = 17 },
	{ raw = 25, gain = 19 },
	{ raw = 100, gain = 49 },
}

local CURVES = {
	[CR_CRIT_MELEE] = SECONDARY_CURVE,
	[CR_HASTE_MELEE] = SECONDARY_CURVE,
	[CR_MASTERY] = SECONDARY_CURVE,
	[CR_VERSATILITY_DAMAGE_DONE] = SECONDARY_CURVE,
	[CR_LIFESTEAL] = TERTIARY_CURVE,
	[CR_AVOIDANCE] = TERTIARY_CURVE,
	[CR_SPEED] = TERTIARY_CURVE,
}

local DAMAGE_STATS = {
	{ ratingID = CR_CRIT_MELEE, label = 'Crit' },
	{ ratingID = CR_HASTE_MELEE, label = 'Haste' },
	{ ratingID = CR_VERSATILITY_DAMAGE_DONE, label = 'Vers' },
}

local PENALTY_COLORS = {
	{ upTo = 0, red = 0.42, green = 0.89, blue = 0.46 },
	{ upTo = 0.2, red = 0.82, green = 0.90, blue = 0.40 },
	{ upTo = 0.4, red = 1.00, green = 0.76, blue = 0.31 },
	{ upTo = 0.6, red = 1.00, green = 0.52, blue = 0.29 },
	{ upTo = 1, red = 1.00, green = 0.35, blue = 0.38 },
}

-- not math.round, that one can hand back a -0
local function TwoDecimals(value)
	return math.floor(value * 100 + 0.5) / 100
end

local function Slope(from, to)
	return (to.gain - from.gain) / (to.raw - from.raw)
end

-- the two points around a value and the one after, nil past the end of the curve
local function PointsAround(curve, field, value)
	for index = 2, #curve do
		if value <= curve[index][field] then return curve[index - 1], curve[index], curve[index + 1] end
	end
end

local function GainAt(curve, raw)
	local from, to = PointsAround(curve, 'raw', raw)
	if not from then return curve[#curve].gain end
	return from.gain + (raw - from.raw) * Slope(from, to)
end

local function RawAt(curve, gain)
	local from, to = PointsAround(curve, 'gain', gain)
	return from and from.raw + (gain - from.gain) / Slope(from, to)
end

local function Penalties(curve, raw)
	local from, to, ahead = PointsAround(curve, 'raw', raw)
	if not from then return 1, 1, 0 end
	return 1 - Slope(from, to), ahead and 1 - Slope(to, ahead) or 1, to.raw - raw
end

function TrueStats.PenaltyColor(penalty)
	for _, step in ipairs(PENALTY_COLORS) do
		if penalty <= step.upTo then return step.red, step.green, step.blue end
	end
end

function TrueStats.Get(ratingID)
	local curve = CURVES[ratingID]
	if not curve or C_Secrets.ShouldUnitStatsBeSecret('player') then return nil end

	local rating = SafeNum(GetCombatRating(ratingID))
	local gain = SafeNum(GetCombatRatingBonus(ratingID))
	if not rating or not gain or rating <= 0 or gain <= 0 then return nil end
	local raw = RawAt(curve, gain)
	if not raw then return nil end

	local perPercent = rating / raw
	local penalty, nextPenalty, rawToNext = Penalties(curve, raw)
	return {
		rating = rating,
		gain = gain,
		perPercent = perPercent,
		effective = TwoDecimals(gain * perPercent),
		wasted = TwoDecimals(rating - gain * perPercent),
		penalty = penalty,
		nextPenalty = nextPenalty,
		toNext = TwoDecimals(rawToNext * perPercent),
	}
end

function TrueStats.GainFrom(ratingID, amount)
	local reading = TrueStats.Get(ratingID)
	if not reading then return nil end
	return TwoDecimals(GainAt(CURVES[ratingID], (reading.rating + amount) / reading.perPercent) - reading.gain)
end

function TrueStats.CostOfNext(ratingID, percent)
	local reading = TrueStats.Get(ratingID)
	local raw = reading and RawAt(CURVES[ratingID], reading.gain + percent)
	return raw and TwoDecimals(raw * reading.perPercent - reading.rating)
end

function TrueStats.IsDamageRating(ratingID)
	for _, stat in ipairs(DAMAGE_STATS) do
		if stat.ratingID == ratingID then return true end
	end
	return false
end

-- one line for the tooltip, the cheapest stat is green
function TrueStats.DamageCosts()
	local costs, cheapest = {}, math.huge
	for index, stat in ipairs(DAMAGE_STATS) do
		costs[index] = TrueStats.CostOfNext(stat.ratingID, 1) or false
		if costs[index] then cheapest = math.min(cheapest, costs[index]) end
	end

	local parts = {}
	for index, stat in ipairs(DAMAGE_STATS) do
		local cost = costs[index]
		if cost then
			local part = stat.label .. ' ' .. math.floor(cost + 0.5)
			parts[#parts + 1] = cost == cheapest and '|cff6be375' .. part .. '|r' or part
		end
	end
	return parts[1] and table.concat(parts, '   ')
end
