local _, BUI = ...

local Overlay = {}
Overlay.__index = Overlay
BUI.WorldMapOverlay = Overlay

local overlays = {}

-- needs Build, Fit and Draw from whoever asks for one
function Overlay.New(setting, level)
	local overlay = setmetatable({ setting = setting, level = level, pieces = {}, used = 0 }, Overlay)
	table.insert(overlays, overlay)
	return overlay
end

function Overlay:IsEnabled()
	return BUI.GetDB().interface[self.setting] and BUI.Skinning.IsSkinEnabled('worldmap')
end

-- x and y go from 0 to 1 across the map
function Overlay:Place(x, y)
	self.used = self.used + 1
	local piece = self.pieces[self.used]
	if not piece then
		piece = self.Build(self.shelf)
		self.pieces[self.used] = piece
	end
	self.Fit(piece, WorldMapFrame:GetCanvasScale())
	local width, height = WorldMapFrame:GetCanvas():GetSize()
	piece:SetPoint('CENTER', self.shelf, 'TOPLEFT', x * width, -y * height)
	piece:Show()
	return piece
end

-- some places have no spot on the bigger map
function Overlay.Areas(mapID, mapType, nested)
	local areas = {}
	for _, map in ipairs(C_Map.GetMapChildrenInfo(mapID, mapType, nested) or {}) do
		local left, right, top, bottom = C_Map.GetMapRectOnMap(map.mapID, mapID)
		if left and right > left then
			table.insert(areas, { mapID = map.mapID, name = map.name, left = left, top = top, width = right - left, height = bottom - top })
		end
	end
	return areas
end

-- the map has no size until it's been opened once
local function OnContinent()
	return C_Map.GetMapInfo(WorldMapFrame:GetMapID()).mapType == Enum.UIMapType.Continent and WorldMapFrame:GetCanvas():GetWidth() > 0
end

function Overlay:Refresh()
	local shown = self:IsEnabled() and OnContinent()
	if self.shelf then self.shelf:SetShown(shown) end
	if not shown then return end

	if not self.shelf then
		local canvas = WorldMapFrame:GetCanvas()
		self.shelf = CreateFrame('Frame', nil, canvas)
		self.shelf:SetAllPoints()
		self.shelf:SetFrameLevel(canvas:GetFrameLevel() + self.level)
	end
	self.used = 0
	self:Draw(WorldMapFrame:GetMapID())
	for index = self.used + 1, #self.pieces do self.pieces[index]:Hide() end
end

function Overlay.RefreshAll()
	for _, overlay in ipairs(overlays) do overlay:Refresh() end
end

-- zooming runs this every frame, so only the sizes change
local FitAll = BUI.Dispatcher.New(function()
	local scale = WorldMapFrame:GetCanvasScale()
	for _, overlay in ipairs(overlays) do
		if overlay.shelf and overlay.shelf:IsShown() then
			for index = 1, overlay.used do overlay.Fit(overlay.pieces[index], scale) end
		end
	end
end)

BUI.Events:OnLogin('WorldMapOverlays', function()
	hooksecurefunc(WorldMapFrame, 'OnMapChanged', Overlay.RefreshAll)
	hooksecurefunc(WorldMapFrame, 'OnCanvasScaleChanged', FitAll)
	WorldMapFrame:HookScript('OnShow', Overlay.RefreshAll)
end)
