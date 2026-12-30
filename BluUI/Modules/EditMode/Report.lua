local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel
local Kit = BUI.Skinning.Kit

local REPORT = { width = 460, bottom = 185, words = 26, footer = 48, gap = 8 }
local ROW = { height = 38, most = 8 }

local window
local rows = {}

local function PointOut(...)
	wipe(EditMode.pointedOut)
	for _, thing in ipairs({ ... }) do EditMode.pointedOut[thing] = true end
	EditMode.PaintBoxes()
end

-- one you hid with the eye since then has no box, that's apart too
local function AreApart(clash)
	local small, big = EditMode.BoxOf(clash.small), EditMode.BoxOf(clash.big)
	return not small or not big or not EditMode.DoOverlap(small, big)
end

-- the ones it couldn't find a spot for stay in the list
local function MoveApart(clashes)
	local moving = {}
	for _, clash in ipairs(clashes) do
		if not tContains(moving, clash.small) then table.insert(moving, clash.small) end
	end
	EditMode.Slide(moving, function()
		EditMode.BeginStep(moving)
		for _, clash in ipairs(clashes) do
			if not AreApart(clash) then EditMode.GetOutOfTheWay(clash.small) end
		end
		EditMode.SettleLinks()
		EditMode.EndStep()
		EditMode.report = tFilter(EditMode.report, function(clash) return not AreApart(clash) end, true)
	end, EditMode.Refresh)
	PointOut()
	EditMode.RefreshWindows()
end

local function PaintRow(row)
	local isPointed = row:IsMouseOver()
	row.fill:SetShown(isPointed)
	if isPointed then PointOut(row.clash.small, row.clash.big) else PointOut() end
end

local function NewRow()
	local row = CreateFrame('Frame', nil, window)
	row:SetHeight(ROW.height)
	row:EnableMouse(true)
	row.fill = Kit.Fill(row, 'hover')
	row.fill:SetAllPoints()
	row.fill:Hide()
	local button = Kit.Button(row, 'Move apart', 'secondary', function() MoveApart({ row.clash }) end)
	button:SetPoint('RIGHT', -Panel.INSET, 0)
	button:HookScript('OnEnter', function() PaintRow(row) end)
	button:HookScript('OnLeave', function() PaintRow(row) end)
	row.words = Kit.Text(row, '', Panel.TEXT.label, 'muted')
	row.words:SetPoint('LEFT', Panel.INSET, 0)
	row.words:SetPoint('RIGHT', button, 'LEFT', -REPORT.gap, 0)
	row.words:SetWordWrap(false)
	row:SetScript('OnEnter', PaintRow)
	row:SetScript('OnLeave', PaintRow)
	return row
end

local function Build()
	window = Panel.Window(REPORT.width, 0, '')
	window:SetPoint('BOTTOM', 0, REPORT.bottom)
	BUI.BUILibClient.Controls.SharpButton(window, 'cross', 24, 'Close', EditMode.CloseReport):SetPoint('RIGHT', window, 'TOPRIGHT', -8, -Panel.HEADER / 2)
	window.words = Kit.Text(window, '', Panel.TEXT.label, 'muted')
	window.words:SetPoint('TOPLEFT', Panel.INSET, -Panel.HEADER)
	window.all = Kit.Button(window, 'Move all apart', 'secondary', function() MoveApart(EditMode.report) end)
	window.again = Kit.Button(window, 'Run it again', 'secondary', EditMode.StartFight)
	window.again:SetPoint('BOTTOMRIGHT', -Panel.INSET, REPORT.gap)
	window.all:SetPoint('BOTTOMLEFT', Panel.INSET, REPORT.gap)
end

local function ShowRows(clashes)
	local count = math.min(#clashes, ROW.most)
	for index = 1, count do
		local row, clash = BUI.Tools.PoolGet(rows, index, NewRow), clashes[index]
		row.clash = clash
		row.words:SetText(Panel.White(clash.small.name) .. ' and ' .. Panel.White(clash.big.name))
		row:SetPoint('TOPLEFT', 0, -Panel.HEADER - ROW.height * (index - 1))
		row:SetPoint('RIGHT')
		row:Show()
	end
	BUI.Tools.PoolHideFrom(rows, count + 1)
	return count * ROW.height
end

local function Words(clashes)
	if #clashes == 0 then return 'Everything that came up had its own spot.' end
	if #clashes > ROW.most then return ('And %d more'):format(#clashes - ROW.most) end
	return ''
end

local function Fill(clashes)
	window.title:SetText(#clashes > 0 and 'These were on top of each other' or 'Nothing is in the way')
	local height = Panel.HEADER + ShowRows(clashes)
	local words = Words(clashes)
	window.words:SetText(words)
	window.words:SetPoint('TOPLEFT', Panel.INSET, -height)
	if words ~= '' then height = height + REPORT.words end

	local hasMore = #clashes > 1
	local room = REPORT.width - Panel.INSET * 2
	local half = (room - REPORT.gap) / 2
	window.all:SetShown(hasMore)
	window.all:SetWidth(half)
	window.again:SetWidth(hasMore and half or room)
	window:SetHeight(height + REPORT.footer)
end

function EditMode.RefreshReport()
	local isShown = EditMode.report ~= nil and EditMode.mode == 'edit'
	if window then window:SetShown(isShown) end
	if not isShown then return end
	if not window then Build() end
	Fill(EditMode.report)
end

-- tells if there was one
function EditMode.CloseReport()
	if not EditMode.report then return false end
	EditMode.report = nil
	PointOut()
	EditMode.RefreshReport()
	return true
end
