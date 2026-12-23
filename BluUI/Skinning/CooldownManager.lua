local _, BUI = ...

local ipairs = ipairs

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning

local context = Skin.Define('cooldownmanager', {
	name = 'Cooldown Manager',
	description = 'The Cooldown Manager settings window: the metal frame stripped off, dark category headers, framed icons, and the search box, settings cog, layout dropdown, buttons and side tabs in the library style.',
	icon = 'Interface/Icons/INV_Misc_PocketWatch_01',
})
local Hook, Once = context.Hook, context.Once

local function SkinItem(item)
	Skin.SquareIcon(item, item.Icon)
end

local function SkinHeader(header)
	context.FadeRegions(header)
	context.Shell(header)
	context.Face(header.Name)
end

local function SkinCategory(category)
	Once(category.Header, SkinHeader)
	for item in category.itemPool:EnumerateActive() do Once(item, SkinItem) end
end

local function SkinCategories(frame)
	for category in frame.categoryPool:EnumerateActive() do SkinCategory(category) end
end

local function SkinFilter(filter)
	SkinCategory(filter.shownSection)
	SkinCategory(filter.hiddenSection)
end

local function SkinCog(dropdown)
	context.FadeRegions(dropdown)
	if dropdown._buiGear then return end

	local glyph = context.Own(dropdown:CreateTexture(nil, 'ARTWORK'))
	BUILib.Widget.SetGlyph(glyph, BUILib.GetLibMedia('cog'))
	glyph:SetSize(14, 14)
	glyph:SetPoint('CENTER')
	BUI.Painter.Tint(glyph, 'skinLabel')
	dropdown._buiGear = glyph
	dropdown:HookScript('OnEnter', function() glyph:SetVertexColor(unpack(Skin.HoverColor())) end)
	dropdown:HookScript('OnLeave', function() BUI.Painter.Tint(glyph, 'skinLabel') end)
end

context.Window('CooldownViewerSettings', {
	skin = function(frame)
		Skin.TipFaceTree(frame, 3)
		context.Chrome(frame)
		context.EditBox(frame.SearchBox)
		SkinCog(frame.SettingsDropdown)
		context.Dropdown(frame.LayoutDropdown)
		context.Button(frame.UndoButton)
		context.ScrollBar(frame.CooldownScroll.ScrollBar)
		context.ScrollBar(frame.GroupBuffFilter.Scroll.ScrollBar)
		for _, tab in ipairs(frame.TabButtons) do
			-- the little "new" sign on the tab
			context.Keep(tab.NewOptionsFrame)
			context.CheckedSideTab(tab, { width = tab:GetWidth(), height = tab:GetHeight() })
		end
	end,
	show = function(frame)
		SkinCategories(frame)
		SkinFilter(frame.GroupBuffFilter)
		for _, tab in ipairs(frame.TabButtons) do Skin.SetSideTabSelected(tab, frame.displayMode == tab.displayMode) end
	end,
	install = function(frame)
		Hook(frame, 'RefreshLayout', SkinCategories)
		Hook(frame, 'RefreshVisibleCategories', SkinCategories)
		Hook(frame.GroupBuffFilter, 'Refresh', SkinFilter)
	end,
})
