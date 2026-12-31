local _, BUI = ...

local PROFILE_MIGRATION_VERSION = 53

local SECTIONS = { 'party', 'raid' }
local UNITS = { 'player', 'target', 'targettarget', 'focus', 'focustarget', 'pet', 'boss', 'arena', 'party' }
local CDM_VIEWERS = { 'essential', 'utility', 'buffs' }
local SPECIAL_ACTION_BARS = { 'petBar', 'stanceBar', 'vehicleBar', 'microBar', 'bagBar', 'extraBar' }
local TEXT_FORMATS = { 'nameFormat', 'healthFormat', 'powerFormat', 'statusFormat', 'levelFormat' }
local HEALING_RULE = 'mineRaidCombat'

local function Child(parent, key)
	local child = parent and parent[key]
	if type(child) == 'table' then return child end
end

local function Claim(parent, key)
	local child = Child(parent, key) or {}
	parent[key] = child
	return child
end

local function Children(parent, keys)
	local found = {}
	for _, key in ipairs(keys) do found[#found + 1] = Child(parent, key) end
	return found
end

local function EachTable(parent)
	local found = {}
	for key, value in pairs(parent or {}) do
		if type(value) == 'table' then found[key] = value end
	end
	return pairs(found)
end

local function Clear(settings, keys)
	if not settings then return end
	for _, key in ipairs(keys) do settings[key] = nil end
end

local function FillMissing(settings, defaults)
	for key, value in pairs(defaults) do
		if settings[key] == nil then
			settings[key] = type(value) == 'table' and CopyTable(value) or value
		end
	end
end

local function ReplaceList(list, values)
	for index = #list, 1, -1 do list[index] = nil end
	for index, value in ipairs(values) do list[index] = value end
end

local function ActionBarSettings(profile)
	local actionBars = profile.actionBars
	local found = Children(actionBars, SPECIAL_ACTION_BARS)
	for _, bar in EachTable(Child(actionBars, 'bars')) do found[#found + 1] = bar end
	return found
end

local function PowerSets(profile)
	local found = { profile }
	for _, variant in EachTable(profile.powerVariants) do found[#found + 1] = variant end
	return found
end

-- Step runs once per profile, EveryStep runs every version bump
local steps = {}

local function Step(flag, run)
	steps[#steps + 1] = { flag = flag, run = run }
end

local function EveryStep(run)
	steps[#steps + 1] = { run = run }
end

local BUTTON_BAR_PLACES = {
	LEFT = { corner = 'TOPLEFT', grow = 'DOWN' },
	RIGHT = { corner = 'TOPRIGHT', grow = 'DOWN' },
	TOP = { corner = 'TOPLEFT', grow = 'RIGHT' },
	BOTTOM = { corner = 'BOTTOMLEFT', grow = 'RIGHT' },
}
local OLD_MINIMAP_KEYS = {
	'minimapDockOrder', 'minimapIconFree', 'minimapShape', 'minimapIconSize', 'minimapIconPos', 'minimapIconScale',
	'minimapIconBar', 'minimapTextDifficulty', 'minimapTextDifficultyAlign',
	'buttonBar', 'addonButtons', 'drawerSide', 'drawerX', 'drawerY', 'drawerEnabled',
}

local function BarFromButtonBar(buttonBar, hidden)
	local place = BUTTON_BAR_PLACES[buttonBar.side] or BUTTON_BAR_PLACES.BOTTOM
	local items = {}
	for _, name in ipairs(buttonBar.order or {}) do
		if not hidden[name] then items[#items + 1] = name end
	end

	local perLine = buttonBar.perLine or 0
	if perLine == 0 then perLine = BUI.MinimapIconBars.MAX_PER_LINE end

	return BUI.MinimapIconBars.FillLook({
		name = 'Addon buttons',
		corner = place.corner,
		grow = place.grow,
		outside = true,
		offsetX = 0,
		offsetY = 0,
		items = items,
		size = buttonBar.size or 22,
		spacing = math.max(0, buttonBar.spacing or 1),
		perLine = perLine,
		tileColor = buttonBar.background and CopyTable(buttonBar.background),
	})
end

local function FoldButtonBar(interface, iconBars)
	local buttonBar = interface.buttonBar
	if not buttonBar then return end

	for name in pairs(buttonBar.excluded or {}) do iconBars.hidden[name] = true end

	local bars = BUI.MinimapIconBars.Seed(iconBars)
	local wasShown = interface.addonButtons == 'BAR' or buttonBar.enabled
	if wasShown and #bars < BUI.MinimapIconBars.MAX then
		bars[#bars + 1] = BarFromButtonBar(buttonBar, iconBars.hidden)
	end
end

-- old addon button bar, now a normal icon bar
EveryStep(function(profile, general)
	general._addonButtonsMode = nil
	local interface = profile.interface
	if not interface then return end

	local iconBars = Claim(interface, 'iconBars')
	Claim(iconBars, 'hidden')
	for _, bar in ipairs(Claim(iconBars, 'bars')) do
		bar.size = bar.size or iconBars.size
		bar.spacing = bar.spacing or iconBars.spacing
		BUI.MinimapIconBars.FillLook(bar)
	end
	Clear(iconBars, { 'size', 'spacing' })

	FoldButtonBar(interface, iconBars)
	Clear(interface, OLD_MINIMAP_KEYS)
end)

Step('_partyGrowDirection', function(profile)
	local party = Child(profile.groupFrames, 'party')
	if not party then return end
	if party.growDirection == nil and party.vertical == false then party.growDirection = 'RIGHT' end
	party.vertical = nil
end)

local function PutHealingBuffsFirst(settings, key, stockRule)
	local rules = settings[key]
	if not rules or #rules == 0 or (#rules == 1 and rules[1] == stockRule) then
		settings[key] = { HEALING_RULE }
	elseif not tContains(rules, HEALING_RULE) then
		table.insert(rules, 1, HEALING_RULE)
	end
end

Step('_healingBuffsDefault', function(profile)
	local player = Claim(Claim(profile, 'unitFrames'), 'player')
	local raidBuffs = Claim(Claim(Claim(profile, 'groupFrames'), 'raid'), 'buffs')
	PutHealingBuffsFirst(player, 'buffRules', 'allHelpful')
	PutHealingBuffsFirst(raidBuffs, 'rules', 'raidRelevant')
end)

-- no module switch anymore, so turn every bar off
Step('_customBarsInCDM', function(profile)
	local modules = profile.modules
	if not modules then return end

	if modules.customBars == false or modules.tracking == false then
		for _, bars in ipairs(Children(profile, { 'customBars', 'trackingBars' })) do
			for _, bar in ipairs(bars) do bar.enabled = false end
		end
	end
	Clear(modules, { 'customBars', 'tracking' })
end)

Step('_fadeTimeOnly', function(profile)
	local faded = ActionBarSettings(profile)
	faded[#faded + 1] = profile.markers
	for _, settings in ipairs(faded) do
		if settings.fadeAnimated == false then settings.fadeDuration = 0 end
		settings.fadeAnimated = nil
	end
end)

local function SharesBlacklist(value, sharedByDefault)
	if value == nil then return sharedByDefault end
	return value
end

local function HiddenAuras(profile, key, sharedByDefault)
	local filters = profile.auraFilters or {}
	local hidden = {}
	if SharesBlacklist(filters.shareBlacklists, sharedByDefault) then
		local overrides = Child(Child(profile.groupFrames, 'blacklistOverrides'), key)
		for spellID, mode in pairs(overrides or {}) do
			if mode == 'hide' then hidden[spellID] = true end
		end
	else
		for spellID, active in pairs(filters[key .. 'Blacklist'] or {}) do
			if active then hidden[spellID] = true end
		end
	end
	return hidden
end

-- used to share one hidden list, now it gets its own
Step('_buffFramesOwnBlacklist', function(profile, general)
	local sharedByDefault = general._oneBlacklist == true
	local buffFrames = profile.buffFrames
	if SharesBlacklist(buffFrames and buffFrames.shareBlacklist, sharedByDefault) then
		for _, key in ipairs({ 'buff', 'debuff' }) do
			local hidden = HiddenAuras(profile, key, sharedByDefault)
			if next(hidden) then
				local list = Claim(Claim(Claim(profile, 'buffFrames'), 'blacklist'), key)
				for spellID in pairs(hidden) do list[spellID] = true end
			end
		end
	end
	Clear(profile.buffFrames, { 'shareBlacklist' })
end)

local function MergeIntoOverrides(overrides, polarity, list)
	local curated = BUI.AuraBlacklist.Curated(polarity)
	for spellID in pairs(list) do
		if curated[spellID] then
			overrides[spellID] = nil
		else
			overrides[spellID] = 'hide'
		end
	end
end

Step('_oneBlacklist', function(profile)
	if not profile.groupFrames then return end

	local overrides = Claim(profile.groupFrames, 'blacklistOverrides')
	local filters = profile.auraFilters
	if filters then
		if filters.buffBlacklist then MergeIntoOverrides(Claim(overrides, 'buff'), 'HELPFUL', filters.buffBlacklist) end
		if filters.debuffBlacklist then MergeIntoOverrides(Claim(overrides, 'debuff'), 'HARMFUL', filters.debuffBlacklist) end
		filters.shareBlacklists = true
	end
	BUI.AuraBlacklist.Invalidate()
end)

local OLD_TARGET_BUFF_RULES = { { 'mineHelpful' }, { 'bossBuff', 'important', 'stealable', 'mineHelpful' } }
local OLD_TARGET_DEBUFF_RULES = { { 'mineHarmful' }, { 'mineHarmful', 'bossAura', 'dispellable' } }
local BUFF_MODE_RULES = { all = 'allHelpful', mine = 'mineHelpful', mineAll = 'mineHelpful', raid = 'raidRelevant' }
local DEBUFF_MODE_RULES = {
	all = 'allHarmful', mine = 'mineHarmful', dispellable = 'dispellable',
	allDispellable = 'anyDispellable', blizzardRaid = 'allHarmful',
}
local RETIRED_AURA_KEYS = {
	'buffShowMode', 'debuffShowMode', 'debuffFilter', 'onlyPlayerDebuffs', 'debuffOnlyMine', 'debuffImportant',
	'onlyDispellableDebuffs', 'onlyPlayerBuffs', 'buffImportant',
	'playerBuffRulesNarrowed', 'targetAuraRulesFixed', 'targetBuffRulesWidened', 'targetKeyDebuffs',
}

local function SameRules(rules, expected)
	if not rules or #rules ~= #expected then return false end
	for index, rule in ipairs(expected) do
		if rules[index] ~= rule then return false end
	end
	return true
end

local function ReplaceOldRules(rules, oldLists, replacement)
	for _, old in ipairs(oldLists) do
		if SameRules(rules, old) then
			ReplaceList(rules, replacement)
			return
		end
	end
end

Step('_auraRuleListsSettled', function(profile)
	local unitFrames = profile.unitFrames
	for _, unit in EachTable(unitFrames) do
		local buffRule = BUFF_MODE_RULES[unit.buffShowMode]
		local debuffRule = DEBUFF_MODE_RULES[unit.debuffShowMode]
		if buffRule and not unit.buffRules then unit.buffRules = { buffRule } end
		if debuffRule and not unit.debuffRules then unit.debuffRules = { debuffRule } end
	end

	local player = Child(unitFrames, 'player')
	if player and not player.playerBuffRulesNarrowed and SameRules(player.buffRules, { 'mineHelpful' }) then
		player.buffRules[1] = HEALING_RULE
	end

	local target = Child(unitFrames, 'target')
	if target then
		local defaults = BUI.AuraRules.UNIT_DEFAULTS.target
		if not target.targetAuraRulesFixed then ReplaceOldRules(target.buffRules, OLD_TARGET_BUFF_RULES, defaults.buff) end
		if not target.targetKeyDebuffs then ReplaceOldRules(target.debuffRules, OLD_TARGET_DEBUFF_RULES, defaults.debuff) end
	end

	for _, unit in EachTable(unitFrames) do Clear(unit, RETIRED_AURA_KEYS) end
end)

local MERGED_RULES = { bossDebuff = 'bossAura', roleDebuff = 'bossAura' }

local function MergeRetiredRules(rules)
	if not rules or not (tContains(rules, 'bossDebuff') or tContains(rules, 'roleDebuff')) then return end

	local wasHidden = rules.hidden or {}
	local kept, seen, hidden = {}, {}, {}
	for _, rule in ipairs(rules) do
		local merged = MERGED_RULES[rule] or rule
		if not seen[merged] then
			seen[merged] = true
			kept[#kept + 1] = merged
			if wasHidden[rule] then hidden[merged] = true end
		end
	end
	ReplaceList(rules, kept)
	rules.hidden = next(hidden) and hidden
end

Step('_bossRoleRulesMerged', function(profile)
	for _, unit in EachTable(profile.unitFrames) do
		MergeRetiredRules(unit.buffRules)
		MergeRetiredRules(unit.debuffRules)
	end
	for _, section in EachTable(profile.groupFrames) do
		for _, group in EachTable(section) do MergeRetiredRules(group.rules) end
	end
end)

local LEGACY_SKIN_IDS = { 'miscpanels', 'shop', 'micromenu', 'combatalerts', 'lossofcontrol' }

Step('_legacySkinIdsDropped', function(profile)
	local skinning = profile.skinning
	if not skinning then return end

	for id, skin in pairs(BUI.Skinning.GetSkinRegistry()) do
		if tContains(LEGACY_SKIN_IDS, skin.legacy) and skinning[id] == nil and skinning[skin.legacy] == false then
			skinning[id] = false
		end
	end
	Clear(skinning, LEGACY_SKIN_IDS)
end)

local CONSUMABLES_BAR_KEYS = {
	'locked', 'iconSize', 'spacing', 'zoom', 'borderSize', 'borderColor',
	'growDirection', 'growVertical', 'maxPerRow',
	'showTrinkets', 'showStackText', 'showCooldownText',
	'stackTextSize', 'stackTextPosition', 'stackTextOffsetX', 'stackTextOffsetY',
	'cooldownTextSize', 'cooldownTextPosition', 'cooldownTextOffsetX', 'cooldownTextOffsetY',
	'posX', 'posY', 'anchorFrame', 'anchorPoint', 'anchorOffsetX', 'anchorOffsetY',
}

local function ConsumablesBarFromTracking(tracking)
	local bar = { name = 'Consumables', enabled = tracking.enabled ~= false, customSpells = {} }
	for _, key in ipairs(CONSUMABLES_BAR_KEYS) do bar[key] = tracking[key] end
	FillMissing(bar, { zoom = 0.08, anchorPoint = 'BOTTOM' })
	for index, itemID in ipairs(tracking.customItems or {}) do
		bar.customSpells[index] = BUI.IconEngine.ItemEntry(itemID)
	end
	return bar
end

local function FoldLegacyBarLists(bar)
	if not (bar.items or bar.spells) then return end

	local list, seen = Claim(bar, 'customSpells'), {}
	for _, entry in ipairs(list) do seen[tostring(entry)] = true end

	local function Add(entry)
		if seen[tostring(entry)] then return end
		seen[tostring(entry)] = true
		list[#list + 1] = entry
	end

	for _, itemID in ipairs(bar.items or {}) do Add(BUI.IconEngine.ItemEntry(itemID)) end
	for _, spellID in ipairs(bar.spells or {}) do Add(spellID) end
	Clear(bar, { 'items', 'spells', 'blacklist' })
end

local function IsTrinket(entry)
	local itemID = BUI.IconEngine.GetItemEntryID(entry)
	return itemID and select(4, C_Item.GetItemInfoInstant(itemID)) == 'INVTYPE_TRINKET'
end

local function ScanTrinketsOnTrinketBar(bar)
	if bar._trinketMigrated or bar.showTrinkets then return end
	if not bar.name or not bar.name:lower():find('trinket') then return end

	bar.showTrinkets = true
	local kept = {}
	for _, entry in ipairs(bar.customSpells or {}) do
		if not IsTrinket(entry) then kept[#kept + 1] = entry end
	end
	if bar.customSpells then bar.customSpells = kept end
end

-- tracking bars are custom bars now
Step('_customBarShapesSettled', function(profile)
	local trackingBars, tracking = profile.trackingBars, profile.tracking
	if trackingBars and trackingBars[1] and not Child(profile.customBars, 1) then profile.customBars = trackingBars end
	if tracking then
		local first = Child(profile.customBars, 1)
		if not (first and first.name) then profile.customBars = { ConsumablesBarFromTracking(tracking) } end
	end
	Clear(profile, { 'trackingBars', 'tracking' })

	for _, bar in ipairs(profile.customBars or {}) do
		FoldLegacyBarLists(bar)
		ScanTrinketsOnTrinketBar(bar)
		bar._trinketMigrated = nil
	end
end)

local function SettleGlowTypes(settings, validTypes)
	for key, value in EachTable(settings) do
		if key == 'glow' then
			if value.type and not validTypes[value.type] then value.type = 'pixel' end
			if value.style and not validTypes[value.style] then value.style = 'pixel' end
		else
			SettleGlowTypes(value, validTypes)
		end
	end
end

-- specs used to be saved as numbers
local function SettleIconOrderKeys(iconOrder)
	for key, list in EachTable(iconOrder) do
		if type(key) == 'number' then
			for index, entry in ipairs(list) do
				local itemID = BUI.IconEngine.GetItemEntryID(entry)
				if itemID then list[index] = BUI.IconEngine.CustomKey(itemID) end
			end
			iconOrder[key] = nil
			iconOrder[tostring(key)] = iconOrder[tostring(key)] or list
		end
	end
end

local function StripAutoSlots(entries)
	for index = #entries, 1, -1 do
		if BUI.IconEngine.IsSlotEntry(entries[index]) then table.remove(entries, index) end
	end
end

local function MergePotionPriorities(merged, settings)
	for buildKey, priorities in EachTable(settings.potionPrio) do
		local build = Claim(merged, buildKey)
		for id, priority in pairs(priorities) do
			local key = BUI.CDM.PotionPrioKey(id)
			if build[key] == nil then build[key] = priority end
		end
	end
	settings.potionPrio = nil
end

Step('_cdmLoginShimsSettled', function(profile)
	local cdm = profile.cdm
	if not cdm then return end

	local validGlowTypes = {}
	for _, entry in ipairs(BUI.CDM.GLOW_TYPES) do validGlowTypes[entry.id] = true end
	SettleGlowTypes(cdm, validGlowTypes)

	local potionPrio = Claim(cdm, 'potionPrio')
	for _, key in ipairs(CDM_VIEWERS) do
		local viewer = Child(cdm, key)
		if viewer then
			SettleIconOrderKeys(viewer.iconOrder)
			if key ~= 'buffs' and viewer.customSpells then StripAutoSlots(viewer.customSpells) end
			MergePotionPriorities(potionPrio, viewer)
			Clear(viewer, { '_pxW', '_pxH', '_pxGap' })
		end
	end
	for _, bar in ipairs(profile.customBars or {}) do MergePotionPriorities(potionPrio, bar) end
	Clear(cdm.assist, { 'enabled' })
	cdm._potionPrioShared = nil
end)

Step('_insideAuraOffsetsZeroed', function(profile)
	for _, section in ipairs(Children(profile.groupFrames, SECTIONS)) do
		for _, group in ipairs(Children(section, { 'buffs', 'debuffs', 'bigDef', 'crowdControl' })) do
			if group.anchorPoint and group.anchorPoint == group.relativePoint then
				FillMissing(group, { offsetX = 0, offsetY = 0 })
			end
		end
	end
end)

Step('_visibilityPrioritySettled', function(_, general)
	local saved = general.visibilityPriority
	if not saved then return end

	local defaults = BUI.Visibility.DEFAULT_PRIORITY
	local order, seen = {}, {}
	local function Keep(key)
		if seen[key] or not BUI.Visibility.CONDITIONS[key] then return end
		seen[key] = true
		order[#order + 1] = key
	end

	for index in ipairs(defaults) do Keep(saved[index] or defaults[index]) end
	for _, key in ipairs(defaults) do Keep(key) end
	general.visibilityPriority = order
end)

Step('_retiredKeysDropped', function(profile, general)
	general.gradientColor = nil
	Clear(profile.interface, { 'minimapIconDock' })
	for _, unit in ipairs(Children(profile.unitFrames, UNITS)) do unit.powerColor = nil end
end)

Step('_minimapEnabledFolded', function(profile)
	local interface = profile.interface
	if not interface then return end
	if interface.minimapEnabled == false then Claim(profile, 'modules').minimap = false end
	interface.minimapEnabled = nil
end)

local STACK_ANCHOR_KEYS = {
	'anchorFrame', 'anchorPoint', 'anchorOffsetX', 'anchorOffsetY',
	'centerHorizontally', 'matchAnchorWidth', 'noGap', 'scaleOffsets',
}

local function AnchorStack(settings, stack, base)
	settings.anchorFrame = stack.anchorFrame or ''
	if settings.anchorFrame ~= '' then
		settings.anchorPoint = stack.anchorPoint or 'TOP'
		settings.anchorOffsetX = stack.anchorOffsetX or 0
		settings.anchorOffsetY = stack.anchorOffsetY or 0
		settings.centerHorizontally = false
		FillMissing(settings, { posX = 0, posY = -220 })
	else
		settings.anchorPoint = settings.anchorPoint or 'BOTTOM'
		settings.anchorOffsetX = 0
		settings.anchorOffsetY = 0
		settings.centerHorizontally = base.centerHorizontally == true
		settings.posX = base.posX or 0
		settings.posY = base.posY or 0
	end
end

local function RestoreStackMembers(members, before)
	for key, member in pairs(members) do
		local snapshot = Child(before, key)
		if snapshot then
			for _, field in ipairs(STACK_ANCHOR_KEYS) do member[field] = snapshot[field] end
			member.posX = snapshot.posX
			member.posY = snapshot.posY
		elseif not before then
			Clear(member, STACK_ANCHOR_KEYS)
			member.anchorFrame = ''
			member.centerHorizontally = false
		end
	end
end

local function RetireClassicPowerStack(powerBar, secondaryPower)
	if not powerBar then return end
	local stack = powerBar.stack
	Clear(powerBar, { 'stack', 'stackFlushEdge' })
	Clear(secondaryPower, { 'stackFlushEdge' })
	if not stack or not stack.enabled then return end

	local secondaryFirst = Child(stack, 'order') and stack.order[1] == 'secondary'
	local order = secondaryFirst and { 'secondary', 'primary', 'castbar' } or { 'primary', 'secondary', 'castbar' }
	local members = { primary = powerBar, secondary = secondaryPower }

	local settings = Claim(powerBar, 'stackLab')
	settings.enabled = true
	settings.order = order
	settings.attached = { primary = true, secondary = true, castbar = false }
	settings.gap = stack.gap or 0
	settings.width = powerBar.barWidth or settings.width or 230
	settings.matchWidth = stack.matchAnchorWidth ~= false
	FillMissing(settings, { matchAnchorWidth = false, castbarMode = 'collapse', locked = true })

	AnchorStack(settings, stack, members[stack.baseMember] or members[order[1]] or powerBar)
	RestoreStackMembers(members, stack.preStack)
end

-- old power stack, lives in stackLab now
Step('_classicPowerStackRetired', function(profile, general)
	general._classicPowerStackMigrated = nil
	for _, set in ipairs(PowerSets(profile)) do RetireClassicPowerStack(set.powerBar, set.secondaryPower) end
end)

Step('_moveFramesModeSettled', function(profile)
	local moveFrames = profile.moveFrames
	if not moveFrames then return end
	if moveFrames.autoReset then
		moveFrames.positionMode = 'reset'
	elseif moveFrames.rememberPositions == false then
		moveFrames.positionMode = 'session'
	end
	Clear(moveFrames, { 'autoReset', 'rememberPositions' })
end)

local function AdoptAnnouncerLists(slot, source)
	if not source then return end
	for _, key in ipairs({ 'spells', 'active' }) do
		local saved, kept = source[key], slot[key]
		if saved and next(saved) and not (kept and next(kept)) then slot[key] = CopyTable(saved) end
	end
end

-- these used to be saved per character
local function AdoptLegacyAnnouncer(profile, announcer)
	local saved = BUI.db.sv
	local profileName = tInvert(saved.profiles)[profile]
	if not profileName then return end

	local slots = Claim(announcer, 'charSpells')
	for character, usedProfile in pairs(saved.profileKeys) do
		if usedProfile == profileName then
			local slotKey = character:gsub(' %- ', '-', 1)
			local slot = slots[slotKey] or {}
			if not slot._migrated then
				AdoptAnnouncerLists(slot, Child(Child(saved.char, character), 'cdAnnouncer'))
				AdoptAnnouncerLists(slot, announcer)
				if next(slot) then slots[slotKey] = slot end
			end
		end
	end
end

local function SettleAnnouncerEntries(entries)
	for index = #entries, 1, -1 do
		local entry = entries[index]
		if entry.kind == 'bloodlust' then
			table.remove(entries, index)
		else
			if type(entry.soundReady) == 'number' then entry.soundReady = nil end
			if entry.hideWhileOnCD then entry.cdPhase = false end
			Clear(entry, { 'hideWhileOnCD', 'fontPath', 'readyIconSize', '_cachedDuration', '_cachedDurationFor' })
		end
	end
end

Step('_cdAnnouncerSettled', function(profile)
	local announcer = profile.cdAnnouncer
	if not announcer then return end

	local color = announcer.cdColor
	if color and color.r == 1 and color.g == 0.55 and color.b == 0.4 then
		color.r, color.g, color.b, color.a = 1, 1, 1, 1
	end

	AdoptLegacyAnnouncer(profile, announcer)
	Clear(announcer, { 'spells', 'active' })
	for _, slot in EachTable(announcer.charSpells) do
		slot._migrated = nil
		if slot.spells then SettleAnnouncerEntries(slot.spells) end
	end
end)

Step('_markIconSizeSplit', function(profile)
	local auras = profile.auras
	if auras and auras.markFontSize then FillMissing(auras, { markIconSize = auras.markFontSize + 6 }) end
end)

Step('_beastLabelAnchored', function(profile)
	local overlay = profile.killCommandOverlay
	if not overlay or not next(overlay) then return end

	local anchor = overlay.beastAnchor or 'BOTTOM'
	local size = overlay.beastSize or 12
	local width = math.floor(size * 1.25 + 0.5)
	local offsetX = overlay.beastOffsetX or 0
	local offsetY = overlay.beastOffsetY or -2
	if anchor:find('LEFT') then offsetX = offsetX - width end
	if anchor:find('RIGHT') then offsetX = offsetX + width end
	if anchor:find('TOP') then offsetY = offsetY + size end
	if anchor:find('BOTTOM') then offsetY = offsetY - size end
	overlay.beastOffsetX = offsetX
	overlay.beastOffsetY = offsetY
end)

Step('_detachedIconsRemoved', function(profile)
	Clear(profile.cdm, { 'allowIndividualMove', 'allowIndividualResize', 'disableSnapping' })
	for _, viewer in EachTable(profile.cdm) do viewer.detachedIcons = nil end
end)

Step('_hangWrapRetired', function(profile)
	Clear(Child(profile.skinning, 'chatSettings'), { 'hangWrap' })
end)

Step('_partyHealingBuffs', function(profile)
	local rules = Child(Child(Child(profile.groupFrames, 'party'), 'buffs'), 'rules')
	if SameRules(rules, { 'raidRelevant' }) and not rules.hidden then rules[1] = HEALING_RULE end
end)

Step('_premadeLeaderColumn', function(profile)
	local columns = Child(profile.premadeGroups, 'columns')
	if not columns or tContains(columns, 'name') then return end
	local titleIndex = tIndexOf(columns, 'title') or #columns
	table.insert(columns, titleIndex + 1, 'name')
end)

Step('_powerTextUnderWindows', function(profile)
	for _, set in ipairs(PowerSets(profile)) do
		local secondary = set.secondaryPower
		if secondary and secondary.textStrata == 'HIGH' then secondary.textStrata = 'MEDIUM' end
	end
end)

local FLASH_LOOK = {
	'textSize', 'font', 'textColor', 'sound', 'playSound', 'tts',
	'posX', 'centerHorizontally', 'anchorFrame', 'anchorPoint', 'anchorOffsetX',
}

local function FlashSettings(saved)
	local settings = CopyTable(BUI.Defaults.profile.paladinInfusionOfLight)
	for key, value in pairs(saved) do
		if type(value) == 'table' and settings[key] then
			Mixin(settings[key], value)
		else
			settings[key] = value
		end
	end
	return settings
end

-- copy the Infusion look, sit right under it
Step('_holyLightLikeFlash', function(profile)
	local savedFlash = profile.paladinInfusionOfLight
	if not savedFlash or not savedFlash.enabled then return end

	local holyLight = Claim(profile, 'paladinHandOfDivinity')
	if holyLight.enabled ~= nil then return end

	local flash = FlashSettings(savedFlash)
	for _, key in ipairs(FLASH_LOOK) do holyLight[key] = flash[key] end
	holyLight.enabled = true
	holyLight.posY = flash.posY - flash.textSize - 8
end)

Step('_lootIconsOnBar', function(profile)
	local bars = Child(Child(profile.interface, 'iconBars'), 'bars')
	local first = Child(bars, 1)
	if not first then return end

	local placed = {}
	for _, bar in ipairs(bars) do
		for _, name in ipairs(bar.items) do placed[name] = true end
	end
	for _, name in ipairs({ 'LibDBIcon10_BluUI', 'LibDBIcon10_BluUILoot' }) do
		if not placed[name] then first.items[#first.items + 1] = name end
	end
end)

-- the icon used to share its spot with the letters
Step('_difficultyIconSpot', function(profile)
	local interface = profile.interface
	if not interface or interface.minimapDifficultyStyle ~= 'icon' then return end
	for _, part in ipairs({ 'Anchor', 'X', 'Y' }) do
		interface['minimapDifficultyIcon' .. part] = interface['minimapDifficulty' .. part]
	end
end)

-- lust debuffs are one entry now, having any of them on the list means all of them
Step('_oneLustDebuff', function(profile)
	local buffFrames = profile.buffFrames
	if not buffFrames then return end
	local types = Claim(buffFrames, 'debuffTypes')
	local pinned = Claim(Claim(buffFrames, 'pinned'), 'debuff')
	local hidden = Claim(Claim(buffFrames, 'blacklist'), 'debuff')
	local lustIDs = BUI.GroupFrames.AuraRegistry.satedIDs
	local isPinned, isHidden = types.lust == true, false
	for spellID in pairs(lustIDs) do
		isPinned = isPinned or pinned[spellID] == true
		isHidden = isHidden or hidden[spellID] == true
	end

	types.lust = nil
	if not isPinned and not isHidden then return end
	for spellID in pairs(lustIDs) do
		pinned[spellID] = isPinned or nil
		hidden[spellID] = not isPinned or nil
	end
end)

-- it had a switch on its own page and one on the modules page, now that's the same one
Step('_oneDatatextSwitch', function(profile)
	if profile.datatextEnabled == false then Claim(profile, 'modules').datatext = false end
	profile.datatextEnabled = nil
end)

-- one size used to set all three
Step('_tooltipTextSizes', function(profile)
	local tooltip = Child(Child(profile, 'skinning'), 'tooltipSettings')
	if not tooltip or not tooltip.fontSize then return end

	tooltip.titleSize = tooltip.fontSize + 1
	tooltip.smallSize = tooltip.fontSize - 1
end)

-- two of the old three hid a whole bunch at once. above and below are gone
Step('_chatButtonSwitches', function(profile)
	local chat = Child(Child(profile, 'skinning'), 'chatSettings')
	if not chat then return end

	local buttons = Claim(chat, 'buttons')
	if chat.showCopyButton == false then buttons.copy = false end
	if chat.hideButtons == false then buttons.menu, buttons.friends = true, true end
	if chat.hideVoiceButtons == false then buttons.channels, buttons.deafen, buttons.mute = true, true, true end
	if chat.buttonSpot == 'TOP' or chat.buttonSpot == 'BOTTOM' then chat.buttonSpot = 'TABS' end
	Clear(chat, { 'showCopyButton', 'hideButtons', 'hideVoiceButtons' })
end)

-- combat had its own, now it's the same one all the time
Step('_oneTooltipPlace', function(profile)
	local tooltip = Child(Child(profile, 'skinning'), 'tooltipSettings')
	for _, place in EachTable(tooltip and tooltip.placement) do Clear(place, { 'combatShow', 'combatWhere' }) end
end)

-- the pins are shared now too. if yours were different, both sides keep what they had
Step('_pinsShareToo', function(profile)
	local filters, groupFrames = profile.auraFilters or {}, profile.groupFrames or {}
	if filters.shareBlacklists == false then return end

	local isSameOnly = (filters.buffWhitelistOnly == true) == (groupFrames.buffPinsOnly == true)
	if isSameOnly and tCompare(filters.buffWhitelist or {}, groupFrames.buffPins or {}) then return end

	filters = Claim(profile, 'auraFilters')
	local overrides = groupFrames.blacklistOverrides or {}
	filters.shareBlacklists = false
	filters.buffBlacklist = BUI.AuraBlacklist.WithBuiltIns('HELPFUL', overrides.buff or {})
	filters.debuffBlacklist = BUI.AuraBlacklist.WithBuiltIns('HARMFUL', overrides.debuff or {})
end)

-- the bars had their own snapping, now everything has the same
Step('_snapForEverything', function(profile)
	local bars = profile.actionBars
	if not bars then return end

	if bars.snapBars ~= nil then Claim(profile, 'editMode').snap = bars.snapBars end
	if bars.snapGap then Claim(profile, 'editMode').gap = bars.snapGap end
	Clear(bars, { 'snapBars', 'snapGap' })
end)

-- the game hides your health from us, so [hpabsorb] never got to add anything and only said [hp]
Step('_hpabsorbIsHp', function(profile)
	local unitFrames = profile.unitFrames
	if not unitFrames then return end

	local function Fix(settings, key)
		if settings[key] then settings[key] = settings[key]:gsub('%[hpabsorb', '[hp') end
	end
	local owners = Children(unitFrames, UNITS)
	table.insert(owners, unitFrames)
	for _, settings in ipairs(owners) do
		for _, key in ipairs(TEXT_FORMATS) do Fix(settings, key) end
		for _, entry in EachTable(settings.customTags) do Fix(entry, 'tag') end
	end
end)

local BEACON_PLACE = {
	'enabled', 'textSize', 'font', 'posX', 'posY', 'centerHorizontally', 'groupOnly', 'hideInTown',
	'anchorFrame', 'anchorPoint', 'anchorOffsetX', 'anchorOffsetY',
}

-- Virtue takes the place of Light, so it starts where yours is and is on when that one was
Step('_virtueWhereLightIs', function(profile)
	local light = Child(profile, 'paladinBeaconOfLight')
	if not light then return end

	-- only what you set yourself, the rest it has by itself
	local virtue = Claim(profile, 'paladinBeaconOfVirtue')
	for _, key in ipairs(BEACON_PLACE) do virtue[key] = rawget(light, key) end
end)

local function RunStep(step, profile, general)
	if step.flag then
		if general[step.flag] then return end
		general[step.flag] = true
	end
	step.run(profile, general)
end

function BUI.MigrateProfile(profile)
	local general = Claim(profile, 'general')
	if (general._buiMigrationVersion or 0) >= PROFILE_MIGRATION_VERSION then return end

	for _, step in ipairs(steps) do RunStep(step, profile, general) end
	general._buiMigrationVersion = PROFILE_MIGRATION_VERSION
end

local RETIRED_GLOBAL_KEYS = {
	'cdmProfile', 'launchTrace', 'traceNextLogin', 'profileNextLogin', 'profileAlerts', 'profileLog',
	'layoutStyle', '_layoutCenteredMigrated', 'dockPages',
}

function BUI.RunMigrations()
	local global = BUI.db.global
	Clear(global, RETIRED_GLOBAL_KEYS)
	if global.charTrackingSpells then
		global.charCustomBarsSpells = global.charCustomBarsSpells or global.charTrackingSpells
		global.charTrackingSpells = nil
	end

	for _, profile in pairs(BUI.db.profiles) do BUI.MigrateProfile(profile) end

	if not global._cdAnnouncerCharScopeCleared then
		global._cdAnnouncerCharScopeCleared = true
		for _, character in EachTable(BUI.db.sv.char) do character.cdAnnouncer = nil end
	end
end
