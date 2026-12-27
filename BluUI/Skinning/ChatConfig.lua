local _, BUI = ...

local Skin = BUI.Skinning

local TREE_DEPTH = 7
local EDGE = Skin.TIP_TAB_INSET
local FOOTER_GAP = 4
local ROW_LIGHT = 0.08
local LIST = { left = 7, pad = 5, scrollGap = 26, edge = 1 }
local BOX_ART = { 'Center', 'TopEdge', 'BottomEdge', 'LeftEdge', 'RightEdge', 'TopLeftCorner', 'TopRightCorner', 'BottomLeftCorner', 'BottomRightCorner', 'NineSlice', 'Bg', 'BG', 'Background', 'Border', 'Inset', 'InsetFrame' }

local context = Skin.Define('chatpanels', {
	name = 'Chat Settings',
	description = 'The chat settings window from a chat tab, the channels window and the new channel dialog: dark shell, flat panels, library checkboxes, tabs and buttons.',
	icon = 'Interface/Icons/INV_Scroll_03',
})
local Hook, Guard, Once = context.Hook, context.Guard, context.Once
local Fade, FadeRegions, FadeKeys, FadeArt = context.Fade, context.FadeRegions, context.FadeKeys, context.FadeArt
local Shell, Face, Title, ScrollBar = context.Shell, context.Face, context.Title, context.ScrollBar

local function NamedText(frame, suffix)
	local name = frame:GetName()
	local text = name and _G[name .. suffix]
	if text and text:IsObjectType('FontString') then return text end
end

local function EachNumbered(prefix, SkinRow)
	local index = 1
	local row = _G[prefix .. index]
	while row do
		SkinRow(row)
		index = index + 1
		row = _G[prefix .. index]
	end
end

local function OwnScrollBar(frame)
	if not frame.ScrollBar or frame.ScrollBar._buiDeepSkip then return end
	frame.ScrollBar._buiDeepSkip = true
	ScrollBar(frame.ScrollBar)
end

local function Check(check)
	context.CheckBox(check, math.max(math.floor((check:GetWidth() - 16) / 2), 0))
	local label = check.Text or NamedText(check, 'Text')
	if not label then return end
	Face(label)

	-- Blizzard sets some labels a pixel or so off center
	if label:IsAnchoringSecret() then return end
	local point, relativeTo, relativePoint, x = label:GetPoint(1)
	if point == 'LEFT' and relativeTo == check and relativePoint == 'RIGHT' then label:SetPoint('LEFT', check, 'RIGHT', x, 0) end
end

local function SwatchColor(swatch)
	if swatch.Color then return swatch.Color end
	local color = swatch:GetNormalTexture()
	color:SetTexture([[Interface\Buttons\WHITE8X8]])
	return color
end

local function Swatch(swatch)
	if not swatch then return end
	Shell(swatch)
	Fade(swatch.SwatchBg or _G[swatch:GetName() .. 'SwatchBg'])
	Fade(swatch.InnerBorder)
	if swatch._buiSwatch then return end
	swatch._buiSwatch = true
	local color = SwatchColor(swatch)
	color:ClearAllPoints()
	color:SetPoint('TOPLEFT', swatch, 'TOPLEFT', 2, -2)
	color:SetPoint('BOTTOMRIGHT', swatch, 'BOTTOMRIGHT', -2, 2)
	swatch:HookScript('OnEnter', function() Skin.TipShellEdges(swatch, true) end)
	swatch:HookScript('OnLeave', function() Skin.TipShellEdges(swatch, false) end)
end

local function LightRow(row, owner)
	local light = context.Own(owner:CreateTexture(nil, 'HIGHLIGHT'))
	light:SetAllPoints(row)
	Skin.SelectedTexture(light, ROW_LIGHT)
end

-- on most pages only the checkbox feels the mouse, channels you can drag feel it on the whole row
local function LightCheckRow(row)
	if row._buiLit then return end
	row._buiLit = true
	LightRow(row, row)
	LightRow(row, row.CheckButton)
end

local function CheckRow(row)
	Fade(row.NineSlice)
	LightCheckRow(row)
	Check(row.CheckButton)
	Face(row.BlankText)
	Swatch(row.ColorSwatch)
	context.Close(row.CloseChannel)
end

local function SwatchRow(row)
	Fade(row.NineSlice)
	Face(NamedText(row, 'Text'))
	Swatch(_G[row:GetName() .. 'ColorSwatch'])
end

local function ChannelBox(row)
	Fade(row.NineSlice)
	Face(row.Text)
	context.Button(row.Button)
end

local function NavButton(button)
	Skin.TipButtonFonts(button)
	Skin.RowHighlight(button)
	button.Highlight:SetVertexColor(1, 1, 1, 1)
	if button._buiNav then return end
	button._buiNav = true
	button.NormalText:ClearAllPoints()
	button.NormalText:SetPoint('LEFT', button, 'LEFT', 6, 0)
end

local function IsCloseButton(button)
	return button:GetParent().CloseButton == button
end

local function IsTab(button)
	local name = button:GetName()
	return name and name:find('Tab%d*$') or button:GetParent() == ChatConfigFrame.ChatTabManager
end

local function IsSwatch(button)
	local name = button:GetName()
	return button.SwatchBg or name and name:find('ColorSwatch$')
end

local function IsNavButton(button)
	return button.Highlight and button.NormalText
end

local function IsPanelButton(button)
	if button.Left and button.Right then return true end
	local text = button:GetText()
	return text and text ~= '' and button:GetNormalTexture()
end

local function IsBorder(frame)
	return not frame.backdropInfo and (frame.Center or frame.TopEdge)
end

local function IsCheckRow(frame)
	return frame.BlankText and frame.CheckButton
end

local function IsSwatchRow(frame)
	local name = frame:GetName()
	return name and name:find('Swatch%d+$')
end

local function IsBox(frame)
	return frame.NineSlice or frame.Bg or frame.BG or frame.Background or frame.backdropInfo
end

-- first one that fits wins, so the order matters
local BUTTON_KINDS = {
	{ Fits = IsCloseButton, Skin = context.Close },
	{ Fits = IsTab, Skin = context.Tab },
	{ Fits = IsSwatch, Skin = Swatch },
	{ Fits = IsNavButton, Skin = NavButton },
	{ Fits = IsPanelButton, Skin = context.Button },
}
local ROW_KINDS = {
	{ Fits = IsBorder, Skin = FadeRegions },
	{ Fits = IsCheckRow, Skin = CheckRow },
	{ Fits = IsSwatchRow, Skin = SwatchRow },
}

local function SkinAs(kinds, frame)
	for _, kind in ipairs(kinds) do
		if kind.Fits(frame) then
			kind.Skin(frame)
			return true
		end
	end
	return false
end

local function Box(frame, isFlat)
	if IsBox(frame) then
		FadeKeys(frame, BOX_ART)
		if not isFlat then Shell(frame) end
	end
	Title(NamedText(frame, 'Title'))
	Skin.TipFont(NamedText(frame, 'ColorHeader'), 'label')
	OwnScrollBar(frame)
end

local SkinChildren

local function SkinChild(child, depth, isFlat)
	if child._buiDeepSkip or child:IsForbidden() then return end
	if child:IsObjectType('EditBox') then return context.EditBox(child) end
	if child:IsObjectType('Slider') or child:IsObjectType('StatusBar') then return end
	if child:IsObjectType('DropdownButton') then return context.Dropdown(child) end

	if child:IsObjectType('CheckButton') then
		Check(child)
	elseif child:IsObjectType('ScrollFrame') then
		OwnScrollBar(child)
	elseif child:IsObjectType('Button') then
		if SkinAs(BUTTON_KINDS, child) then return end
	else
		if SkinAs(ROW_KINDS, child) then return end
		Box(child, isFlat)
	end
	SkinChildren(child, depth - 1, isFlat)
end

SkinChildren = function(frame, depth, isFlat)
	if depth <= 0 then return end
	for _, child in ipairs({ frame:GetChildren() }) do SkinChild(child, depth, isFlat) end
end

local function Window(frame, titleText, isFlat)
	Skin.TipFaceTree(frame, TREE_DEPTH)
	SkinChildren(frame, TREE_DEPTH, isFlat)
	Skin.HideHelpButtons(frame)
	Title(titleText)
end

local function ChannelRowArt(row)
	Skin.TipFaceTree(row, 2)
	Fade(row:GetNormalTexture())
	Skin.RowHighlight(row)
end

local function ChannelRow(row)
	Once(row, ChannelRowArt)
end

local function SweepChannelList(list)
	for _, pool in ipairs({ list.headerButtonPool, list.textChannelButtonPool, list.voiceChannelButtonPool, list.communityChannelButtonPool }) do
		for row in pool:EnumerateActive() do ChannelRow(row) end
	end
end

local function ChannelLists(list, roster)
	for _, scrollBar in ipairs({ list.ScrollBar, roster.ScrollBar }) do
		scrollBar._buiDeepSkip = true
		ScrollBar(scrollBar)
	end
	list.Child._buiDeepSkip = true
	roster.ScrollBox._buiDeepSkip = true
	SweepChannelList(list)
	Skin.SweepScrollBox(roster.ScrollBox, Guard(ChannelRow))
end

local function LayoutChannels(frame)
	local list, roster = frame.ChannelList, frame.ChannelRoster
	local bottom = EDGE + frame.NewButton:GetHeight() + FOOTER_GAP + LIST.pad
	list:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', LIST.left, bottom)
	roster:ClearAllPoints()
	roster:SetPoint('TOPLEFT', list, 'TOPRIGHT', LIST.scrollGap, 0)
	roster:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -LIST.scrollGap, bottom)
	roster.ChannelName:ClearAllPoints()
	roster.ChannelName:SetPoint('BOTTOMLEFT', roster, 'TOPLEFT', 2, 6)
	roster.ChannelName:SetPoint('BOTTOMRIGHT', roster, 'TOPRIGHT', 0, 6)

	frame.NewButton:ClearAllPoints()
	frame.NewButton:SetPoint('BOTTOM', frame, 'BOTTOM', 0, EDGE)
	frame.NewButton:SetPoint('LEFT', list, 'LEFT', -LIST.edge, 0)
	frame.SettingsButton:ClearAllPoints()
	frame.SettingsButton:SetPoint('BOTTOM', frame, 'BOTTOM', 0, EDGE)
	frame.SettingsButton:SetPoint('RIGHT', roster, 'RIGHT', LIST.edge, 0)
end

local function Channels(frame)
	FadeArt(frame)
	FadeKeys(frame, { 'PortraitContainer', 'TitleContainer' })
	Shell(frame)
	ChannelLists(frame.ChannelList, frame.ChannelRoster)
	for _, inset in ipairs({ frame.LeftInset, frame.RightInset }) do
		inset._buiDeepSkip = true
		FadeArt(inset)
	end
	LayoutChannels(frame)
	Shell(frame.ChannelList, -LIST.edge)
	Shell(frame.ChannelRoster, -LIST.edge)
	Window(frame, frame.TitleContainer.TitleText)
end

local function NewChannel(frame)
	FadeArt(frame)
	FadeKeys(frame, { 'Header', 'BG' })
	Shell(frame)
	Window(frame, frame.Header.Text)
end

local function PaintTab(tab, isSelected)
	context.Tab(tab)
	Skin.TipTabSelected(tab, isSelected)
	tab:SetAlpha(1)
	local text = tab:GetFontString()
	text:SetVertexColor(1, 1, 1, 1)
	text:SetTextColor(tab:GetNormalFontObject():GetTextColor())
end

local function RefreshChatTabs(manager)
	for tab in manager.tabPool:EnumerateActive() do PaintTab(tab, tab:GetID() == CURRENT_CHAT_FRAME_ID) end
end

local function RefreshCombatTabs()
	for index, tab in ipairs(COMBAT_CONFIG_TABS) do
		PaintTab(_G[CHAT_CONFIG_COMBAT_TAB_NAME .. index], _G[tab.frame]:IsShown())
	end
end

local function LayoutChatConfig(frame)
	local categories, page = ChatConfigCategoryFrame, ChatConfigBackgroundFrame
	local combatTab = _G[CHAT_CONFIG_COMBAT_TAB_NAME .. 1]
	frame.DefaultButton:ClearAllPoints()
	frame.DefaultButton:SetPoint('TOPLEFT', categories, 'BOTTOMLEFT', EDGE, -FOOTER_GAP)
	frame.DefaultButton:SetPoint('TOPRIGHT', categories, 'BOTTOMRIGHT', -EDGE, -FOOTER_GAP)
	frame.RedockButton:ClearAllPoints()
	frame.RedockButton:SetPoint('TOPLEFT', page, 'BOTTOMLEFT', EDGE, -FOOTER_GAP)
	ChatConfigFrameOkayButton:ClearAllPoints()
	ChatConfigFrameOkayButton:SetPoint('TOPRIGHT', page, 'BOTTOMRIGHT', -EDGE, -FOOTER_GAP)
	combatTab:ClearAllPoints()
	combatTab:SetPoint('BOTTOMLEFT', page, 'TOPLEFT', 0, -2)
	for index = 1, 7 do _G['ChatConfigCategoryFrameButton' .. index]:SetHeight(20) end
end

local function ChatConfig(frame)
	FadeArt(frame)
	FadeKeys(frame, { 'Header' })
	Shell(frame)
	Window(frame, frame.Header.Text, true)
	Shell(ChatConfigCategoryFrame, EDGE)
	Shell(ChatConfigBackgroundFrame, EDGE)
	Shell(ChatConfigCombatSettingsFilters, EDGE)
	LayoutChatConfig(frame)
	Skin.TipPageButton(ChatConfigMoveFilterUpButton, 'up')
	Skin.TipPageButton(ChatConfigMoveFilterDownButton, 'down')
	Skin.SweepScrollBox(ChatConfigCombatSettingsFilters.ScrollBox, Guard(NavButton))
	RefreshChatTabs(frame.ChatTabManager)
	RefreshCombatTabs()
end

-- a checkbox can have smaller ones hanging under it
local function CheckEntry(entry)
	if IsCheckRow(entry) then return CheckRow(entry) end
	Check(entry)
	EachNumbered(entry:GetName() .. '_', Check)
end

local waitingRows = {}

local SkinWaitingRows = Guard(function(frame)
	local waiting = waitingRows[frame]
	if not waiting then return end
	waitingRows[frame] = nil
	EachNumbered(frame:GetName() .. waiting.suffix, waiting.SkinRow)
end)

-- Blizzard makes the rows for every page up front, ours can wait until the page shows
local function RowsCreated(suffix, SkinRow)
	return function(frame)
		waitingRows[frame] = { suffix = suffix, SkinRow = SkinRow }
		if frame:IsVisible() then
			SkinWaitingRows(frame)
		elseif not frame._buiEntriesHook then
			frame._buiEntriesHook = true
			frame:HookScript('OnShow', SkinWaitingRows)
		end
	end
end

local OnCheckboxesCreated = RowsCreated('Checkbox', CheckEntry)
Hook('ChatConfig_CreateCheckboxes', OnCheckboxesCreated)
Hook('ChatConfig_CreateTieredCheckboxes', OnCheckboxesCreated)
Hook('TextToSpeechFrame_CreateCheckboxes', OnCheckboxesCreated)
Hook('ChatConfig_CreateColorSwatches', RowsCreated('Swatch', SwatchRow))
Hook('ChatConfig_CreateBoxes', RowsCreated('Box', ChannelBox))
Hook('ChatConfig_UpdateCombatTabs', RefreshCombatTabs)
Hook(ChatConfigFrame.ChatTabManager, 'UpdateSelection', RefreshChatTabs)
Hook(ChatConfigFrame.ChatTabManager, 'UpdateWidth', RefreshChatTabs)

context.Window('ChatConfigFrame', { show = ChatConfig })
context.Window('ChannelFrame', { show = Channels, install = function(frame) Hook(frame.ChannelList, 'Update', SweepChannelList) end })
context.Window('CreateChannelPopup', { show = NewChannel })
