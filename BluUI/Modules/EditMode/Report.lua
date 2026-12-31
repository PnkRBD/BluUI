local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel
local Kit = BUI.Skinning.Kit

local REPORT = { width = 460, bottom = 185, words = 26, footer = 48, gap = 8 }
local ROW = { height = 38, most = 8 }

local window
local rows = {}
-- what the list is about right now
local about

local function PointOut(...)
	wipe(EditMode.pointedOut)
	for _, thing in ipairs({ ... }) do EditMode.pointedOut[thing] = true end
	EditMode.PaintBoxes()
end

local function DropFixed()
	EditMode.report = tFilter(EditMode.report, function(entry) return not about.IsFixed(entry) end, true)
end

-- one you hid with the eye since then has no box, that's apart too
local function AreApart(clash)
	local small, big = EditMode.BoxOf(clash.small), EditMode.BoxOf(clash.big)
	return not small or not big or not EditMode.DoOverlap(small, big)
end

-- the ones it couldn't find a spot for stay in the list
local function MoveApart(clashes)
	local moving = {}
	for _, clash in ipairs(clashes) do tInsertUnique(moving, clash.small) end
	EditMode.Slide(moving, function()
		EditMode.BeginStep(moving)
		for _, clash in ipairs(clashes) do
			if not AreApart(clash) then EditMode.GetOutOfTheWay(clash.small) end
		end
		EditMode.SettleLinks()
		EditMode.EndStep()
		DropFixed()
	end, EditMode.Refresh)
	PointOut()
	EditMode.RefreshWindows()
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
	DropFixed()
	if #EditMode.report == 0 then return EditMode.CloseReport() end
	EditMode.RefreshReport()
end

-- an entry is two pieces that sat on each other in the test fight, or one that's outside the screen
local ABOUT = {
	clashes = {
		title = 'These were on top of each other', none = 'Nothing is in the way', noneWords = 'Everything that came up had its own spot.',
		fix = 'Move apart', fixAll = 'Move all apart', hasAgain = true,
		Fix = MoveApart,
		IsFixed = AreApart,
		Words = function(clash) return Panel.White(clash.small.name) .. ' and ' .. Panel.White(clash.big.name) end,
		Pieces = function(clash) return clash.small, clash.big end,
	},
	outside = {
		title = 'These are outside your screen',
		fix = 'Bring in', fixAll = 'Bring all in',
		Fix = BringIn,
		IsFixed = function(thing) return not IsOutside(thing) end,
		Words = function(thing) return Panel.White(thing.name) end,
		Pieces = function(thing) return thing end,
	},
}

function EditMode.Report(kind, entries)
	about, EditMode.report = ABOUT[kind], entries
end

local function PaintRow(row)
	local isPointed = row:IsMouseOver()
	row.fill:SetShown(isPointed)
	if isPointed then PointOut(about.Pieces(row.entry)) else PointOut() end
end

local function NewRow()
	local row = CreateFrame('Frame', nil, window)
	row:SetHeight(ROW.height)
	row:EnableMouse(true)
	row.fill = Kit.Fill(row, 'hover')
	row.fill:SetAllPoints()
	row.fill:Hide()
	row.fix = Kit.Button(row, '', 'secondary', function() about.Fix({ row.entry }) end)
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
	window = Panel.Window(REPORT.width, 0, '')
	window:SetPoint('BOTTOM', 0, REPORT.bottom)
	BUI.BUILibClient.Controls.SharpButton(window, 'cross', 24, 'Close', EditMode.CloseReport):SetPoint('RIGHT', window, 'TOPRIGHT', -8, -Panel.HEADER / 2)
	window.words = Kit.Text(window, '', Panel.TEXT.label, 'muted')
	window.words:SetPoint('TOPLEFT', Panel.INSET, -Panel.HEADER)
	window.all = Kit.Button(window, '', 'secondary', function() about.Fix(EditMode.report) end)
	window.again = Kit.Button(window, 'Run it again', 'secondary', EditMode.StartFight)
	window.again:SetPoint('BOTTOMRIGHT', -Panel.INSET, REPORT.gap)
	window.all:SetPoint('BOTTOMLEFT', Panel.INSET, REPORT.gap)
end

local function ShowRows(entries)
	local count = math.min(#entries, ROW.most)
	for index = 1, count do
		local row, entry = BUI.Tools.PoolGet(rows, index, NewRow), entries[index]
		row.entry = entry
		row.fix:SetText(about.fix)
		row.words:SetText(about.Words(entry))
	end
	BUI.Tools.PoolHideFrom(rows, count + 1)
	return Panel.StackUp({ unpack(rows, 1, count) }, Panel.HEADER)
end

local function Words(entries)
	if #entries == 0 then return about.noneWords end
	if #entries > ROW.most then return ('And %d more'):format(#entries - ROW.most) end
	return ''
end

-- the two at the bottom share the width, one alone gets all of it
local function ShowFooter(hasAll)
	local room = REPORT.width - Panel.INSET * 2
	local half = (room - REPORT.gap) / 2
	local hasBoth = hasAll and about.hasAgain
	window.all:SetShown(hasAll)
	window.all:SetText(about.fixAll)
	window.all:SetWidth(hasBoth and half or room)
	window.again:SetShown(about.hasAgain == true)
	window.again:SetWidth(hasBoth and half or room)
	return (hasAll or about.hasAgain) and REPORT.footer or REPORT.gap
end

local function Fill(entries)
	window.title:SetText(#entries > 0 and about.title or about.none)
	local height = ShowRows(entries)
	local words = Words(entries)
	window.words:SetText(words)
	window.words:SetPoint('TOPLEFT', Panel.INSET, -height)
	if words ~= '' then height = height + REPORT.words end
	window:SetHeight(height + ShowFooter(#entries > 1))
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
	EditMode.Report('outside', outside)
	EditMode.RefreshReport()
end
