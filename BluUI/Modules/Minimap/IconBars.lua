local _, BUI = ...

local Pixel = BUI.Pixel
local WoWMinimap = _G.Minimap
local IconBars = BUI.MinimapIconBars
local Flyout = BUI.MinimapFlyout

IconBars.MAX = 6
IconBars.MAX_PER_LINE = 40

local FIRST_BAR = { name = 'Map icons', corner = 'BOTTOMLEFT', grow = 'RIGHT', offsetX = 0, offsetY = 0,
	items = { 'queue', 'mail', 'crafting', 'missions', 'LibDBIcon10_BluUI', 'LibDBIcon10_BluUILoot' } }
local NEW_BAR_LOOK = { size = 20, spacing = 2, perLine = 0, background = true, tileColor = { 0.06, 0.06, 0.07, 1 } }
local NEW_BAR_PLACES = {
	{ 'BOTTOMLEFT', 'RIGHT' },
	{ 'TOPRIGHT', 'DOWN' },
	{ 'TOPLEFT', 'DOWN' },
	{ 'BOTTOMRIGHT', 'UP' },
	{ 'TOPLEFT', 'RIGHT' },
	{ 'BOTTOMRIGHT', 'LEFT' },
}

local strips = {}
local mapIcons, addonIcons = {}, {}
local reach = { LEFT = 0, RIGHT = 0, TOP = 0, BOTTOM = 0 }

local function Saved()
	return BUI.GetDB().interface.iconBars
end

function IconBars.FillLook(bar)
	for key, value in pairs(CopyTable(NEW_BAR_LOOK)) do
		if bar[key] == nil then bar[key] = value end
	end
	return bar
end

-- old profiles run through here too, before anything is on screen
function IconBars.Seed(saved)
	if not saved.seeded or not saved.bars[1] then
		saved.seeded = true
		saved.bars[1] = IconBars.FillLook(CopyTable(FIRST_BAR))
	end
	return saved.bars
end

function IconBars.List()
	return IconBars.Seed(Saved())
end

function IconBars.Zoom(key)
	return (key and Saved().zoom[key] or 100) / 100
end

-- the bar holding the flyout, or the first one showing
function IconBars.Home()
	local first
	for index, bar in ipairs(IconBars.List()) do
		if not bar.hidden then
			if bar.flyout then return index end
			first = first or index
		end
	end
	return first
end

local function AllIcons()
	local icons = CopyTable(mapIcons, true)
	tAppendAll(icons, addonIcons)
	return icons
end

local function SortIcons(bars)
	local icons, unplaced = AllIcons(), {}
	for _, icon in ipairs(icons) do
		if icon.key then unplaced[icon.key] = icon end
	end

	local rows = {}
	for index, bar in ipairs(bars) do
		local row = {}
		for _, key in ipairs(bar.items) do
			local icon = unplaced[key]
			if icon and not IconBars.Parked(bar, key) then
				unplaced[key] = nil
				if bar.hidden then icon:Park() else row[#row + 1] = icon end
			end
		end
		rows[index] = row
	end

	local loose = {}
	for _, icon in ipairs(icons) do
		if not icon.key or unplaced[icon.key] then loose[#loose + 1] = icon end
	end
	return rows, loose
end

-- how far the icons stick out past the map
function IconBars.Reach(side)
	return reach[side]
end

local function SetReach(boxes, mapWidth, mapHeight)
	local before = reach
	reach = { LEFT = 0, RIGHT = 0, TOP = 0, BOTTOM = 0 }
	for _, box in ipairs(boxes) do
		reach.LEFT = math.max(reach.LEFT, -box.left - box.empty)
		reach.RIGHT = math.max(reach.RIGHT, box.right - mapWidth - box.empty)
		reach.TOP = math.max(reach.TOP, box.top - mapHeight - box.empty)
		reach.BOTTOM = math.max(reach.BOTTOM, -box.bottom - box.empty)
	end
	for side, room in pairs(reach) do
		if room ~= before[side] then return BUI.Minimap.ApplyPosition() end
	end
end

function IconBars.Refresh()
	if not BUI.Minimap.IsLive() then return end

	local bars = IconBars.List()
	local rows, loose = SortIcons(bars)
	local home = #loose > 0 and IconBars.Home()
	if home then table.insert(rows[home], 1, Flyout.dots) end

	local mapScale = WoWMinimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local mapWidth, mapHeight = WoWMinimap:GetWidth() * mapScale, WoWMinimap:GetHeight() * mapScale
	local layouts = {}
	for index, bar in ipairs(bars) do layouts[index] = IconBars.Arrange(bar, #rows[index], Pixel.Scale, mapWidth) end
	SetReach(IconBars.Settle(bars, layouts, mapWidth, mapHeight), mapWidth, mapHeight)

	for index, bar in ipairs(bars) do
		local layout = layouts[index]
		local strip = strips[index] or BUI.MinimapIconStrip.New('BUI_MinimapIconBar' .. index, UIParent, 100)
		strips[index] = strip
		strip.frame:ClearAllPoints()
		strip.frame:SetPoint(layout.corner, WoWMinimap, layout.mapPoint, layout.x, layout.y)
		strip:Fill(rows[index], layout, bar)
	end
	for index = #bars + 1, #strips do strips[index].frame:Hide() end
	Flyout.SetIcons(loose, home)
end

function IconBars.SetMapIcons(icons)
	mapIcons = icons
	IconBars.Refresh()
end

function IconBars.SetAddonIcons(icons)
	addonIcons = icons
	IconBars.Refresh()
end

function IconBars.Live()
	local live = {}
	for _, icon in ipairs(AllIcons()) do
		if icon.key then live[icon.key] = true end
	end
	return live
end

function IconBars.BarOf(key)
	for index, bar in ipairs(IconBars.List()) do
		if tContains(bar.items, key) then return index end
	end
end

-- no bar index sends them back to the flyout
function IconBars.Pin(keys, barIndex)
	local bars = IconBars.List()
	for _, bar in ipairs(bars) do
		for _, key in ipairs(keys) do
			tDeleteItem(bar.items, key)
			if bar.parked then bar.parked[key] = nil end
		end
	end
	if bars[barIndex] then tAppendAll(bars[barIndex].items, keys) end
	IconBars.Refresh()
end

function IconBars.Parked(bar, key)
	return bar.parked ~= nil and bar.parked[key] == true
end

function IconBars.Park(bar, key, parked)
	bar.parked = bar.parked or {}
	bar.parked[key] = parked or nil
	IconBars.Refresh()
end

function IconBars.SetHome(barIndex)
	for index, bar in ipairs(IconBars.List()) do
		bar.flyout = index == barIndex or nil
	end
	IconBars.Refresh()
end

local function FreePlace(bars)
	local used = {}
	for _, bar in ipairs(bars) do used[bar.corner .. bar.grow] = true end

	for _, place in ipairs(NEW_BAR_PLACES) do
		if not used[place[1] .. place[2]] then return place end
	end
	return NEW_BAR_PLACES[1]
end

function IconBars.Add()
	local bars = IconBars.List()
	if #bars >= IconBars.MAX then return end

	local place = FreePlace(bars)
	bars[#bars + 1] = IconBars.FillLook({ name = 'Bar ' .. (#bars + 1), corner = place[1], grow = place[2], offsetX = 0, offsetY = 0, items = {} })
	IconBars.Refresh()
	return #bars
end

function IconBars.Remove(index)
	local bars = IconBars.List()
	if #bars < 2 then return end

	table.remove(bars, index)
	IconBars.Refresh()
end

Pixel.OnScaleChange('MinimapIconBars', IconBars.Refresh)
