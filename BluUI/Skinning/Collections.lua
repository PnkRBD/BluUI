local _, BUI = ...

local ipairs = ipairs

local Skin = BUI.Skinning

local SPELL_ART = { 'slotFrameCollected', 'slotFrameUncollected', 'slotFrameUncollectedInnerGlow' }
local TOY_COUNT = 18

local context = Skin.Define('collections', {
	name = 'Collections',
	description = 'Mounts, pets, toys, heirlooms, appearances and campsites: dark panels, clean lists, flat progress bars and library style search and filters.',
	icon = 'Interface/Icons/MountJournalPortrait',
})
local Hook, Once = context.Hook, context.Once
local Fade, FadeRegions, FadeKeys = context.Fade, context.FadeRegions, context.FadeKeys
local Shell, Button, Dropdown, EditBox = context.Shell, context.Button, context.Dropdown, context.EditBox
local ScrollBar, Face, Paging = context.ScrollBar, context.Face, context.Paging

local function Panel(frame)
	FadeRegions(frame)
	Fade(frame.NineSlice)
	Shell(frame)
end

local function Count(inset)
	context.Body(inset.Count)
	Skin.TipFont(inset.Label, 'label')
end

local function BarArt(bar)
	Fade(bar.border)
	bar:SetStatusBarTexture(BUI.GetGlobalTexture())
	bar:SetStatusBarColor(Skin.SELECTED_COLOR[1], Skin.SELECTED_COLOR[2], Skin.SELECTED_COLOR[3], 1)
	Shell(bar)
	Face(bar.text)
end

local function ProgressBar(bar)
	Once(bar, BarArt)
end

local function RefreshPaging(frame)
	Skin.RefreshPageButtons(frame.PagingFrame.PrevPageButton, frame.PagingFrame.NextPageButton)
end

-- blizzard greys the name when you don't have the thing, we only swap the shade
local function RecolorName(name)
	local red, green = name:GetTextColor()
	local isMuted = red < 0.6 or green < 0.6
	name:SetTextColor(unpack(isMuted and Skin.MUTED_COLOR or Skin.BODY_COLOR, 1, 4))
end

local function RowArt(background, selected, highlight)
	Fade(background)
	selected:SetBlendMode('BLEND')
	Skin.SelectedTexture(selected, 0.12)
	highlight:SetBlendMode('BLEND')
	Skin.FlatTexture(highlight, 1, 1, 1, 0.06)
end

local function JournalRow(row)
	RowArt(row.background, row.selectedTexture, row:GetHighlightTexture())
	Skin.SquareIcon(row, row.icon)
end

local function SkinJournalRow(row)
	Once(row, JournalRow)
	Face(row.name)
	RecolorName(row.name)
end

local function SkinMount(row)
	SkinJournalRow(row)
	if not row._buiFill then
		row._buiFill = context.Own(row:CreateTexture(nil, 'BACKGROUND'))
		row._buiFill:SetAllPoints(row)
	end
	local _, green = row.background:GetVertexColor()
	Skin.FlatTexture(row._buiFill, 1, 0, 0, green < 0.6 and 0.12 or 0)
	Skin.TipFont(row.SteadyFlightLabel, 'label')
end

local function SkinPet(row)
	SkinJournalRow(row)
	Skin.TipFont(row.subName, 'label')
end

local function SetArt(row)
	RowArt(row.Background, row.SelectedTexture, row.HighlightTexture)
	Skin.SquareIcon(row.IconFrame, row.IconFrame.Icon)
	Face(row.Name)
	Face(row.Label)
end

local function SkinSet(row)
	Once(row, SetArt)
end

local function SpellArt(button)
	FadeKeys(button, SPELL_ART)
	Skin.CropIcon(button.iconTextureUncollected)
	Skin.SquareIcon(button, button.iconTexture)
	Face(button.name)
end

local function SkinSpell(button)
	Once(button, SpellArt)
end

local function SkinToy(button)
	SkinSpell(button)
	RecolorName(button.name)
	RefreshPaging(ToyBox)
end

local function SkinHeirloom(journal, button)
	SkinSpell(button)
	RecolorName(button.name)
	RefreshPaging(journal)
end

local function HeirloomHeading(heading)
	FadeRegions(heading)
	Skin.TipFont(heading.text, 'title', 1.2)
end

local function SkinHeirloomHeadings(journal)
	for _, heading in ipairs(journal.heirloomHeaderFrames) do Once(heading, HeirloomHeading) end
end

local function EachToy(Act)
	for index = 1, TOY_COUNT do Act(ToyBox.iconsFrame['spellButton' .. index]) end
end

local function SkinMounts(journal)
	local display = journal.MountDisplay
	FadeKeys(journal, { 'LeftInset', 'BottomLeftInset', 'RightInset', 'MountCount' })
	Count(journal.MountCount)
	EditBox(journal.searchBox)
	Dropdown(journal.FilterDropdown)
	ScrollBar(journal.ScrollBar)
	Button(journal.MountButton)
	FadeKeys(display, { 'YesMountsTex', 'NoMountsTex' })
	Shell(display)
	context.Title(display.NoMounts)
end

local function SkinPets(journal)
	FadeKeys(journal, { 'LeftInset', 'PetCardInset', 'RightInset', 'PetCount', 'loadoutBorder' })
	Count(journal.PetCount)
	EditBox(journal.searchBox)
	Dropdown(journal.FilterDropdown)
	ScrollBar(journal.ScrollBar)
	Button(journal.SummonButton)
	Button(journal.FindBattleButton)
end

local function SkinToys(toyBox)
	ProgressBar(toyBox.ProgressTracker)
	EditBox(toyBox.searchBox)
	Dropdown(toyBox.FilterDropdown)
	Panel(toyBox.iconsFrame)
	Paging(toyBox.PagingFrame)
	EachToy(SkinSpell)
end

local function SkinHeirlooms(journal)
	ProgressBar(journal.progressBar)
	EditBox(journal.SearchBox)
	Dropdown(journal.FilterDropdown)
	Dropdown(journal.ClassDropdown)
	Panel(journal.iconsFrame)
	Paging(journal.PagingFrame)
	SkinHeirloomHeadings(journal)
end

local function SkinWardrobe(wardrobe)
	local items, sets = wardrobe.ItemsCollectionFrame, wardrobe.SetsCollectionFrame
	context.Tab(wardrobe.ItemsTab)
	context.Tab(wardrobe.SetsTab)
	EditBox(wardrobe.SearchBox)
	ProgressBar(wardrobe.progressBar)
	Dropdown(wardrobe.FilterButton)
	Dropdown(wardrobe.ClassDropdown)

	Panel(items)
	Paging(items.PagingFrame)
	Dropdown(items.WeaponDropdown)

	Fade(sets.LeftInset.NineSlice)
	FadeRegions(sets.LeftInset)
	Panel(sets.RightInset)
	ScrollBar(sets.ListContainer.ScrollBar)
	Dropdown(sets.DetailsFrame.VariantSetsDropdown)
end

local function SkinCampsites(journal)
	Panel(journal.IconsFrame)
	context.CheckBox(journal.IconsFrame.Icons.Controls.ShowOwned.Checkbox)
end

local function RefreshWardrobeTabs()
	local wardrobe = WardrobeCollectionFrame
	for _, tab in ipairs({ wardrobe.ItemsTab, wardrobe.SetsTab }) do
		Skin.TipTabSelected(tab, tab:GetID() == wardrobe.selectedTab)
	end
end

context.Window('CollectionsJournal', {
	skin = function(frame)
		context.Chrome(frame)
		Skin.RegisterTabStrip(frame.TabContainer, frame.TabContainer.Tabs, context, frame)
		SkinMounts(MountJournal)
		SkinPets(PetJournal)
		SkinToys(ToyBox)
		SkinHeirlooms(HeirloomsJournal)
		SkinWardrobe(WardrobeCollectionFrame)
		SkinCampsites(WarbandSceneJournal)
	end,
	show = function(frame)
		Skin.RefreshTabStrip(frame.TabContainer)
		RefreshWardrobeTabs()
	end,
	install = function(journal)
		Hook('MountJournal_InitMountButton', SkinMount)
		Hook('PetJournal_InitPetButton', SkinPet)
		Hook('ToySpellButton_UpdateButton', SkinToy)
		Hook(HeirloomsJournal, 'UpdateButton', SkinHeirloom)
		Hook(HeirloomsJournal, 'LayoutCurrentPage', SkinHeirloomHeadings)
		Hook(WardrobeCollectionFrame.ItemsCollectionFrame, 'UpdateItems', RefreshPaging)
		Hook(WardrobeSetsScrollFrameButtonMixin, 'Init', SkinSet)
		Hook('PanelTemplates_UpdateTabs', function(frame)
			if frame == WardrobeCollectionFrame and journal:IsShown() then RefreshWardrobeTabs() end
		end)

		local RecolorToy = context.Guard(function(button) RecolorName(button.name) end)
		EachToy(function(button) button:HookScript('OnEvent', RecolorToy) end)
	end,
})
