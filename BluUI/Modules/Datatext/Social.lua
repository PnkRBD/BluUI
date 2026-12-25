local _, BUI = ...

local Datatext = BUI.Datatext
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local BUILib = BUI.BUILibClient
local RoleTint = Datatext.RoleTint

local ROW_HEIGHT, MAX_ROWS = 20, 10
local LIST_TOP, HINT_ROOM = 44, 22
local MAX_COLUMNS = 6
local FULL_WIDTH = 520
local COLUMN_GAP = 4
local COLUMNS = {
	faction = { label = '', width = 14 },
	name = { label = 'Name', width = 96 },
	level = { label = 'Lvl', width = 24 },
	zone = { label = 'Zone', width = 110 },
	tag = { label = 'BattleTag', width = 96, maxWidth = 200 },
	game = { label = 'Game', width = 60 },
	rank = { label = 'Rank', width = 74 },
	score = { label = 'M+', width = 46 },
}
local FACTION_TEXT = { Horde = Datatext.Tint('e35a5a', FACTION_HORDE), Alliance = Datatext.Tint('5a8fe6', FACTION_ALLIANCE) }
local FILTERS = {
	{ key = 'socialInGameOnly', text = 'In game' },
	{ key = 'socialFavoritesOnly', text = 'Favorites' },
	{ key = 'socialHideApp', text = 'Hide app and mobile' },
	{ separator = true },
	{ key = 'socialAdvancedView', text = 'Favorites first' },
}

local panel
local rows = {}
local Render

local function SetColor(text, color)
	if type(color) == 'table' then text:SetTextColor(unpack(color)) else text:SetTextColor(BUI.ThemeColor(color or 'skinText')) end
end

-- what a click on somebody does
local function Whisper(member)
	if BUI.Tools.IsChatHeaderSecret(ChatFrameUtil.ChooseBoxForSend()) then return end
	if member.isBNet then ChatFrameUtil.SendBNetTell(member.bnetName) else ChatFrameUtil.SendTell(member.name) end
end

-- a battle.net friend's character name comes without the realm, so go by their account.
-- no character means they're not in the game
local function Invite(member)
	if not member.name then return end
	if member.isBNet then C_BattleNet.InviteFriend(member.gameAccountID) else C_PartyInfo.InviteUnit(member.name) end
end

local function Who(member)
	if member.name then C_FriendList.SendWho('n-"' .. strsplit('-', member.name) .. '"') end
end

local function AddTooltipHint(button, action)
	GameTooltip:AddLine(RoleTint('skinText', button) .. '  ' .. RoleTint('skinLabel', action))
end

local function ShowMemberTooltip(row, member)
	local title = {}
	if member.name then
		local color = RAID_CLASS_COLORS[member.class]
		title[1] = color and color:WrapTextInColorCode(member.name) or member.name
	end
	if member.isBNet then title[#title + 1] = FRIENDS_BNET_NAME_COLOR:WrapTextInColorCode(member.battleTag or member.bnetName) end
	local about = {}
	about[1] = FACTION_TEXT[member.faction]
	about[#about + 1] = Datatext.STATUS_TAGS[member.status]

	GameTooltip:SetOwner(row, 'ANCHOR_RIGHT')
	GameTooltip:ClearLines()
	GameTooltip:AddLine(table.concat(title, '  ' .. RoleTint('skinLabel', '||') .. '  '), 1, 1, 1)
	if #about > 0 then GameTooltip:AddLine(table.concat(about, '  ')) end
	if member.score then
		GameTooltip:AddDoubleLine(RoleTint('skinLabel', 'M+ Score'), member.score, 1, 1, 1, unpack(member.scoreColor))
	end
	if member.bestKey then GameTooltip:AddDoubleLine(RoleTint('skinLabel', 'Key'), RoleTint('skinText', member.bestKey)) end
	AddTooltipHint('Left-Click', 'Whisper')
	if member.name then
		AddTooltipHint('Shift-Click', 'Who')
		AddTooltipHint('Right-Click', 'Invite')
	end
	GameTooltip:Show()
end

local Row = {}

function Row:OnEnter()
	self.highlight:Show()
	if self.member and panel.anchor.bar.config.rosterTooltips then ShowMemberTooltip(self, self.member) end
end

function Row:OnLeave()
	self.highlight:Hide()
	GameTooltip:Hide()
end

function Row:OnClick(button)
	if self.section then
		local collapsed = BUI.GetDB().socialCollapsedSections
		collapsed[self.section] = not collapsed[self.section] or nil
		Render()
	elseif not self.member then
		return
	elseif button == 'RightButton' then
		Invite(self.member)
	elseif IsShiftKeyDown() then
		Who(self.member)
	else
		Whisper(self.member)
	end
end

function Row:SetSection(section)
	self.section = section and section.key
	for _, region in ipairs({ self.sectionFill, self.label, self.state }) do region:SetShown(section ~= nil) end
	if not section then return end
	local isClosed = BUI.GetDB().socialCollapsedSections[section.key]
	self.label:SetText(section.label .. '  ' .. RoleTint('skinLabel', '(' .. #section.members .. ')'))
	self.state:SetText(isClosed and 'OFF' or 'ON')
	SetColor(self.state, isClosed and 'skinLabel')
end

function Row:SetCells(cells)
	for index, text in ipairs(self.texts) do
		local column = panel.columns[index]
		local cell = column and cells[column.key]
		text:SetShown(cell ~= nil)
		if cell then
			text:SetPoint('LEFT', Pixel.Scale(column.left), 0)
			text:SetWidth(Pixel.Scale(column.width))
			text:SetText(cell.text)
			SetColor(text, cell.color)
		end
	end
end

-- an item is a section, somebody online, or just a line of text
function Row:Fill(item)
	local isSection = item.members ~= nil
	self.member = not isSection and not item.isMessage and item or nil
	self:SetSection(isSection and item or nil)
	self:SetCells(item.cells or {})
	self:SetWidth(Pixel.Scale(panel.listWidth))
	self:Show()
end

local function CreateRow(index)
	local row = Mixin(CreateFrame('Button', nil, panel.scroll.child), Row)
	row:SetHeight(Pixel.Scale(ROW_HEIGHT))
	row:SetPoint('TOPLEFT', 0, -Pixel.Scale((index - 1) * ROW_HEIGHT))
	row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	for _, script in ipairs({ 'OnEnter', 'OnLeave', 'OnClick' }) do row:SetScript(script, row[script]) end

	local function Fill(sublevel)
		local fill = row:CreateTexture(nil, 'BACKGROUND', nil, sublevel)
		fill:SetAllPoints()
		fill:Hide()
		Painter.Fill(fill, 'skinLine')
		return fill
	end
	row.highlight, row.sectionFill = Fill(0), Fill(-1)
	row.label = Datatext.PanelText(row, 11, 'skinText')
	row.label:SetPoint('LEFT', Pixel.Scale(4), 0)
	row.state = Datatext.PanelText(row, 10)
	row.state:SetPoint('RIGHT', -Pixel.Scale(6), 0)

	row.texts = {}
	for column = 1, MAX_COLUMNS do
		local text = Datatext.PanelText(row, 11)
		text:SetJustifyH('LEFT')
		text:SetWordWrap(false)
		row.texts[column] = text
	end
	rows[index] = row
	return row
end

local function IsWanted(member)
	local profile = BUI.GetDB()
	if panel.kind == 'guild' then return true end
	if profile.socialInGameOnly and not member.inGame then return false end
	if profile.socialFavoritesOnly and not member.favorite then return false end
	return not (profile.socialHideApp and member.appOnly)
end

local function SavedSort()
	return BUI.GetDB().datatextSortState[panel.kind]
end

local function SortMembers(members)
	local saved = SavedSort()
	local column = saved and panel.columns[saved.col]
	if not column then return end
	table.sort(members, function(first, second)
		if column.key == 'name' and first.sortsLast ~= second.sortsLast then return second.sortsLast end
		local one, two = first.cells[column.key].sort, second.cells[column.key].sort
		if one == two then return false end
		if saved.dir == 1 then return one < two end
		return one > two
	end)
end

local function PaintArrows()
	local saved = SavedSort()
	for index, header in ipairs(panel.headers) do
		header.arrow:SetShown(saved ~= nil and saved.col == index)
		if saved and saved.dir == 1 then header.arrow:SetTexCoord(0, 1, 0, 1) else header.arrow:SetTexCoord(0, 1, 1, 0) end
	end
end

local function InSections(members)
	local favorites = { key = 'favorites', label = 'Favorites', members = {} }
	local friends = { key = 'friends', label = 'Friends', members = {} }
	for _, member in ipairs(members) do table.insert(member.favorite and favorites.members or friends.members, member) end

	local items = {}
	for _, section in ipairs({ favorites, friends }) do
		items[#items + 1] = section
		if not BUI.GetDB().socialCollapsedSections[section.key] then tAppendAll(items, section.members) end
	end
	return items
end

function Render()
	local isGuild = panel.kind == 'guild'
	local members = {}
	for _, member in ipairs(panel.members) do
		if IsWanted(member) then members[#members + 1] = member end
	end
	SortMembers(members)
	PaintArrows()
	panel.title:SetText((isGuild and 'Guild' or 'Friends') .. '  ' .. RoleTint('skinLabel', '(' .. #members .. ')'))

	local items, maxRows = members, MAX_ROWS
	if not isGuild and BUI.GetDB().socialAdvancedView then
		items, maxRows = InSections(members), MAX_ROWS + 2
	elseif #members == 0 then
		items = { { isMessage = true, cells = { name = { text = isGuild and 'No one online' or 'No friends online', color = 'skinLabel' } } } }
	end
	for index, item in ipairs(items) do (rows[index] or CreateRow(index)):Fill(item) end
	for index = #items + 1, #rows do rows[index]:Hide() end

	local listHeight = math.min(#items, maxRows) * ROW_HEIGHT + 8
	panel.scroll:SetChildHeight(Pixel.Scale(#items * ROW_HEIGHT))
	panel.scroll:SetHeight(Pixel.Scale(listHeight))
	panel:SetHeight(Pixel.Scale(LIST_TOP + listHeight + HINT_ROOM))
	panel.scroll:UpdateScroll()
end

local function ReadMembers()
	panel.members = panel.kind == 'guild' and Datatext.OnlineGuild() or Datatext.OnlineFriends()
end

local Refresh = BUI.Dispatcher.New(function()
	if not panel:IsShown() then return end
	ReadMembers()
	Render()
	-- people move up and down while you point at one
	for _, row in ipairs(rows) do
		if row:IsShown() and row:IsMouseOver() then row:OnEnter() end
	end
end)

function Datatext.RefreshSocial(kind)
	if panel and panel:IsShown() and panel.kind == kind then Refresh() end
end

local function WidestText(column)
	local ruler = panel.ruler
	ruler:SetText(column.label)
	local widest = ruler:GetStringWidth()
	for _, member in ipairs(panel.members) do
		ruler:SetText(member.cells[column.key].text)
		widest = math.max(widest, ruler:GetStringWidth())
	end
	return widest
end

local function ColumnKeys()
	local profile = BUI.GetDB()
	local keys = { 'faction', 'name', 'level', 'zone' }
	if panel.kind == 'guild' then
		if profile.guildTooltipRanks then keys[#keys + 1] = 'rank' end
		if profile.guildTooltipScore then keys[#keys + 1] = 'score' end
	else
		if profile.socialShowBattleTag then keys[#keys + 1] = 'tag' end
		keys[#keys + 1] = 'game'
	end
	return keys
end

-- as wide as the texts need, but never past the last column
local function LayoutColumns()
	panel.columns = {}
	local right, contentRight = 0, panel.hints:GetStringWidth()
	for index, key in ipairs(ColumnKeys()) do
		local look = COLUMNS[key]
		local column = { key = key, label = look.label, left = right + COLUMN_GAP, width = look.width }
		local textWidth = WidestText(column)
		if look.maxWidth then column.width = math.clamp(math.ceil(textWidth) + 8, look.width, look.maxWidth) end
		right = column.left + column.width
		contentRight = math.max(contentRight, column.left + textWidth)
		panel.columns[index] = column
	end

	-- room for the scroll bar once there is one
	panel.listWidth = math.min(contentRight, right) + (#panel.members > MAX_ROWS and 12 or 4)
	panel:SetWidth(Pixel.Scale(panel.listWidth + 20))
	panel.scroll:SetWidth(Pixel.Scale(panel.listWidth + 8))
	panel.scroll.child:SetWidth(Pixel.Scale(panel.listWidth))
end

local function PlaceHeaders()
	for index, header in ipairs(panel.headers) do
		local column = panel.columns[index]
		header:SetShown(column ~= nil)
		if column then
			header:SetPoint('BOTTOMLEFT', panel.scroll.scrollFrame, 'TOPLEFT', Pixel.Scale(column.left), Pixel.Scale(4))
			header:SetWidth(Pixel.Scale(column.width))
			header.label:SetText(column.label)
		end
	end
end

local function CreateHeader(index)
	local header = CreateFrame('Button', nil, panel)
	header:SetHeight(Pixel.Scale(14))
	header:SetFrameLevel(panel:GetFrameLevel() + 10)
	header.label = Datatext.PanelText(header, 10, 'skinLabel')
	header.label:SetPoint('LEFT')
	header.arrow = header:CreateTexture(nil, 'OVERLAY')
	header.arrow:SetTexture(BUILib.GetLibMedia('sorttri'))
	header.arrow:SetSize(Pixel.Scale(8), Pixel.Scale(8))
	header.arrow:SetPoint('LEFT', header.label, 'RIGHT', Pixel.Scale(1), 0)
	Painter.Tint(header.arrow, 'skinLabel')

	header:SetScript('OnEnter', function() SetColor(header.label, 'skinText') end)
	header:SetScript('OnLeave', function() SetColor(header.label, 'skinLabel') end)
	header:SetScript('OnClick', function()
		local saved = SavedSort()
		local flips = saved and saved.col == index
		BUI.GetDB().datatextSortState[panel.kind] = { col = index, dir = flips and -saved.dir or 1 }
		Render()
		panel.scroll:ScrollToTop()
	end)
	return header
end

local function PaintFilterButton()
	local profile = BUI.GetDB()
	local isFiltering = profile.socialInGameOnly or profile.socialFavoritesOnly or profile.socialHideApp
	panel.filterButton:SetIdleColor(BUI.ThemeColor(isFiltering and 'skinText' or 'skinLabel'))
end

local function ToggleFilter(item)
	item.checked = not item.checked
	BUI.GetDB()[item.key] = item.checked
	PaintFilterButton()
	Render()
	-- true keeps the menu open
	return true
end

local function OpenFilters(button)
	local items = {}
	for index, filter in ipairs(FILTERS) do
		items[index] = filter.separator and filter or { text = filter.text, key = filter.key, checked = BUI.GetDB()[filter.key], callback = ToggleFilter }
	end
	BUI.Skinning.ContextMenu(items, { anchor = button, width = Pixel.Scale(190), point = 'TOPRIGHT', relPt = 'BOTTOMRIGHT', offsetY = -Pixel.Scale(2) })
end

-- a click next to it closes it, letting go of something you dragged off it doesn't
local function CloseOnOutsideClick()
	local pressedOutside = false
	local function OnMouse(event)
		if event == 'GLOBAL_MOUSE_DOWN' then
			pressedOutside = not panel:IsMouseOver()
		elseif pressedOutside and not panel:IsMouseOver() then
			panel:FadeAway()
		end
	end
	panel:SetScript('OnShow', function()
		pressedOutside = false
		BUI.Events:Register('GLOBAL_MOUSE_DOWN', 'Datatext.Social', OnMouse)
		BUI.Events:Register('GLOBAL_MOUSE_UP', 'Datatext.Social', OnMouse)
	end)
	panel:SetScript('OnHide', function() BUI.Events:UnregisterAll('Datatext.Social') end)
end

local function CreatePanel()
	panel = Datatext.CreateHoverPanel('BUI_DatatextSocial', FULL_WIDTH)
	panel.ruler = Datatext.PanelText(panel, 11)
	panel.hints = Datatext.PanelHints(panel, 'Left-Click', 'Whisper', 'Shift-Click', 'Who', 'Right-Click', 'Invite')

	-- the real size comes with the people in it
	local scroll = BUILib.Controls.ScrollFrame(panel, FULL_WIDTH, MAX_ROWS * ROW_HEIGHT).frame
	scroll:SetPoint('TOPLEFT', Pixel.Scale(8), Pixel.Scale(-LIST_TOP))
	panel.scroll = scroll

	local line = panel:CreateTexture(nil, 'ARTWORK')
	line:SetHeight(1)
	line:SetPoint('BOTTOMLEFT', scroll.scrollFrame, 'TOPLEFT', 0, Pixel.Scale(2))
	line:SetPoint('BOTTOMRIGHT', scroll.scrollFrame, 'TOPRIGHT', 0, Pixel.Scale(2))
	Painter.Fill(line, 'skinBorder')

	panel.headers = {}
	for index = 1, MAX_COLUMNS do panel.headers[index] = CreateHeader(index) end

	panel.filterButton = BUILib.Controls.Icon(panel, {
		texture = BUILib.GetLibMedia('filter'), size = 11, tooltip = 'Filter', onClick = OpenFilters,
		idleColor = { BUI.ThemeColor('skinLabel') }, hoverColor = { BUI.ThemeColor('skinText') },
	}).frame
	panel.filterButton:SetFrameLevel(panel:GetFrameLevel() + 10)
	panel.filterButton:SetPoint('RIGHT', scroll.scrollFrame, 'TOPRIGHT', 0, Pixel.Scale(30))
	CloseOnOutsideClick()
end

-- under the bar, or above it near the bottom of the screen
local function PlacePanel()
	local bar = panel.anchor
	if panel:PlaceByMap(bar.bar) then return end
	local scale, barScale = panel:GetEffectiveScale(), bar:GetEffectiveScale()
	local right = bar:GetLeft() * barScale + panel:GetWidth() * scale
	local limit = UIParent:GetRight() * UIParent:GetEffectiveScale() - 24
	local shift = -math.max(right - limit, 0) / scale
	panel:ClearAllPoints()
	if bar:GetBottom() * barScale - panel:GetHeight() * scale < 40 then
		panel:SetPoint('BOTTOMLEFT', bar, 'TOPLEFT', shift, Pixel.Scale(7))
	else
		panel:SetPoint('TOPLEFT', bar, 'BOTTOMLEFT', shift, Pixel.Scale(-7))
	end
end

function Datatext.OpenSocial(hit, kind)
	if not panel then CreatePanel() end
	if not panel:Claim(hit.bar.frame) and panel.kind == kind then return end
	panel.kind = kind
	if kind == 'guild' then Datatext.RequestKeystones() end

	ReadMembers()
	LayoutColumns()
	PlaceHeaders()
	panel.filterButton:SetShown(kind == 'friends')
	PaintFilterButton()
	Render()
	panel.scroll:ScrollToTop()
	PlacePanel()
	panel:Reveal()
end

function Datatext.HideSocial()
	if panel then panel:HideNow() end
end
