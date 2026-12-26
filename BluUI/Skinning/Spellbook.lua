local _, BUI = ...

local ipairs = ipairs

local Skin = BUI.Skinning

local SPELL_ART = { 'Border', 'BorderSheen', 'IconHighlight' }
local PVP_ROW_ART = { 'Border', 'Selected' }

local context = Skin.Define('spellbook', {
	name = 'Spellbook',
	description = 'The spellbook, talents and specialization window: dark pages, framed spell icons, segmented category tabs, card rows for PvP talents, dimmed talent tree, loadout and hero talent dialogs.',
	icon = 'Interface/Icons/INV_Misc_Book_09',
})
local Hook = context.Hook
local Fade, Refade, FadeRegions = context.Fade, context.Refade, context.FadeRegions
local FadeKeys, FadeArt = context.FadeKeys, context.FadeArt
local Shell, Button, EditBox, Title = context.Shell, context.Button, context.EditBox, context.Title
local TipFont, TipFace = Skin.TipFont, Skin.TipFace

local treeArt

local function SkinSpell(spell)
	if spell:IsForbidden() then return end
	local button = spell.Button
	Fade(spell.Backplate)
	FadeKeys(button, SPELL_ART)
	if spell._buiSpell then return end

	spell._buiSpell = true
	Skin.SquareIcon(button, button.Icon)
	TipFont(spell.Name, 'title', 1.15)
	TipFont(spell.SubName, 'label')
	TipFont(spell.RequiredLevel, 'label')
end

-- blizzard lights both of these up again on every hover, and the second one on a click
local function OnSpellEnter(spell)
	Refade(spell.Backplate)
	Skin.SetIconEdgeColor(spell.Button.Icon, unpack(Skin.HoverColor()))
end

local function OnSpellLeave(spell)
	Refade(spell.Backplate)
	Refade(spell.Button.IconHighlight)
	Skin.SetIconEdgeColor(spell.Button.Icon)
end

local function OnSpellPressed(spell)
	Refade(spell.Button.IconHighlight)
end

local function SkinHeader(header)
	if header:IsForbidden() then return end
	Fade(header.Backplate)
	Fade(header.Border)
	TipFont(header.Text, 'title', 1.4)
	header._buiDivider = header._buiDivider or context.Line(header, header.Border, false, 20, 0, 'OVERLAY')
end

local function SkinPages(pages)
	for _, element in pages:EnumerateFrames() do
		if element.Button then
			SkinSpell(element)
		elseif element.Border then
			SkinHeader(element)
		end
	end
end

local function SkinPreviewRows(preview)
	for _, row in ipairs({ preview:GetChildren() }) do
		if row:IsObjectType('Button') then
			if not row._buiPreviewRow then
				row._buiPreviewRow = true
				row.HighlightTexture:SetColorTexture(1, 1, 1, 0.08)
				row.HighlightTexture:SetBlendMode('BLEND')
				Skin.CropIcon(row.Icon)
			end
			Skin.TipFaceTree(row, 1, 'body')
		end
	end
end

local function SkinSearch(page)
	EditBox(page.SearchBox)
	FadeArt(page.SearchPreviewContainer)
	Shell(page.SearchPreviewContainer)
	SkinPreviewRows(page.SearchPreviewContainer)
end

local function SkinSpellBook(book)
	FadeRegions(book)
	FadeKeys(book, { 'TopBar', 'BookBGHalved', 'BookBGLeft', 'BookBGRight', 'BookCornerFlipbook', 'Bookmark' })
	context.SegmentTabs(book.CategoryTabSystem)
	SkinSearch(book)
	context.Paging(book.PagedSpellsFrame.PagingControls)
	SkinPages(book.PagedSpellsFrame)
end

local function SkinPoints(display)
	TipFont(display.CurrencyLabel, 'title', 1.3)
	TipFace(display.CurrentAmountContainer.CurrencyAmount, 'title', 2)
end

local function SkinPvpTalent(row)
	if row:IsForbidden() then return end
	FadeKeys(row, PVP_ROW_ART)
	Fade(row:GetHighlightTexture())
	context.Card(row)
	if not row._buiPvpRow then
		row._buiPvpRow = true
		Skin.SquareIcon(row, row.Icon)
		context.Face(row.Name)
	end
	Skin.SetActiveEdge(row, row.selectedHere == true)
end

local function SkinPvpTalents(list, tray)
	FadeKeys(list, { 'Top', 'Middle', 'Bottom' })
	Shell(list)
	context.ScrollBar(list.ScrollBar)
	Skin.ForEachScrollFrame(list.ScrollBox, SkinPvpTalent)

	TipFont(tray.Label, 'title')
	for _, slot in ipairs(tray.Slots) do Fade(slot.Shadow) end
end

local function SkinHeroTree(tree)
	TipFont(tree.HeroSpecLabel, 'title', 1.3)
	TipFace(tree.ChooseSpecLabel1, 'title', 1.2)
	TipFace(tree.ChooseSpecLabel2, 'title', 1.6)
	TipFace(tree.LockedLabel1, 'title', 1.3)
	TipFace(tree.LockedLabel2, 'title', 1.1)
	TipFace(tree.CurrencyFrame.Text, 'title', 1.8)
end

local function SkinTalents(talents)
	FadeKeys(talents, { 'BlackBG', 'BottomBar' })
	treeArt = talents.Background
	treeArt:SetAlpha(0.7)

	Button(talents.ApplyButton)
	Button(talents.InspectCopyButton)
	context.Dropdown(talents.LoadSystem:GetDropdown())
	SkinSearch(talents)
	SkinPoints(talents.ClassCurrencyDisplay)
	SkinPoints(talents.SpecCurrencyDisplay)
	SkinPvpTalents(talents.PvPTalentList, talents.PvPTalentSlotTray)
	Fade(talents.WarmodeButton.Indent)
	SkinHeroTree(talents.HeroTalentsContainer)
end

local function SkinSpecSpell(spell)
	Fade(spell.Ring)
	if spell._buiSpecSpell then return end
	spell._buiSpecSpell = true
	spell.CircleMask:Hide()
	Skin.SquareIcon(spell, spell.Icon)
end

local function SkinSpec(spec)
	if spec:IsForbidden() then return end
	if not spec._buiSpecContent then
		spec._buiSpecContent = true
		TipFont(spec.SpecName, 'title', 2.2)
		TipFont(spec.Description, 'body', 1.2)
		TipFont(spec.RoleName, 'body', 1.2)
		TipFont(spec.SampleAbilityText, 'label', 1.2)
		TipFace(spec.ActivatedText, 'title', 1.3)
	end
	Button(spec.ActivateButton)
	for spell in spec.SpellButtonPool:EnumerateActive() do SkinSpecSpell(spell) end
end

local function SkinSpecs(page)
	for spec in page.SpecContentFramePool:EnumerateActive() do SkinSpec(spec) end
end

local function SkinHeroSpec(spec)
	if spec:IsForbidden() then return end
	Button(spec.ActivateButton)
	Button(spec.ApplyChangesButton)
	if spec._buiHeroSpec then return end

	spec._buiHeroSpec = true
	TipFont(spec.SpecName, 'title', 1.8)
	TipFont(spec.Description, 'body', 1.2)
	TipFace(spec.ActivatedText, 'title', 1.3)
	TipFace(spec.CurrencyFrame.LabelText, 'body')
	TipFace(spec.CurrencyFrame.AmountText, 'title', 2)
end

local function SkinHeroSpecs(dialog)
	for spec in dialog.SpecContentFramePool:EnumerateActive() do SkinHeroSpec(spec) end
end

local function SkinHeroDialog(dialog)
	FadeArt(dialog)
	Fade(dialog.Background)
	Shell(dialog)
	Title(dialog.TitleContainer.TitleText)
	context.Close(dialog.CloseButton)
	SkinHeroSpecs(dialog)
end

local function SkinLoadoutDialog(dialog)
	if dialog:IsForbidden() then return end
	FadeArt(dialog.Border)
	FadeRegions(dialog)
	Shell(dialog)
	Title(dialog.Title)
	Button(dialog.AcceptButton)
	Button(dialog.CancelButton)
	Button(dialog.DeleteButton)
	TipFont(dialog.NameControl.Label, 'label')
	EditBox(dialog.NameControl.EditBox)

	local import = dialog.ImportControl
	if import then
		TipFont(import.Label, 'label')
		context.TextBox(import.InputContainer)
	end

	local shared = dialog.UsesSharedActionBars
	if shared then
		context.CheckBox(shared.CheckButton)
		TipFace(shared.Label, 'body')
	end
end

context.Window('PlayerSpellsFrame', {
	skin = function(frame)
		context.Chrome(frame)
		Skin.RegisterTabSystem(frame.TabSystem, context, frame)
		SkinSpellBook(frame.SpellBookFrame)
		SkinTalents(frame.TalentsFrame)
		FadeKeys(frame.SpecFrame, { 'BlackBG', 'Background' })
		SkinSpecs(frame.SpecFrame)
		SkinLoadoutDialog(ClassTalentLoadoutImportDialog)
		SkinLoadoutDialog(ClassTalentLoadoutCreateDialog)
		SkinLoadoutDialog(ClassTalentLoadoutEditDialog)
		SkinHeroDialog(HeroTalentsSelectionDialog)
	end,
	show = function(frame) Skin.RefreshTabSystem(frame.TabSystem) end,
	install = function(frame)
		-- outfits are a copy of the spells, so they need their own hooks
		for _, mixin in ipairs({ SpellBookItemMixin, SpellBookOutfitItemMixin }) do
			Hook(mixin, 'UpdateVisuals', SkinSpell)
			Hook(mixin, 'OnIconEnter', OnSpellEnter)
			Hook(mixin, 'OnIconLeave', OnSpellLeave)
			Hook(mixin, 'OnIconMouseDown', OnSpellPressed)
			Hook(mixin, 'OnIconMouseUp', OnSpellPressed)
		end
		-- the headings can't be hooked, so go over the page every time it's drawn
		Hook(frame.SpellBookFrame.PagedSpellsFrame, 'DisplayViewsForCurrentPage', SkinPages)
		Hook(PvPTalentListButtonMixin, 'Update', SkinPvpTalent)
		Hook(frame.SpecFrame, 'UpdateSpecFrame', SkinSpecs)
		Hook(HeroTalentsSelectionDialog, 'ShowDialog', SkinHeroSpecs)
		for _, page in ipairs({ frame.SpellBookFrame, frame.TalentsFrame }) do
			page.SearchPreviewContainer:HookScript('OnShow', context.Guard(SkinPreviewRows))
		end
	end,
})

context.OnDisable(function()
	if treeArt then treeArt:SetAlpha(1) end
	treeArt = nil
end)
