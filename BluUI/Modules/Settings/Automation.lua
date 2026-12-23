local _, BUI = ...

BUI.Settings = {}
local Settings = BUI.Settings
local Events = BUI.Events

local LOOT_GAP = 0.3
local REPAIR_WAIT = 0.5
local LFG_CATEGORIES = { LE_LFG_CATEGORY_LFD, LE_LFG_CATEGORY_LFR, LE_LFG_CATEGORY_RF, LE_LFG_CATEGORY_SCENARIO, LE_LFG_CATEGORY_FLEXRAID }
-- surge forward, whirling surge, aerial halt
local SKYRIDING_SPELLS = { [372608] = true, [361584] = true, [403092] = true }
-- the ones that make you type DELETE
local DELETE_POPUPS = { 'DELETE_GOOD_ITEM', 'DELETE_GOOD_QUEST_ITEM' }

local lastLoot = 0

-- only listens while the setting is on
local function EventToggle(name, handlers, unit)
	local key = 'Settings.' .. name
	return function(enabled)
		if not enabled then
			Events:UnregisterAll(key)
			return
		end
		for event, handler in pairs(handlers) do
			if unit then
				Events:RegisterUnit(event, unit, key, handler)
			else
				Events:Register(event, key, handler)
			end
		end
	end
end

local function LootEverything()
	local now, count = GetTime(), GetNumLootItems()
	if count == 0 or now - lastLoot < LOOT_GAP then return end
	lastLoot = now
	for slot = count, 1, -1 do LootSlot(slot) end
end

local function ConfirmLoot(_, slot)
	ConfirmLootSlot(slot)
	StaticPopup_Hide('LOOT_BIND')
end

local function ShowRepairCost(cost, note)
	if BUI.GetDB().automation.autoRepairShowSummary then
		BUI.Print('Repaired for ' .. C_CurrencyInfo.GetCoinTextureString(cost) .. note)
	end
end

local function PayTheRest(cost)
	if not CanMerchantRepair() then return end
	local left = GetRepairAllCost()
	if left > 0 then RepairAllItems() end
	if left == 0 then
		ShowRepairCost(cost, ' (guild)')
	elseif left < cost then
		ShowRepairCost(cost, ' (part guild)')
	else
		ShowRepairCost(cost, '')
	end
end

local function Repair()
	if IsShiftKeyDown() or not CanMerchantRepair() then return end
	local cost, canRepair = GetRepairAllCost()
	if not canRepair or cost == 0 then return end

	if BUI.GetDB().automation.autoRepairGuildFunds and IsInGuild() and CanGuildBankRepair() then
		RepairAllItems(true)
		-- takes a moment to see what the guild paid
		C_Timer.After(REPAIR_WAIT, function() PayTheRest(cost) end)
	else
		RepairAllItems()
		ShowRepairCost(cost, '')
	end
end

local function SellJunk()
	if C_MerchantFrame.IsSellAllJunkEnabled() and C_MerchantFrame.GetNumJunkItems() > 0 then C_MerchantFrame.SellAllJunkItems() end
end

local function InsertKeystone()
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local itemID = C_Container.GetContainerItemID(bag, slot)
			if itemID and C_Item.IsItemKeystoneByID(itemID) then
				C_Container.UseContainerItem(bag, slot)
				return
			end
		end
	end
end

local function DismountFor(spellID)
	if SKYRIDING_SPELLS[spellID] and IsMounted() and not IsFlying() then Dismount() end
end

local function InQueue()
	for _, category in ipairs(LFG_CATEGORIES) do
		if GetLFGMode(category) then return true end
	end
	return false
end

local function IsBattleNetFriend(guid)
	for friendIndex = 1, BNGetNumFriends() do
		for accountIndex = 1, C_BattleNet.GetFriendNumGameAccounts(friendIndex) do
			local account = C_BattleNet.GetFriendGameAccountInfo(friendIndex, accountIndex)
			if account and account.playerGuid == guid then return true end
		end
	end
	return false
end

local function IsGuildMember(guid)
	if not IsInGuild() then return false end
	for index = 1, GetNumGuildMembers() do
		local memberGUID = select(17, GetGuildRosterInfo(index))
		if memberGUID == guid then return true end
	end
	return false
end

local function AcceptInvite(_, _, _, _, _, _, _, _, guid)
	if InQueue() then return end
	if not IsBattleNetFriend(guid) and not (BUI.GetDB().social.includeGuild and IsGuildMember(guid)) then return end
	AcceptGroup()
	-- the one that asks for your role
	StaticPopupSpecial_Hide(LFGInvitePopup)
	local popup = StaticPopup_FindVisible('PARTY_INVITE')
	if not popup then return end
	-- hiding it counts as declining otherwise
	popup.inviteAccepted = 1
	popup:Hide()
end

local function SkipTypingDelete()
	for _, name in ipairs(DELETE_POPUPS) do
		local popup = StaticPopup_FindVisible(name)
		if popup then
			popup:GetEditBox():Hide()
			popup:GetButton1():Enable()
		end
	end
end

Settings.FasterLooting = EventToggle('loot', { LOOT_READY = LootEverything, LOOT_BIND_CONFIRM = ConfirmLoot })
Settings.AutoRepair = EventToggle('repair', { MERCHANT_SHOW = Repair })
Settings.SellJunk = EventToggle('junk', { MERCHANT_SHOW = SellJunk })
Settings.AutoKeystone = EventToggle('keystone', { CHALLENGE_MODE_KEYSTONE_RECEPTABLE_OPEN = InsertKeystone })
Settings.AutoAcceptParty = EventToggle('party', { PARTY_INVITE_REQUEST = AcceptInvite })
Settings.EasyItemDestroy = EventToggle('destroy', { DELETE_ITEM_CONFIRM = SkipTypingDelete })
Settings.AutoDismount = EventToggle('dismount', {
	UNIT_SPELLCAST_SENT = function(_, _, _, _, spellID) DismountFor(spellID) end,
	UNIT_SPELLCAST_FAILED_QUIET = function(_, _, _, spellID) DismountFor(spellID) end,
}, 'player')
