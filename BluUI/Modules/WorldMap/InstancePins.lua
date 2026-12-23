local _, BUI = ...

local Overlay = BUI.WorldMapOverlay
local Entrances = Overlay.New('worldMapDungeonPins', 12)

local function ShowTip(pin)
	pin.icon:SetVertexColor(1, 0.82, 0)
	GameTooltip:SetOwner(pin, 'ANCHOR_RIGHT')
	GameTooltip:SetText(pin.name, 1, 1, 1)
	if pin.isRaid then
		GameTooltip:AddLine(RAID, 1, 0.5, 0.25)
	else
		GameTooltip:AddLine(LFG_TYPE_DUNGEON, 0.25, 0.78, 0.92)
	end
	GameTooltip:AddLine(pin.zone, 0.7, 0.7, 0.7)
	GameTooltip:AddLine('Click to view zone', 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

local function HideTip(pin)
	pin.icon:SetVertexColor(1, 1, 1)
	GameTooltip:Hide()
end

function Entrances.Build(shelf)
	local pin = CreateFrame('Button', nil, shelf)
	pin.icon = pin:CreateTexture(nil, 'ARTWORK')
	pin.icon:SetAllPoints()
	pin.label = pin:CreateFontString(nil, 'OVERLAY')
	pin.label:SetPoint('TOP', pin, 'BOTTOM', 0, -1)
	pin:SetScript('OnEnter', ShowTip)
	pin:SetScript('OnLeave', HideTip)
	-- the click goes to the zone under it
	pin:SetMouseClickEnabled(false)
	return pin
end

function Entrances.Fit(pin, scale)
	local size = math.clamp(20 / scale, 14, 64)
	pin:SetSize(size, size)
	BUI.Pixel.ApplyFont(pin.label, math.clamp(9 / scale, 6, 32), BUI.C.FONT_PATH, 'OUTLINE')
end

function Entrances:PlacePin(entrance, area)
	local spot = entrance.position
	local pin = self:Place(area.left + spot.x * area.width, area.top + spot.y * area.height)
	pin.name, pin.zone = entrance.name, area.name
	pin.isRaid = entrance.atlasName:lower():find('raid', 1, true) ~= nil
	pin.icon:SetAtlas(entrance.atlasName)
	pin.icon:SetVertexColor(1, 1, 1)
	pin.label:SetText(entrance.name)
	pin.label:SetTextColor(1, 1, 1, pin.isRaid and 0.95 or 0.8)
end

-- the same door can come up under two zones
function Entrances:Draw(mapID)
	local seen = {}
	for _, area in ipairs(Overlay.Areas(mapID, Enum.UIMapType.Zone, true)) do
		for _, entrance in ipairs(C_EncounterJournal.GetDungeonEntrancesForMap(area.mapID)) do
			if not seen[entrance.journalInstanceID] then
				seen[entrance.journalInstanceID] = true
				self:PlacePin(entrance, area)
			end
		end
	end
end
