local BUI = BluUI
local BUILib = BUI.BUILibClient
local Kit = BUI.OptionsKit
local SpecProfiles = BUI.SpecProfiles
local Controls, Layout, Modals, Toast = BUILib.Controls, BUILib.Layout, BUILib.Modals, BUILib.Toast

local CHARACTERS_SHOWN = 8
local COUNT = { x = 200, gap = 10 }
local NOTE = { gap = 8, alpha = 0.8 }
-- true and not a word, somebody will name a profile that
local BY_SPEC = true
local LINE = { inset = 12, clearRoom = 56, gap = 10 }

local RAIL_GROUPS = {
	{ title = 'Manage', items = {
		{ id = 'profiles', label = 'Profiles', icon = 'card' },
		{ id = 'share', label = 'Export and import', icon = 'copy' },
		{ id = 'addons', label = 'Addons', icon = 'modules5' },
	} },
}

local isShowingAll = false
-- the one that just went on by spec, its box opens by itself
local justSplit

local function Notify(title, message)
	Toast.Success(title, message, { style = 'bar', parent = Kit.Window().frame })
end

local function Warn(title, message)
	Toast.Error(title, message, { style = 'bar', parent = Kit.Window().frame })
end

local function Plural(count, noun)
	return count .. ' ' .. noun .. (count == 1 and '' or 's')
end

local function SortedProfiles()
	local names = BUI.db:GetProfiles()
	table.sort(names, function(first, second) return first:lower() < second:lower() end)
	return names
end

local function MoveEveryone(oldName, newName)
	local global, profileKeys = BUI.db.global, BUI.db.sv.profileKeys
	if global.defaultProfile == oldName then global.defaultProfile = newName end
	for character, name in pairs(profileKeys) do
		if name == oldName then profileKeys[character] = newName end
	end
	for _, character in pairs(BUI.db.sv.char) do
		local specProfiles = character.specProfiles
		for specID, name in pairs(specProfiles and specProfiles.map or {}) do
			if name == oldName then specProfiles.map[specID] = newName end
		end
	end
end

local function CreateProfile(name, copyFrom)
	local previous = BUI.db:GetCurrentProfile()
	BUI._suppressProfileCallback = true
	BUI.db:SetProfile(name)
	if copyFrom then
		BUI.db:CopyProfile(copyFrom, true)
	else
		BUI.ExportImport.ApplyDefaultProfile(BUI.GetDB())
	end
	BUI.MigrateProfile(BUI.GetDB())
	BUI.db:SetProfile(previous)
	BUI._suppressProfileCallback = nil
	BUI.ExportImport.RefreshAllModules()
	Notify('Created "' .. name .. '"', 'Pick it next to a character to use it')
end

local function RenameProfile(oldName, newName)
	-- no rename in the library, so it's a copy and the old one goes
	local previous = BUI.db:GetCurrentProfile()
	BUI._suppressProfileCallback = true
	BUI.db:SetProfile(newName)
	BUI.db:CopyProfile(oldName, true)
	if previous ~= oldName then BUI.db:SetProfile(previous) end
	MoveEveryone(oldName, newName)
	BUI.db:DeleteProfile(oldName, true)
	BUI._suppressProfileCallback = nil

	Notify('Renamed to "' .. newName .. '"', 'Was "' .. oldName .. '"')
	BUI.ExportImport.RefreshAllModules()
end

local function DeleteProfile(name)
	-- first, or the library forgets those characters
	MoveEveryone(name, 'Default')
	BUI.db:DeleteProfile(name, true)
	Notify('Deleted "' .. name .. '"', 'Characters that used it are on Default')
	Kit.RebuildPage()
end

local function UseEverywhere(name)
	BUI.db.global.defaultProfile = name
	for character in pairs(BUI.db.sv.profileKeys) do SpecProfiles.Use(character, name) end
	Notify('"' .. name .. '" set on every character', 'New characters will start on it too')
	Kit.RebuildPage()
end

local function AskName(spec)
	spec.maxLetters = 50
	function spec.onConfirm(text)
		local name = strtrim(text)
		if name == '' or name == spec.currentName then return end
		if tContains(BUI.db:GetProfiles(), name) then
			Warn('Name already taken', 'A profile called "' .. name .. '" already exists.')
			return
		end
		spec.onName(name)
	end
	Modals.Input(spec)
end

local function AskNew()
	AskName({
		title = 'New Profile',
		message = 'Starts from BluUI defaults.',
		defaultText = '',
		confirmText = 'Create',
		onName = function(name) CreateProfile(name) end,
	})
end

local function AskCopy(source)
	AskName({
		title = 'Copy Profile',
		message = 'Name the copy of "' .. source .. '".',
		defaultText = source .. ' Copy',
		confirmText = 'Create',
		onName = function(name) CreateProfile(name, source) end,
	})
end

local function AskRename(oldName)
	AskName({
		title = 'Rename Profile',
		message = 'New name for "' .. oldName .. '".',
		defaultText = oldName,
		currentName = oldName,
		confirmText = 'Rename',
		onName = function(name) RenameProfile(oldName, name) end,
	})
end

local function ConfirmReset(name)
	Modals.Confirm({
		title = 'Reset Profile',
		message = 'Put every setting in "' .. name .. '" back to BluUI defaults?\n\nThis cannot be undone.',
		confirmText = 'Reset',
		onConfirm = function()
			BUI.db:ResetProfile()
			Notify('Reset "' .. name .. '"', 'Back to BluUI defaults')
		end,
	})
end

local function ConfirmCopyIn(name, source)
	Modals.Confirm({
		title = 'Copy Settings',
		message = 'Replace everything in "' .. name .. '" with the settings from "' .. source .. '"?\n\n"' .. source .. '" itself is left alone.',
		confirmText = 'Copy',
		onConfirm = function()
			BUI.db:CopyProfile(source, true)
			Notify('Copied "' .. source .. '"', 'Into "' .. name .. '"')
		end,
	})
end

local function ConfirmEverywhere(name)
	Modals.Confirm({
		title = 'Use Everywhere',
		message = 'Put all of your characters on "' .. name
			.. '", including ones you create later? The ones on By spec stop switching.\n\nTo undo this, set each character back by hand.',
		confirmText = 'Apply',
		onConfirm = function() UseEverywhere(name) end,
	})
end

local function ConfirmDelete(name)
	Modals.Confirm({
		title = 'Delete Profile',
		message = 'Delete "' .. name .. '" and every setting stored in it?\n\nThis cannot be undone.',
		confirmText = 'Delete',
		onConfirm = function() DeleteProfile(name) end,
	})
end

local function OpenMenu(items, anchor)
	Controls.ContextMenu(items, {
		width = 260, anchor = anchor, window = Kit.Window(),
		point = 'TOPRIGHT', relPt = 'BOTTOMRIGHT', offsetY = -4,
	})
end

local function OpenCopyMenu(name, anchor)
	local items = { { text = 'COPY INTO ' .. name:upper(), title = true } }
	for _, source in ipairs(SortedProfiles()) do
		if source ~= name then
			table.insert(items, { text = source, callback = function() ConfirmCopyIn(name, source) end })
		end
	end
	if #items == 1 then table.insert(items, { text = 'No other profiles', disabled = true }) end
	OpenMenu(items, anchor)
end

local function OpenProfileMenu(name, anchor)
	local items = {}
	if name == BUI.db:GetCurrentProfile() then
		items[1] = { text = 'Reset to defaults', callback = function() ConfirmReset(name) end }
		-- wait for this menu to close, or it takes the next one with it
		items[2] = { text = 'Copy another profile in...', callback = function() BUILib.Defer(function() OpenCopyMenu(name, anchor) end) end }
	end
	table.insert(items, { text = 'Use on every character', callback = function() ConfirmEverywhere(name) end })
	OpenMenu(items, anchor)
end

-- you first, then whoever was on last
local function SortedCharacters()
	local lastSeen = {}
	for character in pairs(BUI.db.sv.profileKeys) do lastSeen[character] = select(2, SpecProfiles.Known(character)) or 0 end
	lastSeen[BUI.db.keys.char] = math.huge

	local characters = GetKeysArray(lastSeen)
	table.sort(characters, function(first, second)
		if lastSeen[first] ~= lastSeen[second] then return lastSeen[first] > lastSeen[second] end
		return first < second
	end)
	return characters
end

local function ProfileEntries()
	local entries = {}
	for index, name in ipairs(SortedProfiles()) do entries[index] = { value = name, text = name } end
	return entries
end

local function ProfileTool(character, canSplit, page)
	local entries = ProfileEntries()
	if canSplit then table.insert(entries, 1, { value = BY_SPEC, text = 'By spec' }) end
	return {
		-- last in the row, so they line up with or without a cog
		slot = 'box', entries = entries,
		get = function() return SpecProfiles.IsOn(character) or BUI.db.sv.profileKeys[character] end,
		set = function(value)
			if value == BY_SPEC then
				justSplit = character
				SpecProfiles.Start(character)
			else
				SpecProfiles.Use(character, value)
			end
			Kit.RebuildPane(page)
		end,
	}
end

local function SpecTool(character, specs)
	local options = {}
	for index, spec in ipairs(specs) do
		options[index] = {
			label = spec.name, entries = ProfileEntries(),
			get = function() return SpecProfiles.ProfileFor(character, spec.id) end,
			set = function(name) SpecProfiles.Give(character, spec.id, name) end,
		}
	end
	return { key = 'specs', width = 270, options = options }
end

local function SpecSummary(character, specs)
	local lines = {}
	for index, spec in ipairs(specs) do lines[index] = spec.name .. ': ' .. SpecProfiles.ProfileFor(character, spec.id) end
	return table.concat(lines, '\n')
end

local function OpenIfNew(character, cog)
	-- the page can build twice after a switch, only one of them is still there
	if justSplit ~= character or not cog:IsVisible() then return end
	justSplit = nil
	cog:Click()
end

-- small print right behind the name
local function AddNote(ui, row, title, control)
	title:SetWidth(0)
	local note = ui.Text(row, '', 11, 'text')
	note:SetPoint('LEFT', title, 'RIGHT', NOTE.gap, 0)
	note:SetPoint('RIGHT', control, 'LEFT', -NOTE.gap, 0)
	note:SetWordWrap(false)
	note:SetAlpha(NOTE.alpha)
	return note
end

local function AddInPairs(board, count, Add)
	for index = 1, count, 2 do
		local left, right, line = board:AddHalves()
		Add(left, index)
		if index < count then Add(right, index + 1) else line:Hide() end
	end
end

local function AddCharacter(ui, board, half, character, page)
	local name, realm = character:match('^(.-) %- (.+)$')
	local specs, isOn = SpecProfiles.SpecsOf(character), SpecProfiles.IsOn(character)
	-- it can be on without us knowing the class, from before anybody wrote that down
	local tools = { half = half, ProfileTool(character, isOn or #specs > 0, page) }
	if isOn and #specs > 0 then table.insert(tools, SpecTool(character, specs)) end

	local row, title = board:AddTools(name .. ' ' .. realm, nil, tools)
	local class = SpecProfiles.Known(character)
	title:SetText(class and RAID_CLASS_COLORS[class]:WrapTextInColorCode(name) or name)
	local cog = row.controls.specs
	AddNote(ui, row, title, cog or row.controls[1]):SetText(realm)

	if not cog then return end
	Layout.RowTip(cog, function() return SpecSummary(character, specs) end)
	BUILib.Defer(function() OpenIfNew(character, cog) end)
end

local function AddMoreRow(ui, board, characters, page)
	-- their names too, so the search finds this row
	local names = table.concat(characters, ' ', CHARACTERS_SHOWN + 1)
	local row, title = board:AddRow(#characters - CHARACTERS_SHOWN .. ' more', nil, nil, names)
	title:ClearAllPoints()
	title:SetPoint('CENTER')
	ui.Hover(row)
	row:EnableMouse(true)
	row:SetScript('OnMouseUp', function()
		isShowingAll = true
		Kit.RebuildPane(page)
	end)
end

local function CharacterBoard(ui, parent, width, page)
	local board = ui.Board(parent, width, { compact = true, title = 'Characters' })
	local characters = SortedCharacters()
	local isFolded = #characters > CHARACTERS_SHOWN and not isShowingAll
	AddInPairs(board, isFolded and CHARACTERS_SHOWN or #characters, function(half, index)
		AddCharacter(ui, board, half, characters[index], page)
	end)
	if isFolded then AddMoreRow(ui, board, characters, page) end
	return board
end

local function AddProfile(ui, board, name)
	local isDefault, isMine = name == 'Default', name == BUI.db:GetCurrentProfile()
	local row, title
	row, title = board:AddTools(name, nil, {
		{ icon = 'copy', tooltip = 'Make a copy', onClick = function() AskCopy(name) end },
		{
			icon = 'pencil', tooltip = 'Rename', onClick = function() AskRename(name) end,
			disabled = function() return isDefault end, disabledTip = 'Default keeps its name',
		},
		{ key = 'more', icon = 'cog', tooltip = 'Options', onClick = function() OpenProfileMenu(name, row.controls.more) end },
		{
			slot = 'erase', icon = 'x', size = Layout.ERASE_SIZE, hover = 'danger', tooltip = 'Delete', onClick = function() ConfirmDelete(name) end,
			disabled = function() return isDefault or isMine end,
			disabledTip = isMine and 'You are on it, so it can\'t be deleted' or 'Default can\'t be deleted',
		},
	})
	title:SetPoint('RIGHT', row, 'LEFT', COUNT.x - COUNT.gap, 0)
	Layout.RowTip(row, function() return title:IsTruncated() and name end)

	local count = ui.Text(row, '', 12, 'text')
	count:SetPoint('LEFT', COUNT.x, 0)
	ui.Bind(count, function() count:SetText(Plural(Kit.ProfileUsers(name), 'character')) end)
end

local function ProfileBoard(ui, parent, width)
	local board = ui.Board(parent, width, { compact = true, title = 'Profiles' })
	Kit.AddPlus(ui, board, 'New profile', AskNew)
	for _, name in ipairs(SortedProfiles()) do AddProfile(ui, board, name) end
	return board
end

local function ProfilesPane(ui, parent, width, page)
	return { CharacterBoard(ui, parent, width, page), ProfileBoard(ui, parent, width) }
end

-- a whole profile is way too long for a row, so only its first line shows
local function LineEdit(ui, box, width)
	local area = CreateFrame('Frame', nil, box)
	area:SetPoint('TOPLEFT', ui.ROW_INSET - LINE.inset, 0)
	area:SetPoint('BOTTOMLEFT', ui.ROW_INSET - LINE.inset, 0)
	area:SetWidth(width)
	local edit, scroll = Kit.TextBox(area, LINE.inset)
	scroll:EnableMouseWheel(false)
	edit:SetSpacing(LINE.inset)
	-- hidden rows don't know how wide they are
	edit:SetWidth(width - LINE.inset * 2)
	return edit, area
end

local function AddLine(ui, board, search)
	local row = board:AddRow('', nil, nil, search)
	local box = CreateFrame('Frame', nil, row)
	box:SetAllPoints()
	ui.Box(box, 'input', 'inputEdge')
	return box
end

local function ExportBoard(ui, parent, width, page)
	local board = ui.Board(parent, width, { compact = true, title = 'Export' })
	local name = BUI.db:GetCurrentProfile()
	local text, box, edit

	local function Show(newText)
		text = newText
		if text then box:RegisterEvent('MODIFIER_STATE_CHANGED') else box:UnregisterEvent('MODIFIER_STATE_CHANGED') end
		page:Resize()
	end
	local function Mark()
		edit:SetText(text)
		edit:SetFocus()
		edit:HighlightText()
	end

	board:AddTools('Profile', 'Export turns it into text you can send to somebody', {
		{
			entries = ProfileEntries(),
			get = function() return name end,
			set = function(value)
				name = value
				Show(nil)
			end,
		},
		{
			text = 'Export', style = 'control',
			onClick = function()
				Show(BUI.ExportImport.ExportSettings(name))
				Mark()
			end,
		},
	})

	board:AddHeading(4)
	box = AddLine(ui, board, 'copy string')
	board:ShowWhen(function() return text ~= nil end)
	local hint = ui.Text(box, 'Press Ctrl+C', 12, 'text')
	hint:SetPoint('RIGHT', -ui.ROW_INSET, 0)
	edit = LineEdit(ui, box, width - 115)
	edit:SetScript('OnMouseUp', function() edit:HighlightText() end)
	edit:SetScript('OnTextChanged', function(_, isTyped)
		if isTyped then Mark() end
	end)
	-- any click takes the keyboard away while it still looks marked, and then Ctrl+C opens your character
	box:SetScript('OnEvent', function(_, _, key, isDown)
		if isDown ~= 1 or not key:find('CTRL') or GetCurrentKeyBoardFocus() then return end
		if Kit.Window().frame:IsMouseOver() then Mark() end
	end)

	-- it's old by the time you come back
	parent:HookScript('OnHide', function() Show(nil) end)
	return board
end

local function ReadProfile(text)
	local data, problem = BUI.ExportImport.DecodeImportString(text)
	if not data then return nil, problem end

	local name = BUI.ExportImport.ProfileName(data)
	local mine = BUI.db.profiles[name]
	return {
		name = name, data = data, isNew = not mine, text = strtrim(text):sub(1, 200),
		-- older ones just say 2
		madeWith = type(data._version) == 'string' and 'made with v' .. data._version or '',
		parts = BUI.ImportParts.Compare(data, mine or {}),
	}
end

local function WantedSections(profile)
	local sections = {}
	for _, part in ipairs(profile.parts) do
		if part.isWanted then
			for _, section in ipairs(part.changed) do table.insert(sections, section.key) end
		end
	end
	return sections
end

local function ImportProfile(profile)
	local function Start()
		BUI.ExportImport.StartImport(profile.data, WantedSections(profile))
	end
	if profile.isNew then
		Start()
		return
	end

	Modals.Confirm({
		title = 'Profile Exists',
		message = 'You already have a profile called "' .. profile.name .. '".\n\nReplace the parts you picked?',
		confirmText = 'Replace',
		onConfirm = Start,
	})
end

local function AddPasteLine(ui, board, width, share)
	local box = AddLine(ui, board, 'import paste string')
	local label = ui.Text(box, '', 12, 'text')
	label:SetPoint('LEFT', ui.ROW_INSET, 0)
	label:SetPoint('RIGHT', -LINE.clearRoom, 0)
	label:SetWordWrap(false)

	local edit, area = LineEdit(ui, box, width - LINE.clearRoom)
	local function Read()
		local profile, problem = ReadProfile(edit:GetText())
		edit:SetText('')
		if profile then share.Show(profile) else Warn('Could not read that', problem) end
	end
	edit:SetScript('OnTextChanged', function(_, isTyped)
		if isTyped then BUILib.Defer(Read) end
	end)

	local clear = ui.IconButton(box, 'x', 'Clear', function()
		share.Clear()
		edit:SetFocus()
	end, 'danger', Layout.ERASE_SIZE)
	clear:SetPoint('RIGHT', -ui.ROW_INSET, 0)
	ui.Bind(box, function()
		local isPasted = share.IsPasted()
		label:SetText(share.profile.text)
		area:SetShown(not isPasted)
		clear:SetShown(isPasted)
	end)
end

local function AddFound(ui, board, share)
	board:AddHeading(LINE.gap)
	local row, title = board:AddRow('', nil, nil, 'import')
	board:ShowWhen(share.IsPasted)
	local button = ui.Button(row, 'Import', 'bright', function() ImportProfile(share.profile) end)
	button:SetPoint('RIGHT', -ui.ROW_INSET, 0)
	local blocker = Layout.DisableWhen(Kit.Window(), function() return #WantedSections(share.profile) == 0 end, row, { button })
	blocker:SetAllPoints(button)
	Layout.RowTip(blocker, 'Nothing picked')

	local note = AddNote(ui, row, title, button)
	ui.Bind(row, function()
		title:SetText(share.profile.name)
		note:SetText(share.profile.madeWith)
	end)
end

local function PartNote(part, isNew)
	if not part.isThere then return 'Not in there' end
	if #part.changed > 0 then return #part.changed .. ' different' end
	return isNew and 'Same as default' or 'Same as yours'
end

local function PartTip(part)
	local names = {}
	for index, section in ipairs(part.changed) do names[index] = section.name end
	return table.concat(names, '\n')
end

local function AddPart(ui, board, half, index, share)
	local function Part()
		return share.profile.parts[index]
	end

	local row, title = board:AddTools(Part().name, nil, {
		half = half,
		disabled = function() return #Part().changed == 0 end,
		{
			get = function() return Part().isWanted end,
			set = function(isWanted) Part().isWanted = isWanted end,
		},
	})
	board:ShowWhen(share.IsPasted)
	Layout.RowTip(row, function() return PartTip(Part()) end)
	local note = AddNote(ui, row, title, row.controls[1])
	ui.Bind(note, function() note:SetText(PartNote(Part(), share.profile.isNew)) end)
end

local function ImportBoard(ui, parent, width, page)
	local board = ui.Board(parent, width, { compact = true, title = 'Import' })
	local nothing = { name = '', madeWith = '', text = 'Click here and press Ctrl+V', parts = BUI.ImportParts.Compare({}, {}) }
	local share = { profile = nothing }

	function share.IsPasted()
		return share.profile ~= nothing
	end
	function share.Show(profile)
		share.profile = profile
		page:Resize()
		Kit.Repaint()
	end
	function share.Clear()
		share.Show(nothing)
	end

	AddPasteLine(ui, board, width, share)
	AddFound(ui, board, share)
	board:AddHeading(LINE.gap)
	AddInPairs(board, #nothing.parts, function(half, index) AddPart(ui, board, half, index, share) end)
	parent:HookScript('OnHide', share.Clear)
	return board
end

local function SharePane(ui, parent, width, page)
	return { ExportBoard(ui, parent, width, page), ImportBoard(ui, parent, width, page) }
end

local function AddonBoard(ui, parent, width)
	local board = ui.Board(parent, width, { title = 'Other addons', description = 'Give the BluUI nameplate profile to Platynator.' })
	if not (Platynator and Platynator.API and Platynator.API.ImportString) then
		board:AddRow('Nothing to import', 'This fills in when Platynator is installed')
		return { board }
	end

	local note = 'Adds the BluUI profile to Platynator. Updated ' .. BUI.PlatynatorProfileDate .. '.'
	local row = board:AddRow('Platynator nameplates', note, 150)
	ui.Button(row, 'Import', 'control', BUI.ImportPlatynatorProfile):SetPoint('RIGHT', -ui.ROW_INSET, 0)
	return { board }
end

local PANES = { profiles = ProfilesPane, share = SharePane, addons = AddonBoard }

BUI.PageEngine.RegisterPage('exportimport', {
	title = 'Profiles',
	buttonText = 'Profiles',
	icon = 'card',
	OnBuild = function(pageFrame)
		local page = Layout.Page(pageFrame, 960)
		local rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'Profiles',
			placeholder = 'Search profiles...',
			tabs = { 'profiles', 'share', 'addons' },
			rail = { groups = RAIL_GROUPS },
			build = function(ui, _, parent, width, item, page) return PANES[item.id](ui, parent, width, page) end,
		})
		pageFrame._page = rail.adapter
		page:AutoRefresh()
	end,
})
