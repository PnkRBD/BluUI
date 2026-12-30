local BUILib = LibStub('BUILib')
local Theme = BUILib.Theme
local Motion = BUILib.Motion

local Widget = {}
BUILib.Widget = Widget

local WHITE = 'Interface\\Buttons\\WHITE8x8'
local ICON_ZOOM = 0.08
local NO_SETTINGS = {}

Widget.WHITE = WHITE
Widget.INPUT_RADIUS = 5
Widget.PANEL_INSET = 4
Widget.BACKDROP_BORDERLESS = { bgFile = WHITE, insets = { left = 0, right = 0, top = 0, bottom = 0 } }

-- a widget is a small table around a frame, anything it does not know itself goes to the frame
local WidgetMethods = {}
local WidgetMetatable = {}

function WidgetMetatable.__index(widget, key)
	local method = WidgetMethods[key]
	if method then return method end

	local frame = rawget(widget, 'frame')
	local value = frame and frame[key]
	if type(value) ~= 'function' then return value end

	local function CallOnFrame(_, ...)
		return value(frame, ...)
	end
	rawset(widget, key, CallOnFrame)
	return CallOnFrame
end

function Widget.Wrap(frame)
	return setmetatable({ frame = frame }, WidgetMetatable)
end

function Widget.Unwrap(widgetOrFrame)
	return type(widgetOrFrame) == 'table' and widgetOrFrame.frame or widgetOrFrame
end

function Widget.New(parent, frameType, look)
	local frame = CreateFrame(frameType, nil, Widget.Unwrap(parent), 'BackdropTemplate')
	if not look.raw then
		Widget.HairlineBackdrop(frame)
		frame:SetBackdropColor(unpack(look.bg))
		frame:SetBackdropBorderColor(unpack(look.border))
	end
	if look.size then frame:SetSize(unpack(look.size)) end
	return Widget.Wrap(frame)
end

function WidgetMethods:SetPoint(point, relativeTo, ...)
	self.frame:SetPoint(point, Widget.Unwrap(relativeTo), ...)
end

function WidgetMethods:SetParent(parent)
	self.frame:SetParent(Widget.Unwrap(parent))
end

function WidgetMethods:CreateText(settings)
	local text = self.frame:CreateFontString(nil, 'OVERLAY')
	text:SetShadowOffset(0, 0)
	BUILib.WriteFont(text, BUILib.Font, BUILib.FONT_SIZE, '')
	text:SetTextColor(unpack(Theme.text.primary))
	text:SetText(settings.text)
	return text
end

function WidgetMethods:CreateFill(layer, red, green, blue, alpha)
	local fill = self.frame:CreateTexture(nil, layer)
	fill:SetTexture(WHITE)
	fill:SetVertexColor(red, green, blue, alpha or 1)
	return fill
end

function WidgetMethods:SetupHoverBorder()
	local frame = self.frame

	local function SetHovered(hovered)
		if hovered then
			local red, green, blue = Theme.GetAccent()
			frame:SetBackdropBorderColor(red, green, blue, 1)
		else
			frame:SetBackdropBorderColor(unpack(Theme.border.input))
		end
	end

	frame:SetScript('OnEnter', function() SetHovered(true) end)
	frame:SetScript('OnLeave', function() SetHovered(false) end)
	return SetHovered
end

function Widget.EvenSize(size)
	return math.ceil(size / 2) * 2
end

local SNAP_TOLERANCE = 0.001

function Widget.SnapX(value, pixel)
	return math.ceil(value / pixel - 0.5 - SNAP_TOLERANCE) * pixel
end

function Widget.SnapY(value, pixel)
	return math.floor(value / pixel + 0.5 + SNAP_TOLERANCE) * pixel
end

function Widget.OnePixel(region)
	return PixelUtil.GetPixelToUIUnitFactor() / region:GetEffectiveScale()
end

-- centered text sits right on half a pixel and flips on rounding noise, this gets it off the fence
function Widget.PlaceOnPixels(frame, left, top)
	local pixel = Widget.OnePixel(frame)
	local nudge = 0.07 * pixel
	frame:ClearAllPoints()
	frame:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', Widget.SnapX(left, pixel) + nudge, Widget.SnapY(top, pixel) + nudge)
end

function Widget.PinToPixels(frame)
	local left, top = frame:GetLeft(), frame:GetTop()
	if not left or not top or issecretvalue(left) or issecretvalue(top) then return end
	Widget.PlaceOnPixels(frame, left, top)
end

-- everything in here is redone when the scale changes, that is what keeps the lines one pixel
local hairlines = setmetatable({}, { __mode = 'k' })
local pixelPoints = setmetatable({}, { __mode = 'k' })
-- only the ones that aren't one pixel
local thickness = setmetatable({}, { __mode = 'k' })

function Widget.KeepHairline(region, Apply)
	hairlines[region] = Apply
	Apply(region, Widget.OnePixel(region))
end

local function PlacePixelPoints(region, anchors)
	local pixel = Widget.OnePixel(region)
	for point, anchor in pairs(anchors) do
		region:SetPoint(point, anchor.relativeTo, anchor.relativePoint, anchor.x * pixel, anchor.y * pixel)
	end
end

function Widget.PixelPoint(region, point, relativeTo, relativePoint, x, y)
	local anchors = pixelPoints[region] or {}
	pixelPoints[region] = anchors
	anchors[point] = {
		relativeTo = relativeTo or region:GetParent(),
		relativePoint = relativePoint or point,
		x = x,
		y = y,
	}
	PlacePixelPoints(region, anchors)
end

function Widget.RefreshHairlines()
	for region, Apply in pairs(hairlines) do Apply(region, Widget.OnePixel(region)) end
	for region, anchors in pairs(pixelPoints) do PlacePixelPoints(region, anchors) end
end

local scaleWatcher = CreateFrame('Frame')
scaleWatcher:RegisterEvent('UI_SCALE_CHANGED')
scaleWatcher:RegisterEvent('DISPLAY_SIZE_CHANGED')
scaleWatcher:SetScript('OnEvent', Widget.RefreshHairlines)

local function SetPixelHeight(region, pixel)
	region:SetHeight(pixel * (thickness[region] or 1))
end

local function SetPixelWidth(region, pixel)
	region:SetWidth(pixel * (thickness[region] or 1))
end

function Widget.HairlineHeight(region, pixels)
	thickness[region] = pixels
	Widget.KeepHairline(region, SetPixelHeight)
end

function Widget.HairlineWidth(region, pixels)
	thickness[region] = pixels
	Widget.KeepHairline(region, SetPixelWidth)
end

-- one dot in the picture is one on the screen, a picture the game has to shrink turns to mush
function Widget.SharpPicture(parent, path, side, layer)
	local picture = parent:CreateTexture(nil, layer or 'ARTWORK')
	-- Pixel.lua turns snapping off for everything else
	picture.pixelSnapKept = true
	picture:SetTexture(path)
	Widget.KeepHairline(picture, function(_, pixel)
		local size = side * pixel * math.max(1, math.round(1 / pixel))
		picture:SetSize(size, size)
	end)
	return picture
end

-- all of them are 32 by 32 with the icon in the middle, drawn at the size you see it
function Widget.SharpIcon(parent, name, layer)
	return Widget.SharpPicture(parent, BUILib.GetLibMedia([[sharp\]] .. name), 32, layer)
end

local boxBackdrops = {}
local edgeBackdrops = {}

local function BoxBackdrop(pixel)
	local backdrop = boxBackdrops[pixel] or {
		bgFile = WHITE,
		edgeFile = WHITE,
		edgeSize = pixel,
		insets = { left = pixel, right = pixel, top = pixel, bottom = pixel },
		hairline = true,
	}
	boxBackdrops[pixel] = backdrop
	return backdrop
end

local function EdgeBackdrop(pixel)
	local backdrop = edgeBackdrops[pixel] or { edgeFile = WHITE, edgeSize = pixel, hairline = true }
	edgeBackdrops[pixel] = backdrop
	return backdrop
end

-- leaves a frame alone when somebody gave it another backdrop or took ours off
local function SetHairlineBackdrop(frame, backdrop)
	local current = frame.backdropInfo
	if current == backdrop or current and not current.hairline then return end
	if not current and frame._buiHairlineBackdrop then return end
	frame._buiHairlineBackdrop = true

	local red, green, blue, alpha = frame:GetBackdropColor()
	local edgeRed, edgeGreen, edgeBlue, edgeAlpha = frame:GetBackdropBorderColor()
	frame:SetBackdrop(backdrop)
	if red then frame:SetBackdropColor(red, green, blue, alpha) end
	if edgeRed then frame:SetBackdropBorderColor(edgeRed, edgeGreen, edgeBlue, edgeAlpha) end
end

local function ApplyBox(frame, pixel)
	SetHairlineBackdrop(frame, BoxBackdrop(pixel))
end

local function ApplyEdge(frame, pixel)
	SetHairlineBackdrop(frame, EdgeBackdrop(pixel))
end

function Widget.HairlineBackdrop(frame)
	Widget.KeepHairline(frame, ApplyBox)
end

function Widget.HairlineEdge(frame)
	Widget.KeepHairline(frame, ApplyEdge)
end

function Widget.MatchScale(frame, host)
	local scale = host:GetEffectiveScale() / frame:GetParent():GetEffectiveScale()
	if frame:GetScale() == scale then return end
	frame:SetScale(scale)
	Widget.RefreshHairlines()
end

local STRATA_ORDER = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

function Widget.LiftAbove(frame, host)
	local strata, level = BUILib.GetPopupStrata(), BUILib.GetPopupLevel()
	if host then
		local hostStrata, hostLevel = host:GetFrameStrata(), host:GetFrameLevel()
		if STRATA_ORDER[hostStrata] > STRATA_ORDER[strata] or hostStrata == strata and hostLevel >= level then
			strata, level = hostStrata, hostLevel
		end
	end
	frame:SetFrameStrata(strata)
	frame:SetFrameLevel(level + 50)
end

function Widget.StripColorCodes(text)
	return (text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', ''))
end

local MENU_FADE = 0.12

function Widget.ShowMenuAnimated(menu)
	menu:Show()
	Motion.To(menu, 'alpha', 1, MENU_FADE, { from = 0 })
end

function Widget.HideMenuAnimated(menu)
	if not menu:IsShown() then return end
	Motion.To(menu, 'alpha', 0, MENU_FADE, { onComplete = menu.Hide })
end

function Widget.AnchorMoved(anchor, top)
	if not anchor or not top then return false end
	local now = anchor:GetTop()
	return not now or math.abs(now - top) > 0.5
end

-- the ring pictures are 48 wide with one empty pixel around them
local RING_SIZE = 48

local function Mirrored(near, far, mirror)
	if mirror then return 1 - far, 1 - near end
	return near, far
end

local function RectPiece(frame, pieces, path, layer, subLayer)
	local piece = frame:CreateTexture(nil, layer, nil, subLayer)
	piece:SetTexture(path)
	piece:SetSnapToPixelGrid(false)
	piece:SetTexelSnappingBias(0)
	table.insert(pieces, piece)
	return piece
end

-- nine pieces: four corners, top, bottom, left, right, middle. PaintGradientRect counts on that order
function Widget.DrawRoundedRect(frame, radius, color, layer, subLayer, inset)
	local corner = radius + 2
	local pieces = { radius = radius, corner = corner, inset = inset }
	local ring = BUILib.GetLibMedia('ring' .. radius)

	local function Corner(point, right, bottom)
		local piece = RectPiece(frame, pieces, ring, layer, subLayer)
		local x1, x2 = Mirrored(1 / RING_SIZE, (1 + corner) / RING_SIZE, right)
		local y1, y2 = Mirrored(1 / RING_SIZE, (1 + corner) / RING_SIZE, bottom)
		piece:SetTexCoord(x1, x2, y1, y2)
		piece:SetSize(corner, corner)
		piece:SetPoint(point, right and -inset or inset, bottom and inset or -inset)
	end

	Corner('TOPLEFT', false, false)
	Corner('TOPRIGHT', true, false)
	Corner('BOTTOMLEFT', false, true)
	Corner('BOTTOMRIGHT', true, true)

	local start, finish = corner / RING_SIZE, 1 - corner / RING_SIZE
	local past = inset + corner

	local function Row(from, to, bottom)
		local piece = RectPiece(frame, pieces, ring, layer, subLayer)
		local y = bottom and inset or -inset
		piece:SetTexCoord(start, finish, Mirrored(1 / RING_SIZE, (1 + radius) / RING_SIZE, bottom))
		piece:SetHeight(radius)
		piece:SetPoint(from, past, y)
		piece:SetPoint(to, -past, y)
	end

	local function Column(from, to, right)
		local piece = RectPiece(frame, pieces, ring, layer, subLayer)
		local x = right and -inset or inset
		local x1, x2 = Mirrored(1 / RING_SIZE, (1 + radius) / RING_SIZE, right)
		piece:SetTexCoord(x1, x2, start, finish)
		piece:SetWidth(radius)
		piece:SetPoint(from, x, -past)
		piece:SetPoint(to, x, past)
	end

	Row('TOPLEFT', 'TOPRIGHT', false)
	Row('BOTTOMLEFT', 'BOTTOMRIGHT', true)
	Column('TOPLEFT', 'BOTTOMLEFT', false)
	Column('TOPRIGHT', 'BOTTOMRIGHT', true)

	local middle = RectPiece(frame, pieces, WHITE, layer, subLayer)
	middle:SetPoint('TOPLEFT', inset + radius, -(inset + radius))
	middle:SetPoint('BOTTOMRIGHT', -(inset + radius), inset + radius)

	Widget.SetRectColor(pieces, unpack(color))
	return pieces
end

function Widget.SetRectColor(pieces, red, green, blue, alpha)
	for _, piece in ipairs(pieces) do piece:SetVertexColor(red, green, blue, alpha or 1) end
end

-- the game copies these two when they are handed over, so every piece can share them
local gradientStart = CreateColor(0, 0, 0, 1)
local gradientEnd = CreateColor(0, 0, 0, 1)

local function Blend(color, from, to, fraction)
	color:SetRGBA(
		math.lerp(from[1], to[1], fraction),
		math.lerp(from[2], to[2], fraction),
		math.lerp(from[3], to[3], fraction),
		math.lerp(from[4] or 1, to[4] or 1, fraction)
	)
end

function Widget.PaintGradientRect(frame, pieces, from, to)
	local width = frame:GetWidth() - pieces.inset * 2
	local corner, radius = pieces.corner / width, pieces.radius / width

	local function Shade(index, start, finish)
		Blend(gradientStart, from, to, start)
		Blend(gradientEnd, from, to, finish)
		pieces[index]:SetGradient('HORIZONTAL', gradientStart, gradientEnd)
	end

	Shade(1, 0, corner)
	Shade(2, 1 - corner, 1)
	Shade(3, 0, corner)
	Shade(4, 1 - corner, 1)
	Shade(5, corner, 1 - corner)
	Shade(6, corner, 1 - corner)
	Shade(7, 0, radius)
	Shade(8, 1 - radius, 1)
	Shade(9, radius, 1 - radius)
end

local function RoundShape(frame, kind, radius, color, layer, subLayer, inset)
	local margin = radius + 2
	local shape = frame:CreateTexture(nil, layer, nil, subLayer)
	shape:SetTexture(BUILib.GetLibMedia(kind .. radius))
	shape:SetTextureSliceMargins(margin, margin, margin, margin)
	shape:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
	shape:SetVertexColor(unpack(color))
	shape:SetSnapToPixelGrid(false)
	shape:SetTexelSnappingBias(0)
	shape:SetPoint('TOPLEFT', inset, -inset)
	shape:SetPoint('BOTTOMRIGHT', -inset, inset)
	return shape
end

function Widget.DrawCardShape(frame, radius, fillColor, edgeColor, layer, subLayer, inset)
	local fill = RoundShape(frame, 'round', radius, fillColor, layer, subLayer, inset)
	local edge = RoundShape(frame, 'outline', radius, edgeColor, layer, subLayer + 1, inset)
	return fill, edge
end

function Widget.DrawOutline(frame, radius, color, layer, subLayer)
	return RoundShape(frame, 'outline', radius, color, layer, subLayer, 0)
end

function Widget.RoundedInput(frame)
	local _, edge = Widget.DrawCardShape(frame, Widget.INPUT_RADIUS, Theme.bg.input, Theme.border.input, 'BACKGROUND', 0, 0)

	return function(highlighted)
		if highlighted then
			local red, green, blue = Theme.GetAccent()
			edge:SetVertexColor(red, green, blue, 1)
		else
			edge:SetVertexColor(unpack(Theme.border.input))
		end
	end
end

-- four lines that take a color like one texture
local SquareEdge = {}

function SquareEdge:SetVertexColor(red, green, blue, alpha)
	for _, line in ipairs(self) do line:SetVertexColor(red, green, blue, alpha or 1) end
end

local function WhiteTexture(frame, layer, subLayer)
	local texture = frame:CreateTexture(nil, layer, nil, subLayer)
	texture:SetTexture(WHITE)
	return texture
end

function Widget.DrawSquareShape(frame, fillColor, edgeColor, layer, subLayer, thickness)
	local fill = WhiteTexture(frame, layer, subLayer)
	fill:SetAllPoints()
	fill:SetVertexColor(unpack(fillColor))

	local top = WhiteTexture(frame, layer, subLayer + 1)
	top:SetPoint('TOPLEFT')
	top:SetPoint('TOPRIGHT')
	top:SetHeight(thickness)

	local bottom = WhiteTexture(frame, layer, subLayer + 1)
	bottom:SetPoint('BOTTOMLEFT')
	bottom:SetPoint('BOTTOMRIGHT')
	bottom:SetHeight(thickness)

	local left = WhiteTexture(frame, layer, subLayer + 1)
	left:SetPoint('TOPLEFT', 0, -thickness)
	left:SetPoint('BOTTOMLEFT', 0, thickness)
	left:SetWidth(thickness)

	local right = WhiteTexture(frame, layer, subLayer + 1)
	right:SetPoint('TOPRIGHT', 0, -thickness)
	right:SetPoint('BOTTOMRIGHT', 0, thickness)
	right:SetWidth(thickness)

	local edge = { top, bottom, left, right, SetVertexColor = SquareEdge.SetVertexColor }
	edge:SetVertexColor(unpack(edgeColor))
	return fill, edge
end

function Widget.Create(parent, red, green, blue, alpha)
	local texture = WhiteTexture(Widget.Unwrap(parent), 'ARTWORK')
	texture:SetVertexColor(red, green, blue, alpha)
	return texture
end

function Widget.CreateAccent(parent)
	local line = Widget.Create(parent, Theme.GetAccent())
	Theme.RegisterAccentElement(line, line.SetVertexColor)
	return line
end

function Widget.Icon(parent, texture, size)
	local box = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	box:SetSize(size + 2, size + 2)
	Widget.HairlineBackdrop(box)
	box:SetBackdropColor(0, 0, 0, 1)
	box:SetBackdropBorderColor(0, 0, 0, 1)

	local icon = box:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(size, size)
	icon:SetPoint('CENTER')
	icon:SetTexture(texture or 'Interface\\Icons\\INV_Misc_QuestionMark')
	icon:SetTexCoord(ICON_ZOOM, 1 - ICON_ZOOM, ICON_ZOOM, 1 - ICON_ZOOM)
	return box
end

local TIP = { width = 260, rowsWidth = 140, paddingX = 10, paddingY = 8, gap = 6, titleHeight = 24, rowHeight = 16, spaceHeight = 6, columnGap = 24 }

local TIP_SIDES = {
	TOP = { 'BOTTOM', 'TOP', 0, 1 },
	BOTTOM = { 'TOP', 'BOTTOM', 0, -1 },
	LEFT = { 'RIGHT', 'LEFT', -1, 0 },
	RIGHT = { 'LEFT', 'RIGHT', 1, 0 },
}

local tip
local tipRows = {}

local function TipColor(window, role)
	if window then return window:Color(role) end
	return BUILib.themeColor(role)
end

local function TipText(size)
	local text = tip:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(text, BUILib.Font, size, '')
	return text
end

local function TipFade(from, to, duration, smoothing)
	local fade = tip:CreateAnimationGroup()
	local alpha = fade:CreateAnimation('Alpha')
	alpha:SetFromAlpha(from)
	alpha:SetToAlpha(to)
	alpha:SetDuration(duration)
	alpha:SetSmoothing(smoothing)
	return fade
end

local function BuildTip()
	tip = CreateFrame('Frame', nil, UIParent)
	BUILib.Float(tip)
	tip:Hide()
	tip:SetFrameStrata('TOOLTIP')
	tip:SetClampedToScreen(true)
	tip:SetSize(TIP.width, 30)
	tip.fill, tip.edge = Widget.DrawCardShape(tip, 6, Theme.text.primary, Theme.text.primary, 'BACKGROUND', -8, 0)

	tip.label = TipText(11)
	tip.label:SetPoint('TOPLEFT', TIP.paddingX, -TIP.paddingY)
	tip.label:SetPoint('TOPRIGHT', -TIP.paddingX, -TIP.paddingY)
	tip.label:SetWordWrap(true)
	tip.label:SetSpacing(2)

	local lineY = -(TIP.paddingY + TIP.titleHeight - 6)
	tip.title = TipText(12)
	tip.title:SetPoint('TOPLEFT', TIP.paddingX, -TIP.paddingY)
	tip.titleLine = tip:CreateTexture(nil, 'BORDER')
	tip.titleLine:SetPoint('TOPLEFT', TIP.paddingX, lineY)
	tip.titleLine:SetPoint('TOPRIGHT', -TIP.paddingX, lineY)
	Widget.HairlineHeight(tip.titleLine)

	tip.fadeIn = TipFade(0, 1, 0.12, 'OUT')
	tip.fadeIn:SetScript('OnFinished', function() tip:SetAlpha(1) end)
	tip.fadeOut = TipFade(1, 0, 0.1, 'IN')
	tip.fadeOut:SetScript('OnFinished', function()
		tip:SetAlpha(0)
		tip:Hide()
	end)
end

local function TipRow(index)
	local row = tipRows[index]
	if not row then
		row = { left = TipText(11), right = TipText(11) }
		row.left:SetJustifyH('LEFT')
		row.right:SetJustifyH('RIGHT')
		tipRows[index] = row
	end
	row.left:Show()
	row.right:Show()
	return row
end

local function HideTipRows(first)
	for index = first, #tipRows do
		tipRows[index].left:Hide()
		tipRows[index].right:Hide()
	end
end

-- shown but see-through while the text gets measured
local function OpenTip()
	if not tip then BuildTip() end
	tip.fadeOut:Stop()
	tip:SetAlpha(0)
	tip:Show()
end

local function PlaceTip(owner, settings)
	tip.fill:SetVertexColor(TipColor(settings.window, 'page'))
	tip.edge:SetVertexColor(TipColor(settings.window, 'edge'))
	Widget.MatchScale(tip, owner)

	local point, ownerPoint, x, y = unpack(TIP_SIDES[settings.anchor or 'TOP'])
	local gap = settings.gap or TIP.gap
	tip:ClearAllPoints()
	tip:SetPoint(point, owner, ownerPoint, x * gap, y * gap)
	Widget.PinToPixels(tip)

	tip:Raise()
	tip.fadeIn:Stop()
	tip.fadeIn:Play()
end

function Widget.ShowTip(owner, text, settings)
	if not text or text == '' then return end
	settings = settings or NO_SETTINGS

	OpenTip()
	tip.title:Hide()
	tip.titleLine:Hide()
	HideTipRows(1)

	tip.label:SetText(text)
	tip.label:SetTextColor(TipColor(settings.window, 'text'))
	tip:SetWidth(math.min(math.ceil(tip.label:GetStringWidth()) + TIP.paddingX * 2, TIP.width))
	tip:SetHeight(math.ceil(tip.label:GetStringHeight()) + TIP.paddingY * 2)
	PlaceTip(owner, settings)
end

local function PaintCell(cell, text, color, window, role)
	cell:SetText(text or '')
	if color then
		cell:SetTextColor(color[1], color[2], color[3])
	else
		cell:SetTextColor(TipColor(window, role))
	end
end

local function PlaceTipRow(index, line, window, y)
	local row = TipRow(index)
	row.left:SetPoint('TOPLEFT', TIP.paddingX, -y)
	row.right:SetPoint('TOPRIGHT', -TIP.paddingX, -y)
	PaintCell(row.left, line.left, line.leftColor, window, 'muted')
	PaintCell(row.right, line.right, line.rightColor, window, 'text')
	return row.left:GetStringWidth() + TIP.columnGap + row.right:GetStringWidth()
end

function Widget.ShowTipRows(owner, title, lines, settings)
	local window = settings.window
	local hasTitle = title ~= ''

	OpenTip()
	tip.label:SetText('')
	tip.title:SetText(title)
	tip.title:SetTextColor(TipColor(window, 'text'))
	tip.title:SetShown(hasTitle)
	tip.titleLine:SetColorTexture(TipColor(window, 'cardEdge'))
	tip.titleLine:SetShown(hasTitle)

	local width = tip.title:GetStringWidth()
	local y = TIP.paddingY + (hasTitle and TIP.titleHeight or 0)
	local used = 0
	for _, line in ipairs(lines) do
		if line.space then
			y = y + TIP.spaceHeight
		else
			used = used + 1
			width = math.max(width, PlaceTipRow(used, line, window, y))
			y = y + TIP.rowHeight
		end
	end
	HideTipRows(used + 1)

	tip:SetSize(math.max(TIP.rowsWidth, math.ceil(width) + TIP.paddingX * 2), y + TIP.paddingY)
	PlaceTip(owner, settings)
end

function Widget.HideTip()
	if not tip or not tip:IsShown() then return end
	tip.fadeIn:Stop()
	tip.fadeOut:Stop()
	tip.fadeOut:Play()
end

function Widget.Tooltip(frame, text)
	if not text then return end
	frame:HookScript('OnEnter', function() Widget.ShowTip(frame, text) end)
	frame:HookScript('OnLeave', Widget.HideTip)
end

local function MeasureScroll(bar)
	bar.range = math.floor(math.max(0, bar.child:GetHeight() - bar.scrollFrame:GetHeight()))
end

local function PlaceThumb(bar, offset)
	local trackHeight = bar.track:GetHeight()
	if bar.range <= 0 or trackHeight <= 0 then return end

	local viewHeight = bar.scrollFrame:GetHeight()
	local height = math.floor(trackHeight * viewHeight / (viewHeight + bar.range))
	height = math.max(20, math.min(trackHeight - 4, height))
	bar.thumb:SetHeight(height)
	bar.thumb:ClearAllPoints()
	bar.thumb:SetPoint('TOP', bar.track, 'TOP', 0, -math.round(offset / bar.range * (trackHeight - height)))
end

local function SetScroll(bar, value)
	local offset = math.clamp(math.round(value), 0, bar.range)
	bar.scrollFrame:SetVerticalScroll(offset)
	PlaceThumb(bar, offset)
end

local function StopScroll(bar)
	bar.target = nil
	bar.mover:Hide()
	MeasureScroll(bar)
end

local function RefreshScroll(bar)
	MeasureScroll(bar)
	local needed = bar.range > 0
	if needed ~= bar.shown then
		bar.shown = needed
		bar.track:SetShown(needed)
		bar.thumb:SetShown(needed)
		if bar.onShow then bar.onShow(needed) end
	end
	SetScroll(bar, bar.scrollFrame:GetVerticalScroll())
end

local function GlideScroll(bar, elapsed)
	if not bar.target then return bar.mover:Hide() end
	MeasureScroll(bar)
	bar.target = math.clamp(bar.target, 0, bar.range)

	local current = bar.scrollFrame:GetVerticalScroll()
	local distance = bar.target - current
	if math.abs(distance) < 1 then
		SetScroll(bar, bar.target)
		return StopScroll(bar)
	end

	local step = distance * (1 - math.exp(-elapsed * 16))
	if math.abs(step) < 1 then step = distance > 0 and 1 or -1 end
	SetScroll(bar, current + step)
end

-- closed halfway through, so just be there the next time it opens
local function FinishScroll(bar)
	if not bar.target then return end
	MeasureScroll(bar)
	SetScroll(bar, bar.target)
	bar.target = nil
end

local function WheelScroll(bar, delta)
	MeasureScroll(bar)
	if bar.range <= 0 then return end
	local from = bar.target or bar.scrollFrame:GetVerticalScroll()
	bar.target = math.clamp(math.round(from - delta * bar.step), 0, bar.range)
	bar.mover:Show()
end

local function CursorY(bar)
	local _, y = GetCursorPosition()
	return y / bar.track:GetEffectiveScale()
end

local function MakeDraggable(bar)
	local track, thumb = bar.track, bar.thumb
	local grabbedAt, scrolledAt

	local function Drag()
		local travel = track:GetHeight() - thumb:GetHeight()
		if travel <= 0 then return end
		SetScroll(bar, scrolledAt + (grabbedAt - CursorY(bar)) / travel * bar.range)
	end

	thumb:SetScript('OnMouseDown', function(_, button)
		if button ~= 'LeftButton' then return end
		StopScroll(bar)
		grabbedAt = CursorY(bar)
		scrolledAt = bar.scrollFrame:GetVerticalScroll()
		thumb:SetScript('OnUpdate', Drag)
	end)
	thumb:SetScript('OnMouseUp', function() thumb:SetScript('OnUpdate', nil) end)

	track:EnableMouse(true)
	track:SetScript('OnMouseDown', function(_, button)
		if button ~= 'LeftButton' then return end
		StopScroll(bar)
		if bar.range <= 0 then return end
		SetScroll(bar, (track:GetTop() - CursorY(bar)) / track:GetHeight() * bar.range)
	end)
end

function Widget.ScrollLogic(scrollFrame, child, track, thumb, settings)
	local bar = {
		scrollFrame = scrollFrame,
		child = child,
		track = track,
		thumb = thumb,
		step = settings.step or 40,
		onShow = settings.onShow,
		range = 0,
		shown = false,
	}

	bar.mover = CreateFrame('Frame', nil, scrollFrame)
	bar.mover:Hide()
	bar.mover:SetScript('OnUpdate', function(_, elapsed) GlideScroll(bar, elapsed) end)
	bar.mover:SetScript('OnHide', function() FinishScroll(bar) end)

	if settings.draggable then MakeDraggable(bar) end

	return {
		UpdateThumb = function() RefreshScroll(bar) end,
		DoScroll = function(delta) WheelScroll(bar, delta) end,
		Stop = function() StopScroll(bar) end,
		ScrollTo = function(value)
			StopScroll(bar)
			SetScroll(bar, value)
		end,
	}
end

function Widget.ScrollBar(parent, scrollFrame, child, thumbWidth)
	local track = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	track:SetPoint('TOPRIGHT', -4, -4)
	track:SetPoint('BOTTOMRIGHT', -4, 4)
	track:SetWidth(8)
	track:SetBackdrop(Widget.BACKDROP_BORDERLESS)
	track:SetBackdropColor(unpack(Theme.scrollbar.track))
	track:Hide()

	local thumb = Widget.New(parent, 'Frame', {
		bg = Theme.scrollbar.thumb,
		border = Theme.scrollbar.border,
		size = { thumbWidth, 40 },
	}).frame
	thumb:SetPoint('TOP', track, 'TOP', 0, 0)
	thumb:SetFrameLevel(track:GetFrameLevel() + 5)
	thumb:EnableMouse(true)
	thumb:Hide()
	thumb:SetScript('OnEnter', function() thumb:SetBackdropColor(unpack(Theme.scrollbar.thumbHover)) end)
	thumb:SetScript('OnLeave', function() thumb:SetBackdropColor(unpack(Theme.scrollbar.thumb)) end)

	return Widget.ScrollLogic(scrollFrame, child, track, thumb, { draggable = true }), thumb
end
