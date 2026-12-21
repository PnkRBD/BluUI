local _, BUI = ...
local IsSecret = BUI.Tools.IsSecretValue

local BUILib = BluUI.BUILibClient or LibStub('BUILib')
local Skin = BUI.Skinning
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local Tracker = Skin.Tracker

local List = { rows = {}, sections = {}, texts = {}, open = {}, cogs = {}, enabled = false, faded = false, watchingReagents = false, watchingCooldown = false }
Skin.TrackerList = List

local PAD = 10
local HEADER_HEIGHT = 30
local SECTION_HEIGHT = 28
local SECTION_LABEL_LIFT = 6
local SECTION_ARROW_LIFT = 7
local REFRESH_DELAY = 0.2
local PANEL_STRATA = 'LOW'
local PANEL_LEVEL = 5
local ROW_TITLE_HEIGHT = 16
local ROW_TOP_GAP = 3
local ROW_BOTTOM_GAP = 6
local LINE_HEIGHT = 14
local LINE_GAP = 2
local LINES_TOP_GAP = 3
local TRACK_GAP = 2
local TRACK_HEIGHT = 2
local GLYPH_SIZE = 12
local QUEST_ICON_SCALE = Tracker.QuestIconScale
local SMALL_ICON_FOLDER = 'Interface\\AddOns\\BluUI\\Media\\Textures\\QuestIcons\\'
local SMALL_ICON_CANVAS = 32
local SMALL_ICONS = {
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
local TITLE_INSET = 21
local CHEVRON_SIZE = 10
local COG_SIZE = 12
local COG_DOT_SIZE = 5
local TICK_SIZE = 10
local TICK_GAP = 13
local TEXT_GAP = 6
local CARD_PAD = 9
local CARD_GAP = 6
local CARD_CAPTION_HEIGHT = 14
local CARD_TITLE_HEIGHT = 17
local CARD_STEP = 3
local BAR_GAP = 4
local BAR_HEIGHT = 4
local CARD_ITEM_SIZE = 34
local CARD_ITEM_GAP = 10
local DEFAULT_WIDTH = 280
local DEFAULT_OFFSET_X = -40
local DEFAULT_OFFSET_Y = -260
local DEFAULT_MAX_HEIGHT = 720
local EXPANDED_ROTATION = math.pi

local CHEVRON_TEXTURE = BUILib.GetLibMedia('dropdown')
local CHECK_TEXTURE = BUILib.GetLibMedia('check')
local COG_TEXTURE = BUILib.GetLibMedia('cog')
local DOT_TEXTURE = BUILib.GetLibMedia('disc')
local FLAT_TEXTURE = 'Interface\\Buttons\\WHITE8X8'
local MENU_SURFACE = 'secondary'

local SECTION_ORDER = { 'campaign', 'quests', 'crafting' }
local SECTION_NAMES = { campaign = 'Campaign', quests = 'Quests', crafting = 'Crafting' }

local REFRESH_EVENTS = {
	'QUEST_LOG_UPDATE', 'QUEST_WATCH_LIST_CHANGED', 'QUEST_ACCEPTED', 'QUEST_REMOVED', 'QUEST_TURNED_IN',
	'QUEST_AUTOCOMPLETE', 'QUEST_POI_UPDATE', 'SUPER_TRACKING_CHANGED', 'TRACKED_RECIPE_UPDATE', 'ZONE_CHANGED',
}

local REAGENT_EVENTS = { 'BAG_UPDATE_DELAYED', 'CURRENCY_DISPLAY_UPDATE', 'GET_ITEM_INFO_RECEIVED' }

local SYNC_EVENTS = { 'PLAYER_ENTERING_WORLD', 'ZONE_CHANGED_NEW_AREA', 'SCENARIO_UPDATE', 'CHALLENGE_MODE_START' }

local function Scaled(value)
	return Pixel.Scale(value)
end

local function ApplyText(fontString, role)
	Pixel.ApplyFont(fontString, Tracker.FontSize(role), Tracker.FontPath(), Tracker.FontFlags())
	fontString:SetShadowOffset(0, 0)
end

local function NewText(parent, role, justify)
	local fontString = parent:CreateFontString(nil, 'ARTWORK')
	fontString:SetJustifyH(justify or 'LEFT')
	fontString:SetWordWrap(false)
	ApplyText(fontString, role)
	List.texts[fontString] = role
	return fontString
end

local function NewWrappedText(parent, role)
	local fontString = NewText(parent, role)
	fontString:SetWordWrap(true)
	fontString:SetJustifyV('TOP')
	return fontString
end

local function FirstLineInset(fontString, slotHeight)
	local _, fontHeight = fontString:GetFont()
	if not fontHeight then return 0 end
	return math.max(0, (slotHeight - fontHeight) / 2)
end

local function NewGlyph(parent, texture, size)
	local glyph = parent:CreateTexture(nil, 'ARTWORK')
	glyph:SetTexture(texture)
	glyph:SetSize(Scaled(size), Scaled(size))
	return glyph
end

local function PaintRole(region, role, alpha)
	local red, green, blue, roleAlpha = Painter.Color(role)
	local finalAlpha = alpha or roleAlpha or 1
	if region.SetTextColor then
		region:SetTextColor(red, green, blue, finalAlpha)
	else
		region:SetVertexColor(red, green, blue, finalAlpha)
	end
end

local function PaintTracker(region, key)
	local red, green, blue = Tracker.TextColor(key)
	if region.SetTextColor then
		region:SetTextColor(red, green, blue)
	else
		region:SetVertexColor(red, green, blue)
	end
end

local function PaintGlyphKind(texture, kind)
	local look = Tracker.Glyphs[kind]
	texture:SetTexture(look.texture)
	texture:SetVertexColor(look.color[1], look.color[2], look.color[3])
end

local function AtlasSize(atlas)
	local info = atlas and C_Texture.GetAtlasInfo(atlas)
	if not info then return nil end
	return info.width, info.height
end

local function NewQuestIcon(owner)
	owner.shape = owner:CreateTexture(nil, 'ARTWORK', nil, 1)
	owner.shape:SetPoint('CENTER', owner.glyph, 'CENTER', 0, 0)
	owner.mark = owner:CreateTexture(nil, 'ARTWORK', nil, 2)
	owner.mark:SetPoint('CENTER', owner.glyph, 'CENTER', 0, 0)
end

local function EvenPixels(size)
	return math.floor(size * QUEST_ICON_SCALE / 2 + 0.5) * 2
end

local function ShowScaledAtlas(texture, atlas)
	local width, height = AtlasSize(atlas)
	if not width then
		texture:Hide()
		return
	end

	texture:SetAtlas(atlas)
	texture:SetSize(Scaled(EvenPixels(width)), Scaled(EvenPixels(height)))
	texture:Show()
end

local function ShowIconPiece(texture, atlas)
	local name = atlas and atlas:lower()
	if not SMALL_ICONS[name] then return ShowScaledAtlas(texture, atlas) end

	texture:SetTexture(SMALL_ICON_FOLDER .. name)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetSize(Scaled(SMALL_ICON_CANVAS), Scaled(SMALL_ICON_CANVAS))
	texture:Show()
end

local function ShowBlizzardIcon(owner, shapeAtlas, markAtlas)
	ShowIconPiece(owner.shape, shapeAtlas)
	ShowIconPiece(owner.mark, markAtlas)
end

local function PaintQuestIcon(owner, entry, followed)
	if Tracker.Settings().showQuestIcons == false then
		owner.glyph:Hide()
		owner.shape:Hide()
		owner.mark:Hide()
		return
	end
	if entry.glyph then
		PaintGlyphKind(owner.glyph, entry.glyph)
		owner.glyph:Show()
		owner.shape:Hide()
		owner.mark:Hide()
		return
	end
	owner.glyph:Hide()
	ShowBlizzardIcon(owner, Tracker.QuestIconAtlases(entry.id, entry.ready, followed))
end

local function FontKey()
	return Tracker.FontPath() .. Tracker.FontSize('line') .. Tracker.FontFlags()
end

local function ApplyAllFonts()
	local key = FontKey()
	if List.fontKey == key then return false end
	List.fontKey = key
	for fontString, role in pairs(List.texts) do ApplyText(fontString, role) end
	return true
end

local function NewLine(text, countText, have, need, done)
	return { text = text, countText = countText, have = have, need = need, done = done and true or false }
end

local function ObjectiveLine(objective)
	local countText, rest = Tracker.SplitCount(objective.text)
	local have, need = objective.numFulfilled, objective.numRequired
	local finished = objective.finished
	if type(have) ~= 'number' or type(need) ~= 'number' or need <= 0 or IsSecret(have) or IsSecret(need) then
		have = finished and 1 or 0
		need = 1
	end
	return NewLine(rest or objective.text, countText, have, need, finished)
end

local function QuestKind(info)
	if info and (info.campaignID or 0) ~= 0 then return 'campaign' end
	return nil
end

local function QuestTitle(questID, info)
	if info and info.title and info.title ~= '' then return info.title end
	local title = C_QuestLog.GetTitleForQuestID(questID)
	if title and title ~= '' then return title end
	if C_TaskQuest and C_TaskQuest.GetQuestInfoByQuestID then return C_TaskQuest.GetQuestInfoByQuestID(questID) end
	return nil
end

local function QuestEntry(questID)
	local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
	local info = logIndex and C_QuestLog.GetInfo(logIndex)
	local title = QuestTitle(questID, info)
	if not title then return nil end

	local entry = { kind = 'quest', key = 'quest' .. questID, id = questID, title = title, lines = {}, logIndex = logIndex }
	entry.glyph = QuestKind(info)
	entry.section = entry.glyph == 'campaign' and 'campaign' or 'quests'
	entry.ready = C_QuestLog.IsComplete(questID)
	entry.failed = C_QuestLog.IsFailed(questID)
	entry.autoComplete = info and info.isAutoComplete

	for _, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do
		local text = objective.text
		if text and not IsSecret(text) and text ~= '' then
			if objective.type == 'progressbar' then
				local percent = GetQuestProgressBarPercent(questID) or 0
				entry.percent = percent
				local _, rest = Tracker.SplitCount(text)
				entry.lines[#entry.lines + 1] = NewLine(rest or text, math.floor(percent) .. '%', percent, 100, objective.finished)
			else
				entry.lines[#entry.lines + 1] = ObjectiveLine(objective)
			end
		end
	end

	if entry.ready then
		local readyText = entry.autoComplete and QUEST_WATCH_CLICK_TO_COMPLETE or QUEST_WATCH_QUEST_READY
		entry.lines[#entry.lines + 1] = NewLine(readyText, nil, 1, 1, true)
	end
	if entry.failed then
		local failedLine = NewLine(FAILED, nil, 0, 1, false)
		failedLine.failed = true
		entry.lines[#entry.lines + 1] = failedLine
	end
	return entry
end

local function OfferEntry(questID)
	local title = QuestTitle(questID, nil) or QUEST_WATCH_POPUP_CLICK_TO_VIEW
	local entry = { kind = 'offer', key = 'offer' .. questID, id = questID, title = title, lines = {}, section = 'quests' }
	entry.lines[1] = NewLine(QUEST_WATCH_POPUP_CLICK_TO_VIEW, nil, 0, 1, false)
	return entry
end

local function ReagentName(slot)
	local reagent = slot.reagents[1]
	if not ProfessionsUtil.IsReagentSlotBasicRequired(slot) then
		return slot.slotInfo and slot.slotInfo.slotText
	end
	if reagent.itemID then
		local name = C_Item.GetItemNameByID(reagent.itemID)
		if not name then
			C_Item.RequestLoadItemDataByID(reagent.itemID)
			List.waitingForItems = true
		end
		return name
	end
	if reagent.currencyID then
		local currency = C_CurrencyInfo.GetCurrencyInfo(reagent.currencyID)
		return currency and currency.name
	end
	return nil
end

local function ReagentLine(slot)
	local name = ReagentName(slot)
	if not name then return nil end
	local reagent = slot.reagents[1]
	if slot:IsVariableQuantityReagent(reagent) then
		local minimum, maximum = slot:GetVariableQuantityRange(reagent)
		return NewLine(name, minimum .. '-' .. maximum, 0, 1, false)
	end
	local need = slot:GetQuantityRequired(reagent)
	local have = ProfessionsUtil.AccumulateReagentsInPossession(slot.reagents)
	return NewLine(name, have .. '/' .. need, have, need, have >= need)
end

local function RecipeEntry(recipeID, isRecraft)
	local schematic = ProfessionsUtil.GetRecipeSchematic(recipeID, isRecraft)
	if not schematic or not schematic.name then return nil end

	local title = isRecraft and PROFESSIONS_CRAFTING_FORM_RECRAFTING_HEADER:format(schematic.name) or schematic.name
	local keyPrefix = isRecraft and 'recraft' or 'recipe'
	local entry = { kind = 'recipe', key = keyPrefix .. recipeID, id = recipeID, recraft = isRecraft, title = title, lines = {}, glyph = 'recipe', section = 'crafting', progressByLines = true }

	local requiredSlots = {}
	for _, slot in ipairs(schematic.reagentSlotSchematics) do
		if ProfessionsUtil.IsReagentSlotRequired(slot) then
			if ProfessionsUtil.IsReagentSlotModifyingRequired(slot) then
				table.insert(requiredSlots, 1, slot)
			else
				requiredSlots[#requiredSlots + 1] = slot
			end
		end
	end

	for _, slot in ipairs(requiredSlots) do
		local line = ReagentLine(slot)
		if line then entry.lines[#entry.lines + 1] = line end
	end
	return entry
end

local function AreaTaskIDs()
	local taskIDs = {}
	if not GetTasksTable then return taskIDs end
	for _, questID in ipairs(GetTasksTable()) do
		local isInArea = GetTaskInfo(questID)
		if isInArea then taskIDs[#taskIDs + 1] = questID end
	end
	return taskIDs
end

local function WatchedQuests()
	local callings, pinned, others = {}, {}, {}
	for watchIndex = 1, C_QuestLog.GetNumQuestWatches() do
		local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(watchIndex)
		if questID then
			local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
			local info = logIndex and C_QuestLog.GetInfo(logIndex)
			local group = others
			if C_QuestLog.IsQuestCalling(questID) then
				group = callings
			elseif info and info.overridesSortOrder then
				group = pinned
			end
			group[#group + 1] = questID
		end
	end
	local ordered = callings
	tAppendAll(ordered, pinned)
	tAppendAll(ordered, others)
	return ordered
end

local function CollectEntries()
	local sections = { campaign = {}, quests = {}, crafting = {} }
	local seen = {}
	local focusID = C_SuperTrack.GetSuperTrackedQuestID() or 0
	local focus

	local function Place(entry)
		if entry.kind ~= 'recipe' and entry.id == focusID then
			focus = entry
			return
		end
		local list = sections[entry.section]
		list[#list + 1] = entry
	end

	local function AddQuest(questID)
		if not questID or seen[questID] then return end
		seen[questID] = true
		local entry = QuestEntry(questID)
		if entry then Place(entry) end
	end

	for popUpIndex = 1, GetNumAutoQuestPopUps() do
		local questID, popUpType = GetAutoQuestPopUp(popUpIndex)
		if questID and popUpType == 'OFFER' and not seen[questID] then
			seen[questID] = true
			Place(OfferEntry(questID))
		end
	end
	for _, questID in ipairs(WatchedQuests()) do AddQuest(questID) end
	for watchIndex = 1, C_QuestLog.GetNumWorldQuestWatches() do
		AddQuest(C_QuestLog.GetQuestIDForWorldQuestWatchIndex(watchIndex))
	end
	for _, questID in ipairs(AreaTaskIDs()) do
		AddQuest(questID)
	end
	if focusID ~= 0 and not seen[focusID] then
		AddQuest(focusID)
	end

	if ProfessionsUtil and ProfessionsUtil.GetRecipeSchematic then
		for _, isRecraft in ipairs({ false, true }) do
			for _, recipeID in ipairs(C_TradeSkillUI.GetRecipesTracked(isRecraft)) do
				local entry = RecipeEntry(recipeID, isRecraft)
				if entry then Place(entry) end
			end
		end
	end

	return sections, focus
end

local function Summary(entry)
	if entry.kind == 'offer' then return NEW end
	if entry.ready then return COMPLETE end
	if entry.failed then return FAILED end
	if entry.percent then return math.floor(entry.percent) .. '%' end

	local lines = entry.lines
	if #lines == 0 then return '' end
	if #lines == 1 then return lines[1].have .. '/' .. lines[1].need end

	local doneCount = 0
	for _, line in ipairs(lines) do
		if line.done then doneCount = doneCount + 1 end
	end
	return doneCount .. ' of ' .. #lines
end

local function Progress(entry)
	if entry.ready then return 1 end
	if entry.percent then return entry.percent / 100 end

	local lines = entry.lines
	if #lines == 0 then return 0 end

	if entry.progressByLines then
		local doneCount = 0
		for _, line in ipairs(lines) do
			if line.done then doneCount = doneCount + 1 end
		end
		return doneCount / #lines
	end

	local have, need = 0, 0
	for _, line in ipairs(lines) do
		have = have + math.min(line.have, line.need)
		need = need + line.need
	end
	return need > 0 and have / need or 0
end

local function FocusLine(entry)
	for _, line in ipairs(entry.lines) do
		if not line.done then return line end
	end
	return entry.lines[#entry.lines]
end

function List.OpenQuest(questID)
	if InCombatLockdown() or not QuestMapFrame_OpenToQuestDetails then return end
	QuestMapFrame_OpenToQuestDetails(questID)
end

function List.StopTracking(entry)
	if entry.kind == 'recipe' then
		C_TradeSkillUI.SetRecipeTracked(entry.id, false, entry.recraft)
	elseif C_QuestLog.IsWorldQuest(entry.id) then
		C_QuestLog.RemoveWorldQuestWatch(entry.id)
	elseif QuestUtil.CanRemoveQuestWatch() then
		C_QuestLog.RemoveQuestWatch(entry.id)
	end
end

function List.ShowMenu(owner, entry)
	local items = { { title = entry.title } }
	if entry.kind == 'quest' then
		local following = C_SuperTrack.GetSuperTrackedQuestID() == entry.id
		items[#items + 1] = { text = following and 'Stop following' or 'Follow', callback = function()
			C_SuperTrack.SetSuperTrackedQuestID(following and 0 or entry.id)
		end }
		items[#items + 1] = { text = 'Show on map', callback = function() List.OpenQuest(entry.id) end }
	end
	if entry.kind ~= 'offer' then
		items[#items + 1] = { text = 'Stop tracking', callback = function() List.StopTracking(entry) end }
	end
	Skin.ContextMenu(items, { width = 180, anchor = owner, point = 'TOPRIGHT', relPt = 'TOPLEFT', offsetX = -4, surface = MENU_SURFACE })
end

function List.Activate(entry)
	if entry.kind == 'offer' then
		ShowQuestOffer(entry.id)
		RemoveAutoQuestPopUp(entry.id)
		return true
	end
	if entry.kind == 'quest' and entry.ready and entry.autoComplete then
		RemoveAutoQuestPopUp(entry.id)
		ShowQuestComplete(entry.id)
		return true
	end
	return false
end

function List.HandleClick(owner, entry, mouseButton)
	if mouseButton == 'RightButton' then
		List.ShowMenu(owner, entry)
		return false
	end
	if entry.kind ~= 'recipe' and IsModifiedClick('CHATLINK') and ChatFrameUtil and ChatFrameUtil.TryInsertQuestLinkForQuestID then
		if ChatFrameUtil.TryInsertQuestLinkForQuestID(entry.id) then return false end
	end
	if entry.kind ~= 'offer' and IsModifiedClick('QUESTWATCHTOGGLE') then
		List.StopTracking(entry)
		return false
	end
	return not List.Activate(entry)
end

local function QuestsFolded()
	return Tracker.Settings().listQuestView == 'folded'
end

function List.ToggleQuest(key)
	List.open[key] = not List.open[key] or nil
	List.Refresh()
end

local function OnEntryClick(owner, mouseButton)
	local entry = owner.entry
	if not entry or not List.HandleClick(owner, entry, mouseButton) then return end
	if owner.foldable and QuestsFolded() then
		List.ToggleQuest(entry.key)
	elseif entry.kind == 'quest' then
		List.OpenQuest(entry.id)
	end
end

local function OnRowEnter(row)
	local entry = row.entry
	if not entry then return end
	PaintTracker(row.title, 'hover')
	if entry.kind == 'quest' then Tracker.ShowQuestTip(row, entry.id, Scaled(PAD)) end
end

local function OnRowLeave(row)
	Tracker.HideTip()
	if row.entry then PaintTracker(row.title, row.entry.ready and 'ready' or 'title') end
end

local function NewTrack(parent)
	local track = parent:CreateTexture(nil, 'ARTWORK')
	track:SetTexture(FLAT_TEXTURE)
	local fill = parent:CreateTexture(nil, 'ARTWORK', nil, 1)
	fill:SetTexture(FLAT_TEXTURE)
	fill:SetPoint('TOPLEFT', track, 'TOPLEFT', 0, 0)
	fill:SetPoint('BOTTOMLEFT', track, 'BOTTOMLEFT', 0, 0)
	return track, fill
end

local function SetFill(fill, width, fraction)
	local clamped = math.max(0, math.min(1, fraction))
	fill:SetWidth(math.max(Pixel.PixelSize(1), width * clamped))
	fill:SetShown(clamped > 0)
end

local function PaintTrack(track, fill)
	PaintRole(track, 'skinBorder')
	PaintRole(fill, 'accent')
end

local function NewGlyphButton(parent, texture, size)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(Scaled(size + 6), Scaled(size + 6))
	button.glyph = NewGlyph(button, texture, size)
	button.glyph:SetPoint('CENTER', 0, 0)
	PaintRole(button.glyph, 'skinLabel')
	button:SetScript('OnEnter', function(self) PaintRole(self.glyph, 'skinText') end)
	button:SetScript('OnLeave', function(self) PaintRole(self.glyph, 'skinLabel') end)
	return button
end

function List.StopMoving()
	local panel = List.panel
	panel:StopMovingOrSizing()
	local position = Tracker.Settings().listPosition
	position.x = panel:GetRight() - UIParent:GetRight()
	position.y = panel:GetTop() - UIParent:GetTop()
	List.Place()
	List.PlaceItem()
end

function List.ToggleAll()
	local settings = Tracker.Settings()
	settings.listCollapsed = not settings.listCollapsed or nil
	List.Refresh()
end

function List.ToggleSection(key)
	local settings = Tracker.Settings()
	settings.listClosedSections = settings.listClosedSections or {}
	settings.listClosedSections[key] = not settings.listClosedSections[key] or nil
	List.Refresh()
end

function List.SetQuestView(view)
	Tracker.Settings().listQuestView = view
	List.Refresh()
end

local function QuestAutomationItem(text, dbKey)
	local enabled = BUI.GetDB().automation[dbKey] == true
	return { text = text, checked = enabled, callback = function() BUI.Settings.SetQuestAutomation(dbKey, not enabled) end }
end

local function QuestAutomationShown()
	return Skin.IsSkinEnabled('questoverlay')
end

local function OpenTrackerOptions()
	if not BUI.PageEngine.EnsureLoaded() then return end

	BUI.PageEngine.Show()
	BUI.PageEngine.NavigateToID('objectivetracker')
end

function List.ShowCogMenu(anchor)
	local items = {}
	if List.enabled then
		local folded = QuestsFolded()
		items[#items + 1] = { title = 'Quests' }
		items[#items + 1] = { text = 'Show every objective', checked = not folded, callback = function() List.SetQuestView('full') end }
		items[#items + 1] = { text = 'Fold each quest', checked = folded, callback = function() List.SetQuestView('folded') end }
	end
	if QuestAutomationShown() then
		if #items > 0 then items[#items + 1] = { separator = true } end
		items[#items + 1] = { title = 'Quest givers' }
		items[#items + 1] = QuestAutomationItem('Auto-accept', 'autoAcceptQuests')
		items[#items + 1] = QuestAutomationItem('Auto-complete', 'autoCompleteQuests')
	end
	if #items > 0 then items[#items + 1] = { separator = true } end
	items[#items + 1] = { text = 'Options', callback = OpenTrackerOptions }
	Skin.ContextMenu(items, { width = 180, anchor = anchor, point = 'TOPLEFT', relPt = 'BOTTOMLEFT', offsetY = -4, surface = MENU_SURFACE })
end

function List.SyncCog()
	local automation = BUI.GetDB().automation
	local anyOn = automation.autoAcceptQuests == true or automation.autoCompleteQuests == true
	for _, cog in ipairs(List.cogs) do
		cog.dot:SetShown(QuestAutomationShown() and anyOn)
		PaintRole(cog.dot, 'accent')
	end
end

function List.NewCog(parent, title)
	local cog = NewGlyphButton(parent, COG_TEXTURE, COG_SIZE)
	cog:SetPoint('LEFT', title, 'RIGHT', Scaled(TEXT_GAP - 3), 0)
	cog:SetScript('OnClick', List.ShowCogMenu)
	cog.dot = NewGlyph(cog, DOT_TEXTURE, COG_DOT_SIZE)
	cog.dot:SetPoint('CENTER', cog.glyph, 'TOPRIGHT', 0, 0)
	List.cogs[#List.cogs + 1] = cog
	List.SyncCog()
	return cog
end

function List.BuildHeader(panel)
	local header = CreateFrame('Button', nil, panel)
	header:SetHeight(Scaled(HEADER_HEIGHT))
	header:RegisterForDrag('LeftButton')
	header:SetScript('OnDragStart', function() panel:StartMoving() end)
	header:SetScript('OnDragStop', List.StopMoving)

	header.title = NewText(header, 'header')
	header.title:SetPoint('LEFT', header, 'LEFT', Scaled(PAD), 0)
	header.title:SetText('Objectives')

	header.collapse = NewGlyphButton(header, CHEVRON_TEXTURE, CHEVRON_SIZE)
	header.collapse:SetPoint('RIGHT', header, 'RIGHT', -Scaled(PAD - 3), 0)
	header.collapse:SetScript('OnClick', List.ToggleAll)

	List.NewCog(header, header.title)

	List.header = header
end

function List.BuildCard(panel)
	local card = CreateFrame('Button', nil, panel, 'BackdropTemplate')
	card:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	Pixel.SetTemplate(card, 0, 0, 0, 0, 0, 0, 0, 0, 1)

	card.caption = NewText(card, 'caption')
	card.caption:SetPoint('TOPLEFT', card, 'TOPLEFT', Scaled(CARD_PAD), -Scaled(CARD_PAD))
	card.caption:SetText('Following')

	card.glyph = NewGlyph(card, nil, GLYPH_SIZE)
	NewQuestIcon(card)
	card.title = NewText(card, 'header')
	card.line = NewText(card, 'line')
	card.lineCount = NewText(card, 'line', 'RIGHT')
	card.track, card.fill = NewTrack(card)

	card.itemSlot = card:CreateTexture(nil, 'BACKGROUND', nil, 1)
	card.itemSlot:SetSize(Scaled(CARD_ITEM_SIZE), Scaled(CARD_ITEM_SIZE))
	card.itemSlot:SetPoint('RIGHT', card, 'RIGHT', -Scaled(CARD_PAD), 0)
	card.itemSlot:SetTexture(FLAT_TEXTURE)

	card:SetScript('OnClick', OnEntryClick)
	card:SetScript('OnEnter', function(self)
		if self.entry and self.entry.kind == 'quest' then Tracker.ShowQuestTip(self, self.entry.id, Scaled(PAD)) end
	end)
	card:SetScript('OnLeave', Tracker.HideTip)

	List.card = card
end

function List.BuildSection(panel, key)
	local section = CreateFrame('Button', nil, panel)
	section.key = key
	section:SetHeight(Scaled(SECTION_HEIGHT))

	section.rule = section:CreateTexture(nil, 'ARTWORK')
	section.rule:SetTexture(FLAT_TEXTURE)
	section.rule:SetHeight(Pixel.PixelSize(1))
	section.rule:SetPoint('TOPLEFT', section, 'TOPLEFT', 0, 0)
	section.rule:SetPoint('TOPRIGHT', section, 'TOPRIGHT', 0, 0)

	section.label = NewText(section, 'line')
	section.label:SetPoint('BOTTOMLEFT', section, 'BOTTOMLEFT', 0, Scaled(SECTION_LABEL_LIFT))
	section.label:SetText(SECTION_NAMES[key])

	section.count = NewText(section, 'line')
	section.count:SetPoint('LEFT', section.label, 'RIGHT', Scaled(TEXT_GAP), 0)

	section.arrow = NewGlyph(section, CHEVRON_TEXTURE, CHEVRON_SIZE)
	section.arrow:SetPoint('RIGHT', section, 'BOTTOMRIGHT', 0, Scaled(SECTION_LABEL_LIFT + SECTION_ARROW_LIFT))

	section:SetScript('OnClick', function(self) List.ToggleSection(self.key) end)
	List.sections[key] = section
end

local Guests = { gap = 8, level = 5, taken = {} }

function Guests.Header()
	local tracker = ProfessionsRecipeTracker
	return tracker and tracker.Header
end

function Guests.Take(frame, header, section)
	local points = {}
	for index = 1, frame:GetNumPoints() do points[index] = { frame:GetPoint(index) } end
	Guests.taken[frame] = { parent = header, points = points }
	frame:SetParent(section)
	frame:ClearAllPoints()
	frame:SetPoint('RIGHT', section.arrow, 'LEFT', -Scaled(Guests.gap), 0)
	frame:SetFrameLevel(section:GetFrameLevel() + Guests.level)
end

function Guests.Dock()
	local header = Guests.Header()
	local section = List.sections.crafting
	if not header or not section then return end
	for _, child in ipairs({ header:GetChildren() }) do
		if child ~= header.MinimizeButton and not child:IsForbidden() then Guests.Take(child, header, section) end
	end
end

function Guests.Release()
	for frame, saved in pairs(Guests.taken) do
		frame:SetParent(saved.parent)
		frame:ClearAllPoints()
		for _, point in ipairs(saved.points) do frame:SetPoint(unpack(point)) end
	end
	wipe(Guests.taken)
end

function List.AcquireRow(index)
	local row = List.rows[index]
	if row then return row end

	row = CreateFrame('Button', nil, List.panel)
	row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	row.foldable = true
	row.lines = {}

	row.glyph = NewGlyph(row, nil, GLYPH_SIZE)
	row.glyph:SetPoint('TOPLEFT', row, 'TOPLEFT', 0, -Scaled(ROW_TOP_GAP + (ROW_TITLE_HEIGHT - GLYPH_SIZE) / 2))
	NewQuestIcon(row)

	row.arrow = NewGlyph(row, CHEVRON_TEXTURE, CHEVRON_SIZE)
	row.arrow:SetPoint('RIGHT', row, 'TOPRIGHT', 0, -Scaled(ROW_TOP_GAP + ROW_TITLE_HEIGHT / 2))

	row.summary = NewText(row, 'line', 'RIGHT')
	row.summary:SetPoint('RIGHT', row.arrow, 'LEFT', -Scaled(TEXT_GAP), 0)

	row.title = NewWrappedText(row, 'title')

	row.track, row.fill = NewTrack(row)

	row:SetScript('OnClick', OnEntryClick)
	row:SetScript('OnEnter', OnRowEnter)
	row:SetScript('OnLeave', OnRowLeave)

	List.rows[index] = row
	return row
end

local function AcquireLine(row, index)
	local line = row.lines[index]
	if line then return line end
	line = {}
	line.count = NewText(row, 'line', 'RIGHT')
	line.text = NewWrappedText(row, 'line')
	line.tick = NewGlyph(row, CHECK_TEXTURE, TICK_SIZE)
	row.lines[index] = line
	return line
end

local function HideLines(row, fromIndex)
	for index = fromIndex, #row.lines do
		local line = row.lines[index]
		line.count:Hide()
		line.text:Hide()
		line.tick:Hide()
	end
end

local function PaintLine(line)
	local data = line.data
	if data.done then
		PaintTracker(line.text, 'completed')
		PaintTracker(line.count, 'completed')
		PaintTracker(line.tick, 'completed')
	elseif data.failed then
		PaintTracker(line.text, 'timeLeft')
		PaintRole(line.count, 'skinLabel')
	else
		PaintTracker(line.text, 'objective')
		PaintRole(line.count, 'skinLabel')
	end
end

local function PaintSummary(row)
	local entry = row.entry
	if entry.ready or entry.kind == 'offer' then
		PaintTracker(row.summary, 'completed')
	elseif entry.failed then
		PaintTracker(row.summary, 'timeLeft')
	else
		PaintRole(row.summary, 'skinLabel')
	end
	PaintRole(row.arrow, 'skinLabel', 0.8)
end

local function PaintTitle(row)
	local titleKey = row.entry.ready and 'ready' or 'title'
	if row:IsMouseOver() then titleKey = 'hover' end
	PaintTracker(row.title, titleKey)
end

local function PaintRow(row)
	PaintTitle(row)
	if row.summary:IsShown() then PaintSummary(row) end
	if row.track:IsShown() then PaintTrack(row.track, row.fill) end
	for _, line in ipairs(row.lines) do
		if line.text:IsShown() then PaintLine(line) end
	end
end

local function PaintCard(card)
	card:SetBackdropColor(Painter.Color('secondary'))
	card:SetBackdropBorderColor(Painter.Color('skinBorder'))
	PaintRole(card.caption, 'skinLabel')
	PaintTracker(card.title, 'title')
	PaintRole(card.lineCount, 'skinLabel')
	PaintTracker(card.line, 'objective')
	PaintTrack(card.track, card.fill)
	PaintRole(card.itemSlot, 'skinBorder')
end

local function PaintSection(section)
	section.rule:SetVertexColor(Tracker.PanelColor('separatorColor', 'skinLine'))
	PaintRole(section.label, 'skinLabel')
	PaintRole(section.count, 'skinLabel', 0.7)
	PaintRole(section.arrow, 'skinLabel')
end

local function FillLine(row, line, data, top, width, singleLine)
	local tickShown = data.done
	line.text:SetWordWrap(not singleLine)
	local textLeft = Scaled(TITLE_INSET + (tickShown and TICK_GAP or 0))
	local inset = FirstLineInset(line.text, Scaled(LINE_HEIGHT))

	line.count:ClearAllPoints()
	line.count:SetPoint('TOPRIGHT', row, 'TOPRIGHT', 0, -(top + inset))
	line.count:SetText(data.countText or '')
	line.count:Show()
	local countRoom = 0
	if data.countText then countRoom = line.count:GetStringWidth() + Scaled(TEXT_GAP) end

	line.text:ClearAllPoints()
	line.text:SetPoint('TOPLEFT', row, 'TOPLEFT', textLeft, -(top + inset))
	line.text:SetWidth(math.max(1, width - textLeft - countRoom))
	line.text:SetText(data.text)
	line.text:Show()

	line.tick:ClearAllPoints()
	line.tick:SetPoint('LEFT', row, 'TOPLEFT', Scaled(TITLE_INSET), -(top + Scaled(LINE_HEIGHT) / 2))
	line.tick:SetShown(tickShown)

	line.data = data
	PaintLine(line)

	return math.max(Scaled(LINE_HEIGHT), line.text:GetStringHeight() + inset * 2)
end

local function FillSummary(row, entry, folded, isOpen)
	row.summary:SetShown(folded)
	row.arrow:SetShown(folded)
	if not folded then return 0 end

	row.summary:SetText(Summary(entry))
	row.arrow:SetRotation(isOpen and EXPANDED_ROTATION or 0)
	PaintSummary(row)
	return row.summary:GetStringWidth() + Scaled(TEXT_GAP * 2 + CHEVRON_SIZE)
end

local function PlaceBar(row, entry, top, width, gap, height)
	local barTop = top + Scaled(gap)
	row.track:ClearAllPoints()
	row.track:SetPoint('TOPLEFT', row, 'TOPLEFT', Scaled(TITLE_INSET), -barTop)
	row.track:SetPoint('TOPRIGHT', row, 'TOPRIGHT', 0, -barTop)
	row.track:SetHeight(Scaled(height))
	row.track:Show()
	PaintTrack(row.track, row.fill)
	SetFill(row.fill, width - Scaled(TITLE_INSET), Progress(entry))
	return Scaled(gap + height)
end

local function HideBar(row)
	row.track:Hide()
	row.fill:Hide()
end

local function FillLines(row, entry, top, width, isOpen)
	if not isOpen or #entry.lines == 0 then
		HideLines(row, 1)
		return 0
	end

	local singleLine = Tracker.Settings().singleLineObjectives == true
	local height = Scaled(LINES_TOP_GAP)
	for index, data in ipairs(entry.lines) do
		if index > 1 then height = height + Scaled(LINE_GAP) end
		height = height + FillLine(row, AcquireLine(row, index), data, top + height, width, singleLine)
	end
	HideLines(row, #entry.lines + 1)
	return height
end

local function FillRow(row, entry, width)
	row.entry = entry
	local folded = QuestsFolded()
	local isOpen = not folded or List.open[entry.key] == true
	PaintQuestIcon(row, entry, false)
	local summaryRoom = FillSummary(row, entry, folded, isOpen)

	local titleInset = FirstLineInset(row.title, Scaled(ROW_TITLE_HEIGHT))
	row.title:ClearAllPoints()
	row.title:SetPoint('TOPLEFT', row, 'TOPLEFT', Scaled(TITLE_INSET), -(Scaled(ROW_TOP_GAP) + titleInset))
	row.title:SetWidth(width - Scaled(TITLE_INSET) - summaryRoom)
	row.title:SetWordWrap(not folded and Tracker.Settings().singleLineTitles ~= true)
	row.title:SetText(entry.title)
	PaintTitle(row)
	local titleHeight = math.max(Scaled(ROW_TITLE_HEIGHT), row.title:GetStringHeight() + titleInset * 2)

	local top = Scaled(ROW_TOP_GAP) + titleHeight
	if folded then
		top = top + PlaceBar(row, entry, top, width, TRACK_GAP, TRACK_HEIGHT)
	end
	top = top + FillLines(row, entry, top, width, isOpen)
	if not folded and entry.percent then
		top = top + PlaceBar(row, entry, top, width, BAR_GAP, BAR_HEIGHT)
	elseif not folded then
		HideBar(row)
	end
	return top + Scaled(ROW_BOTTOM_GAP)
end

local function FillCard(card, entry, width)
	card.entry = entry
	local hasItem = entry.logIndex and GetQuestLogSpecialItemInfo(entry.logIndex) ~= nil
	local itemRoom = hasItem and Scaled(CARD_ITEM_SIZE + CARD_ITEM_GAP) or 0
	local contentWidth = width - Scaled(CARD_PAD * 2) - itemRoom

	local top = Scaled(CARD_PAD + CARD_CAPTION_HEIGHT + CARD_STEP)
	card.glyph:ClearAllPoints()
	card.glyph:SetPoint('TOPLEFT', card, 'TOPLEFT', Scaled(CARD_PAD), -(top + Scaled((CARD_TITLE_HEIGHT - GLYPH_SIZE) / 2)))
	PaintQuestIcon(card, entry, true)

	card.title:ClearAllPoints()
	card.title:SetPoint('TOPLEFT', card, 'TOPLEFT', Scaled(CARD_PAD + TITLE_INSET - 2), -top)
	card.title:SetWidth(contentWidth - Scaled(TITLE_INSET - 2))
	card.title:SetHeight(Scaled(CARD_TITLE_HEIGHT))
	card.title:SetText(entry.title)

	top = top + Scaled(CARD_TITLE_HEIGHT + CARD_STEP)
	local focusLine = FocusLine(entry)
	card.lineCount:ClearAllPoints()
	card.lineCount:SetPoint('TOPRIGHT', card, 'TOPLEFT', Scaled(CARD_PAD) + contentWidth, -top)
	card.lineCount:SetHeight(Scaled(LINE_HEIGHT))
	card.lineCount:SetText(focusLine and focusLine.countText or '')

	card.line:ClearAllPoints()
	card.line:SetPoint('TOPLEFT', card, 'TOPLEFT', Scaled(CARD_PAD), -top)
	card.line:SetPoint('RIGHT', card.lineCount, 'LEFT', -Scaled(TEXT_GAP), 0)
	card.line:SetHeight(Scaled(LINE_HEIGHT))
	card.line:SetText(focusLine and focusLine.text or '')

	top = top + Scaled(LINE_HEIGHT + BAR_GAP)
	card.track:ClearAllPoints()
	card.track:SetPoint('TOPLEFT', card, 'TOPLEFT', Scaled(CARD_PAD), -top)
	card.track:SetSize(contentWidth, Scaled(BAR_HEIGHT))
	SetFill(card.fill, contentWidth, Progress(entry))

	card.itemSlot:SetShown(hasItem)
	PaintCard(card)

	local height = top + Scaled(BAR_HEIGHT + CARD_PAD)
	return math.max(height, Scaled(CARD_ITEM_SIZE + CARD_PAD * 2)), hasItem
end

function List.EnsureItemButton()
	if List.itemButton then return List.itemButton end
	local button = CreateFrame('Button', 'BUI_QuestListItemButton', UIParent, 'SecureActionButtonTemplate')
	button:SetAttribute('type', 'item')
	button:RegisterForClicks('AnyUp', 'AnyDown')
	button:SetFrameStrata('MEDIUM')
	button:SetSize(Scaled(CARD_ITEM_SIZE - 2), Scaled(CARD_ITEM_SIZE - 2))

	button.icon = button:CreateTexture(nil, 'ARTWORK')
	button.icon:SetAllPoints(button)
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	button.cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
	button.cooldown:SetAllPoints(button)

	local highlight = button:CreateTexture(nil, 'HIGHLIGHT')
	highlight:SetAllPoints(button)
	highlight:SetColorTexture(1, 1, 1, 0.15)

	button:SetScript('OnEnter', function(self)
		if not self.logIndex then return end
		GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
		GameTooltip:SetQuestLogSpecialItem(self.logIndex)
		GameTooltip:Show()
	end)
	button:SetScript('OnLeave', GameTooltip_Hide)
	button:Hide()

	List.itemButton = button
	return button
end

function List.UpdateItemCooldown()
	local button = List.itemButton
	if not button or not button:IsShown() or not button.logIndex then return end
	local start, duration, enable = GetQuestLogSpecialItemCooldown(button.logIndex)
	if start then CooldownFrame_Set(button.cooldown, start, duration, enable) end
end

function List.PlaceItem()
	if InCombatLockdown() then
		BUI.Events:AfterCombat(List.PlaceItem, 'QuestList.Item')
		return
	end
	local card = List.card
	local entry = List.enabled and card and card:IsShown() and card.entry
	local logIndex = entry and entry.logIndex
	local link, texture = nil, nil
	if logIndex then link, texture = GetQuestLogSpecialItemInfo(logIndex) end

	if not link then
		if List.itemButton then List.itemButton:Hide() end
		List.WatchItemCooldown(false)
		return
	end

	local button = List.EnsureItemButton()
	local slot = card.itemSlot
	local left, top = slot:GetLeft(), slot:GetTop()
	if not left or not top then return end

	local inset = Pixel.PixelSize(1)
	button:SetAttribute('item', link)
	button.logIndex = logIndex
	button.icon:SetTexture(texture)
	button:ClearAllPoints()
	button:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left + inset, top - inset)
	button:Show()
	List.WatchItemCooldown(true)
	List.UpdateItemCooldown()
end

function List.Build()
	local panel = CreateFrame('Frame', 'BUI_QuestList', UIParent, 'BackdropTemplate')
	panel:SetFrameStrata(PANEL_STRATA)
	panel:SetFrameLevel(PANEL_LEVEL)
	panel:SetClampedToScreen(true)
	panel:SetMovable(true)
	panel:SetClipsChildren(true)
	Pixel.SetTemplate(panel, 0, 0, 0, 0, 0, 0, 0, 0, 1)
	panel:Hide()
	List.panel = panel

	List.BuildHeader(panel)
	List.BuildCard(panel)
	for _, key in ipairs(SECTION_ORDER) do List.BuildSection(panel, key) end
end

function List.Place()
	local settings = Tracker.Settings()
	local position = settings.listPosition
	if not position then
		local right, top, width = Tracker.CardBounds()
		if right then
			position = { x = right - UIParent:GetRight(), y = top - UIParent:GetTop(), width = width }
		else
			position = { x = DEFAULT_OFFSET_X, y = DEFAULT_OFFSET_Y, width = DEFAULT_WIDTH }
		end
		settings.listPosition = position
	end
	local panel = List.panel
	panel:ClearAllPoints()
	if Tracker.Docked() then
		local card, trackerFrame = Tracker.Card(), ObjectiveTrackerFrame
		local overlap = Pixel.PixelSize(1)
		panel:SetFrameStrata(trackerFrame:GetFrameStrata())
		panel:SetFrameLevel(trackerFrame:GetFrameLevel() + Tracker.DOCK_LIST_LEVEL)
		panel:SetPoint('TOPLEFT', card, 'BOTTOMLEFT', 0, overlap)
		panel:SetPoint('TOPRIGHT', card, 'BOTTOMRIGHT', 0, overlap)
		return
	end
	panel:SetFrameStrata(PANEL_STRATA)
	panel:SetFrameLevel(PANEL_LEVEL)
	panel:SetPoint('TOPRIGHT', UIParent, 'TOPRIGHT', position.x, position.y)
	panel:SetWidth(position.width or DEFAULT_WIDTH)
end

function List.Dock()
	if not List.enabled or not List.panel then return end
	List.Place()
	List.Refresh()
	List.RefreshSoon()
end

local function PlaceSection(section, top, inner, showRule, count, isClosed)
	section:ClearAllPoints()
	section:SetPoint('TOPLEFT', List.panel, 'TOPLEFT', Scaled(PAD), -top)
	section:SetWidth(inner)
	section.rule:SetShown(showRule)
	section.count:SetText(count)
	section.arrow:SetRotation(isClosed and 0 or EXPANDED_ROTATION)
	PaintSection(section)
	section:Show()
end

function List.Refresh()
	local panel = List.panel
	if not List.enabled or not panel or List.faded then return end
	local fontsChanged = ApplyAllFonts()
	List.waitingForItems = nil

	local settings = Tracker.Settings()
	local closedSections = settings.listClosedSections or {}
	local width = panel:GetWidth()
	local inner = width - Scaled(PAD * 2)
	Tracker.ApplyPanelStyle(panel)

	local top = 0
	local header = List.header
	local headerShown = settings.showHeaderRow ~= false and not Tracker.Docked()
	header:SetShown(headerShown)
	if headerShown then
		header:ClearAllPoints()
		header:SetPoint('TOPLEFT', panel, 'TOPLEFT', 0, -top)
		header:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', 0, -top)
		PaintRole(header.title, 'skinTitle')
		header.collapse.glyph:SetRotation(settings.listCollapsed and 0 or EXPANDED_ROTATION)
		List.SyncCog()
		top = top + Scaled(HEADER_HEIGHT)
	end

	local sections, focus = CollectEntries()
	local tracked = focus ~= nil or #sections.campaign + #sections.quests + #sections.crafting > 0
	List.WatchReagents(#sections.crafting > 0)
	local card = List.card
	local rowIndex = 0
	local firstElement = true

	if settings.listCollapsed then
		card:Hide()
		for _, section in pairs(List.sections) do section:Hide() end
	else
		if focus then
			local cardHeight = FillCard(card, focus, inner)
			card:ClearAllPoints()
			card:SetPoint('TOPLEFT', panel, 'TOPLEFT', Scaled(PAD), -top)
			card:SetSize(inner, cardHeight)
			card:Show()
			top = top + cardHeight + Scaled(CARD_GAP)
			firstElement = false
		else
			card.entry = nil
			card:Hide()
		end

		for _, key in ipairs(SECTION_ORDER) do
			local entries = sections[key]
			local section = List.sections[key]
			if #entries > 0 then
				local isClosed = closedSections[key] == true
				PlaceSection(section, top, inner, not firstElement, #entries, isClosed)
				top = top + Scaled(SECTION_HEIGHT)
				firstElement = false
				if not isClosed then
					for _, entry in ipairs(entries) do
						rowIndex = rowIndex + 1
						local row = List.AcquireRow(rowIndex)
						row:ClearAllPoints()
						row:SetPoint('TOPLEFT', panel, 'TOPLEFT', Scaled(PAD), -top)
						row:SetWidth(inner)
						local rowHeight = FillRow(row, entry, inner)
						row:SetHeight(rowHeight)
						row:Show()
						top = top + rowHeight
					end
				end
			else
				section:Hide()
			end
		end
	end

	for index = rowIndex + 1, #List.rows do
		List.rows[index].entry = nil
		List.rows[index]:Hide()
	end

	local maxHeight = settings.maxHeight or DEFAULT_MAX_HEIGHT
	panel:SetHeight(math.min(top + Scaled(PAD / 2), maxHeight))
	panel:SetShown(tracked and top > 0)
	List.PlaceItem()
	Guests.Dock()
	if fontsChanged then List.RedrawSoon() end
end

function List.Redraw()
	for fontString in pairs(List.texts) do
		local text = fontString:GetText()
		fontString:SetText('')
		fontString:SetText(text)
	end
	List.Refresh()
end

function List.Repaint()
	local panel = List.panel
	if not List.enabled or not panel or List.faded or not panel:IsShown() then return end
	Tracker.ApplyPanelStyle(panel)
	PaintRole(List.header.title, 'skinTitle')
	if List.card:IsShown() then PaintCard(List.card) end
	for _, section in pairs(List.sections) do PaintSection(section) end
	for _, row in ipairs(List.rows) do
		if row:IsShown() and row.entry then PaintRow(row) end
	end
end

List.RefreshSoon = BUI.Dispatcher.NewDelayed(List.Refresh, REFRESH_DELAY)
List.RedrawSoon = BUI.Dispatcher.NewDelayed(List.Redraw, REFRESH_DELAY)

local function OnRefreshEvent(event)
	if event == 'GET_ITEM_INFO_RECEIVED' and not List.waitingForItems then return end
	List.RefreshSoon()
end

function List.WatchReagents(wanted)
	if wanted == List.watchingReagents then return end
	List.watchingReagents = wanted
	for _, event in ipairs(REAGENT_EVENTS) do
		if wanted then
			BUI.Events:Register(event, 'QuestList.Reagents', OnRefreshEvent)
		else
			BUI.Events:Unregister(event, 'QuestList.Reagents')
		end
	end
end

function List.WatchItemCooldown(wanted)
	if wanted == List.watchingCooldown then return end
	List.watchingCooldown = wanted
	if wanted then
		BUI.Events:Register('BAG_UPDATE_COOLDOWN', 'QuestList.ItemCooldown', List.UpdateItemCooldown)
	else
		BUI.Events:Unregister('BAG_UPDATE_COOLDOWN', 'QuestList.ItemCooldown')
	end
end

function List.Wire()
	for _, event in ipairs(REFRESH_EVENTS) do BUI.Events:Register(event, 'QuestList.Refresh', OnRefreshEvent) end
end

function List.Unwire()
	for _, event in ipairs(REFRESH_EVENTS) do BUI.Events:Unregister(event, 'QuestList.Refresh') end
	List.WatchReagents(false)
	List.WatchItemCooldown(false)
end

function List.Active()
	return List.enabled
end

local function Wanted()
	if not Tracker.Enabled() then return false end
	local settings = Tracker.Settings()
	if settings.questList == false or settings.trackerHidden == true then return false end
	if C_ChallengeMode.IsChallengeModeActive() then return false end
	local _, _, difficulty = GetInstanceInfo()
	return difficulty ~= DifficultyUtil.ID.DungeonChallenge
end

function List.Sync()
	local wanted = Wanted()
	if wanted == List.enabled then
		if wanted then
			Tracker.Sync()
			List.RefreshSoon()
		end
		return
	end

	List.enabled = wanted
	if wanted then
		if not List.panel then List.Build() end
		List.Place()
		List.panel:SetShown(not List.faded)
		if not List.faded then
			List.Wire()
			List.Refresh()
			List.RefreshSoon()
		end
	else
		List.Unwire()
		if List.panel then List.panel:Hide() end
		List.PlaceItem()
		Guests.Release()
	end
	Tracker.Sync()
end

List.SyncSoon = BUI.Dispatcher.New(List.Sync)

function List.SetFaded(faded)
	faded = faded == true
	if faded == List.faded then return end
	List.faded = faded
	if List.itemButton then List.itemButton:SetAlpha(faded and 0 or 1) end
	if not List.enabled or not List.panel then return end
	List.panel:SetShown(not faded)
	if faded then
		List.Unwire()
		return
	end
	List.Wire()
	List.Refresh()
	List.RefreshSoon()
end

local function FadeForPetBattle(active)
	if List.panel then List.panel:SetAlpha(active and 0 or 1) end
end

for _, event in ipairs(SYNC_EVENTS) do BUI.Events:Register(event, 'QuestList.Sync', List.SyncSoon) end
BUI.Visibility.OnPetBattle('QuestList', FadeForPetBattle)
