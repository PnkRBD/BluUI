local _, BUI = ...

local function TextLayout(size, anchor, offsetX, offsetY)
	return { size = size, outline = "OUTLINE", anchor = anchor, offsetX = offsetX, offsetY = offsetY }
end

local function ColoredText(size, anchor, offsetX, offsetY)
	local text = TextLayout(size, anchor, offsetX, offsetY)
	text.color = { 1, 1, 1, 1 }
	return text
end

local function ValueText(size, anchor, offsetX, offsetY, format)
	local text = ColoredText(size, anchor, offsetX, offsetY)
	text.format = format
	text.classColor = false
	return text
end

local function IconDefaults(size, anchor, offsetX, offsetY, enabled)
	return { enabled = enabled, size = size, anchor = anchor, offsetX = offsetX, offsetY = offsetY }
end

local function AuraContainer(options)
	return {
		enabled       = options.enabled ~= false,
		source        = options.source,
		size          = options.size,
		spacing       = options.spacing or 2,
		rowSpacing    = options.rowSpacing or 2,
		max           = options.max,
		maxDuration   = 0,
		perRow        = options.perRow,
		stackSize     = 10,
		stackPos      = "BOTTOMRIGHT",
		stackOffsetX  = 0,
		stackOffsetY  = 0,
		showTimer     = true,
		cdSize        = 11,
		cdPos         = "CENTER",
		cdOffsetX     = 0,
		cdOffsetY     = 0,
		showCooldownDecimals     = false,
		cooldownDecimalThreshold = 5,
		sortMethod    = "default",
		growDirection = options.growDirection,
		anchorPoint   = options.anchorPoint,
		relativePoint = options.relativePoint or options.anchorPoint,
		offsetX       = options.offsetX or 0,
		offsetY       = options.offsetY or 0,
	}
end

local function CommonSettings(sizes)
	return {
		useClassColor        = true,
		classColorNames      = true,
		nameMaxLength        = 0,
		classColorBackground = false,
		healthColor          = { 0.20, 0.70, 0.20, 1 },
		borderColor          = { 0, 0, 0, 1 },
		bgColor              = { 0.08, 0.08, 0.08, 0.85 },
		deadBackground       = true,
		deadBackgroundColor  = { 0.55, 0.08, 0.08, 0.9 },
		healthOpacity        = 35,
		transparentHealth    = false,
		statusbarTexture     = BUI.C.GLOBAL_OPTION,
		fillDirection        = "RIGHT",

		absorb = {
			enabled = true, color = { 1, 1, 1, 0.6 },
			texture = "Stripes", direction = "right",
		},
		healAbsorb = {
			enabled = true, color = { 0.9, 0.1, 0.1, 0.6 },
			texture = "Stripes", direction = "left",
		},

		font        = BUI.C.GLOBAL_OPTION,
		absorbColor = { 0.5, 0.5, 1, 1 },

		name       = ColoredText(sizes.nameSize, sizes.nameAnchor or "LEFT", sizes.nameOX or 4, 0),
		hpText     = ValueText(sizes.hpSize,  "RIGHT", -3, 0, "[blu:hppct]"),
		pwrText    = ValueText(sizes.pwrSize, "RIGHT", -3, 0, "[blu:pwr]"),
		statusText = TextLayout(sizes.statusSize, "CENTER", 0, 0),

		showStatusText   = true,
		showAuraTooltips = sizes.showAuraTooltips or false,
		showUnitTooltips = true,

		targetBorder    = { enabled = true, color = { 1, 1, 0, 1 },   thickness = 2 },
		mouseoverBorder = { enabled = true, color = { 1, 1, 1, 0.7 }, thickness = 2 },

		roleIcon       = IconDefaults(sizes.smallIcon,  "TOP",     0, sizes.iconY, true),
		leaderIcon     = IconDefaults(sizes.smallIcon,  "TOPLEFT", 0, sizes.iconY, true),
		raidTargetIcon = IconDefaults(sizes.markerIcon, "CENTER",  0, 0, true),
		resurrectIcon  = IconDefaults(sizes.rezIcon,    "CENTER",  0, 0, true),
		summonIcon     = IconDefaults(sizes.rezIcon,    "CENTER",  0, 0, true),
		readyCheckIcon = IconDefaults(sizes.readyIcon,  "CENTER",  0, 0, true),
		combatIcon     = IconDefaults(sizes.combatIcon, "TOP",     0, -2, false),
		dispelBadge    = { size = sizes.badgeSize, anchor = "CENTER", offsetX = 0, offsetY = 0 },
		hotSlots       = { enabled = false, size = sizes.hotSize, spacing = 1, anchor = "TOPRIGHT", growth = "LEFT", offsetX = -2, offsetY = -2 },

		buffs = AuraContainer({
			enabled = sizes.buffsOn, source = "mine", size = sizes.smallAura,
			spacing = sizes.auraGap, rowSpacing = sizes.auraGap, max = sizes.buffMax, perRow = sizes.buffMax,
			growDirection = "LEFT", anchorPoint = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT",
		}),
		debuffs = AuraContainer({
			enabled = sizes.debuffsOn, source = "bossmob", size = sizes.smallAura,
			spacing = sizes.auraGap, rowSpacing = sizes.auraGap, max = sizes.debuffMax, perRow = sizes.debuffMax,
			growDirection = "RIGHT", anchorPoint = "BOTTOMLEFT", relativePoint = "BOTTOMLEFT",
		}),
		bigDef = AuraContainer({
			size = sizes.bigDefSize, max = 1, perRow = 1,
			growDirection = "RIGHT", anchorPoint = "LEFT", relativePoint = "RIGHT",
			offsetX = sizes.bigDefOX, offsetY = 0,
		}),
		crowdControl = AuraContainer({
			size = sizes.ccSize, max = sizes.ccMax, perRow = sizes.ccMax,
			growDirection = "RIGHT", anchorPoint = "CENTER", relativePoint = "CENTER",
		}),
		dispelBorder = {
			tintBar = true, tintStyle = "bar", matchPlayer = true, source = "mine", showBadge = true,
		},
	}
end

local KEYSTONE_TEXT = ColoredText(10, "TOPRIGHT", -3, -1)
KEYSTONE_TEXT.outline = ""

local PARTY = CommonSettings({
	nameSize = 11, hpSize = 11, pwrSize = 9, statusSize = 12,
	smallIcon = 20, markerIcon = 32, rezIcon = 30, readyIcon = 28,
	combatIcon = 18, badgeSize = 28, iconY = 22,
	smallAura = 22, auraGap = 2, buffMax = 6, debuffMax = 8, buffsOn = true, debuffsOn = true,
	bigDefSize = 28, bigDefOX = 4, ccSize = 24, ccMax = 4, hotSize = 10,
})
MergeTable(PARTY, {
	enabled     = true,
	width       = 160,
	height      = 36,
	powerHeight = 6,
	showPower   = true,
	spacing     = 6,
	point       = "TOPLEFT",
	relPoint    = "TOPLEFT",
	x           = 30,
	y           = -200,
	growDirection = "DOWN",
	raidGroup   = "off",
	showName    = true,
	showHpText  = true,
	showPwrText = false,

	showKeystone = false,
	keystone     = KEYSTONE_TEXT,

	anchorFrame      = "",
	anchorPoint      = "BOTTOM",
	anchorOffsetX    = 0,
	anchorOffsetY    = 0,
	matchAnchorWidth = false,

	showPlayer      = false,
	showSolo        = false,
	healerOnlyPower = true,

	aggroBorder = { enabled = false, color = { 1, 0.15, 0.15, 1 }, thickness = 2, tankOrHealerOnly = false },

	sortBy     = "GROUP",
	roleOrder  = "TANK,HEALER,DAMAGER",
	classOrder = "DEATHKNIGHT,DEMONHUNTER,DRUID,EVOKER,HUNTER,MAGE,MONK,PALADIN,PRIEST,ROGUE,SHAMAN,WARLOCK,WARRIOR",
})

local RAID = CommonSettings({
	nameSize = 10, hpSize = 10, pwrSize = 8, statusSize = 10,
	nameOX = 3,
	smallIcon = 16, markerIcon = 26, rezIcon = 24, readyIcon = 22,
	combatIcon = 16, badgeSize = 22, iconY = 18,
	smallAura = 18, auraGap = 1, buffMax = 4, debuffMax = 6, buffsOn = true, debuffsOn = true,
	bigDefSize = 24, bigDefOX = 2, ccSize = 20, ccMax = 3, hotSize = 8,
	showAuraTooltips = true,
})
MergeTable(RAID, {
	enabled         = true,
	roleIconFilter  = "all",
	clampGroups     = true,
	raidWideSorting = false,
	wideSortBy      = "ROLE",
	wideUnitsPerColumn = 5,
	roleOrder  = "TANK,HEALER,DAMAGER",
	classOrder = "DEATHKNIGHT,DEMONHUNTER,DRUID,EVOKER,HUNTER,MAGE,MONK,PALADIN,PRIEST,ROGUE,SHAMAN,WARLOCK,WARRIOR",
	large = {
		enabled = false, threshold = 21,
		width = 64, height = 30, powerHeight = 3,
		spacing = 2, groupSpacing = 6, groupsPerRow = 4,
	},
	width           = 80,
	height          = 36,
	powerHeight     = 4,
	showPower       = true,
	spacing         = 2,
	groupSpacing    = 8,
	groupsPerRow    = 4,
	vertical        = true,
	growUp          = false,
	point           = "TOPLEFT",
	relPoint        = "TOPLEFT",
	x               = 30,
	y               = -400,
	showName        = true,
	showHpText      = false,
	showPwrText     = false,
	healerOnlyPower = true,
})
RAID.debuffs.max = 4
RAID.buffs.showTimer = false

BUI.Defaults.profile.groupFrames = {
	enabled            = true,
	clickMode          = "down",
	hideBlizzardFrames = true,

	blacklistOverrides = { debuff = {}, buff = {} },
	buffPins           = {},
	buffPinsOnly       = false,
	hotSpells          = {},

	range = {
		enabled      = true,
		fadeOffline  = true,
		insideAlpha  = 1.0,
		outsideAlpha = 0.45,
	},
	party = PARTY,
	raid  = RAID,
}

BUI.Defaults.profile.modules.groupFrames = true
