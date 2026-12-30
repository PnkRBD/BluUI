local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel
local Kit = BUI.Skinning.Kit

-- the title can take two lines
local BOARD = { width = 212, pad = 15, gap = 12, lift = 12, tallest = 236 }
-- the inside ones are smaller, with a line around them
local CELLS = { width = 182, height = 116, gap = 4 }
local INSIDE = { width = 178, height = 112, pad = 4 }
local KIND = { height = 30, pad = 2 }
local POINTED = { 0.106, 0.196, 0.314 }
EditMode.TALLEST_BOARD = BOARD.tallest

local board, area, outline
local cells, kinds = {}, {}

local function PaintCell(cell)
	local isOn = cell.side.value == board.side
	cell.on:SetShown(isOn)
	cell.pointed:SetShown(not isOn and cell:IsMouseOver())
end

local function Pick(cell)
	local thing = board.thing
	EditMode.Change(thing, function()
		thing:Attach(thing:Parent(), cell.side.value)
		thing:KeepOnScreen()
	end)
end

local function NewShade(cell, color)
	local shade = cell:CreateTexture(nil, 'ARTWORK')
	shade:SetAllPoints()
	shade:SetColorTexture(unpack(color))
	return shade
end

local function NewCell()
	local cell = CreateFrame('Button', nil, area)
	Kit.Fill(cell, 'control'):SetAllPoints()
	cell.on, cell.pointed = NewShade(cell, EditMode.LINKED), NewShade(cell, POINTED)
	cell:SetScript('OnClick', Pick)
	cell:SetScript('OnEnter', PaintCell)
	cell:SetScript('OnLeave', PaintCell)
	return cell
end

local function PlaceCells()
	local place = board.isInside and INSIDE or CELLS
	local pad = board.isInside and INSIDE.pad or 0
	local width = (place.width - pad * 2 - CELLS.gap * 2) / 3
	local height = (place.height - pad * 2 - CELLS.gap * 2) / 3
	for index, cell in ipairs(cells) do
		local column, row = (index - 1) % 3, math.floor((index - 1) / 3)
		cell:SetSize(width, height)
		cell:SetPoint('TOPLEFT', area, 'CENTER', pad - place.width / 2 + column * (width + CELLS.gap), place.height / 2 - pad - row * (height + CELLS.gap))
	end
end

local function Paint()
	local sides = board.isInside and EditMode.SIDES.inside or EditMode.SIDES.outside
	for index, cell in ipairs(cells) do
		cell.side = sides[index]
		PaintCell(cell)
	end
	outline:SetShown(board.isInside)
	for _, kind in ipairs(kinds) do
		local isOn = kind.isInside == board.isInside
		kind.fill:SetShown(isOn)
		kind.text:SetAlpha(isOn and 1 or 0.6)
	end
end

-- only changes what the cells mean, nothing moves until you click one
local function ShowKind(isInside)
	board.isInside = isInside
	PlaceCells()
	Paint()
end

local function NewKind(track, text, isInside)
	local kind = CreateFrame('Button', nil, track)
	kind:SetSize((CELLS.width - KIND.pad * 2) / 2, KIND.height - KIND.pad * 2)
	kind.isInside = isInside
	kind.fill = Kit.Fill(kind, 'control', 'ARTWORK')
	kind.fill:SetAllPoints()
	kind.text = Kit.Text(kind, text, Panel.TEXT.label, 'text')
	kind.text:SetPoint('CENTER')
	kind:SetScript('OnClick', function() ShowKind(isInside) end)
	table.insert(kinds, kind)
	return kind
end

local function BuildKinds()
	local track = CreateFrame('Frame', nil, board)
	track:SetSize(CELLS.width, KIND.height)
	track:SetPoint('BOTTOM', 0, BOARD.pad)
	Kit.Fill(track, 'textbox'):SetAllPoints()
	NewKind(track, 'Outside', false):SetPoint('LEFT', KIND.pad, 0)
	NewKind(track, 'Inside', true):SetPoint('RIGHT', -KIND.pad, 0)
end

local function BuildCells()
	area = CreateFrame('Frame', nil, board)
	area:SetSize(CELLS.width, CELLS.height)
	area:SetPoint('BOTTOM', 0, BOARD.pad + KIND.height + BOARD.gap)
	area:SetFrameLevel(board:GetFrameLevel() + 2)
	outline = CreateFrame('Frame', nil, board)
	outline:SetSize(INSIDE.width, INSIDE.height)
	outline:SetPoint('CENTER', area)
	Kit.Box(outline, 'page', 'faint')
	for index = 1, #EditMode.SIDES.outside do cells[index] = NewCell() end
end

local function Build()
	board = CreateFrame('Frame', nil, EditMode.stage)
	board:SetFrameStrata('FULLSCREEN')
	board:SetWidth(BOARD.width)
	board:SetClampedToScreen(true)
	board:EnableMouse(true)
	board:Hide()
	Kit.Box(board, 'page', 'edge')
	board.title = Kit.Text(board, '', Panel.TEXT.title, 'text', CELLS.width)
	board.title:SetPoint('TOPLEFT', BOARD.pad, -BOARD.pad)
	BuildCells()
	BuildKinds()
end

function EditMode.CloseSideBoard()
	if board then board:Hide() end
end

local function Place(button, opensDown)
	board:SetHeight(BOARD.pad * 2 + BOARD.gap * 2 + Kit.Height(board.title) + CELLS.height + KIND.height)
	board:ClearAllPoints()
	if opensDown then
		board:SetPoint('TOPLEFT', button, 'BOTTOMLEFT', 0, -BOARD.lift)
	else
		board:SetPoint('BOTTOMLEFT', button, 'TOPLEFT', 0, BOARD.lift)
	end
end

-- gone when you pick another one, or when this one lets go
function EditMode.RefreshSideBoard(button, opensDown)
	if not board or not board:IsShown() then return end
	local parent, side = EditMode.selected:Parent()
	if not parent or board.thing ~= EditMode.selected then return board:Hide() end

	board.side = side
	board.title:SetText(EditMode.SideText(side, parent.name))
	Paint()
	Place(button, opensDown)
end

function EditMode.ToggleSideBoard(button, opensDown)
	if not board then Build() end
	board:SetShown(not board:IsShown())
	if not board:IsShown() then return end

	board.thing = EditMode.selected
	local _, side = board.thing:Parent()
	board.isInside = side:find('^INSIDE_') ~= nil
	PlaceCells()
	EditMode.RefreshSideBoard(button, opensDown)
end
