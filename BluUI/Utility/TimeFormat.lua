local _, BUI = ...

local TimeFormat = {}
BUI.TimeFormat = TimeFormat

local floor = math.floor

local MINUTE, HOUR, DAY = 60, 3600, 86400
-- keeps 5 minutes and 5 hours from landing on the same number
local MINUTES, HOURS, DAYS = 1000000, 2000000, 3000000

local formatters = {}

-- only changes when the text would, so nobody builds a string every frame
function TimeFormat.Bucket(seconds, decimalsBelow)
	if seconds < 0 then return 0 end
	if seconds < decimalsBelow then return -1 - floor(seconds * 10) end
	if seconds < MINUTE then return floor(seconds) end
	if seconds < HOUR then return MINUTES + floor(seconds) end
	if seconds < DAY then return HOURS + floor(seconds / HOUR) end
	return DAYS + floor(seconds / DAY)
end

function TimeFormat.Format(seconds, decimalsBelow)
	seconds = math.max(seconds, 0)
	if seconds < decimalsBelow then return ('%.1f'):format(floor(seconds * 10) * 0.1) end
	if seconds < MINUTE then return tostring(floor(seconds)) end
	if seconds < HOUR then return ('%d:%02d'):format(floor(seconds / MINUTE), floor(seconds % MINUTE)) end
	if seconds < DAY then return ('%dh'):format(floor(seconds / HOUR)) end
	return ('%dd'):format(floor(seconds / DAY))
end

local function Rules(decimalsBelow)
	local rules = {
		{ threshold = decimalsBelow, format = '%d', step = 1 },
		{ threshold = MINUTE, format = '%d:%02d', step = 1, components = { { div = MINUTE }, { mod = MINUTE } } },
		{ threshold = HOUR, format = '%dh', step = 1, components = { { div = HOUR } } },
		{ threshold = DAY, format = '%dd', step = 1, components = { { div = DAY } } },
	}
	if decimalsBelow > 0 then table.insert(rules, 1, { threshold = 0, format = '%.1f', step = 0.1 }) end
	for _, rule in ipairs(rules) do rule.rounding = Enum.NumericRuleFormatRounding.Down end
	return rules
end

-- a rule the warning starts in the middle of gets cut in two
local function ColorWarning(rules, warnBelow, hex)
	local colored = {}
	for index, rule in ipairs(rules) do
		local nextRule = rules[index + 1]
		if rule.threshold < warnBelow then
			local warning = CopyTable(rule)
			warning.format = '|cff' .. hex .. rule.format .. '|r'
			colored[#colored + 1] = warning
			if not nextRule or warnBelow < nextRule.threshold then
				rule.threshold = warnBelow
				colored[#colored + 1] = rule
			end
		else
			colored[#colored + 1] = rule
		end
	end
	return colored
end

function TimeFormat.GetFormatter(decimalsBelow, warnBelow, warnColor)
	local warns = warnBelow and warnBelow > 0 and warnColor
	local hex = warns and BUI.Hex(BUI.UnpackColor(warnColor)) or ''
	local key = decimalsBelow .. ':' .. (warns and warnBelow or 0) .. ':' .. hex
	if formatters[key] then return formatters[key] end

	local rules = Rules(decimalsBelow)
	if warns then rules = ColorWarning(rules, warnBelow, hex) end
	local formatter = C_StringUtil.CreateNumericRuleFormatter()
	formatter:SetBreakpoints(rules)
	formatters[key] = formatter
	return formatter
end
