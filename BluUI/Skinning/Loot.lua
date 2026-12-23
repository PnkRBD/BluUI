local _, BUI = ...

local Skin = BUI.Skinning

local ROW_ART = { 'NameFrame', 'IconBorder', 'IconOverlay', 'IconOverlay2', 'IconQuestTexture' }

local context = Skin.Define('lootwindow', {
	name = 'Loot Window',
	description = 'The loot window you get from a corpse or a chest: dark shell, framed icons, library font.',
	icon = 'Interface/Icons/INV_Misc_Bag_10_Green',
})
local FadeArt, FadeKeys = context.FadeArt, context.FadeKeys

local function SkinItem(item)
	context.Keep(item.icon)
	FadeArt(item)
	FadeKeys(item, ROW_ART)
	Skin.SquareIcon(item, item.icon)
	Skin.RowHighlight(item)
end

local function SkinRow(row)
	-- some rows have no item at all
	if not row.Item or not context.Enabled() then return end
	FadeKeys(row, ROW_ART)
	context.Once(row.Item, SkinItem)
	Skin.TipFaceTree(row, 2)
end

context.Window('LootFrame', {
	skin = function(frame)
		FadeArt(frame)
		context.Shell(frame)
		context.Close(frame.ClosePanelButton)
		context.ScrollBar(frame.ScrollBar)
		context.Title(frame.TitleContainer.TitleText)
		Skin.SweepScrollBox(frame.ScrollBox, SkinRow)
	end,
})
