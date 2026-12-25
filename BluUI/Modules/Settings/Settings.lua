local _, BUI = ...

local Settings = BUI.Settings

-- these load after us, so look them up when clicked
local function RefreshCombatLogging()
	BUI.CombatLogging.Refresh()
end

local function RefreshRestockPanel()
	BUI.SavedRecipes.ApplyPanelSetting()
end

-- the options page is built from this, apply also runs at login and on a profile switch
Settings.sections = {
	{ header = 'Looting', items = {
		{ db = 'automation', key = 'fasterLooting', label = 'Faster Looting', sub = 'Takes everything the moment the loot opens', apply = Settings.FasterLooting },
		{ label = 'Auto-Loot All', sub = 'Loots everything without holding a key', cvar = 'autoLootDefault' },
		{ db = 'automation', key = 'sellJunk', label = 'Auto-Sell Junk', sub = 'Sells grey items when you open a vendor', apply = Settings.SellJunk },
	} },
	{ header = 'Merchant', items = {
		{ db = 'automation', key = 'autoRepair', label = 'Auto-Repair', sub = 'Repairs when you open a vendor who can', apply = Settings.AutoRepair },
		{ db = 'automation', key = 'autoRepairGuildFunds', label = 'Use Guild Funds', sub = 'Guild money first, then your own' },
		{ db = 'automation', key = 'autoRepairShowSummary', label = 'Show Repair Cost', sub = 'Prints the cost in chat' },
	} },
	{ header = 'Questing', items = {
		{ db = 'automation', key = 'autoAcceptQuests', label = 'Auto-Accept & Gossip', sub = 'Accepts quests and picks quest dialogue', apply = Settings.QuestAutomation },
		{ db = 'automation', key = 'autoCompleteQuests', label = 'Auto-Complete', sub = 'Turns quests in and takes the reward that sells for the most', apply = Settings.QuestAutomation },
		{ db = 'interface', key = 'fasterMovieSkip', label = 'Skip Movies', sub = 'Skips movies and cutscenes as they start', apply = Settings.SkipMovies },
	} },
	{ header = 'Casting', items = {
		{ db = 'automation', key = 'castOnKeyDown', label = 'Cast on Key Down', sub = 'Cast when you press the key, not when you let go', apply = Settings.CastOnKeyDown, cvarInit = 'ActionButtonUseKeyDown' },
		{ db = 'automation', key = 'autoKeystone', label = 'Auto Keystone', sub = 'Puts your key in the slot for you', apply = Settings.AutoKeystone },
		{ db = 'automation', key = 'autoDismount', label = 'Skyriding Dismount on the Ground', sub = 'Skyriding abilities dismount you while you are on the ground', apply = Settings.AutoDismount },
		{ type = 'slider', db = 'automation', key = 'spellQueueWindow', label = 'Spell Queue (ms)', sub = 'Queue the next spell this early', min = 0, max = 400, apply = Settings.SpellQueueWindow, cvarInit = 'SpellQueueWindow' },
	} },
	{ header = 'Combat Logging', items = {
		{ db = 'combatLogging', key = 'enabled', label = 'Auto Combat Log', sub = 'Starts and stops the log in the places you turn on below', onChange = RefreshCombatLogging },
		{ db = 'combatLogging', key = 'raids', label = 'Raids', sub = 'Log raids', onChange = RefreshCombatLogging },
		{ db = 'combatLogging', key = 'mythicPlus', label = 'Mythic & Mythic+', sub = 'Log Mythic dungeons and keys', onChange = RefreshCombatLogging },
		{ db = 'combatLogging', key = 'otherDungeons', label = 'Other Dungeons', sub = 'Log every other dungeon difficulty', onChange = RefreshCombatLogging },
		{ db = 'combatLogging', key = 'delves', label = 'Delves', sub = 'Log delves', onChange = RefreshCombatLogging },
		{ db = 'combatLogging', key = 'arenas', label = 'Arenas', sub = 'Log arenas', onChange = RefreshCombatLogging },
		{ db = 'combatLogging', key = 'battlegrounds', label = 'Battlegrounds', sub = 'Log battlegrounds', onChange = RefreshCombatLogging },
		{ db = 'combatLogging', key = 'advancedLogging', label = 'Advanced Logging', sub = 'Adds the extra detail log sites need', onChange = RefreshCombatLogging },
		{ db = 'combatLogging', key = 'chatMessage', label = 'Chat Alerts', sub = 'Says in chat when logging starts and stops', onChange = RefreshCombatLogging },
		{ db = 'combatLogging', key = 'showIndicator', label = 'Logging Indicator', sub = 'A small marker while the log runs', movable = true, onChange = RefreshCombatLogging },
	} },
	{ header = 'Target Combat Text', items = {
		{ fct = true, cvar = 'floatingCombatTextCombatDamage_v2', label = 'Damage Numbers', sub = 'Your damage over the target' },
		{ fct = true, cvar = 'floatingCombatTextCombatHealing_v2', label = 'Healing Numbers', sub = 'Your healing over the target' },
		{ fct = true, cvar = 'floatingCombatTextCombatLogPeriodicSpells_v2', label = 'Periodic Spells', sub = 'Damage from your bleeds, poisons and other effects over time' },
		{ fct = true, cvar = 'floatingCombatTextPetMeleeDamage_v2', label = 'Pet Damage', sub = 'Damage from your pets' },
		{ fct = true, cvar = 'floatingCombatTextCombatHealingAbsorbTarget_v2', label = 'Healing Absorbs', sub = 'Shields you put on the target' },
		{ fct = true, cvar = 'floatingCombatTextCombatDamageDirectionalScale_v2', label = 'Directional Damage', sub = 'Numbers fly off in the direction of the hit' },
		{ fct = true, type = 'slider', cvar = 'WorldTextScale_v2', label = 'World Text Scale', sub = 'Size of the floating numbers', min = 0.5, max = 2.5, step = 0.1 },
	} },
	{ header = 'Social', items = {
		{ db = 'social', key = 'autoAcceptParty', label = 'Auto-Accept Party', sub = 'Accepts invites from Battle.net friends', apply = Settings.AutoAcceptParty },
		{ db = 'social', key = 'includeGuild', label = 'Include Guild', sub = 'Accepts invites from guild members too' },
		{ db = 'social', key = 'autoConfirmRole', label = 'Auto-Confirm Role', sub = 'Confirms your role when your group queues', apply = Settings.AutoConfirmRole },
	} },
	{ header = 'Interface', items = {
		{ db = 'interface', key = 'easyItemDestroy', label = 'Easy Item Destroy', sub = 'Delete an item without typing DELETE', apply = Settings.EasyItemDestroy },
		{ db = 'interface', key = 'hideTalkingFrame', label = 'Hide Talking Head', sub = 'The talking portrait that pops up during quests', apply = Settings.HideTalkingHead },
		{ db = 'interface', key = 'hideRestedSleep', label = 'Hide Rested Zzz', sub = "The Zzz on Blizzard's player frame while you rest", apply = Settings.HideRestedSleep },
		{ db = 'interface', key = 'hideZoneText', label = 'Hide Zone Text', sub = 'The big zone name when you enter an area', apply = Settings.HideZoneText },
		{ db = 'interface', key = 'hideErrorMessages', label = 'Hide Error Msgs', sub = 'Red text like "Not enough mana"', apply = Settings.HideErrorMessages },
		{ db = 'interface', key = 'vaultBonusRolls', label = 'Bonus Rolls in the Great Vault', sub = 'How many you have and how many you earned, at the bottom right', apply = Settings.VaultBonusRolls },
	} },
	{ header = 'Auction House', items = {
		{ db = 'automation', key = 'ahCurrentExpansionOnly', label = 'Current Expansion Only', sub = 'Turns that filter on every time you open the auction house', apply = Settings.CurrentExpansionOnly },
		{ db = 'automation', key = 'ahRestockPanel', label = 'Recipes and Restock Panel', sub = 'Beside the auction house, buys what your saved recipes and your Restock list are short', onChange = RefreshRestockPanel },
	} },
}

function Settings.Apply()
	local profile = BUI.GetDB()
	C_CVar.SetCVar('UberTooltips', '1')
	for _, section in ipairs(Settings.sections) do
		for _, item in ipairs(section.items) do
			local value = item.apply and profile[item.db][item.key]
			-- spell queue is empty until you touch the slider
			if value ~= nil then item.apply(value) end
		end
	end
end

BUI.Events:OnLogin('Settings', Settings.Apply)
