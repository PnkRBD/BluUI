local _, BUI = ...

local ipairs, pairs = ipairs, pairs

local Skin = BUI.Skinning
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local IsSecret = BUI.Tools.IsSecretValue
local sharedMedia = LibStub('LibSharedMedia-3.0')

local SKIN_ID = 'tooltips'
local LIBRARY_FONT_OPTION = 'LIBRARY'
local FLAT_TEXTURE_OPTION = 'FLAT'
local FLAT_TEXTURE = 'Interface\\Buttons\\WHITE8x8'
local CURSOR_OFFSET = 16
local TOOLTIP_NAMES = {
	'GameTooltip', 'ShoppingTooltip1', 'ShoppingTooltip2', 'ItemRefTooltip', 'ItemRefShoppingTooltip1', 'ItemRefShoppingTooltip2',
	'EmbeddedItemTooltip', 'FriendsTooltip', 'QuickKeybindTooltip', 'GameSmallHeaderTooltip', 'SettingsTooltip', 'LibDBIconTooltip',
}
local FONT_SIZE_DELTA = { GameTooltipHeaderText = 1, GameTooltipText = 0, GameTooltipTextSmall = -1 }
local BLIZZARD_BAR = { height = 8, inset = 2, drop = -1, texture = 'Interface\\TargetingFrame\\UI-TargetingFrame-BarFill' }
local PAGE_SECTIONS = {
	{ id = 'text', label = 'Text', icon = 'text' },
	{ id = 'panel', label = 'Panel', icon = 'palette' },
	{ id = 'health', label = 'Health bar', icon = 'power' },
	{ id = 'lines', label = 'Extra lines', icon = 'plus' },
	{ id = 'position', label = 'Position', icon = 'location' },
}
local ID_LABELS = {
	[Enum.TooltipDataType.Item] = 'Item ID',
	[Enum.TooltipDataType.Toy] = 'Item ID',
	[Enum.TooltipDataType.Spell] = 'Spell ID',
	[Enum.TooltipDataType.Macro] = 'Spell ID',
	[Enum.TooltipDataType.UnitAura] = 'Spell ID',
	[Enum.TooltipDataType.Mount] = 'Mount ID',
	[Enum.TooltipDataType.Unit] = 'NPC ID',
	[Enum.TooltipDataType.Currency] = 'Currency ID',
	[Enum.TooltipDataType.Achievement] = 'Achievement ID',
	[Enum.TooltipDataType.Quest] = 'Quest ID',
	[Enum.TooltipDataType.BattlePet] = 'Pet ID',
}

local context = Skin.Define(SKIN_ID, {
	name = 'Tooltips',
	description = 'Game tooltips for items, spells, units and links: dark shell, thin border, window font, flat health bar.',
	icon = 'Interface/Icons/INV_Misc_Note_01',
	page = SKIN_ID,
})
context.info.rail = { groups = { { title = 'Tooltips', items = PAGE_SECTIONS } } }
local Guard = context.Guard

local function WeakKeys()
	return setmetatable({}, { __mode = 'k' })
end

local Tooltip = { shells = WeakKeys(), dressed = WeakKeys(), hooked = WeakKeys(), faded = WeakKeys(), tints = WeakKeys(), fonts = {} }
local Follow = { driver = CreateFrame('Frame') }

local function Settings()
	return BUI.GetDB().skinning.tooltipSettings
end

function Tooltip.FillColor()
	local settings = Settings()
	local color = settings.backgroundColor or Skin.PALETTE.panel
	return color[1], color[2], color[3], settings.opacity / 100
end

function Tooltip.EdgeColor(frame)
	local settings = Settings()
	local tint = Tooltip.tints[frame]
	if tint and tint.on then return tint[1], tint[2], tint[3], 1 end
	if not settings.border then return 0, 0, 0, 0 end
	local color = settings.borderColor or Skin.PALETTE.edge
	return color[1], color[2], color[3], color[4] or 1
end

function Tooltip.NewShell(frame, edgeLayer)
	local shell = { edges = {} }
	shell.fill = frame:CreateTexture(nil, 'BACKGROUND', nil, -8)
	shell.fill:SetAllPoints()
	for index = 1, 4 do shell.edges[index] = frame:CreateTexture(nil, edgeLayer) end
	local top, bottom, left, right = shell.edges[1], shell.edges[2], shell.edges[3], shell.edges[4]
	top:SetPoint('TOPLEFT')
	top:SetPoint('TOPRIGHT')
	bottom:SetPoint('BOTTOMLEFT')
	bottom:SetPoint('BOTTOMRIGHT')
	left:SetPoint('TOPLEFT')
	left:SetPoint('BOTTOMLEFT')
	right:SetPoint('TOPRIGHT')
	right:SetPoint('BOTTOMRIGHT')
	Tooltip.shells[frame] = shell
	return shell
end

function Tooltip.PaintEdges(frame)
	local shell = Tooltip.shells[frame]
	if not shell then return end
	local red, green, blue, alpha = Tooltip.EdgeColor(frame)
	for _, line in ipairs(shell.edges) do line:SetColorTexture(red, green, blue, alpha) end
end

function Tooltip.PaintShell(frame, shell)
	local pixel = Pixel.PixelSizeFor(frame, 1)
	shell.fill:SetColorTexture(Tooltip.FillColor())
	for index, line in ipairs(shell.edges) do
		if index <= 2 then line:SetHeight(pixel) else line:SetWidth(pixel) end
	end
	Tooltip.PaintEdges(frame)
end

function Tooltip.ShowShell(frame, edgeLayer)
	local shell = Tooltip.shells[frame] or Tooltip.NewShell(frame, edgeLayer or 'BORDER')
	Tooltip.PaintShell(frame, shell)
	shell.fill:Show()
	for _, line in ipairs(shell.edges) do line:Show() end
end

function Tooltip.HideShell(frame)
	local shell = Tooltip.shells[frame]
	if not shell then return end
	shell.fill:Hide()
	for _, line in ipairs(shell.edges) do line:Hide() end
end

function Tooltip.SetTint(tooltip, red, green, blue)
	local tint = Tooltip.tints[tooltip]
	if not tint then
		if not red then return end
		tint = {}
		Tooltip.tints[tooltip] = tint
	end
	local on = red ~= nil
	if tint.on == on and tint[1] == red and tint[2] == green and tint[3] == blue then return end
	tint.on = on
	tint[1], tint[2], tint[3] = red, green, blue
	Tooltip.PaintEdges(tooltip)
end

function Tooltip.QualityColor(data)
	local item = data.hyperlink or data.id
	if IsSecret(item) or not item then return nil end
	local quality = C_Item.GetItemQualityByID(item)
	if IsSecret(quality) or not quality then return nil end
	local color = quality > 1 and ITEM_QUALITY_COLORS[quality]
	if not color then return nil end
	return color.r, color.g, color.b
end

function Tooltip.ClassColor(data)
	local guid = data.guid
	if IsSecret(guid) or not guid then return nil end
	local _, classFile = GetPlayerInfoByGUID(guid)
	if IsSecret(classFile) or not classFile then return nil end
	local color = C_ClassColor.GetClassColor(classFile)
	if not color then return nil end
	return color.r, color.g, color.b
end

function Tooltip.ContentColor(data)
	local settings = Settings()
	local kind = data.type
	if IsSecret(kind) or not kind then return nil end
	if kind == Enum.TooltipDataType.Item and settings.qualityBorder then return Tooltip.QualityColor(data) end
	if kind == Enum.TooltipDataType.Unit and settings.classBorder then return Tooltip.ClassColor(data) end
	return nil
end

function Tooltip.NpcID(data)
	local guid = data.guid
	if IsSecret(guid) or not guid then return nil end
	local kind, _, _, _, _, npcID = strsplit('-', guid)
	if kind ~= 'Creature' and kind ~= 'Vehicle' then return nil end
	return tonumber(npcID)
end

function Tooltip.MacroSpellID(data)
	local lines = data.lines
	if not lines or issecrettable(lines) then return nil end
	local first = lines[1]
	if not first or issecrettable(first) then return nil end
	return first.tooltipID
end

function Tooltip.IDLine(data)
	local kind = data.type
	if IsSecret(kind) or not kind then return nil end
	local label = ID_LABELS[kind]
	if not label then return nil end
	local id
	if kind == Enum.TooltipDataType.Unit then
		id = Tooltip.NpcID(data)
	elseif kind == Enum.TooltipDataType.Macro then
		id = Tooltip.MacroSpellID(data)
	else
		id = data.id
	end
	if IsSecret(id) or not id or type(id) ~= 'number' or id <= 0 then return nil end
	return label, id
end

function Tooltip.AddID(tooltip, data)
	if not Settings().showIDs then return end
	local label, id = Tooltip.IDLine(data)
	if not label then return end
	local labelRed, labelGreen, labelBlue = Painter.Color('skinLabel')
	local valueRed, valueGreen, valueBlue = Painter.Color('skinText')
	tooltip:AddDoubleLine(label, tostring(id), labelRed, labelGreen, labelBlue, valueRed, valueGreen, valueBlue)
end

function Tooltip.OnData(tooltip, data)
	if tooltip:IsForbidden() or not Tooltip.dressed[tooltip] then return end
	if not data or issecrettable(data) then return end
	Tooltip.SetTint(tooltip, Tooltip.ContentColor(data))
	Tooltip.AddID(tooltip, data)
end

function Follow.Step()
	local tooltip = Follow.tooltip
	if tooltip:IsForbidden() or tooltip:IsAnchoringRestricted() then return end
	local cursorX, cursorY = GetCursorPosition()
	if cursorX == Follow.cursorX and cursorY == Follow.cursorY then return end
	Follow.cursorX, Follow.cursorY = cursorX, cursorY
	local scale = tooltip:GetEffectiveScale()
	tooltip:ClearAllPoints()
	tooltip:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', cursorX / scale + CURSOR_OFFSET, cursorY / scale + CURSOR_OFFSET)
end

function Follow.Start(tooltip)
	Follow.tooltip = tooltip
	Follow.cursorX, Follow.cursorY = nil, nil
	Follow.driver:SetScript('OnUpdate', Follow.Step)
	Follow.Step()
end

function Follow.Stop()
	Follow.tooltip = nil
	Follow.driver:SetScript('OnUpdate', nil)
end

function Tooltip.OnDefaultAnchor(tooltip)
	if not Settings().atCursor or tooltip ~= _G.GameTooltip or tooltip:IsForbidden() then return end
	Follow.Start(tooltip)
end

function Tooltip.OnOwner(tooltip)
	if Follow.tooltip == tooltip then Follow.Stop() end
end

function Tooltip.OnHide(tooltip)
	if Follow.tooltip == tooltip then Follow.Stop() end
	Tooltip.SetTint(tooltip, nil)
end
Tooltip.OnHideGuarded = Guard(Tooltip.OnHide)

function Tooltip.DressHeader(header)
	if not header then return end
	for _, region in ipairs({ header:GetRegions() }) do
		if region:IsObjectType('Texture') then
			Tooltip.faded[region] = true
			region:SetAlpha(0)
		end
	end
	Tooltip.ShowShell(header)
end

function Tooltip.Dress(tooltip)
	local nineSlice = tooltip.NineSlice
	if nineSlice then nineSlice:SetAlpha(0) end
	if Tooltip.dressed[tooltip] then return end
	Tooltip.dressed[tooltip] = true
	Tooltip.ShowShell(tooltip)
	Tooltip.DressHeader(tooltip.CompareHeader)
	if Tooltip.hooked[tooltip] then return end
	Tooltip.hooked[tooltip] = true
	tooltip:HookScript('OnHide', Tooltip.OnHideGuarded)
end

function Tooltip.Undress(tooltip)
	local nineSlice = tooltip.NineSlice
	if nineSlice then nineSlice:SetAlpha(1) end
	Tooltip.HideShell(tooltip)
	if tooltip.CompareHeader then Tooltip.HideShell(tooltip.CompareHeader) end
end

function Tooltip.OnStyle(tooltip, _, embedded)
	if tooltip:IsForbidden() or embedded or tooltip.IsEmbedded then return end
	Tooltip.Dress(tooltip)
end

function Tooltip.BarTexture()
	local name = Settings().healthTexture
	if name == FLAT_TEXTURE_OPTION then return FLAT_TEXTURE end
	return sharedMedia:Fetch('statusbar', name, true) or FLAT_TEXTURE
end

function Tooltip.DressBar()
	local settings = Settings()
	local tooltip, bar = _G.GameTooltip, _G.GameTooltipStatusBar
	local pixel = Pixel.PixelSizeFor(tooltip, 1)
	bar:SetStatusBarTexture(Tooltip.BarTexture())
	bar:SetHeight(Pixel.Scale(settings.healthHeight))
	bar:SetAlpha(settings.healthBar and 1 or 0)
	bar:ClearAllPoints()
	bar:SetPoint('TOPLEFT', tooltip, 'BOTTOMLEFT', 0, pixel)
	bar:SetPoint('TOPRIGHT', tooltip, 'BOTTOMRIGHT', 0, pixel)
	Tooltip.ShowShell(bar, 'OVERLAY')
end

function Tooltip.RestoreBar()
	local tooltip, bar = _G.GameTooltip, _G.GameTooltipStatusBar
	bar:SetStatusBarTexture(BLIZZARD_BAR.texture)
	bar:SetHeight(BLIZZARD_BAR.height)
	bar:SetAlpha(1)
	bar:ClearAllPoints()
	bar:SetPoint('TOPLEFT', tooltip, 'BOTTOMLEFT', BLIZZARD_BAR.inset, BLIZZARD_BAR.drop)
	bar:SetPoint('TOPRIGHT', tooltip, 'BOTTOMRIGHT', -BLIZZARD_BAR.inset, BLIZZARD_BAR.drop)
	Tooltip.HideShell(bar)
end

function Tooltip.FontPath()
	local name = Settings().font
	if name == BUI.C.GLOBAL_OPTION then return BUI.GetGlobalFont() or BUI.WindowFont() end
	if name == LIBRARY_FONT_OPTION then return BUI.WindowFont() end
	return sharedMedia:Fetch('font', name, true) or BUI.WindowFont()
end

function Tooltip.DressFonts()
	local settings = Settings()
	local path = Tooltip.FontPath()
	local flags = settings.fontOutline and 'OUTLINE' or ''
	for name, delta in pairs(FONT_SIZE_DELTA) do
		local font = _G[name]
		if not Tooltip.fonts[name] then
			local file, size, oldFlags = font:GetFont()
			Tooltip.fonts[name] = { file = file, size = size, flags = oldFlags, shadow = { font:GetShadowColor() } }
		end
		font:SetFont(path, settings.fontSize + delta, flags)
		font:SetShadowColor(0, 0, 0, 0)
	end
end

function Tooltip.RestoreFonts()
	for name, saved in pairs(Tooltip.fonts) do
		local font = _G[name]
		local shadow = saved.shadow
		font:SetFont(saved.file, saved.size, saved.flags)
		font:SetShadowColor(shadow[1], shadow[2], shadow[3], shadow[4])
	end
end

function Tooltip.Enable()
	for _, name in ipairs(TOOLTIP_NAMES) do
		local tooltip = _G[name]
		if tooltip and not tooltip:IsForbidden() then Tooltip.Dress(tooltip) end
	end
	Tooltip.DressBar()
	Tooltip.DressFonts()
end

function Tooltip.Disable()
	Follow.Stop()
	for tooltip in pairs(Tooltip.dressed) do Tooltip.Undress(tooltip) end
	for region in pairs(Tooltip.faded) do region:SetAlpha(1) end
	wipe(Tooltip.dressed)
	wipe(Tooltip.faded)
	wipe(Tooltip.tints)
	Tooltip.RestoreBar()
	Tooltip.RestoreFonts()
end

function Tooltip.Repaint()
	if not context.Enabled() then return end
	for frame, shell in pairs(Tooltip.shells) do Tooltip.PaintShell(frame, shell) end
	Tooltip.DressBar()
	Tooltip.DressFonts()
end

function Tooltip.OnToggle(enabled)
	if enabled then Tooltip.Enable() end
end

context.Hook('SharedTooltip_SetBackdropStyle', Tooltip.OnStyle)
context.Hook('GameTooltip_SetDefaultAnchor', Tooltip.OnDefaultAnchor)
context.Hook(_G.GameTooltip, 'SetOwner', Tooltip.OnOwner)
context.OnDisable(Tooltip.Disable)
Skin.OnToggle(SKIN_ID, Tooltip.OnToggle)
TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes, Guard(Tooltip.OnData))
Painter.OnRepaint('Tooltips', Tooltip.Repaint)
Pixel.OnScaleChange('Tooltips', Tooltip.Repaint)

function context.info.buildBoards(ui, parent, width, item)
	local settings = Settings()
	local factory = BUI.FactoryOf(settings)

	local function Store(key)
		return function(value) settings[key] = value end
	end
	local function Read(key)
		return function() return settings[key] end
	end
	local function Shipped(key)
		if factory then return function() return factory[key] end end
	end
	local function BackgroundColor()
		local red, green, blue = Tooltip.FillColor()
		return red, green, blue, 1
	end
	local function BorderColor()
		local color = settings.borderColor or Skin.PALETTE.edge
		return color[1], color[2], color[3], color[4] or 1
	end
	local function ShippedBackground()
		local color = Skin.PALETTE.panel
		return color[1], color[2], color[3], 1
	end
	local function ShippedBorder()
		local color = Skin.PALETTE.edge
		return color[1], color[2], color[3], color[4] or 1
	end

	local function NewBoard(title, description)
		return BUI.ResetLinkBoard(ui, ui.Board(parent, width, { stacked = true, compact = true, title = title, description = description }), 'Reset all')
	end

	local build = {}

	function build.text()
		local fontItems = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		table.insert(fontItems, 1, { value = LIBRARY_FONT_OPTION, text = 'Window font' })
		local text = NewBoard('Text', 'The font on every tooltip line.')
		text:AddTools('Font', 'Typeface, size and outline', {
			{ entries = fontItems, get = Read('font'), set = Store('font'), default = Shipped('font') },
			{ icon = 'text', tooltip = 'Size and outline', title = 'Font', options = {
				{ label = 'Size', min = 9, max = 18, step = 1, get = Read('fontSize'), set = Store('fontSize'), default = Shipped('fontSize') },
				{ label = 'Outlined text', get = Read('fontOutline'), set = Store('fontOutline'), default = Shipped('fontOutline') },
			} },
		}, Guard(Tooltip.DressFonts))
		return { text }
	end

	function build.panel()
		local panel = NewBoard('Panel', 'The dark box behind the text and the line around it.')
		panel:AddTools('Background', 'Color and opacity', {
			{ kind = 'swatch', tooltip = 'Background color', get = BackgroundColor, set = function(red, green, blue)
				settings.backgroundColor = { red, green, blue }
			end, default = ShippedBackground },
			{ tooltip = 'Opacity', title = 'Background', options = {
				{ label = 'Opacity', min = 0, max = 100, step = 1, get = Read('opacity'), set = Store('opacity'), default = Shipped('opacity') },
			} },
		}, Guard(Tooltip.Repaint))
		panel:AddTools('Border', 'Border color, the switch shows the border', {
			{ kind = 'swatch', tooltip = 'Border color', opacity = true, get = BorderColor, set = function(red, green, blue, alpha)
				settings.borderColor = { red, green, blue, alpha }
			end, default = ShippedBorder },
			{ get = Read('border'), set = Store('border'), default = Shipped('border') },
		}, Guard(Tooltip.Repaint))
		panel:AddSwitch('Item quality border', Read('qualityBorder'), Store('qualityBorder'), "Item tooltips get a border in the item's quality color")
		panel:AddSwitch('Class color border', Read('classBorder'), Store('classBorder'), "Player tooltips get a border in the player's class color")
		return { panel }
	end

	function build.health()
		local textureItems = BUI.BuildTextureDropdownItems()
		table.insert(textureItems, 1, { value = FLAT_TEXTURE_OPTION, text = 'Flat' })
		local health = NewBoard('Health bar', 'The bar under unit tooltips.')
		health:AddTools('Bar', 'Texture and height, the switch shows the bar', {
			{ entries = textureItems, get = Read('healthTexture'), set = Store('healthTexture'), default = Shipped('healthTexture') },
			{ tooltip = 'Height', title = 'Health bar', options = {
				{ label = 'Height', min = 2, max = 16, step = 1, get = Read('healthHeight'), set = Store('healthHeight'), default = Shipped('healthHeight') },
			} },
			{ get = Read('healthBar'), set = Store('healthBar'), default = Shipped('healthBar') },
		}, Guard(Tooltip.DressBar))
		return { health }
	end

	function build.lines()
		local lines = NewBoard('Extra lines', 'Lines added at the bottom of a tooltip.')
		lines:AddSwitch('IDs', Read('showIDs'), Store('showIDs'), 'The item, spell, NPC, quest, currency, mount or achievement ID')
		return { lines }
	end

	function build.position()
		local place = NewBoard('Position', 'Where a tooltip with no fixed spot shows up, such as a player or creature in the world.')
		place:AddSwitch('At the cursor', Read('atCursor'), Store('atCursor'), "Follows the cursor. Off keeps Blizzard's corner")
		return { place }
	end

	local section = item and item.id or PAGE_SECTIONS[1].id
	return build[section]()
end
