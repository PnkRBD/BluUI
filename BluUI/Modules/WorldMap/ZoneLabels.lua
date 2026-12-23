local _, BUI = ...

local Overlay = BUI.WorldMapOverlay
local Zones = Overlay.New('worldMapZoneNames', 10)

-- the draenei islands, in case the map leaves them out
local MISSING_ZONES = {
	[12] = {
		{ mapID = 97, x = 0.28, y = 0.16 },
		{ mapID = 106, x = 0.27, y = 0.1 },
	},
}

function Zones.Build(shelf)
	local label = shelf:CreateFontString(nil, 'OVERLAY')
	label:SetTextColor(1, 1, 1, 0.75)
	return label
end

function Zones.Fit(label, scale)
	BUI.Pixel.ApplyFont(label, math.clamp(13 / scale, 8, 30), BUI.C.FONT_PATH, 'OUTLINE')
end

function Zones:Draw(mapID)
	local placed = {}
	for _, mapType in ipairs({ Enum.UIMapType.Zone, Enum.UIMapType.Continent }) do
		for _, area in ipairs(Overlay.Areas(mapID, mapType)) do
			if area.name ~= '' then
				placed[area.mapID] = true
				self:Place(area.left + area.width / 2, area.top + area.height / 2):SetText(area.name)
			end
		end
	end

	for _, zone in ipairs(MISSING_ZONES[mapID] or {}) do
		if not placed[zone.mapID] then self:Place(zone.x, zone.y):SetText(C_Map.GetMapInfo(zone.mapID).name) end
	end
end
