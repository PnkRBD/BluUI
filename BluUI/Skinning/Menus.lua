local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning
local PALETTE = Skin.PALETTE

local WHITE = 'Interface/Buttons/WHITE8X8'
local SUBMENU_ARROW = 130940
local CHECK = BUILib.GetLibMedia('check')
local CIRCLE = BUILib.GetLibMedia('circle_mask')
local TEXT_GAP = 7

local context = Skin.Define('menus', {
	name = 'Context Menus',
	description = 'Dark theme for right-click and dropdown menus.',
	icon = 'Interface/Icons/INV_Misc_Note_01',
})
local Enabled, Hook = context.Enabled, context.Hook

local function PaintMark(texture, color, size, sublevel)
	texture:SetVertexColor(color[1], color[2], color[3], 1)
	texture:SetSize(size, size)
	texture:SetDrawLayer('ARTWORK', sublevel)
	texture:ClearAllPoints()
end

local function PaintSelection(row, isRadio)
	local box, mark = row.leftTexture1, row.leftTexture2
	if isRadio then
		BUILib.Widget.SetGlyph(box, CIRCLE)
	else
		box:SetTexture(WHITE)
	end
	PaintMark(box, PALETTE.edge, 14, 0)
	box:SetPoint('LEFT')
	row.fontString:SetPoint('LEFT', box, 'RIGHT', TEXT_GAP, 0)
	if not mark then return end

	BUILib.Widget.SetGlyph(mark, isRadio and CIRCLE or CHECK)
	PaintMark(mark, Skin.SELECTED_COLOR, isRadio and 6 or 12, 2)
	mark:SetPoint('CENTER', box, 'CENTER')
end

local function OnDivider(row)
	local line = row:GetRegions()
	line:SetColorTexture(PALETTE.edge[1], PALETTE.edge[2], PALETTE.edge[3], 1)
	line:SetHeight(PixelUtil.GetNearestPixelSize(1, line:GetEffectiveScale(), 1))
end

local function OnAttachTexture(compositor)
	for _, piece in pairs(compositor.attachments) do
		if piece:IsObjectType('Texture') and piece:GetTexture() == SUBMENU_ARROW then piece:SetVertexColor(1, 1, 1) end
	end
end

-- the talent loadout menu hides our radio and writes its own check into a text
local function RestoreRadio(row)
	if not Enabled() then return end
	local box, fontString = row.leftTexture1, row.fontString
	box:Show()
	if row.leftTexture2 then row.leftTexture2:Show() end
	fontString:SetPoint('LEFT', box, 'RIGHT', TEXT_GAP, 0)
	fontString:SetTextColor(HIGHLIGHT_FONT_COLOR:GetRGBA())
	for _, region in ipairs({ row:GetRegions() }) do
		if region ~= fontString and region:IsObjectType('FontString') and (region:GetText() or ''):find('UI-CheckBox-Check', 1, true) then region:Hide() end
	end
end

local function OnLoadoutMenu(_, menuDescription)
	for _, description in menuDescription:EnumerateElementDescriptions() do
		if description:IsRadio() then description:AddInitializer(RestoreRadio) end
	end
end

local function PaintMenu(menu)
	if not Enabled() or menu:IsForbidden() then return end
	for _, region in ipairs({ menu:GetRegions() }) do
		if region:IsObjectType('Texture') then
			region:SetColorTexture(unpack(PALETTE.menu))
			region:SetAlpha(1)
			region:ClearAllPoints()
			region:SetAllPoints(menu)
		end
	end
end

local repaints = setmetatable({}, { __mode = 'k' })
local isRepaintQueued = false

local function RepaintMenus()
	isRepaintQueued = false
	for menu in pairs(repaints) do PaintMenu(menu) end
	wipe(repaints)
end

-- once now and once more on the next frame
local function SkinMenu(menu)
	if not Enabled() or menu:IsForbidden() then return end
	PaintMenu(menu)
	repaints[menu] = true
	if isRepaintQueued then return end
	isRepaintQueued = true
	C_Timer.After(0, RepaintMenus)
end

local watchedMenus = setmetatable({}, { __mode = 'k' })

local function OnMenuOpen(manager, _, menuDescription)
	local menu = manager:GetOpenMenu()
	if menu then SkinMenu(menu) end
	if watchedMenus[menuDescription] then return end
	watchedMenus[menuDescription] = true
	menuDescription:AddMenuAcquiredCallback(SkinMenu)
end

BUI.Events:OnLogin('Skinning.Menus', function()
	local manager = Menu.GetManager()
	Hook(manager, 'OpenMenu', OnMenuOpen)
	Hook(manager, 'OpenContextMenu', OnMenuOpen)
	Hook(MenuVariants, 'CreateCheckbox', function(_, row) PaintSelection(row, false) end)
	Hook(MenuVariants, 'CreateRadio', function(_, row) PaintSelection(row, true) end)
	Hook(MenuVariants, 'CreateDivider', OnDivider)
	Hook(CompositorMixin, 'AttachTexture', OnAttachTexture)
	Menu.ModifyMenu('MENU_CLASS_TALENT_PROFILE', OnLoadoutMenu)
end)

context.OnDisable(function() wipe(repaints) end)
