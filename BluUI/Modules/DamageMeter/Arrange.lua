local _, BUI = ...

local BUILib = BUI.BUILibClient
local Widget = BUILib.Widget
local DamageMeter = BUI.DamageMeter

local BUTTON = { size = 22, glyph = 12, gap = 4, away = 6 }
local ADD = { width = 30, height = 44, away = 12 }
local FILL, EDGE = { 0.086, 0.09, 0.118, 1 }, { 0, 0, 0, 1 }
local LIT = { 0.91, 0.91, 0.94, 1 }
local WHITE, DARK = DamageMeter.WHITE, { 0.04, 0.05, 0.07 }

function DamageMeter.GlyphButton(parent, art, size, tip, onClick)
	local button = CreateFrame('Button', nil, parent)
	button.tip = tip
	DamageMeter.AddHover(button)
	button.glyph = button:CreateTexture(nil, 'ARTWORK')
	button.glyph:SetPoint('CENTER')
	button.glyph:SetSize(size, size)
	Widget.SetGlyph(button.glyph, BUILib.GetLibMedia(art))
	button:SetScript('OnClick', onClick)
	button:SetScript('OnEnter', function() DamageMeter.ShowTip(button, button.tip) end)
	button:SetScript('OnLeave', GameTooltip_Hide)
	return button
end

local function BoxButton(parent, art, tip, onClick)
	local button = DamageMeter.GlyphButton(parent, art, BUTTON.glyph, tip, onClick)
	button:SetSize(BUTTON.size, BUTTON.size)
	button.box = DamageMeter.BuildBox(button)
	DamageMeter.PaintBox(button.box, FILL, EDGE)
	return button
end

-- a magnet and a swap for this window and the one in pair.other
local function BuildPair(tools, window)
	local pair = {}
	pair.link = BoxButton(tools, 'magnet', nil, function() DamageMeter.ToggleLink(window, pair.other) end)
	pair.swap = BoxButton(tools, 'shuffle', 'Swap these two', function() DamageMeter.SwapWindows(window, pair.other) end)
	return pair
end

local function Build(window)
	local tools = CreateFrame('Frame', nil, window.frame)
	tools:SetAllPoints()
	-- over the window next to it too, half of these sit on the line between them
	tools:SetFrameStrata('MEDIUM')
	-- a pulled up title changes the window's strata and takes these along
	tools:SetFixedFrameStrata(true)
	-- and over the bars you pull
	tools:SetFrameLevel(window.grip:GetFrameLevel() + 1)
	tools.close = BoxButton(tools, 'x', 'Close this window', function() DamageMeter.CloseWindow(window) end)
	tools.beside, tools.below, tools.loose = BuildPair(tools, window), BuildPair(tools, window), BuildPair(tools, window)
	tools.add = BoxButton(tools, 'plus', 'Add a window', function() DamageMeter.AddWindow(window) end)
	tools.add:SetSize(ADD.width, ADD.height)
	window.tools = tools
	return tools
end

local function PaintPair(pair, other, isLinked)
	pair.other = other
	pair.link:SetShown(other ~= nil)
	pair.swap:SetShown(other ~= nil)
	pair.link.tip = isLinked and 'Take them apart' or 'Link these two'
	DamageMeter.PaintBox(pair.link.box, isLinked and LIT or FILL, EDGE)
	pair.link.glyph:SetVertexColor(unpack(isLinked and DARK or WHITE))
end

local function Pin(button, ...)
	button:ClearAllPoints()
	button:SetPoint(...)
end

-- on the lines between linked ones
local function PlaceOnSeams(tools)
	local step = (BUTTON.size + BUTTON.gap) / 2
	Pin(tools.beside.link, 'CENTER', tools, 'RIGHT', 0, step)
	Pin(tools.beside.swap, 'CENTER', tools, 'RIGHT', 0, -step)
	Pin(tools.below.link, 'CENTER', tools, 'BOTTOM', -step, 0)
	Pin(tools.below.swap, 'CENTER', tools, 'BOTTOM', step, 0)
end

-- outside the window where nothing is linked to it and the screen has room.
-- the middle of a grid has no outside, so there it goes in the corner
local function FindSpot(window, rows, count)
	local frame, away = window.frame, BUTTON.away
	local number, slot = DamageMeter.WhereIs(rows, window)
	local length = away + count * (BUTTON.size + BUTTON.gap)
	local isOneRow = #rows == 1
	if slot == #rows[number] and not isOneRow and frame:GetRight() + length < UIParent:GetWidth() then return 'TOPLEFT', 'TOPRIGHT', away, 0, 1 end
	if slot == 1 and not isOneRow and frame:GetLeft() > length then return 'TOPRIGHT', 'TOPLEFT', -away, 0, -1 end
	if number == 1 and frame:GetTop() + away + BUTTON.size < UIParent:GetHeight() then return 'BOTTOMRIGHT', 'TOPRIGHT', 0, away, -1 end
	if number == #rows and frame:GetBottom() > away + BUTTON.size then return 'TOPRIGHT', 'BOTTOMRIGHT', 0, -away, -1 end
	return 'TOPRIGHT', 'TOPRIGHT', -away, -away - window:TitleHeight(), -1
end

-- they're hung on the window, so only when they have to go to another side
local function PlaceInLine(window, rows)
	local tools = window.tools
	local point, corner, x, y, way = FindSpot(window, rows, #tools.line)
	if tools.point == point and tools.corner == corner then return end
	tools.point, tools.corner = point, corner
	for _, button in ipairs(tools.line) do
		Pin(button, point, window.frame, corner, x, y)
		x = x + way * (BUTTON.size + BUTTON.gap)
	end
end

local function FindAddSide(window, first, room)
	if window.frame:GetRight() + room < UIParent:GetWidth() then return 'right' end
	-- wall to wall, the panel behind the cog still has a plus
	return first:GetLeft() > room and 'left' or 'none'
end

local function PlaceAdd(window, rows)
	local tools, first = window.tools, rows[#rows][1].frame
	-- with more than one row the x sits on that side too
	local away = #rows > 1 and BUTTON.away + BUTTON.size + BUTTON.gap or ADD.away
	local side = FindAddSide(window, first, away + ADD.width)
	if tools.addSide == side then return end
	tools.addSide = side
	tools.add:SetShown(side ~= 'none')
	if side == 'right' then Pin(tools.add, 'LEFT', window.frame, 'RIGHT', away, 0) end
	if side == 'left' then Pin(tools.add, 'RIGHT', first, 'LEFT', -away, 0) end
end

local function PlaceTools(window, rows)
	PlaceInLine(window, rows)
	if window.tools.canAdd then PlaceAdd(window, rows) end
end

local function Arrange(window, rows, number, slot, loose, count)
	local tools = window.tools or Build(window)
	local isLast = number == #rows and slot == #rows[number]
	PaintPair(tools.beside, rows[number][slot + 1], true)
	PaintPair(tools.below, slot == 1 and rows[number + 1] and rows[number + 1][1] or nil, true)
	PaintPair(tools.loose, isLast and loose or nil, false)
	tools.close:SetShown(count > 1)
	tools.canAdd = isLast and not loose and count < DamageMeter.MOST_WINDOWS
	tools.add:SetShown(tools.canAdd)
	tools.line = tools.loose.other and { tools.close, tools.loose.link, tools.loose.swap } or { tools.close }
	tools.point, tools.addSide = nil, nil
	PlaceOnSeams(tools)
	PlaceTools(window, rows)
	tools:Show()
end

-- only while they're unlocked, and edit mode brings its own
function DamageMeter.HasHandles()
	return not BUI.GetDB().damageMeter.locked and not BUI.EditMode.isOpen
end

function DamageMeter.ShowTools()
	local open = DamageMeter.OpenWindows()
	if not DamageMeter.HasHandles() then
		for _, window in ipairs(open) do
			if window.tools then window.tools:Hide() end
		end
		return
	end
	local blocks = DamageMeter.Blocks()
	for index, rows in ipairs(blocks) do
		local following = blocks[index + 1]
		for number, row in ipairs(rows) do
			for slot, window in ipairs(row) do Arrange(window, rows, number, slot, following and following[1][1], #open) end
		end
	end
end

-- while you drag or resize, or the edge of the screen pushes them out
function DamageMeter.MoveTools(rows)
	for _, window in ipairs(DamageMeter.Flat(rows)) do
		if window.tools and window.tools:IsShown() then PlaceTools(window, rows) end
	end
end
