local _, BUI = ...

local CLASS_ORDER = 'DEATHKNIGHT,DEMONHUNTER,DRUID,EVOKER,HUNTER,MAGE,MONK,PALADIN,PRIEST,ROGUE,SHAMAN,WARLOCK,WARRIOR'
local ROLE_ORDER = 'TANK,HEALER,DAMAGER'

local function Text(size, anchor, offsetX, offsetY)
	return { size = size, outline = 'OUTLINE', anchor = anchor, offsetX = offsetX, offsetY = offsetY }
end

local function ColoredText(size, anchor, offsetX, offsetY)
	local text = Text(size, anchor, offsetX, offsetY)
	text.color = { 1, 1, 1, 1 }
	return text
end

local function ValueText(size, format)
	local text = ColoredText(size, 'RIGHT', -3, 0)
	text.format = format
	text.classColor = false
	return text
end

local function Icon(size, anchor, offsetY)
	return { enabled = true, size = size, anchor = anchor, offsetX = 0, offsetY = offsetY }
end

local function Auras(changes)
	local auras = {
		enabled = true,
		spacing = 2,
		rowSpacing = 2,
		perRow = changes.max,
		maxDuration = 0,
		stackSize = 10,
		stackPos = 'BOTTOMRIGHT',
		stackOffsetX = 0,
		stackOffsetY = 0,
		showTimer = true,
		cdSize = 11,
		cdPos = 'CENTER',
		cdOffsetX = 0,
		cdOffsetY = 0,
		showCooldownDecimals = false,
		cooldownDecimalThreshold = 5,
		sortMethod = 'default',
		growDirection = 'RIGHT',
		offsetX = 0,
		offsetY = 0,
	}
	MergeTable(auras, changes)
	return auras
end

local function CommonSettings(sizes)
	return {
		useClassColor = true,
		classColorNames = true,
		nameMaxLength = 0,
		classColorBackground = false,
		healthColor = { 0.20, 0.70, 0.20, 1 },
		borderColor = { 0, 0, 0, 1 },
		bgColor = { 0.08, 0.08, 0.08, 0.85 },
		deadBackground = true,
		deadBackgroundColor = { 0.55, 0.08, 0.08, 0.9 },
		healthOpacity = 35,
		transparentHealth = false,
		statusbarTexture = BUI.C.GLOBAL_OPTION,
		fillDirection = 'RIGHT',
		showPower = true,
		healerOnlyPower = true,

		absorb = { enabled = true, color = { 1, 1, 1, 0.6 }, texture = 'Stripes', direction = 'right' },
		healAbsorb = { enabled = true, color = { 0.9, 0.1, 0.1, 0.6 }, texture = 'Stripes', direction = 'left' },
		absorbColor = { 0.5, 0.5, 1, 1 },

		font = BUI.C.GLOBAL_OPTION,
		name = ColoredText(sizes.name, 'LEFT', sizes.nameOffsetX, 0),
		hpText = ValueText(sizes.name, '[blu:hppct]'),
		pwrText = ValueText(sizes.power, '[blu:pwr]'),
		statusText = Text(sizes.status, 'CENTER', 0, 0),
		showName = true,
		showPwrText = false,
		showStatusText = true,
		showUnitTooltips = true,

		targetBorder = { enabled = true, color = { 1, 1, 0, 1 }, thickness = 2 },
		mouseoverBorder = { enabled = true, color = { 1, 1, 1, 0.7 }, thickness = 2 },

		roleIcon = Icon(sizes.role, 'TOP', sizes.roleOffsetY),
		leaderIcon = Icon(sizes.role, 'TOPLEFT', sizes.roleOffsetY),
		raidTargetIcon = Icon(sizes.marker, 'CENTER', 0),
		resurrectIcon = Icon(sizes.resurrect, 'CENTER', 0),
		summonIcon = Icon(sizes.resurrect, 'CENTER', 0),
		readyCheckIcon = Icon(sizes.ready, 'CENTER', 0),
		combatIcon = { enabled = false, size = sizes.combat, anchor = 'TOP', offsetX = 0, offsetY = -2 },
		dispelBadge = { size = sizes.ready, anchor = 'CENTER', offsetX = 0, offsetY = 0 },
		hotSlots = { enabled = false, size = sizes.hot, spacing = 1, anchor = 'TOPRIGHT', growth = 'LEFT', offsetX = -2, offsetY = -2 },

		dispelBorder = { tintBar = true, tintStyle = 'bar', matchPlayer = true, source = 'mine', showBadge = true },

		roleOrder = ROLE_ORDER,
		classOrder = CLASS_ORDER,
	}
end

local PARTY = CommonSettings({
	name = 11, nameOffsetX = 4, power = 9, status = 12,
	role = 20, roleOffsetY = 22, marker = 32, resurrect = 30, ready = 28, combat = 18, hot = 10,
})
MergeTable(PARTY, {
	enabled = true,
	width = 160,
	height = 36,
	powerHeight = 6,
	spacing = 6,
	point = 'TOPLEFT',
	relPoint = 'TOPLEFT',
	x = 30,
	y = -200,
	growDirection = 'DOWN',
	raidGroup = 'off',
	sortBy = 'GROUP',
	showHpText = true,
	showAuraTooltips = false,
	showPlayer = false,
	showSolo = false,

	anchorFrame = '',
	anchorPoint = 'BOTTOM',
	anchorOffsetX = 0,
	anchorOffsetY = 0,
	matchAnchorWidth = false,

	showKeystone = false,
	keystone = { size = 10, outline = '', anchor = 'TOPRIGHT', offsetX = -3, offsetY = -1, color = { 1, 1, 1, 1 } },
	aggroBorder = { enabled = false, color = { 1, 0.15, 0.15, 1 }, thickness = 2, tankOrHealerOnly = false },

	buffs = Auras({ source = 'mine', size = 22, max = 6, growDirection = 'LEFT', anchorPoint = 'BOTTOMRIGHT', relativePoint = 'BOTTOMRIGHT' }),
	debuffs = Auras({ source = 'bossmob', size = 22, max = 8, anchorPoint = 'BOTTOMLEFT', relativePoint = 'BOTTOMLEFT' }),
	bigDef = Auras({ size = 28, max = 1, anchorPoint = 'LEFT', relativePoint = 'RIGHT', offsetX = 4 }),
	crowdControl = Auras({ size = 24, max = 4, anchorPoint = 'CENTER', relativePoint = 'CENTER' }),
})

local RAID = CommonSettings({
	name = 10, nameOffsetX = 3, power = 8, status = 10,
	role = 16, roleOffsetY = 18, marker = 26, resurrect = 24, ready = 22, combat = 16, hot = 8,
})
MergeTable(RAID, {
	enabled = true,
	width = 80,
	height = 36,
	powerHeight = 4,
	spacing = 2,
	groupSpacing = 8,
	groupsPerRow = 4,
	vertical = true,
	growUp = false,
	point = 'TOPLEFT',
	relPoint = 'TOPLEFT',
	x = 30,
	y = -400,
	showHpText = false,
	showAuraTooltips = true,
	roleIconFilter = 'all',
	clampGroups = true,

	raidWideSorting = false,
	wideSortBy = 'ROLE',
	wideUnitsPerColumn = 5,

	large = {
		enabled = false, threshold = 21,
		width = 64, height = 30, powerHeight = 3,
		spacing = 2, groupSpacing = 6, groupsPerRow = 4,
	},

	buffs = Auras({
		source = 'mine', size = 18, spacing = 1, rowSpacing = 1, max = 4, showTimer = false,
		growDirection = 'LEFT', anchorPoint = 'BOTTOMRIGHT', relativePoint = 'BOTTOMRIGHT',
	}),
	-- a row fits 6 but 4 is all a raid frame has room for
	debuffs = Auras({
		source = 'bossmob', size = 18, spacing = 1, rowSpacing = 1, max = 4, perRow = 6,
		anchorPoint = 'BOTTOMLEFT', relativePoint = 'BOTTOMLEFT',
	}),
	bigDef = Auras({ size = 24, max = 1, anchorPoint = 'LEFT', relativePoint = 'RIGHT', offsetX = 2 }),
	crowdControl = Auras({ size = 20, max = 3, anchorPoint = 'CENTER', relativePoint = 'CENTER' }),
})

BUI.Defaults.profile.groupFrames = {
	enabled = true,
	clickMode = 'down',
	hideBlizzardFrames = true,

	blacklistOverrides = { debuff = {}, buff = {} },
	buffPins = {},
	buffPinsOnly = false,
	hotSpells = {},

	range = { enabled = true, fadeOffline = true, insideAlpha = 1, outsideAlpha = 0.45 },
	party = PARTY,
	raid = RAID,
}

BUI.Defaults.profile.modules.groupFrames = true
