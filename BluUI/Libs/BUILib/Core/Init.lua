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
