local _, BUI = ...

local Pixel = BUI.Pixel
local Controls = BUI.BUILibClient.Controls
local Widget = BUI.BUILibClient.Widget
local Settings = BUI.Settings
local Events = BUI.Events
local Dispatcher = BUI.Dispatcher

local STRIP_HEIGHT = 38
local CHECKBOX_GAP = 14
local CHECKBOXES = {
	{ key = 'autoAcceptQuests', label = 'Auto-accept', tooltip = 'Accept quests and gossip options. Hold shift to skip.' },
	{ key = 'autoCompleteQuests', label = 'Auto-complete', tooltip = 'Turn in quests, taking the best-value reward.' },
}

local checkboxes = {}
-- the options page drops its switches in here so they follow the tracker cog
Settings.pageSwitches = {}

local function Accepts()
	return BUI.GetDB().automation.autoAcceptQuests
end

local function Completes()
	return BUI.GetDB().automation.autoCompleteQuests
end

local function Paused()
	return IsShiftKeyDown() or InCombatLockdown()
end

local function HasRoom()
	local _, count = C_QuestLog.GetNumQuestLogEntries()
	return count < C_QuestLog.GetMaxNumQuestsCanAccept()
end

-- crafting reagents count too
local function CostsSomething()
	if GetQuestMoneyToGet() > 0 or GetNumQuestCurrencies() > 0 then return true end
	for index = 1, GetNumQuestItems() do
		local itemID = select(6, GetQuestItemInfo('required', index))
		if itemID and select(17, C_Item.GetItemInfo(itemID)) then return true end
	end
	return false
end

local AnswerGreeting = Dispatcher.NewDelayed(function()
	if Paused() then return end
	if Completes() then
		for index = 1, GetNumActiveQuests() do
			local _, isComplete = GetActiveTitle(index)
			if isComplete then
				SelectActiveQuest(index)
				return
			end
		end
	end
	if Accepts() and HasRoom() and GetNumAvailableQuests() > 0 then SelectAvailableQuest(1) end
end, 0)

local function FinishFromGossip()
	for _, quest in ipairs(C_GossipInfo.GetActiveQuests()) do
		if quest.isComplete then
			C_GossipInfo.SelectActiveQuest(quest.questID)
			return true
		end
	end
	return false
end

local function PickQuestOption()
	for _, option in ipairs(C_GossipInfo.GetOptions()) do
		local isQuest = FlagsUtil.IsSet(option.flags, Enum.GossipOptionRecFlags.QuestLabelPrepend)
		if option.gossipOptionID and (isQuest or option.name:find('(Delve)', 1, true)) then
			C_GossipInfo.SelectOption(option.gossipOptionID)
			return
		end
	end
end

local AnswerGossip = Dispatcher.NewDelayed(function()
	if Paused() or Completes() and FinishFromGossip() or not Accepts() then return end
	local quest = C_GossipInfo.GetAvailableQuests()[1]
	if quest and HasRoom() then
		C_GossipInfo.SelectAvailableQuest(quest.questID)
		return
	end
	PickQuestOption()
end, 0)

local function BestReward(count)
	local best, bestPrice = 1, 0
	for index = 1, count do
		local link = GetQuestItemLink('choice', index)
		local itemID = link and link:match('item:(%d+)')
		local price = itemID and select(11, C_Item.GetItemInfo(tonumber(itemID))) or 0
		if price > bestPrice then best, bestPrice = index, price end
	end
	return best
end

local TakeReward = Dispatcher.NewDelayed(function()
	if Paused() or CostsSomething() then return end
	local count = GetNumQuestChoices()
	GetQuestReward(count > 1 and BestReward(count) or count)
end, 0)

local HANDLERS = {
	GOSSIP_SHOW = AnswerGossip,
	QUEST_GREETING = AnswerGreeting,
	QUEST_DETAIL = function()
		if not Accepts() or not HasRoom() then return end
		if QuestGetAutoAccept() then
			AcknowledgeAutoAcceptQuest()
		else
			AcceptQuest()
		end
	end,
	-- somebody in the group started an escort
	QUEST_ACCEPT_CONFIRM = function()
		if not Accepts() or not HasRoom() then return end
		ConfirmAcceptQuest()
		StaticPopup_Hide('QUEST_ACCEPT')
	end,
	QUEST_PROGRESS = function()
		if Completes() and IsQuestCompletable() and not CostsSomething() then CompleteQuest() end
	end,
	QUEST_COMPLETE = function()
		if Completes() then TakeReward() end
	end,
	QUEST_AUTOCOMPLETE = function(questID)
		if not Completes() then return end
		local index = C_QuestLog.GetLogIndexForQuestID(questID)
		local quest = index and C_QuestLog.GetInfo(index)
		if not quest or not quest.isAutoComplete then return end
		C_QuestLog.SetSelectedQuest(questID)
		ShowQuestComplete(questID)
	end,
}

local function OnQuestEvent(event, questID)
	if not Paused() then HANDLERS[event](questID) end
end

local function SyncSwitches()
	local automation = BUI.GetDB().automation
	for key, checkbox in pairs(checkboxes) do checkbox:SetValue(automation[key]) end
	BUI.Skinning.TrackerList.SyncCog()
end

function Settings.QuestAutomation()
	if Accepts() or Completes() then
		for event in pairs(HANDLERS) do Events:Register(event, 'Settings.Quest', OnQuestEvent) end
	else
		Events:UnregisterAll('Settings.Quest')
	end
	SyncSwitches()
end

function Settings.SetQuestAutomation(key, enabled)
	BUI.GetDB().automation[key] = enabled
	Settings.QuestAutomation()
	local Refresh = Settings.pageSwitches[key]
	if Refresh then Refresh() end
end

-- only there when the tracker skin is off, otherwise the cog has these
local function CreateStrip()
	local strip = CreateFrame('Frame', nil, ObjectiveTrackerFrame, 'BackdropTemplate')
	strip:SetHeight(Pixel.Scale(STRIP_HEIGHT))
	local inset = BUI.Skinning.AttachTrackerStrip(strip)

	local previous
	for _, item in ipairs(CHECKBOXES) do
		local checkbox = Widget.Unwrap(Controls.StampCheckbox(strip, item.label, false, function(checked)
			Settings.SetQuestAutomation(item.key, checked)
		end, item.tooltip, 'compact'))
		if previous then
			checkbox:SetPoint('LEFT', previous.label, 'RIGHT', Pixel.Scale(CHECKBOX_GAP), 0)
		else
			checkbox:SetPoint('LEFT', strip, 'LEFT', inset, 0)
		end
		checkboxes[item.key] = checkbox
		previous = checkbox
	end
	SyncSwitches()
end

Events:Once('PLAYER_ENTERING_WORLD', 'QuestOverlay', CreateStrip)

Events:OnLogin('QuestOverlaySkin', function()
	local Skin = BUI.Skinning
	Skin.RegisterSkin('questoverlay', {
		name = 'Quest Auto Accept & Complete',
		description = 'Accept quests automatically and turn them in automatically, switched from the cog on the tracker, or from two checkboxes above it when the tracker skin is off.',
		icon = 'Interface\\Icons\\INV_Misc_Note_01',
	})
	Skin.OnToggle('questoverlay', Skin.PlaceTrackerStrip)
end)
