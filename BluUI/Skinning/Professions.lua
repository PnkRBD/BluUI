local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Painter = BUI.Painter
local Skin = BUI.Skinning
local SELECTED = Skin.SELECTED_COLOR

local ROW_ALPHA = { hover = 0.06, picked = 0.12 }
local RECIPE_TITLE_SCALE = 1.2
local CATEGORY_TITLE_SCALE = 12 / 11
local TAB_LINE_OFFSET = 8

local SPELL = { size = 36, labelGap = 8, labelWidth = 100, gap = 12 }
SPELL.label = SPELL.labelGap + SPELL.labelWidth
local CARD = { width = 526, height = 72, gap = 8, left = 12, top = -34, pad = 10, lineGap = 3, titleScale = 14 / 12 }
CARD.textWidth = CARD.width - CARD.pad * 2 - (SPELL.size + SPELL.label) * 2 - SPELL.gap - 16

local PROFESSION_ROWS = { 'PrimaryProfession1', 'PrimaryProfession2', 'SecondaryProfession1', 'SecondaryProfession2', 'SecondaryProfession3' }
local LIST_ART = { 'Background', 'NineSlice' }
local STRETCH_BUTTON_ART = { 'TopLeft', 'TopRight', 'BottomLeft', 'BottomRight', 'TopMiddle', 'MiddleLeft', 'MiddleRight', 'BottomMiddle', 'MiddleMiddle' }
local RECIPE_TEXTS = { 'OutputSubText', 'Description', 'RequiredTools', 'RecraftingDescription', 'RecraftingRequiredTools' }
local SPEC_BUTTONS = { 'ApplyButton', 'UnlockTabButton', 'ViewTreeButton', 'BackToPreviewButton', 'ViewPreviewButton', 'BackToFullTreeButton' }
local ORDER_LABELS = { 'PostedByTitle', 'CommissionTitle', 'ConsortiumCutTitle', 'FinalTipTitle', 'TimeRemainingTitle' }

local MENU_LEVELS = {
	[Enum.CraftingOrderCustomerCategoryType.Secondary] = 2,
	[Enum.CraftingOrderCustomerCategoryType.Tertiary] = 3,
}

local hasTemplateHooks = false
local isHiddenForWidth = false
local isBookLaidOut = false

local context = Skin.Define('professions', {
	name = 'Professions',
	description = 'The professions book, crafting window and crafting orders: recipe list, schematic panel, flat rank bar, tabs, specializations, the crafter order browser and order view, and the customer order window (NPC only, so the preview shows the book).',
	icon = 'Interface/Icons/Trade_Engineering',
})
local Hook, Own, Once, Chrome = context.Hook, context.Own, context.Once, context.Chrome
local Fade, FadeRegions, FadeKeys = context.Fade, context.FadeRegions, context.FadeKeys
local Shell, Button, ToolButton = context.Shell, context.Button, context.ToolButton
local Dropdown, EditBox, CheckBox, TableHeader = context.Dropdown, context.EditBox, context.CheckBox, context.TableHeader
local ScrollBar, Face, Body, Title = context.ScrollBar, context.Face, context.Body, context.Title

local function Each(frame, keys, SkinPiece)
	for _, key in ipairs(keys) do SkinPiece(frame[key]) end
end

local function Label(fontString)
	Skin.TipFont(fontString, 'label')
end

local function TitleFace(fontString, scale)
	Skin.TipFace(fontString, 'title', scale)
end

local function Place(region, ...)
	region:ClearAllPoints()
	region:SetPoint(...)
end

local function Dialog(dialog)
	Chrome(dialog, dialog.ClosePanelButton)
end

local function Panel(panel)
	FadeKeys(panel, LIST_ART)
	Shell(panel)
end

local function OutputLog(log)
	Dialog(log)
	ScrollBar(log.ScrollBar)
end

local function StretchButton(button)
	FadeKeys(button, STRETCH_BUTTON_ART)
	ToolButton(button)
end

local function Spinner(editBox)
	EditBox(editBox)
	Skin.TipStepper(editBox.DecrementButton, 'previous')
	Skin.TipStepper(editBox.IncrementButton, 'next')
end

local function ItemButtonArt(button)
	Fade(button:GetNormalTexture())
	Skin.SquareIcon(button, button.icon)
end

local function ItemButton(button)
	Once(button, ItemButtonArt)
end

local function SlotButtonArt(button)
	Fade(button:GetNormalTexture())
	Fade(button.SlotBackground)
	Skin.SquareIcon(button, button.Icon)
	Skin.TipCount(button.Count)
end

local function SlotButton(button)
	Once(button, SlotButtonArt)
end

-- the edit box looks its fonts up by name, so ours need one
local function NoteFonts()
	if BUI_ProfessionsNoteFont then return end
	Body(CreateFont('BUI_ProfessionsNoteFont'))
	Label(CreateFont('BUI_ProfessionsNoteHintFont'))
end

local function Note(note)
	Fade(note.Border)
	Shell(note)
	Label(note.TitleBox.Title)

	NoteFonts()
	local editBox = note.ScrollingEditBox:GetEditBox()
	editBox.fontName, editBox.defaultFontName = 'BUI_ProfessionsNoteFont', 'BUI_ProfessionsNoteHintFont'
	Face(editBox)
end

local function VerticalDivider(divider)
	FadeRegions(divider)
	if not divider._buiLine then divider._buiLine = context.Line(divider, divider, true) end
end

local function TabLine(divider)
	FadeRegions(divider)
	if divider._buiLine then return end
	local line = Painter.Fill(Own(divider:CreateTexture(nil, 'ARTWORK')), 'skinBorder')
	line:SetPoint('BOTTOMLEFT', 0, TAB_LINE_OFFSET)
	line:SetPoint('BOTTOMRIGHT', 0, TAB_LINE_OFFSET)
	line:SetHeight(1)
	BUILib.Skin.PixelAlign(divider, divider, function(left, right, _, bottom, pixel)
		local y = BUILib.Widget.SnapY(bottom + TAB_LINE_OFFSET, pixel) - bottom
		line:SetPoint('BOTTOMLEFT', divider, 'BOTTOMLEFT', BUILib.Widget.SnapX(left, pixel) - left, y)
		line:SetPoint('BOTTOMRIGHT', divider, 'BOTTOMRIGHT', BUILib.Widget.SnapX(right, pixel) - right, y)
		line:SetHeight(pixel)
	end)
	divider._buiLine = line
end

local function CategoryTitle(category)
	TitleFace(category:GetTitleRegion())
end

local function CategoryArt(category)
	Fade(category:GetNormalTexture())
	Fade(category:GetHighlightTexture())
end

local function OnCategoryInit(category)
	CategoryTitle(category)
	Once(category, CategoryArt)
	if category._buiFill then return end
	local fill = Own(category:CreateTexture(nil, 'BACKGROUND'))
	fill:SetAllPoints(category)
	fill:SetColorTexture(1, 1, 1, 0.04)
	category._buiFill = fill
end

local function FillRow(texture, row)
	texture:ClearAllPoints()
	texture:SetAllPoints(row)
	texture:SetBlendMode('BLEND')
end

local function OnRecipeInit(row)
	if row._buiRecipe then return end
	row._buiRecipe = true
	FillRow(row.SelectedOverlay, row)
	Skin.SelectedTexture(row.SelectedOverlay, ROW_ALPHA.picked)
	FillRow(row.HighlightOverlay, row)
	row.HighlightOverlay:SetAlpha(1)
	row.HighlightOverlay:SetColorTexture(1, 1, 1, ROW_ALPHA.hover)
	Face(row.Label)
	Face(row.Count)
	Face(row.SkillUps.Text)
end

local function OnReagentSlotInit(slot)
	SlotButton(slot.Button)
	Face(slot.Name)
	if slot.Checkbox then Once(slot.Checkbox, CheckBox) end
end

-- these two are the plus sign, so they only stay when there is something to add
local function OnModifyingRequired(button, isRequired)
	button:GetNormalTexture():SetAlpha(isRequired and 1 or 0)
	button:GetPushedTexture():SetAlpha(isRequired and 1 or 0)
end

local function CellArt(cell)
	TitleFace(cell.Text)
	if not cell.IconBorder then return end
	Fade(cell.IconBorder)
	Skin.SquareIcon(cell, cell.Icon)
end

local function TableCell(cell)
	Once(cell, CellArt)
end

local function TableRow(row)
	if not row._buiTableRow then
		row._buiTableRow = true
		row.HighlightTexture:SetBlendMode('BLEND')
		row.HighlightTexture:SetColorTexture(1, 1, 1, ROW_ALPHA.hover)
	end
	for _, cell in ipairs(row.cells or {}) do TableCell(cell) end
end

local function Table(list)
	FadeKeys(list, LIST_ART)
	Shell(list.NineSlice)
	ScrollBar(list.ScrollBar)
	Body(list.ResultsText)
	for _, header in ipairs({ list.HeaderContainer:GetChildren() }) do
		if header.Arrow then TableHeader(header) end
	end
	Skin.SweepScrollBox(list.ScrollBox, context.Guard(TableRow))
end

local function RecipeList(list)
	FadeKeys(list, { 'Background', 'BackgroundNineSlice' })
	Shell(list)
	Dropdown(list.FilterDropdown)
	EditBox(list.SearchBox)
	ScrollBar(list.ScrollBar)
	Body(list.NoResultsText)
end

local function QualityDialog(dialog)
	Dialog(dialog)
	Each(dialog, { 'Container1', 'Container2', 'Container3' }, function(quality)
		SlotButton(quality.Button)
		Spinner(quality.EditBox)
	end)
	Button(dialog.AcceptButton)
	Button(dialog.CancelButton)
end

local function Schematic(form)
	local track = form.TrackRecipeCheckbox
	CheckBox(track)
	CheckBox(form.AllocateBestQualityCheckbox)
	local trackLabel = track.Text or track:GetFontString()
	if trackLabel then track:SetPoint('TOPRIGHT', -(trackLabel:GetStringWidth() + 20), -16) end

	Skin.TipFont(form.OutputText, 'title', RECIPE_TITLE_SCALE)
	TitleFace(form.RecraftingOutputText)
	Each(form, RECIPE_TEXTS, Face)
	Each(form, { 'Reagents', 'OptionalReagents', 'FinishingReagents' }, function(reagents) Label(reagents.Label) end)
	Body(form.RecipeSourceButton.Text)
	FadeKeys(form.Details, { 'BackgroundTop', 'BackgroundMiddle', 'BackgroundBottom', 'BackgroundMinimized' })
	Label(form.Details.Label)
	QualityDialog(form.QualityDialog)
end

local function UpdateRankFill(rankBar)
	local ratio = rankBar.ratio or 0
	local fill = rankBar._buiFill
	fill:SetShown(ratio > 0)
	if ratio > 0 then fill:SetWidth((rankBar:GetWidth() - 2 - rankBar:GetHeight()) * ratio) end
	rankBar.Flare:Hide()
end

local function RankFill(rankBar)
	local fill = Own(rankBar:CreateTexture(nil, 'ARTWORK'))
	fill:SetPoint('TOPLEFT', 1, -1)
	fill:SetPoint('BOTTOMLEFT', 1, 1)
	fill:SetTexture(BUI.GetGlobalTexture())
	return fill
end

local function LayoutRankBar(rankBar)
	local expansion = rankBar.ExpansionDropdownButton
	Place(expansion, 'TOPRIGHT')
	expansion:SetPoint('BOTTOMRIGHT')
	expansion:SetWidth(rankBar:GetHeight())

	local divider = Painter.Fill(Own(rankBar:CreateTexture(nil, 'OVERLAY')), 'skinBorder')
	divider:SetPoint('TOPRIGHT', expansion, 'TOPLEFT', 0, -1)
	divider:SetPoint('BOTTOMRIGHT', expansion, 'BOTTOMLEFT', 0, 1)
	PixelUtil.SetWidth(divider, 1, 1)
	Place(rankBar.Rank, 'TOPLEFT')
	rankBar.Rank:SetPoint('BOTTOMRIGHT', expansion, 'BOTTOMLEFT')
end

local function RankBar(rankBar)
	FadeKeys(rankBar, { 'Background', 'Border' })
	Fade(rankBar.Fill)
	Shell(rankBar)
	if not rankBar._buiFill then
		rankBar._buiFill = RankFill(rankBar)
		LayoutRankBar(rankBar)
		Hook(rankBar, 'Update', UpdateRankFill)
	end
	rankBar._buiFill:SetVertexColor(SELECTED[1], SELECTED[2], SELECTED[3], 1)

	local text = rankBar.Rank.Text
	Face(text)
	local font, size = text:GetFont()
	BUI.SetFont(text, font, size, 'OUTLINE')
	Fade(rankBar.ExpansionDropdownButton.Texture)
	Skin.TipArrow(rankBar.ExpansionDropdownButton, true)
	UpdateRankFill(rankBar)
end

local function OutputEntry(entry)
	local box = entry.ItemContainer
	FadeRegions(box)
	Shell(box)
	ItemButton(box.Item)
	TitleFace(box.Text)
	Skin.TipFace(box.CritText, 'body', 0.8)
	for _, row in ipairs(entry.Rows) do
		Fade(row.Bracket)
		Body(row.Text)
		if row.Item then ItemButton(row.Item) end
	end
end

local function OnOutputEntry(entry)
	Once(entry, OutputEntry)
	Skin.TipShellEdges(entry.ItemContainer, entry.ItemContainer.CritFrame:IsShown())
	for button in entry.itemButtonPool:EnumerateActive() do SlotButton(button) end
end

local function CraftingPage(page)
	RecipeList(page.RecipeList)
	FadeKeys(page.SchematicForm, { 'Background', 'MinimalBackground', 'NineSlice' })
	Shell(page.SchematicForm)
	Schematic(page.SchematicForm)
	RankBar(page.RankBar)
	Each(page, { 'CreateButton', 'CreateAllButton', 'ViewGuildCraftersButton' }, Button)
	Spinner(page.CreateMultipleInputBox)
	for _, slot in ipairs(page.InventorySlots) do ItemButton(slot) end
	FadeRegions(page.GearSlotDivider)
	Body(page.ConcentrationDisplay.Amount)
	EditBox(page.MinimizedSearchBox)
	Chrome(page.MinimizedSearchResults)
	ScrollBar(page.MinimizedSearchResults.ScrollBar)
	OutputLog(page.CraftingOutputLog)
end

local function OnTabSelected(tab, isSelected)
	Skin.TipTabSelected(tab, isSelected == true)
end

local function SelectTab(tab)
	context.Tab(tab)
	if not tab._buiSelectTab then
		tab._buiSelectTab = true
		Hook(tab, 'SetTabSelected', OnTabSelected)
	end
	OnTabSelected(tab, tab.isSelected)
end

local function SpecTabs(spec)
	for tab in spec.tabsPool:EnumerateActive() do
		context.Keep(tab.StateIcon)
		context.Keep(tab.StateIconGlow)
		SelectTab(tab)
	end
end

local function SpecPreview(preview)
	Fade(preview.Background)
	Shell(preview)
	Skin.TipFont(preview.Title, 'title', 1.5)
	Body(preview.Description)
	Label(preview.HighlightsHeader)
	for _, highlight in ipairs(preview.Highlights) do Body(highlight.Description) end
end

local function SpecPage(spec)
	local tree, path = spec.TreeView, spec.DetailedView
	FadeRegions(spec.PanelFooter)
	Fade(tree.Background)
	Title(tree.TreeName)
	Body(tree.TreeDescription)

	Fade(path.Background)
	Title(path.PathName)
	Fade(path.UnspentPoints.CurrencyBackground)
	Body(path.UnspentPoints.Count)
	Button(path.SpendPointsButton)
	Button(path.UnlockPathButton)

	VerticalDivider(spec.VerticalDivider)
	TabLine(spec.TopDivider)
	SpecPreview(spec.TreePreview)
	Each(spec, SPEC_BUTTONS, Button)
	SpecTabs(spec)
end

local function OrderBrowser(browse)
	RecipeList(browse.RecipeList)
	ToolButton(browse.FavoritesSearchButton)
	Button(browse.SearchButton)
	FadeKeys(browse.BackButton, { 'Left', 'Middle', 'Right' })
	Skin.TipPageButton(browse.BackButton, 'previous')
	Table(browse.OrderList)
	for _, tab in ipairs(browse.orderTypeTabs) do SelectTab(tab) end
	Fade(browse.OrdersRemainingDisplay.Background)
	Body(browse.OrdersRemainingDisplay.OrdersRemaining)
end

local function OnOrderSet(view)
	Label(view.OrderInfo.NoteBox.NoteTitle)
	for _, item in ipairs(view.OrderInfo.NPCRewardsFrame.RewardItems) do SlotButton(item) end
end

local function OrderInfo(order)
	Fade(order.CutDivider)
	Panel(order)
	Each(order, ORDER_LABELS, Label)
	Each(order, { 'PostedByValue', 'TimeRemainingValue' }, Body)
	Each(order, { 'BackButton', 'StartOrderButton', 'DeclineOrderButton', 'ReleaseOrderButton' }, Button)
	StretchButton(order.SocialDropdown)
	Fade(order.NoteBox.Background.Border)
	Shell(order.NoteBox)
	Face(order.NoteBox.NoteText)
	Face(order.OrderReagentsWarning.Text)
	Fade(order.NPCRewardsFrame.Background)
	Label(order.NPCRewardsFrame.RewardText)
end

local function DeclineDialog(dialog)
	Dialog(dialog)
	Body(dialog.ConfirmationText)
	Note(dialog.NoteEditBox)
	Button(dialog.CancelButton)
	Button(dialog.ConfirmButton)
end

local function OrderView(view)
	OrderInfo(view.OrderInfo)
	OnOrderSet(view)

	local details, fulfillment = view.OrderDetails, view.OrderDetails.FulfillmentForm
	Panel(details)
	Schematic(details.SchematicForm)
	TitleFace(fulfillment.ItemName, RECIPE_TITLE_SCALE)
	Body(fulfillment.OrderCompleteText)
	Note(fulfillment.NoteEditBox)

	RankBar(view.RankBar)
	Body(view.ConcentrationDisplay.Amount)
	Each(view, { 'CreateButton', 'CompleteOrderButton', 'StartRecraftButton', 'StopRecraftButton' }, Button)
	DeclineDialog(view.DeclineOrderDialog)
	OutputLog(view.CraftingOutputLog)
end

local function SkinCrafting(frame)
	Chrome(frame)
	Skin.RegisterTabSystem(frame.TabSystem, context, frame)
	CraftingPage(frame.CraftingPage)
	SpecPage(frame.SpecPage)
	OrderBrowser(frame.OrdersPage.BrowseFrame)
	OrderView(frame.OrdersPage.OrderView)
end

local function HasNothingPickedBelow(button, level)
	local filters = button.categoryFilters
	if level == 1 then return filters.secondaryCategoryID == nil end
	if level == 2 then return filters.tertiaryCategoryID == nil end
	return true
end

local function CategoryRule(button)
	Skin.HideTipShell(button)
	Fade(button.SpacerLine)
	Skin.FlatCategoryRule(context, button)
end

local function RecraftButton(button)
	Skin.HideFlatCategory(button)
	Skin.TipCategoryButton(context, button, CATEGORY_TITLE_SCALE)
	button.Text:SetJustifyH('CENTER')
	button.Text:SetPoint('LEFT', button, 'LEFT', 4, 0)
end

-- the recraft one sits in the same list but has no category
local function OnCategoryButton(button)
	if button.isSpacer then return CategoryRule(button) end
	if not button.categoryInfo then return RecraftButton(button) end
	local level = MENU_LEVELS[button.categoryInfo.type] or 1
	local isSelected = button.SelectedTexture:IsShown()
	local isPicked = isSelected and HasNothingPickedBelow(button, level)
	Skin.FlatCategoryButton(context, button, level, isSelected, isPicked, level == 1 and CATEGORY_TITLE_SCALE or nil)
end

local function CategoryList(categories)
	local list, scrollBar = categories.ScrollBox, categories.ScrollBar
	Panel(categories)
	Skin.SweepScrollBox(list, context.Guard(OnCategoryButton))
	ScrollBar(scrollBar)

	-- the game puts the top arrow on the recraft button, even with nothing to scroll
	scrollBar:SetPoint('TOPLEFT', list, 'TOPRIGHT', 3, 0)
	scrollBar:SetPoint('BOTTOMLEFT', list, 'BOTTOMRIGHT', 3, 2)
	scrollBar:SetHideIfUnscrollable(true)
end

local function BrowseOrders(page)
	local bar = page.SearchBar
	ToolButton(bar.FavoritesSearchButton)
	EditBox(bar.SearchBox)
	Button(bar.SearchButton)
	context.TextDropdown(bar.FilterDropdown)
	CategoryList(page.CategoryList)
	Table(page.RecipeList)
	page.RecipeList.ScrollBar:SetHideIfUnscrollable(true)
end

local function Payment(payment)
	Each(payment, { 'Tip', 'Duration', 'TimeRemaining', 'PostingFee', 'TotalPrice' }, Label)
	Note(payment.NoteEditBox)
	for _, child in ipairs({ payment.TipMoneyInputFrame:GetChildren() }) do
		if child:IsObjectType('EditBox') then EditBox(child) end
	end
	Body(payment.TimeRemainingDisplay.Text)
	Dropdown(payment.DurationDropdown)
	Button(payment.ListOrderButton)
	Button(payment.CancelOrderButton)
end

local function Recipient(form)
	local recipient = form.OrderRecipientDisplay
	Dropdown(form.OrderRecipientDropdown)
	EditBox(form.OrderRecipientTarget)
	Label(recipient.PostedTo)
	Label(recipient.Crafter)
	Body(recipient.CrafterValue)
	StretchButton(recipient.SocialDropdown)
end

local function OrderForm(form)
	Fade(form.RecipeHeader)
	TitleFace(form.RecipeName, RECIPE_TITLE_SCALE)
	TitleFace(form.RecraftRecipeName, RECIPE_TITLE_SCALE)
	Label(form.ProfessionText)
	Body(form.OrderStateText)
	Panel(form.LeftPanelBackground)
	Panel(form.RightPanelBackground)
	Button(form.BackButton)
	-- the game leaves it floating away from the edge
	form.BackButton:SetPoint('TOPLEFT', 8, 28)

	Label(form.MinimumQuality.Text)
	Dropdown(form.MinimumQuality.Dropdown)
	Recipient(form)
	Label(form.ReagentContainer.Reagents.Label)
	Label(form.ReagentContainer.OptionalReagents.Label)
	Face(form.ReagentContainer.RecraftInfoText)
	Payment(form.PaymentContainer)

	Label(form.TrackRecipeCheckbox.Text)
	CheckBox(form.TrackRecipeCheckbox.Checkbox)
	form.TrackRecipeCheckbox:Layout()
	CheckBox(form.AllocateBestQualityCheckbox)
	Dialog(form.CurrentListings)
	Table(form.CurrentListings.OrderList)
	Button(form.CurrentListings.CloseButton)
end

local function SkinCustomerOrders(frame)
	Chrome(frame)
	FadeKeys(frame, { 'MoneyFrameInset', 'MoneyFrameBorder' })
	Shell(frame.MoneyFrameBorder)
	Skin.HoldMoneyFont(frame.MoneyFrameBorder.MoneyFrame)
	Skin.RegisterTabStrip(frame, frame.Tabs, context)
	Skin.RefreshTabStrip(frame)
	BrowseOrders(frame.BrowseOrders)
	ToolButton(frame.MyOrdersPage.RefreshButton)
	Table(frame.MyOrdersPage.OrderList)
	OrderForm(frame.Form)
end

local function SpellName(button)
	Body(button.spellString)
end

local function SpellButton(button)
	Skin.SquareIcon(button, button.IconTexture)
	Label(button.subSpellString)
	SpellName(button)
end

local function SkillBar(bar)
	FadeKeys(bar, { 'capLeft', 'capRight', 'BGLeft', 'BGRight', 'BGMiddle' })
	bar:SetStatusBarTexture(BUI.GetGlobalTexture())
	bar:SetStatusBarColor(SELECTED[1], SELECTED[2], SELECTED[3], 1)
	Shell(bar)
	Face(bar.rankText)
end

local function ProfessionCard(row)
	Fade(row.icon)
	Fade(row.IconBorder)
	context.Card(row)
	Skin.TipFont(row.ProfessionName, 'title', CARD.titleScale)
	Label(row.Rank)
	Skin.TipFont(row.missingHeader, 'title', CARD.titleScale)
	Body(row.missingText)
	SpellButton(row.SpellButton1)
	SpellButton(row.SpellButton2)
	SkillBar(row.StatusBar)
end

local function PlaceSpellButton(button, relativeTo, relativePoint, x)
	button:SetSize(SPELL.size, SPELL.size)
	Place(button, 'RIGHT', relativeTo, relativePoint, x, 0)
	Place(button.spellString, 'LEFT', button, 'RIGHT', SPELL.labelGap, 0)
end

local function LayoutCard(row)
	local name, bar = row.ProfessionName, row.StatusBar
	Place(name, 'TOPLEFT', row, 'TOPLEFT', CARD.pad, -CARD.pad)
	Place(row.Rank, 'TOPLEFT', name, 'BOTTOMLEFT', 0, -CARD.lineGap)
	row.Rank:SetWidth(CARD.textWidth)
	row.Rank:SetWordWrap(false)

	Place(row.missingHeader, 'TOPLEFT', row, 'TOPLEFT', CARD.pad, -CARD.pad)
	Place(row.missingText, 'TOPLEFT', row.missingHeader, 'BOTTOMLEFT', 0, -CARD.lineGap)
	row.missingText:SetWidth(CARD.width - CARD.pad * 2)

	bar:SetSize(CARD.textWidth, 14)
	Place(bar, 'BOTTOMLEFT', row, 'BOTTOMLEFT', CARD.pad, CARD.pad)
	Place(bar.rankText, 'CENTER', bar, 'CENTER', 0, 0)

	if row.UnlearnButton then Place(row.UnlearnButton, 'LEFT', name, 'RIGHT', 8, 0) end
	PlaceSpellButton(row.SpellButton1, row, 'RIGHT', -(CARD.pad + SPELL.label))
	PlaceSpellButton(row.SpellButton2, row.SpellButton1, 'LEFT', -(SPELL.label + SPELL.gap))
end

local function LayoutBook(frame)
	if isBookLaidOut or not context.Enabled() then return end
	local step = CARD.height + CARD.gap
	local previous
	for _, key in ipairs(PROFESSION_ROWS) do
		local row = frame.ProfessionsContentFrame[key]
		row:SetSize(CARD.width, CARD.height)
		if previous then
			Place(row, 'TOPLEFT', previous, 'BOTTOMLEFT', 0, -CARD.gap)
		else
			Place(row, 'TOPLEFT', frame, 'TOPLEFT', CARD.left, CARD.top)
		end
		LayoutCard(row)
		previous = row
	end
	frame:SetHeight(CARD.left - CARD.top + #PROFESSION_ROWS * step - CARD.gap)
	isBookLaidOut = true
end

-- those spell buttons are secure, so the book waits for combat to end
local function SkinBook(frame)
	Chrome(frame)
	Fade(ProfessionsBookPage1)
	Fade(ProfessionsBookPage2)
	Each(frame.ProfessionsContentFrame, PROFESSION_ROWS, ProfessionCard)
	BUI.Events:AfterCombat(function() context.Safely(LayoutBook, frame) end, 'Skin.ProfessionsBookLayout')
end

local function InstallBook(frame)
	Each(frame.ProfessionsContentFrame, PROFESSION_ROWS, function(row)
		Hook(row.SpellButton1, 'UpdateButton', SpellName)
		Hook(row.SpellButton2, 'UpdateButton', SpellName)
	end)
end

-- both crafting windows need these, whichever loads first brings them
local function InstallTemplates()
	if hasTemplateHooks then return end
	hasTemplateHooks = true
	Hook(ProfessionsRecipeListCategoryMixin, 'Init', OnCategoryInit)
	Hook(ProfessionsRecipeListCategoryMixin, 'OnEnter', CategoryTitle)
	Hook(ProfessionsRecipeListCategoryMixin, 'OnLeave', CategoryTitle)
	Hook(ProfessionsRecipeListRecipeMixin, 'Init', OnRecipeInit)
	Hook(ProfessionsRecipeSlotBaseMixin, 'Init', OnReagentSlotInit)
	Hook(ProfessionsReagentSlotButtonMixin, 'SetModifyingRequired', OnModifyingRequired)
	Hook(ProfessionsCrafterTableHeaderStringMixin, 'Init', TableHeader)
end

local function Reveal(frame)
	if not isHiddenForWidth then return end
	isHiddenForWidth = false
	frame:SetAlpha(1)
end

local function HideUntilSized(frame)
	if frame.currentPageWidth then return Reveal(frame) end
	isHiddenForWidth = true
	frame:SetAlpha(0)
end

local function InstallCrafting(frame)
	InstallTemplates()
	Hook(ProfessionsCraftingOutputLogElementMixin, 'Init', OnOutputEntry)
	Hook(frame.SpecPage, 'InitializeTabs', SpecTabs)
	Hook(frame.OrdersPage.OrderView, 'SetOrder', OnOrderSet)
	frame:HookScript('OnShow', context.Guard(HideUntilSized))
	hooksecurefunc(frame, 'SetTab', Reveal)
	hooksecurefunc(frame, 'ApplyDesiredWidth', Reveal)
end

local function InstallCustomerOrders(frame)
	InstallTemplates()
	Hook(ProfessionsCustomerOrdersCategoryButtonMixin, 'UpdateSelected', OnCategoryButton)
	Hook(frame.Form, 'SetupDurationDropdown', function(form) Face(form.PaymentContainer.DurationDropdown.Text) end)
end

context.Window('ProfessionsFrame', { skin = SkinCrafting, install = InstallCrafting })
context.Window('ProfessionsBookFrame', { skin = SkinBook, install = InstallBook })
context.Window('ProfessionsCustomerOrdersFrame', { skin = SkinCustomerOrders, install = InstallCustomerOrders })

context.OnDisable(function() Skin.HideFlatCategories(context) end)
