local _, BUI = ...

local Premade = BUI.Premade
local BUILib = BUI.BUILibClient
local Widget = BUILib.Widget
local Skin = BUI.Skinning
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local Scale = Pixel.Scale
local IsSecret = BUI.Tools.IsSecretValue
local PALETTE = Skin.PALETTE

local context, Settings, Realms = Premade.context, Premade.Settings, Premade.Realms
local Panel, Strip, Bar, Look, Comp = Premade.Panel, Premade.Strip, Premade.Bar, Premade.Look, Premade.Comp
local Text, Rule, Icon, GlyphOnly = Premade.Text, Premade.Rule, Premade.Icon, Premade.GlyphOnly
local WINDOW, TILE, BAR, ROW, PANEL, ALPHA = Premade.WINDOW, Premade.TILE, Premade.BAR, Premade.ROW, Premade.PANEL, Premade.ALPHA
local ROLES, ROLE_ATLAS, ROLE_NAMES = Premade.ROLES, Premade.ROLE_ATLAS, Premade.ROLE_NAMES
local SLOT_ROLES, SLOT_RANK = Premade.SLOT_ROLES, Premade.SLOT_RANK
local BUTTON_HEIGHT, FALLBACK_ICON, ANY = Premade.BUTTON_H, Premade.FALLBACK_ICON, Premade.ANY
local REGIONS, DUNGEON_CATEGORY = Premade.REGIONS, Premade.DUNGEON_CATEGORY

local KEY = 'Skinning.PremadeListing'
local SIDE = { width = 240, pad = 12, inner = 216, header = 18, section = 16, number = 70 }
local TOGGLE = { height = 24, gap = 4 }
local FORM = { top = 14, caption = 18, gap = 12, pad = 14, field = 30, note = 84, inset = 10, maxTiles = 15 }
FORM.bodyTop = TILE.top + TILE.size + 14
local MORE = { width = 300, rows = 12, gap = 8 }
local CARD = { top = 62, height = 62, inset = 11, textX = 61, textRight = 200, line = 15 }
local LINE = { height = 26, pad = 4, role = 16, roleGap = 2, nameX = 88, itemLevel = 36, rating = 40, best = 32, gap = 8, actions = 146 }

local OVERFILL_CAUTION = 'An invite is still pending, so this one goes past the free spots.'
local OVERFILL_WARNING = 'Someone you already invited has not answered yet, so this invite turns the group into a raid.\n\nTurn it back into a party before you start.'
local STYLES = {}
for value, item in ipairs(Premade.PLAYSTYLES) do STYLES[value] = { value = value, label = item.label } end
local LUST = tInvert(Comp.lust)

local finder, listing, applicants
local form = { choices = {}, more = {}, activities = {} }
local appFilter = {}
local shown, cards, applicantRealms = {}, {}, {}
local PaintForm, RefreshApplicants
local QueuePaint = BUI.Dispatcher.New(function() PaintForm() end)
local QueueApplicants = BUI.Dispatcher.New(function() RefreshApplicants() end)

local function Plain(value)
	if IsSecret(value) then return nil end
	return value
end

local function Colored(role, text)
	return '|cff' .. BUI.Hex(Painter.Color(role)) .. text .. '|r'
end

local function IsLeader()
	return not IsInGroup(LE_PARTY_CATEGORY_HOME) or UnitIsGroupLeader('player', LE_PARTY_CATEGORY_HOME)
end

-- counts you too when you're on your own
local function GroupSize() return math.max(1, GetNumGroupMembers(LE_PARTY_CATEGORY_HOME)) end

local function ResetAppFilter()
	Mixin(appFilter, { TANK = true, HEALER = true, DAMAGER = true, comp = 'any', lust = false, rating = 0, itemLevel = 0 })
end
ResetAppFilter()

local ActivityArt
do
	local cache = {}

	-- icon, then the wide picture if there is one
	function ActivityArt(activityID)
		if not activityID then return FALLBACK_ICON end
		if not cache[activityID] then
			local info = C_LFGList.GetActivityInfoTable(activityID)
			local _, texture, wide
			if info then _, texture, _, wide = Premade.DungeonArt(info) end
			cache[activityID] = { icon = texture or FALLBACK_ICON, wide = wide }
		end
		return cache[activityID].icon, cache[activityID].wide
	end
end

local function CreatePage()
	local page = CreateFrame('Frame', nil, finder)
	page:SetAllPoints()
	page:Hide()
	finder.pages[#finder.pages + 1] = page
	return page
end

local function OpenPage(page)
	Strip.ShowSearch(false)
	page:Show()
	Pixel.SetScale(finder, Settings().scale)
	Strip.Hold()
end

local function ClosePage(page, now)
	BUI.Events:UnregisterAll(KEY)
	if not page or not page:IsShown() then return end
	Premade.HidePanel()
	page:Hide()
	Strip.Release(now)
end

local NumberBox, PaintNumber
do
	function PaintNumber(box)
		if box:HasFocus() then return end
		local value = box.values[box.key]
		box:SetText(value > 0 and tostring(value) or '')
		box.hint:SetShown(value == 0)
	end

	-- keeps values[key] on whatever you type
	function NumberBox(parent, width, values, key, OnTyped)
		local box = CreateFrame('EditBox', nil, parent, 'BackdropTemplate')
		box.values, box.key = values, key
		box:SetSize(Scale(width), Scale(BUTTON_HEIGHT))
		Skin.PaintBackdrop(box, PALETTE.card)
		Pixel.ApplyFont(box, 12, BUILib.Font, '')
		Painter.Text(box, 'skinTitle')
		box:SetJustifyH('CENTER')
		box:SetNumeric(true)
		box:SetMaxLetters(4)
		box:SetAutoFocus(false)
		box.hint = Text(box, 11, 'skinLabel', 'CENTER')
		box.hint:SetPoint('CENTER')
		box.hint:SetText(ANY)

		box:SetScript('OnTextChanged', function(_, userInput)
			if not userInput then return end
			values[key] = tonumber(box:GetText()) or 0
			OnTyped()
		end)
		box:SetScript('OnEnterPressed', box.ClearFocus)
		box:SetScript('OnEscapePressed', box.ClearFocus)
		box:SetScript('OnEditFocusGained', function() box.hint:Hide() end)
		box:SetScript('OnEditFocusLost', PaintNumber)
		return box
	end
end

local function OwnedKey()
	local activityID, groupID, level = C_LFGList.GetOwnedKeystoneActivityAndGroupAndLevel()
	if activityID then return activityID, groupID, level end
	return C_LFGList.GetOwnedKeystoneActivityAndGroupAndLevel(true)
end

local ReadChoices, ReadActivities, SelectedKey, SelectedMore, Choose, SelectActivity, SetStyle
do
	local function ActivityInfo(activityID)
		return activityID and C_LFGList.GetActivityInfoTable(activityID)
	end

	local function ActivityName(info)
		return info.shortName and info.shortName ~= '' and info.shortName or info.fullName
	end

	local function ByOrder(left, right)
		if left.order ~= right.order then return left.order < right.order end
		return left.label < right.label
	end

	local function AddGroups(list, seen, filters)
		for _, groupID in ipairs(C_LFGList.GetAvailableActivityGroups(form.category, filters)) do
			local key = 'g' .. groupID
			if not seen[key] then
				seen[key] = true
				local name, order = C_LFGList.GetActivityGroupInfo(groupID)
				local first = C_LFGList.GetAvailableActivities(form.category, groupID, filters)[1]
				list[#list + 1] = { key = key, groupID = groupID, label = name or '', order = order or 0, art = first }
			end
		end
	end

	-- group 0 is everything that isn't in a group
	local function AddLoose(list, seen, filters)
		for _, activityID in ipairs(C_LFGList.GetAvailableActivities(form.category, 0, filters)) do
			local key = 'a' .. activityID
			local info = not seen[key] and ActivityInfo(activityID)
			if info then
				seen[key] = true
				list[#list + 1] = { key = key, activityID = activityID, label = ActivityName(info), order = info.orderIndex or 0, art = activityID }
			end
		end
	end

	local function Collect(seen, filters)
		local list = {}
		AddGroups(list, seen, filters)
		AddLoose(list, seen, filters)
		table.sort(list, ByOrder)
		return list
	end

	-- this season gets a tile each, the rest goes behind the +n one
	function ReadChoices()
		form.choices, form.more = {}, {}
		local info = C_LFGList.GetLfgCategoryInfo(form.category)
		if not info or info.autoChooseActivity then return end

		local seen = {}
		local current = form.category == DUNGEON_CATEGORY and Enum.LFGListFilter.CurrentSeason or Enum.LFGListFilter.Recommended
		form.choices = Collect(seen, bit.bor(form.filters, current))
		form.more = Collect(seen, form.filters)
		if #form.choices == 0 then form.choices, form.more = form.more, {} end
		for index = #form.choices, FORM.maxTiles + 1, -1 do table.insert(form.more, 1, table.remove(form.choices, index)) end
	end

	function ReadActivities()
		form.activities = {}
		if (form.groupID or 0) == 0 then return end
		for _, activityID in ipairs(C_LFGList.GetAvailableActivities(form.category, form.groupID, form.filters)) do
			local info = ActivityInfo(activityID)
			if info then
				local label = info.isMythicPlusActivity and PLAYER_DIFFICULTY_MYTHIC_PLUS or ActivityName(info)
				form.activities[#form.activities + 1] = { activityID = activityID, label = label, order = info.orderIndex or 0 }
			end
		end
		table.sort(form.activities, ByOrder)
	end

	function SelectedKey()
		if (form.groupID or 0) ~= 0 then return 'g' .. form.groupID end
		return form.activityID and 'a' .. form.activityID
	end

	function SelectedMore()
		local key = SelectedKey()
		for _, choice in ipairs(form.more) do
			if choice.key == key then return choice end
		end
	end

	local function Difficulty(info)
		if info.isMythicPlusActivity then return 'mythicPlus' end
		if info.isMythicActivity then return 'mythic' end
		if info.isHeroicActivity then return 'heroic' end
		if info.isNormalActivity then return 'normal' end
	end

	-- your own key wins, then the difficulty you already had
	local function PickActivity(groupID)
		local keyActivity, keyGroup = OwnedKey()
		if keyGroup == groupID then return keyActivity end

		local current = ActivityInfo(form.activityID)
		local wanted = current and Difficulty(current)
		local activities = C_LFGList.GetAvailableActivities(form.category, groupID, form.filters)
		for _, activityID in ipairs(activities) do
			local info = wanted and ActivityInfo(activityID)
			if info and Difficulty(info) == wanted then return activityID end
		end
		return activities[1]
	end

	local function SetPrebuiltTitle()
		local info = ActivityInfo(form.activityID)
		if not info then return end
		if info.isMythicPlusActivity or IsActivityLockedForCustomText(form.category, form.activityID) then
			C_LFGList.SetEntryTitle(form.activityID, form.groupID or 0, nil, form.playstyle)
		end
	end

	function SelectActivity(activityID)
		local info = ActivityInfo(activityID)
		if form.editMode or not info then return end
		form.activityID, form.groupID = activityID, info.groupFinderActivityGroupID
		SetPrebuiltTitle()
		ReadActivities()
		PaintForm()
	end

	function Choose(choice)
		SelectActivity(choice.groupID and PickActivity(choice.groupID) or choice.activityID)
	end

	function SetStyle(value)
		local previous = form.playstyle
		form.playstyle = value
		if form.activityID and C_LFGList.DoesEntryTitleMatchPrebuiltTitle(form.activityID, form.groupID or 0, Enum.LFGEntryPlaystyle.None, previous) then
			SetPrebuiltTitle()
		end
	end
end

local function Creation() return LFGListFrame.EntryCreation end

local function OpenMore(button)
	if not form.editMode then Panel.Open(button) end
end

function Panel.BUILDERS.more(kind)
	local panel = Panel.Create(kind, MORE.width)
	local width, height = MORE.width - PANEL.pad * 2, MORE.rows * PANEL.checkRow
	local top = PANEL.pad + BUTTON_HEIGHT + MORE.gap
	local rows, query = {}, ''
	local search = Skin.CreateSearchBox(panel, width, function(text)
		query = text
		panel:Refresh()
	end)
	search:SetPoint('TOPLEFT', Scale(PANEL.pad), Scale(-PANEL.pad))

	local area = CreateFrame('Frame', nil, panel)
	area:SetPoint('TOPLEFT', Scale(PANEL.pad), Scale(-top))
	area:SetSize(Scale(width), Scale(height))
	local _, list = Skin.CreateScrollArea(area, PANEL.checkRow, 0)
	local emptyText = Skin.CreateEmptyText(panel, area)
	emptyText:SetText('Nothing matches.')
	panel:SetHeight(Scale(top + height + PANEL.pad))

	local function PickMore(check)
		Premade.HidePanel()
		Choose(check.choice)
	end

	local function FillRow(index, choice)
		local check = rows[index] or Panel.CheckRow(list, width - 20, PickMore, FALLBACK_ICON)
		rows[index] = check
		check.choice = choice
		check.icon:SetTexture((ActivityArt(choice.art)))
		check.text:SetText(choice.label)
		check:SetPoint('TOPLEFT', 0, -Scale((index - 1) * PANEL.checkRow))
		Panel.SetChecked(check, choice.key == SelectedKey())
		check:Show()
	end

	function panel:Refresh()
		local count = 0
		for _, choice in ipairs(form.more) do
			if choice.label:lower():find(query, 1, true) then
				count = count + 1
				FillRow(count, choice)
			end
		end
		for index = count + 1, #rows do rows[index]:Hide() end
		list:SetHeight(math.max(1, Scale(count * PANEL.checkRow)))
		emptyText:SetShown(count == 0)
	end
	return panel
end

local LayoutTiles, PaintTiles
do
	local tiles, more = {}, nil

	local function AddMore()
		more = Bar.Tile(listing, { label = 'Other activities', texture = 'Interface/Buttons/WHITE8X8' }, OpenMore)
		more.kind = 'more'
		more.icon:SetVertexColor(0.16, 0.16, 0.19)
	end

	local function CreateTile()
		local tile = Bar.Tile(listing, { texture = FALLBACK_ICON }, function(self) Choose(self.choice) end)
		tile.badge = tile:CreateFontString(nil, 'OVERLAY')
		Pixel.ApplyFont(tile.badge, 11, BUILib.Font, 'OUTLINE')
		tile.badge:SetPoint('BOTTOMRIGHT', Scale(-1), Scale(1))
		Painter.Text(tile.badge, 'skinTitle')
		return tile
	end

	local function FillTile(index, choice, keyGroup, keyLevel)
		local tile = tiles[index] or CreateTile()
		tiles[index] = tile
		tile.choice, tile.label = choice, choice.label
		tile.art, tile.wideArt = ActivityArt(choice.art)
		tile.isFull = form.category ~= DUNGEON_CATEGORY
		tile.badge:SetText(choice.groupID and choice.groupID == keyGroup and '+' .. keyLevel or '')
		tile:Show()
		return tile
	end

	function LayoutTiles()
		if not more then AddMore() end
		local _, keyGroup, keyLevel = OwnedKey()
		local row = {}
		for index, choice in ipairs(form.choices) do row[index] = FillTile(index, choice, keyGroup, keyLevel) end
		for index = #row + 1, #tiles do tiles[index]:Hide() end

		more:SetShown(#form.more > 0)
		if #form.more > 0 then
			more.short = '+' .. #form.more
			more.gap = #row > 0 and 10 or TILE.gap
			row[#row + 1] = more
		end
		Bar.Lay(listing, row)
	end

	function PaintTiles()
		for _, tile in ipairs(tiles) do
			if tile:IsShown() then Bar.PaintTile(tile, tile.choice.key == SelectedKey()) end
		end
		Painter.Text(more.name, SelectedMore() and 'skinTitle' or 'skinLabel')
	end
end

local function Caption(parent, text)
	local caption = Text(parent, 10, 'skinLabel')
	caption:SetText(text:upper())
	return caption
end

local BuildSide, PaintSide
do
	local side, styleButtons, difficultyButtons = nil, {}, {}

	local function PaintSegment(button)
		local red, green, blue = BUILib.Theme.GetAccent()
		button.lit:SetColorTexture(red, green, blue, button.isOn and 0.22 or 0)
		if button.isOn then
			Pixel.SetBorderColor(button, red, green, blue, 1)
		else
			Pixel.SetBorderColor(button, unpack(button:IsMouseOver() and Skin.HoverColor() or Look.faint))
		end
		Painter.Text(button.label, button.isOn and 'skinTitle' or 'skinLabel')
		button:SetAlpha(button.isLocked and ALPHA.dimmed or 1)
	end

	local function Segment(parent, onClick)
		local button = Skin.SmallButton(parent, BUTTON_HEIGHT, BUTTON_HEIGHT, '')
		local edge = Pixel.PixelSize(1)
		button.lit = button:CreateTexture(nil, 'BACKGROUND', nil, 1)
		button.lit:SetPoint('TOPLEFT', edge, -edge)
		button.lit:SetPoint('BOTTOMRIGHT', -edge, edge)
		button.label:SetWordWrap(false)
		button:SetScript('OnClick', onClick)
		button:HookScript('OnEnter', PaintSegment)
		button:HookScript('OnLeave', PaintSegment)
		return button
	end

	-- two to a row, borders on top of each other, a lone last one gets the whole row
	local function PlaceSegments(buttons, count)
		local edge, height = Pixel.PixelSize(1), Scale(BUTTON_HEIGHT)
		for index, button in ipairs(buttons) do
			local column, row = (index - 1) % 2, math.floor((index - 1) / 2)
			local columns = math.min(2, count - row * 2)
			local left, right = Scale(SIDE.inner * column / columns), Scale(SIDE.inner * (column + 1) / columns)
			local overlap = column > 0 and edge or 0
			button:SetShown(index <= count)
			if index <= count then
				button:ClearAllPoints()
				button:SetPoint('TOPLEFT', left - overlap, -(height - edge) * row)
				button:SetSize(right - left + overlap, height)
				button.label:SetWidth(right - left - Scale(8))
			end
		end
		local rows = math.ceil(count / 2)
		return rows * height - (rows - 1) * edge
	end

	local function PaintDifficulties()
		for index, item in ipairs(form.activities) do
			local button = difficultyButtons[index] or Segment(side.difficulties, function(self) SelectActivity(self.item.activityID) end)
			difficultyButtons[index] = button
			button.item, button.isOn = item, item.activityID == form.activityID
			button.isLocked = form.editMode and not button.isOn
			button.label:SetText(item.label)
		end
		side.difficulties:SetHeight(PlaceSegments(difficultyButtons, #form.activities))
		for index = 1, #form.activities do PaintSegment(difficultyButtons[index]) end
	end

	local function PlaceAt(region, y)
		region:ClearAllPoints()
		region:SetPoint('TOPLEFT', Scale(SIDE.pad), -y)
	end

	function PaintSide(activity)
		local gap, caption, y = Scale(FORM.gap), Scale(FORM.caption), Scale(FORM.top)
		local hasDifficulties = #form.activities > 1
		side.difficultyCaption:SetShown(hasDifficulties)
		side.difficulties:SetShown(hasDifficulties)
		if hasDifficulties then
			PaintDifficulties()
			PlaceAt(side.difficultyCaption, y)
			PlaceAt(side.difficulties, y + caption)
			y = y + caption + side.difficulties:GetHeight() + gap
		end

		PlaceAt(side.styleCaption, y)
		PlaceAt(side.styles, y + caption)
		y = y + caption + side.styles:GetHeight() + gap
		for _, button in ipairs(styleButtons) do
			button.isOn = button.item.value == form.playstyle
			PaintSegment(button)
		end

		PlaceAt(side.itemLevel, y)
		PaintNumber(side.itemLevel.box)
		side.rating:SetShown(activity and (activity.isMythicPlusActivity or activity.isRatedPvpActivity) or false)
		side.rating.label:SetText(activity and activity.isRatedPvpActivity and 'MIN RATING' or 'MIN SCORE')
		PlaceAt(side.rating, y + Scale(BUTTON_HEIGHT) + gap)
		PaintNumber(side.rating.box)
	end

	local function NumberLine(label, key)
		local line = CreateFrame('Frame', nil, side)
		line:SetSize(Scale(SIDE.inner), Scale(BUTTON_HEIGHT))
		line.label = Caption(line, label)
		line.label:SetPoint('LEFT')
		line.box = NumberBox(line, 88, form, key, QueuePaint)
		line.box:SetPoint('RIGHT')
		return line
	end

	function BuildSide()
		local edge = Pixel.PixelSize(1)
		side = CreateFrame('Frame', nil, listing)
		side:SetPoint('TOPLEFT', 0, -Scale(FORM.bodyTop))
		side:SetPoint('BOTTOMLEFT')
		side:SetWidth(Scale(SIDE.width))
		local rule = Rule(side)
		rule:SetWidth(edge)
		rule:SetPoint('TOPRIGHT')
		rule:SetPoint('BOTTOMRIGHT', 0, edge)

		side.difficultyCaption = Caption(side, LFG_LIST_DIFFICULTY)
		side.difficulties = CreateFrame('Frame', nil, side)
		side.difficulties:SetWidth(Scale(SIDE.inner))
		side.styleCaption = Caption(side, GROUP_FINDER_FILTER_PLAYSTYLE)
		side.styles = CreateFrame('Frame', nil, side)
		for index, item in ipairs(STYLES) do
			local button = Segment(side.styles, function()
				SetStyle(item.value)
				PaintForm()
			end)
			button.item = item
			button.label:SetText(item.label)
			styleButtons[index] = button
		end
		side.styles:SetSize(Scale(SIDE.inner), PlaceSegments(styleButtons, #STYLES))
		side.itemLevel = NumberLine('Min item level', 'itemLevel')
		side.rating = NumberLine('Min score', 'rating')
	end
end

-- typing goes into Blizzard's boxes, these only show it
local TextField, MirrorField
do
	function MirrorField(field)
		local box = field.box
		local isFocused = box:HasFocus()
		field.text:SetText(box:GetText())
		field.hint:SetShown(Plain(box:GetText()) == '' and not isFocused)
		field:SetAlpha(box:IsEnabled() and 1 or ALPHA.dimmed)
		if field.caret then Strip.PlaceCaret(field.caret, box, isFocused) end
		local edge = isFocused and Skin.SELECTED_COLOR or field:IsMouseOver() and Skin.HoverColor() or Look.faint
		Pixel.SetBorderColor(field, unpack(edge))
	end

	local function EnterField(field)
		if field.box:IsEnabled() then
			Pixel.SetBorderColor(field, unpack(Skin.HoverColor()))
			return
		end
		local reason = GetLFGLockedTooltip(form.activityID)
		if reason == '' then return end
		GameTooltip:SetOwner(field, 'ANCHOR_TOP')
		GameTooltip:SetText(reason, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end

	local function LeaveField(field)
		MirrorField(field)
		GameTooltip:Hide()
	end

	local function PlaceText(text, isTall)
		local inset = Scale(FORM.inset)
		if isTall then
			text:SetPoint('TOPLEFT', inset, -inset)
			text:SetPoint('TOPRIGHT', -inset, -inset)
			text:SetJustifyV('TOP')
		else
			text:SetPoint('LEFT', inset, 0)
			text:SetPoint('RIGHT', -inset, 0)
		end
	end

	function TextField(parent, height, hint, box, isTall)
		local field = CreateFrame('Button', nil, parent, 'BackdropTemplate')
		field.box = box
		field:SetHeight(Scale(height))
		Skin.PaintBackdrop(field, PALETTE.card)
		field.text = Text(field, 12, 'skinTitle')
		field.hint = Text(field, 11, 'skinLabel')
		field.hint:SetText(hint)
		PlaceText(field.text, isTall)
		PlaceText(field.hint, isTall)
		if isTall then
			field.text:SetWordWrap(true)
			field.text:SetMaxLines(4)
		else
			field.caret = Strip.Caret(field, field.text, 12)
		end

		field:SetScript('OnClick', function()
			if box:IsEnabled() then box:SetFocus() end
		end)
		field:SetScript('OnEnter', EnterField)
		field:SetScript('OnLeave', LeaveField)
		return field
	end
end

local function HasNoName()
	local name = Plain(Creation().Name:GetText())
	return name ~= nil and not name:find('%S')
end

local function LevelProblem(activity)
	local itemLevel, _, pvpItemLevel = GetAverageItemLevel()
	if activity.isPvpActivity then
		if form.itemLevel > pvpItemLevel then return LFG_LIST_PVP_ILVL_ABOVE_YOURS end
	elseif form.itemLevel > itemLevel then
		return LFG_LIST_ILVL_ABOVE_YOURS
	end
	if form.rating == 0 then return nil end
	if activity.isMythicPlusActivity and not C_LFGList.ValidateRequiredDungeonScore(form.rating) then return LFG_LIST_DUNGEON_SCORE_ABOVE_YOURS end
	if activity.isRatedPvpActivity and not C_LFGList.ValidateRequiredPvpRatingForActivity(form.activityID, form.rating) then return LFG_LIST_PVP_RATING_ABOVE_YOURS end
end

-- same checks Blizzard's own button does
local function Problem(activity)
	if not activity then return 'Pick what the group is for.' end
	local maxPlayers = activity.maxNumPlayers or 0
	if maxPlayers > 0 and GetNumGroupMembers(LE_PARTY_CATEGORY_HOME) >= maxPlayers then return LFG_LIST_TOO_MANY_FOR_ACTIVITY:format(maxPlayers) end
	if form.playstyle == 0 then return GROUP_FINDER_PLAYSTYLE_REQUIRED end
	if activity.isMythicPlusActivity and not C_LFGList.IsPlayerAuthenticatedForLFG(activity.categoryID) and not C_LFGList.GetKeystoneForActivity(form.activityID) then
		return LFG_AUTHENTICATOR_BUTTON_MYTHIC_PLUS_TOOLTIP
	end
	if HasNoName() then return LFG_LIST_MUST_HAVE_NAME end
	return LevelProblem(activity) or LFGListUtil_GetActiveQueueMessage(false)
end

local function KeyText()
	local mapID = form.category == DUNGEON_CATEGORY and C_MythicPlus.GetOwnedKeystoneChallengeMapID()
	if not mapID then return '' end
	local level, dungeon = C_MythicPlus.GetOwnedKeystoneLevel() or 0, C_ChallengeMode.GetMapUIInfo(mapID) or ''
	return 'Your keystone  ' .. Colored('skinTitle', ('+%d %s'):format(level, dungeon))
end

local function SubmitText()
	if form.isWorking then return 'Listing...' end
	return form.editMode and 'Save changes' or 'List group'
end

function PaintForm()
	if not listing or not listing:IsShown() then return end
	local activity = form.activityID and C_LFGList.GetActivityInfoTable(form.activityID)
	PaintTiles()
	PaintSide(activity)
	MirrorField(listing.title)
	MirrorField(listing.description)
	listing.keyText:SetText(KeyText())

	local submit = listing.submit
	submit.blocker = Problem(activity)
	submit:SetAlpha((submit.blocker or form.isWorking) and ALPHA.dimmed or 1)
	submit.label:SetText(SubmitText())
	for _, button in ipairs({ submit, listing.back }) do
		Strip.FitButton(button)
		Look.Rest(button)
	end
end

local function ListingData()
	local activity = C_LFGList.GetActivityInfoTable(form.activityID)
	local category = C_LFGList.GetLfgCategoryInfo(form.category)
	return {
		activityIDs = { form.activityID },
		isAutoAccept = false,
		isCrossFactionListing = category.allowCrossFaction and activity.allowCrossFaction and not form.sameFaction or false,
		isPrivateGroup = form.private,
		playstyle = Enum.LFGEntryPlaystyle.None,
		generalPlaystyle = form.playstyle,
		requiredDungeonScore = activity.isMythicPlusActivity and form.rating or 0,
		requiredItemLevel = form.itemLevel,
		requiredPvpRating = activity.isRatedPvpActivity and form.rating or 0,
	}
end

local function Submit(button)
	if form.isWorking then return end
	if button.blocker then return UIErrorsFrame:AddExternalErrorMessage(button.blocker) end

	local data = ListingData()
	local entry = form.editMode and C_LFGList.GetActiveEntryInfo()
	if entry then
		data.isAutoAccept, data.questID = entry.autoAccept, entry.questID
		-- cross faction can't be changed on a listing that's up
		if entry.isCrossFactionListing == data.isCrossFactionListing then
			C_LFGList.UpdateListing(data)
		else
			C_LFGList.RemoveListing()
			C_LFGList.CreateListing(data)
		end
		LFGListFrame_SetActivePanel(LFGListFrame, LFGListFrame.ApplicationViewer)
		return
	end

	if not C_LFGList.CreateListing(data) then return end
	form.isWorking = true
	ResetAppFilter()
	Creation().Name:ClearFocus()
	Creation().Description.EditBox:ClearFocus()
	PaintForm()
end

local function LeaveForm()
	if form.isFromSearch then
		LFGListFrame_SetActivePanel(LFGListFrame, LFGListFrame.SearchPanel)
	else
		Creation().CancelButton:Click()
	end
end

local function BuildForm()
	listing = CreatePage()
	local edge, top = Pixel.PixelSize(1), Scale(FORM.bodyTop)
	local rule = Rule(listing)
	rule:SetHeight(edge)
	rule:SetPoint('TOPLEFT', edge, -top)
	rule:SetPoint('TOPRIGHT', -edge, -top)
	BuildSide()

	local main = CreateFrame('Frame', nil, listing)
	main:SetPoint('TOPLEFT', Scale(SIDE.width), -top)
	main:SetPoint('BOTTOMRIGHT')
	local x, y = Scale(FORM.pad), FORM.top
	local function AddField(caption, height, hint, box, isTall)
		Caption(main, caption):SetPoint('TOPLEFT', x, -Scale(y))
		local field = TextField(main, height, hint, box, isTall)
		field:SetPoint('TOPLEFT', x, -Scale(y + FORM.caption))
		field:SetPoint('RIGHT', -x, 0)
		y = y + FORM.caption + height + FORM.gap
		return field
	end
	listing.title = AddField('Title', FORM.field, LFG_LIST_ENTER_NAME, Creation().Name)
	listing.description = AddField(DESCRIPTION, FORM.note, DESCRIPTION_OF_YOUR_GROUP, Creation().Description.EditBox, true)

	local submit = Skin.SmallButton(main, BAR.buttonPad * 2, BUTTON_HEIGHT, '')
	submit:SetPoint('BOTTOMRIGHT', Scale(-WINDOW.edge), Scale(WINDOW.footer))
	submit:SetScript('OnClick', Submit)
	submit:HookScript('OnEnter', Premade.ShowBlockerTip)
	submit:HookScript('OnLeave', GameTooltip_Hide)
	submit:HookScript('OnLeave', Look.Rest)
	local back = Skin.SmallButton(main, BAR.buttonPad * 2, BUTTON_HEIGHT, 'Back')
	back:SetPoint('RIGHT', submit, 'LEFT', -Scale(BAR.gap), 0)
	back:SetScript('OnClick', LeaveForm)
	back:HookScript('OnLeave', Look.Rest)
	listing.submit, listing.back = submit, back
	listing.keyText = Text(main, 11, 'skinLabel')
	listing.keyText:SetPoint('LEFT', main, 'BOTTOMLEFT', x, Scale(WINDOW.footer + BUTTON_HEIGHT / 2))
	listing.keyText:SetPoint('RIGHT', back, 'LEFT', -Scale(FORM.gap), 0)

	function listing.Relayout()
		LayoutTiles()
		PaintForm()
	end
end

local function LoadForm()
	local creation = Creation()
	local itemLevel = creation.PvpItemLevel:IsShown() and creation.PvpItemLevel or creation.ItemLevel
	form.category = creation.selectedCategory
	form.filters = bit.bor(creation.baseFilters or 0, creation.selectedFilters or 0)
	form.editMode = LFGListEntryCreation_IsEditMode(creation) == true
	form.activityID, form.groupID = creation.selectedActivity, creation.selectedGroup
	form.playstyle = creation.generalPlaystyle or 0
	form.itemLevel = tonumber(itemLevel.EditBox:GetText()) or 0
	form.rating = tonumber(creation.MythicPlusRating.EditBox:GetText()) or tonumber(creation.PVPRating.EditBox:GetText()) or 0
	form.private = form.editMode and creation.PrivateGroup.CheckButton:GetChecked() == true
	form.sameFaction = form.editMode and creation.CrossFactionGroup.CheckButton:GetChecked() == true
	form.isWorking = false
	if form.playstyle == 0 then SetStyle(Enum.LFGEntryGeneralPlaystyle.FunSerious) end

	ReadChoices()
	ReadActivities()
	listing.Relayout()
end

local function OnListingFailed()
	form.isWorking = false
	QueuePaint()
end

local function ShowForm()
	finder = Premade.Frame()
	form.isFromSearch = finder:IsShown() and finder.searchShown ~= false
	if not listing then BuildForm() end
	OpenPage(listing)
	LoadForm()
	BUI.Events:Register('LFG_LIST_ENTRY_CREATION_FAILED', KEY, OnListingFailed)
	BUI.Events:Register('GROUP_ROSTER_UPDATE', KEY, QueuePaint)
end

local CollectApplicants
do
	local STATUS_RANK = { applied = 1, invited = 2 }

	local function ReadMember(applicantID, index, activityID, activity)
		local name, class, _, _, itemLevel, _, tank, healer, damage, role, relationship, score, pvpItemLevel, _, _, specID, isLeaver = C_LFGList.GetApplicantMemberInfo(applicantID, index)
		local member = {
			name = name, class = class, TANK = tank, HEALER = healer, DAMAGER = damage, role = role,
			relationship = relationship, isLeaver = isLeaver, specID = Plain(specID), rating = 0, best = 0, isTimed = false,
			itemLevel = Plain(activity.isPvpActivity and pvpItemLevel or itemLevel) or 0,
		}
		member.realm = Plain(name) and Premade.RealmOf(name)
		if member.realm then
			applicantRealms[member.realm] = (applicantRealms[member.realm] or 0) + 1
			member.region = Premade.RegionOf(member.realm)
		end

		if activity.isRatedPvpActivity then
			local pvp = C_LFGList.GetApplicantPvpRatingInfoForListing(applicantID, index, activityID)
			member.rating = pvp and Plain(pvp.rating) or 0
			return member
		end
		member.rating = Plain(score) or 0
		if activity.isMythicPlusActivity then
			local best = C_LFGList.GetApplicantDungeonScoreForListing(applicantID, index, activityID)
			if best then member.best, member.isTimed = Plain(best.bestRunLevel) or 0, best.finishedSuccess == true end
		end
		return member
	end

	local function MemberPasses(member)
		if member.realm and Realms().hidden[member.realm] then return false end
		if member.region and Realms().hiddenRegions[member.region] then return false end
		if member.rating < appFilter.rating or member.itemLevel < appFilter.itemLevel then return false end
		local damage = appFilter.comp ~= 'any' and member.role == 'DAMAGER' and Comp.damage[member.specID]
		return not damage or damage == appFilter.comp
	end

	-- everyone has to pass, but one of them with the role or the lust is enough
	local function Passes(app)
		if app.status == 'invited' or app.status == 'inviteaccepted' then return true end
		local hasRole, hasLust = false, not appFilter.lust
		for _, member in ipairs(app.members) do
			if not MemberPasses(member) then return false end
			for _, role in ipairs(ROLES) do hasRole = hasRole or member[role] and appFilter[role] end
			hasLust = hasLust or LUST[member.class]
		end
		return hasRole and hasLust
	end

	local function BySort(left, right)
		local leftRank, rightRank = STATUS_RANK[left.status] or 3, STATUS_RANK[right.status] or 3
		if leftRank ~= rightRank then return leftRank < rightRank end
		if applicants.sort ~= 'newest' then
			local leftValue, rightValue = left.members[1][applicants.sort], right.members[1][applicants.sort]
			if leftValue ~= rightValue then return leftValue > rightValue end
		end
		return (left.info.displayOrderID or left.id) > (right.info.displayOrderID or right.id)
	end

	-- how many applied, and how many of those the filters hide
	function CollectApplicants(activityID, activity)
		local total = 0
		for _, applicantID in ipairs(C_LFGList.GetApplicants()) do
			local info = C_LFGList.GetApplicantInfo(applicantID)
			if info then
				total = total + 1
				local app = { id = applicantID, info = info, status = info.applicationStatus, members = {} }
				for index = 1, info.numMembers do app.members[index] = ReadMember(applicantID, index, activityID, activity) end
				if Passes(app) then shown[#shown + 1] = app end
			end
		end
		table.sort(shown, BySort)
		return total, total - #shown
	end
end

local CreateLine, FillLine
do
	local function EnterLine(line)
		local card = line:GetParent()
		Pixel.SetBorderColor(card, unpack(Skin.HoverColor()))
		LFGListApplicantMember_OnEnter(line)
		if not line.realm or not GameTooltip:IsOwned(line) then return end

		Premade.AddServerLines(line.realm)
		local name = Plain((C_LFGList.GetApplicantMemberInfo(card.applicantID, line.memberIdx)))
		if RaiderIO and name then RaiderIO.ShowProfile(GameTooltip, name:match('^[^-]+'), line.realm) end
		GameTooltip:Show()
	end

	local function LeaveLine(line)
		Pixel.SetBorderColor(line:GetParent(), unpack(PALETTE.edge))
		GameTooltip:Hide()
	end

	local function OpenMenu(line)
		local applicantID = line:GetParent().applicantID
		local name = Plain((C_LFGList.GetApplicantMemberInfo(applicantID, line.memberIdx)))
		if not name then return end
		Premade.ServerMenu(Premade.RealmOf(name), 'Hide applicants from this server', {
			{ title = Ambiguate(name, 'short') },
			{ text = WHISPER, callback = function() ChatFrameUtil.SendTell(name) end },
			{ text = 'Ignore and decline', callback = function()
				C_FriendList.AddIgnore(name)
				C_LFGList.DeclineApplicant(applicantID)
			end },
		})
	end

	local function RoleButton(line, slot)
		local button = CreateFrame('Button', nil, line)
		button:SetSize(Scale(LINE.role), Scale(LINE.role))
		button:SetPoint('LEFT', Scale(ROW.inset + (slot - 1) * (LINE.role + LINE.roleGap)), 0)
		button:SetMotionScriptsWhileDisabled(true)
		button.icon = button:CreateTexture(nil, 'ARTWORK')
		button.icon:SetAllPoints()
		button:SetScript('OnClick', function()
			C_LFGList.SetApplicantMemberRole(line:GetParent().applicantID, line.memberIdx, button.role)
		end)
		button:SetScript('OnEnter', function()
			Premade.ShowTip(button, 'ANCHOR_TOP', (button:IsEnabled() and 'Switch to ' or '') .. ROLE_NAMES[button.role])
		end)
		button:SetScript('OnLeave', GameTooltip_Hide)
		return button
	end

	local function RightText(line, size, role, width, anchor)
		local text = Text(line, size, role, 'RIGHT')
		text:SetWidth(Scale(width))
		if anchor then
			text:SetPoint('RIGHT', anchor, 'LEFT', Scale(-LINE.gap), 0)
		else
			text:SetPoint('RIGHT')
		end
		return text
	end

	-- memberIdx is what Blizzard's tooltip looks for
	function CreateLine(card, index)
		local line = CreateFrame('Button', nil, card)
		line:SetHeight(Scale(LINE.height))
		line:SetPoint('TOPLEFT', 0, -Scale(LINE.pad + (index - 1) * LINE.height))
		line:SetPoint('RIGHT', Scale(-LINE.actions), 0)
		line.memberIdx = index
		line.roles = {}
		for slot = 1, #ROLES do line.roles[slot] = RoleButton(line, slot) end
		line.spec = Icon(line, 18)
		line.spec:SetPoint('LEFT', Scale(64), 0)
		Skin.SquareIcon(line, line.spec, 1)
		line.name = Text(line, 12, 'skinText')
		line.name:SetPoint('LEFT', Scale(LINE.nameX), 0)
		line.name:SetWidth(Scale(170))
		line.best = RightText(line, 11, 'skinText', LINE.best)
		line.rating = RightText(line, 12, 'skinTitle', LINE.rating, line.best)
		line.itemLevel = RightText(line, 11, 'skinText', LINE.itemLevel, line.rating)
		line.tags = Text(line, 10, 'skinLabel')
		line.tags:SetPoint('LEFT', line.name, 'RIGHT', Scale(LINE.gap), 0)
		line.tags:SetPoint('RIGHT', line.itemLevel, 'LEFT', Scale(-LINE.gap), 0)
		line:RegisterForClicks('RightButtonUp')
		line:SetScript('OnClick', OpenMenu)
		line:SetScript('OnEnter', EnterLine)
		line:SetScript('OnLeave', LeaveLine)
		return line
	end

	local function FillRoles(line, member, canSwitch)
		local slot = 0
		for _, role in ipairs(ROLES) do
			if member[role] then
				slot = slot + 1
				local button, isAssigned = line.roles[slot], member.role == role
				button.role = role
				button.icon:SetAtlas(ROLE_ATLAS[role])
				button.icon:SetAlpha(isAssigned and 1 or ALPHA.emptyRole)
				button:SetEnabled(canSwitch and not isAssigned)
				button:Show()
			end
		end
		for index = slot + 1, #ROLES do line.roles[index]:Hide() end
	end

	local function NameText(member)
		local name = Plain(member.name)
		if not name then return member.name or '' end
		local color = RAID_CLASS_COLORS[member.class]
		local text = Ambiguate(name, 'short')
		if color then text = color:WrapTextInColorCode(text) end
		if not Settings().showServer then return text end
		return text .. '  ' .. Colored(Realms().flagged[member.realm] and 'danger' or 'skinLabel', member.realm)
	end

	local function TagText(member, specName)
		local tags = { specName }
		local damage = member.role == 'DAMAGER' and Comp.damage[member.specID]
		if damage then tags[#tags + 1] = Comp.labels[damage] end
		if LUST[member.class] then tags[#tags + 1] = Colored('positive', 'Lust') end
		if member.relationship then tags[#tags + 1] = member.relationship == 'guild' and 'Guild' or 'Friend' end
		if member.isLeaver then tags[#tags + 1] = Colored('danger', 'Leaver') end
		return table.concat(tags, '  ·  ')
	end

	local function RatingText(rating, activity)
		if rating == 0 then return '' end
		if activity.isMythicPlusActivity then return BUI.Tools.DungeonScoreColor(rating):WrapTextInColorCode(rating) end
		return activity.isRatedPvpActivity and rating or ''
	end

	function FillLine(line, member, status, activity)
		local specName, icon, _
		if member.specID then _, specName, _, icon = GetSpecializationInfoByID(member.specID) end
		FillRoles(line, member, status == 'applied')
		line.realm = member.realm
		line.spec:SetTexture(icon or FALLBACK_ICON)
		line.name:SetText(NameText(member))
		line.tags:SetText(TagText(member, specName))
		line.itemLevel:SetText(member.itemLevel > 0 and math.floor(member.itemLevel) or '')
		line.rating:SetText(RatingText(member.rating, activity))
		line.best:SetText(member.best > 0 and '+' .. member.best or '')
		Painter.Text(line.best, member.isTimed and 'skinText' or 'skinLabel')
	end
end

local PaintCards
do
	local DONE_TEXT = {
		inviteaccepted = 'Joined', invitedeclined = 'Declined invite', declined = 'Declined', declined_full = 'Declined',
		declined_delisted = 'Declined', cancelled = 'Cancelled', failed = 'Cancelled', timedout = 'Expired',
	}

	local function Invite(button)
		if button.blocker then return end
		local card = button:GetParent()
		local applicantID = card.applicantID
		local size = GroupSize() + card.numMembers + C_LFGList.GetNumInvitedApplicantMembers()
		if IsInRaid(LE_PARTY_CATEGORY_HOME) or size <= MAX_PARTY_MEMBERS + 1 then
			C_LFGList.InviteApplicant(applicantID)
		elseif button.caution then
			BUILib.Modals.Confirm({
				parent = PVEFrame,
				title = 'Invite past a full group',
				message = OVERFILL_WARNING,
				confirmText = INVITE,
				onConfirm = function()
					C_PartyInfo.ConfirmConvertToRaid()
					C_LFGList.InviteApplicant(applicantID)
				end,
			})
		else
			StaticPopup_Show('LFG_LIST_INVITING_CONVERT_TO_RAID', nil, nil, applicantID)
		end
	end

	local function CreateCard()
		local card = CreateFrame('Frame', nil, applicants.child, 'BackdropTemplate')
		Skin.PaintBackdrop(card, PALETTE.card)
		card.lines = {}
		card.decline = Skin.SmallButton(card, 64, BUTTON_HEIGHT, DECLINE)
		card.decline:SetPoint('RIGHT', Scale(-ROW.inset), 0)
		card.decline:SetScript('OnClick', function() C_LFGList.DeclineApplicant(card.applicantID) end)
		card.invite = Skin.SmallButton(card, 64, BUTTON_HEIGHT, INVITE)
		card.invite:SetPoint('RIGHT', card.decline, 'LEFT', Scale(-4), 0)
		card.invite:SetScript('OnClick', Invite)
		card.invite:HookScript('OnEnter', Premade.ShowBlockerTip)
		card.invite:HookScript('OnLeave', GameTooltip_Hide)
		card.status = Text(card, 11, 'skinTitle', 'RIGHT')
		card.status:SetPoint('RIGHT', Scale(-ROW.inset * 2), 0)

		card.cover = Strip.Cover(card)
		card.clear = GlyphOnly(card.cover, 10, 'x', function() C_LFGList.RemoveApplicant(card.applicantID) end)
		card.clear:SetPoint('RIGHT', Scale(-ROW.inset * 2), 0)
		card.clear:SetScript('OnEnter', function(button) button.glyph:SetVertexColor(unpack(Skin.HoverColor())) end)
		card.clear:SetScript('OnLeave', function(button) Painter.Tint(button.glyph, 'skinLabel') end)
		return card
	end

	local function StatusText(app)
		local pending = app.info.pendingApplicationStatus
		if pending == 'invited' then return 'Inviting...' end
		if pending then return 'Updating...' end
		return app.status == 'invited' and 'Invited' or ''
	end

	local function PaintInvite(card, isOpen, room, free)
		local invite, members = card.invite, card.numMembers
		invite.blocker = members > room and LFG_LIST_GROUP_TOO_FULL or nil
		invite.caution = members > free and not invite.blocker and OVERFILL_CAUTION or nil
		invite:SetShown(isOpen)
		invite:SetAlpha(invite.blocker and ALPHA.dimmed or 1)
		Painter.Text(invite.label, invite.caution and 'danger' or 'skinText')
	end

	local function FillCard(card, app, activity, isEmpowered)
		local info, status = app.info, app.status
		local isDone = DONE_TEXT[status] ~= nil and not info.pendingApplicationStatus
		card.applicantID, card.numMembers, card.isOpen = app.id, info.numMembers, isEmpowered and status == 'applied' and not info.pendingApplicationStatus
		for index, member in ipairs(app.members) do
			local line = card.lines[index] or CreateLine(card, index)
			card.lines[index] = line
			FillLine(line, member, status, activity)
			line:SetAlpha(isDone and ALPHA.dimmed or 1)
			line:Show()
		end
		for index = #app.members + 1, #card.lines do card.lines[index]:Hide() end

		card.decline:SetShown(card.isOpen)
		card.status:SetText(card.isOpen and '' or StatusText(app))
		Painter.Text(card.status, status == 'invited' and 'positive' or 'skinTitle')
		card.cover:SetShown(isDone)
		card.cover.label:SetText(isDone and DONE_TEXT[status]:upper() or '')
		card.clear:SetShown(isDone and isEmpowered)
	end

	function PaintCards(activity, isEmpowered)
		local maxPlayers = activity.maxNumPlayers or 0
		local room = (maxPlayers > 0 and maxPlayers or MAX_RAID_MEMBERS) - GroupSize()
		local free = room - C_LFGList.GetNumInvitedApplicantMembers()
		local y = 0
		for index, app in ipairs(shown) do
			local card = cards[index] or CreateCard()
			cards[index] = card
			local height = #app.members * LINE.height + LINE.pad * 2
			card:SetHeight(Scale(height))
			card:SetPoint('TOPLEFT', 0, -Scale(y))
			card:SetPoint('RIGHT')
			FillCard(card, app, activity, isEmpowered)
			PaintInvite(card, card.isOpen, room, free)
			card:Show()
			y = y + height + ROW.gap
		end
		for index = #shown + 1, #cards do cards[index]:Hide() end
		applicants.child:SetHeight(math.max(1, Scale(y)))
	end
end

local BuildListingCard, PaintListingCard
do
	local card

	local function GroupClasses()
		local classes = { TANK = {}, HEALER = {}, DAMAGER = {} }
		local isRaid = IsInRaid(LE_PARTY_CATEGORY_HOME)
		local count = isRaid and GetNumGroupMembers(LE_PARTY_CATEGORY_HOME) or GetNumSubgroupMembers(LE_PARTY_CATEGORY_HOME) + 1
		for index = 1, count do
			local unit = isRaid and 'raid' .. index or index == 1 and 'player' or 'party' .. index - 1
			local role = UnitGroupRolesAssigned(unit)
			if role == 'NONE' and UnitIsUnit(unit, 'player') then
				local spec = C_SpecializationInfo.GetSpecialization()
				role = spec and GetSpecializationRole(spec) or role
			end
			local _, class = UnitClass(unit)
			table.insert(classes[role] or classes.DAMAGER, class)
		end
		return classes, isRaid
	end

	local function PaintGroup(maxPlayers)
		local classes, isRaid = GroupClasses()
		local isSmall = not isRaid and maxPlayers > 0 and maxPlayers <= #SLOT_ROLES
		for index, slot in ipairs(card.slots) do
			slot:SetShown(isSmall)
			if isSmall then Premade.PaintSlot(slot, classes[SLOT_ROLES[index]][SLOT_RANK[index]]) end
		end
		card.roleText:SetShown(not isSmall)
		card.roleText:SetText(('%d tanks  ·  %d healers  ·  %d damage'):format(#classes.TANK, #classes.HEALER, #classes.DAMAGER))
	end

	local function Subtitle(entry, activity)
		local parts = { activity.fullName }
		local style = STYLES[entry.generalPlaystyle]
		if style then parts[#parts + 1] = style.label end
		if entry.requiredItemLevel > 0 then parts[#parts + 1] = ('%d+ ilvl'):format(entry.requiredItemLevel) end
		if (entry.requiredDungeonScore or 0) > 0 then parts[#parts + 1] = ('%d+ score'):format(entry.requiredDungeonScore) end
		if (entry.requiredPvpRating or 0) > 0 then parts[#parts + 1] = ('%d+ rating'):format(entry.requiredPvpRating) end
		if entry.privateGroup then parts[#parts + 1] = 'Private' end
		if entry.autoAccept then parts[#parts + 1] = 'Auto accept' end
		return table.concat(parts, '  ·  ')
	end

	function PaintListingCard(entry, activity)
		card.icon:SetTexture((ActivityArt(entry.activityIDs[1])))
		card.title:SetText(entry.censored and 'Title hidden' or entry.name)
		card.subtitle:SetText(Subtitle(entry, activity))
		card.comment:SetText(not entry.censored and entry.comment or '')
		PaintGroup(activity.maxNumPlayers or 0)
	end

	local function CardText(size, role, y)
		local text = Text(card, size, role)
		text:SetPoint('LEFT', Scale(CARD.textX), Scale(y))
		text:SetPoint('RIGHT', Scale(-CARD.textRight), Scale(y))
		return text
	end

	function BuildListingCard()
		card = CreateFrame('Frame', nil, applicants, 'BackdropTemplate')
		card:SetPoint('TOPLEFT', Scale(WINDOW.edge), Scale(-CARD.top))
		card:SetPoint('TOPRIGHT', Scale(-WINDOW.edge), Scale(-CARD.top))
		card:SetHeight(Scale(CARD.height))
		Skin.PaintBackdrop(card, PALETTE.card)
		card.icon = Icon(card, 40)
		card.icon:SetPoint('LEFT', Scale(CARD.inset), 0)
		Skin.SquareIcon(card, card.icon, 1)
		card.title = CardText(13, 'skinTitle', CARD.line)
		card.subtitle = CardText(10, 'skinLabel', 0)
		card.comment = CardText(10, 'skinText', -CARD.line)

		card.slots = {}
		for index, role in ipairs(SLOT_ROLES) do
			local slot = Premade.CreateSlot(card, role)
			slot:SetPoint('RIGHT', Scale(-(CARD.inset + (#SLOT_ROLES - index) * (ROW.slot + ROW.slotGap))), 0)
			card.slots[index] = slot
		end
		card.roleText = Text(card, 11, 'skinText', 'RIGHT')
		card.roleText:SetPoint('RIGHT', Scale(-CARD.inset), 0)
	end
end

-- the servers of everyone applying, plus the hidden ones that aren't
function Panel.BUILDERS.applicantServers(kind)
	local panel = Panel.Create(kind, PANEL.serversWidth)
	panel.side = 'right'
	local width, height = PANEL.serversWidth - PANEL.pad * 2, 240
	local rows, query = {}, ''
	local search = Skin.CreateSearchBox(panel, width, function(text)
		query = text
		panel:Refresh()
	end)
	search:SetPoint('TOPLEFT', Scale(PANEL.pad), Scale(-PANEL.pad))
	local y = PANEL.pad + BUTTON_HEIGHT + PANEL.section
	Panel.Header(panel, 'Servers applying', PANEL.pad, y)
	y = y + PANEL.header

	local area = CreateFrame('Frame', nil, panel)
	area:SetPoint('TOPLEFT', Scale(PANEL.pad), Scale(-y))
	area:SetSize(Scale(width), Scale(height))
	local _, list = Skin.CreateScrollArea(area, PANEL.serverRow, 0)
	local emptyText = Skin.CreateEmptyText(panel, area)
	panel:SetHeight(Scale(y + height + PANEL.section + PANEL.pad))

	local function ServerRow()
		local row = CreateFrame('Frame', nil, list)
		row:SetHeight(Scale(PANEL.serverRow))
		row.flag = Skin.SmallButton(row, 52, PANEL.flagHeight, 'Flag')
		row.flag:SetPoint('RIGHT', Scale(-2), 0)
		row.flag:SetScript('OnClick', function() Premade.ToggleFlagged(row.realm) end)
		row.eye = GlyphOnly(row, PANEL.eye, 'eye', function() Premade.ToggleHidden(row.realm) end)
		row.eye:SetPoint('RIGHT', row.flag, 'LEFT', Scale(-PANEL.textGap), 0)
		row.count = Text(row, 10, 'skinLabel', 'RIGHT')
		row.count:SetPoint('RIGHT', row.eye, 'LEFT', Scale(-PANEL.textGap), 0)
		row.name = Text(row, 11, 'skinText')
		row.name:SetPoint('LEFT', Scale(4), 0)
		row.name:SetPoint('RIGHT', row.count, 'LEFT', Scale(-PANEL.textGap), 0)
		return row
	end

	local function FillRow(index, realm)
		local row = rows[index] or ServerRow()
		rows[index] = row
		row.realm = realm
		row:SetPoint('TOPLEFT', 0, -Scale((index - 1) * PANEL.serverRow))
		row:SetPoint('RIGHT')

		local isHidden, count = Realms().hidden[realm], applicantRealms[realm]
		local role = isHidden and 'skinLabel' or 'skinText'
		row.name:SetText(Premade.RealmText(realm))
		Painter.Text(row.name, role)
		row.count:SetText(count == 1 and '1 applicant' or count and count .. ' applicants' or 'Not applying')
		Widget.SetGlyph(row.eye.glyph, BUILib.GetLibMedia(isHidden and 'hide' or 'eye'))
		Painter.Tint(row.eye.glyph, role)
		row.flag.label:SetText(Realms().flagged[realm] and 'Unflag' or 'Flag')
		row:Show()
	end

	local function ServerNames()
		local names = {}
		local function Consider(realm)
			if realm:lower():find(query, 1, true) then names[#names + 1] = realm end
		end
		for realm in pairs(applicantRealms) do Consider(realm) end
		for realm in pairs(Realms().hidden) do
			if not applicantRealms[realm] then Consider(realm) end
		end
		table.sort(names, function(left, right)
			local leftApplies, rightApplies = applicantRealms[left] ~= nil, applicantRealms[right] ~= nil
			if leftApplies ~= rightApplies then return leftApplies end
			return left < right
		end)
		return names
	end

	function panel:Refresh()
		local names = ServerNames()
		for index, realm in ipairs(names) do FillRow(index, realm) end
		for index = #names + 1, #rows do rows[index]:Hide() end
		emptyText:SetShown(#names == 0)
		emptyText:SetText(next(applicantRealms) and 'No servers match.' or 'No applicants yet.')
		list:SetHeight(math.max(1, Scale(#names * PANEL.serverRow)))
	end
	return panel
end

local function ServersSummary()
	local realms, parts = Realms(), {}
	if Premade.HAS_REGIONS and next(realms.hiddenRegions) then
		local on, off = {}, {}
		for _, region in ipairs(REGIONS) do table.insert(realms.hiddenRegions[region.key] and off or on, region.label) end
		parts[1] = #off < #on and table.concat(off, ', ') .. ' off' or table.concat(on, ', ') .. ' only'
	end
	if next(realms.hidden) then parts[#parts + 1] = CountTable(realms.hidden) .. ' hidden' end
	if next(realms.flagged) then parts[#parts + 1] = CountTable(realms.flagged) .. ' flagged' end
	return #parts > 0 and table.concat(parts, ' · ') or 'All shown'
end

local function PaintToggle(button)
	local isOn = button.IsOn(button.item)
	button.lit:SetShown(isOn)
	Pixel.SetBorderColor(button, unpack(button:IsMouseOver() and Skin.HoverColor() or PALETTE.edge))
	Painter.Text(button.label, isOn and 'skinTitle' or 'skinLabel')
end

local function Toggle(parent, width, height, item, IsOn, onClick)
	local button = Skin.SmallButton(parent, width, height, item.label)
	local edge = Pixel.PixelSize(1)
	button.item, button.IsOn = item, IsOn
	button.lit = button:CreateTexture(nil, 'BACKGROUND', nil, 1)
	button.lit:SetPoint('TOPLEFT', edge, -edge)
	button.lit:SetPoint('BOTTOMRIGHT', -edge, edge)
	Skin.SelectedTexture(button.lit, ALPHA.lit)
	button:SetScript('OnClick', onClick)
	button:HookScript('OnEnter', PaintToggle)
	button:HookScript('OnLeave', PaintToggle)
	if item.tip then
		button:HookScript('OnEnter', function()
			GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
			GameTooltip:SetText(item.label .. ' servers')
			GameTooltip:AddLine(item.tip, Painter.Color('skinLabel'))
			GameTooltip:Show()
		end)
		button:HookScript('OnLeave', GameTooltip_Hide)
	end
	return button
end

local BuildFilters, PaintFilters
do
	local ROLE_ITEMS = {}
	for index, role in ipairs(ROLES) do ROLE_ITEMS[index] = { key = role, label = ROLE_NAMES[role] } end
	local LUST_ITEMS = { { key = false, label = ANY }, { key = true, label = 'Brings lust' } }
	local toggles = {}
	local side, rating, itemLevel, servers

	local function ToggleRole(button)
		local role, picked = button.item.key, 0
		for _, each in ipairs(ROLES) do
			if appFilter[each] then picked = picked + 1 end
		end
		if appFilter[role] and picked == 1 then return end
		appFilter[role] = not appFilter[role]
		RefreshApplicants()
	end

	local function AddToggles(y, title, items, perRow, IsOn, onClick)
		Panel.Header(side, title, SIDE.pad, y)
		y = y + SIDE.header
		local width = (SIDE.inner - TOGGLE.gap * (perRow - 1)) / perRow
		for index, item in ipairs(items) do
			local button = Toggle(side, width, TOGGLE.height, item, IsOn, onClick)
			local column, line = (index - 1) % perRow, math.floor((index - 1) / perRow)
			button:SetPoint('TOPLEFT', Scale(SIDE.pad + column * (width + TOGGLE.gap)), Scale(-(y + line * (TOGGLE.height + TOGGLE.gap))))
			toggles[#toggles + 1] = button
		end
		return y + TOGGLE.height + SIDE.section
	end

	local function AddChoice(y, title, items, key)
		return AddToggles(y, title, items, #items, function(item) return appFilter[key] == item.key end, function(button)
			appFilter[key] = button.item.key
			RefreshApplicants()
		end)
	end

	local function AddNumber(y, title, key)
		Panel.Header(side, title, SIDE.pad, y + BUTTON_HEIGHT / 2 - PANEL.headerMiddle)
		local box = NumberBox(side, SIDE.number, appFilter, key, QueueApplicants)
		box:SetPoint('TOPRIGHT', side, 'TOPLEFT', Scale(SIDE.width - SIDE.pad), Scale(-y))
		return box, y + BUTTON_HEIGHT + SIDE.section
	end

	local function AddServers()
		servers = Skin.SmallButton(side, SIDE.inner, 28, 'Servers')
		servers:SetPoint('BOTTOMLEFT', Scale(SIDE.pad), Scale(SIDE.pad))
		servers.label:ClearAllPoints()
		servers.label:SetPoint('LEFT', Scale(SIDE.pad), 0)
		servers.kind = 'applicantServers'
		servers:SetScript('OnClick', Panel.Open)
		servers.value = Text(servers, 11, 'skinLabel', 'RIGHT')
		servers.value:SetPoint('LEFT', servers.label, 'RIGHT', Scale(SIDE.pad), 0)
		servers.value:SetPoint('RIGHT', Scale(-SIDE.pad), 0)
	end

	function BuildFilters(parent)
		side = parent
		local reset = Panel.LinkButton(side, RESET, function()
			ResetAppFilter()
			RefreshApplicants()
		end)
		reset:SetPoint('RIGHT', side, 'TOPRIGHT', Scale(-SIDE.pad), Scale(-(SIDE.pad + PANEL.headerMiddle)))

		local y = AddToggles(SIDE.pad, ROLE, ROLE_ITEMS, #ROLES, function(item) return appFilter[item.key] end, ToggleRole)
		y = AddChoice(y, 'Comp', Comp.choices, 'comp')
		y = AddChoice(y, 'Lust', LUST_ITEMS, 'lust')
		rating, y = AddNumber(y, 'Min rating', 'rating')
		itemLevel, y = AddNumber(y, 'Min item level', 'itemLevel')
		if Premade.HAS_REGIONS then
			AddToggles(y, 'Region', REGIONS, 2, function(region) return not Realms().hiddenRegions[region.key] end, Panel.ToggleRegion)
		end
		AddServers()
	end

	function PaintFilters()
		for _, button in ipairs(toggles) do PaintToggle(button) end
		PaintNumber(rating)
		PaintNumber(itemLevel)
		servers.value:SetText(ServersSummary())
	end
end

local function IsAutoAccepting()
	local entry = C_LFGList.GetActiveEntryInfo()
	return entry ~= nil and entry.autoAccept == true
end

local function EmptyMessage(isLocked, total)
	if isLocked then return 'Applicants show again once the encounter ends.' end
	if total == 0 then return 'No applicants yet.' end
	if #shown == 0 then return 'No applicants match your filters.' end
end

local function PaintButtons(isEmpowered)
	local isLeader = IsLeader()
	applicants.auto:SetShown(C_LFGList.CanActiveEntryUseAutoAccept() and isEmpowered)
	applicants.auto:SetAlpha(isLeader and 1 or ALPHA.dimmed)
	PaintToggle(applicants.auto)
	for _, button in ipairs(applicants.leaderButtons) do button:SetShown(isLeader) end
	applicants.edit.blocker = IsRestrictedAccount() and ERR_RESTRICTED_ACCOUNT_LFG_LIST_TRIAL or nil
	applicants.edit:SetAlpha(applicants.edit.blocker and ALPHA.dimmed or 1)
end

function RefreshApplicants()
	if not applicants or not applicants:IsShown() then return end
	local entry = C_LFGList.GetActiveEntryInfo()
	local activityID = entry and entry.activityIDs[1]
	local activity = activityID and C_LFGList.GetActivityInfoTable(activityID)
	if not activity then return end

	local category = C_LFGList.GetLfgCategoryInfo(activity.categoryID)
	local isEmpowered = IsLeader() or UnitIsGroupAssistant('player', LE_PARTY_CATEGORY_HOME)
	applicants.header:SetText(('Your listing  ·  ' .. (category and category.name or '')):upper())
	applicants.ratingHeader:SetShown(activity.isMythicPlusActivity or activity.isRatedPvpActivity)
	applicants.bestHeader:SetShown(activity.isMythicPlusActivity)
	PaintListingCard(entry, activity)
	PaintFilters()
	PaintButtons(isEmpowered)

	-- names and scores are all secret during an encounter
	local isLocked = C_ChatInfo.InChatMessagingLockdown() == true
	local total, hidden = 0, 0
	wipe(shown)
	wipe(applicantRealms)
	if not isLocked then total, hidden = CollectApplicants(activityID, activity) end
	PaintCards(activity, isEmpowered)

	local message = EmptyMessage(isLocked, total)
	applicants.emptyText:SetText(message or '')
	applicants.emptyText:SetShown(message ~= nil)
	local count = #shown == 1 and '1 applicant' or #shown .. ' applicants'
	applicants.countText:SetText(hidden > 0 and ('%s  ·  %d hidden by filters'):format(count, hidden) or count)
	local servers = Panel.panels.applicantServers
	if servers and servers:IsShown() then servers:Refresh() end
end
Panel.OnRealmsChanged = QueueApplicants

local BuildApplicants
do
	local function ColumnLabel(header, text, point, offset)
		local label = Text(header, 10, 'skinLabel', point)
		label:SetPoint(point, Scale(offset), 0)
		label:SetText(text:upper())
		return label
	end

	local function AddHeaders(scroll)
		local header = CreateFrame('Frame', nil, scroll:GetParent())
		header:SetPoint('BOTTOMLEFT', scroll, 'TOPLEFT', 0, Scale(2))
		header:SetPoint('BOTTOMRIGHT', scroll, 'TOPRIGHT', 0, Scale(2))
		header:SetHeight(Scale(14))
		local ratingX = LINE.actions + LINE.best + LINE.gap
		ColumnLabel(header, NAME, 'LEFT', LINE.nameX)
		applicants.bestHeader = ColumnLabel(header, 'Best', 'RIGHT', -LINE.actions)
		applicants.ratingHeader = ColumnLabel(header, 'Rating', 'RIGHT', -ratingX)
		ColumnLabel(header, 'Item level', 'RIGHT', -(ratingX + LINE.rating + LINE.gap))
	end

	local function ClickBlizzard(name)
		return function() LFGListFrame.ApplicationViewer[name]:Click() end
	end

	local function AddFooter(main)
		local previous
		local function Button(width, label, onClick)
			local button = Skin.SmallButton(main, width, BUTTON_HEIGHT, label)
			if previous then
				button:SetPoint('RIGHT', previous, 'LEFT', Scale(-BAR.gap), 0)
			else
				button:SetPoint('BOTTOMRIGHT', Scale(-WINDOW.edge), Scale(WINDOW.footer))
			end
			button:SetScript('OnClick', onClick)
			previous = button
			return button
		end

		Button(70, 'Back', function() LFGListFrame_SetActivePanel(LFGListFrame, LFGListFrame.CategorySelection) end)
		local browse = Button(110, 'Browse groups', ClickBlizzard('BrowseGroupsButton'))
		local Edit = ClickBlizzard('EditButton')
		local edit = Button(70, 'Edit', function(button)
			if not button.blocker then Edit() end
		end)
		edit:HookScript('OnEnter', Premade.ShowBlockerTip)
		edit:HookScript('OnLeave', GameTooltip_Hide)
		local delist = Button(70, 'Delist', ClickBlizzard('RemoveEntryButton'))
		applicants.edit = edit
		applicants.leaderButtons = { browse, edit, delist }

		applicants.countText = Text(main, 11, 'skinLabel')
		applicants.countText:SetPoint('LEFT', main, 'BOTTOMLEFT', Scale(WINDOW.edge), Scale(WINDOW.footer + BUTTON_HEIGHT / 2))
	end

	local function AddMain(main)
		local refresh = Strip.GlyphButton(main, 'reload', 'Refresh applicants', function() C_LFGList.RefreshApplicants() end)
		refresh:SetPoint('TOPLEFT', Scale(WINDOW.edge), Scale(-WINDOW.toolbar))
		local sorts = { { label = 'Rating', sort = 'rating' }, { label = 'Item level', sort = 'itemLevel' }, { label = 'Newest', sort = 'newest' } }
		local sort = Skin.CreateDropdown(main, sorts, function(item)
			applicants.sort = item.sort
			RefreshApplicants()
		end, BAR.sortWidth)
		sort:SetPoint('LEFT', refresh, 'RIGHT', Scale(BAR.gap), 0)
		applicants.sort = 'rating'
		applicants.auto = Toggle(main, 110, BUTTON_HEIGHT, { label = 'Auto accept' }, IsAutoAccepting, function()
			if IsLeader() then LFGListUtil_SetAutoAccept(not IsAutoAccepting()) end
		end)
		applicants.auto:SetPoint('TOPRIGHT', Scale(-WINDOW.edge), Scale(-WINDOW.toolbar))

		local area = CreateFrame('Frame', nil, main)
		area:SetPoint('TOPLEFT', Scale(WINDOW.edge - WINDOW.scrollPad), Scale(-(WINDOW.listTop + 16)))
		area:SetPoint('BOTTOMRIGHT', Scale(WINDOW.scrollPad - WINDOW.edge), Scale(WINDOW.listBottom))
		local scroll
		scroll, applicants.child = Skin.CreateScrollArea(area, LINE.height, WINDOW.scrollPad)
		applicants.emptyText = Skin.CreateEmptyText(main, area)
		AddHeaders(scroll)
		AddFooter(main)
	end

	function BuildApplicants()
		applicants = CreatePage()
		local edge, top = Pixel.PixelSize(1), CARD.top + CARD.height + 11
		local side, main = CreateFrame('Frame', nil, applicants), CreateFrame('Frame', nil, applicants)
		side:SetPoint('TOPLEFT', 0, Scale(-top))
		side:SetPoint('BOTTOMLEFT')
		side:SetWidth(Scale(SIDE.width))
		main:SetPoint('TOPLEFT', Scale(SIDE.width), Scale(-top))
		main:SetPoint('BOTTOMRIGHT')

		local divider, sideRule = Rule(applicants), Rule(applicants)
		divider:SetHeight(edge)
		divider:SetPoint('TOPLEFT', Scale(1), Scale(1 - top))
		divider:SetPoint('TOPRIGHT', Scale(-1), Scale(1 - top))
		sideRule:SetWidth(edge)
		sideRule:SetPoint('TOPLEFT', side, 'TOPRIGHT')
		sideRule:SetPoint('BOTTOMLEFT', side, 'BOTTOMRIGHT', 0, Scale(1))

		applicants.header = Panel.Header(applicants, '', WINDOW.edge, 44)
		BuildListingCard()
		BuildFilters(side)
		AddMain(main)
	end
end

local function ShowApplicants()
	finder = Premade.Frame()
	if not applicants then BuildApplicants() end
	OpenPage(applicants)
	for _, event in ipairs({
		'LFG_LIST_APPLICANT_LIST_UPDATED', 'LFG_LIST_APPLICANT_UPDATED', 'LFG_LIST_ACTIVE_ENTRY_UPDATE',
		'GROUP_ROSTER_UPDATE', 'PARTY_LEADER_CHANGED', 'PLAYER_ROLES_ASSIGNED',
	}) do
		BUI.Events:Register(event, KEY, QueueApplicants)
	end
	RefreshApplicants()
end

context.Window('LFGListFrame', {
	install = function(frame)
		local creation, viewer = frame.EntryCreation, frame.ApplicationViewer
		creation:HookScript('OnShow', context.Guard(ShowForm))
		creation:HookScript('OnHide', context.Guard(function() ClosePage(listing) end))
		viewer:HookScript('OnShow', context.Guard(ShowApplicants))
		viewer:HookScript('OnHide', context.Guard(function() ClosePage(applicants) end))
		for _, box in ipairs({ creation.Name, creation.Description.EditBox }) do
			for _, script in ipairs({ 'OnTextChanged', 'OnEditFocusGained', 'OnEditFocusLost', 'OnCursorChanged' }) do
				box:HookScript(script, QueuePaint)
			end
		end
	end,
})

context.OnDisable(function()
	ClosePage(listing, true)
	ClosePage(applicants, true)
end)
