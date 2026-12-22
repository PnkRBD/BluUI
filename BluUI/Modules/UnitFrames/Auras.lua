local _, BUI = ...

local UnitFrames = BUI.UnitFrames
local Pixel = BUI.Pixel
local AuraRules = BUI.AuraRules
local Engine = BUI.AuraEngine

local DEBUFF_FILTER = 'HARMFUL|INCLUDE_NAME_PLATE_ONLY'
local BUFF_FILTER = 'HELPFUL'
local DEBUFF_BORDER = { 0.8, 0, 0, 1 }
local BUFF_BORDER = { 0, 0, 0, 1 }
local NO_RULES = {}
local CONTAINER_KEYS = { 'DebuffContainer', 'BuffContainer', 'DispelContainer' }

local AURA_FLOWS = {
	debuffsOnBuffs = { debuffsFollow = true, stacked = true },
	buffsOnDebuffs = { debuffsFollow = false, stacked = true },
	debuffsAfterBuffs = { debuffsFollow = true, stacked = false },
	buffsAfterDebuffs = { debuffsFollow = false, stacked = false },
}

local frames = {}

function UnitFrames.GetAuraRules(unitType, isDebuff)
	local unitSettings, defaults = UnitFrames.GetUnitSettings(unitType), AuraRules.UNIT_DEFAULTS[unitType]
	if isDebuff then return AuraRules.EnsureRules(unitSettings, 'debuffRules', 'HARMFUL', defaults.debuff) end
	return AuraRules.EnsureRules(unitSettings, 'buffRules', 'HELPFUL', defaults.buff)
end

-- player and boss frames have no buff defaults, that's what the fallbacks are for
function UnitFrames.ResolveAuraStyle(unitSettings, isDebuff)
	local kind = isDebuff and 'debuff' or 'buff'
	local function Own(name, fallback)
		local value = unitSettings[kind .. name]
		if value == nil then return fallback end
		return value
	end

	local max = unitSettings[isDebuff and 'maxDebuffs' or 'maxBuffs'] or 8
	return {
		shown = unitSettings[isDebuff and 'showDebuffs' or 'showBuffs'],
		size = Own('IconSize', unitSettings.auraIconSize),
		gap = Own('Spacing', unitSettings.auraSpacing),
		perRow = Own('sPerRow', max),
		max = max,
		growX = Own('GrowthX', 'RIGHT'),
		growY = Own('GrowthY', 'DOWN'),
		anchorTo = Own('AnchorPoint', 'BOTTOMLEFT'),
		offsetX = Own('OffsetX', 0),
		offsetY = Own('OffsetY', 0),
		padding = 0,
		baseColor = isDebuff and DEBUFF_BORDER or BUFF_BORDER,
		showDispelType = isDebuff and unitSettings.showDebuffType ~= false,
		sortMethod = Engine.ResolveSortMethod(Own('SortMethod', 'default')),
		maxDuration = Own('MaxDuration', 0),
		showStack = Own('ShowStack', unitSettings.auraShowStack),
		stackSize = Own('StackSize', unitSettings.auraStackSize),
		stackPos = Own('StackPos', 'BOTTOMRIGHT'),
		stackOffsetX = Own('StackOffsetX', 0),
		stackOffsetY = Own('StackOffsetY', 0),
		showCd = Own('ShowCd', unitSettings.auraShowCd),
		cdSize = Own('CdSize', unitSettings.auraCdSize),
		cdPos = Own('CdPos', 'CENTER'),
		cdOffsetX = Own('CdOffsetX', 0),
		cdOffsetY = Own('CdOffsetY', 0),
		decimals = Own('ShowDecimals', false) and Own('DecimalThreshold', 5) or 0,
		reverseSwipe = unitSettings.auraReverseSwipe,
		showTooltips = UnitFrames.GetSettings().showTooltips,
		font = UnitFrames.GetFont(),
	}
end

-- who follows who, nil when they sit apart or one of them is hidden
function UnitFrames.ResolveAuraFlow(unitSettings, debuffStyle, buffStyle)
	local flow = AURA_FLOWS[unitSettings.auraFlow]
	if not flow or not debuffStyle.shown or not buffStyle.shown then return end
	local follower, leader = buffStyle, debuffStyle
	if flow.debuffsFollow then follower, leader = debuffStyle, buffStyle end
	if flow.stacked then follower.growX, follower.growY = leader.growX, leader.growY end
	return follower, leader, flow.stacked
end

function UnitFrames.StackAuras(follower, leader, followerFrame, leaderFrame)
	local growsUp = leader.growY == 'UP'
	local edge = (growsUp and 'TOP' or 'BOTTOM') .. (leader.growX == 'RIGHT' and 'LEFT' or 'RIGHT')
	followerFrame:ClearAllPoints()
	followerFrame:SetPoint(Engine.GrowthToAnchor(follower.growX, follower.growY), leaderFrame, edge, 0, Pixel.Scale(growsUp and leader.gap or -leader.gap))
end

local candidateCache = {}

function UnitFrames.InvalidateFilterCache()
	wipe(candidateCache)
end

-- the fingerprint tells the engine when the lists really changed
local function BuildCandidates(isDebuff)
	local filters = BUI.GetDB().auraFilters
	local kind = isDebuff and 'debuff' or 'buff'
	local pinned = filters[kind .. 'Whitelist']
	local hasPins = next(pinned) ~= nil
	local mineOnly = hasPins and not filters[kind .. 'PinsAnyone'] or nil

	local candidates
	local fingerprint = {}
	if hasPins and filters[kind .. 'WhitelistOnly'] then
		candidates = { includeSpellIDs = pinned, pinMineOnly = mineOnly }
		fingerprint[1] = 'wl:' .. Engine.SortedKeys(pinned)
	else
		local exclude = {}
		local function Exclude(spells, name)
			if not spells or not next(spells) then return end
			for spellID in pairs(spells) do exclude[spellID] = true end
			fingerprint[#fingerprint + 1] = name .. ':' .. Engine.SortedKeys(spells)
		end
		Exclude(pinned, 'pin')
		Exclude(BUI.AuraBlacklist.UnitSet(isDebuff and 'HARMFUL' or 'HELPFUL'), 'bl')
		if isDebuff and filters.hidePetDebuffs then Exclude(BUI.PetDebuffs[select(2, UnitClass('player'))], 'pet') end
		if next(exclude) then candidates = { pinSpellIDs = hasPins and pinned or nil, excludeSpellIDs = exclude, pinMineOnly = mineOnly } end
	end
	if mineOnly then fingerprint[#fingerprint + 1] = 'mine' end
	return { candidates = candidates, fingerprint = table.concat(fingerprint, '+') }
end

local function AuraSet(unitType, style, isDebuff)
	local cached = candidateCache[isDebuff] or BuildCandidates(isDebuff)
	candidateCache[isDebuff] = cached
	return { style, UnitFrames.GetAuraRules(unitType, isDebuff), isDebuff and DEBUFF_FILTER or BUFF_FILTER, cached.candidates, cached.fingerprint }
end

local function BindAll(frame, Bind)
	if not frame.unit then return end
	for _, key in ipairs(CONTAINER_KEYS) do
		local container = frame[key]
		if container and (container._buiUnit or container:IsShown()) then Bind(container, frame.unit) end
	end
end

function UnitFrames.RebindAuras(frame)
	BindAll(frame, Engine.RebindUnit)
end

local function CreateContainer(frame, isDebuff)
	local container = Engine.NewContainer(frame, isDebuff)
	container._buiScope = 'unit'
	return container
end

function UnitFrames.CreateAuraElements(frame)
	frame.DebuffContainer = CreateContainer(frame, true)
	frame.BuffContainer = CreateContainer(frame, false)
	frames[#frames + 1] = frame
end

-- target of target gets no events of its own
BUI.oUF:RegisterInitCallback(function(frame)
	if frame.unitType == 'targettarget' then frame:HookScript('OnShow', UnitFrames.RebindAuras) end
end)

local function PlaceContainer(frame, container, style)
	container:ClearAllPoints()
	container:SetPoint(Engine.GrowthToAnchor(style.growX, style.growY), frame, style.anchorTo, Pixel.Scale(style.offsetX), Pixel.Scale(style.offsetY))
end

local function ApplyContainer(frame, container, style)
	container:SetShown(style.shown)
	if not style.shown then Engine.BindUnit(container, nil) end
	Engine.ConfigureSets(container, { AuraSet(frame.unitType, style, container._buiIsDebuff) })
	PlaceContainer(frame, container, style)
end

-- one row for both, the leader's container carries everything
local function ApplySharedRow(frame, host, idle, leader, follower)
	local isDebuff = host._buiIsDebuff
	host:Show()
	Engine.ConfigureSets(host, { AuraSet(frame.unitType, leader, isDebuff), AuraSet(frame.unitType, follower, not isDebuff) })
	PlaceContainer(frame, host, leader)
	idle:Hide()
	Engine.BindUnit(idle, nil)
	Engine.Configure(idle, follower, NO_RULES, isDebuff and BUFF_FILTER or DEBUFF_FILTER)
end

function UnitFrames.RefreshAuraLayout(frame)
	local unitSettings = UnitFrames.GetUnitSettings(frame.unitType)
	local debuffs, buffs = frame.DebuffContainer, frame.BuffContainer
	local debuffStyle = UnitFrames.ResolveAuraStyle(unitSettings, true)
	local buffStyle = UnitFrames.ResolveAuraStyle(unitSettings, false)
	local follower, leader, stacked = UnitFrames.ResolveAuraFlow(unitSettings, debuffStyle, buffStyle)
	local host, rest = debuffs, buffs
	if leader == buffStyle then host, rest = buffs, debuffs end
	debuffs._buiOnHatch, buffs._buiOnHatch = nil, nil

	if follower and not stacked then
		ApplySharedRow(frame, host, rest, leader, follower)
	else
		ApplyContainer(frame, debuffs, debuffStyle)
		ApplyContainer(frame, buffs, buffStyle)
	end
	if stacked then
		-- can't hang off a container that has no icons built yet
		local function Stack()
			if next(rest._buiGroups) then UnitFrames.StackAuras(follower, leader, rest, host) end
		end
		rest._buiOnHatch = Stack
		Stack()
	end
	BindAll(frame, Engine.BindUnit)
end

-- target of target again, so we poll it
function UnitFrames.RefreshEventlessAuras(frame)
	for _, key in ipairs(CONTAINER_KEYS) do
		local container = frame[key]
		if container and container:IsVisible() and not Engine.BindUnit(container, frame.unit) then container:UpdateAllAuras() end
	end
end

local function RebindOn(Bind, ...)
	local units = {}
	for _, unitType in ipairs({ ... }) do units[unitType] = true end
	return function()
		for _, frame in ipairs(frames) do
			if units[frame.unitType] and frame:IsEnabled() and frame.unit and UnitExists(frame.unit) then BindAll(frame, Bind) end
		end
	end
end

BUI.Events:Register('PLAYER_TARGET_CHANGED', 'UFAuras.Target', RebindOn(Engine.RebindUnit, 'target', 'targettarget'))
BUI.Events:Register('PLAYER_FOCUS_CHANGED', 'UFAuras.Focus', RebindOn(Engine.RebindUnit, 'focus'))
BUI.Events:RegisterUnit('UNIT_TARGET', 'target', 'UFAuras.TargetOfTarget', RebindOn(Engine.RebindUnit, 'targettarget'))
BUI.Events:RegisterUnit('UNIT_FACTION', { 'target', 'focus' }, 'UFAuras.Reaction', RebindOn(Engine.BindUnit, 'target', 'focus'))
