local _, BUI = ...

local Pixel = BUI.Pixel

local IconBars = {}
BUI.MinimapIconBars = IconBars

local OUTSIDE_GAP = 1
local OVERLAP_SLACK = 0.5

local MIRROR_LEFT_RIGHT = { BOTTOMLEFT = 'BOTTOMRIGHT', BOTTOMRIGHT = 'BOTTOMLEFT', TOPLEFT = 'TOPRIGHT', TOPRIGHT = 'TOPLEFT' }
local MIRROR_TOP_BOTTOM = { BOTTOMLEFT = 'TOPLEFT', BOTTOMRIGHT = 'TOPRIGHT', TOPLEFT = 'BOTTOMLEFT', TOPRIGHT = 'BOTTOMRIGHT' }

-- the bar's own corner, flipped when it sits outside the map
function IconBars.Corner(bar)
	local horizontal = bar.grow == 'RIGHT' or bar.grow == 'LEFT'
	if not bar.outside then return bar.corner, horizontal end
	return (horizontal and MIRROR_TOP_BOTTOM or MIRROR_LEFT_RIGHT)[bar.corner], horizontal
end

local function Extent(count, size, gap)
	return math.max(1, count * size + (count - 1) * gap)
end

local function OutsideInset(horizontal, directionX, directionY, measure)
	local border = measure(BUI.GetDB().interface.minimapBorderWidth)
	local away = border + measure(OUTSIDE_GAP)
	if horizontal then return -directionX * border, directionY * away end
	return directionX * away, -directionY * border
end

-- measure turns settings into screen sizes, the settings preview brings its own
function IconBars.Arrange(bar, count, measure, room)
	local size, gap = measure(bar.size), measure(bar.spacing)
	local step = size + gap
	local corner, horizontal = IconBars.Corner(bar)
	local directionX = corner:find('RIGHT') and -1 or 1
	local directionY = corner:find('TOP') and -1 or 1

	local perLine = bar.perLine
	if perLine == 0 then perLine = math.max(1, math.floor((room + gap) / step)) end
	local along = Extent(math.min(count, perLine), size, gap)
	local across = Extent(math.ceil(count / perLine), size, gap)

	local insetX, insetY = 0, 0
	if bar.outside then insetX, insetY = OutsideInset(horizontal, directionX, directionY, measure) end

	local slots = {}
	for index = 1, count do
		local column = (index - 1) % perLine
		local row = math.floor((index - 1) / perLine)
		if not horizontal then column, row = row, column end
		slots[index] = { column * step * directionX, row * step * directionY }
	end

	return {
		size = size,
		corner = corner,
		mapPoint = bar.corner,
		width = horizontal and along or across,
		height = horizontal and across or along,
		x = insetX + measure(bar.offsetX),
		y = insetY + measure(bar.offsetY),
		slots = slots,
	}
end

local function BarBox(layout, mapWidth, mapHeight)
	local left = (layout.mapPoint:find('RIGHT') and mapWidth or 0) + layout.x
	local bottom = (layout.mapPoint:find('TOP') and mapHeight or 0) + layout.y
	if layout.corner:find('RIGHT') then left = left - layout.width end
	if layout.corner:find('TOP') then bottom = bottom - layout.height end
	return { left = left, bottom = bottom, right = left + layout.width, top = bottom + layout.height }
end

local function Overlap(box, other)
	return box.left < other.right - OVERLAP_SLACK and box.right > other.left + OVERLAP_SLACK
		and box.bottom < other.top - OVERLAP_SLACK and box.top > other.bottom + OVERLAP_SLACK
end

local BACK_UP = {
	DOWN = function(box, other, gap) return 0, other.top + gap - box.bottom end,
	UP = function(box, other, gap) return 0, other.bottom - gap - box.top end,
	RIGHT = function(box, other, gap) return other.left - gap - box.right, 0 end,
	LEFT = function(box, other, gap) return other.right + gap - box.left, 0 end,
}

local function Move(box, layout, x, y)
	box.left, box.right = box.left + x, box.right + x
	box.bottom, box.top = box.bottom + y, box.top + y
	layout.x, layout.y = layout.x + x, layout.y + y
	layout.movedX, layout.movedY = layout.movedX + x, layout.movedY + y
end

-- a bar that runs into an earlier one backs up, the first one keeps its spot.
-- hands back where they all ended up
function IconBars.Settle(bars, layouts, mapWidth, mapHeight)
	local placed = {}
	for index, bar in ipairs(bars) do
		local layout = layouts[index]
		if layout and #layout.slots > 0 then
			local box = BarBox(layout, mapWidth, mapHeight)
			layout.movedX, layout.movedY = 0, 0
			for _, other in ipairs(placed) do
				if Overlap(box, other) then Move(box, layout, BACK_UP[bar.grow](box, other, Pixel.Scale(bar.spacing))) end
			end
			-- without a background the edge of a box is empty, that shouldn't push the map around
			box.empty = bar.background and 0 or Pixel.PixelSize(1)
			placed[#placed + 1] = box
		end
	end
	return placed
end
