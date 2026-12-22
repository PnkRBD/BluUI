local _, BUI = ...

local Pixel = BUI.Pixel
local Events = BUI.Events

local BuffFrames = {}
BUI.BuffFrames = BuffFrames

local ICON_CROP = 0.08
local BORDER_COLOR = { 0, 0, 0, 1 }
local GROUP_KEY = 'all'
local PIN_KEY = 'pinned'
local TYPE_KEY = 'type'
-- top one wins when a debuff fits more than one
local DEBUFF_TYPES = { 'bossAura', 'crowdControl', 'dispellable', 'anyDispellable', 'npcHarmful', 'priorityDebuff' }
local PIN_ORDER = 1
local GROUP_ORDER = PIN_ORDER + #DEBUFF_TYPES + 1
local HIDDEN_ROLESET = 'alwaysBlocked'
local BLIZZARD_ROLESET = 'buffs'
local BLIZZARD_FRAMES = { 'BuffFrame', 'DebuffFrame' }
local WEAPON_SLOTS = { 'MainHand', 'OffHand' }
local CANCEL_BUTTON = 'RightButtonUp'
local TIMER_BAND = 1.5
local TEXT_BOX_SPAN = 2

local function TimerRule(unitSeconds, format)
	local Rounding = Enum.NumericRuleFormatRounding
	if unitSeconds == 1 then return { threshold = 0, step = 1, rounding = Rounding.Down, format = format } end
	return {
		threshold = 1 + TIMER_BAND * unitSeconds,
		format = format,
		components = { { div = unitSeconds, step = 1, rounding = Rounding.Up } },
	}
end

local function TimerFormatter(compact, decimals)
	local gap = compact and '' or ' '
	local breakpoints = {}
	if decimals > 0 then
		breakpoints[1] = { threshold = 0, step = 0.1, rounding = Enum.NumericRuleFormatRounding.Down, format = '%.1f' .. gap .. 's' }
	end
	local seconds = TimerRule(1, '%d' .. gap .. 's')
	seconds.threshold = decimals
	breakpoints[#breakpoints + 1] = seconds
	breakpoints[#breakpoints + 1] = TimerRule(SECONDS_PER_MIN, '%d' .. gap .. 'm')
	breakpoints[#breakpoints + 1] = TimerRule(SECONDS_PER_HOUR, '%d' .. gap .. 'h')
	breakpoints[#breakpoints + 1] = TimerRule(SECONDS_PER_DAY, '%d' .. gap .. 'd')
	local formatter = C_StringUtil.CreateNumericRuleFormatter()
	formatter:SetBreakpoints(breakpoints)
	return formatter
end

local timerOptions = {}

local function TimerOptions(compact, decimals)
	if decimals == 0 and not compact then return nil end
	local key = (compact and 'c' or 'n') .. decimals
	local options = timerOptions[key]
	if not options then
		options = { textFormatter = TimerFormatter(compact, decimals) }
		timerOptions[key] = options
	end
	return options
end

local SORT_METHODS = {
	{ value = 'time',     text = 'Time remaining', enumKey = 'ExpirationOnly' },
	{ value = 'priority', text = 'Priority order', enumKey = 'Default' },
	{ value = 'name',     text = 'Spell name',     enumKey = 'NameOnly' },
	{ value = 'applied',  text = 'Order applied',  enumKey = 'AuraInstanceIDOnly' },
}
BuffFrames.SORT_METHODS = SORT_METHODS

local KINDS = {
	buffs   = { frameName = 'BUI_BuffFrame',   filter = 'HELPFUL', list = 'buff', cancel = true, enchants = true, hint = 'Buffs | Drag to Reposition | Right-Click to Lock' },
	debuffs = { frameName = 'BUI_DebuffFrame', filter = 'HARMFUL', list = 'debuff', types = DEBUFF_TYPES, dispel = true, hint = 'Debuffs | Drag to Reposition | Right-Click to Lock' },
}
local KIND_ORDER = { 'buffs', 'debuffs' }

local headers = {}
local built = false
local restylePending = false

local function Settings()
	return BUI.GetDB().buffFrames
end

local function Enabled()
	return BUI.IsModuleEnabled('buffFrames')
end

local function Restricted()
	return BUI.Tools.ShouldAurasBeSecret() or BUI.Tools.AuraQueriesBlocked()
end

local function SortMethod(config)
	for _, choice in ipairs(SORT_METHODS) do
		if choice.value == config.sortMethod then return AuraContainerSortMethod[choice.enumKey] end
	end
	return AuraContainerSortMethod.Default
end

local function SortDirection(config)
	return config.sortReverse and AuraContainerSortDirection.Reverse or AuraContainerSortDirection.Normal
end

local function GrowthPoint(config)
	return (config.growY == 'UP' and 'BOTTOM' or 'TOP') .. (config.growX == 'RIGHT' and 'LEFT' or 'RIGHT')
end

local function GridWidth(config)
	return config.perRow * config.size + (config.perRow - 1) * config.spacing
end

local function GridHeight(config)
	return config.rows * config.size + (config.rows - 1) * config.rowSpacing
end

local function ElementLayout(config, order)
	return {
		elementWidth = Pixel.Scale(config.size),
		elementHeight = Pixel.Scale(config.size),
		elementSpacing = Pixel.Scale(config.spacing),
		lineSpacing = Pixel.Scale(config.rowSpacing),
		layoutIndex = order,
	}
end

local function EnchantLayout(config)
	local layout = ElementLayout(config)
	local Placement = CustomAuraContainerItemEnchantmentPlacement
	layout.placement = config.sortReverse and Placement.AfterAuraGroups or Placement.BeforeAuraGroups
	return layout
end

local function EvenPixels(frame, units)
	local pixel = Pixel.PixelSizeFor(frame, 1)
	return math.ceil(units / pixel / 2) * 2 * pixel
end

local function TextJustify(anchor)
	local horizontal = anchor:find('LEFT') and 'LEFT' or anchor:find('RIGHT') and 'RIGHT' or 'CENTER'
	local vertical = anchor:find('TOP') and 'TOP' or anchor:find('BOTTOM') and 'BOTTOM' or 'MIDDLE'
	return horizontal, vertical
end

local function PlaceText(fontString, button, anchor, offsetX, offsetY, iconSize, fontSize)
	local horizontal, vertical = TextJustify(anchor)
	fontString:SetWordWrap(false)
	fontString:SetJustifyH(horizontal)
	fontString:SetJustifyV(vertical)
	fontString:SetSize(EvenPixels(button, iconSize * TEXT_BOX_SPAN), EvenPixels(button, fontSize * TEXT_BOX_SPAN))
	fontString:ClearAllPoints()
	fontString:SetPoint(anchor, button, anchor, Pixel.ScaleFor(button, offsetX), Pixel.ScaleFor(button, offsetY))
end

local function StyleButton(header, button)
	local config = Settings()[header.key]
	local parts = header.parts[button]
	local size = Pixel.Scale(config.size)
	local font, outline = BUI.GetModuleFont(config), config.fontOutline
	button:SetSize(size, size)

	local timer = config.timer
	local decimals = config.showCooldownDecimals and config.cooldownDecimalThreshold or 0
	Pixel.ApplyFont(parts.duration, config.durationSize, font, outline)
	PlaceText(parts.duration, button, config.durationAnchor, config.durationOffsetX, config.durationOffsetY, size, config.durationSize)
	button:SetDurationText(parts.duration, TimerOptions(config.compactTimer, decimals))
	parts.duration:SetShown(timer == 'below')
	Pixel.ApplyFont(parts.count, config.countSize, font, outline)
	PlaceText(parts.count, button, config.countAnchor, config.countOffsetX, config.countOffsetY, size, config.countSize)

	local cooldown = parts.cooldown
	cooldown:SetDrawSwipe(config.swipe)
	cooldown:SetReverse(config.swipeReverse)
	cooldown:SetDrawEdge(config.swipeEdge)
	cooldown:SetHideCountdownNumbers(timer ~= 'icon')
	cooldown:SetCountdownMillisecondsThreshold(decimals)
	Pixel.ApplyFont(cooldown:GetCountdownFontString(), config.durationSize, font, outline)
	button:SetCancelAuraButtons((header.kind.cancel and config.rightClickCancel) and CANCEL_BUTTON or nil)
	button:SetHideTooltipInCombat(not config.tooltipsInCombat)
	button:SetMouseMotionEnabled(config.tooltips)
	if parts.dispel then parts.dispelStamp = BUI.AuraEngine.SyncDispelBorder(button, parts.dispel, parts.dispelStamp, true) end
end

local function BuildButton(header, button)
	local base = button:CreateTexture(nil, 'BACKGROUND', nil, 0)
	base:SetAllPoints()
	base:SetColorTexture(BORDER_COLOR[1], BORDER_COLOR[2], BORDER_COLOR[3], BORDER_COLOR[4])

	local dispel
	if header.kind.dispel then
		dispel = button:CreateTexture(nil, 'BACKGROUND', nil, 1)
		dispel:SetAllPoints()
		dispel:SetColorTexture(1, 1, 1, 1)
	end

	local edge = Pixel.PixelSize(1)
	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetPoint('TOPLEFT', edge, -edge)
	icon:SetPoint('BOTTOMRIGHT', -edge, edge)
	icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)

	local cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
	cooldown:SetPoint('TOPLEFT', edge, -edge)
	cooldown:SetPoint('BOTTOMRIGHT', -edge, edge)

	local textHost = CreateFrame('Frame', nil, button)
	textHost:SetAllPoints()
	textHost:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	textHost:EnableMouse(false)

	header.parts[button] = {
		cooldown = cooldown,
		count = textHost:CreateFontString(nil, 'OVERLAY'),
		duration = textHost:CreateFontString(nil, 'OVERLAY'),
		dispel = dispel,
	}
	header.buttons[#header.buttons + 1] = button
	StyleButton(header, button)

	local parts = header.parts[button]
	button:SetIcon(icon)
	button:SetDurationCooldown(cooldown)
	button:SetApplicationCount(parts.count, {})
end

-- lust debuffs have no type of their own, so they ride along as pins
local function Pins(header)
	local settings = Settings()
	local pins = CopyTable(settings.pinned[header.kind.list])
	if header.kind.types and settings.debuffTypes.lust then
		for spellID in pairs(BUI.GroupFrames.AuraRegistry.satedIDs) do pins[spellID] = true end
	end
	return pins
end

local function PinsOnly(header)
	local settings, kind = Settings(), header.kind
	local hasPicks = next(settings.pinned[kind.list]) ~= nil or (kind.types ~= nil and next(settings.debuffTypes) ~= nil)
	return hasPicks and settings.pinnedOnly[kind.list]
end

local function ShowEnchants(header)
	local shown = not PinsOnly(header)
	for _, slot in ipairs(WEAPON_SLOTS) do
		header.container:SetItemEnchantmentEnabled(AuraContainerItemEnchantmentSlot[slot], shown)
	end
end

local function RestyleButtons()
	if Restricted() then
		restylePending = true
		return
	end
	restylePending = false
	for _, header in pairs(headers) do
		if header.kind.enchants then ShowEnchants(header) end
		for _, button in ipairs(header.buttons) do StyleButton(header, button) end
	end
end

local function AddGroup(header, key, order, count)
	local config = Settings()[header.key]
	header.container:AddAuraGroup(key, header.kind.filter, {
		maxFrameCount = count,
		initializeFrame = header.Initialize,
		sortMethod = SortMethod(config),
		sortDirection = SortDirection(config),
		layout = ElementLayout(config, order),
	})
end

local function TypeCondition(id)
	local rule = BUI.AuraRules.BY_ID[id]
	local token = rule.engineFilter and rule.engineFilter:match('|(.+)$')
	if token then return token end
	return nil, next(rule.engineCandidates)
end

-- one group per picked type, hands back what the leftovers need to skip
local function LayoutTypes(header, exclude, count)
	local config, picked = Settings()[header.key], Settings().debuffTypes
	local container = header.container
	local filter, candidates = header.kind.filter, { excludeSpellIDs = exclude }
	for index, id in ipairs(header.kind.types) do
		local key, order = TYPE_KEY .. id, PIN_ORDER + index
		if picked[id] then
			if not container:HasAuraGroup(key) then AddGroup(header, key, order, count) end
			local token, flag, value = TypeCondition(id)
			local wanted = CopyTable(candidates)
			if flag then wanted[flag] = value end
			container:SetAuraGroupLayout(key, ElementLayout(config, order))
			container:SetAuraGroupSortMethod(key, SortMethod(config), SortDirection(config))
			container:SetAuraGroupEnabled(key, true)
			container:SetAuraGroupMaxFrameCount(key, count)
			container:SetAuraGroupFilterString(key, token and (filter .. '|' .. token) or filter)
			container:SetAuraGroupCandidateFilters(key, wanted)
			if token then
				filter = filter .. '|!' .. token
			else
				candidates[flag] = not value
			end
		elseif container:HasAuraGroup(key) then
			container:SetAuraGroupMaxFrameCount(key, 0)
			if not Restricted() then container:SetAuraGroupEnabled(key, false) end
		end
	end
	return filter, candidates
end

local function ApplyLayout(header)
	local config = Settings()[header.key]
	local container, holder = header.container, header.holder
	local point = GrowthPoint(config)
	local FlowDirection = AnchorUtil.FlowDirection

	container:SetFlowLayoutAnchorPoint(point)
	container:SetFlowLayoutGrowthDirection(
		config.growX == 'RIGHT' and FlowDirection.Right or FlowDirection.Left,
		config.growY == 'UP' and FlowDirection.Up or FlowDirection.Down)
	container:SetFlowLayoutMaximumLineSize(Pixel.Scale(GridWidth(config)) + 0.4)
	local settings = Settings()
	local pins = Pins(header)
	local hasPins = next(pins) ~= nil
	local blacklist = settings.blacklist[header.kind.list]
	if next(blacklist) == nil then blacklist = nil end
	local exclude = blacklist
	if hasPins then
		exclude = {}
		if blacklist then
			for spellID in pairs(blacklist) do exclude[spellID] = true end
		end
		for spellID in pairs(pins) do exclude[spellID] = true end
	end
	local count = config.perRow * config.rows
	container:SetAuraGroupLayout(PIN_KEY, ElementLayout(config, PIN_ORDER))
	container:SetAuraGroupLayout(GROUP_KEY, ElementLayout(config, GROUP_ORDER))
	container:SetAuraGroupSortMethod(PIN_KEY, SortMethod(config), SortDirection(config))
	container:SetAuraGroupSortMethod(GROUP_KEY, SortMethod(config), SortDirection(config))
	if hasPins or not Restricted() then container:SetAuraGroupEnabled(PIN_KEY, hasPins) end
	container:SetAuraGroupMaxFrameCount(PIN_KEY, hasPins and count or 0)
	container:SetAuraGroupCandidateFilters(PIN_KEY, { includeSpellIDs = pins, excludeSpellIDs = blacklist })
	container:SetAuraGroupMaxFrameCount(GROUP_KEY, PinsOnly(header) and 0 or count)
	local filter, candidates = header.kind.filter, { excludeSpellIDs = exclude }
	if header.kind.types then
		filter, candidates = LayoutTypes(header, exclude, count)
	elseif settings.maxBuffDuration > 0 then
		candidates.maxDuration = settings.maxBuffDuration
	end
	container:SetAuraGroupFilterString(GROUP_KEY, filter)
	container:SetAuraGroupCandidateFilters(GROUP_KEY, candidates)
	if header.kind.enchants then
		container:SetItemEnchantmentLayout(EnchantLayout(config))
		container:SetItemEnchantmentSortMethod(AuraContainerItemEnchantmentSortMethod.Duration, SortDirection(config))
	end

	holder:SetSize(Pixel.Scale(GridWidth(config)), Pixel.Scale(GridHeight(config)))
	BUI.Anchor.ApplyPosition(holder, config)
	container:ClearAllPoints()
	container:SetPoint(point, holder, point)
end

local function IsLocked(key)
	return Settings()[key].locked
end

local function ApplyLock(header)
	header.holder:EnableMouse(not IsLocked(header.key))
	header.holder:RefreshDragState()
end

local function BuildHeader(key)
	local kind = KINDS[key]
	local config = Settings()[key]
	local holder = CreateFrame('Frame', kind.frameName, UIParent)
	holder:SetFrameStrata('HIGH')
	holder:SetClampedToScreen(true)

	local container = CreateFrame('AuraContainer', nil, UIParent, 'CustomAuraContainerTemplate')
	container:SetFrameStrata('MEDIUM')
	container:SetSize(1, 1)

	local header = { key = key, kind = kind, holder = holder, container = container, parts = {}, buttons = {} }
	headers[key] = header

	function header.Initialize(button)
		xpcall(BuildButton, geterrorhandler(), header, button)
	end
	AddGroup(header, PIN_KEY, PIN_ORDER, 0)
	AddGroup(header, GROUP_KEY, GROUP_ORDER, config.perRow * config.rows)
	if kind.enchants then
		for _, slot in ipairs(WEAPON_SLOTS) do
			container:AddItemEnchantment(AuraContainerItemEnchantmentSlot[slot], { initializeFrame = header.Initialize, hidePermanent = true })
		end
	end

	BUI.Dragging.MakeDraggable(holder, {
		skipClickThrough = true,
		showHint = true,
		showUnlockedBg = true,
		hintText = kind.hint,
		isLocked = function() return IsLocked(key) end,
		onRightClick = function()
			Settings()[key].locked = true
			BuffFrames.Refresh()
		end,
		onPositionChanged = function() BUI.Anchor.SaveDrop(holder, Settings()[key]) end,
	})

	ApplyLayout(header)
	container:SetUnit('player')
	container:SetEnabled(true)
end

local function SetBlizzardHidden(hidden)
	for _, name in ipairs(BLIZZARD_FRAMES) do
		_G[name]:SetRolesets(hidden and HIDDEN_ROLESET or BLIZZARD_ROLESET)
	end
end

function BuffFrames.Refresh()
	if not built then return end
	local enabled = Enabled()
	SetBlizzardHidden(enabled)
	for _, key in ipairs(KIND_ORDER) do
		local header = headers[key]
		local shown = enabled and Settings()[key].enabled
		header.container:SetEnabled(shown)
		header.container:SetShown(shown)
		header.holder:SetShown(shown)
		if shown then
			ApplyLayout(header)
			ApplyLock(header)
		end
	end
	RestyleButtons()
end

local function Build()
	if built or not Enabled() then return end
	built = true
	for _, key in ipairs(KIND_ORDER) do BuildHeader(key) end
	BuffFrames.Refresh()
	BUI.Anchor.RegisterCallback('BuffFrames', function()
		if not built or InCombatLockdown() then return end
		for _, header in pairs(headers) do
			if header.holder:IsShown() then BUI.Anchor.ApplyPosition(header.holder, Settings()[header.key]) end
		end
	end)
	BUI.Tools.OnAuraQueriesUnblocked(function()
		if restylePending then RestyleButtons() end
	end)
end

Events:Once('PLAYER_ENTERING_WORLD', 'BuffFrames', Build)

BUI.RegisterModuleControl('buffFrames', function(enabled)
	if enabled and not built then
		Build()
	else
		BuffFrames.Refresh()
	end
end)
