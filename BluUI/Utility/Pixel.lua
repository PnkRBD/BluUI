-- Pixel perfect code used with permission from Simpy @ ElvUI. If you have questions, please PM pinkrbd on Discord!
local _, BUI = ...

local floor, abs = math.floor, math.abs

local Pixel = {}
BUI.Pixel = Pixel

local SCREEN_HEIGHT = 768
local WHOLE_PIXEL_TOLERANCE = 1e-6
local WALL_REACH = 6
local WHITE = BUI.C.FALLBACK_TEXTURE
local SNAPPING_METHODS = { 'SetStatusBarTexture', 'SetColorTexture', 'SetVertexColor', 'CreateTexture', 'SetTexCoord', 'SetTexture' }

local _, screenPixels = GetPhysicalScreenSize()
local perfectScale = SCREEN_HEIGHT / screenPixels
local pixelUnit = 1
local scaleListeners = {}

-- true when something changed
function Pixel.Sync()
	local _, pixels = GetPhysicalScreenSize()
	local newScale = SCREEN_HEIGHT / pixels
	local newUnit = newScale / BUI.AppliedUIScale()
	if pixels == screenPixels and newUnit == pixelUnit then return false end

	screenPixels, perfectScale, pixelUnit = pixels, newScale, newUnit
	return true
end

function Pixel.PerfectScale()
	return perfectScale
end

function Pixel.OnScaleChange(key, callback)
	scaleListeners[key] = callback
end

function Pixel.ToPixels(value)
	return value / pixelUnit
end

function Pixel.FromPixels(pixels)
	return pixels * pixelUnit
end

-- down to a whole pixel, Snap goes to the closest one
function Pixel.Scale(value)
	local unit = pixelUnit
	if value == 0 or unit == 1 then return value end
	local pixels = value / unit
	local whole = floor(pixels + 0.5)
	if abs(pixels - whole) < WHOLE_PIXEL_TOLERANCE then return whole * unit end
	local step = unit > 1 and unit or -unit
	return value - value % (value < 0 and step or -step)
end

function Pixel.Snap(value)
	return floor(value / pixelUnit + 0.5) * pixelUnit
end

function Pixel.ScaleFor(region, value)
	if value == 0 then return 0 end
	local scale = region:GetEffectiveScale()
	if issecretvalue(scale) or scale <= 0 then return Pixel.Scale(value) end
	return floor(value / pixelUnit + 0.5) * perfectScale / scale
end

function Pixel.ScaleEven(value)
	return floor(value / pixelUnit / 2) * 2 * pixelUnit
end

function Pixel.ClampBorder(thickness)
	return math.max(1, floor(thickness))
end

function Pixel.PixelSize(pixels)
	return Pixel.ClampBorder(pixels) * pixelUnit
end

function Pixel.PixelSizeFor(frame, pixels)
	return Pixel.ClampBorder(pixels) * perfectScale / frame:GetEffectiveScale()
end

-- anything this close to the edge of the screen ends up one pixel from it, or as many as its slider says
function Pixel.OffTheWall(start, size, screen, lowGap, highGap)
	local reach = Pixel.PixelSize(WALL_REACH)
	if start < reach then return Pixel.FromPixels(lowGap or 1) end
	if start + size > screen - reach then return screen - size - Pixel.FromPixels(highGap or 1) end
	return start
end

-- how many pixels it is from both edges, nil when it isn't near that one
function Pixel.WallGaps(start, size, screen)
	local function Gap(distance)
		local pixels = math.max(floor(Pixel.ToPixels(distance) + 0.5), 0)
		return pixels <= WALL_REACH and pixels or nil
	end
	return Gap(start), Gap(screen - start - size)
end

-- somebody turned snapping back on, so the next change turns it off again
local function OnSnapSet(object, snap)
	if not issecrettable(object) and not object:IsForbidden() and object.pixelSnapOff and snap then
		object.pixelSnapOff = nil
	end
end

local function TurnOffSnap(texture)
	texture:SetSnapToPixelGrid(false)
	texture:SetTexelSnappingBias(0)
end

local function StopSnap(object)
	if issecrettable(object) or object:IsForbidden() or object.pixelSnapOff or object.pixelSnapKept then return end
	if object.SetSnapToPixelGrid then
		TurnOffSnap(object)
	elseif object.GetStatusBarTexture then
		local texture = object:GetStatusBarTexture()
		if type(texture) == 'table' and texture.SetSnapToPixelGrid then TurnOffSnap(texture) end
	end
	object.pixelSnapOff = true
end

function Pixel.KeepSnap(texture)
	texture.pixelSnapKept = true
	texture:SetSnapToPixelGrid(true)
end

local function HookSnapping(widget)
	local methods = getmetatable(widget).__index
	if rawget(methods, 'pixelSnapHooked') then return end
	methods.pixelSnapHooked = true

	if methods.SetSnapToPixelGrid then hooksecurefunc(methods, 'SetSnapToPixelGrid', OnSnapSet) end
	for _, name in ipairs(SNAPPING_METHODS) do
		if methods[name] then hooksecurefunc(methods, name, StopSnap) end
	end
end

local function HookEveryWidget()
	local probe = CreateFrame('Frame')
	HookSnapping(probe)
	HookSnapping(probe:CreateTexture())
	HookSnapping(probe:CreateFontString())
	HookSnapping(probe:CreateMaskTexture())
	HookSnapping(GameFontNormal)
	HookSnapping(CreateFrame('ScrollFrame'))

	local hooked = { Frame = true }
	local widget = EnumerateFrames()
	while widget do
		local kind = widget:GetObjectType()
		if not hooked[kind] and not widget:IsForbidden() then
			HookSnapping(widget)
			hooked[kind] = true
		end
		widget = EnumerateFrames(widget)
	end
end

local function SnapSize(region, width, height)
	region:SetSize(Pixel.Scale(width), Pixel.Scale(height or width))
end

local function AddSnapSize()
	local frame = CreateFrame('Frame')
	local widgets = {
		frame, CreateFrame('Button'), CreateFrame('StatusBar'),
		frame:CreateTexture(), frame:CreateMaskTexture(), frame:CreateFontString(),
	}
	for _, widget in ipairs(widgets) do getmetatable(widget).__index.SnapSize = SnapSize end
end

-- frame to border size in pixels, for when the scale changes
local bordered = setmetatable({}, { __mode = 'k' })
local filled = setmetatable({}, { __mode = 'k' })
local borderBackdrops, filledBackdrops = {}, {}

local function BorderBackdrop(edge)
	borderBackdrops[edge] = borderBackdrops[edge] or { edgeFile = WHITE, edgeSize = edge }
	return borderBackdrops[edge]
end

local function FilledBackdrop(edge)
	filledBackdrops[edge] = filledBackdrops[edge] or { bgFile = WHITE, edgeFile = WHITE, edgeSize = edge }
	return filledBackdrops[edge]
end

local function SetEdge(frame, Backdrop, pixels)
	if not frame.SetBackdrop then
		Mixin(frame, BackdropTemplateMixin)
		frame:HookScript('OnSizeChanged', BackdropTemplateMixin.OnBackdropSizeChanged)
	end

	local edge = Pixel.PixelSizeFor(frame, pixels)
	if frame.pixelEdge == edge and frame.backdropInfo then return end
	frame.pixelEdge = edge
	frame:SetBackdrop(Backdrop(edge))
end

function Pixel.SetTemplate(frame, red, green, blue, alpha, borderRed, borderGreen, borderBlue, borderAlpha, borderSize)
	borderSize = borderSize or 1
	filled[frame] = borderSize
	SetEdge(frame, FilledBackdrop, borderSize)
	frame:SetBackdropColor(red, green, blue, alpha or 0.8)
	frame:SetBackdropBorderColor(borderRed or 0, borderGreen or 0, borderBlue or 0, borderAlpha or 1)
end

function Pixel.ApplyBorder(frame, thickness, red, green, blue, alpha)
	thickness = thickness or 1
	bordered[frame] = thickness
	SetEdge(frame, BorderBackdrop, thickness)
	frame.pixelColor = frame.pixelColor or {}
	Pixel.SetBorderColor(frame, red or 0, green or 0, blue or 0, alpha or 1)
end

local function RefitEdge(frame, pixels, Backdrop)
	local edge = Pixel.PixelSizeFor(frame, pixels)
	-- only while it still wears the backdrop we gave it
	if frame.pixelEdge == edge or frame.backdropInfo ~= Backdrop(frame.pixelEdge) then return end

	frame.pixelEdge = edge
	local red, green, blue, alpha = frame:GetBackdropColor()
	local borderRed, borderGreen, borderBlue, borderAlpha = frame:GetBackdropBorderColor()
	frame:SetBackdrop(Backdrop(edge))
	if Backdrop == FilledBackdrop then frame:SetBackdropColor(red, green, blue, alpha) end
	frame:SetBackdropBorderColor(borderRed, borderGreen, borderBlue, borderAlpha)
end

function Pixel.RefreshBorders()
	for frame, pixels in pairs(bordered) do RefitEdge(frame, pixels, BorderBackdrop) end
	for frame, pixels in pairs(filled) do RefitEdge(frame, pixels, FilledBackdrop) end
end

function Pixel.SetScale(frame, scale)
	if frame:GetScale() == scale then return end
	frame:SetScale(scale)
	Pixel.RefreshBorders()
end

function Pixel.GetBorderSize(frame)
	return frame.pixelEdge or Pixel.PixelSize(1)
end

function Pixel.SetBorderColor(frame, red, green, blue, alpha)
	if not frame.SetBackdropBorderColor then return end
	frame:SetBackdropBorderColor(red, green, blue, alpha)
	local color = frame.pixelColor
	if color then color[1], color[2], color[3], color[4] = red, green, blue, alpha end
end

function Pixel.HideBorder(frame)
	if frame.SetBackdropBorderColor then frame:SetBackdropBorderColor(0, 0, 0, 0) end
end

local BLACK = { 0, 0, 0, 1 }

function Pixel.ShowBorder(frame)
	if not frame.SetBackdropBorderColor then return end
	local color = frame.pixelColor or BLACK
	frame:SetBackdropBorderColor(color[1], color[2], color[3], color[4] or 1)
end

function Pixel.SetBackgroundColor(frame, red, green, blue, alpha)
	frame:SetBackdropColor(red, green, blue, alpha)
end

local fontRegions = setmetatable({}, { __mode = 'k' })
local htmlFonts = setmetatable({}, { __mode = 'k' })

local function HasShadow(region)
	if not region.GetShadowOffset then return false end
	local offsetX, offsetY = region:GetShadowOffset()
	if (offsetX or 0) == 0 and (offsetY or 0) == 0 then return false end
	local _, _, _, alpha = region:GetShadowColor()
	return (alpha or 0) > 0
end

-- quest text fades in letter by letter and slug breaks that
local function CanSlug(region)
	local canSlug = fontRegions[region]
	if canSlug == nil then
		canSlug = not region.GetFontObject or region:GetFontObject() ~= _G.QuestFont
		fontRegions[region] = canSlug
	end
	return canSlug
end

function Pixel.SetFont(region, font, size, flags)
	local slugged = BUI.ApplySlug(flags, HasShadow(region) or not CanSlug(region))
	local isSet = region:SetFont(font, size, slugged)
	BUI.SmoothSlug(region, slugged)
	return isSet
end
BUI.SetFont = Pixel.SetFont
LibStub('BUILib').fontWriter = Pixel.SetFont
Pixel.ShadowText = LibStub('BUILib').ShadowText

function Pixel.SetHTMLFont(html, textType, font, size)
	local textTypes = htmlFonts[html] or {}
	htmlFonts[html] = textTypes
	textTypes[textType] = true
	html:SetFont(textType, font, size, BUI.ApplySlug(''))
end

-- never slugged, the switch leaves it alone too
function Pixel.SetPlainFont(region, font, size, flags)
	fontRegions[region] = nil
	region:SetFont(font, size, flags)
	BUI.SmoothSlug(region, flags or '')
end

-- slug smears small dark words on a white box, this one stays plain for good
function Pixel.KeepPlain(region)
	fontRegions[region] = false
	Pixel.SetFont(region, region:GetFont())
end
LibStub('BUILib').KeepPlain = Pixel.KeepPlain

-- true when it really changed
function Pixel.ApplyFont(fontString, size, font, flags)
	if not fontString or type(size) ~= 'number' or size <= 0 then return end

	font = font or BUI.GetGlobalFont()
	flags = flags or BUI.GetFontOutline()
	local oldFont, oldSize, oldFlags = fontString:GetFont()
	if oldFont == font and oldSize == size and oldFlags == BUI.ApplySlug(flags, not CanSlug(fontString)) then return false end

	fontString:SetShadowColor(0, 0, 0, 0)
	fontString:SetShadowOffset(0, 0)
	if not Pixel.SetFont(fontString, font, size, flags) then Pixel.SetFont(fontString, BUI.C.BLIZZARD_FONT, size, flags) end
	return true
end

function BUI.RefreshAllFonts()
	for region in pairs(fontRegions) do
		local font, size, flags = region:GetFont()
		if font then Pixel.SetFont(region, font, size, flags) end
	end
	for html, textTypes in pairs(htmlFonts) do
		for textType in pairs(textTypes) do
			local font, size = html:GetFont(textType)
			if font then Pixel.SetHTMLFont(html, textType, font, size) end
		end
	end
end

local function OnScaleChanged()
	if not Pixel.Sync() then return end
	Pixel.RefreshBorders()
	for _, callback in pairs(scaleListeners) do callback() end
end

AddSnapSize()
HookEveryWidget()

BUI.Events:Register('UI_SCALE_CHANGED', 'Pixel', OnScaleChanged)
BUI.Events:Register('DISPLAY_SIZE_CHANGED', 'Pixel', OnScaleChanged)
BUI.Events:Register('GX_RESTARTED', 'Pixel', function()
	OnScaleChanged()
	C_Timer.After(0, OnScaleChanged)
end)
hooksecurefunc(UIParent, 'SetScale', OnScaleChanged)

Pixel.Sync()
