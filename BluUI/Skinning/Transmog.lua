local _, BUI = ...

local ipairs = ipairs

local Skin = BUI.Skinning

local OUTFIT_ART = { 'NormalTexture', 'HighlightTexture', 'Selected', 'SelectedPurple', 'Glow', 'GlowPurple' }
local ITEM_ART = { 'Border', 'BorderHighlight', 'StateTexture' }
local SET_ART = { 'Border', 'Highlight', 'TransmogStateTexture' }
local DISPLAY_ICON_SCALE = 0.8

local context = Skin.Define('transmog', {
	name = 'Transmogrify',
	description = 'The transmogrifier at the vendor: outfit cards, framed slot icons around the model, item and set cards with a white edge on the applied look, and the appearance tabs on the library tab strip.',
	icon = 'Interface/Icons/INV_Arcane_Orb',
	newLook = true,
})
local Hook, Keep = context.Hook, context.Keep
local Fade, FadeRegions, FadeKeys = context.Fade, context.FadeRegions, context.FadeKeys
local Button, Card, TextDropdown = context.Button, context.Card, context.TextDropdown
local Body, Title = context.Body, context.Title

local function Place(region, ...)
	region:ClearAllPoints()
	region:SetPoint(...)
end

local function Toggle(toggle)
	context.CheckBox(toggle.Checkbox)
	Body(toggle.Text)
end

local function MarkIcon(icon, isMarked)
	if isMarked then
		Skin.SetIconEdgeColor(icon, unpack(Skin.SELECTED_COLOR))
	else
		Skin.SetIconEdgeColor(icon)
	end
end

local function PaintOutfit(outfit)
	local button, icon = outfit.OutfitButton, outfit.OutfitIcon
	local text = button.TextContent
	local isSelected = button.Selected:IsShown()
	Skin.SetActiveEdge(button, isSelected)
	Skin.TipFont(text.Name, isSelected and 'title' or 'body')
	Skin.TipFont(text.SituationInfo, 'label')
	-- new font, new line heights
	text:Layout()
	MarkIcon(icon.Icon, icon.OverlayActive:IsShown())
end

local function SkinOutfit(outfit)
	local button, icon = outfit.OutfitButton, outfit.OutfitIcon
	if not outfit._buiOutfit then
		outfit._buiOutfit = true
		Skin.SquareIcon(icon, icon.Icon)
		Hook(outfit, 'SetSelected', PaintOutfit)
	end
	Fade(icon.Border)
	Fade(icon.OverlayActive)
	Fade(icon:GetHighlightTexture())
	FadeKeys(button, OUTFIT_ART)
	Card(button)
	PaintOutfit(outfit)
end

local function SkinOutfits(outfits)
	local spell, list = outfits.ShowEquippedGearSpellFrame, outfits.OutfitList
	FadeRegions(outfits)
	FadeRegions(outfits.MoneyFrame)
	Body(outfits.UsableDiscountText)

	Fade(spell.Button.Border)
	Fade(spell.OverlayFX.OverlayActive)
	Skin.SquareIcon(spell.Button, spell.Button.Icon)
	Title(spell.Label)

	FadeRegions(list)
	context.ScrollBar(list.ScrollBar)
	Skin.SweepScrollBox(list.ScrollBox, context.Guard(SkinOutfit))

	Keep(outfits.PurchaseOutfitButton.Icon)
	Button(outfits.PurchaseOutfitButton)
	Button(outfits.SaveOutfitButton)
end

local function PaintSlot(slot)
	MarkIcon(slot.Icon, slot.SelectedFrame:IsShown())
end

local function SkinSlot(slot)
	if not slot._buiSlot then
		slot._buiSlot = true
		Keep(slot.Icon)
		Keep(slot.DisabledIcon)
		Keep(slot.HiddenVisualIcon)
		Skin.SquareIcon(slot, slot.Icon, 1)
		Hook(slot, 'SetSelected', PaintSlot)
	end
	FadeRegions(slot)
	Fade(slot.SelectedFrame.Border)
	PaintSlot(slot)
end

local function SkinSlots(preview)
	for slot in preview.CharacterAppearanceSlotFramePool:EnumerateActive() do SkinSlot(slot) end
	for slot in preview.CharacterIllusionSlotFramePool:EnumerateActive() do SkinSlot(slot) end
end

local function SkinPreview(preview)
	local options, clear = preview.ToggleOptions, preview.ClearAllPendingButton
	FadeRegions(preview)
	Fade(preview.Gradients)
	Toggle(options.HideIgnoredToggle)
	Toggle(options.SheatheWeaponToggle)
	Toggle(options.PreviewedWeaponToggle)
	Keep(clear.Icon)
	Button(clear)
	SkinSlots(preview)
end

local function EachDisplayButton(items, Act)
	for _, button in ipairs({ items.DisplayTypes:GetChildren() }) do
		if button.StateTexture then Act(button) end
	end
end

local function PaintDisplayButton(button)
	button:GetNormalTexture():SetAlpha(0)
	Skin.TipButtonFonts(button)
	Skin.SetActiveEdge(button, button.StateTexture:IsShown())
end

local function PaintDisplayButtons(items)
	EachDisplayButton(items, PaintDisplayButton)
end

local function SkinDisplayButton(button)
	Button(button)
	Fade(button.StateTexture)
	Fade(button.IconFrame.Border)
	button.IconFrame:SetScale(DISPLAY_ICON_SCALE)
	Place(button.IconFrame, 'LEFT', 4 / DISPLAY_ICON_SCALE, 0)
	button.Text:SetPoint('LEFT', 42, 1)
	PaintDisplayButton(button)
end

local function SkinItems(items)
	Skin.TipFont(items.ActiveSlotTitle, 'title', 1.5)
	TextDropdown(items.WeaponDropdown)
	TextDropdown(items.WeaponSheatheDropdown)
	EachDisplayButton(items, SkinDisplayButton)
	Toggle(items.SecondaryAppearanceToggle)
end

local function SkinSearch(page, tabs)
	local filter, search = page.FilterButton, page.SearchBox
	TextDropdown(filter)
	Place(filter.Text, 'LEFT', 8, 0)
	filter.Text:SetJustifyH('LEFT')

	context.EditBox(search)
	search:SetHeight(filter:GetHeight())
	Place(search, 'LEFT', tabs, 'RIGHT', 8, 0)
	search:SetPoint('RIGHT', filter, 'LEFT', -8, 0)
end

local function SkinPages(page)
	context.Paging(page.PagedContent.PagingControls)
	Body(page.PagedContent.NoEntriesText)
end

local function PaintSituations(situations)
	local kind = C_TransmogOutfitInfo.GetOutfitSituationsEnabled() and 'body' or 'label'
	for row in situations.SituationFramePool:EnumerateActive() do
		Skin.TipFont(row.Title, kind)
		TextDropdown(row.Dropdown)
	end
	Body(situations.EnabledToggle.Text)
end

local function SkinSituations(situations)
	local description, defaults = situations.DescriptionText, situations.DefaultsButton
	Fade(situations.Situations.Background)
	Card(situations.Situations)
	Body(description)
	description:SetPoint('TOPLEFT', 29, -75)
	Button(defaults)
	defaults:SetPoint('TOPRIGHT', -29, -72)
	Button(situations.ApplyButton)
	context.CheckBox(situations.EnabledToggle.Checkbox)
	PaintSituations(situations)
end

local function SkinTabs(tabs, content)
	for _, tab in ipairs(tabs.tabs) do Fade(tab.SelectedHighlight) end
	context.SegmentTabs(tabs)
	Place(tabs, 'TOPLEFT', content, 23, -24)
	tabs:SetFrameLevel(content:GetFrameLevel() + 10)
end

local function SkinWardrobe(wardrobe)
	local content, tabs = wardrobe.TabContent, wardrobe.TabHeaders
	local items, sets, customSets = content.ItemsFrame, content.SetsFrame, content.CustomSetsFrame
	FadeRegions(wardrobe)
	FadeRegions(content)
	context.Shell(content)
	SkinTabs(tabs, content)

	SkinSearch(items, tabs)
	SkinSearch(sets, tabs)
	SkinPages(items)
	SkinPages(sets)
	SkinPages(customSets)
	SkinItems(items)

	local newSet = customSets.NewCustomSetButton
	Button(newSet)
	newSet:SetSize(math.ceil(newSet.Text:GetStringWidth()) + 28, Skin.DropdownHeight())
	Place(newSet, 'LEFT', tabs, 'RIGHT', 8, 0)
	SkinSituations(content.SituationsFrame)
end

local function SkinItem(model)
	FadeKeys(model, ITEM_ART)
	Card(model)
	Skin.SetActiveEdge(model, model.StateTexture:IsShown())
end

local function SkinSet(model)
	FadeKeys(model, SET_ART)
	Card(model)
	Skin.SetActiveEdge(model, model.TransmogStateTexture:IsShown())
end

context.Window('TransmogFrame', {
	skin = function(frame)
		context.Chrome(frame)
		SkinOutfits(frame.OutfitCollection)
		SkinPreview(frame.CharacterPreview)
		SkinWardrobe(frame.WardrobeCollection)
		Skin.TipIconPopup(context, frame.OutfitPopup)
	end,
	show = function(frame) SkinSlots(frame.CharacterPreview) end,
	install = function(frame)
		local content = frame.WardrobeCollection.TabContent
		Hook(frame.CharacterPreview, 'SetupSlots', SkinSlots)
		Hook(content.ItemsFrame, 'RefreshDisplayTypeButtons', PaintDisplayButtons)
		Hook(content.SituationsFrame, 'Init', PaintSituations)
		Hook(content.SituationsFrame, 'Refresh', PaintSituations)
		Hook(TransmogItemModelMixin, 'UpdateItemBorder', SkinItem)
		Hook(TransmogSetModelMixin, 'UpdateSet', SkinSet)
		Hook(TransmogCustomSetModelMixin, 'UpdateSet', SkinSet)
	end,
})
