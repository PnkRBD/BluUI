local BUI = BluUI
local BUILib = BUI.BUILibClient
local Kit = BUI.OptionsKit
local SpecProfiles = BUI.SpecProfiles
local Controls, Layout, Modals, Toast = BUILib.Controls, BUILib.Layout, BUILib.Modals, BUILib.Toast

local CHARACTERS_SHOWN = 8
local COUNT = { x = 200, gap = 10 }
local REALM = { gap = 8, alpha = 0.8 }
-- true and not a word, somebody will name a profile that
local BY_SPEC = true
local TRANSFER = { pad = 24, headerGap = 8, cardGap = 20, cardPad = 16, box = 150, inset = 10, gap = 10, button = 30 }

local RAIL_GROUPS = {
	{ title = 'Manage', items = {
		{ id = 'profiles', label = 'Profiles', icon = 'card' },
		{ id = 'transfer', label = 'Export and import', icon = 'copy' },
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

local function AddCharacter(ui, board, half, character, page)
	local name, realm = character:match('^(.-) %- (.+)$')
	local specs, isOn = SpecProfiles.SpecsOf(character), SpecProfiles.IsOn(character)
	-- it can be on without us knowing the class, from before anybody wrote that down
	local tools = { half = half, ProfileTool(character, isOn or #specs > 0, page) }
	if isOn and #specs > 0 then table.insert(tools, SpecTool(character, specs)) end

	local row, title = board:AddTools(name .. ' ' .. realm, nil, tools)
	local class = SpecProfiles.Known(character)
	title:SetText(class and RAID_CLASS_COLORS[class]:WrapTextInColorCode(name) or name)
	title:SetWidth(0)
	local cog = row.controls.specs
	local place = ui.Text(row, realm, 11, 'text')
	place:SetPoint('LEFT', title, 'RIGHT', REALM.gap, 0)
	place:SetPoint('RIGHT', cog or row.controls[1], 'LEFT', -REALM.gap, 0)
	place:SetWordWrap(false)
	place:SetAlpha(REALM.alpha)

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
	for index = 1, isFolded and CHARACTERS_SHOWN or #characters, 2 do
		local left, right, line = board:AddHalves()
		AddCharacter(ui, board, left, characters[index], page)
		if characters[index + 1] then
			AddCharacter(ui, board, right, characters[index + 1], page)
		else
			line:Hide()
		end
	end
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

local function Summarize(text)
	if strtrim(text) == '' then return 'Nothing here yet', 'faint' end
	local profile = BUI.ExportImport.DecodeImportString(text)
	if not profile then return 'Not a BluUI profile string', 'faint' end

	local sections = 0
	for key in pairs(profile) do
		if type(key) == 'string' and not key:match('^_') then sections = sections + 1 end
	end
	local name, version = tostring(profile._profileName or '?'), tostring(profile._version or '?')
	return ('Profile "%s" from v%s, %s, press Import to choose what to take'):format(name, version, Plural(sections, 'section')), 'text'
end

local TransferMixin = {}

function TransferMixin:SetReadout(text, role)
	self.readout:SetText(text)
	Kit.Window():Paint(self.readout, role)
end

-- what we put in there ourselves already has a line of its own
function TransferMixin:Fill(text, readout, role)
	self.ownText = text
	self.edit:SetText(text)
	self.edit:SetCursorPosition(0)
	self:SetReadout(readout, role)
end

function TransferMixin:OnTextChanged()
	local text = self.edit:GetText()
	if text == self.ownText then return end
	self.ownText = nil
	self:SetReadout(Summarize(text))
end

function TransferMixin:Clear()
	self.edit:SetText('')
end

function TransferMixin:Inspect()
	local listing, problem = BUI.ImportInspector.Inspect(self.edit:GetText())
	if not listing then
		Warn('Could not read that string', problem or 'It is not a BluUI profile string.')
		return
	end
	self:Fill(listing, 'Readable listing, paste the string again to import it', 'faint')
end

local function ImportProfile(text, isOverwriting)
	local outcome, result, profile = BUI.ExportImport.ImportSettings(text, isOverwriting)
	if outcome == 'chooser' then
		BUI.ExportImport.StartImport(profile, result)
		return
	end
	if outcome ~= 'conflict' then
		Warn('Import failed', result or 'That string could not be read.')
		return
	end
	Modals.Confirm({
		title = 'Profile Exists',
		message = 'You already have a profile called "' .. result .. '".\n\nOverwrite it with the pasted one?',
		confirmText = 'Overwrite',
		onConfirm = function() ImportProfile(text, true) end,
	})
end

function TransferMixin:Import()
	local text = self.edit:GetText()
	if strtrim(text) == '' then
		Warn('Nothing to import', 'Paste a profile string into the box first.')
		return
	end
	ImportProfile(text, false)
end

function TransferMixin:Export()
	local text, name = BUI.ExportImport.ExportSettings()
	self:Fill(text, ('Exported "%s", %.1f KB, press Ctrl+C to copy it'):format(name, #text / 1024), 'text')
	self.edit:SetFocus()
	self.edit:HighlightText()
	Notify('Exported "' .. name .. '"', 'Press Ctrl+C to copy it')
end

function TransferMixin:AddTextBox(ui)
	local box = CreateFrame('Frame', nil, self)
	box:SetHeight(TRANSFER.box)
	box:SetPoint('TOPLEFT', TRANSFER.cardPad, -TRANSFER.cardPad)
	box:SetPoint('TOPRIGHT', -TRANSFER.cardPad, -TRANSFER.cardPad)
	ui.Box(box, 'textbox', 'inputEdge')

	local edit, scroll = Kit.TextBox(box, TRANSFER.inset)
	local hint = ui.Text(box, 'Paste a profile string here, or press Export.', 11, 'faint')
	hint:SetPoint('TOPLEFT', TRANSFER.inset + 2, -TRANSFER.inset)
	edit:SetScript('OnCursorChanged', ScrollingEdit_OnCursorChanged)
	edit:SetScript('OnTextChanged', function()
		ScrollingEdit_OnTextChanged(edit, scroll)
		hint:SetShown(edit:GetText() == '')
		self:OnTextChanged()
	end)
	self.edit = edit
	return box
end

function TransferMixin:AddFooter(ui, box)
	self.readout = ui.Text(self, 'Nothing here yet', 11, 'faint')
	self.readout:SetWordWrap(false)

	local previous
	for _, action in ipairs({
		{ text = 'Export', style = 'primary', icon = 'copy' },
		{ text = 'Import', style = 'control' },
		{ text = 'Inspect' },
		{ text = 'Clear' },
	}) do
		local button = ui.Button(self, action.text, action.style, function() self[action.text](self) end, action.icon)
		if previous then
			button:SetPoint('RIGHT', previous, 'LEFT', -TRANSFER.gap, 0)
		else
			button:SetPoint('TOPRIGHT', box, 'BOTTOMRIGHT', 0, -TRANSFER.gap)
		end
		previous = button
	end
	self.readout:SetPoint('TOPLEFT', box, 'BOTTOMLEFT', 0, -TRANSFER.gap)
	self.readout:SetPoint('BOTTOMRIGHT', previous, 'BOTTOMLEFT', -TRANSFER.gap, 0)
end

local function TransferBlock(ui, parent, width)
	local block = CreateFrame('Frame', nil, parent)
	block:SetWidth(width)
	local title = ui.Text(block, 'Export and import', 13, 'text')
	title:SetPoint('TOPLEFT', 0, -(TRANSFER.pad + 2))
	local description = ui.Text(block, 'Profiles travel as text. Export writes the active profile into the box, ready for Ctrl+C. '
		.. 'Paste a string into the same box and Import lets you pick which sections to take before anything changes.', 12, 'muted', width)
	description:SetSpacing(4)
	description:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -TRANSFER.headerGap)

	local top = TRANSFER.pad + 2 + ui.Height(title) + TRANSFER.headerGap + ui.Height(description) + TRANSFER.cardGap
	local height = TRANSFER.cardPad * 2 + TRANSFER.box + TRANSFER.gap + TRANSFER.button
	local card = Mixin(CreateFrame('Frame', nil, block), TransferMixin)
	card:SetPoint('TOPLEFT', 0, -top)
	card:SetSize(width, height)
	ui.RoundBox(card, 8, 'card', 'cardEdge')
	card:AddFooter(ui, card:AddTextBox(ui))

	local rule = ui.DottedRule(block)
	rule:SetPoint('BOTTOMLEFT')
	rule:SetPoint('BOTTOMRIGHT')
	block:SetHeight(top + height + TRANSFER.pad + 1)
	return { block }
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

local PANES = { profiles = ProfilesPane, transfer = TransferBlock, addons = AddonBoard }

BUI.PageEngine.RegisterPage('exportimport', {
	title = 'Profiles',
	buttonText = 'Profiles',
	icon = 'card',
	OnBuild = function(pageFrame)
		local page = Layout.Page(pageFrame, 960)
		local rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'Profiles',
			placeholder = 'Search profiles...',
			tabs = { 'profiles', 'transfer', 'addons' },
			rail = { groups = RAIL_GROUPS },
			build = function(ui, _, parent, width, item, page) return PANES[item.id](ui, parent, width, page) end,
		})
		pageFrame._page = rail.adapter
		page:AutoRefresh()
	end,
})
