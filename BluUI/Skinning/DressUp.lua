local _, BUI = ...

local Skin = BUI.Skinning

local context = Skin.Define('dressup', {
	name = 'Dressing Room',
	description = 'The dressing room and its outfit panels: dark shell, library buttons and dropdown, flat set list and glyph maximize buttons.',
	icon = 'Interface/Icons/INV_Chest_Cloth_17',
})
local FadeRegions, Shell, Button = context.FadeRegions, context.Shell, context.Button

local function SkinSet(row)
	if not context.Enabled() then return end
	context.Fade(row.BackgroundTexture)
	if row._buiRow then return end

	row._buiRow = true
	row.SelectedTexture:SetBlendMode('BLEND')
	Skin.SelectedTexture(row.SelectedTexture, 0.12)
	row.HighlightTexture:SetBlendMode('BLEND')
	Skin.FlatTexture(row.HighlightTexture, 1, 1, 1, 0.06)
	Skin.CropIcon(row.Icon)
	Skin.TipFace(row.ItemName, 'title')
	Skin.TipFace(row.ItemSlot, 'body')
end

local function SidePanel(panel)
	FadeRegions(panel)
	Shell(panel, 6)
end

context.Window('DressUpFrame', {
	skin = function(frame)
		local sets = frame.SetSelectionPanel
		context.Chrome(frame)
		context.Dropdown(frame.CustomSetDropdown)
		Button(frame.CustomSetDropdown.SaveButton)
		Button(frame.LinkButton)
		Button(frame.ResetButton)
		Button(DressUpFrameCancelButton)

		SidePanel(frame.CustomSetDetailsPanel)
		SidePanel(sets)
		Skin.TipFont(sets.SetName, 'title', 1.2)
		context.ScrollBar(sets.ScrollBar)
		Skin.SweepScrollBox(sets.ScrollBox, SkinSet)
	end,
	install = function()
		context.Hook(DressUpCustomSetDetailsSlotMixin, 'SetUp', function(slot) context.Face(slot.Name) end)
	end,
})

-- the small one that sticks to the side of other windows
context.Window('SideDressUpFrame', {
	skin = function(frame)
		FadeRegions(frame)
		Shell(frame)
		Button(frame.ResetButton)
		context.Close(SideDressUpFrameCloseButton)
	end,
})
