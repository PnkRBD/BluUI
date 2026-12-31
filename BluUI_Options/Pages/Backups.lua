local BUI = BluUI
local BUILib = BUI.BUILibClient
local Backups, Kinds = BUI.Backups, BUI.BackupKinds
local Kit = BUI.OptionsKit
local Controls, Layout, Modals = BUILib.Controls, BUILib.Layout, BUILib.Modals

local COLUMN = { type = 150, changes = 290, gap = 10 }
local TEXT = { width = 560, height = 440, inset = 24, top = 76, bottom = 66 }
local QUESTION = { height = 150, line = 18 }
local MOST_KINDS = 3
local MOST_NAMES = 6
local DAY = 24 * 60 * 60

local TYPES = { daily = 'Daily', weekly = 'Weekly', hand = 'By hand', restore = 'Before a restore', clear = 'Before a clear' }
local NOTHING = {}

local function DayName(moment)
	local day = date('%Y-%m-%d', moment)
	if day == date('%Y-%m-%d') then return 'Today' end
	if day == date('%Y-%m-%d', time() - DAY) then return 'Yesterday' end
	return date('%a, %b ', moment) .. date('*t', moment).day
end

local function Summary(changes)
	local words, count = {}, 0
	for _, kind in ipairs(Kinds) do
		local changed = #changes[kind.key]
		count = count + changed
		if changed > 0 then table.insert(words, changed .. ' ' .. (changed == 1 and kind.one or kind.many)) end
	end
	if count == 0 then return 'Same as now' end
	-- any longer doesn't fit
	if #words > MOST_KINDS then return count .. ' changes' end
	return table.concat(words, ', ') .. ' changed'
end

local function Names(changes)
	local names = {}
	for index = 1, math.min(#changes, MOST_NAMES) do names[index] = changes[index].name end
	local rest = #changes - MOST_NAMES
	return table.concat(names, ', ') .. (rest > 0 and ' and ' .. rest .. ' more' or '')
end

local function ShowText(ui, backup)
	local _, dialog, Close = Modals.CreateBase(TEXT.width, TEXT.height, true)
	Modals.CreateTitle(dialog, DayName(backup.time))
	Modals.CreateMessage(dialog, 'Press Ctrl+C')
	Modals.LayoutButtons(dialog, { { text = 'Done' } }, Close)

	local box = CreateFrame('Frame', nil, dialog)
	box:SetPoint('TOPLEFT', TEXT.inset, -TEXT.top)
	box:SetPoint('BOTTOMRIGHT', -TEXT.inset, TEXT.bottom)
	ui.Box(box, 'input', 'inputEdge')
	local width = TEXT.width - TEXT.inset * 2
	local scroll = Controls.ScrollFrame(box, width, TEXT.height - TEXT.top - TEXT.bottom, width - 24)

	local edit = CreateFrame('EditBox', nil, scroll.child)
	edit:SetPoint('TOPLEFT', 6, 0)
	edit:SetPoint('TOPRIGHT')
	edit:SetMultiLine(true)
	BUI.SetFont(edit, BUILib.Font, 11, '')
	Kit.Window():Paint(edit, 'text')
	edit:SetScript('OnSizeChanged', function(_, _, height) scroll:SetChildHeight(height) end)
	edit:SetScript('OnEscapePressed', Close)

	local text = Backups.Text(backup)
	local function Mark()
		edit:SetText(text)
		edit:SetFocus()
		edit:HighlightText()
	end
	edit:SetScript('OnTextChanged', function(_, isTyped)
		if isTyped then Mark() end
	end)
	edit:SetScript('OnMouseUp', function() edit:HighlightText() end)
	Mark()
end

local function AutomaticBoard(ui, parent, width)
	local settings = BUI.db.global.backups
	local board = ui.Board(parent, width, { compact = true, title = 'Automatic' })
	local left, right = board:AddHalves()
	local function AddSwitch(half, label, key, tip)
		local row, title = board:AddTools(label, tip, { half = half, Kit.Toggle(settings, label, key) })
		Kit.AddNote(ui, row, title, row.controls[1]):SetText('Keeps the last ' .. Backups.KEEP[key])
	end
	AddSwitch(left, 'Daily', 'daily', 'The first time you log in that day, if anything changed')
	AddSwitch(right, 'Weekly', 'weekly', 'The first time you log in after the weekly reset, if anything changed')
	return board
end

-- which line is open and what's different in there
local function NewView()
	local view = { changes = {}, skipped = {} }

	function view.ChangesOf(backup)
		view.changes[backup] = view.changes[backup] or Backups.Changes(backup)
		return view.changes[backup]
	end
	function view.IsOpen()
		return view.opened ~= nil
	end
	function view.Of(kind)
		return view.opened and view.ChangesOf(view.opened)[kind.key] or NOTHING
	end
	function view.Wanted()
		local wanted = {}
		for _, kind in ipairs(Kinds) do
			if #view.Of(kind) > 0 and not view.skipped[kind.key] then wanted[kind.key] = view.Of(kind) end
		end
		return wanted
	end
	return view
end

local function ConfirmDelete(backup, page)
	Modals.Confirm({
		title = 'Delete Backup',
		message = 'Delete the backup from ' .. DayName(backup.time) .. '?\n\nThis cannot be undone.',
		confirmText = 'Delete',
		onConfirm = function()
			Backups.Delete(backup)
			Kit.RebuildPane(page)
		end,
	})
end

local function AfterRestore(name, missed, needsReload)
	local note = missed > 0 and Kit.Plural(missed, 'thing') .. ' could not come back.' or 'What you had is at the top of the list.'
	if not needsReload then
		Kit.Notify('Restored ' .. name, note)
		return
	end
	Modals.Confirm({
		title = 'Restored ' .. name, message = note .. ' Reload to apply.',
		confirmText = 'Reload Now', cancelText = 'Later', fullscreen = true,
		onConfirm = BUI.Reload,
	})
end

local function AskRestore(backup, wanted)
	local lines = {}
	for _, kind in ipairs(Kinds) do
		if wanted[kind.key] then table.insert(lines, kind.name .. ': ' .. Names(wanted[kind.key])) end
	end

	local name = DayName(backup.time)
	Modals.Confirm({
		title = 'Restore ' .. name .. '?',
		message = table.concat(lines, '\n'),
		-- a long list of names takes two lines
		height = QUESTION.height + #lines * QUESTION.line * 2,
		confirmText = 'Restore',
		onConfirm = function()
			if InCombatLockdown() then
				Kit.Warn('Not in combat', 'Try again after the fight')
				return
			end
			local missed, needsReload = Backups.Restore(backup, wanted)
			Kit.RebuildPage()
			AfterRestore(name, missed, needsReload)
		end,
	})
end

local function AddBackup(ui, board, backup, view, page)
	local row, title = board:AddTools(DayName(backup.time), nil, {
		{ icon = 'copy', tooltip = 'Copy as text', onClick = function() ShowText(ui, backup) end },
		{ slot = 'erase', icon = 'x', size = Layout.ERASE_SIZE, hover = 'danger', tooltip = 'Delete', onClick = function() ConfirmDelete(backup, page) end },
	})
	title:SetPoint('RIGHT', row, 'LEFT', COLUMN.type - COLUMN.gap, 0)
	ui.Text(row, TYPES[backup.type], 12, 'text'):SetPoint('LEFT', COLUMN.type, 0)
	local changes = ui.Text(row, '', 12, 'text')
	changes:SetPoint('LEFT', COLUMN.changes, 0)
	changes:SetPoint('RIGHT', row.controls[1], 'LEFT', -COLUMN.gap, 0)
	changes:SetWordWrap(false)

	local open = ui.Fill(row, 'hover', 'BACKGROUND')
	open:SetAllPoints()
	ui.Bind(row, function() open:SetShown(view.opened == backup) end)

	ui.Hover(row)
	Layout.RowTip(row, function() return date('%A, %B %d, %H:%M', backup.time) end)
	row:SetScript('OnMouseUp', function() view.Toggle(backup) end)
	return changes
end

local function AddKind(ui, board, half, kind, view)
	local row, title = board:AddTools(kind.name, nil, {
		half = half,
		disabled = function() return #view.Of(kind) == 0 end,
		{
			get = function() return #view.Of(kind) > 0 and not view.skipped[kind.key] end,
			set = function(isWanted) view.skipped[kind.key] = not isWanted end,
		},
	})
	Layout.RowTip(row, function() return Names(view.Of(kind)) end)
	local note = Kit.AddNote(ui, row, title, row.controls[1])
	ui.Bind(note, function() note:SetText(#view.Of(kind) > 0 and Names(view.Of(kind)) or 'Same as now') end)
end

local function AddRestore(ui, board, view)
	local row = board:AddRow('')
	local button = ui.Button(row, 'Restore', 'bright', function() AskRestore(view.opened, view.Wanted()) end)
	button:SetPoint('RIGHT', -ui.ROW_INSET, 0)
	local note = ui.Text(row, '', 12, 'text')
	note:SetPoint('RIGHT', button, 'LEFT', -COLUMN.gap, 0)

	local function IsEmpty()
		return next(view.Wanted()) == nil
	end
	ui.Bind(note, function() note:SetText(IsEmpty() and 'Nothing to restore' or 'What you have now is saved first') end)
	Layout.DisableWhen(Kit.Window(), IsEmpty, row, { button }):SetAllPoints(button)
end

-- it's always the same rows, they move under the line you click
local function AddDetail(ui, board, view)
	local first = #board.rows + 1
	Kit.AddInPairs(board, #Kinds, function(half, index) AddKind(ui, board, half, Kinds[index], view) end)
	AddRestore(ui, board, view)
	local detail = {}
	for index = first, #board.rows do
		board.rows[index].isWanted = view.IsOpen
		table.insert(detail, board.rows[index])
	end
	return detail
end

local function ListBoard(ui, parent, width, page)
	local board = ui.Board(parent, width, { compact = true, title = 'Backups' })
	Kit.AddTitleButton(ui, board, 'save', 14, 'Back up now', function()
		Backups.Take('hand')
		Kit.Notify('Backed up', 'It stays until you delete it')
		Kit.RebuildPane(page)
	end)

	local list = CopyTable(Backups.List(), true)
	if #list == 0 then
		board:AddRow('Nothing here yet')
		return board
	end

	local view, texts = NewView(), {}
	for index, backup in ipairs(list) do texts[index] = AddBackup(ui, board, backup, view, page) end
	local lines = CopyTable(board.rows, true)
	local detail = AddDetail(ui, board, view)

	function view.Toggle(backup)
		view.opened = view.opened ~= backup and backup or nil
		wipe(view.skipped)
		wipe(board.rows)
		for index, line in ipairs(lines) do
			table.insert(board.rows, line)
			if list[index] == (view.opened or list[1]) then tAppendAll(board.rows, detail) end
		end
		page:Resize()
		Kit.Repaint()
	end

	local ticker
	parent:HookScript('OnShow', function()
		local index = 0
		-- one a frame, all of them at once is a freeze
		ticker = C_Timer.NewTicker(0, function()
			index = index + 1
			texts[index]:SetText(Summary(view.ChangesOf(list[index])))
		end, #list)
	end)
	parent:HookScript('OnHide', function()
		ticker:Cancel()
		if view.opened then view.Toggle(view.opened) end
		wipe(view.changes)
		Backups.Forget()
	end)
	return board
end

BUI.BackupsPage = {}

function BUI.BackupsPage.Sections(ui, parent, width, page)
	return { AutomaticBoard(ui, parent, width), ListBoard(ui, parent, width, page) }
end
