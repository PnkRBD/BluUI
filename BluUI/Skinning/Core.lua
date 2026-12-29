local _, BUI = ...

local IsSecret = BUI.Tools.IsSecretValue
local BUILib = BluUI.BUILibClient
local Painter = BUI.Painter

local Skin = {}
BUI.Skinning = Skin

local TIP = { paddingX = 10, paddingY = 8, titleBlock = 24, bodySize = 11, titleSize = 12 }
Skin.TIP_PADDING_X, Skin.TIP_PADDING_Y, Skin.TIP_TITLE_BLOCK = TIP.paddingX, TIP.paddingY, TIP.titleBlock
Skin.TIP_TAB_INSET = BUILib.Skin.TAB_INSET
Skin.CONTROL_GAP = 6
Skin.PANEL_ART = { 'NineSlice', 'Bg', 'Border', 'Inset', 'TopTileStreaks', 'ScrollFrameBorder' }

local SEGMENT = { pad = 2, gap = 2, textPad = 12 }
local SIDE_TAB = { width = 30, height = 40, gap = 4, edgeGap = 2, selectedAlpha = 0.1, dimAlpha = 0.55 }

-- everybody holds on to these tables, so a new theme fills them again and never swaps them
local PANEL, EDGE, CARD, MENU, POSITIVE = {}, {}, {}, {}, {}
local TITLE, BODY, LABEL = {}, {}, {}
local TAB_REST, TAB_HOVER, TAB_SELECTED = {}, {}, {}
local ACCENT = {}
local GLYPH_IDLE = { 0.75, 0.75, 0.8, 1 }

local ROLES = {
	[PANEL] = 'skinBackground', [EDGE] = 'skinBorder', [POSITIVE] = 'positive',
	[TITLE] = 'skinTitle', [BODY] = 'skinText', [LABEL] = 'skinLabel',
}
local PANEL_SHADES = { [TAB_REST] = 2 / 3, [TAB_HOVER] = 4 / 3, [TAB_SELECTED] = 5 / 3, [CARD] = 1.6 }
local TEXT_ROLES = { title = 'skinTitle', label = 'skinLabel' }

Skin.PALETTE = { panel = PANEL, edge = EDGE, card = CARD, menu = MENU, positive = POSITIVE }
Skin.SELECTED_COLOR, Skin.MUTED_COLOR, Skin.BODY_COLOR = TITLE, LABEL, BODY
Skin.GLYPH_IDLE = GLYPH_IDLE

local function LoadPalette(ReadColor)
	for color, role in pairs(ROLES) do color[1], color[2], color[3], color[4] = ReadColor(role) end

	local red, green, blue, alpha = unpack(PANEL)
	for color, shade in pairs(PANEL_SHADES) do
		color[1], color[2], color[3], color[4] = red * shade, green * shade, blue * shade, alpha
	end
	MENU[1], MENU[2], MENU[3], MENU[4] = red, green, blue, 1
end

-- no saved settings yet when this file loads
LoadPalette(function(role) return unpack(BUILib.Layout.DefaultColor(role, 'dark')) end)

local PANEL_STYLE = { fill = PANEL, edge = EDGE }
local CARD_STYLE = { fill = CARD, edge = EDGE }
local TAB_STYLE = BUILib.Skin.TabStyle({
	fill = PANEL, edge = EDGE, restFill = TAB_REST, hoverFill = TAB_HOVER, selectedFill = TAB_SELECTED,
	restText = LABEL, hoverText = TITLE, disabledText = LABEL, fontSize = TIP.titleSize,
})

local function RefreshPalette()
	LoadPalette(BUI.ThemeColor)
	BUILib.Skin.RefreshTabStyle(TAB_STYLE)
end

Painter.OnRepaint('Skin', function()
	RefreshPalette()
	BUILib.Skin.RepaintShells()
end)

local function HoverColor()
	ACCENT[1], ACCENT[2], ACCENT[3] = BUILib.Theme.GetAccent()
	ACCENT[4] = 1
	return ACCENT
end
Skin.HoverColor = HoverColor

local registry, order, toggles = {}, {}, {}
local isSorted = true

-- these never get the NEW mark
local BASELINE_SKINS = {}
for _, id in ipairs({
	'achievements', 'alerts', 'auctionhouse', 'bonusroll', 'calendar', 'chatpanels', 'collections', 'deathrecap', 'mirrortimers',
	'cooldownmanager', 'delves', 'dressup', 'friends', 'greatvault', 'groupfinder', 'grouploot', 'guild', 'inspect',
	'instanceabandon', 'itemsocketing', 'itemupgrade', 'journeys', 'loothistory', 'lootwindow', 'mail',
	'professions', 'questdialogs', 'queuepopups', 'readycheck', 'spellbook', 'splash', 'staticpopup', 'systempanels',
	'trade', 'transmog', 'travel', 'worldmap', 'characterFrame', 'chat', 'gameMenu', 'menus',
	'merchant', 'objectivetracker', 'trainer', 'petstable', 'playerchoice', 'pvpmatch',
	'currencytransfer', 'housing', 'tradingpost', 'catalogshop', 'landingpage', 'barbershop', 'iteminteraction',
	'clock', 'tabard', 'petition', 'help', 'talkinghead', 'guildregistrar', 'bnetToast', 'petBattle',
	'currencyManager', 'portalManager', 'reputationManager', 'questoverlay', 'guildinvite',
}) do BASELINE_SKINS[id] = true end

function Skin.OnToggle(id, callback)
	toggles[id] = toggles[id] or {}
	table.insert(toggles[id], callback)
end

function Skin.RegisterSkin(id, info)
	registry[id] = info
	table.insert(order, id)
	isSorted = false
end

local function SortName(id)
	return (registry[id].name or id):lower()
end

local function SortedOrder()
	if not isSorted then
		isSorted = true
		table.sort(order, function(first, second) return SortName(first) < SortName(second) end)
	end
	return order
end

function Skin.GetSkinRegistry()
	return registry, SortedOrder()
end

local function Saved()
	return BUI.GetDB().skinning
end

function Skin.IsSkinEnabled(id)
	return Saved()[id] ~= false
end

function Skin.IsSkinNew(id)
	local unseen = Saved().unseen
	return unseen ~= nil and unseen[id] == true
end

local function SeedSkin(saved, id, isFirstRun, hadKeys)
	saved.seen[id] = true
	if saved[id] ~= nil then return end

	local skin = registry[id]
	if skin.legacy and saved[skin.legacy] == false then
		saved[id] = false
	elseif isFirstRun and not skin.optIn and (not hadKeys or BASELINE_SKINS[id]) then
		saved[id] = true
	else
		saved[id] = false
		saved.unseen[id] = true
	end
end

function Skin.SeedSkinStates()
	local saved = Saved()
	local isFirstRun, hadKeys = saved.seen == nil, next(saved) ~= nil
	saved.seen = saved.seen or {}
	saved.unseen = saved.unseen or {}

	for id in pairs(saved.unseen) do
		if BASELINE_SKINS[id] then
			saved.unseen[id] = nil
			saved[id] = true
		end
	end

	for _, id in ipairs(SortedOrder()) do
		if not saved.seen[id] then SeedSkin(saved, id, isFirstRun, hadKeys) end
	end
end

local function RunToggles(id, enabled)
	for _, callback in ipairs(toggles[id] or {}) do callback(enabled) end
end

function Skin.SetSkinEnabled(id, enabled)
	local saved = Saved()
	saved[id] = enabled and true or false
	if saved.unseen then saved.unseen[id] = nil end
	RunToggles(id, saved[id])
end

-- the installer reloads after this, so nothing gets toggled
function Skin.WriteSkinsEnabled(enabledByID)
	local saved = Saved()
	for _, id in ipairs(SortedOrder()) do saved[id] = enabledByID[id] and true or false end
	if saved.unseen then wipe(saved.unseen) end
end

function Skin.RefreshAll()
	RefreshPalette()
	for _, id in ipairs(SortedOrder()) do RunToggles(id, Skin.IsSkinEnabled(id)) end
end

function Skin.ScaleOption(key, onChange)
	return {
		label = 'Scale', min = 1, max = 2.5, step = 0.1,
		get = function() return Saved()[key] end,
		set = function(value)
			Saved()[key] = value
			onChange()
		end,
	}
end

local function MuteMouse(frame, muted, lists)
	if frame.__buiKeepMouse then return end
	-- new rows show up with the mouse on, so a list goes away completely
	if frame.ScrollTarget then
		if frame:IsShown() then lists[frame] = true end
		frame:Hide()
		return
	end

	local clicks, motion, wheel = frame:IsMouseClickEnabled(), frame:IsMouseMotionEnabled(), frame:IsMouseWheelEnabled()
	if clicks or motion or wheel then
		muted[frame] = { clicks = clicks, motion = motion, wheel = wheel }
		frame:EnableMouse(false)
		frame:EnableMouseWheel(false)
	end
	for _, child in ipairs({ frame:GetChildren() }) do MuteMouse(child, muted, lists) end
end

-- hiding the merchant window sends the merchant away, so it stays open and see-through.
-- a second call catches buttons Blizzard made or switched on since
function Skin.SuppressBlizzardFrame(frame)
	if not frame then return end
	if not frame._buiSuppressActive then
		frame._buiSuppressActive = true
		frame._buiSavedAlpha = frame:GetAlpha()
		frame._buiSavedMouse = {}
		frame._buiHiddenLists = {}
	end
	frame:SetAlpha(0)
	MuteMouse(frame, frame._buiSavedMouse, frame._buiHiddenLists)
end

function Skin.RestoreBlizzardFrame(frame)
	if not frame or not frame._buiSuppressActive then return end
	frame._buiSuppressActive = false

	frame:SetAlpha(frame._buiSavedAlpha)
	for button, mouse in pairs(frame._buiSavedMouse) do
		button:SetMouseClickEnabled(mouse.clicks)
		button:SetMouseMotionEnabled(mouse.motion)
		button:EnableMouseWheel(mouse.wheel)
	end
	for list in pairs(frame._buiHiddenLists) do list:Show() end
	frame._buiSavedAlpha = nil
	frame._buiSavedMouse = nil
	frame._buiHiddenLists = nil
	BUI.MoveFrames.OnFrameRestored(frame)
end

local reservedWidths, blizzardWidths, widthHooked = {}, {}, {}

local function HoldReservedWidth(frame, width)
	local reserved = reservedWidths[frame]
	if not reserved or width == reserved then return end
	blizzardWidths[frame] = width
	frame:SetWidth(reserved)
end

function Skin.ReserveWidth(frame, width, space)
	if not reservedWidths[frame] then blizzardWidths[frame] = frame:GetWidth() end
	if not widthHooked[frame] then
		widthHooked[frame] = true
		hooksecurefunc(frame, 'SetWidth', HoldReservedWidth)
	end

	reservedWidths[frame] = width * space:GetEffectiveScale() / frame:GetEffectiveScale()
	frame:SetWidth(reservedWidths[frame])
end

function Skin.ReleaseWidth(frame)
	if not reservedWidths[frame] then return end
	reservedWidths[frame] = nil
	frame:SetWidth(blizzardWidths[frame])
	blizzardWidths[frame] = nil
end

local ANCHOR_POINTS = {
	TOPLEFT = true, TOP = true, TOPRIGHT = true,
	LEFT = true, CENTER = true, RIGHT = true,
	BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local function PinFrame(frame)
	if InCombatLockdown() and frame:IsProtected() then return end
	BUILib.Widget.PinToPixels(frame)
end

local function TopLeft(frame)
	local left, top = frame:GetLeft(), frame:GetTop()
	if IsSecret(left) or IsSecret(top) then return end
	return left, top
end

function Skin.SavePosition(frame, dbKey)
	PinFrame(frame)
	local left, top = TopLeft(frame)
	if not left then return end
	BUI.GetDB().framePositions[dbKey] = { point = 'TOPLEFT', relPoint = 'BOTTOMLEFT', x = left, y = top }
end

function Skin.RestorePosition(frame, dbKey)
	local positions = BUI.GetDB().framePositions
	local saved = positions[dbKey]
	if not saved then return false end
	if not ANCHOR_POINTS[saved.point] or type(saved.x) ~= 'number' or type(saved.y) ~= 'number' then
		positions[dbKey] = nil
		return false
	end

	frame:ClearAllPoints()
	frame:SetPoint(saved.point, UIParent, ANCHOR_POINTS[saved.relPoint] and saved.relPoint or saved.point, saved.x, saved.y)
	PinFrame(frame)
	return true
end

function Skin.PositionMode()
	return BUI.MoveFrames.GetConfig().positionMode
end

-- Blizzard loads some of these late, so they can come as a name
local function ResolvePanel(panel)
	if type(panel) == 'string' then return _G[panel] end
	return panel
end

local function ScaleRatio(frame)
	return frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local function PlaceWherePanelWas(frame, panel)
	local left, top = TopLeft(panel)
	if not left then return false end
	local panelRatio, frameRatio = ScaleRatio(panel), ScaleRatio(frame)
	frame:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', left * panelRatio / frameRatio, (top * panelRatio - UIParent:GetHeight()) / frameRatio)
	return true
end

function Skin.HomePosition(frame, dbKey, point, x, y, follow)
	if InCombatLockdown() and frame:IsProtected() then return end
	if Skin.PositionMode() == 'remember' and dbKey and Skin.RestorePosition(frame, dbKey) then return end

	local panel = ResolvePanel(follow)
	frame:ClearAllPoints()
	if panel and panel:IsShown() then
		frame:SetPoint('TOPLEFT', panel, 'TOPLEFT', 0, 0)
		return
	end
	if not (panel and PlaceWherePanelWas(frame, panel)) then
		point = point or 'CENTER'
		frame:SetPoint(point, UIParent, point, x or 0, y or 0)
	end
	PinFrame(frame)
end

function Skin.MakeDraggable(frame, dbKey, point, x, y, follow)
	if frame._buiDraggable then return end
	frame._buiDraggable = true
	frame:EnableMouse(true)
	BUI.Dragging.MakeDraggable(frame, {
		clamp = true,
		keepPlacement = true,
		skipClickThrough = true,
		moveOnPress = true,
		onPositionChanged = function()
			if Skin.PositionMode() == 'remember' then Skin.SavePosition(frame, dbKey) end
		end,
	})

	local function Home()
		Skin.HomePosition(frame, dbKey, point, x, y, follow)
	end
	local function HomeUnlessDragged()
		if Skin.PositionMode() ~= 'session' or not frame.dragMoved then Home() end
	end

	local hookedPanel
	local function WatchPanel()
		local panel = ResolvePanel(follow)
		if panel and panel ~= hookedPanel then
			hookedPanel = panel
			panel:HookScript('OnShow', function()
				if frame:IsShown() then HomeUnlessDragged() end
			end)
		end
		return panel and panel:IsShown()
	end

	frame:HookScript('OnShow', function()
		local panelShown = WatchPanel()
		HomeUnlessDragged()
		if not follow or panelShown then return end

		-- ours can open a frame before theirs does
		C_Timer.After(0, function()
			if WatchPanel() and frame:IsShown() then HomeUnlessDragged() end
		end)
	end)
	frame:HookScript('OnHide', function()
		if Skin.PositionMode() ~= 'reset' then return end
		Home()
		frame.dragMoved = false
	end)
	Home()
end

function Skin.QualityColor(itemID)
	local quality = itemID and C_Item.GetItemQualityByID(itemID)
	if not quality or quality <= 1 then return 0.9, 0.9, 0.9 end
	local color = ITEM_QUALITY_COLORS[quality]
	return color.r, color.g, color.b
end

local function Keep(region)
	if region then region.__buiSkin = true end
	return region
end

-- anything Blizzard drew, ours carry a mark
local function IsArt(region)
	return region:IsObjectType('Texture') and not region.__buiSkin
end

local function HideNamedArt(frame, keys)
	local name = frame:GetName()
	for _, key in ipairs(keys) do
		local texture = frame[key] or name and _G[name .. key]
		if texture then texture:SetAlpha(0) end
	end
end

local STATE_TEXTURES = { 'GetNormalTexture', 'GetPushedTexture', 'GetHighlightTexture', 'GetDisabledTexture' }

local function HideStateTextures(button)
	for _, getter in ipairs(STATE_TEXTURES) do
		local texture = button[getter](button)
		if texture then texture:SetAlpha(0) end
	end
end

local function FadeTree(frame, depth)
	if not frame or frame:IsForbidden() then return end
	for _, region in ipairs({ frame:GetRegions() }) do
		if IsArt(region) then region:SetAlpha(0) end
	end
	if depth == 0 then return end
	for _, child in ipairs({ frame:GetChildren() }) do FadeTree(child, depth - 1) end
end

function Skin.FadeTree(frame)
	FadeTree(frame, 4)
end

function Skin.FlatTexture(texture, red, green, blue, alpha)
	if texture then texture:SetColorTexture(red, green, blue, alpha) end
end

local function SelectedBrush(texture, alpha)
	texture:SetColorTexture(TITLE[1], TITLE[2], TITLE[3], alpha)
end

function Skin.SelectedTexture(texture, alpha)
	if texture then Painter.Custom(texture, SelectedBrush, alpha) end
end

function Skin.RowHighlight(button, alpha)
	Skin.SelectedTexture(button.GetHighlightTexture and button:GetHighlightTexture(), alpha or 0.08)
end

local function ScaledSize(size, scale)
	return math.round(size * (scale or 1))
end

local HTML_TEXT_TYPES = { 'P', 'H1', 'H2', 'H3' }

local function DropShadow(fontString)
	fontString:SetShadowColor(0, 0, 0, 0)
	fontString:SetShadowOffset(0, 0)
end

local function SetFace(fontString, size, headerSize)
	if not fontString:IsObjectType('SimpleHTML') then
		DropShadow(fontString)
		BUI.SetFont(fontString, BUILib.Font, size, '')
		return
	end
	for _, textType in ipairs(HTML_TEXT_TYPES) do
		BUI.Pixel.SetHTMLFont(fontString, textType, BUILib.Font, textType == 'P' and size or headerSize)
		fontString:SetShadowColor(textType, 0, 0, 0, 0)
		fontString:SetShadowOffset(textType, 0, 0)
	end
end

local function PaintHTML(html)
	for _, textType in ipairs(HTML_TEXT_TYPES) do
		html:SetTextColor(textType, Painter.Color(textType == 'P' and html._buiTipRole or 'skinTitle'))
	end
end

-- our font, Blizzard keeps picking the color
function Skin.TipFace(fontString, kind, scale)
	if not fontString then return end
	local size = ScaledSize(kind == 'title' and TIP.titleSize or TIP.bodySize, scale)
	SetFace(fontString, size, size)
end

function Skin.TipFont(fontString, kind, scale)
	if not fontString then return end
	local titleSize = ScaledSize(TIP.titleSize, scale)
	SetFace(fontString, kind == 'title' and titleSize or ScaledSize(TIP.bodySize, scale), titleSize)

	local role = TEXT_ROLES[kind] or 'skinText'
	if fontString:IsObjectType('SimpleHTML') then
		fontString._buiTipRole = role
		Painter.Custom(fontString, PaintHTML)
	else
		Painter.Text(fontString, role)
	end
end

function Skin.TipFaceTree(frame, depth, kind)
	if not frame or frame:IsForbidden() then return end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType('FontString') then Skin.TipFace(region, kind) end
	end
	if depth == 1 then return end
	for _, child in ipairs({ frame:GetChildren() }) do Skin.TipFaceTree(child, depth - 1, kind) end
end

function Skin.TipCount(fontString)
	BUI.Pixel.ApplyFont(fontString, TIP.bodySize, BUILib.Font)
end

local function ButtonFont(name, size, role)
	local font = CreateFont(name .. size)
	BUI.SetFont(font, BUILib.Font, size, '')
	Painter.Text(font, role)
	DropShadow(font)
	return font
end

local buttonFonts = {}

local function ButtonFonts(scale)
	local size = ScaledSize(TIP.bodySize, scale)
	buttonFonts[size] = buttonFonts[size] or {
		normal = ButtonFont('BUI_TipButtonFont', size, 'skinText'),
		disabled = ButtonFont('BUI_TipButtonFontDisabled', size, 'skinLabel'),
	}
	return buttonFonts[size]
end

function Skin.TipButtonFonts(button, scale)
	if not button.SetNormalFontObject then return end
	local fonts = ButtonFonts(scale)
	button:SetNormalFontObject(fonts.normal)
	button:SetHighlightFontObject(fonts.normal)
	button:SetDisabledFontObject(fonts.disabled)
end

-- the title bar moves around from window to window, the title shouldn't
local function TitleContainerInset(frame, container)
	for index = 1, container:GetNumPoints() do
		local point, relativeTo, relativePoint, x = container:GetPoint(index)
		if relativeTo == frame and point:find('LEFT', 1, true) and relativePoint:find('LEFT', 1, true) then return x end
	end
	local frameLeft, containerLeft = frame:GetLeft(), container:GetLeft()
	return frameLeft and containerLeft and containerLeft - frameLeft or 0
end

function Skin.LeftTitle(frame)
	local container = frame.TitleContainer
	local title = container.TitleText
	Skin.TipFont(title, 'title', 14 / 12)
	title:ClearAllPoints()
	title:SetPoint('LEFT', container, 'LEFT', 12 - TitleContainerInset(frame, container), 0)
	title:SetJustifyH('LEFT')
end

function Skin.TipTitleLine(frame, scale)
	local line = frame._buiTipLine
	if not line then
		line = Painter.Fill(frame:CreateTexture(nil, 'BORDER'), 'skinLine')
		line:SetHeight(1)
		frame._buiTipLine = line
	end

	local x, y = ScaledSize(TIP.paddingX, scale), -ScaledSize(TIP.paddingY + TIP.titleBlock - 6, scale)
	line:ClearAllPoints()
	line:SetPoint('TOPLEFT', frame, 'TOPLEFT', x, y)
	line:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -x, y)
	line:Show()
	return line
end

function Skin.TipShell(frame, inset)
	return BUILib.Skin.Shell(frame, PANEL_STYLE, inset)
end

function Skin.HideTipShell(frame)
	BUILib.Skin.HideShell(frame)
end

-- true for the selected color, a color of its own, or nothing for the normal one
function Skin.TipShellEdges(frame, edge)
	if edge == true then edge = TITLE end
	BUILib.Skin.SetShellEdges(frame, edge or EDGE)
end

function Skin.ApplyBackdrop(frame, fill, edge)
	BUI.Pixel.SetTemplate(frame, fill[1], fill[2], fill[3], fill[4], edge[1], edge[2], edge[3], edge[4], 1)
end

function Skin.PaintPanelBackdrop(frame)
	Skin.ApplyBackdrop(frame, PANEL, EDGE)
end

local function RestEdge(frame)
	if frame._buiActive then return TITLE end
	return frame._buiAccentEdge and HoverColor() or EDGE
end

local function OnEdgeEnter(frame)
	BUILib.Skin.SetShellEdges(frame, frame._buiActive and TITLE or HoverColor())
end

local function OnEdgeLeave(frame)
	BUILib.Skin.SetShellEdges(frame, RestEdge(frame))
end

function Skin.SetActiveEdge(frame, active)
	frame._buiActive = active
	if frame:IsMouseOver() then
		OnEdgeEnter(frame)
	else
		OnEdgeLeave(frame)
	end
end

function Skin.SetAccentEdge(frame, accent)
	frame._buiAccentEdge = accent
	OnEdgeLeave(frame)
end

function Skin.HoverEdge(frame)
	if frame._buiHoverEdge then return end
	frame._buiHoverEdge = true
	frame:HookScript('OnEnter', OnEdgeEnter)
	frame:HookScript('OnLeave', OnEdgeLeave)
end

function Skin.CardRow(row, inset)
	BUILib.Skin.Shell(row, CARD_STYLE, inset)
	Skin.HoverEdge(row)
end

function Skin.CropIcon(icon)
	if icon then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
end

-- the game puts the whole picture back every time it sets an item icon
local itemIcons = setmetatable({}, { __mode = 'k' })
local function CropAgain(button)
	local icon = itemIcons[button]
	-- the art for an empty slot is a piece of a bigger picture, that one stays
	if icon and not icon:GetAtlas() then Skin.CropIcon(icon) end
end
hooksecurefunc('SetItemButtonTexture', CropAgain)

function Skin.CropItemIcon(button, icon)
	Skin.CropIcon(icon)
	if not icon or itemIcons[button] then return end
	itemIcons[button] = icon
	if button.SetItemButtonTexture then hooksecurefunc(button, 'SetItemButtonTexture', CropAgain) end
end

local function PlaceIconEdges(edges, icon, size, left, right, top, bottom)
	local above, below, before, after = unpack(edges)
	above:SetPoint('BOTTOMLEFT', icon, 'TOPLEFT', left - size, top)
	above:SetPoint('BOTTOMRIGHT', icon, 'TOPRIGHT', right + size, top)
	above:SetHeight(size)

	below:SetPoint('TOPLEFT', icon, 'BOTTOMLEFT', left - size, bottom)
	below:SetPoint('TOPRIGHT', icon, 'BOTTOMRIGHT', right + size, bottom)
	below:SetHeight(size)

	before:SetPoint('TOPRIGHT', icon, 'TOPLEFT', left, top + size)
	before:SetPoint('BOTTOMRIGHT', icon, 'BOTTOMLEFT', left, bottom - size)
	before:SetWidth(size)

	after:SetPoint('TOPLEFT', icon, 'TOPRIGHT', right, top + size)
	after:SetPoint('BOTTOMLEFT', icon, 'BOTTOMRIGHT', right, bottom - size)
	after:SetWidth(size)
end

local function PaintIconEdges(icon)
	if not icon._buiIconState.custom then BUILib.Skin.SetEdgeColor(icon._buiIconFrame, EDGE) end
end

function Skin.TipIconFrame(parent, icon, thickness)
	if not icon or icon._buiIconFrame then return end
	local edges = {}
	for index = 1, 4 do edges[index] = Keep(parent:CreateTexture(nil, 'OVERLAY')) end
	local state = { thickness = thickness or 1, custom = false }
	icon._buiIconFrame, icon._buiIconState = edges, state

	-- a plain fit first, the icon may have no place on the screen yet
	PlaceIconEdges(edges, icon, state.thickness, 0, 0, 0, 0)
	local Widget = BUILib.Widget
	state.aligner = BUILib.Skin.PixelAlign(parent, icon, function(left, right, top, bottom, pixel)
		local size = math.max(1, math.round(state.thickness / pixel)) * pixel
		PlaceIconEdges(edges, icon, size,
			Widget.SnapX(left, pixel) - left, Widget.SnapX(right, pixel) - right,
			Widget.SnapY(top, pixel) - top, Widget.SnapY(bottom, pixel) - bottom)
	end)
	Painter.Custom(icon, PaintIconEdges)
end

function Skin.SquareIcon(parent, icon, thickness)
	Skin.CropItemIcon(parent, icon)
	Skin.TipIconFrame(parent, icon, thickness)
end

function Skin.SetIconEdgeThickness(icon, thickness)
	local edges = icon and icon._buiIconFrame
	if not edges then return end
	for _, edge in ipairs(edges) do edge:SetShown(thickness > 0) end
	if thickness <= 0 then return end

	local state = icon._buiIconState
	state.thickness = thickness
	PlaceIconEdges(edges, icon, thickness, 0, 0, 0, 0)
	BUILib.Skin.Realign(state.aligner)
end

local iconEdgeColor = { 0, 0, 0, 1 }

-- no color puts the normal edge back
function Skin.SetIconEdgeColor(icon, red, green, blue)
	local state = icon and icon._buiIconState
	if not state then return end
	if not red then
		if not state.custom then return end
		state.custom = false
		PaintIconEdges(icon)
		return
	end

	if IsSecret(red) or IsSecret(green) or IsSecret(blue) then
		state.red, state.green, state.blue = nil, nil, nil
	else
		if state.custom and state.red == red and state.green == green and state.blue == blue then return end
		state.red, state.green, state.blue = red, green, blue
	end
	state.custom = true
	iconEdgeColor[1], iconEdgeColor[2], iconEdgeColor[3] = red, green, blue
	BUILib.Skin.SetEdgeColor(icon._buiIconFrame, iconEdgeColor)
end

function Skin.SetIconEdgeQuality(icon, border)
	if border and border:IsShown() then
		Skin.SetIconEdgeColor(icon, border:GetVertexColor())
	else
		Skin.SetIconEdgeColor(icon)
	end
end

local NO_COLOR = {}

function Skin.SetIconEdgeRarity(icon, quality)
	local color = quality and quality > 1 and ITEM_QUALITY_COLORS[quality] or NO_COLOR
	Skin.SetIconEdgeColor(icon, color.r, color.g, color.b)
end

function Skin.SetIconEdgeItemQuality(icon, item)
	Skin.SetIconEdgeRarity(icon, item and C_Item.GetItemQualityByID(item))
end

local function PaintIdleGlyph(texture)
	texture:SetVertexColor(unpack(GLYPH_IDLE))
end

local function PaintHoverGlyph(texture)
	texture:SetVertexColor(unpack(HoverColor()))
end

function Skin.TipArrow(frame, centered, rotation)
	local arrow = frame._buiTipArrow
	if not arrow then
		arrow = Keep(frame:CreateTexture(nil, 'OVERLAY'))
		arrow:SetTexture(BUILib.GetLibMedia('dropdown'))
		arrow:SetSize(12, 12)
		if centered then
			arrow:SetPoint('CENTER', frame, 'CENTER', 0, 0)
		else
			arrow:SetPoint('RIGHT', frame, 'RIGHT', -6, 0)
		end
		if rotation then arrow:SetRotation(rotation) end
		PaintIdleGlyph(arrow)
		frame._buiTipArrow = arrow
	end
	arrow:Show()
	return arrow
end

function Skin.TipClose(button)
	if not button or button._buiCloseGlyph then return end
	BUILib.Skin.StripButton(button)
	local glyph = Keep(button:CreateTexture(nil, 'OVERLAY'))
	BUILib.Widget.SetGlyph(glyph, BUILib.GetLibMedia('x'))
	glyph:SetSize(12, 12)
	glyph:SetPoint('CENTER', button, 'CENTER', 0, 0)
	PaintIdleGlyph(glyph)
	button._buiCloseGlyph = glyph
	button:HookScript('OnEnter', function() PaintHoverGlyph(glyph) end)
	button:HookScript('OnLeave', function() PaintIdleGlyph(glyph) end)
end

local PAGE_ROTATION = {
	previous = -math.pi / 2, next = math.pi / 2, up = math.pi, down = 0,
	expand = math.pi * 0.75, condense = -math.pi * 0.25,
}

local function OnPageArrowEnter(button)
	if button:IsEnabled() then PaintHoverGlyph(button._buiTipArrow) end
end

local function OnPageArrowLeave(button)
	PaintIdleGlyph(button._buiTipArrow)
end

local function RefreshPageButton(button)
	local arrow = button and button._buiTipArrow
	if arrow then arrow:SetAlpha(button:IsEnabled() and 1 or 0.35) end
end

function Skin.TipPageButton(button, direction)
	if not button or button._buiPageArrow then return end
	button._buiPageArrow = true
	HideStateTextures(button)
	Skin.TipArrow(button, true, PAGE_ROTATION[direction])
	button:HookScript('OnEnter', OnPageArrowEnter)
	button:HookScript('OnLeave', OnPageArrowLeave)
	RefreshPageButton(button)
end

function Skin.TipPageButtons(previousButton, nextButton)
	Skin.TipPageButton(previousButton, 'previous')
	Skin.TipPageButton(nextButton, 'next')
end

function Skin.RefreshPageButtons(previousButton, nextButton)
	RefreshPageButton(previousButton)
	RefreshPageButton(nextButton)
end

function Skin.TipStepper(button, direction)
	if not button or button._buiStepper then return end
	button._buiStepper = true
	Skin.TipPageButton(button, direction)
	button:HookScript('OnEnable', RefreshPageButton)
	button:HookScript('OnDisable', RefreshPageButton)
end

local function HideNavArrowArt(button)
	if not button._buiTipArrow:IsShown() then return end
	button.NormalTexture:SetAlpha(0)
	button.PushedTexture:SetAlpha(0)
end

function Skin.TipNavArrow(button)
	if not button or button._buiPageArrow then return end
	button.Art:SetAlpha(0)
	Skin.TipPageButton(button, 'down')
	button:HookScript('OnEnter', HideNavArrowArt)
end

local function PaintCollapseGlyph(button, collapsed)
	if not button._buiCollapseEnabled() then return end
	BUILib.Widget.SetGlyph(button.Icon, BUILib.GetLibMedia(collapsed and 'plus' or 'minus'))
	button.Icon:SetSize(10, 10)
end

local function CollapseButton(button, Enabled)
	if not button._buiCollapseEnabled then
		button._buiCollapseEnabled = Enabled
		Painter.Tint(button.Icon, 'skinLabel')
		hooksecurefunc(button, 'UpdateCollapsedState', PaintCollapseGlyph)
	end
	PaintCollapseGlyph(button, button.collapsed)
end

function Skin.TipButton(button, scale)
	if not button then return end
	if not button._buiTipButton then
		button._buiTipButton = true
		BUILib.Skin.StripButton(button)
		Skin.HoverEdge(button)
	end
	Skin.TipShell(button)
	Skin.TipButtonFonts(button, scale)
end

local BACKDROP_BUTTON_ART = { 'Left', 'Middle', 'Right', 'LeftDisabled', 'MiddleDisabled', 'RightDisabled' }

local function OnBackdropEnter(button)
	button:SetBackdropBorderColor(unpack(HoverColor()))
end

local function OnBackdropLeave(button)
	button:SetBackdropBorderColor(unpack(EDGE))
end

function Skin.TipBackdropButton(button, scale)
	if not button then return end
	if not button._buiTipBackdrop then
		button._buiTipBackdrop = true
		HideStateTextures(button)
		HideNamedArt(button, BACKDROP_BUTTON_ART)
		Painter.Custom(button, Skin.PaintPanelBackdrop)
		button:HookScript('OnEnter', OnBackdropEnter)
		button:HookScript('OnLeave', OnBackdropLeave)
	end
	Skin.TipButtonFonts(button, scale)
end

local dropdownHeight

-- Blizzard's own height, so our boxes line up with theirs
function Skin.DropdownHeight()
	if not dropdownHeight then
		local probe = CreateFrame('DropdownButton', nil, UIParent, 'WowStyle1DropdownTemplate')
		probe:Hide()
		dropdownHeight = math.round(probe:GetHeight())
	end
	return dropdownHeight
end

local function IsStretched(frame)
	local top, bottom = false, false
	for index = 1, frame:GetNumPoints() do
		local point = frame:GetPoint(index)
		top = top or point:find('^TOP') ~= nil
		bottom = bottom or point:find('^BOTTOM') ~= nil
	end
	return top and bottom
end

local function FitDropdownHeight(dropdown)
	if dropdown._buiDropdownHeight or not dropdown.SetupMenu or IsStretched(dropdown) then return end
	dropdown._buiDropdownHeight = true
	dropdown:SetHeight(Skin.DropdownHeight())
end

function Skin.TipDropdown(dropdown, scale, keepHeight)
	if not dropdown then return end
	if not dropdown._buiTipDropdown then
		dropdown._buiTipDropdown = true
		for _, region in ipairs({ dropdown:GetRegions() }) do
			if IsArt(region) and region ~= dropdown.Language then region:SetAlpha(0) end
		end
	end
	Skin.TipShell(dropdown)
	Skin.TipArrow(dropdown)
	if not keepHeight then FitDropdownHeight(dropdown) end
	Skin.TipFace(dropdown.Text, 'body', scale)
end

local EDIT_BOX_ART = {
	'Left', 'Middle', 'Right', 'LeftTexture', 'MiddleTexture', 'RightTexture', 'Backdrop',
	'TopLeftBorder', 'TopRightBorder', 'TopBorder', 'BottomLeftBorder', 'BottomRightBorder', 'BottomBorder',
	'LeftBorder', 'RightBorder', 'MiddleBorder',
}

local function EditBox(editBox, inset)
	if not editBox._buiTipEdit then
		editBox._buiTipEdit = true
		HideNamedArt(editBox, EDIT_BOX_ART)
	end
	Skin.TipShell(editBox, inset)
	Skin.TipFace(editBox, 'body')
end

local function PlaceCheckGlyph(check, texture, color)
	if not texture then return end
	local inset = check._buiCheckInset + 3
	texture:SetTexCoord(0, 1, 0, 1)
	texture:ClearAllPoints()
	texture:SetPoint('TOPLEFT', check, 'TOPLEFT', inset, -inset)
	texture:SetPoint('BOTTOMRIGHT', check, 'BOTTOMRIGHT', -inset, inset)
	texture:SetBlendMode('BLEND')
	texture:SetVertexColor(unpack(color))
end

function Skin.TipCheckGlyph(check, muted)
	if not check._buiCheckInset then return end
	local glyph = BUILib.GetLibMedia('check')
	check:SetCheckedTexture(glyph)
	check:SetDisabledCheckedTexture(glyph)
	PlaceCheckGlyph(check, check:GetCheckedTexture(), muted and LABEL or TITLE)
	PlaceCheckGlyph(check, check:GetDisabledCheckedTexture(), LABEL)
end

local function CheckBox(check, inset)
	inset = inset or 4
	Skin.TipShell(check, inset)
	if check._buiCheckInset then return end
	check._buiCheckInset = inset
	HideStateTextures(check)
	Skin.TipCheckGlyph(check, false)
	Skin.TipFace(check.Text or check:GetFontString(), 'body')
	Skin.HoverEdge(check)
end

function Skin.TipRoleButton(context, button)
	if not button then return end
	context.Once(button, function()
		local check = button.checkButton or button.CheckButton
		if check then
			check:SetScale(1)
			check:SetSize(18, 18)
			context.CheckBox(check, 0)
		end
		context.Fade(button.shortageBorder)
	end)
end

local function Hide(texture)
	texture:SetAlpha(0)
end

-- hand it a context and Blizzard's bar comes back when the skin goes off
function Skin.TipSliderTrack(slider, context)
	if not slider then return end
	local Fade, Own = context and context.Fade or Hide, context and context.Own or Keep
	local thumb = slider.Thumb or slider.GetThumbTexture and slider:GetThumbTexture()
	for _, region in ipairs({ slider:GetRegions() }) do
		if region ~= thumb and IsArt(region) then Fade(region) end
	end
	if slider._buiTrack then return end

	local track = Own(slider:CreateTexture(nil, 'BACKGROUND'))
	track:SetHeight(2)
	track:SetPoint('LEFT', slider, 'LEFT', 0, 0)
	track:SetPoint('RIGHT', slider, 'RIGHT', 0, 0)
	Painter.Fill(track, 'skinBorder')
	slider._buiTrack = track
	if not thumb then return end

	local fill = Own(slider:CreateTexture(nil, 'BACKGROUND', nil, 1))
	fill:SetHeight(2)
	fill:SetPoint('LEFT', track, 'LEFT', 0, 0)
	fill:SetPoint('RIGHT', thumb, 'CENTER', 0, 0)
	Painter.Fill(fill, 'skinTitle')
end

local THUMB_ALPHA = { rest = 0.35, hover = 0.6, drag = 0.85 }
local TRACK_ART = { 'Begin', 'Middle', 'End' }

local function ScrollStepper(button, rotation)
	if not button or button._buiTipArrow then return end
	local arrow = Skin.TipArrow(button, true, rotation)
	arrow:SetSize(10, 10)
	button:HookScript('OnEnter', function() PaintHoverGlyph(arrow) end)
	button:HookScript('OnLeave', function() PaintIdleGlyph(arrow) end)
end

local function ScrollThumb(thumb)
	local fill = Keep(thumb:CreateTexture(nil, 'OVERLAY'))
	fill:SetPoint('TOPLEFT', thumb, 'TOPLEFT', 1, 0)
	fill:SetPoint('BOTTOMRIGHT', thumb, 'BOTTOMRIGHT', -1, 0)
	local isDragging = false
	local function Paint(alpha)
		if not isDragging then Skin.SelectedTexture(fill, alpha) end
	end
	Paint(THUMB_ALPHA.rest)
	thumb:HookScript('OnEnter', function() Paint(THUMB_ALPHA.hover) end)
	thumb:HookScript('OnLeave', function() Paint(THUMB_ALPHA.rest) end)
	thumb:HookScript('OnMouseDown', function()
		Paint(THUMB_ALPHA.drag)
		isDragging = true
	end)
	thumb:HookScript('OnMouseUp', function()
		isDragging = false
		Paint(thumb:IsMouseOver() and THUMB_ALPHA.hover or THUMB_ALPHA.rest)
	end)
end

local function ScrollBar(scrollBar, keepThumb)
	if scrollBar._buiTipScroll then return end
	scrollBar._buiTipScroll = true
	local track = scrollBar.Track
	if keepThumb then
		scrollBar.Back.Texture:SetAlpha(0)
		scrollBar.Forward.Texture:SetAlpha(0)
		HideNamedArt(track, TRACK_ART)
		return
	end

	Skin.FadeTree(scrollBar)
	ScrollStepper(scrollBar.Back, math.pi)
	ScrollStepper(scrollBar.Forward, 0)
	if track and track.Thumb then ScrollThumb(track.Thumb) end
end

local function HideHelpButtons(frame, depth)
	if frame:IsForbidden() then return end
	for _, child in ipairs({ frame:GetChildren() }) do
		if child.Ring and child.I and child:IsObjectType('Button') then
			if not child._buiHelpHidden then
				child._buiHelpHidden = true
				child:SetAlpha(0)
				child:EnableMouse(false)
			end
		elseif depth > 1 then
			HideHelpButtons(child, depth - 1)
		end
	end
end

function Skin.HideHelpButtons(frame)
	HideHelpButtons(frame, 4)
end

-- the ones in skip hang off each other, moving them all would add up
function Skin.PadVertical(frame, top, bottom, skip)
	if frame._buiPadded then return end
	frame._buiPadded = true
	local anchors = {}
	for index = 1, frame:GetNumPoints() do anchors[index] = { frame:GetPoint(index) } end

	for _, anchor in ipairs(anchors) do
		local point, relativeTo, relativePoint, x, y = unpack(anchor, 1, 5)
		local amount = 0
		if point:find('^TOP') then amount = -top end
		if point:find('^BOTTOM') then amount = bottom end
		if amount ~= 0 and not skip[relativeTo] then frame:SetPoint(point, relativeTo, relativePoint, x, y + amount) end
	end
end

function Skin.TipTab(tab, fused)
	BUILib.Skin.Tab(tab, TAB_STYLE, fused)
end

function Skin.TipTabSelected(tab, selected)
	BUILib.Skin.SetTabSelected(tab, selected)
end

function Skin.SegmentButton(tab)
	if tab._buiSegmentFill then return end
	BUILib.Skin.StripButton(tab)
	local fill = Keep(tab:CreateTexture(nil, 'BACKGROUND'))
	fill:SetAllPoints(tab)
	tab._buiSegmentFill = fill
end

function Skin.SetSegmentSelected(tab, selected)
	local fill = tab._buiSegmentFill
	fill:SetShown(selected)
	fill:SetColorTexture(unpack(CARD))

	local fonts = ButtonFonts()
	local font = selected and fonts.normal or fonts.disabled
	tab:SetNormalFontObject(font)
	tab:SetDisabledFontObject(font)
	tab:SetHighlightFontObject(fonts.normal)
end

function Skin.SegmentText(text, bright)
	local fonts = ButtonFonts()
	text:SetFontObject(bright and fonts.normal or fonts.disabled)
end

function Skin.SegmentStrip(strip, tabs, width)
	local height = Skin.DropdownHeight()
	local tabWidth = (width - SEGMENT.pad * 2 - SEGMENT.gap * (#tabs - 1)) / #tabs
	strip:SetSize(width, height)
	Skin.TipShell(strip)
	for index, tab in ipairs(tabs) do
		Skin.SegmentButton(tab)
		tab:SetSize(tabWidth, height - SEGMENT.pad * 2)
		tab:ClearAllPoints()
		tab:SetPoint('LEFT', strip, 'LEFT', SEGMENT.pad + (index - 1) * (tabWidth + SEGMENT.gap), 0)
	end
end

local function PaintSegment(tab)
	if not tab._buiSegment() then
		tab._buiSegmentFill:Hide()
		return
	end
	Skin.SetSegmentSelected(tab, tab.isSelected == true)
	tab.Text:SetPoint('CENTER', tab, 'CENTER', 0, 0)
end

local function SizeSegment(tab)
	if not tab._buiSegment() then return end
	tab.Text:SetWidth(0)
	tab:SetSize(math.ceil(tab.Text:GetStringWidth()) + SEGMENT.textPad * 2, Skin.DropdownHeight() - SEGMENT.pad * 2)
end

local function SegmentTabs(tabSystem, Enabled)
	tabSystem.spacing = SEGMENT.gap
	tabSystem.leftPadding, tabSystem.rightPadding = SEGMENT.pad, SEGMENT.pad
	tabSystem.topPadding, tabSystem.bottomPadding = SEGMENT.pad, SEGMENT.pad
	for _, tab in ipairs(tabSystem.tabs) do
		if not tab._buiSegment then
			Skin.SegmentButton(tab)
			tab._buiSegment = Enabled
			hooksecurefunc(tab, 'SetTabSelected', PaintSegment)
			hooksecurefunc(tab, 'UpdateTabWidth', SizeSegment)
		end
		PaintSegment(tab)
		SizeSegment(tab)
	end
	tabSystem:MarkDirty()
end

-- Blizzard nudges the icon a little on every press
local function CenterSideTabIcon(icon)
	if icon._buiCentering then return end
	local point, _, relativePoint, x, y = icon:GetPoint(1)
	if point == 'CENTER' and relativePoint == 'CENTER' and x == 0 and y == 0 then return end
	icon._buiCentering = true
	icon:ClearAllPoints()
	icon:SetPoint('CENTER')
	icon._buiCentering = nil
end

local function FitToTab(texture, tab)
	Keep(texture)
	texture:ClearAllPoints()
	texture:SetAllPoints(tab)
end

local function PaintSideTab(tab)
	if not tab._buiSideLive then return end
	local selected = tab._buiSideActive
	tab._buiSideSelected:SetShown(selected)
	Skin.TipShellEdges(tab, selected)
	if not tab._buiSideDim then return end
	local alpha = (selected or tab._buiSideHovered) and 1 or SIDE_TAB.dimAlpha
	for _, icon in ipairs(tab._buiSideIcons) do icon:SetAlpha(alpha) end
end

local function SideTabIcons(tab, options)
	local icons = {}
	for _, key in ipairs(options.iconKeys or { 'Icon' }) do
		local icon = Keep(tab[key])
		if icon then
			if options.crop then Skin.CropIcon(icon) end
			if options.iconWidth then icon:SetSize(options.iconWidth, options.iconHeight or options.iconWidth) end
			CenterSideTabIcon(icon)
			hooksecurefunc(icon, 'SetPoint', CenterSideTabIcon)
			table.insert(icons, icon)
		end
	end
	return icons
end

local function BuildSideTab(tab, options)
	tab._buiSideTab = true
	tab._buiSideIcons = SideTabIcons(tab, options)
	tab._buiSideDim = options.dim
	Keep(tab.IconOverlay)
	if tab.TabGlow then FitToTab(tab.TabGlow, tab) end

	local selected = tab:CreateTexture(nil, 'ARTWORK', nil, -1)
	FitToTab(selected, tab)
	selected:Hide()
	tab._buiSideSelected = selected

	tab:HookScript('OnEnter', function()
		tab._buiSideHovered = true
		PaintSideTab(tab)
	end)
	tab:HookScript('OnLeave', function()
		tab._buiSideHovered = false
		PaintSideTab(tab)
	end)
end

function Skin.SetSideTabSelected(tab, selected)
	if not tab or not tab._buiSideTab then return end
	tab._buiSideActive = selected == true
	PaintSideTab(tab)
end

local function ResetSideTab(tab)
	tab._buiSideLive = false
	tab._buiSideSelected:Hide()
	if not tab._buiSideDim then return end
	for _, icon in ipairs(tab._buiSideIcons) do icon:SetAlpha(1) end
end

function Skin.LayoutSideTabs(host, tabs, topOffset)
	local previous
	for _, tab in ipairs(tabs) do
		if tab._buiSideTab and tab:IsShown() then
			tab:ClearAllPoints()
			if previous then
				tab:SetPoint('TOPLEFT', previous, 'BOTTOMLEFT', 0, -SIDE_TAB.gap)
			else
				tab:SetPoint('TOPLEFT', host, 'TOPRIGHT', SIDE_TAB.edgeGap, topOffset)
			end
			previous = tab
		end
	end
end

local function Safely(run, ...)
	return xpcall(run, geterrorhandler(), ...)
end

local tabStrips = {}

function Skin.RefreshTabStrip(frame)
	local strip = tabStrips[frame]
	if not strip or not strip.context.Enabled() then return end
	BUILib.Skin.RefreshTabStrip(frame, strip.tabs, strip.anchor)
end

local function OnTabsChanged(frame)
	if tabStrips[frame] then Safely(Skin.RefreshTabStrip, frame) end
end

local function OnTabResized(tab)
	OnTabsChanged(tab:GetParent())
end

local function HookTabs()
	hooksecurefunc('PanelTemplates_UpdateTabs', OnTabsChanged)
	hooksecurefunc('PanelTemplates_ShowTab', OnTabsChanged)
	hooksecurefunc('PanelTemplates_HideTab', OnTabsChanged)
	hooksecurefunc('PanelTemplates_TabResize', OnTabResized)
end

function Skin.RegisterTabStrip(frame, tabs, context, anchor)
	if not next(tabStrips) then HookTabs() end
	tabStrips[frame] = { tabs = tabs, context = context, anchor = anchor }
	for _, tab in ipairs(tabs) do context.Tab(tab, true) end
	Skin.RefreshTabStrip(frame)
end

local tabSystems = {}

function Skin.RefreshTabSystem(tabSystem)
	local strip = tabSystems[tabSystem]
	if not strip or not strip.context.Enabled() then return end
	for _, tab in ipairs(tabSystem.tabs) do
		strip.context.Tab(tab, strip.panel ~= nil)
		Skin.TipTabSelected(tab, tab.isSelected == true)
	end
	if strip.panel then
		BUILib.Skin.LayoutTabStrip(strip.panel, tabSystem.tabs)
	else
		BUILib.Skin.LayoutTabStrip(tabSystem, tabSystem.tabs, 'TOPLEFT', 0, 0)
	end
end

local function OnTabSystemChanged(tabSystem)
	Safely(Skin.RefreshTabSystem, tabSystem)
end

function Skin.RegisterTabSystem(tabSystem, context, panel)
	if not tabSystem or tabSystems[tabSystem] then return end
	tabSystems[tabSystem] = { context = context, panel = panel }
	hooksecurefunc(tabSystem, 'SetTabVisuallySelected', OnTabSystemChanged)
	hooksecurefunc(tabSystem, 'Layout', OnTabSystemChanged)
	Skin.RefreshTabSystem(tabSystem)
end

local CATEGORY_ART = { 'NormalTexture', 'Lines', 'SelectedTexture', 'HighlightTexture' }

function Skin.TipCategoryButton(context, button, scale)
	for _, key in ipairs(CATEGORY_ART) do context.Refade(button[key]) end
	context.Card(button, 1)
	Skin.SetActiveEdge(button, button.SelectedTexture:IsShown())
	Skin.TipButtonFonts(button, scale)
end

local CATEGORY_TEXT_LEFT = { 8, 24, 36 }
local CATEGORY_GUIDES = { 13, 25 }
local flatCategories = setmetatable({}, { __mode = 'k' })

local function CategoryLine(button, role)
	return Keep(Painter.Fill(button:CreateTexture(nil, 'ARTWORK'), role))
end

local function CategoryWash(button, layer, alpha)
	local wash = Keep(button:CreateTexture(nil, layer))
	wash:SetAllPoints()
	wash:SetColorTexture(1, 1, 1, alpha)
	return wash
end

local function NewFlatCategory(button)
	local parts = { guides = {} }
	parts.hover = CategoryWash(button, 'HIGHLIGHT', 0.06)
	parts.fill = CategoryWash(button, 'BACKGROUND', 0.07)
	parts.bar = CategoryLine(button, 'skinTitle')
	parts.bar:SetPoint('TOPLEFT')
	parts.bar:SetPoint('BOTTOMLEFT')
	parts.bar:SetWidth(2)
	for depth, x in ipairs(CATEGORY_GUIDES) do
		local guide = CategoryLine(button, 'skinBorder')
		guide:SetPoint('TOPLEFT', x, 0)
		guide:SetPoint('BOTTOMLEFT', x, 0)
		PixelUtil.SetWidth(guide, 1, 1)
		parts.guides[depth] = guide
	end
	parts.rule = CategoryLine(button, 'skinBorder')
	parts.rule:SetPoint('LEFT')
	parts.rule:SetPoint('RIGHT')
	PixelUtil.SetHeight(parts.rule, 1, 1)
	return parts
end

local function HideCategoryParts(parts)
	parts.hover:Hide()
	parts.fill:Hide()
	parts.bar:Hide()
	parts.rule:Hide()
	for _, guide in ipairs(parts.guides) do guide:Hide() end
end

-- the list hands the same button to a category one time and a divider the next
local function BlankCategory(context, button)
	local parts = flatCategories[button] or NewFlatCategory(button)
	flatCategories[button] = parts
	parts.context = context
	HideCategoryParts(parts)
	return parts
end

function Skin.HideFlatCategory(button)
	local parts = flatCategories[button]
	if parts then HideCategoryParts(parts) end
end

function Skin.HideFlatCategories(context)
	for _, parts in pairs(flatCategories) do
		if parts.context == context then HideCategoryParts(parts) end
	end
end

function Skin.FlatCategoryRule(context, button)
	BlankCategory(context, button).rule:Show()
end

function Skin.FlatCategoryButton(context, button, level, selected, picked, scale)
	local parts = BlankCategory(context, button)
	for _, key in ipairs(CATEGORY_ART) do context.Refade(button[key]) end
	Skin.HideTipShell(button)
	Skin.TipButtonFonts(button, scale)
	if level > 1 and not selected then button:SetNormalFontObject(button:GetDisabledFontObject()) end
	button.Text:SetJustifyH('LEFT')
	button.Text:SetPoint('LEFT', button, 'LEFT', CATEGORY_TEXT_LEFT[level], 0)

	parts.hover:Show()
	parts.fill:SetShown(picked)
	parts.bar:SetShown(picked)
	for depth, guide in ipairs(parts.guides) do guide:SetShown(level > depth) end
end

function Skin.ForEachScrollFrame(box, callback)
	if not box or not box.ForEachFrame or not box:GetView() then return end
	box:ForEachFrame(callback)
end

function Skin.SweepScrollBox(scrollBox, callback)
	if not scrollBox or scrollBox._buiSweep then return end
	scrollBox._buiSweep = true
	local function Sweep(box)
		Skin.ForEachScrollFrame(box, callback)
	end
	hooksecurefunc(scrollBox, 'Update', Sweep)
	Sweep(scrollBox)
end

local function FlatHighlight(highlight)
	if not highlight then return end
	highlight:SetBlendMode('BLEND')
	highlight:SetColorTexture(1, 1, 1, 0.15)
end

function Skin.TipIconButton(button)
	if not button or button:IsForbidden() or not button.Icon then return end
	local icon, selected = button.Icon, button.SelectedTexture
	if not button._buiIconButton then
		button._buiIconButton = true
		local highlight = button.Highlight or button.GetHighlightTexture and button:GetHighlightTexture()
		for _, region in ipairs({ button:GetRegions() }) do
			if IsArt(region) and region ~= icon and region ~= highlight and region ~= selected then region:SetAlpha(0) end
		end
		Skin.SquareIcon(button, icon)
		FlatHighlight(highlight)
	end
	if not selected then return end
	selected:SetBlendMode('BLEND')
	Skin.SelectedTexture(selected, 0.15)
end

function Skin.SweepIconSelector(selector)
	Skin.ForEachScrollFrame(selector and selector.ScrollBox, Skin.TipIconButton)
end

function Skin.TipIconSelector(context, selector)
	if not selector then return end
	context.FadeArt(selector)
	context.Shell(selector)
	context.ScrollBar(selector.ScrollBar)
	Skin.SweepScrollBox(selector.ScrollBox, function(button)
		if context.Enabled() then Skin.TipIconButton(button) end
	end)
	if not selector.UpdateAllSelectedTextures or selector._buiSelectionHook then return end
	selector._buiSelectionHook = true
	hooksecurefunc(selector, 'UpdateAllSelectedTextures', function()
		if context.Enabled() then Skin.SweepIconSelector(selector) end
	end)
end

local function SkinPickedIcon(context, button)
	for _, region in ipairs({ button:GetRegions() }) do
		if IsArt(region) and region ~= button.Icon and region ~= button.Highlight then context.Fade(region) end
	end
	Skin.SquareIcon(button, button.Icon)
	FlatHighlight(button.Highlight)
end

local ICON_NAME_ART = { 'IconSelectorPopupNameLeft', 'IconSelectorPopupNameMiddle', 'IconSelectorPopupNameRight' }

function Skin.TipIconPopup(context, popup)
	if not popup or popup:IsForbidden() then return end
	local border = popup.BorderBox
	context.Fade(popup.BG)
	context.FadeArt(border)
	Skin.TipFont(border.EditBoxHeaderText, 'label')
	Skin.TipFont(border.IconSelectionText, 'label')

	local editBox = border.IconSelectorEditBox
	for _, key in ipairs(ICON_NAME_ART) do context.Fade(editBox[key]) end
	context.EditBox(editBox)
	context.Dropdown(border.IconTypeDropdown)

	local picked = border.SelectedIconArea
	SkinPickedIcon(context, picked.SelectedIconButton)
	Skin.TipFont(picked.SelectedIconText.SelectedIconHeader, 'label')
	context.Face(picked.SelectedIconText.SelectedIconDescription)

	context.Button(border.OkayButton)
	context.Button(border.CancelButton)
	context.Shell(popup)
	Skin.TipIconSelector(context, popup.IconSelector)
end

-- seconds left next to a prompt, on every text added to it
function Skin.Countdown(SecondsLeft, color)
	local countdown, texts = {}, {}
	local ticker

	function countdown.Stop()
		if ticker then ticker:Cancel() end
		ticker = nil
		for _, text in ipairs(texts) do text:SetText('') end
	end

	local function Tick()
		local seconds = SecondsLeft()
		if seconds <= 0 then return countdown.Stop() end
		for _, text in ipairs(texts) do BUILib.Skin.SetCountdownText(text, math.round(seconds), color) end
	end

	function countdown.Start()
		countdown.Stop()
		if SecondsLeft() <= 0 then return end
		ticker = C_Timer.NewTicker(1, Tick)
		Tick()
	end

	function countdown.Add(text)
		table.insert(texts, text)
		if ticker then Tick() end
	end
	return countdown
end

-- everything a skin changed, so it can be put back when it gets switched off
local function AddFades(context)
	local faded, owned = {}, {}

	function context.Fade(object)
		if not object or faded[object] or not object.SetAlpha then return end
		faded[object] = true
		object:SetAlpha(0)
	end

	-- for the ones Blizzard lights up again
	function context.Refade(object)
		context.Fade(object)
		object:SetAlpha(0)
	end

	function context.FadeRegions(frame)
		if not frame or not frame.GetRegions then return end
		for _, region in ipairs({ frame:GetRegions() }) do
			if IsArt(region) then context.Fade(region) end
		end
	end

	function context.FadeKeys(frame, keys)
		if not frame then return end
		for _, key in ipairs(keys) do
			local child = frame[key]
			if child and child.IsObjectType then
				if child:IsObjectType('Texture') then
					context.Fade(child)
				else
					context.FadeRegions(child)
					context.Fade(child.NineSlice)
				end
			end
		end
	end

	function context.FadeArt(frame)
		context.FadeRegions(frame)
		context.FadeKeys(frame, Skin.PANEL_ART)
	end

	function context.FadeStates(button)
		for _, getter in ipairs(STATE_TEXTURES) do
			local texture = button[getter](button)
			if texture then context.Refade(texture) end
		end
	end

	function context.Own(texture)
		owned[Keep(texture)] = true
		return texture
	end

	function context.Line(parent, reference, vertical, startInset, endInset, layer, role)
		local line = context.Own(Painter.Fill(parent:CreateTexture(nil, layer or 'ARTWORK'), role or 'skinBorder'))
		BUILib.Skin.PixelLine(line, reference, vertical, startInset, endInset)
		return line
	end

	function context.ShowOwned(shown)
		for texture in pairs(owned) do texture:SetShown(shown) end
	end

	function context.Unfade()
		for object in pairs(faded) do object:SetAlpha(1) end
		wipe(faded)
	end
end

local function AddText(context)
	function context.Face(fontString)
		Skin.TipFace(fontString, 'body')
	end

	function context.FaceOnce(fontString)
		if not fontString or fontString._buiFaced then return end
		fontString._buiFaced = true
		Skin.TipFace(fontString, 'body')
	end

	function context.Title(fontString)
		Skin.TipFont(fontString, 'title')
	end

	function context.Body(fontString)
		Skin.TipFont(fontString, 'body')
	end
end

local TEXT_BOX_PAD = 6
local TABLE_HEADER_ART = { 'Left', 'Middle', 'Right' }

local function AddControls(context)
	local shelled = {}

	function context.Shell(frame, inset)
		if not frame then return end
		if not shelled[frame] then Skin.HideHelpButtons(frame) end
		shelled[frame] = true
		Skin.TipShell(frame, inset)
	end

	function context.Card(row, inset)
		if not row then return end
		shelled[row] = true
		Skin.CardRow(row, inset)
	end

	function context.Button(button, scale)
		if not button then return end
		shelled[button] = true
		Skin.TipButton(button, scale)
	end

	function context.ToolButton(button, inset)
		context.FadeStates(button)
		context.Shell(button, inset)
		Skin.HoverEdge(button)
	end

	function context.PageButton(button, direction)
		Skin.TipPageButton(button, direction)
		for _, region in ipairs({ button:GetRegions() }) do
			if region:IsObjectType('FontString') then context.Body(region) end
		end
	end

	function context.Paging(paging)
		Skin.TipPageButtons(paging.PrevPageButton, paging.NextPageButton)
		context.Body(paging.PageText)
	end

	function context.CollapseButton(button)
		context.Fade(button:GetHighlightTexture())
		CollapseButton(button, context.Enabled)
	end

	function context.Dropdown(dropdown, keepHeight)
		if not dropdown then return end
		shelled[dropdown] = true
		Skin.TipDropdown(dropdown, nil, keepHeight)
	end

	function context.TextDropdown(dropdown, keepHeight)
		context.Dropdown(dropdown, keepHeight)
		context.Body(dropdown.Text)
	end

	function context.EditBox(editBox, inset)
		if not editBox then return end
		shelled[editBox] = true
		EditBox(editBox, inset)
	end

	-- the big ones that scroll, some keep the edit box a level down
	function context.TextBox(frame)
		if not frame then return end
		if frame.SetFont then return context.EditBox(frame) end
		context.FadeRegions(frame)
		context.Shell(frame)

		local editBox = frame.EditBox
		if not editBox or not editBox.SetFont then return end
		context.Face(editBox)
		editBox:SetTextInsets(TEXT_BOX_PAD, TEXT_BOX_PAD, TEXT_BOX_PAD, TEXT_BOX_PAD)
		local instructions = editBox.Instructions
		if not instructions then return end
		instructions:ClearAllPoints()
		instructions:SetPoint('TOPLEFT', editBox, 'TOPLEFT', TEXT_BOX_PAD, -TEXT_BOX_PAD)
		instructions:SetPoint('TOPRIGHT', editBox, 'TOPRIGHT', -TEXT_BOX_PAD, -TEXT_BOX_PAD)
	end

	function context.CheckBox(check, inset)
		if not check then return end
		shelled[check] = true
		CheckBox(check, inset)
	end

	function context.ScrollBar(scrollBar, keepThumb)
		if scrollBar then ScrollBar(scrollBar, keepThumb) end
	end

	local function SkinTableHeader(header)
		context.FadeKeys(header, TABLE_HEADER_ART)
		context.Fade(header:GetHighlightTexture())
		Skin.TipFont(header.Text, 'label')
		Painter.Tint(header.Arrow, 'skinTitle')
	end

	function context.TableHeader(header)
		context.Once(header, SkinTableHeader)
	end

	function context.HideShells()
		for frame in pairs(shelled) do Skin.HideTipShell(frame) end
	end

	function context.Tab(tab, fused)
		if not tab then return end
		shelled[tab] = true
		Skin.TipTab(tab, fused)
	end
end

local function AddSideTabs(context)
	local sideTabs = {}

	function context.SideTab(tab, options)
		sideTabs[tab] = true
		if not tab._buiSideTab then BuildSideTab(tab, options) end
		tab._buiSideLive = true
		tab:SetSize(options.width or SIDE_TAB.width, options.height or SIDE_TAB.height)
		context.FadeRegions(tab)
		context.Shell(tab)
		Skin.SelectedTexture(tab._buiSideSelected, SIDE_TAB.selectedAlpha)
		Skin.SelectedTexture(tab.TabGlow, SIDE_TAB.selectedAlpha)
		PaintSideTab(tab)
	end

	function context.CheckedSideTab(tab, options)
		if not sideTabs[tab] then context.Hook(tab, 'SetChecked', Skin.SetSideTabSelected) end
		context.SideTab(tab, options)
	end

	function context.ResetSideTabs()
		for tab in pairs(sideTabs) do ResetSideTab(tab) end
	end
end

local function NewContext(id, info)
	local context = { info = info, Safely = Safely, Keep = Keep }
	local generation = 0

	function context.Enabled()
		return Skin.IsSkinEnabled(id)
	end

	function context.Guard(run)
		return function(...)
			if context.Enabled() then Safely(run, ...) end
		end
	end

	-- context.Hook('GlobalFunction', run) works too
	function context.Hook(target, method, run)
		if run then
			hooksecurefunc(target, method, context.Guard(run))
		else
			hooksecurefunc(target, context.Guard(method))
		end
	end

	AddFades(context)
	AddText(context)
	AddControls(context)
	AddSideTabs(context)

	-- once until the skin goes off, then again
	function context.Once(frame, skin)
		if frame._buiGeneration == generation then return end
		skin(frame)
		frame._buiGeneration = generation
	end

	function context.SegmentTabs(tabSystem)
		context.Shell(tabSystem)
		SegmentTabs(tabSystem, context.Enabled)
	end

	function context.Chrome(frame, closeButton)
		context.FadeArt(frame)
		if frame.PortraitContainer then context.Fade(frame.PortraitContainer.portrait) end
		context.Shell(frame)
		if frame.TitleContainer then
			Skin.LeftTitle(frame)
		else
			context.Title(frame.TitleText)
		end
		context.Close(closeButton or frame.CloseButton)

		local maximize = frame.MaximizeMinimizeFrame or frame.MaximizeMinimize or frame.MaximizeMinimizeButton
		if not maximize then return end
		Skin.TipPageButton(maximize.MaximizeButton, 'expand')
		Skin.TipPageButton(maximize.MinimizeButton, 'condense')
	end
	context.Close = Skin.TipClose

	function context.Restore()
		generation = generation + 1
		context.Unfade()
		context.HideShells()
		context.ResetSideTabs()
		context.ShowOwned(false)
	end
	return context
end

local waitingWindows = {}
local isWatchingAddons = false

local function ApplyWindow(window)
	local frame = _G[window.name]
	if not frame or frame:IsForbidden() or not frame:IsShown() or not window.Enabled() then return end
	if not window.skinned then
		window.skinned = true
		if window.skin then Safely(window.skin, frame) end
	end
	if window.show then Safely(window.show, frame) end
end

local function InstallWindow(window)
	local frame = _G[window.name]
	if not frame then return false end
	waitingWindows[window] = nil
	window.installed = true
	if window.install then Safely(window.install, frame) end
	if window.enable and window.Enabled() then Safely(window.enable, frame) end
	frame:HookScript('OnShow', function() ApplyWindow(window) end)
	ApplyWindow(window)
	return true
end

local function InstallWaiting()
	for window in pairs(waitingWindows) do InstallWindow(window) end
	if next(waitingWindows) then return end
	isWatchingAddons = false
	BUI.Events:Unregister('ADDON_LOADED', 'Skin.Windows')
end

local function WatchWindow(window)
	if window.installed then
		if window.enable then Safely(window.enable, _G[window.name]) end
		ApplyWindow(window)
		return
	end
	if InstallWindow(window) then return end

	-- most of Blizzard's windows come with an addon that isn't loaded yet
	waitingWindows[window] = true
	if isWatchingAddons then return end
	isWatchingAddons = true
	BUI.Events:Register('ADDON_LOADED', 'Skin.Windows', InstallWaiting)
end

function Skin.Define(id, info)
	local context = NewContext(id, info)
	local windows, disablers = {}, {}
	local isActive = false

	function context.Window(name, window)
		window.name, window.Enabled = name, context.Enabled
		table.insert(windows, window)
	end

	function context.OnDisable(run)
		table.insert(disablers, run)
	end

	Skin.OnToggle(id, function(enabled)
		if enabled then
			isActive = true
			context.ShowOwned(true)
			for _, window in ipairs(windows) do WatchWindow(window) end
		elseif isActive then
			isActive = false
			context.Restore()
			for _, window in ipairs(windows) do window.skinned = false end
			for _, run in ipairs(disablers) do run() end
		end
	end)
	Skin.RegisterSkin(id, info)
	return context
end
