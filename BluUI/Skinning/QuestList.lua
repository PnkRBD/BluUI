local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local IsSecret = BUI.Tools.IsSecretValue
local Scale = Pixel.Scale
local Tracker = Skin.Tracker

local PANEL = { pad = 10, strata = 'LOW', level = 5, x = -40, y = -260, width = 280, maxHeight = 720 }
local HEADER_HEIGHT = 30
local SECTION = { height = 28, labelLift = 6, arrowLift = 7 }
local ROW = { titleHeight = 16, top = 3, bottom = 6, inset = 21 }
local LINE = { height = 14, gap = 2, top = 3, tickSize = 10, tickGap = 13 }
local BAR = { gap = 4, height = 4 }
local FOLDED_BAR = { gap = 2, height = 2 }
local CARD = { pad = 9, gap = 6, step = 3, captionHeight = 14, titleHeight = 17, titleInset = 19, itemSize = 34, itemGap = 10 }
local GLYPH_SIZE = 12
local CHEVRON_SIZE = 10
local TEXT_GAP = 6
local OPEN_ROTATION = math.pi
local REFRESH_DELAY = 0.2

local CHEVRON_TEXTURE = BUILib.GetLibMedia('dropdown')
local FLAT_TEXTURE = 'Interface\\Buttons\\WHITE8X8'

-- our own small copies of these Blizzard icons, everything else is the atlas scaled down
local ICON_FOLDER = 'Interface\\AddOns\\BluUI\\Media\\Textures\\QuestIcons\\'
local ICON_CANVAS = 32
local OWN_ICONS = {
	['ui-questpoi-questnumber'] = true,
	['ui-questpoi-questnumber-supertracked'] = true,
	['ui-questpoirecurring-questnumber'] = true,
	['ui-questpoirecurring-questnumber-supertracked'] = true,
	['ui-questpoiimportant-questnumber'] = true,
	['ui-questpoiimportant-questnumber-supertracked'] = true,
	['ui-questpoiwrapper-questnumber'] = true,
	['ui-questpoiwrapper-questnumber-supertracked'] = true,
	['ui-questpoilegendary-questnumber'] = true,
	['ui-questpoilegendary-questnumber-supertracked'] = true,
	['quest-in-progress-icon-yellow'] = true,
	['quest-in-progress-icon-brown'] = true,
	['ui-questicon-turnin-normal'] = true,
	['ui-questpoirecurring-questbangturnin'] = true,
	['ui-questpoiimportant-questbangturnin'] = true,
	['ui-questpoiwrapper-questbangturnin'] = true,
	['ui-questpoilegendary-questbangturnin'] = true,
	['worldquest-questmarker-epic'] = true,
	['worldquest-questmarker-epic-supertracked'] = true,
	['bonus-objective-star'] = true,
}

local SECTION_ORDER = { 'campaign', 'quests', 'crafting' }
local SECTION_NAMES = { campaign = 'Campaign', quests = 'Quests', crafting = 'Crafting' }

local REFRESH_EVENTS = {
	'QUEST_LOG_UPDATE', 'QUEST_WATCH_LIST_CHANGED', 'QUEST_ACCEPTED', 'QUEST_REMOVED', 'QUEST_TURNED_IN',
	'QUEST_AUTOCOMPLETE', 'QUEST_POI_UPDATE', 'SUPER_TRACKING_CHANGED', 'TRACKED_RECIPE_UPDATE', 'ZONE_CHANGED',
}
local REAGENT_EVENTS = { 'BAG_UPDATE_DELAYED', 'CURRENCY_DISPLAY_UPDATE', 'GET_ITEM_INFO_RECEIVED' }
local SYNC_EVENTS = { 'PLAYER_ENTERING_WORLD', 'ZONE_CHANGED_NEW_AREA', 'SCENARIO_UPDATE', 'CHALLENGE_MODE_START' }

local List = Skin.TrackerList
List.enabled = false

local header, card, itemButton
local sections, rows, cogs = {}, {}, {}
local texts = {}
local openQuests = {}
local guests = {}
local writtenFont
local isFaded = false
-- edit mode is open: an empty list stays up, or there would be nothing to place
local isSampled = false
local isWaitingForItems, isWatchingReagents, isWatchingCooldown = false, false, false

local function ApplyFont(fontString, role)
	Pixel.ApplyFont(fontString, Tracker.FontSize(role), Tracker.FontPath(), Tracker.FontFlags())
	fontString:SetShadowOffset(0, 0)
end

local function ApplyFonts()
	local font = Tracker.FontPath() .. Tracker.FontSize('line') .. Tracker.FontFlags()
	if font == writtenFont then return false end
	writtenFont = font
	for fontString, role in pairs(texts) do ApplyFont(fontString, role) end
	return true
end

local function NewText(parent, role, justify)
	local text = parent:CreateFontString(nil, 'ARTWORK')
	text:SetJustifyH(justify or 'LEFT')
	text:SetWordWrap(false)
	ApplyFont(text, role)
	texts[text] = role
	return text
end

local function NewWrappedText(parent, role)
	local text = NewText(parent, role)
	text:SetWordWrap(true)
	text:SetJustifyV('TOP')
	return text
end

local function NewGlyph(parent, texture, size)
	local glyph = parent:CreateTexture(nil, 'ARTWORK')
	glyph:SetTexture(texture)
	glyph:SetSize(Scale(size), Scale(size))
	return glyph
end

local function NewBar(parent)
	local track = parent:CreateTexture(nil, 'ARTWORK')
	track:SetTexture(FLAT_TEXTURE)
	local fill = parent:CreateTexture(nil, 'ARTWORK', nil, 1)
	fill:SetTexture(FLAT_TEXTURE)
	fill:SetPoint('TOPLEFT', track, 'TOPLEFT', 0, 0)
	fill:SetPoint('BOTTOMLEFT', track, 'BOTTOMLEFT', 0, 0)
	return track, fill
end

local function SetColor(region, red, green, blue, alpha)
	if region.SetTextColor then
		region:SetTextColor(red, green, blue, alpha)
	else
		region:SetVertexColor(red, green, blue, alpha)
	end
end

local function PaintRole(region, role, alpha)
	local red, green, blue, roleAlpha = Painter.Color(role)
	SetColor(region, red, green, blue, alpha or roleAlpha or 1)
end

local function PaintText(region, key)
	SetColor(region, Tracker.TextColor(key))
end

local function PaintBar(owner)
	PaintRole(owner.track, 'skinBorder')
	PaintRole(owner.fill, 'accent')
end

local function FillBar(fill, width, fraction)
	fraction = math.clamp(fraction, 0, 1)
	fill:SetWidth(math.max(Pixel.PixelSize(1), width * fraction))
	fill:SetShown(fraction > 0)
end

local function NewGlyphButton(parent, texture, size)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(Scale(size + 6), Scale(size + 6))
	button.glyph = NewGlyph(button, texture, size)
	button.glyph:SetPoint('CENTER', 0, 0)
	PaintRole(button.glyph, 'skinLabel')
	button:SetScript('OnEnter', function() PaintRole(button.glyph, 'skinText') end)
	button:SetScript('OnLeave', function() PaintRole(button.glyph, 'skinLabel') end)
	return button
end

local function AddQuestIcon(owner)
	owner.glyph = NewGlyph(owner, nil, GLYPH_SIZE)
	owner.shape = owner:CreateTexture(nil, 'ARTWORK', nil, 1)
	owner.shape:SetPoint('CENTER', owner.glyph, 'CENTER', 0, 0)
	owner.mark = owner:CreateTexture(nil, 'ARTWORK', nil, 2)
	owner.mark:SetPoint('CENTER', owner.glyph, 'CENTER', 0, 0)
end

-- an even size, so the middle lands on a whole pixel
local function IconPixels(size)
	return Scale(math.floor(size * Tracker.QuestIconScale / 2 + 0.5) * 2)
end

local function ShowIconPart(texture, atlas)
	local name = atlas and atlas:lower()
	if OWN_ICONS[name] then
		texture:SetTexture(ICON_FOLDER .. name)
		texture:SetTexCoord(0, 1, 0, 1)
		texture:SetSize(Scale(ICON_CANVAS), Scale(ICON_CANVAS))
		texture:Show()
		return
	end

	local info = atlas and C_Texture.GetAtlasInfo(atlas)
	texture:SetShown(info ~= nil)
	if not info then return end
	texture:SetAtlas(atlas)
	texture:SetSize(IconPixels(info.width), IconPixels(info.height))
end

local function ShowQuestIcon(owner, entry, isFollowed)
	local isShown = Tracker.Settings().showQuestIcons ~= false
	local look = Tracker.Glyphs[entry.glyph]
	owner.glyph:SetShown(isShown and look ~= nil)
	if isShown and not look then
		local shape, mark = Tracker.QuestIconAtlases(entry.id, entry.ready, isFollowed)
		ShowIconPart(owner.shape, shape)
		ShowIconPart(owner.mark, mark)
		return
	end

	owner.shape:Hide()
	owner.mark:Hide()
	if not isShown then return end
	owner.glyph:SetTexture(look.texture)
	owner.glyph:SetVertexColor(unpack(look.color))
end

local function AddLine(entry, text, countText, have, need, isDone)
	local line = { text = text, countText = countText, have = have, need = need, done = isDone and true or false }
	table.insert(entry.lines, line)
	return line
end

local function AddObjective(entry, objective)
	local text = objective.text
	if not text or IsSecret(text) or text == '' then return end

	local countText, rest = Tracker.SplitCount(text)
	if objective.type == 'progressbar' then
		entry.percent = GetQuestProgressBarPercent(entry.id) or 0
		AddLine(entry, rest or text, math.floor(entry.percent) .. '%', entry.percent, 100, objective.finished)
		return
	end

	local have, need = objective.numFulfilled, objective.numRequired
	if type(have) ~= 'number' or type(need) ~= 'number' or IsSecret(have) or IsSecret(need) or need <= 0 then
		have, need = objective.finished and 1 or 0, 1
	end
	AddLine(entry, rest or text, countText, have, need, objective.finished)
end

local function QuestLogInfo(questID)
	local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
	return logIndex and C_QuestLog.GetInfo(logIndex), logIndex
end

local function QuestTitle(questID, info)
	if info and info.title and info.title ~= '' then return info.title end
	local title = C_QuestLog.GetTitleForQuestID(questID)
	if title and title ~= '' then return title end
	return (C_TaskQuest.GetQuestInfoByQuestID(questID))
end

local function QuestEntry(questID)
	local info, logIndex = QuestLogInfo(questID)
	local title = QuestTitle(questID, info)
	if not title then return nil end

	local isCampaign = info and (info.campaignID or 0) ~= 0
	local entry = {
		kind = 'quest',
		key = 'quest' .. questID,
		id = questID,
		logIndex = logIndex,
		title = title,
		section = isCampaign and 'campaign' or 'quests',
		glyph = isCampaign and 'campaign' or 'none',
		ready = C_QuestLog.IsComplete(questID),
		failed = C_QuestLog.IsFailed(questID),
		autoComplete = info and info.isAutoComplete,
		lines = {},
	}
	for _, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do AddObjective(entry, objective) end
	if entry.ready then AddLine(entry, entry.autoComplete and QUEST_WATCH_CLICK_TO_COMPLETE or QUEST_WATCH_QUEST_READY, nil, 1, 1, true) end
	if entry.failed then AddLine(entry, FAILED, nil, 0, 1, false).failed = true end
	return entry
end

local function OfferEntry(questID)
	local title = QuestTitle(questID) or QUEST_WATCH_POPUP_CLICK_TO_VIEW
	local entry = { kind = 'offer', key = 'offer' .. questID, id = questID, title = title, section = 'quests', glyph = 'none', lines = {} }
	AddLine(entry, QUEST_WATCH_POPUP_CLICK_TO_VIEW, nil, 0, 1, false)
	return entry
end

local function ReagentName(slot)
	if not ProfessionsUtil.IsReagentSlotBasicRequired(slot) then return slot.slotInfo and slot.slotInfo.slotText end

	local reagent = slot.reagents[1]
	if reagent.itemID then
		local name = C_Item.GetItemNameByID(reagent.itemID)
		if not name then
			C_Item.RequestLoadItemDataByID(reagent.itemID)
			isWaitingForItems = true
		end
		return name
	end
	local currency = reagent.currencyID and C_CurrencyInfo.GetCurrencyInfo(reagent.currencyID)
	return currency and currency.name
end

local function AddReagent(entry, slot)
	local name = ReagentName(slot)
	if not name then return end

	local reagent = slot.reagents[1]
	if slot:IsVariableQuantityReagent(reagent) then
		local minimum, maximum = slot:GetVariableQuantityRange(reagent)
		AddLine(entry, name, minimum .. '-' .. maximum, 0, 1, false)
		return
	end
	local need = slot:GetQuantityRequired(reagent)
	local have = ProfessionsUtil.AccumulateReagentsInPossession(slot.reagents)
	AddLine(entry, name, have .. '/' .. need, have, need, have >= need)
end

local function RequiredSlots(schematic)
	local slots = {}
	for _, slot in ipairs(schematic.reagentSlotSchematics) do
		if ProfessionsUtil.IsReagentSlotRequired(slot) then
			table.insert(slots, ProfessionsUtil.IsReagentSlotModifyingRequired(slot) and 1 or #slots + 1, slot)
		end
	end
	return slots
end

local function RecipeEntry(recipeID, isRecraft)
	local schematic = ProfessionsUtil.GetRecipeSchematic(recipeID, isRecraft)
	if not schematic.name then return nil end

	local entry = {
		kind = 'recipe',
		key = (isRecraft and 'recraft' or 'recipe') .. recipeID,
		id = recipeID,
		recraft = isRecraft,
		title = isRecraft and PROFESSIONS_CRAFTING_FORM_RECRAFTING_HEADER:format(schematic.name) or schematic.name,
		section = 'crafting',
		glyph = 'recipe',
		lines = {},
	}
	for _, slot in ipairs(RequiredSlots(schematic)) do AddReagent(entry, slot) end
	return entry
end

local function WatchedQuests()
	local callings, pinned, others = {}, {}, {}
	for watchIndex = 1, C_QuestLog.GetNumQuestWatches() do
		local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(watchIndex)
		if questID then
			local info = QuestLogInfo(questID)
			if C_QuestLog.IsQuestCalling(questID) then
				table.insert(callings, questID)
			elseif info and info.overridesSortOrder then
				table.insert(pinned, questID)
			else
				table.insert(others, questID)
			end
		end
	end
	tAppendAll(callings, pinned)
	tAppendAll(callings, others)
	return callings
end

-- the followed quest comes back on its own, it goes in the card on top
local function CollectEntries()
	local found = { campaign = {}, quests = {}, crafting = {} }
	local focusID = C_SuperTrack.GetSuperTrackedQuestID() or 0
	local focus
	local seen = {}

	local function AddQuest(questID, NewEntry)
		if not questID or seen[questID] then return end
		seen[questID] = true
		local entry = NewEntry(questID)
		if not entry then return end
		if questID == focusID then
			focus = entry
		else
			table.insert(found[entry.section], entry)
		end
	end

	for index = 1, GetNumAutoQuestPopUps() do
		local questID, popUpType = GetAutoQuestPopUp(index)
		if popUpType == 'OFFER' then AddQuest(questID, OfferEntry) end
	end
	for _, questID in ipairs(WatchedQuests()) do AddQuest(questID, QuestEntry) end
	for index = 1, C_QuestLog.GetNumWorldQuestWatches() do AddQuest(C_QuestLog.GetQuestIDForWorldQuestWatchIndex(index), QuestEntry) end
	for _, questID in ipairs(GetTasksTable()) do
		if GetTaskInfo(questID) then AddQuest(questID, QuestEntry) end
	end
	if focusID ~= 0 then AddQuest(focusID, QuestEntry) end

	for _, isRecraft in ipairs({ false, true }) do
		for _, recipeID in ipairs(C_TradeSkillUI.GetRecipesTracked(isRecraft)) do
			table.insert(found.crafting, RecipeEntry(recipeID, isRecraft))
		end
	end
	return found, focus
end

local function CountDone(lines)
	local count = 0
	for _, line in ipairs(lines) do
		if line.done then count = count + 1 end
	end
	return count
end

local function Summary(entry)
	if entry.kind == 'offer' then return NEW end
	if entry.ready then return COMPLETE end
	if entry.failed then return FAILED end
	if entry.percent then return math.floor(entry.percent) .. '%' end

	local lines = entry.lines
	if #lines == 0 then return '' end
	if #lines == 1 then return lines[1].have .. '/' .. lines[1].need end
	return CountDone(lines) .. ' of ' .. #lines
end

local function Progress(entry)
	if entry.ready then return 1 end
	if entry.percent then return entry.percent / 100 end

	local lines = entry.lines
	if #lines == 0 then return 0 end
	if entry.kind == 'recipe' then return CountDone(lines) / #lines end

	local have, need = 0, 0
	for _, line in ipairs(lines) do
		have = have + math.min(line.have, line.need)
		need = need + line.need
	end
	return have / need
end

local function CurrentLine(entry)
	for _, line in ipairs(entry.lines) do
		if not line.done then return line end
	end
	return entry.lines[#entry.lines]
end

local function OpenQuest(questID)
	if not InCombatLockdown() then QuestMapFrame_OpenToQuestDetails(questID) end
end

local function StopTracking(entry)
	if entry.kind == 'recipe' then
		C_TradeSkillUI.SetRecipeTracked(entry.id, false, entry.recraft)
	elseif C_QuestLog.IsWorldQuest(entry.id) then
		C_QuestLog.RemoveWorldQuestWatch(entry.id)
	elseif QuestUtil.CanRemoveQuestWatch() then
		C_QuestLog.RemoveQuestWatch(entry.id)
	end
end

local function ShowEntryMenu(owner, entry)
	local items = { { title = entry.title } }
	if entry.kind == 'quest' then
		local isFollowed = C_SuperTrack.GetSuperTrackedQuestID() == entry.id
		table.insert(items, { text = isFollowed and 'Stop following' or 'Follow', callback = function()
			C_SuperTrack.SetSuperTrackedQuestID(isFollowed and 0 or entry.id)
		end })
		table.insert(items, { text = 'Show on map', callback = function() OpenQuest(entry.id) end })
	end
	if entry.kind ~= 'offer' then
		table.insert(items, { text = 'Stop tracking', callback = function() StopTracking(entry) end })
	end
	Skin.ContextMenu(items, { width = 180, anchor = owner, point = 'TOPRIGHT', relPt = 'TOPLEFT', offsetX = -4, surface = 'secondary' })
end

local function IsFolded()
	return Tracker.Settings().listQuestView == 'folded'
end

-- same order as Blizzard's tracker: menu, chat link, untrack, take it or hand it in, and only then open it
local function OnEntryClick(owner, mouseButton)
	local entry = owner.entry
	if not entry then return end
	if mouseButton == 'RightButton' then return ShowEntryMenu(owner, entry) end
	if entry.kind ~= 'recipe' and IsModifiedClick('CHATLINK') and ChatFrameUtil.TryInsertQuestLinkForQuestID(entry.id) then return end
	if entry.kind ~= 'offer' and IsModifiedClick('QUESTWATCHTOGGLE') then return StopTracking(entry) end

	if entry.kind == 'offer' then
		ShowQuestOffer(entry.id)
		RemoveAutoQuestPopUp(entry.id)
	elseif entry.kind == 'quest' and entry.ready and entry.autoComplete then
		RemoveAutoQuestPopUp(entry.id)
		ShowQuestComplete(entry.id)
	elseif owner ~= card and IsFolded() then
		openQuests[entry.key] = not openQuests[entry.key]
		List.Refresh()
	elseif entry.kind == 'quest' then
		OpenQuest(entry.id)
	end
end

local function ShowEntryTip(owner)
	local entry = owner.entry
	if entry and entry.kind == 'quest' then Tracker.ShowQuestTip(owner, entry.id, Scale(PANEL.pad)) end
end

local function OnRowEnter(row)
	if row.entry then PaintText(row.title, 'hover') end
	ShowEntryTip(row)
end

local function OnRowLeave(row)
	Tracker.HideTip()
	if row.entry then PaintText(row.title, row.entry.ready and 'ready' or 'title') end
end

local function AutomationItem(text, key)
	local isOn = BUI.GetDB().automation[key] == true
	return { text = text, checked = isOn, callback = function() BUI.Settings.SetQuestAutomation(key, not isOn) end }
end

local function OpenOptions()
	if not BUI.PageEngine.EnsureLoaded() then return end
	BUI.PageEngine.Show()
	BUI.PageEngine.NavigateToID('objectivetracker')
end

local function SetQuestView(view)
	Tracker.Settings().listQuestView = view
	List.Refresh()
end

local function ShowCogMenu(anchor)
	local items = {}
	if List.enabled then
		tAppendAll(items, {
			{ title = 'Quests' },
			{ text = 'Show every objective', checked = not IsFolded(), callback = function() SetQuestView('full') end },
			{ text = 'Fold each quest', checked = IsFolded(), callback = function() SetQuestView('folded') end },
			{ separator = true },
		})
	end
	if Skin.IsSkinEnabled('questoverlay') then
		tAppendAll(items, {
			{ title = 'Quest givers' },
			AutomationItem('Auto-accept', 'autoAcceptQuests'),
			AutomationItem('Auto-complete', 'autoCompleteQuests'),
			{ separator = true },
		})
	end
	table.insert(items, { text = 'Options', callback = OpenOptions })
	Skin.ContextMenu(items, { width = 180, anchor = anchor, point = 'TOPLEFT', relPt = 'BOTTOMLEFT', offsetY = -4, surface = 'secondary' })
end

function List.SyncCog()
	local automation = BUI.GetDB().automation
	local isOn = automation.autoAcceptQuests == true or automation.autoCompleteQuests == true
	for _, cog in ipairs(cogs) do
		cog.dot:SetShown(Skin.IsSkinEnabled('questoverlay') and isOn)
		PaintRole(cog.dot, 'accent')
	end
end

function List.NewCog(parent, title)
	local cog = NewGlyphButton(parent, BUILib.GetLibMedia('cog'), 12)
	cog:SetPoint('LEFT', title, 'RIGHT', Scale(TEXT_GAP - 3), 0)
	cog:SetScript('OnClick', ShowCogMenu)
	cog.dot = NewGlyph(cog, BUILib.GetLibMedia('disc'), 5)
	cog.dot:SetPoint('CENTER', cog.glyph, 'TOPRIGHT', 0, 0)
	table.insert(cogs, cog)
	List.SyncCog()
	return cog
end

local function UpdateItemCooldown()
	if not itemButton:IsShown() then return end
	local start, duration, enable = GetQuestLogSpecialItemCooldown(itemButton.logIndex)
	if start then CooldownFrame_Set(itemButton.cooldown, start, duration, enable) end
end

local function WatchItemCooldown(isWanted)
	if isWanted == isWatchingCooldown then return end
	isWatchingCooldown = isWanted
	if isWanted then
		BUI.Events:Register('BAG_UPDATE_COOLDOWN', 'QuestList.ItemCooldown', UpdateItemCooldown)
	else
		BUI.Events:Unregister('BAG_UPDATE_COOLDOWN', 'QuestList.ItemCooldown')
	end
end

local function ShowItemTip()
	GameTooltip:SetOwner(itemButton, 'ANCHOR_LEFT')
	GameTooltip:SetQuestLogSpecialItem(itemButton.logIndex)
	GameTooltip:Show()
end

local function CreateItemButton()
	itemButton = CreateFrame('Button', 'BUI_QuestListItemButton', UIParent, 'SecureActionButtonTemplate')
	itemButton:SetAttribute('type', 'item')
	itemButton:RegisterForClicks('AnyUp', 'AnyDown')
	itemButton:SetFrameStrata('MEDIUM')
	itemButton:SetSize(Scale(CARD.itemSize - 2), Scale(CARD.itemSize - 2))

	itemButton.icon = itemButton:CreateTexture(nil, 'ARTWORK')
	itemButton.icon:SetAllPoints(itemButton)
	Skin.CropIcon(itemButton.icon)
	itemButton.cooldown = CreateFrame('Cooldown', nil, itemButton, 'CooldownFrameTemplate')
	itemButton.cooldown:SetAllPoints(itemButton)

	local highlight = itemButton:CreateTexture(nil, 'HIGHLIGHT')
	highlight:SetAllPoints(itemButton)
	highlight:SetColorTexture(1, 1, 1, 0.15)

	itemButton:SetScript('OnEnter', ShowItemTip)
	itemButton:SetScript('OnLeave', GameTooltip_Hide)
	itemButton:Hide()
end

-- secure button, it can't be touched in combat
local function PlaceItem()
	if InCombatLockdown() then return BUI.Events:AfterCombat(PlaceItem, 'QuestList.Item') end

	local isVisible = List.enabled and not isFaded and not BUI.Visibility.InPetBattle()
	local logIndex = isVisible and card:IsShown() and card.entry and card.entry.logIndex
	local link, texture
	if logIndex then link, texture = GetQuestLogSpecialItemInfo(logIndex) end
	if not link then
		if itemButton then itemButton:Hide() end
		return WatchItemCooldown(false)
	end

	if not itemButton then CreateItemButton() end
	local left, top = card.itemSlot:GetLeft(), card.itemSlot:GetTop()
	if not left or not top then return end

	local inset = Pixel.PixelSize(1)
	itemButton:SetAttribute('item', link)
	itemButton.logIndex = logIndex
	itemButton.icon:SetTexture(texture)
	itemButton:ClearAllPoints()
	itemButton:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left + inset, top - inset)
	itemButton:Show()
	WatchItemCooldown(true)
	UpdateItemCooldown()
end

local function StopMoving()
	local panel = List.panel
	panel:StopMovingOrSizing()
	local position = Tracker.Settings().listPosition
	position.x = panel:GetRight() - UIParent:GetRight()
	position.y = panel:GetTop() - UIParent:GetTop()
	List.Place()
end

local function ToggleList()
	local settings = Tracker.Settings()
	settings.listCollapsed = not settings.listCollapsed or nil
	List.Refresh()
end

local function ToggleSection(key)
	local settings = Tracker.Settings()
	settings.listClosedSections = settings.listClosedSections or {}
	settings.listClosedSections[key] = not settings.listClosedSections[key] or nil
	List.Refresh()
end

local function BuildHeader(panel)
	header = CreateFrame('Button', nil, panel)
	header:SetHeight(Scale(HEADER_HEIGHT))
	header:SetPoint('TOPLEFT', panel, 'TOPLEFT', 0, 0)
	header:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', 0, 0)
	header:RegisterForDrag('LeftButton')
	header:SetScript('OnDragStart', function() panel:StartMoving() end)
	header:SetScript('OnDragStop', StopMoving)

	header.title = NewText(header, 'header')
	header.title:SetPoint('LEFT', header, 'LEFT', Scale(PANEL.pad), 0)
	header.title:SetText('Objectives')

	header.collapse = NewGlyphButton(header, CHEVRON_TEXTURE, CHEVRON_SIZE)
	header.collapse:SetPoint('RIGHT', header, 'RIGHT', -Scale(PANEL.pad - 3), 0)
	header.collapse:SetScript('OnClick', ToggleList)
	List.NewCog(header, header.title)
end

local function BuildCard(panel)
	card = CreateFrame('Button', nil, panel, 'BackdropTemplate')
	card:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	Pixel.SetTemplate(card, 0, 0, 0, 0, 0, 0, 0, 0, 1)

	card.caption = NewText(card, 'caption')
	card.caption:SetPoint('TOPLEFT', card, 'TOPLEFT', Scale(CARD.pad), -Scale(CARD.pad))
	card.caption:SetText('Following')

	AddQuestIcon(card)
	card.title = NewText(card, 'header')
	card.line = NewText(card, 'line')
	card.lineCount = NewText(card, 'line', 'RIGHT')
	card.track, card.fill = NewBar(card)

	card.itemSlot = card:CreateTexture(nil, 'BACKGROUND', nil, 1)
	card.itemSlot:SetSize(Scale(CARD.itemSize), Scale(CARD.itemSize))
	card.itemSlot:SetPoint('RIGHT', card, 'RIGHT', -Scale(CARD.pad), 0)
	card.itemSlot:SetTexture(FLAT_TEXTURE)

	card:SetScript('OnClick', OnEntryClick)
	card:SetScript('OnEnter', ShowEntryTip)
	card:SetScript('OnLeave', Tracker.HideTip)
end

local function BuildSection(panel, key)
	local section = CreateFrame('Button', nil, panel)
	section:SetHeight(Scale(SECTION.height))

	section.rule = section:CreateTexture(nil, 'ARTWORK')
	section.rule:SetTexture(FLAT_TEXTURE)
	section.rule:SetHeight(Pixel.PixelSize(1))
	section.rule:SetPoint('TOPLEFT', section, 'TOPLEFT', 0, 0)
	section.rule:SetPoint('TOPRIGHT', section, 'TOPRIGHT', 0, 0)

	section.label = NewText(section, 'line')
	section.label:SetPoint('BOTTOMLEFT', section, 'BOTTOMLEFT', 0, Scale(SECTION.labelLift))
	section.label:SetText(SECTION_NAMES[key])
	section.count = NewText(section, 'line')
	section.count:SetPoint('LEFT', section.label, 'RIGHT', Scale(TEXT_GAP), 0)

	section.arrow = NewGlyph(section, CHEVRON_TEXTURE, CHEVRON_SIZE)
	section.arrow:SetPoint('RIGHT', section, 'BOTTOMRIGHT', 0, Scale(SECTION.labelLift + SECTION.arrowLift))
	section:SetScript('OnClick', function() ToggleSection(key) end)
	sections[key] = section
end

local function BuildPanel()
	local panel = CreateFrame('Frame', 'BUI_QuestList', UIParent, 'BackdropTemplate')
	panel:SetFrameStrata(PANEL.strata)
	panel:SetFrameLevel(PANEL.level)
	panel:SetClampedToScreen(true)
	panel:SetMovable(true)
	panel:SetClipsChildren(true)
	Pixel.SetTemplate(panel, 0, 0, 0, 0, 0, 0, 0, 0, 1)
	panel:Hide()
	List.panel = panel

	BuildHeader(panel)
	BuildCard(panel)
	for _, key in ipairs(SECTION_ORDER) do BuildSection(panel, key) end
end

local function GetRow(index)
	if rows[index] then return rows[index] end

	local row = CreateFrame('Button', nil, List.panel)
	row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	row.lines = {}

	AddQuestIcon(row)
	row.glyph:SetPoint('TOPLEFT', row, 'TOPLEFT', 0, -Scale(ROW.top + (ROW.titleHeight - GLYPH_SIZE) / 2))
	row.arrow = NewGlyph(row, CHEVRON_TEXTURE, CHEVRON_SIZE)
	row.arrow:SetPoint('RIGHT', row, 'TOPRIGHT', 0, -Scale(ROW.top + ROW.titleHeight / 2))
	row.summary = NewText(row, 'line', 'RIGHT')
	row.summary:SetPoint('RIGHT', row.arrow, 'LEFT', -Scale(TEXT_GAP), 0)
	row.title = NewWrappedText(row, 'title')
	row.track, row.fill = NewBar(row)

	row:SetScript('OnClick', OnEntryClick)
	row:SetScript('OnEnter', OnRowEnter)
	row:SetScript('OnLeave', OnRowLeave)
	rows[index] = row
	return row
end

local function GetLine(row, index)
	if not row.lines[index] then
		row.lines[index] = {
			count = NewText(row, 'line', 'RIGHT'),
			text = NewWrappedText(row, 'line'),
			tick = NewGlyph(row, BUILib.GetLibMedia('check'), LINE.tickSize),
		}
	end
	return row.lines[index]
end

local function HideLinesFrom(row, first)
	for index = first, #row.lines do
		local line = row.lines[index]
		line.count:Hide()
		line.text:Hide()
		line.tick:Hide()
	end
end

local function PaintLine(line)
	local data = line.data
	if data.done then
		PaintText(line.text, 'completed')
		PaintText(line.count, 'completed')
		PaintText(line.tick, 'completed')
	else
		PaintText(line.text, data.failed and 'timeLeft' or 'objective')
		PaintRole(line.count, 'skinLabel')
	end
end

local function PaintSummary(row)
	local entry = row.entry
	if entry.ready or entry.kind == 'offer' then
		PaintText(row.summary, 'completed')
	elseif entry.failed then
		PaintText(row.summary, 'timeLeft')
	else
		PaintRole(row.summary, 'skinLabel')
	end
	PaintRole(row.arrow, 'skinLabel', 0.8)
end

local function PaintTitle(row)
	local key = row.entry.ready and 'ready' or 'title'
	PaintText(row.title, row:IsMouseOver() and 'hover' or key)
end

local function PaintRow(row)
	PaintTitle(row)
	if row.summary:IsShown() then PaintSummary(row) end
	if row.track:IsShown() then PaintBar(row) end
	for _, line in ipairs(row.lines) do
		if line.text:IsShown() then PaintLine(line) end
	end
end

local function PaintCard()
	card:SetBackdropColor(Painter.Color('secondary'))
	card:SetBackdropBorderColor(Painter.Color('skinBorder'))
	PaintRole(card.caption, 'skinLabel')
	PaintText(card.title, 'title')
	PaintText(card.line, 'objective')
	PaintRole(card.lineCount, 'skinLabel')
	PaintBar(card)
	PaintRole(card.itemSlot, 'skinBorder')
end

local function PaintSection(section)
	section.rule:SetVertexColor(Tracker.PanelColor('separatorColor', 'skinLine'))
	PaintRole(section.label, 'skinLabel')
	PaintRole(section.count, 'skinLabel', 0.7)
	PaintRole(section.arrow, 'skinLabel')
end

-- how far down the first line starts to sit in the middle of its slot
local function FirstLineInset(text, slotHeight)
	local _, fontHeight = text:GetFont()
	return fontHeight and math.max(0, (slotHeight - fontHeight) / 2) or 0
end

local function FillLine(row, line, data, top, width)
	local inset = FirstLineInset(line.text, Scale(LINE.height))
	local left = Scale(ROW.inset + (data.done and LINE.tickGap or 0))
	line.data = data

	line.count:ClearAllPoints()
	line.count:SetPoint('TOPRIGHT', row, 'TOPRIGHT', 0, -(top + inset))
	line.count:SetText(data.countText or '')
	line.count:Show()
	local countRoom = data.countText and line.count:GetStringWidth() + Scale(TEXT_GAP) or 0

	line.text:SetWordWrap(Tracker.Settings().singleLineObjectives ~= true)
	line.text:ClearAllPoints()
	line.text:SetPoint('TOPLEFT', row, 'TOPLEFT', left, -(top + inset))
	line.text:SetWidth(math.max(1, width - left - countRoom))
	line.text:SetText(data.text)
	line.text:Show()

	line.tick:ClearAllPoints()
	line.tick:SetPoint('LEFT', row, 'TOPLEFT', Scale(ROW.inset), -(top + Scale(LINE.height) / 2))
	line.tick:SetShown(data.done)
	PaintLine(line)
	return math.max(Scale(LINE.height), line.text:GetStringHeight() + inset * 2)
end

local function FillLines(row, top, width, isOpen)
	local lines = row.entry.lines
	if not isOpen or #lines == 0 then
		HideLinesFrom(row, 1)
		return 0
	end

	local height = Scale(LINE.top)
	for index, data in ipairs(lines) do
		if index > 1 then height = height + Scale(LINE.gap) end
		height = height + FillLine(row, GetLine(row, index), data, top + height, width)
	end
	HideLinesFrom(row, #lines + 1)
	return height
end

local function FillSummary(row, isFolded, isOpen)
	row.summary:SetShown(isFolded)
	row.arrow:SetShown(isFolded)
	if not isFolded then return 0 end

	row.summary:SetText(Summary(row.entry))
	row.arrow:SetRotation(isOpen and OPEN_ROTATION or 0)
	PaintSummary(row)
	return row.summary:GetStringWidth() + Scale(TEXT_GAP * 2 + CHEVRON_SIZE)
end

local function FillTitle(row, width, isFolded)
	local title = row.title
	local inset = FirstLineInset(title, Scale(ROW.titleHeight))
	title:ClearAllPoints()
	title:SetPoint('TOPLEFT', row, 'TOPLEFT', Scale(ROW.inset), -(Scale(ROW.top) + inset))
	title:SetWidth(width)
	title:SetWordWrap(not isFolded and Tracker.Settings().singleLineTitles ~= true)
	title:SetText(row.entry.title)
	PaintTitle(row)
	return math.max(Scale(ROW.titleHeight), title:GetStringHeight() + inset * 2)
end

local function PlaceBar(row, size, top, width)
	local offset = -(top + Scale(size.gap))
	row.track:ClearAllPoints()
	row.track:SetPoint('TOPLEFT', row, 'TOPLEFT', Scale(ROW.inset), offset)
	row.track:SetPoint('TOPRIGHT', row, 'TOPRIGHT', 0, offset)
	row.track:SetHeight(Scale(size.height))
	row.track:Show()
	PaintBar(row)
	FillBar(row.fill, width - Scale(ROW.inset), Progress(row.entry))
	return Scale(size.gap + size.height)
end

-- folded quests keep the bar right under the title, open ones only have one for a percentage
local function FillRow(row, entry, width)
	row.entry = entry
	local isFolded = IsFolded()
	local isOpen = not isFolded or openQuests[entry.key] == true
	ShowQuestIcon(row, entry, false)

	local summaryWidth = FillSummary(row, isFolded, isOpen)
	local top = Scale(ROW.top) + FillTitle(row, width - Scale(ROW.inset) - summaryWidth, isFolded)
	if isFolded then top = top + PlaceBar(row, FOLDED_BAR, top, width) end
	top = top + FillLines(row, top, width, isOpen)
	if isFolded then return top + Scale(ROW.bottom) end

	if entry.percent then
		top = top + PlaceBar(row, BAR, top, width)
	else
		row.track:Hide()
		row.fill:Hide()
	end
	return top + Scale(ROW.bottom)
end

local function FillCard(entry, width)
	card.entry = entry
	local hasItem = entry.logIndex and GetQuestLogSpecialItemInfo(entry.logIndex) ~= nil
	local pad = Scale(CARD.pad)
	local inner = width - Scale(CARD.pad * 2) - (hasItem and Scale(CARD.itemSize + CARD.itemGap) or 0)
	local current = CurrentLine(entry)
	ShowQuestIcon(card, entry, true)

	local top = Scale(CARD.pad + CARD.captionHeight + CARD.step)
	card.glyph:ClearAllPoints()
	card.glyph:SetPoint('TOPLEFT', card, 'TOPLEFT', pad, -(top + Scale((CARD.titleHeight - GLYPH_SIZE) / 2)))
	card.title:ClearAllPoints()
	card.title:SetPoint('TOPLEFT', card, 'TOPLEFT', Scale(CARD.pad + CARD.titleInset), -top)
	card.title:SetSize(inner - Scale(CARD.titleInset), Scale(CARD.titleHeight))
	card.title:SetText(entry.title)

	top = top + Scale(CARD.titleHeight + CARD.step)
	card.lineCount:ClearAllPoints()
	card.lineCount:SetPoint('TOPRIGHT', card, 'TOPLEFT', pad + inner, -top)
	card.lineCount:SetHeight(Scale(LINE.height))
	card.lineCount:SetText(current and current.countText or '')
	card.line:ClearAllPoints()
	card.line:SetPoint('TOPLEFT', card, 'TOPLEFT', pad, -top)
	card.line:SetPoint('RIGHT', card.lineCount, 'LEFT', -Scale(TEXT_GAP), 0)
	card.line:SetHeight(Scale(LINE.height))
	card.line:SetText(current and current.text or '')

	top = top + Scale(LINE.height + BAR.gap)
	card.track:ClearAllPoints()
	card.track:SetPoint('TOPLEFT', card, 'TOPLEFT', pad, -top)
	card.track:SetSize(inner, Scale(BAR.height))
	FillBar(card.fill, inner, Progress(entry))

	card.itemSlot:SetShown(hasItem)
	PaintCard()
	return math.max(top + Scale(BAR.height + CARD.pad), Scale(CARD.itemSize + CARD.pad * 2))
end

-- buttons other addons put on Blizzard's crafting header sit on ours while the list is up
local function BorrowGuest(frame, parent)
	local section = sections.crafting
	local points = {}
	for index = 1, frame:GetNumPoints() do points[index] = { frame:GetPoint(index) } end
	guests[frame] = { parent = parent, points = points }
	frame:SetParent(section)
	frame:ClearAllPoints()
	frame:SetPoint('RIGHT', section.arrow, 'LEFT', -Scale(8), 0)
	frame:SetFrameLevel(section:GetFrameLevel() + 5)
end

local function BorrowGuests()
	local blizzardHeader = ProfessionsRecipeTracker.Header
	for _, child in ipairs({ blizzardHeader:GetChildren() }) do
		if child ~= blizzardHeader.MinimizeButton and not child:IsForbidden() then BorrowGuest(child, blizzardHeader) end
	end
end

local function ReturnGuests()
	for frame, saved in pairs(guests) do
		frame:SetParent(saved.parent)
		frame:ClearAllPoints()
		for _, point in ipairs(saved.points) do frame:SetPoint(unpack(point)) end
	end
	wipe(guests)
end

local function FirstPosition()
	local right, top, width = Tracker.CardBounds()
	if not right then return { x = PANEL.x, y = PANEL.y, width = PANEL.width } end
	return { x = right - UIParent:GetRight(), y = top - UIParent:GetTop(), width = width }
end

-- docked it hangs under the card and borrows its edge pixel
local function PlaceUnderCard(panel)
	local overlap = Pixel.PixelSize(1)
	panel:SetFrameStrata(ObjectiveTrackerFrame:GetFrameStrata())
	panel:SetFrameLevel(ObjectiveTrackerFrame:GetFrameLevel() + Tracker.DOCK_LIST_LEVEL)
	panel:SetPoint('TOPLEFT', Tracker.Card(), 'BOTTOMLEFT', 0, overlap)
	panel:SetPoint('TOPRIGHT', Tracker.Card(), 'BOTTOMRIGHT', 0, overlap)
end

function List.Place()
	local settings = Tracker.Settings()
	settings.listPosition = settings.listPosition or FirstPosition()

	local panel = List.panel
	panel:ClearAllPoints()
	if Tracker.Docked() then return PlaceUnderCard(panel) end
	panel:SetFrameStrata(PANEL.strata)
	panel:SetFrameLevel(PANEL.level)
	panel:SetPoint('TOPRIGHT', UIParent, 'TOPRIGHT', settings.listPosition.x, settings.listPosition.y)
	panel:SetWidth(settings.listPosition.width or PANEL.width)
	PlaceItem()
end

function List.Dock()
	if not List.enabled then return end
	List.Place()
	List.Refresh()
	List.RefreshSoon()
end

local function LayHeader(settings)
	local isShown = settings.showHeaderRow ~= false and not Tracker.Docked()
	header:SetShown(isShown)
	if not isShown then return 0 end

	PaintRole(header.title, 'skinTitle')
	header.collapse.glyph:SetRotation(settings.listCollapsed and 0 or OPEN_ROTATION)
	List.SyncCog()
	return Scale(HEADER_HEIGHT)
end

local function LayCard(entry, top, width)
	card:SetShown(entry ~= nil)
	if not entry then
		card.entry = nil
		return 0
	end

	local height = FillCard(entry, width)
	card:ClearAllPoints()
	card:SetPoint('TOPLEFT', List.panel, 'TOPLEFT', Scale(PANEL.pad), -top)
	card:SetSize(width, height)
	return height + Scale(CARD.gap)
end

local function LaySection(section, top, width, count, isClosed, hasRule)
	section:ClearAllPoints()
	section:SetPoint('TOPLEFT', List.panel, 'TOPLEFT', Scale(PANEL.pad), -top)
	section:SetWidth(width)
	section.rule:SetShown(hasRule)
	section.count:SetText(count)
	section.arrow:SetRotation(isClosed and 0 or OPEN_ROTATION)
	PaintSection(section)
	return Scale(SECTION.height)
end

local function LayRow(row, entry, top, width)
	row:ClearAllPoints()
	row:SetPoint('TOPLEFT', List.panel, 'TOPLEFT', Scale(PANEL.pad), -top)
	row:SetWidth(width)
	local height = FillRow(row, entry, width)
	row:SetHeight(height)
	row:Show()
	return height
end

local function LaySections(found, top, width, hasCard)
	local closed = Tracker.Settings().listClosedSections or {}
	local rowCount = 0
	local hasRule = hasCard
	for _, key in ipairs(SECTION_ORDER) do
		local entries = found[key]
		sections[key]:SetShown(#entries > 0)
		if #entries > 0 then
			top = top + LaySection(sections[key], top, width, #entries, closed[key] == true, hasRule)
			hasRule = true
			for _, entry in ipairs(closed[key] ~= true and entries or {}) do
				rowCount = rowCount + 1
				top = top + LayRow(GetRow(rowCount), entry, top, width)
			end
		end
	end
	return top, rowCount
end

local function OnRefreshEvent(event)
	if event ~= 'GET_ITEM_INFO_RECEIVED' or isWaitingForItems then List.RefreshSoon() end
end

local function WatchReagents(isWanted)
	if isWanted == isWatchingReagents then return end
	isWatchingReagents = isWanted
	for _, event in ipairs(REAGENT_EVENTS) do
		if isWanted then
			BUI.Events:Register(event, 'QuestList.Reagents', OnRefreshEvent)
		else
			BUI.Events:Unregister(event, 'QuestList.Reagents')
		end
	end
end

local function HideRowsFrom(first)
	for index = first, #rows do
		rows[index].entry = nil
		rows[index]:Hide()
	end
end

-- a changed font measures wrong until the text is written again
local RewriteSoon = BUI.Dispatcher.NewDelayed(function()
	for fontString in pairs(texts) do
		local text = fontString:GetText()
		fontString:SetText('')
		fontString:SetText(text)
	end
	List.Refresh()
end, REFRESH_DELAY)

function List.Refresh()
	if not List.enabled or isFaded then return end

	local panel = List.panel
	local settings = Tracker.Settings()
	local width = panel:GetWidth() - Scale(PANEL.pad * 2)
	local hasNewFont = ApplyFonts()
	isWaitingForItems = false
	Tracker.ApplyPanelStyle(panel)

	local found, focus = CollectEntries()
	local isEmpty = not focus and #found.campaign + #found.quests + #found.crafting == 0
	WatchReagents(#found.crafting > 0)

	local top, rowCount = LayHeader(settings), 0
	if settings.listCollapsed then
		card:Hide()
		for _, section in pairs(sections) do section:Hide() end
	else
		top = top + LayCard(focus, top, width)
		top, rowCount = LaySections(found, top, width, focus ~= nil)
	end
	HideRowsFrom(rowCount + 1)

	local isKept = isEmpty and isSampled and not Tracker.Docked()
	-- with the header off it still needs a height
	if isKept then top = math.max(top, Scale(HEADER_HEIGHT)) end
	panel:SetHeight(math.min(top + Scale(PANEL.pad / 2), settings.maxHeight or PANEL.maxHeight))
	panel:SetShown(isKept or not isEmpty and top > 0)
	PlaceItem()
	BorrowGuests()
	if hasNewFont then RewriteSoon() end
end

List.RefreshSoon = BUI.Dispatcher.NewDelayed(List.Refresh, REFRESH_DELAY)

function List.ShowSample(isShown)
	isSampled = isShown
	List.Refresh()
end

function List.Repaint()
	if not List.enabled or isFaded or not List.panel:IsShown() then return end
	Tracker.ApplyPanelStyle(List.panel)
	PaintRole(header.title, 'skinTitle')
	if card:IsShown() then PaintCard() end
	for _, section in pairs(sections) do PaintSection(section) end
	for _, row in ipairs(rows) do
		if row:IsShown() then PaintRow(row) end
	end
end

local function Start()
	for _, event in ipairs(REFRESH_EVENTS) do BUI.Events:Register(event, 'QuestList.Refresh', OnRefreshEvent) end
	List.Refresh()
	List.RefreshSoon()
end

local function Stop()
	for _, event in ipairs(REFRESH_EVENTS) do BUI.Events:Unregister(event, 'QuestList.Refresh') end
	WatchReagents(false)
	WatchItemCooldown(false)
end

local function ShouldRun()
	local settings = Tracker.Settings()
	if not Tracker.Enabled() or settings.questList == false or settings.trackerHidden == true then return false end
	if C_ChallengeMode.IsChallengeModeActive() then return false end
	local _, _, difficulty = GetInstanceInfo()
	return difficulty ~= DifficultyUtil.ID.DungeonChallenge
end

function List.Sync()
	local shouldRun = ShouldRun()
	if shouldRun == List.enabled then
		if shouldRun then
			Tracker.Sync()
			List.RefreshSoon()
		end
		return
	end

	List.enabled = shouldRun
	if shouldRun then
		if not List.panel then BuildPanel() end
		List.Place()
		List.panel:SetShown(not isFaded)
		if not isFaded then Start() end
	else
		Stop()
		List.panel:Hide()
		PlaceItem()
		ReturnGuests()
	end
	Tracker.Sync()
end

function List.SetFaded(shouldFade)
	if shouldFade == isFaded then return end
	isFaded = shouldFade
	if itemButton then itemButton:SetAlpha(isFaded and 0 or 1) end
	if not List.enabled then return end
	List.panel:SetShown(not isFaded)
	if isFaded then
		Stop()
		PlaceItem()
	else
		Start()
	end
end

local SyncSoon = BUI.Dispatcher.New(List.Sync)
for _, event in ipairs(SYNC_EVENTS) do BUI.Events:Register(event, 'QuestList.Sync', SyncSoon) end

BUI.Visibility.OnPetBattle('QuestList', function(isActive)
	if not List.panel then return end
	List.panel:SetAlpha(isActive and 0 or 1)
	PlaceItem()
end)
