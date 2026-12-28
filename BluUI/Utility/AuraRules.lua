local _, BUI = ...

local AuraRules = {}
BUI.AuraRules = AuraRules

-- one aura can match a few of these, whichever comes first in the saved list gets it
local CATALOG = {
	{
		id = 'dispellable', polarity = 'HARMFUL',
		label = 'I can dispel', note = 'You can remove it',
		desc = 'Debuffs you can dispel.',
		engineFilter = 'HARMFUL|RAID',
	},
	{
		id = 'groupDispellable', polarity = 'HARMFUL',
		label = 'My group can dispel', note = 'Someone here can remove it',
		desc = 'Debuffs you or someone in your group can dispel. The ones you can dispel are in here too.',
		engineFilter = 'HARMFUL|RAID_PLAYER_DISPELLABLE',
	},
	{
		id = 'crowdControl', polarity = 'HARMFUL',
		label = 'Crowd control', note = 'Stuns, fears and roots',
		desc = 'Stuns, fears, roots and other loss-of-control effects.',
		engineFilter = 'HARMFUL|CROWD_CONTROL',
	},
	{
		id = 'bossAura', polarity = 'HARMFUL',
		label = 'Boss debuffs', note = 'From the boss, plus tank swaps',
		desc = 'Encounter debuffs, plus the ones Blizzard flags for your role, like tank swap debuffs.',
		engineCandidates = { isBossOrRoleAura = true },
	},
	{
		id = 'npcHarmful', polarity = 'HARMFUL',
		label = 'Debuffs from monsters', note = 'Bosses too, but never players',
		desc = 'Debuffs from monsters and bosses, not from players or their pets.',
		engineCandidates = { isFromPlayerOrPlayerPet = false },
	},
	{
		id = 'priorityDebuff', polarity = 'HARMFUL',
		label = 'Blizzard\'s top debuffs', note = 'First on Blizzard\'s raid frames',
		desc = 'Debuffs Blizzard\'s own raid frames always put first.',
		engineCandidates = { isPriorityAura = true },
	},
	{
		id = 'raidFrameDebuffs', polarity = 'HARMFUL',
		label = 'Blizzard\'s raid debuffs', note = 'On Blizzard\'s raid frames in combat',
		desc = 'The debuffs Blizzard\'s own raid frames show in combat.',
		engineFilter = 'HARMFUL|RAID_IN_COMBAT',
	},
	{
		id = 'anyDispellable', polarity = 'HARMFUL',
		label = 'Anything dispellable', note = 'Even if nobody here can remove it',
		desc = 'Debuffs with a dispel type (Magic, Curse, Disease, Poison, Bleed), dispellable by anyone.',
		engineFilter = 'HARMFUL|DISPELLABLE',
	},
	{
		id = 'mineHarmful', polarity = 'HARMFUL',
		label = 'All my debuffs', note = 'Every debuff you cast',
		desc = 'Every debuff you cast. Your main debuffs are in here too.',
		engineFilter = 'HARMFUL|PLAYER',
	},
	{
		id = 'mineKeyDebuffs', polarity = 'HARMFUL',
		label = 'My main debuffs', note = 'Like DoTs, the ones worth watching',
		desc = 'Your debuffs the game says to keep an eye on, like DoTs. Leaves out crowd control.',
		engineFilter = 'HARMFUL|PLAYER|!CROWD_CONTROL',
		engineCandidates = { nameplateShowPersonal = true },
	},
	{
		id = 'keyDebuffs', polarity = 'HARMFUL',
		label = 'Big debuffs', note = 'From anyone, like Mortal Strike',
		desc = 'Big debuffs from anyone that the game shows to everyone. Leaves out crowd control.',
		engineFilter = 'HARMFUL|!CROWD_CONTROL',
		engineCandidates = { nameplateShowAll = true, nameplateShowPersonal = false },
	},
	{
		id = 'bigDefensive', polarity = 'HELPFUL',
		label = 'Big defensives', note = 'Major cooldowns, like Shield Wall',
		desc = 'Major personal damage-reduction cooldowns.',
		engineFilter = 'HELPFUL|BIG_DEFENSIVE',
	},
	{
		id = 'externalDefensive', polarity = 'HELPFUL',
		label = 'Defensives from others', note = 'Like Pain Suppression',
		desc = 'Defensives cast on them by someone else.',
		engineFilter = 'HELPFUL|EXTERNAL_DEFENSIVE|!BIG_DEFENSIVE',
	},
	{
		id = 'mineHelpful', polarity = 'HELPFUL',
		label = 'All my buffs', note = 'Every buff you cast',
		desc = 'Every buff you cast. Your healing buffs are in here too.',
		engineFilter = 'HELPFUL|PLAYER',
	},
	{
		id = 'important', polarity = 'HELPFUL',
		label = 'Important buffs', note = 'Marked as important by Blizzard',
		desc = 'Buffs Blizzard marks as important. They go first.',
		engineFilter = 'HELPFUL|IMPORTANT',
		sortFirst = 'ImportantOnly',
	},
	{
		id = 'bossBuff', polarity = 'HELPFUL',
		label = 'Boss buffs', note = 'From the boss fight',
		desc = 'Encounter buffs, plus the ones Blizzard flags for your role.',
		engineCandidates = { isBossOrRoleAura = true },
	},
	{
		id = 'stealable', polarity = 'HELPFUL',
		label = 'Stealable buffs', note = 'A mage can steal these',
		desc = 'Buffs Blizzard marks as stealable, the ones a mage can take off an enemy.',
		engineCandidates = { isStealable = true },
	},
	{
		id = 'fromPlayers', polarity = 'HELPFUL',
		label = 'Buffs from players', note = 'Never from monsters',
		desc = 'Buffs any player or their pet cast, like their own buffs and procs. Yours are in here too.',
		engineCandidates = { isFromPlayerOrPlayerPet = true },
	},
	{
		id = 'canApply', polarity = 'HELPFUL',
		label = 'Buffs I can cast', note = 'No matter who cast them',
		desc = 'Buffs you could cast on them yourself.',
		engineCandidates = { canApplyAura = true },
	},
	{
		id = 'mineRaidCombat', polarity = 'HELPFUL',
		label = 'My healing buffs', note = 'HoTs and shields, no food or flasks',
		desc = 'Buffs you cast that raid frames track (HoTs, externals, absorbs). Hides procs, food and flasks.',
		engineFilter = 'HELPFUL|PLAYER|RAID_IN_COMBAT',
	},
	{
		id = 'raidRelevant', polarity = 'HELPFUL',
		label = 'Group buffs', note = 'The ones that matter in a group',
		desc = 'Buffs that matter in group content; hides world-buff noise.',
		engineFilter = 'HELPFUL|RAID',
	},
	{
		id = 'allHarmful', polarity = 'HARMFUL',
		label = 'Everything else', note = 'Whatever fits none of these',
		desc = 'Every debuff the others don\'t show. Blacklisted ones stay hidden.',
	},
	{
		id = 'allHelpful', polarity = 'HELPFUL',
		label = 'Everything else', note = 'Whatever fits none of these',
		desc = 'Every buff the others don\'t show. Blacklisted ones stay hidden.',
	},
}

AuraRules.BY_ID = {}
for _, rule in ipairs(CATALOG) do AuraRules.BY_ID[rule.id] = rule end

-- the switches in the settings go by this, and so do the icons. 'all' takes the rest, so it's always last
local ORDERS = {
	enemyDebuffs = {
		'mineKeyDebuffs', 'mineHarmful', 'keyDebuffs', 'crowdControl', 'bossAura', 'npcHarmful',
		'dispellable', 'groupDispellable', 'anyDispellable', 'priorityDebuff', 'raidFrameDebuffs', 'allHarmful',
	},
	enemyBuffs = {
		'bossBuff', 'important', 'stealable', 'fromPlayers', 'mineRaidCombat', 'mineHelpful',
		'bigDefensive', 'externalDefensive', 'canApply', 'raidRelevant', 'allHelpful',
	},
	playerDebuffs = {
		'bossAura', 'npcHarmful', 'priorityDebuff', 'raidFrameDebuffs', 'dispellable', 'groupDispellable',
		'anyDispellable', 'crowdControl', 'keyDebuffs', 'mineKeyDebuffs', 'mineHarmful', 'allHarmful',
	},
	playerBuffs = {
		'mineRaidCombat', 'mineHelpful', 'bigDefensive', 'externalDefensive', 'important',
		'raidRelevant', 'canApply', 'fromPlayers', 'bossBuff', 'allHelpful',
	},
	-- the group frames have four rows, so each one only gets what fits it
	buffs = { 'mineRaidCombat', 'mineHelpful', 'important', 'fromPlayers', 'bossBuff', 'allHelpful' },
	debuffs = {
		'bossAura', 'npcHarmful', 'dispellable', 'groupDispellable', 'anyDispellable',
		'priorityDebuff', 'raidFrameDebuffs', 'allHarmful',
	},
	bigDef = { 'bigDefensive', 'externalDefensive' },
	crowdControl = { 'crowdControl' },
}

local ICONS = 'Interface\\Icons\\'
-- made up auras for the previews, with every rule they fit. the ones with a member show in the party and raid picture
AuraRules.EXAMPLES = {
	HARMFUL = {
		{ icon = ICONS .. 'ability_hunter_quickshot', fits = { 'mineKeyDebuffs', 'mineHarmful' } },
		{ icon = ICONS .. 'ability_hunter_markedfordeath', fits = { 'mineHarmful' } },
		{ icon = ICONS .. 'spell_frost_chainsofice', fits = { 'mineHarmful', 'crowdControl' } },
		{ icon = ICONS .. 'ability_warrior_savageblow', fits = { 'keyDebuffs' } },
		{
			icon = ICONS .. 'achievement_boss_ragnaros', member = 1, words = 'A tank swap from the boss', stacks = 3,
			fits = { 'bossAura', 'npcHarmful', 'priorityDebuff', 'raidFrameDebuffs' },
		},
		{ icon = ICONS .. 'spell_shadow_deathscream', member = 1, words = 'A small debuff from a monster', fits = { 'npcHarmful' } },
		{
			icon = ICONS .. 'ability_creature_poison_02', member = 2, words = 'A poison you can dispel', stacks = 2, dispel = 'Poison',
			fits = { 'npcHarmful', 'dispellable', 'groupDispellable', 'anyDispellable', 'raidFrameDebuffs' },
		},
		{
			icon = ICONS .. 'spell_shadow_curseofmannoroth', member = 3, words = 'A curse nobody here can dispel', dispel = 'Curse',
			fits = { 'npcHarmful', 'anyDispellable' },
		},
		{ icon = ICONS .. 'ability_rogue_kidneyshot', member = 3, words = 'A stun from a monster', fits = { 'crowdControl', 'npcHarmful' } },
		{ icon = ICONS .. 'ability_monk_sparring', member = 2, words = 'A debuff they put on themselves', fits = {} },
	},
	HELPFUL = {
		{ icon = ICONS .. 'spell_arcane_arcane02', fits = { 'stealable' } },
		{ icon = ICONS .. 'achievement_boss_ragnaros', member = 2, words = 'A buff from the boss fight', fits = { 'bossBuff' } },
		{ icon = ICONS .. 'spell_holy_powerinfusion', member = 3, words = 'Power Infusion from a priest', fits = { 'important', 'fromPlayers' } },
		{ icon = ICONS .. 'ability_warrior_shieldwall', member = 1, words = 'Shield Wall', fits = { 'bigDefensive', 'fromPlayers' } },
		{ icon = ICONS .. 'spell_holy_painsupression', member = 3, words = 'Pain Suppression from a priest', fits = { 'externalDefensive', 'fromPlayers' } },
		{
			icon = ICONS .. 'spell_holy_renew', member = 1, words = 'Your Renew', stacks = 2,
			fits = { 'mineRaidCombat', 'mineHelpful', 'canApply', 'fromPlayers' },
		},
		{
			icon = ICONS .. 'spell_holy_wordfortitude', member = 2, words = 'Your Fortitude',
			fits = { 'mineHelpful', 'canApply', 'raidRelevant', 'fromPlayers' },
		},
		{ icon = ICONS .. 'spell_misc_food', member = 2, words = 'Food', fits = { 'fromPlayers' } },
		{ icon = ICONS .. 'ability_defend', member = 1, words = 'A buff from a monster', fits = {} },
	},
}

AuraRules.UNIT_DEFAULTS = {
	player = { buff = { 'mineRaidCombat' }, debuff = { 'allHarmful' } },
	target = { buff = { 'bossBuff', 'important', 'stealable', 'fromPlayers' }, debuff = { 'mineKeyDebuffs', 'keyDebuffs' } },
	targettarget = { buff = { 'allHelpful' }, debuff = { 'mineHarmful' } },
	focus = { buff = { 'allHelpful' }, debuff = { 'mineHarmful' } },
	boss = { buff = { 'allHelpful' }, debuff = { 'mineHarmful' } },
}

-- the group frames ship with a source instead of rules, it picks the first ones
local SOURCE_RULES = {
	mine = { 'mineRaidCombat' },
	mineAll = { 'mineHelpful' },
	raid = { 'raidRelevant' },
	all = {},
	bossmob = { 'bossAura', 'priorityDebuff' },
}

function AuraRules.EnsureRules(settings, key, polarity, defaultRules)
	if settings[key] then return settings[key] end
	local rules = CopyTable(SOURCE_RULES[settings.source] or defaultRules)
	if #rules == 0 then rules[1] = polarity == 'HELPFUL' and 'allHelpful' or 'allHarmful' end
	settings[key] = rules
	return rules
end

function AuraRules.DropSortRules(rules)
	local hidden = rules.hidden or {}
	for index = #rules, 1, -1 do
		local rule = AuraRules.BY_ID[rules[index]]
		if rule and rule.sortFirst then
			table.remove(rules, index)
			hidden[rule.id] = nil
		end
	end
	if not next(hidden) then rules.hidden = nil end
end

function AuraRules.Description(id)
	return AuraRules.BY_ID[id].desc
end

local function TakesRest(id)
	return id == 'allHarmful' or id == 'allHelpful'
end

-- somebody can still have one on that we don't offer here anymore
function AuraRules.Kinds(row, rules)
	local kinds = CopyTable(ORDERS[row])
	for _, id in ipairs(rules) do
		if AuraRules.BY_ID[id] and not tContains(kinds, id) then
			local isLast = TakesRest(kinds[#kinds])
			table.insert(kinds, isLast and #kinds or #kinds + 1, id)
		end
	end
	return kinds
end

function AuraRules.IsShown(rules, id)
	return tContains(rules, id) and not (rules.hidden and rules.hidden[id])
end

-- old lists can have rules that keep their auras hidden from the rest
function AuraRules.KeepsHidden(rules, id)
	return rules.hidden ~= nil and rules.hidden[id] == true and not AuraRules.BY_ID[id].sortFirst
end

function AuraRules.SetShown(rules, id, shown, kinds)
	if rules.hidden then
		rules.hidden[id] = nil
		if not next(rules.hidden) then rules.hidden = nil end
	end
	if not shown then return tDeleteItem(rules, id) end
	if tContains(rules, id) then return end

	local places = tInvert(kinds)
	local index = 1
	while rules[index] and (places[rules[index]] or 0) < places[id] do index = index + 1 end
	table.insert(rules, index, id)
end

local function Fits(example, id)
	return TakesRest(id) or tContains(example.fits, id)
end

-- same as the engine does it: the first rule that fits decides. taken is what another row already shows
function AuraRules.Examples(polarity, rules, taken)
	local examples, decided = {}, {}
	for _, example in ipairs(AuraRules.EXAMPLES[polarity]) do
		for _, id in ipairs(taken or {}) do
			if AuraRules.IsShown(taken, id) and Fits(example, id) then decided[example] = true end
		end
	end

	for _, id in ipairs(rules) do
		local shown = AuraRules.IsShown(rules, id)
		for _, example in ipairs(AuraRules.EXAMPLES[polarity]) do
			if not decided[example] and Fits(example, id) and (shown or AuraRules.KeepsHidden(rules, id)) then
				decided[example] = true
				if shown then table.insert(examples, example) end
			end
		end
	end
	return examples
end
