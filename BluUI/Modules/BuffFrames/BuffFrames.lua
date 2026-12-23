local _, BUI = ...

local Pixel = BUI.Pixel
local Scale = Pixel.Scale
local Anchor = BUI.Anchor
local AuraTools = BUI.Tools

local BuffFrames = {}
BUI.BuffFrames = BuffFrames

local ICON_CROP = 0.08
local WEAPON_SLOTS = { 'MainHand', 'OffHand' }
local PINS, REST = 'pinned', 'all'

-- top one wins when a debuff fits more than one
local DEBUFF_TYPES = { 'bossAura', 'crowdControl', 'dispellable', 'anyDispellable', 'npcHarmful', 'priorityDebuff' }
local PINS_ORDER = 1
local REST_ORDER = PINS_ORDER + #DEBUFF_TYPES + 1

local KINDS = {
	{ key = 'buffs', frameName = 'BUI_BuffFrame', blizzard = BuffFrame, filter = 'HELPFUL', list = 'buff', cancel = true, enchants = true, hint = 'Buffs | Drag to Reposition | Right-Click to Lock' },
	{ key = 'debuffs', frameName = 'BUI_DebuffFrame', blizzard = DebuffFrame, filter = 'HARMFUL', list = 'debuff', types = DEBUFF_TYPES, dispel = true, hint = 'Debuffs | Drag to Reposition | Right-Click to Lock' },
}

BuffFrames.SORT_METHODS = {
	{ value = 'time', text = 'Time remaining' },
	{ value = 'priority', text = 'Priority order' },
	{ value = 'name', text = 'Spell name' },
	{ value = 'applied', text = 'Order applied' },
}
local BLIZZARD_SORT = { time = 'ExpirationOnly', priority = 'Default', name = 'NameOnly', applied = 'AuraInstanceIDOnly' }

local headers = {}
local timerOptions = {}
local restylePending = false

local function Settings()
	return BUI.GetDB().buffFrames
end

-- the game won't let us touch the buttons then
local function Restricted()
	return AuraTools.ShouldAurasBeSecret() or AuraTools.AuraQueriesBlocked()
end

-- 90 seconds still counts in seconds, 90 minutes in minutes
local function TimerFormatter(gap, decimals)
	local Rounding = Enum.NumericRuleFormatRounding
	local rules = {}
	if decimals > 0 then
		table.insert(rules, { threshold = 0, step = 0.1, rounding = Rounding.Down, format = '%.1f' .. gap .. 's' })
	end
	table.insert(rules, { threshold = decimals, step = 1, rounding = Rounding.Down, format = '%d' .. gap .. 's' })
	for _, unit in ipairs({ { SECONDS_PER_MIN, 'm' }, { SECONDS_PER_HOUR, 'h' }, { SECONDS_PER_DAY, 'd' } }) do
		local seconds, letter = unpack(unit)
		table.insert(rules, {
			threshold = 1 + 1.5 * seconds,
			format = '%d' .. gap .. letter,
			components = { { div = seconds, step = 1, rounding = Rounding.Up } },
		})
	end
	local formatter = C_StringUtil.CreateNumericRuleFormatter()
	formatter:SetBreakpoints(rules)
	return formatter
end

-- nil is the game's own look, '11 s'
local function TimerOptions(compact, decimals)
	if decimals == 0 and not compact then return nil end
	local gap = compact and '' or ' '
	local key = gap .. decimals
	timerOptions[key] = timerOptions[key] or { textFormatter = TimerFormatter(gap, decimals) }
	return timerOptions[key]
end

local function EvenPixels(frame, units)
	local pixel = Pixel.PixelSizeFor(frame, 1)
	return math.ceil(units / pixel / 2) * 2 * pixel
end

local function PlaceText(text, button, settings, name)
	local anchor, size = settings[name .. 'Anchor'], settings[name .. 'Size']
	Pixel.ApplyFont(text, size, BUI.GetModuleFont(settings), settings.fontOutline)
	text:SetWordWrap(false)
	text:SetJustifyH(anchor:match('LEFT$') or anchor:match('RIGHT$') or 'CENTER')
	text:SetJustifyV(anchor:match('^TOP') or anchor:match('^BOTTOM') or 'MIDDLE')
	text:SetSize(EvenPixels(button, Scale(settings.size) * 2), EvenPixels(button, size * 2))
	text:ClearAllPoints()
	text:SetPoint(anchor, button, anchor, Pixel.ScaleFor(button, settings[name .. 'OffsetX']), Pixel.ScaleFor(button, settings[name .. 'OffsetY']))
end

local function StyleCooldown(cooldown, settings, decimals)
	cooldown:SetDrawSwipe(settings.swipe)
	cooldown:SetReverse(settings.swipeReverse)
	cooldown:SetDrawEdge(settings.swipeEdge)
	cooldown:SetHideCountdownNumbers(settings.timer ~= 'icon')
	cooldown:SetCountdownMillisecondsThreshold(decimals)
	Pixel.ApplyFont(cooldown:GetCountdownFontString(), settings.durationSize, BUI.GetModuleFont(settings), settings.fontOutline)
end

local function StyleButton(header, button)
	local settings = Settings()[header.kind.key]
	local parts = header.buttons[button]
	local decimals = settings.showCooldownDecimals and settings.cooldownDecimalThreshold or 0
	button:SetSize(Scale(settings.size), Scale(settings.size))
	PlaceText(parts.duration, button, settings, 'duration')
	button:SetDurationText(parts.duration, TimerOptions(settings.compactTimer, decimals))
	parts.duration:SetShown(settings.timer == 'below')
	PlaceText(parts.count, button, settings, 'count')
	StyleCooldown(parts.cooldown, settings, decimals)

	button:SetCancelAuraButtons(header.kind.cancel and settings.rightClickCancel and 'RightButtonUp' or nil)
	button:SetHideTooltipInCombat(not settings.tooltipsInCombat)
	button:SetMouseMotionEnabled(settings.tooltips)
	if parts.dispel then parts.dispelStamp = BUI.AuraEngine.SyncDispelBorder(button, parts.dispel, parts.dispelStamp, true) end
end

local function FillInside(region)
	local edge = Pixel.PixelSize(1)
	region:SetPoint('TOPLEFT', edge, -edge)
	region:SetPoint('BOTTOMRIGHT', -edge, edge)
end

local function Backing(button, subLayer, brightness)
	local backing = button:CreateTexture(nil, 'BACKGROUND', nil, subLayer)
	backing:SetAllPoints()
	backing:SetColorTexture(brightness, brightness, brightness, 1)
	return backing
end

local function BuildButton(header, button)
	Backing(button, 0, 0)
	local icon = button:CreateTexture(nil, 'ARTWORK')
	FillInside(icon)
	icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
	local cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
	FillInside(cooldown)

	-- or the swipe covers the text
	local above = CreateFrame('Frame', nil, button)
	above:SetAllPoints()
	above:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	above:EnableMouse(false)

	local parts = {
		cooldown = cooldown,
		count = above:CreateFontString(nil, 'OVERLAY'),
		duration = above:CreateFontString(nil, 'OVERLAY'),
		-- white, the game colors it
		dispel = header.kind.dispel and Backing(button, 1, 1),
	}
	header.buttons[button] = parts
	StyleButton(header, button)
	button:SetIcon(icon)
	button:SetDurationCooldown(cooldown)
	button:SetApplicationCount(parts.count, {})
end

-- the engine takes nil for no list. an empty one makes it rebuild every fight
local function Together(...)
	local spells = {}
	for _, list in ipairs({ ... }) do MergeTable(spells, list) end
	return next(spells) and spells
end

-- lust debuffs have no type of their own, so they ride along as pins
local function Pins(kind)
	local settings = Settings()
	local lust = kind.types and settings.debuffTypes.lust
	return Together(settings.pinned[kind.list], lust and BUI.GroupFrames.AuraRegistry.satedIDs or {})
end

local function PinsOnly(kind)
	local settings = Settings()
	if not settings.pinnedOnly[kind.list] then return false end
	return next(settings.pinned[kind.list]) ~= nil or kind.types ~= nil and next(settings.debuffTypes) ~= nil
end

local function ShowEnchants(header)
	local shown = not PinsOnly(header.kind)
	for _, slot in ipairs(WEAPON_SLOTS) do
		header.container:SetItemEnchantmentEnabled(AuraContainerItemEnchantmentSlot[slot], shown)
	end
end

local function RestyleButtons()
	restylePending = Restricted()
	if restylePending then return end
	for _, header in ipairs(headers) do
		if header.kind.enchants then ShowEnchants(header) end
		for button in pairs(header.buttons) do StyleButton(header, button) end
	end
end

local function ElementLayout(settings, order)
	return {
		elementWidth = Scale(settings.size),
		elementHeight = Scale(settings.size),
		elementSpacing = Scale(settings.spacing),
		lineSpacing = Scale(settings.rowSpacing),
		layoutIndex = order,
	}
end

local function Sorting(settings)
	local Direction = AuraContainerSortDirection
	return AuraContainerSortMethod[BLIZZARD_SORT[settings.sortMethod]], settings.sortReverse and Direction.Reverse or Direction.Normal
end

local function AddGroup(header, key, order, count)
	local settings = Settings()[header.kind.key]
	local method, direction = Sorting(settings)
	header.container:AddAuraGroup(key, header.kind.filter, {
		maxFrameCount = count,
		initializeFrame = header.Initialize,
		sortMethod = method,
		sortDirection = direction,
		layout = ElementLayout(settings, order),
	})
end

local function SetGroup(header, key, order, count, filter, candidates)
	local settings, container = Settings()[header.kind.key], header.container
	container:SetAuraGroupLayout(key, ElementLayout(settings, order))
	container:SetAuraGroupSortMethod(key, Sorting(settings))
	container:SetAuraGroupMaxFrameCount(key, count)
	container:SetAuraGroupFilterString(key, filter)
	container:SetAuraGroupCandidateFilters(key, candidates)
end

-- turning one off lets go of its buttons, not allowed while they're restricted
local function EmptyGroup(container, key)
	container:SetAuraGroupMaxFrameCount(key, 0)
	if not Restricted() then container:SetAuraGroupEnabled(key, false) end
end

-- a type is either a filter word or a yes or no the engine checks
local function TypeRule(id)
	local rule = BUI.AuraRules.BY_ID[id]
	local word = rule.engineFilter and rule.engineFilter:match('|(.+)$')
	if word then return word end
	return nil, next(rule.engineCandidates)
end

-- one group per picked type, each skips what the ones before it took
local function SetTypes(header, count, candidates)
	local container, filter = header.container, header.kind.filter
	for index, id in ipairs(header.kind.types) do
		local key, order = 'type' .. id, PINS_ORDER + index
		local exists = container:HasAuraGroup(key)
		if Settings().debuffTypes[id] then
			if not exists then AddGroup(header, key, order, count) end
			local word, flag, value = TypeRule(id)
			local wanted = CopyTable(candidates)
			container:SetAuraGroupEnabled(key, true)
			if word then
				SetGroup(header, key, order, count, filter .. '|' .. word, wanted)
				filter = filter .. '|!' .. word
			else
				wanted[flag] = value
				SetGroup(header, key, order, count, filter, wanted)
				candidates[flag] = not value
			end
		elseif exists then
			EmptyGroup(container, key)
		end
	end
	return filter
end

local function SetGroups(header)
	local kind, settings = header.kind, Settings()
	local grid = settings[kind.key]
	local count = grid.perRow * grid.rows
	local pins, hidden = Pins(kind), Together(settings.blacklist[kind.list])
	SetGroup(header, PINS, PINS_ORDER, pins and count or 0, kind.filter, { includeSpellIDs = pins, excludeSpellIDs = hidden })
	if pins then
		header.container:SetAuraGroupEnabled(PINS, true)
	else
		EmptyGroup(header.container, PINS)
	end

	local filter, candidates = kind.filter, { excludeSpellIDs = Together(pins or {}, hidden or {}) }
	if kind.types then
		filter = SetTypes(header, count, candidates)
	elseif settings.maxBuffDuration > 0 then
		candidates.maxDuration = settings.maxBuffDuration
	end
	SetGroup(header, REST, REST_ORDER, PinsOnly(kind) and 0 or count, filter, candidates)
end

local function SetEnchants(container, settings)
	local Placement = CustomAuraContainerItemEnchantmentPlacement
	local layout = ElementLayout(settings)
	layout.placement = settings.sortReverse and Placement.AfterAuraGroups or Placement.BeforeAuraGroups
	container:SetItemEnchantmentLayout(layout)
	local _, direction = Sorting(settings)
	container:SetItemEnchantmentSortMethod(AuraContainerItemEnchantmentSortMethod.Duration, direction)
end

local function PlaceHeader(header)
	local settings, container, holder = Settings()[header.kind.key], header.container, header.holder
	local Direction = AnchorUtil.FlowDirection
	local toRight, up = settings.growX == 'RIGHT', settings.growY == 'UP'
	local corner = (up and 'BOTTOM' or 'TOP') .. (toRight and 'LEFT' or 'RIGHT')
	local width = Scale(settings.perRow * (settings.size + settings.spacing) - settings.spacing)
	local height = Scale(settings.rows * (settings.size + settings.rowSpacing) - settings.rowSpacing)

	container:SetFlowLayoutAnchorPoint(corner)
	container:SetFlowLayoutGrowthDirection(toRight and Direction.Right or Direction.Left, up and Direction.Up or Direction.Down)
	-- a hair extra, or rounding drops the last one to the next row
	container:SetFlowLayoutMaximumLineSize(width + 0.4)
	holder:SetSize(width, height)
	Anchor.ApplyPosition(holder, settings)
	container:ClearAllPoints()
	container:SetPoint(corner, holder, corner)
end

local function BuildHolder(kind)
	local holder = CreateFrame('Frame', kind.frameName, UIParent)
	holder:SetFrameStrata('HIGH')
	holder:SetClampedToScreen(true)
	BUI.Dragging.MakeDraggable(holder, {
		skipClickThrough = true,
		showHint = true,
		showUnlockedBg = true,
		hintText = kind.hint,
		isLocked = function() return Settings()[kind.key].locked end,
		onRightClick = function()
			Settings()[kind.key].locked = true
			BuffFrames.Refresh()
			BUI.NotifyModuleChange('buffFrames')
		end,
		onPositionChanged = function() Anchor.SaveDrop(holder, Settings()[kind.key]) end,
	})
	return holder
end

local function BuildHeader(kind)
	local container = CreateFrame('AuraContainer', nil, UIParent, 'CustomAuraContainerTemplate')
	container:SetFrameStrata('MEDIUM')
	container:SetSize(1, 1)

	local header = { kind = kind, holder = BuildHolder(kind), container = container, buttons = {} }
	-- blizzard calls this halfway through its own work, an error in there breaks more than us
	function header.Initialize(button)
		xpcall(BuildButton, geterrorhandler(), header, button)
	end
	AddGroup(header, PINS, PINS_ORDER, 0)
	AddGroup(header, REST, REST_ORDER, 0)
	if kind.enchants then
		for _, slot in ipairs(WEAPON_SLOTS) do
			container:AddItemEnchantment(AuraContainerItemEnchantmentSlot[slot], { initializeFrame = header.Initialize, hidePermanent = true })
		end
	end
	-- even when it's off, the debuffs hang off the buff row
	PlaceHeader(header)
	container:SetUnit('player')
	table.insert(headers, header)
end

local function RefreshHeader(header, shown)
	local kind, container, holder = header.kind, header.container, header.holder
	container:SetEnabled(shown)
	container:SetShown(shown)
	holder:SetShown(shown)
	kind.blizzard:SetRolesets(shown and 'alwaysBlocked' or 'buffs')
	if not shown then return end

	local settings = Settings()[kind.key]
	SetGroups(header)
	if kind.enchants then SetEnchants(container, settings) end
	PlaceHeader(header)
	holder:EnableMouse(not settings.locked)
	holder:RefreshDragState()
end

function BuffFrames.Refresh()
	if not headers[1] then return end
	local enabled = BUI.IsModuleEnabled('buffFrames')
	for _, header in ipairs(headers) do RefreshHeader(header, enabled and Settings()[header.kind.key].enabled) end
	RestyleButtons()
end

local function FollowAnchors()
	for _, header in ipairs(headers) do
		if header.holder:IsShown() then Anchor.ApplyPosition(header.holder, Settings()[header.kind.key]) end
	end
end

function BuffFrames.Initialize()
	if not headers[1] and BUI.IsModuleEnabled('buffFrames') then
		for _, kind in ipairs(KINDS) do BuildHeader(kind) end
		Anchor.RegisterCallback('BuffFrames', function() BUI.Events:AfterCombat(FollowAnchors, 'BuffFrames.Anchor') end)
		AuraTools.OnAuraQueriesUnblocked(function()
			if restylePending then RestyleButtons() end
		end)
	end
	BuffFrames.Refresh()
end

BUI.Events:Once('PLAYER_ENTERING_WORLD', 'BuffFrames', BuffFrames.Initialize)
BUI.RegisterModuleControl('buffFrames', BuffFrames.Initialize)
