local _, BUI = ...
local AceHook = LibStub('AceHook-3.0')

local Pixel = BUI.Pixel
local BUILib = BluUI.BUILibClient
local Controls = BUILib.Controls
local Widget = BUILib.Widget
BUI.Settings = {}
local Settings = BUI.Settings
local ActiveToggles = {}

local LastLoot = 0

local LFG_CATEGORIES = { LE_LFG_CATEGORY_LFD, LE_LFG_CATEGORY_LFR, LE_LFG_CATEGORY_RF, LE_LFG_CATEGORY_SCENARIO, LE_LFG_CATEGORY_FLEXRAID }

local function EventToggle(key, events, handler, cleanup, unit)
    local eventList = type(events) == "string" and { events } or events
    local toggleKey = 'Settings.' .. key
    return function(_, enabled)
        if enabled then
            if ActiveToggles[key] then return end
            ActiveToggles[key] = true
            for _, eventName in ipairs(eventList) do
                if unit then
                    BUI.Events:RegisterUnit(eventName, unit, toggleKey, handler)
                else
                    BUI.Events:Register(eventName, toggleKey, handler)
                end
            end
        else
            if ActiveToggles[key] then
                BUI.Events:UnregisterAll(toggleKey)
                ActiveToggles[key] = nil
            end
            if cleanup then cleanup() end
        end
    end
end

local function HideFrameToggle(frame)
    return function(_, enabled)
        if enabled then
            frame:Hide()
            if not AceHook.IsHooked(BUI, frame, "OnShow") then
                AceHook.SecureHookScript(BUI, frame, "OnShow", function(self) self:Hide() end)
            end
        else
            if AceHook.IsHooked(BUI, frame, "OnShow") then AceHook.Unhook(BUI, frame, "OnShow") end
        end
    end
end

local function CVarToggle(cvar)
    return function(_, enabled)
        if (not InCombatLockdown()) then
            C_CVar.SetCVar(cvar, enabled and "1" or "0")
        end
    end
end

Settings.ToggleFasterLooting = EventToggle("loot", {"LOOT_READY", "LOOT_BIND_CONFIRM"}, function(event, ...)
    if event == "LOOT_BIND_CONFIRM" then
        ConfirmLootSlot(...)
        StaticPopup_Hide("LOOT_BIND")
        return
    end
    local now = GetTime()
    if (now - LastLoot >= 0.3 and GetNumLootItems() > 0) then
        LastLoot = now
        for lootSlotIndex = GetNumLootItems(), 1, -1 do
            LootSlot(lootSlotIndex)
        end
    end
end, function()
    LastLoot = 0
end)

local function StripRealm(name)
	return name and (strsplit('-', name, 2))
end

local function IsBNetFriend(name, guid)
	local numFriends = BNGetNumFriends()
	for friendIndex = 1, numFriends do
		local numAccounts = C_BattleNet.GetFriendNumGameAccounts(friendIndex)
		for accountIndex = 1, numAccounts do
			local info = C_BattleNet.GetFriendGameAccountInfo(friendIndex, accountIndex)
			if info and info.clientProgram == BNET_CLIENT_WOW then
				if guid and info.playerGuid and info.playerGuid == guid then return true end
				if info.characterName == name then return true end
			end
		end
	end
	return false
end

local function IsGuildMember(name, guid)
	if not IsInGuild() then return false end
	local count = GetNumGuildMembers()
	for memberIndex = 1, count do
		local memberName, _, _, _, _, _, _, _, online, _, _, _, _, _, _, _, memberGUID = GetGuildRosterInfo(memberIndex)
		if online and memberName then
			if guid and memberGUID and memberGUID == guid then return true end
			if StripRealm(memberName) == name then return true end
		end
	end
	return false
end

local function IsInLFGQueue()
	for _, category in ipairs(LFG_CATEGORIES) do
		if GetLFGMode(category) then return true end
	end
	return false
end

local function IsFriendly(fullName, guid)
	if not fullName then return false end
	local name = StripRealm(fullName)
	if not name or name == '' then return false end
	C_FriendList.ShowFriends()
	if IsBNetFriend(name, guid) then return true end
	local db = BUI.GetDB()
	if db.social.includeGuild and IsGuildMember(name, guid) then return true end
	return false
end

Settings.ToggleAutoRepair = EventToggle('repair', 'MERCHANT_SHOW', function()
	if IsShiftKeyDown() then return end
	if not CanMerchantRepair() then return end
	local cost, canRepair = GetRepairAllCost()
	if not canRepair or cost == 0 then return end
	local db = BUI.GetDB()
	local usedGuild = false
	if db.automation.autoRepairGuildFunds and IsInGuild() and CanGuildBankRepair() then
		RepairAllItems(true)
		usedGuild = true
	end
	RepairAllItems()
	if db.automation.autoRepairShowSummary then
		local fundsSuffix = usedGuild and ' (guild)' or ''
		BUI.Print('Repaired for ' .. C_CurrencyInfo.GetCoinTextureString(cost) .. fundsSuffix)
	end
end)

local SKYRIDING_DISMOUNT_SPELLS = { [372608] = true, [361584] = true, [403092] = true }

local function DismountIfGrounded(spellID)
	if SKYRIDING_DISMOUNT_SPELLS[spellID] and IsMounted() and not IsFlying() then Dismount() end
end

Settings.ToggleAutoDismount = EventToggle('dismount', { 'UNIT_SPELLCAST_SENT', 'UNIT_SPELLCAST_FAILED_QUIET' }, function(event, _, ...)
	DismountIfGrounded(select(event == 'UNIT_SPELLCAST_SENT' and 3 or 2, ...))
end, nil, 'player')

Settings.ToggleSellJunk = EventToggle("junk", "MERCHANT_SHOW", function()
    if C_MerchantFrame.IsSellAllJunkEnabled() and C_MerchantFrame.GetNumJunkItems() > 0 then
        C_MerchantFrame.SellAllJunkItems()
    end
end)

Settings.ToggleAutoKeystone = EventToggle("keystone", "CHALLENGE_MODE_KEYSTONE_RECEPTABLE_OPEN", function()
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local id = C_Container.GetContainerItemID(bag, slot)
            if (id and C_Item.IsItemKeystoneByID(id)) then
                C_Container.UseContainerItem(bag, slot)
                return
            end
        end
    end
end)

do
	local questEvents = {
		'GOSSIP_SHOW', 'QUEST_GREETING',
		'QUEST_DETAIL', 'QUEST_ACCEPT_CONFIRM',
		'QUEST_PROGRESS', 'QUEST_COMPLETE',
		'QUEST_AUTOCOMPLETE',
	}

	local function GetDB()
		return BUI.GetDB().automation
	end

	local function WantAccept() return GetDB().autoAcceptQuests end
	local function WantComplete() return GetDB().autoCompleteQuests end

	local function IsQuestLogFull()
		local _, numQuests = C_QuestLog.GetNumQuestLogEntries()
		return numQuests >= C_QuestLog.GetMaxNumQuestsCanAccept()
	end

	local function QuestRequiresGold()
		local gold = GetQuestMoneyToGet()
		return gold and gold > 0
	end

	local function QuestRequiresCurrency()
		if GetNumQuestCurrencies() > 0 then return true end
		for itemIndex = 1, GetNumQuestItems() do
			local _, _, _, _, _, itemID = GetQuestItemInfo('required', itemIndex)
			if itemID and select(17, C_Item.GetItemInfo(itemID)) then return true end
		end
	end

	local pendingGossipType
	local gossipPending = false
	local completePending = false

	local function DeferredGossip()
		gossipPending = false
		if IsShiftKeyDown() or InCombatLockdown() then return end
		if pendingGossipType == 'greeting' then
			if WantComplete() then
				for questIndex = 1, GetNumActiveQuests() do
					local title, isComplete = GetActiveTitle(questIndex)
					if title and isComplete then
						SelectActiveQuest(questIndex)
						return
					end
				end
			end
			if WantAccept() and not IsQuestLogFull() then
				for questIndex = 1, GetNumAvailableQuests() do
					local title = GetAvailableTitle(questIndex)
					if title then
						SelectAvailableQuest(questIndex)
						return
					end
				end
			end
		else
			if WantComplete() then
				for _, info in ipairs(C_GossipInfo.GetActiveQuests()) do
					if info.isComplete then
						C_GossipInfo.SelectActiveQuest(info.questID)
						return
					end
				end
			end
			if WantAccept() and not IsQuestLogFull() then
				local availableQuests = C_GossipInfo.GetAvailableQuests()
				if availableQuests[1] then
					C_GossipInfo.SelectAvailableQuest(availableQuests[1].questID)
					return
				end
			end
			if WantAccept() then
				for _, option in ipairs(C_GossipInfo.GetOptions()) do
					if option.gossipOptionID then
						local isQuestFlagged = FlagsUtil.IsSet(option.flags, Enum.GossipOptionRecFlags.QuestLabelPrepend)
						local isDelve = option.name:find('%(Delve%)') ~= nil
						if isQuestFlagged or isDelve then
							C_GossipInfo.SelectOption(option.gossipOptionID)
							return
						end
					end
				end
			end
		end
	end

	local function DeferredComplete()
		completePending = false
		if IsShiftKeyDown() or InCombatLockdown() then return end
		if QuestRequiresGold() or QuestRequiresCurrency() then return end
		local choices = GetNumQuestChoices()
		if choices <= 1 then
			GetQuestReward(choices)
			return
		end
		local bestIndex, bestPrice = 1, 0
		for choiceIndex = 1, choices do
			local link = GetQuestItemLink('choice', choiceIndex)
			local itemID = link and tonumber(link:match('item:(%d+)'))
			local sellValue = itemID and select(11, C_Item.GetItemInfo(itemID)) or 0
			if sellValue > bestPrice then
				bestPrice = sellValue
				bestIndex = choiceIndex
			end
		end
		GetQuestReward(bestIndex)
	end

	local function OnQuestEvent(event, arg1)
		if IsShiftKeyDown() or InCombatLockdown() then return end

		if event == 'GOSSIP_SHOW' or event == 'QUEST_GREETING' then
			pendingGossipType = event == 'QUEST_GREETING' and 'greeting' or 'gossip'
			if not gossipPending then
				gossipPending = true
				C_Timer.After(0, DeferredGossip)
			end
		elseif event == 'QUEST_DETAIL' and WantAccept() then
			if not IsQuestLogFull() then AcceptQuest() end
		elseif event == 'QUEST_ACCEPT_CONFIRM' and WantAccept() then
			if not IsQuestLogFull() then
				ConfirmAcceptQuest()
				StaticPopup_Hide('QUEST_ACCEPT')
			end
		elseif event == 'QUEST_PROGRESS' and WantComplete() then
			if IsQuestCompletable() and not QuestRequiresGold() and not QuestRequiresCurrency() then
				CompleteQuest()
			end
		elseif event == 'QUEST_COMPLETE' and WantComplete() then
			if not completePending then
				completePending = true
				C_Timer.After(0, DeferredComplete)
			end
		elseif event == 'QUEST_AUTOCOMPLETE' and WantComplete() then
			local index = C_QuestLog.GetLogIndexForQuestID(arg1)
			local info = index and C_QuestLog.GetInfo(index)
			if info and info.isAutoComplete then
				C_QuestLog.SetSelectedQuest(arg1)
				ShowQuestComplete(arg1)
			end
		end
	end

	local questRegistered = false

	local function UpdateRegistration()
		if WantAccept() or WantComplete() then
			if not questRegistered then
				questRegistered = true
				for _, eventName in ipairs(questEvents) do
					BUI.Events:Register(eventName, 'Settings.Quest', OnQuestEvent)
				end
			end
		else
			if questRegistered then
				BUI.Events:UnregisterAll('Settings.Quest')
				questRegistered = false
			end
		end
	end

	local overlayCheckboxes = {}

	local function CreateOverlayCheckbox(parent, label, dbKey, tooltip)
		local checkbox = Controls.StampCheckbox(parent, label, false, function(checked)
			Settings.SetQuestAutomation(dbKey, checked)
		end, tooltip, 'compact')
		local frame = Widget.Unwrap(checkbox)
		frame.dbKey = dbKey
		return frame
	end

	local function SyncOverlay()
		local db = GetDB()
		for _, checkbox in ipairs(overlayCheckboxes) do
			checkbox:SetValue(db[checkbox.dbKey])
		end
		local questList = BUI.Skinning.TrackerList
		if questList then questList.SyncCog() end
	end

	local function CreateOverlay()
		local holder = CreateFrame('Frame', nil, ObjectiveTrackerFrame, 'BackdropTemplate')
		holder:SetHeight(Pixel.Scale(38))
		local contentInset = BUI.Skinning.AttachTrackerStrip(holder)

		local items = {
			{ 'Auto-accept', 'autoAcceptQuests', 'Accept quests and gossip options. Hold shift to skip.' },
			{ 'Auto-complete', 'autoCompleteQuests', 'Turn in quests, taking the best-value reward.' },
		}

		local previousCheckbox
		for _, item in ipairs(items) do
			local checkbox = CreateOverlayCheckbox(holder, item[1], item[2], item[3])
			if previousCheckbox then
				checkbox:SetPoint('LEFT', previousCheckbox.label, 'RIGHT', Pixel.Scale(14), 0)
			else
				checkbox:SetPoint('LEFT', holder, 'LEFT', contentInset, 0)
			end
			overlayCheckboxes[#overlayCheckboxes + 1] = checkbox
			previousCheckbox = checkbox
		end

		SyncOverlay()
	end

	BUI.Events:Once('PLAYER_ENTERING_WORLD', 'QuestOverlay', CreateOverlay)

	local function QuestToggle()
		UpdateRegistration()
		SyncOverlay()
	end
	Settings.ToggleAutoAcceptQuests = QuestToggle
	Settings.ToggleAutoCompleteQuests = QuestToggle

	function Settings.SetQuestAutomation(dbKey, enabled)
		GetDB()[dbKey] = enabled
		QuestToggle()
		local pageSync = Settings._pageToggles and Settings._pageToggles[dbKey]
		if pageSync then pageSync(enabled) end
	end

	BUI.Events:OnLogin('QuestOverlaySkin', function()
		local Skin = BUI.Skinning
		Skin.RegisterSkin('questoverlay', {
			name = 'Quest Auto Accept & Complete',
			description = 'Accept quests automatically and turn them in automatically, switched from the cog on the tracker, or from two checkboxes above it when the tracker skin is off.',
			icon = 'Interface\\Icons\\INV_Misc_Note_01',
		})
		Skin.OnToggle('questoverlay', Skin.PlaceTrackerStrip)
	end)
end

Settings.ToggleAutoAcceptParty = EventToggle('party', 'PARTY_INVITE_REQUEST', function(_, inviter, _, _, _, _, _, guid)
	if IsInLFGQueue() then return end
	if IsFriendly(inviter, guid) then
		AcceptGroup()
		StaticPopup_Hide('PARTY_INVITE')
	end
end)

local roleCheckHooked = false

Settings.ToggleAutoConfirmRole = function(_, enabled)
	if not enabled or roleCheckHooked then return end
	roleCheckHooked = true
	LFDRoleCheckPopupAcceptButton:HookScript('OnShow', function(self)
		if not BUI.GetDB().social.autoConfirmRole then return end
		self:Click()
	end)
end

Settings.ToggleEasyItemDestroy = EventToggle("destroy", "DELETE_ITEM_CONFIRM", function()
    StaticPopup1EditBox:Hide()
    StaticPopup1Button1:Enable()
end)

Settings.ToggleHideTalkingFrame = HideFrameToggle(TalkingHeadFrame)

Settings.ToggleHideRestedSleep = HideFrameToggle(PlayerFrame.PlayerFrameContent.PlayerFrameContentContextual.PlayerRestLoop)

Settings.ToggleHideZoneText = HideFrameToggle(ZoneTextFrame)

Settings.ToggleHideErrorMessages = function(_, enabled)
    if enabled then UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
    else UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE") end
end

Settings.ToggleCastOnKeyDown = CVarToggle("ActionButtonUseKeyDown")

function Settings.SetFCT(cvar, value)
    C_CVar.SetCVar(cvar, value)
    if C_CVar.GetCVarBool('enableFloatingCombatText') then
        C_CVar.SetCVar('enableFloatingCombatText', 0)
        C_CVar.SetCVar('enableFloatingCombatText', 1)
    end
    if CombatText_UpdateDisplayedMessages then CombatText_UpdateDisplayedMessages() end
end

local function ForceCurrentExpansion()
    if not BUI.GetDB().automation.ahCurrentExpansionOnly then return end
    g_auctionHouseFilters.filters[Enum.AuctionHouseFilter.CurrentExpansionOnly] = true
    AuctionHouseFrame.SearchBar:UpdateClearFiltersButton()
end

local function HookAuctionHouse()
    AuctionHouseFrame:HookScript('OnShow', ForceCurrentExpansion)
end

Settings.ToggleAHCurrentExpansion = function(_, enabled)
    if enabled and AuctionHouseFrame and AuctionHouseFrame:IsShown() then ForceCurrentExpansion() end
end

if C_AddOns.IsAddOnLoaded('Blizzard_AuctionHouseUI') then
    HookAuctionHouse()
else
    BUI.Events:Register('ADDON_LOADED', 'Settings.AHFilter', function(_, addon)
        if addon ~= 'Blizzard_AuctionHouseUI' then return end
        BUI.Events:Unregister('ADDON_LOADED', 'Settings.AHFilter')
        HookAuctionHouse()
    end)
end

function Settings.SetSpellQueueWindow(_, milliseconds)
    milliseconds = tonumber(milliseconds)
    if not milliseconds then return end
    C_CVar.SetCVar("SpellQueueWindow", tostring(math.max(0, math.min(400, milliseconds))))
end

Settings.ToggleFasterMovieSkip = function(_, enabled)
    local function hookSkip(frame, button)
        if enabled then
            if not AceHook.IsHooked(BUI, frame, "OnKeyUp") then
                AceHook.SecureHookScript(BUI, frame, "OnKeyUp", function(_, key)
                    if key == "ESCAPE" or key == "SPACE" or key == "ENTER" then button:Click() end
                end)
            end
            if not AceHook.IsHooked(BUI, frame, "OnShow") then
                AceHook.SecureHookScript(BUI, frame, "OnShow", function()
                    C_Timer.After(0, function() if frame:IsShown() then button:Click() end end)
                end)
            end
        else
            if AceHook.IsHooked(BUI, frame, "OnKeyUp") then AceHook.Unhook(BUI, frame, "OnKeyUp") end
            if AceHook.IsHooked(BUI, frame, "OnShow") then AceHook.Unhook(BUI, frame, "OnShow") end
        end
    end
    hookSkip(CinematicFrame, CinematicFrameCloseDialogConfirmButton)
    hookSkip(MovieFrame, MovieFrame.CloseDialog.ConfirmButton)
end

function Settings:Initialize()
    local db = BUI.GetDB()

    C_CVar.SetCVar("UberTooltips", "1")

    local toggles = {
        { db.automation, "fasterLooting", "ToggleFasterLooting" },
        { db.automation, "autoRepair", "ToggleAutoRepair" },
        { db.automation, "sellJunk", "ToggleSellJunk" },
        { db.automation, "autoKeystone", "ToggleAutoKeystone" },
        { db.automation, "autoDismount", "ToggleAutoDismount" },
        { db.automation, "castOnKeyDown", "ToggleCastOnKeyDown" },
        { db.automation, "autoAcceptQuests", "ToggleAutoAcceptQuests" },
        { db.automation, "autoCompleteQuests", "ToggleAutoCompleteQuests" },
        { db.social, "autoAcceptParty", "ToggleAutoAcceptParty" },
        { db.social, "autoConfirmRole", "ToggleAutoConfirmRole" },
        { db.interface, "easyItemDestroy", "ToggleEasyItemDestroy" },
        { db.interface, "hideTalkingFrame", "ToggleHideTalkingFrame" },
        { db.interface, "hideRestedSleep", "ToggleHideRestedSleep" },
        { db.interface, "hideZoneText", "ToggleHideZoneText" },
        { db.interface, "hideErrorMessages", "ToggleHideErrorMessages" },
        { db.interface, "fasterMovieSkip", "ToggleFasterMovieSkip" },
        { db.automation, "ahCurrentExpansionOnly", "ToggleAHCurrentExpansion" },
    }

    for _, toggle in ipairs(toggles) do
        local settingsTable, key, toggleName = toggle[1], toggle[2], toggle[3]
        Settings[toggleName](nil, settingsTable[key])
    end

    if db.automation.spellQueueWindow then
        Settings.SetSpellQueueWindow(nil, db.automation.spellQueueWindow)
    end
end

Settings.checkboxSections = {
    { header = "Looting", items = {
        { db = "automation", key = "fasterLooting", label = "Faster Looting", sub = "Takes everything the moment the loot opens", toggle = "ToggleFasterLooting" },
        { label = "Auto-Loot All", sub = "Loots everything without holding a key", cvar = "autoLootDefault" },
        { db = "automation", key = "sellJunk", label = "Auto-Sell Junk", sub = "Sells grey items when you open a vendor", toggle = "ToggleSellJunk" },
    }},
    { header = "Merchant", items = {
        { db = "automation", key = "autoRepair", label = "Auto-Repair", sub = "Repairs when you open a vendor who can", toggle = "ToggleAutoRepair" },
        { db = "automation", key = "autoRepairGuildFunds", label = "Use Guild Funds", sub = "Guild money first, then your own" },
        { db = "automation", key = "autoRepairShowSummary", label = "Show Repair Cost", sub = "Prints the cost in chat" },
    }},
    { header = "Questing", items = {
        { db = "automation", key = "autoAcceptQuests", label = "Auto-Accept & Gossip", sub = "Accepts quests and picks quest dialogue", toggle = "ToggleAutoAcceptQuests" },
        { db = "automation", key = "autoCompleteQuests", label = "Auto-Complete", sub = "Turns quests in and takes the reward that sells for the most", toggle = "ToggleAutoCompleteQuests" },
        { db = "interface", key = "fasterMovieSkip", label = "Skip Movies", sub = "Skips movies and cutscenes as they start", toggle = "ToggleFasterMovieSkip" },
    }},
    { header = "Casting", items = {
        { db = "automation", key = "castOnKeyDown", label = "Cast on Key Down", sub = "Cast when you press the key, not when you let go", fn = "ToggleCastOnKeyDown", cvarInit = "ActionButtonUseKeyDown" },
        { db = "automation", key = "autoKeystone", label = "Auto Keystone", sub = "Puts your key in the slot for you", toggle = "ToggleAutoKeystone" },
        { db = "automation", key = "autoDismount", label = "Skyriding Dismount on the Ground", sub = "Skyriding abilities dismount you while you are on the ground", toggle = "ToggleAutoDismount" },
        { type = "slider", db = "automation", key = "spellQueueWindow",  label = "Spell Queue (ms)", sub = "Queue the next spell this early", min = 0, max = 400, fn = "SetSpellQueueWindow", cvarInit = "SpellQueueWindow" },
    }},
    { header = "Combat Logging", items = {
        { db = "combatLogging", key = "enabled",         label = "Auto Combat Log", sub = "Starts and stops the log in the places you turn on below", fn = "RefreshCombatLogging" },
        { db = "combatLogging", key = "raids",           label = "Raids", sub = "Log raids", fn = "RefreshCombatLogging" },
        { db = "combatLogging", key = "mythicPlus",      label = "Mythic & Mythic+", sub = "Log Mythic dungeons and keys", fn = "RefreshCombatLogging" },
        { db = "combatLogging", key = "otherDungeons",   label = "Other Dungeons", sub = "Log every other dungeon difficulty", fn = "RefreshCombatLogging" },
        { db = "combatLogging", key = "delves",          label = "Delves", sub = "Log delves", fn = "RefreshCombatLogging" },
        { db = "combatLogging", key = "arenas",          label = "Arenas", sub = "Log arenas", fn = "RefreshCombatLogging" },
        { db = "combatLogging", key = "battlegrounds",   label = "Battlegrounds", sub = "Log battlegrounds", fn = "RefreshCombatLogging" },
        { db = "combatLogging", key = "advancedLogging", label = "Advanced Logging", sub = "Adds the extra detail log sites need", fn = "RefreshCombatLogging" },
        { db = "combatLogging", key = "chatMessage",     label = "Chat Alerts", sub = "Says in chat when logging starts and stops", fn = "RefreshCombatLogging" },
        { db = "combatLogging", key = "showIndicator",   label = "Logging Indicator", sub = "A small marker while the log runs", fn = "RefreshCombatLogging" },
        { type = "button", label = "Indicator Position", sub = "Unlock it, drag it into place, lock it again", buttonText = "Unlock / Lock", fn = "MoveCombatLogIndicator" },
    }},
    { header = "Target Combat Text", items = {
        { fct = true, cvar = "floatingCombatTextCombatDamage_v2",                label = "Damage Numbers", sub = "Your damage over the target" },
        { fct = true, cvar = "floatingCombatTextCombatHealing_v2",               label = "Healing Numbers", sub = "Your healing over the target" },
        { fct = true, cvar = "floatingCombatTextCombatLogPeriodicSpells_v2",     label = "Periodic Spells", sub = "Damage from your bleeds, poisons and other effects over time" },
        { fct = true, cvar = "floatingCombatTextPetMeleeDamage_v2",              label = "Pet Damage", sub = "Damage from your pets" },
        { fct = true, cvar = "floatingCombatTextCombatHealingAbsorbTarget_v2",   label = "Healing Absorbs", sub = "Shields you put on the target" },
        { fct = true, cvar = "floatingCombatTextCombatDamageDirectionalScale_v2", label = "Directional Damage", sub = "Numbers fly off in the direction of the hit" },
        { fct = true, type = "slider", cvar = "WorldTextScale_v2", label = "World Text Scale", sub = "Size of the floating numbers", min = 0.5, max = 2.5, step = 0.1 },
    }},
    { header = "Social", items = {
        { db = "social", key = "autoAcceptParty", label = "Auto-Accept Party", sub = "Accepts invites from Battle.net friends", toggle = "ToggleAutoAcceptParty" },
        { db = "social", key = "includeGuild", label = "Include Guild", sub = "Accepts invites from guild members too" },
        { db = "social", key = "autoConfirmRole", label = "Auto-Confirm Role", sub = "Confirms your role when your group queues", toggle = "ToggleAutoConfirmRole" },
    }},
    { header = "Interface", items = {
        { db = "interface", key = "easyItemDestroy", label = "Easy Item Destroy", sub = "Delete an item without typing DELETE", toggle = "ToggleEasyItemDestroy" },
        { db = "interface", key = "hideTalkingFrame", label = "Hide Talking Head", sub = "The talking portrait that pops up during quests", toggle = "ToggleHideTalkingFrame" },
        { db = "interface", key = "hideRestedSleep", label = "Hide Rested Zzz", sub = "The Zzz on Blizzard's player frame while you rest", toggle = "ToggleHideRestedSleep" },
        { db = "interface", key = "hideZoneText", label = "Hide Zone Text", sub = "The big zone name when you enter an area", toggle = "ToggleHideZoneText" },
        { db = "interface", key = "hideErrorMessages", label = "Hide Error Msgs", sub = 'Red text like "Not enough mana"', toggle = "ToggleHideErrorMessages" },
    }},
    { header = "Auction House", items = {
        { db = "automation", key = "ahCurrentExpansionOnly", label = "Current Expansion Only", sub = "Turns that filter on every time you open the auction house", toggle = "ToggleAHCurrentExpansion" },
        { db = "automation", key = "ahRestockPanel", label = "Recipes and Restock Panel", sub = "Your saved recipes and restock list beside the auction house", fn = "RefreshRestockPanel" },
    }},
}

function Settings.RefreshCombatLogging()
    BUI.CombatLogging.Refresh()
end

function Settings.RefreshRestockPanel()
    BUI.SavedRecipes.ApplyPanelSetting()
end

function Settings.MoveCombatLogIndicator()
    BUI.CombatLogging.ToggleAnchor()
end

BUI.Events:OnLogin("Settings", function() Settings:Initialize() end)
