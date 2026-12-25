local hostAddon = ...
local BUILib = LibStub:NewLibrary('BUILib', 23)

local MEDIA_PATH = ('Interface\\AddOns\\%s\\Libs\\BUILib\\Media\\'):format(hostAddon)

BUILib.FONT_SIZE = 11
BUILib.ROW_HEIGHT = 28
BUILib.Font = 'Fonts\\FRIZQT__.TTF'

BUILib.popupStrata = 'FULLSCREEN_DIALOG'
BUILib.popupLevel = 200

BUILib.Controls = {}
BUILib.Layout = {}
BUILib.Modals = {}
BUILib.Toast = {}

-- only BluUI ever asks, so it just gets the library itself
function BUILib.NewClient(settings)
	BUILib.getDB = settings.getDB
	BUILib.Font = settings.font
	return BUILib
end

function BUILib.GetLibMedia(filename)
	return MEDIA_PATH .. filename
end

function BUILib.SetFont(path)
	BUILib.Font = path
end

-- Pixel.lua hands us the writer
function BUILib.WriteFont(region, font, size, flags)
	return BUILib.fontWriter(region, font, size, flags)
end

local seenFonts, freshSamples = {}, {}

-- some fonts have no letters in them, those get ours
local function PaintSample(region, sample)
	BUILib.WriteFont(region, sample.ownFont, sample.size, '')
	region:SetText(sample.text)
	if not sample.font then return end
	local isSet = BUILib.WriteFont(region, sample.font, sample.size, '')
	region:SetText(sample.text)
	if isSet and region:GetUnboundedStringWidth() > 0 then return end
	BUILib.WriteFont(region, sample.ownFont, sample.size, '')
	region:SetText(sample.text)
end

local function PaintFreshSamples()
	for region, sample in pairs(freshSamples) do PaintSample(region, sample) end
	wipe(freshSamples)
end

-- a font's name in its own letters. one the game never used comes up blank, so that goes twice
function BUILib.WriteSample(region, text, size, font, ownFont)
	local sample = { text = text, size = size, font = font, ownFont = ownFont }
	freshSamples[region] = nil
	PaintSample(region, sample)
	if not font or seenFonts[font] then return end
	seenFonts[font] = true
	if not next(freshSamples) then C_Timer.After(0.1, PaintFreshSamples) end
	freshSamples[region] = sample
end

-- writes the font again, the writer treats shadowed text differently
function BUILib.ShadowText(region, offset, alpha)
	region:SetShadowColor(0, 0, 0, alpha)
	region:SetShadowOffset(offset, -offset)
	BUILib.WriteFont(region, region:GetFont())
end

-- photo mode moves these somewhere the hidden interface can't take them along
local floating = setmetatable({}, { __mode = 'k' })
local screen = UIParent

local function MoveToScreen(frame)
	local strata, level = frame:GetFrameStrata(), frame:GetFrameLevel()
	frame:SetParent(screen)
	frame:SetFrameStrata(strata)
	frame:SetFrameLevel(level)
end

function BUILib.Float(frame)
	floating[frame] = true
	if screen ~= UIParent then MoveToScreen(frame) end
end

function BUILib.SetScreen(parent)
	screen = parent
	for frame in pairs(floating) do MoveToScreen(frame) end
end

function BUILib.SetPopupParent(frame)
	BUILib.popupStrata = frame:GetFrameStrata()
	BUILib.popupLevel = frame:GetFrameLevel()
	BUILib.popupParent = frame
end

function BUILib.GetPopupStrata()
	return BUILib.popupStrata
end

function BUILib.GetPopupLevel()
	return BUILib.popupLevel + 100
end
