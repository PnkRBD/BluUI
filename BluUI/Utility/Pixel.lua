-- Pixel perfect code used with permission from Simpy @ ElvUI. If you have questions, please PM pinkrbd on Discord!
local _, BUI = ...
local IsSecret = BUI.Tools.IsSecretValue
local Pixel = {}
BUI.Pixel = Pixel

local floor, max, abs = math.floor, math.max, math.abs
local type, getmetatable, rawget = type, getmetatable, rawget
local FALLBACK_TEXTURE = BUI.C.FALLBACK_TEXTURE
local VIRTUAL_HEIGHT = 768
local _, screenPixels = GetPhysicalScreenSize()
local perfectScale = VIRTUAL_HEIGHT / screenPixels
local gridUnit = 1
local listeners = {}
local WHOLE_PIXEL_TOLERANCE = 1e-6

local function Recompute()
    local _, pixels = GetPhysicalScreenSize()
    local newPerfect = VIRTUAL_HEIGHT / pixels

    local active = BUI.AppliedUIScale()

    local newGrid = newPerfect / active
    if pixels == screenPixels and newGrid == gridUnit then return false end

    screenPixels = pixels
    perfectScale = newPerfect
    gridUnit = newGrid
    return true
end

function Pixel.PerfectScale()
    return perfectScale
end

local function Broadcast()
    for _, callback in pairs(listeners) do
        callback()
    end
end

function Pixel.OnScaleChange(id, callback)
    listeners[id] = callback
end

function Pixel.Sync()
    Recompute()
end

local function pixelsFor(value)
    return value / gridUnit
end

local function unitsFor(pixels)
    return pixels * gridUnit
end

local function wholePixels(count)
    return floor(count)
end

local function gridSnap(value)
    if value == 0 then return 0 end
    local unit = gridUnit
    if unit == 1 then return value end
    local pixels = value / unit
    local whole = floor(pixels + 0.5)
    if abs(pixels - whole) < WHOLE_PIXEL_TOLERANCE then return whole * unit end
    local step = unit > 1 and unit or -unit
    return value - value % (value < 0 and step or -step)
end

local function nearestPixel(value)
    return floor(value / gridUnit + 0.5) * gridUnit
end

Pixel.Scale = gridSnap
Pixel.Snap = nearestPixel
Pixel.ToPixels = pixelsFor
Pixel.FromPixels = unitsFor

function Pixel.ScaleFor(region, value)
    if value == 0 then return 0 end
    local scale = region:GetEffectiveScale()
    if IsSecret(scale) or scale <= 0 then return gridSnap(value) end
    return floor(value / gridUnit + 0.5) * perfectScale / scale
end

function Pixel.ScaleEven(value)
    if value == 0 then return 0 end
    return unitsFor(wholePixels(pixelsFor(value) / 2) * 2)
end

function Pixel.ClampBorder(thickness)
    return max(1, wholePixels(thickness))
end

function Pixel.PixelSize(pixels)
    return unitsFor(Pixel.ClampBorder(pixels))
end

function Pixel.PixelSizeFor(frame, pixels)
    return Pixel.ClampBorder(pixels) * perfectScale / frame:GetEffectiveScale()
end

local function WatchSnap(object, snap)
    if not issecrettable(object) and not object:IsForbidden() and object._noSnap and snap then
        object._noSnap = nil
    end
end

local function KillSnap(object)
    if issecrettable(object) or object:IsForbidden() or object._noSnap or object._keepSnap then return end
    if object.SetSnapToPixelGrid then
        object:SetSnapToPixelGrid(false)
        object:SetTexelSnappingBias(0)
    elseif object.GetStatusBarTexture then
        local texture = object:GetStatusBarTexture()
        if type(texture) == "table" and texture.SetSnapToPixelGrid then
            texture:SetSnapToPixelGrid(false)
            texture:SetTexelSnappingBias(0)
        end
    end
    object._noSnap = true
end

function Pixel.KeepSnap(texture)
    texture._keepSnap = true
    texture:SetSnapToPixelGrid(true)
end

local SNAP_KILLERS = { "SetStatusBarTexture", "SetColorTexture", "SetVertexColor", "CreateTexture", "SetTexCoord", "SetTexture" }

local function HookSnapMethods(widget)
    local prototype = getmetatable(widget).__index
    if rawget(prototype, "_snapHooked") then return end
    prototype._snapHooked = true

    if prototype.SetSnapToPixelGrid then hooksecurefunc(prototype, "SetSnapToPixelGrid", WatchSnap) end
    for _, method in ipairs(SNAP_KILLERS) do
        if prototype[method] then hooksecurefunc(prototype, method, KillSnap) end
    end
end

local OnBackdropSizeChanged = BackdropTemplateMixin.OnBackdropSizeChanged

local function GiveBackdrop(frame)
    if frame.SetBackdrop then return end
    Mixin(frame, BackdropTemplateMixin)
    frame:HookScript("OnSizeChanged", OnBackdropSizeChanged)
end

local borderBackdrops = {}
local templateBackdrops = {}
local borderFrames = setmetatable({}, { __mode = 'k' })
local templateFrames = setmetatable({}, { __mode = 'k' })

local function GetBorderBackdrop(edge)
    local backdrop = borderBackdrops[edge]
    if not backdrop then
        backdrop = { edgeFile = FALLBACK_TEXTURE, edgeSize = edge }
        borderBackdrops[edge] = backdrop
    end
    return backdrop
end

local function GetTemplateBackdrop(edge)
    local backdrop = templateBackdrops[edge]
    if not backdrop then
        backdrop = { bgFile = FALLBACK_TEXTURE, edgeFile = FALLBACK_TEXTURE, edgeSize = edge }
        templateBackdrops[edge] = backdrop
    end
    return backdrop
end

function Pixel.SetTemplate(frame, backgroundRed, backgroundGreen, backgroundBlue, backgroundAlpha, borderRed, borderGreen, borderBlue, borderAlpha, borderSize, noScale)
    backgroundRed = backgroundRed or 0.1
    backgroundGreen = backgroundGreen or 0.1
    backgroundBlue = backgroundBlue or 0.1
    backgroundAlpha = backgroundAlpha or 0.8
    borderRed = borderRed or 0
    borderGreen = borderGreen or 0
    borderBlue = borderBlue or 0
    borderAlpha = borderAlpha or 1
    borderSize = borderSize or 1

    local edge = borderSize
    if not noScale then edge = Pixel.PixelSizeFor(frame, borderSize) end
    templateFrames[frame] = not noScale and borderSize or nil

    GiveBackdrop(frame)

    if frame._bdEdge ~= edge or not frame.backdropInfo then
        frame._bdEdge = edge
        frame:SetBackdrop(GetTemplateBackdrop(edge))
    end

    frame:SetBackdropColor(backgroundRed, backgroundGreen, backgroundBlue, backgroundAlpha)
    frame:SetBackdropBorderColor(borderRed, borderGreen, borderBlue, borderAlpha)
end

function Pixel.ApplyBorder(frame, thickness, red, green, blue, alpha)
    thickness = thickness or 1
    red = red or 0
    green = green or 0
    blue = blue or 0
    alpha = alpha or 1

    local edge = Pixel.PixelSizeFor(frame, thickness)
    borderFrames[frame] = thickness

    GiveBackdrop(frame)

    if frame._bdEdge ~= edge or not frame.backdropInfo then
        frame._bdEdge = edge
        frame:SetBackdrop(GetBorderBackdrop(edge))
    end

    frame:SetBackdropBorderColor(red, green, blue, alpha)

    frame._edgeRGBA = frame._edgeRGBA or {}
    frame._edgeRGBA[1], frame._edgeRGBA[2], frame._edgeRGBA[3], frame._edgeRGBA[4] = red, green, blue, alpha
end

local function RefreshEdge(frame, pixels, template)
    local backdropFor = template and GetTemplateBackdrop or GetBorderBackdrop
    local edge = Pixel.PixelSizeFor(frame, pixels)
    if frame._bdEdge == edge or frame.backdropInfo ~= backdropFor(frame._bdEdge) then return end
    frame._bdEdge = edge
    local fillRed, fillGreen, fillBlue, fillAlpha = frame:GetBackdropColor()
    local edgeRed, edgeGreen, edgeBlue, edgeAlpha = frame:GetBackdropBorderColor()
    frame:SetBackdrop(backdropFor(edge))
    if template then frame:SetBackdropColor(fillRed, fillGreen, fillBlue, fillAlpha) end
    frame:SetBackdropBorderColor(edgeRed, edgeGreen, edgeBlue, edgeAlpha)
end

function Pixel.RefreshBorders()
    for frame, pixels in pairs(borderFrames) do RefreshEdge(frame, pixels, false) end
    for frame, pixels in pairs(templateFrames) do RefreshEdge(frame, pixels, true) end
end

function Pixel.SetScale(frame, scale)
    if frame:GetScale() == scale then return end
    frame:SetScale(scale)
    Pixel.RefreshBorders()
end

function Pixel.GetBorderSize(frame)
    return frame._bdEdge or Pixel.PixelSize(1)
end

function Pixel.SetBorderColor(frame, red, green, blue, alpha)
    if frame.SetBackdropBorderColor then
        frame:SetBackdropBorderColor(red, green, blue, alpha)
        if frame._edgeRGBA then
            frame._edgeRGBA[1], frame._edgeRGBA[2], frame._edgeRGBA[3], frame._edgeRGBA[4] = red, green, blue, alpha
        end
    end
end

function Pixel.HideBorder(frame)
    if frame.SetBackdropBorderColor then
        frame:SetBackdropBorderColor(0, 0, 0, 0)
    end
end

function Pixel.ShowBorder(frame, red, green, blue, alpha)
    if not frame.SetBackdropBorderColor then return end

    if not red and frame._edgeRGBA then
        local color = frame._edgeRGBA
        red, green, blue, alpha = color[1], color[2], color[3], color[4]
    end

    frame:SetBackdropBorderColor(red or 0, green or 0, blue or 0, alpha or 1)
end

function Pixel.SetBackgroundColor(frame, red, green, blue, alpha)
    if frame.SetBackdropColor then
        frame:SetBackdropColor(red, green, blue, alpha)
    end
end

local fontRegions = setmetatable({}, { __mode = 'k' })
local plainRegions = setmetatable({}, { __mode = 'k' })

local function HasShadow(region)
    if not region.GetShadowOffset then return false end
    local offsetX, offsetY = region:GetShadowOffset()
    if (offsetX or 0) == 0 and (offsetY or 0) == 0 then return false end
    local _, _, _, alpha = region:GetShadowColor()
    return (alpha or 0) > 0
end

function Pixel.NeverSlug(region)
    plainRegions[region] = true
end

function Pixel.SetFont(region, font, size, flags)
    fontRegions[region] = true
    local applied = BUI.ApplySlug(flags, plainRegions[region] or HasShadow(region))
    local written = region:SetFont(font, size, applied)
    BUI.SmoothSlug(region, applied)
    return written
end
BUI.SetFont = Pixel.SetFont
LibStub('BUILib').fontWriter = Pixel.SetFont

function Pixel.ApplyFont(fontString, size, fontPath, flags)
    if not fontString then return end
    if type(size) ~= "number" or size <= 0 then return end

    local font = fontPath or BUI.GetGlobalFont()
    local outline = flags or BUI.GetFontOutline()
    fontRegions[fontString] = true
    local applied = BUI.ApplySlug(outline, plainRegions[fontString])
    local currentFont, currentSize, currentFlags = fontString:GetFont()
    if currentFont == font and currentSize == size and currentFlags == applied then return false end

    fontString:SetShadowColor(0, 0, 0, 0)
    fontString:SetShadowOffset(0, 0)
    if not Pixel.SetFont(fontString, font, size, outline) then
        Pixel.SetFont(fontString, BUI.C.BLIZZARD_FONT, size, outline)
    end
    return true
end

local function GrantSnapMixins(widget)
    local prototype = getmetatable(widget).__index
    if rawget(prototype, "SnapSize") then return end
    prototype.SnapSize = function(self, width, height)
        self:SetSize(gridSnap(width), gridSnap(height or width))
    end
end

local probeFrame = CreateFrame("Frame")
GrantSnapMixins(probeFrame)
GrantSnapMixins(CreateFrame("Button"))
GrantSnapMixins(CreateFrame("StatusBar"))
GrantSnapMixins(probeFrame:CreateTexture())
GrantSnapMixins(probeFrame:CreateMaskTexture())
GrantSnapMixins(probeFrame:CreateFontString())

do
    local hookedTypes = { Frame = true }
    HookSnapMethods(probeFrame)
    HookSnapMethods(probeFrame:CreateTexture())
    HookSnapMethods(probeFrame:CreateFontString())
    HookSnapMethods(probeFrame:CreateMaskTexture())

    local widget = EnumerateFrames()
    while widget do
        local widgetType = widget:GetObjectType()
        if not hookedTypes[widgetType] and not widget:IsForbidden() then
            HookSnapMethods(widget)
            hookedTypes[widgetType] = true
        end
        widget = EnumerateFrames(widget)
    end

    HookSnapMethods(_G.GameFontNormal)
    HookSnapMethods(CreateFrame("ScrollFrame"))
end

function BUI.RefreshAllFonts()
    for region in pairs(fontRegions) do
        local font, size, flags = region:GetFont()
        if font then
            Pixel.SetFont(region, font, size, flags)
        end
    end
end

local function OnScaleChanged()
    if Recompute() then
        Pixel.RefreshBorders()
        Broadcast()
    end
end

local function OnGXRestarted()
    OnScaleChanged()
    C_Timer.After(0, OnScaleChanged)
end

BUI.Events:Register('UI_SCALE_CHANGED', 'Pixel', OnScaleChanged)
BUI.Events:Register('DISPLAY_SIZE_CHANGED', 'Pixel', OnScaleChanged)
BUI.Events:Register('GX_RESTARTED', 'Pixel', OnGXRestarted)
hooksecurefunc(UIParent, "SetScale", OnScaleChanged)

Recompute()

