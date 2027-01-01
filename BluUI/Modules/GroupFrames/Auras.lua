local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local HotSlots = GroupFrames.HotSlots
local AuraRules = BUI.AuraRules
local Engine = BUI.AuraEngine
local Scale = BUI.Pixel.Scale

local UnitIsVisible = UnitIsVisible
local UnitIsConnected = UnitIsConnected
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local UnitCanAssist = UnitCanAssist
local SafeBool = BUI.Tools.SafeBool

local REACHABILITY_EVENTS = { 'UNIT_CONNECTION', 'UNIT_PHASE', 'UNIT_FACTION', 'UNIT_IN_RANGE_UPDATE', 'UNIT_DISTANCE_CHECK_UPDATE' }
local SWEEP_SECONDS = 3
local BLACK = { 0, 0, 0, 1 }

local BASE_FILTER = {
	HELPFUL = 'HELPFUL',
	HARMFUL = 'HARMFUL|INCLUDE_NAME_PLATE_ONLY',
}

-- excludes: whatever that row shows doesn't show here again
local KINDS = {
	buffs = { polarity = 'HELPFUL', rules = { 'mineRaidCombat' }, excludes = 'bigDef' },
	debuffs = { polarity = 'HARMFUL', rules = { 'bossAura', 'priorityDebuff' }, excludes = 'crowdControl' },
	bigDef = { polarity = 'HELPFUL', rules = { 'bigDefensive', 'externalDefensive' }, feedsExclusions = true },
	crowdControl = { polarity = 'HARMFUL', rules = { 'crowdControl' }, feedsExclusions = true },
}

-- filters that can't let a raid buff or a built-in debuff through anyway
local NEVER_RAID_BUFFS = { '|BIG_DEFENSIVE|', '|EXTERNAL_DEFENSIVE|', '|RAID_IN_COMBAT|' }
local NEVER_BUILT_IN = { '|CROWD_CONTROL|', '|RAID|', '|RAID_PLAYER_DISPELLABLE|', '|DISPELLABLE|' }

function GroupFrames.ContainerRules(auraSettings, kind)
	local rules = AuraRules.EnsureRules(auraSettings, 'rules', KINDS[kind].polarity, KINDS[kind].rules)
	if KINDS[kind].feedsExclusions then AuraRules.DropSortRules(rules) end
	return rules
end

local function HasAnyToken(filter, tokens)
	if not filter then return false end
	filter = filter .. '|'
	for _, token in ipairs(tokens) do
		if filter:find(token, 1, true) then return true end
	end
	return false
end

local function RulesReachPast(rules, tokens)
	for _, id in ipairs(rules) do
		local rule = AuraRules.BY_ID[id]
		local hidden = rules.hidden and rules.hidden[id]
		if rule and not hidden and not HasAnyToken(rule.engineFilter, tokens) then return true end
	end
	return false
end

local function Pins(kind)
	local db = GroupFrames.GetDB()
	if kind ~= 'buffs' or next(db.buffPins) == nil then return nil, '' end
	return db.buffPins, (db.buffPinsOnly and 'only:' or 'pin:') .. Engine.SortedKeys(db.buffPins)
end

local function ExcludedSpells(polarity, blacklist, pins, raidBuffs, skipBuiltIn)
	local builtIn = skipBuiltIn and BUI.AuraBlacklist.Curated(polarity) or {}
	local excluded = {}
	for spellID in pairs(blacklist) do
		-- one the game won't hide on a friend does nothing in the list, and any list makes it read every aura again when a fight starts or ends
		if not builtIn[spellID] and BUI.AuraBlacklist.HidesOnFriendly(spellID, polarity) then excluded[spellID] = true end
	end
	if raidBuffs then
		for spellID in pairs(GroupFrames.AuraRegistry.flatRaidBuffs) do excluded[spellID] = true end
	end
	for spellID in pairs(pins or {}) do excluded[spellID] = true end
	return excluded
end

local candidateCache = {}

-- 40 frames ask for the same lists, so they get built once and shared
local function Candidates(kind, settings, rules)
	local polarity = KINDS[kind].polarity
	local blacklist = BUI.AuraBlacklist.GroupSet(polarity)
	local pins, pinKey = Pins(kind)
	local hots, hotKey
	if kind == 'buffs' then hots, hotKey = HotSlots.ExcludedSpells(settings) end
	local raidBuffs = polarity == 'HELPFUL' and RulesReachPast(rules, NEVER_RAID_BUFFS)
	local skipBuiltIn = polarity == 'HARMFUL' and not RulesReachPast(rules, NEVER_BUILT_IN)

	local cacheKey = kind .. (hotKey or '')
	local cached = candidateCache[cacheKey]
	if cached and cached.blacklist == blacklist and cached.pinKey == pinKey and cached.raidBuffs == raidBuffs and cached.skipBuiltIn == skipBuiltIn then
		return cached.lists, cached.fingerprint
	end

	cached = { blacklist = blacklist, pinKey = pinKey, raidBuffs = raidBuffs, skipBuiltIn = skipBuiltIn, fingerprint = '' }
	candidateCache[cacheKey] = cached
	if pins and GroupFrames.GetDB().buffPinsOnly then
		cached.lists = { includeSpellIDs = pins }
		cached.fingerprint = pinKey
		return cached.lists, cached.fingerprint
	end

	local excluded = ExcludedSpells(polarity, blacklist, pins, raidBuffs, skipBuiltIn)
	local anyExcluded = next(excluded) ~= nil
	if anyExcluded or hots then
		cached.lists = { pinSpellIDs = pins, excludeSpellIDs = anyExcluded and excluded or nil, ownExcludeSpellIDs = hots }
		cached.fingerprint = pinKey .. 'bl:' .. Engine.SortedKeys(excluded) .. (hots and 'own:' .. hotKey or '')
	end
	return cached.lists, cached.fingerprint
end

local function ExcludeRules(settings, kind)
	local source = KINDS[kind].excludes
	if source and settings[source].enabled then return GroupFrames.ContainerRules(settings[source], source) end
end

-- a hunter's mark never lands on your own group
local function OnMembers(examples)
	return tFilter(examples, function(example) return example.member end, true)
end

function GroupFrames.Examples(settings, kind)
	local rules = GroupFrames.ContainerRules(settings[kind], kind)
	return OnMembers(AuraRules.Examples(KINDS[kind].polarity, rules, ExcludeRules(settings, kind)))
end

-- what none of the rows show
function GroupFrames.HiddenExamples(settings, polarity)
	local shown = {}
	for kind, row in pairs(KINDS) do
		if row.polarity == polarity and settings[kind].enabled then
			for _, example in ipairs(GroupFrames.Examples(settings, kind)) do shown[example] = true end
		end
	end
	return tFilter(OnMembers(AuraRules.EXAMPLES[polarity]), function(example) return not shown[example] end, true)
end

local function ContainerStyle(settings, kind)
	local auras = settings[kind]
	local growX, growY = GroupFrames.ResolveGrowth(auras.anchorPoint, auras.growDirection)
	return {
		size = auras.size,
		gap = auras.spacing,
		rowGap = auras.rowSpacing,
		perRow = math.max(1, auras.perRow),
		max = auras.max,
		maxDuration = auras.maxDuration,
		growX = growX,
		growY = growY,
		sortMethod = Engine.ResolveSortMethod(auras.sortMethod),
		baseColor = BLACK,
		showDispelType = KINDS[kind].polarity == 'HARMFUL',
		showStack = true,
		stackSize = auras.stackSize,
		stackPos = auras.stackPos,
		stackOffsetX = auras.stackOffsetX,
		stackOffsetY = auras.stackOffsetY,
		showCd = auras.showTimer,
		cdSize = auras.cdSize,
		cdPos = auras.cdPos,
		cdOffsetX = auras.cdOffsetX,
		cdOffsetY = auras.cdOffsetY,
		decimals = auras.showCooldownDecimals and auras.cooldownDecimalThreshold or 0,
		reverseSwipe = true,
		showTooltips = settings.showAuraTooltips,
		font = STANDARD_TEXT_FONT,
		fontFlags = 'OUTLINE',
	}
end

function GroupFrames.AuraRowsHeight(auras, rows)
	return rows * Scale(auras.size) + (rows - 1) * Scale(auras.rowSpacing) + Scale(auras.spacing) * 2
end

-- how far up its own height an anchor point is, the ones on a side are halfway
local HEIGHT_AT = { TOP = 1, BOTTOM = 0 }

-- the game makes a row only as big as what's in it. so it hangs by the edge its first row is on, where that edge is with every row there.
-- the first ones are in their own spot then, and stay there when a second row comes
function GroupFrames.HangAuras(row, frame, auras)
	local point = auras.anchorPoint
	local side = point:match('LEFT') or point:match('RIGHT') or ''
	local at = HEIGHT_AT[point:match('TOP') or point:match('BOTTOM')] or 0.5
	local _, growY = GroupFrames.ResolveGrowth(point, auras.growDirection)
	local height = GroupFrames.AuraRowsHeight(auras, math.ceil(auras.max / math.max(1, auras.perRow)))
	local edge, lift = 'TOP', (1 - at) * height
	if growY == 'UP' then edge, lift = 'BOTTOM', -at * height end
	row:ClearAllPoints()
	row:SetPoint(edge .. side, frame, auras.relativePoint, Scale(auras.offsetX), Scale(auras.offsetY) + lift)
end

local function CreateContainer(frame, kind)
	local container = Engine.NewContainer(frame, KINDS[kind].polarity == 'HARMFUL', GroupFrames.Layers.auras)
	container._buiScope = 'group'
	frame.auras[kind] = container
	return container
end

local function ApplyKind(frame, settings, kind)
	local auras = settings[kind]
	local container = frame.auras[kind]
	if not auras.enabled then
		if not container then return end
		container:Hide()
		Engine.BindUnit(container, nil)
		return
	end

	container = container or CreateContainer(frame, kind)
	local rules = GroupFrames.ContainerRules(auras, kind)
	local lists, fingerprint = Candidates(kind, settings, rules)
	Engine.Configure(container, ContainerStyle(settings, kind), rules, BASE_FILTER[KINDS[kind].polarity], lists, fingerprint, ExcludeRules(settings, kind))

	GroupFrames.HangAuras(container, frame, auras)
	container:Show()
	Engine.BindUnit(container, frame.unit)
end

local function ApplyAuras(frame)
	local settings = GroupFrames.SettingsForFrame(frame)
	for _, kind in ipairs(GroupFrames.AURA_KINDS) do ApplyKind(frame, settings, kind) end
	HotSlots.Apply(frame, settings)
	GroupFrames.ConfigureDispelHighlight(frame)
end

function GroupFrames.SyncLifeState(frame, dead, offline)
	local ghost = dead and frame.unit and SafeBool(UnitIsGhost(frame.unit)) or false
	if frame.wasDead == dead and frame.wasOffline == offline and frame.wasGhost == ghost then return end
	frame.wasDead, frame.wasOffline, frame.wasGhost = dead, offline, ghost
	if frame.StatusText.UpdateTag then frame.StatusText:UpdateTag() end
end

local lifeDirty = {}

local FlushLifeDirty = BUI.Dispatcher.New(function()
	for frame in pairs(lifeDirty) do
		lifeDirty[frame] = nil
		local unit = frame.unit
		if unit then GroupFrames.SyncLifeState(frame, UnitIsDeadOrGhost(unit), not UnitIsConnected(unit)) end
	end
end)

function GroupFrames.MarkLifeDirty(frame)
	lifeDirty[frame] = true
	FlushLifeDirty()
end

function GroupFrames.RewireAuras(frame, unit)
	if not frame.aurasBuilt then return end
	for _, container in pairs(frame.auras) do Engine.BindUnit(container, unit) end
	Engine.BindUnit(frame.dispelContainer, unit)
	HotSlots.Bind(frame, unit)
	GroupFrames.MarkLifeDirty(frame)
end

local function RewireChild(child)
	GroupFrames.RewireAuras(child, child.unit)
end

function GroupFrames.RebindAllAuras()
	GroupFrames.EachChild(RewireChild)
end

function GroupFrames.RefreshDispelBorder(frame)
	if frame.aurasBuilt then GroupFrames.ConfigureDispelHighlight(frame) end
end

local function IsReachable(unit)
	return SafeBool(UnitIsConnected(unit)) and SafeBool(UnitIsVisible(unit)) and SafeBool(UnitCanAssist('player', unit)) or false
end

-- people in another phase keep their old auras forever, so theirs get hidden
function GroupFrames.ReflowAuraVisibility(frame)
	if not frame.unit or UnitIsCharmed('player') then return end
	local visible = IsReachable(frame.unit)
	if frame.aurasVisible == visible then return end
	frame.aurasVisible = visible

	local settings = GroupFrames.SettingsForFrame(frame)
	for kind, container in pairs(frame.auras) do container:SetShown(visible and settings[kind].enabled) end
	HotSlots.SetVisible(frame, visible)
	if frame.dispelContainer and not frame.dispelPreviewing then
		frame.dispelContainer:SetShown(visible and GroupFrames.DispelHighlightWanted(settings))
	end
end

local function Reflow(frame)
	frame.aurasVisible = nil
	GroupFrames.ReflowAuraVisibility(frame)
end

function GroupFrames.FinishChildAuraSetup(child)
	if child.aurasBuilt or not child:GetAttribute('unit') or InCombatLockdown() then return end
	ApplyAuras(child)
	child.aurasBuilt = true
	child.auraUnit = child.unit or child:GetAttribute('unit')
	GroupFrames.RewireAuras(child, child.unit)

	for _, event in ipairs(REACHABILITY_EVENTS) do child:RegisterEvent(event, GroupFrames.ReflowAuraVisibility) end
	child:HookScript('OnShow', GroupFrames.ReflowAuraVisibility)
	Reflow(child)
end

function GroupFrames.RebindAuraUnit(frame, unit)
	if not frame.aurasBuilt then
		GroupFrames.FinishChildAuraSetup(frame)
		return
	end
	if unit == frame.auraUnit then return end
	frame.auraUnit = unit
	GroupFrames.RewireAuras(frame, unit)
end

local function RefreshChild(child)
	if not child.aurasBuilt then return end
	ApplyAuras(child)
	Reflow(child)
end

function GroupFrames.RefreshAuras(section)
	if section ~= 'raid' then GroupFrames.EachPartyChild(RefreshChild) end
	if section ~= 'party' then GroupFrames.EachRaidChild(RefreshChild) end
	GroupFrames.ReapplyAuraPreviewsLater()
end

local sweepTicker

local function SweepChild(child)
	if child:IsVisible() then GroupFrames.ReflowAuraVisibility(child) end
end

-- walking far enough away fires nothing at all
function GroupFrames.SyncReachabilitySweep()
	local wanted = GroupFrames.IsActive() and GroupFrames.GetDB().enabled and IsInGroup()
	if wanted and not sweepTicker then
		sweepTicker = C_Timer.NewTicker(SWEEP_SECONDS, function() GroupFrames.EachChild(SweepChild) end)
	elseif not wanted and sweepTicker then
		sweepTicker:Cancel()
		sweepTicker = nil
	end
end
