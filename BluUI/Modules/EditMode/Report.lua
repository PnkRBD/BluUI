local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel
local Kit = BUI.Skinning.Kit

local REPORT = { width = 460, bottom = 185, words = 26, footer = 48, gap = 8 }
local ROW = { height = 38, most = 8 }

local window
local rows = {}

local function PointOut(thing)
	EditMode.pointedOut = thing
	EditMode.PaintBoxes()
end

-- more of it outside the screen than on it, by where it's saved
local function IsOutside(thing)
	local left, bottom, width, height = thing:SavedRect()
	if not left then return false end
	local x, y = left + width / 2, bottom + height / 2
	return x < 0 or y < 0 or x > UIParent:GetWidth() or y > UIParent:GetHeight()
end

-- just inside the closest edge. with nothing left to bring in the window goes
local function BringIn(things)
	EditMode.BeginStep(things)
	for _, thing in ipairs(things) do
		-- one that hangs on another came in with that one
		if IsOutside(thing) then
			thing:KeepOnScreen()
			thing:Apply()
			EditMode.SettleLinks()
		end
	end
	PointOut()
	EditMode.ShowStep()
	EditMode.report = tFilter(EditMode.report, IsOutside, true)
	if #EditMode.report == 0 then return EditMode.CloseReport() end
	EditMode.RefreshReport()
end

local function PaintRow(row)
	local isPointed = row:IsMouseOver()
	row.fill:SetShown(isPointed)
	PointOut(isPointed and row.thing or nil)
end

local function NewRow()
	local row = CreateFrame('Frame', nil, window)
	row:SetHeight(ROW.height)
	row:EnableMouse(true)
	row.fill = Kit.Fill(row, 'hover')
	row.fill:SetAllPoints()
	row.fill:Hide()
	row.fix = Kit.Button(row, 'Bring in', 'secondary', function() BringIn({ row.thing }) end)
	row.fix:SetPoint('RIGHT', -Panel.INSET, 0)
	row.fix:HookScript('OnEnter', function() PaintRow(row) end)
	row.fix:HookScript('OnLeave', function() PaintRow(row) end)
	row.words = Kit.Text(row, '', Panel.TEXT.label, 'muted')
	row.words:SetPoint('LEFT', Panel.INSET, 0)
	row.words:SetPoint('RIGHT', row.fix, 'LEFT', -REPORT.gap, 0)
	row.words:SetWordWrap(false)
	row:SetScript('OnEnter', PaintRow)
	row:SetScript('OnLeave', PaintRow)
	return row
end

local function Build()
	window = Panel.Window(REPORT.width, 0, 'These are outside your screen')
	window:SetPoint('BOTTOM', 0, REPORT.bottom)
	BUI.BUILibClient.Controls.SharpButton(window, 'cross', 24, 'Close', EditMode.CloseReport):SetPoint('RIGHT', window, 'TOPRIGHT', -8, -Panel.HEADER / 2)
	window.words = Kit.Text(window, '', Panel.TEXT.label, 'muted')
	window.words:SetPoint('TOPLEFT', Panel.INSET, -Panel.HEADER)
	window.all = Kit.Button(window, 'Bring all in', 'secondary', function() BringIn(EditMode.report) end)
	window.all:SetPoint('BOTTOMLEFT', Panel.INSET, REPORT.gap)
end

local function ShowRows(things)
	local count = math.min(#things, ROW.most)
	for index = 1, count do
		local row = BUI.Tools.PoolGet(rows, index, NewRow)
		row.thing = things[index]
		row.words:SetText(Panel.White(row.thing.name))
	end
	BUI.Tools.PoolHideFrom(rows, count + 1)
	return Panel.StackUp({ unpack(rows, 1, count) }, Panel.HEADER)
end

local function Fill(things)
	local height = ShowRows(things)
	local isLong = #things > ROW.most
	window.words:SetText(isLong and ('And %d more'):format(#things - ROW.most) or '')
	window.words:SetPoint('TOPLEFT', Panel.INSET, -height)
	if isLong then height = height + REPORT.words end

	-- one alone has its own button
	local hasAll = #things > 1
	window.all:SetShown(hasAll)
	window.all:SetWidth(REPORT.width - Panel.INSET * 2)
	window:SetHeight(height + (hasAll and REPORT.footer or REPORT.gap))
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

-- a profile from a bigger screen leaves pieces where you can't get at them. that's something to hear when you open
function EditMode.ReportOutside()
	local outside = {}
	for _, thing in ipairs(EditMode.things) do
		if EditMode.IsVisible(thing) and IsOutside(thing) then table.insert(outside, thing) end
	end
	if #outside == 0 then return end
	EditMode.report = outside
	EditMode.RefreshReport()
end
