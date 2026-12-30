local _, BUI = ...

local Pixel = BUI.Pixel
local DamageMeter = BUI.DamageMeter

-- any smaller and there's nothing left to read
local SMALLEST = { width = 100, height = 50 }
DamageMeter.SMALLEST = SMALLEST
-- less than this isn't really moving
local NUDGE = 8

local windows = {}
DamageMeter.windows = windows

function DamageMeter.OpenWindows()
	local open = {}
	for _, window in ipairs(windows) do
		if window:IsOpen() then table.insert(open, window) end
	end
	return open
end
local OpenWindows = DamageMeter.OpenWindows

local function IsBefore(first, second)
	local one, other = first:Choice(), second:Choice()
	if one.row ~= other.row then return one.row < other.row end
	return one.slot < other.slot
end

-- one of them speaks for the whole block, and it's the same one no matter how you stack them
function DamageMeter.LeadsBlock(window)
	local choice = window:Choice()
	if not choice.slot then return true end
	for index = 1, window.index - 1 do
		local otherChoice = windows[index]:Choice()
		if windows[index]:IsOpen() and otherChoice.slot and otherChoice.group == choice.group then return false end
	end
	return true
end

-- everything linked to this one, in the order you read them
function DamageMeter.Block(window)
	local choice = window:Choice()
	if not choice.slot then return { window } end

	local block = {}
	for _, other in ipairs(OpenWindows()) do
		local otherChoice = other:Choice()
		if otherChoice.slot and otherChoice.group == choice.group then table.insert(block, other) end
	end
	table.sort(block, IsBefore)
	return block
end

-- the same ones row by row. a row can have more windows than the one above it
function DamageMeter.Rows(window)
	local rows, number = {}, nil
	for _, member in ipairs(DamageMeter.Block(window)) do
		local row = member:Choice().row
		if #rows == 0 or row ~= number then table.insert(rows, {}) end
		number = row
		table.insert(rows[#rows], member)
	end
	return rows
end
local Rows = DamageMeter.Rows

function DamageMeter.Blocks()
	local blocks = {}
	for _, window in ipairs(OpenWindows()) do
		local rows = Rows(window)
		if rows[1][1] == window then table.insert(blocks, rows) end
	end
	return blocks
end

function DamageMeter.Flat(rows)
	local flat = {}
	for _, row in ipairs(rows) do tAppendAll(flat, row) end
	return flat
end

function DamageMeter.WhereIs(rows, window)
	for number, row in ipairs(rows) do
		local slot = tIndexOf(row, window)
		if slot then return number, slot end
	end
end

-- into is one to use again, while you drag this runs every frame
function DamageMeter.Edges(rows, into)
	local first, last = rows[1][1].frame, rows[#rows][#rows[#rows]].frame
	local edges = into or {}
	edges.left, edges.top, edges.right, edges.bottom = first:GetLeft(), first:GetTop(), last:GetRight(), last:GetBottom()
	return edges
end
local Edges = DamageMeter.Edges

-- all of them, linked ones next to each other
function DamageMeter.InOrder()
	local order = {}
	for _, rows in ipairs(DamageMeter.Blocks()) do tAppendAll(order, DamageMeter.Flat(rows)) end
	return order
end

-- links used to be one long row or one long stack
function DamageMeter.GiveRows()
	for _, choice in ipairs(BUI.GetDB().damageMeter.windows) do
		if choice.across ~= nil and choice.slot then
			if choice.across then
				choice.row = 1
			else
				choice.row, choice.slot = choice.slot, 1
			end
		end
		choice.across = nil
	end
end

local function SizesOf(rows)
	local sizes = {}
	for _, window in ipairs(DamageMeter.Flat(rows)) do
		local choice = window:Choice()
		sizes[window] = { width = choice.width, height = choice.height }
	end
	return sizes
end

-- they sit one pixel over each other, or the line between them is double
local function OwnSize(rows, sizes)
	local pixel = Pixel.PixelSize(1)
	local width, height = 0, (1 - #rows) * pixel
	for _, row in ipairs(rows) do
		local length = (1 - #row) * pixel
		for _, window in ipairs(row) do length = length + Pixel.Snap(sizes[window].width) end
		width = math.max(width, length)
		height = height + Pixel.Snap(sizes[row[1]].height)
	end
	return width, height
end

-- the last one takes what's left, rounding each on its own adds up to a pixel too many
local function Share(whole, parts)
	local total, left, shares = 0, whole, {}
	for _, part in ipairs(parts) do total = total + part end
	for index, part in ipairs(parts) do
		shares[index] = index == #parts and left or Pixel.Snap(whole * part / total)
		left = left - shares[index]
	end
	return shares
end

-- where everything goes in a box this big, split the way their sizes are
function DamageMeter.Lay(rows, width, height, sizes)
	local pixel = Pixel.PixelSize(1)
	local heights = {}
	for number, row in ipairs(rows) do heights[number] = sizes[row[1]].height end
	local tall = Share(height + (#rows - 1) * pixel, heights)

	local boxes, top = {}, 0
	for number, row in ipairs(rows) do
		local widths = {}
		for slot, window in ipairs(row) do widths[slot] = sizes[window].width end
		local wide, left = Share(width + (#row - 1) * pixel, widths), 0
		for slot, window in ipairs(row) do
			boxes[window] = { left = left, top = top, width = wide[slot], height = tall[number] }
			left = left + wide[slot] - pixel
		end
		top = top + tall[number] - pixel
	end
	return boxes
end

-- by their own sizes, or in the box you give it
function DamageMeter.LayOwn(rows, width, height)
	local sizes = SizesOf(rows)
	if not width then
		width, height = OwnSize(rows, sizes)
		-- what fit in the chat's box can be too big on its own
		width, height = math.min(width, UIParent:GetWidth() - 2), math.min(height, UIParent:GetHeight() - 2)
	end
	return DamageMeter.Lay(rows, width, height, sizes)
end

local function Average(row, sizes, side)
	local total = 0
	for _, window in ipairs(row) do total = total + sizes[window][side] end
	return total / #row
end

function DamageMeter.MostInARow(rows)
	local most = 0
	for _, row in ipairs(rows) do most = math.max(most, #row) end
	return most
end

-- a row with room for one more fills up first, a full one makes everything wider.
-- a stack goes next to a stack just as high
local function PutBeside(plan, held, number, slot, isAfter)
	local rows, sizes = plan.rows, plan.sizes
	local row = rows[number]
	local isAtEnd = isAfter and slot == #row or not isAfter and slot == 1
	local isEveryRow = isAtEnd and #held == #rows
	if #held > 1 and not isEveryRow then return false end

	local grows = not plan.fitted and (isEveryRow or #row == DamageMeter.MostInARow(rows))
	local added = OwnSize(held, sizes) - Pixel.PixelSize(1)
	if grows and plan.width + added > UIParent:GetWidth() - 2 then grows, plan.isTight = false, true end
	if grows then
		plan.width = plan.width + added
		if not isAfter and slot == 1 then plan.left = plan.left - added end
	end

	for index, members in ipairs(held) do
		local into = rows[isEveryRow and index or number]
		local height, width = sizes[into[1]].height, Average(into, sizes, 'width')
		local first = isAfter and slot + 1 or slot
		if isEveryRow then first = isAfter and #into + 1 or 1 end
		for step, window in ipairs(members) do
			sizes[window].height = height
			if not grows then sizes[window].width = width end
			table.insert(into, first + step - 1, window)
		end
	end
	return true
end

local function PutBetween(plan, held, number, isAfter)
	local rows, sizes = plan.rows, plan.sizes
	local _, added = OwnSize(held, sizes)
	added = added - Pixel.PixelSize(1)
	local grows = not plan.fitted
	if grows and plan.height + added > UIParent:GetHeight() - 2 then grows, plan.isTight = false, true end
	if grows then
		plan.height = plan.height + added
		if not isAfter and number == 1 then plan.top = plan.top + added end
	end

	local height = 0
	for _, row in ipairs(rows) do height = height + sizes[row[1]].height / #rows end
	for index, members in ipairs(held) do
		if not grows then
			for _, window in ipairs(members) do sizes[window].height = height end
		end
		table.insert(rows, number + index - (isAfter and 0 or 1), { unpack(members) })
	end
end

local function IsReadable(boxes)
	for _, box in pairs(boxes) do
		if box.width < SMALLEST.width or box.height < SMALLEST.height then return false end
	end
	return true
end

local function KeepOnScreen(plan)
	local left, top = plan.left, plan.top
	local bottom
	plan.left, bottom = BUI.Anchor.OffTheWalls(plan.gaps, left, top - plan.height, plan.width, plan.height)
	plan.top = bottom + plan.height
	-- calm is when nothing that's already there has to move
	plan.isCalm = not plan.isTight and math.abs(plan.left - left) < NUDGE and math.abs(plan.top - top) < NUDGE
end

local SIDES = {
	right = { across = true, isAfter = true },
	left = { across = true, isAfter = false },
	below = { across = false, isAfter = true },
	above = { across = false, isAfter = false },
}

-- what you get when these go on that side of the target, nothing is changed yet. nil when they don't fit
function DamageMeter.Plan(held, target, sideName)
	local rows, side = Rows(target), SIDES[sideName]
	local fitted = target.fitted and rows or held[1][1].fitted and held or nil
	local edges = Edges(rows)
	local plan = { rows = rows, sizes = Mixin(SizesOf(rows), SizesOf(held)), fitted = fitted, left = edges.left, top = edges.top, gaps = rows[1][1]:Choice().gaps }
	-- the chat says how big they are together
	local box = fitted and Edges(fitted) or edges
	plan.width, plan.height = box.right - box.left, box.top - box.bottom
	if fitted == held and held[1][1].mirrored then plan.left, plan.top = box.left, box.top end

	local number, slot = DamageMeter.WhereIs(rows, target)
	if not side.across then
		PutBetween(plan, held, number, side.isAfter)
	elseif not PutBeside(plan, held, number, slot, side.isAfter) then
		return nil
	end
	KeepOnScreen(plan)
	plan.boxes = DamageMeter.Lay(rows, plan.width, plan.height, plan.sizes)
	return IsReadable(plan.boxes) and plan or nil
end
