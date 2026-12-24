local BUI = BluUI
local BUILib = BUI.BUILibClient
local Kit = BUI.OptionsKit
local Controls, Layout, Modals, Toast = BUILib.Controls, BUILib.Layout, BUILib.Modals, BUILib.Toast

local PROFILE_COLUMN = 344
local TRANSFER = { pad = 24, headerGap = 8, cardGap = 20, cardPad = 16, box = 150, inset = 10, gap = 10, button = 30 }

local RAIL_GROUPS = {
	{ title = 'Manage', items = {
		{ id = 'profiles', label = 'Profiles', icon = 'profile' },
		{ id = 'transfer', label = 'Export and import', icon = 'copy' },
		{ id = 'addons', label = 'Addons', icon = 'modules5' },
	} },
	{ title = 'Automation', items = {
		{ id = 'specs', label = 'Spec profiles', icon = 'shuffle' },
	} },
}

local function Notify(title, message)
	Toast.Success(title, message, { style = 'bar', parent = Kit.Window().frame })
end

local function Warn(title, message)
	Toast.Error(title, message, { style = 'bar', parent = Kit.Window().frame })
end

local function Plural(count, noun)
	return count .. ' ' .. noun .. (count == 1 and '' or 's')
end

local function UsageText(name)
	local count, isMine = Kit.ProfileUsers(name)
	if isMine and count == 1 then return 'This character only' end
	if isMine then return 'This character and ' .. Plural(count - 1, 'other') end
	if count == 0 then return 'Not used by any character' end
	return 'Used by ' .. Plural(count, 'character')
end

-- nil when no spec is on it
local function SpecsUsing(name)
	local SpecProfiles = BUI.SpecProfiles
	if not SpecProfiles.IsEnabled() then return nil end
	local specs = {}
	for _, spec in ipairs(SpecProfiles.GetPlayerSpecs()) do
		if SpecProfiles.GetProfileForSpec(spec.id) == name then table.insert(specs, spec.name) end
	end
	return specs[1] and table.concat(specs, ', ')
end

local function DescribeProfile(name)
	local specs = SpecsUsing(name)
	return UsageText(name) .. (specs and ', paired with ' .. specs or '')
end

local function SortedProfiles()
	local names = {}
	for _, name in ipairs(BUI.db:GetProfiles()) do table.insert(names, name) end
	table.sort(names, function(first, second) return first:lower() < second:lower() end)
	return names
end

-- the other characters keep their own list, no new name means they forget it
local function ReplaceName(oldName, newName)
	local global = BUI.db.global
	if global.defaultProfile == oldName then global.defaultProfile = newName end
	for _, character in pairs(BUI.db.sv.char) do
		local specProfiles = character.specProfiles
		for specID, name in pairs(specProfiles and specProfiles.map or {}) do
			if name == oldName then specProfiles.map[specID] = newName end
		end
	end
end

local function RefreshEverything()
	BUI.ExportImport.RefreshAllModules()
	BUILib.Defer(BUI.PageEngine.RebuildAllPages)
end

local function SwitchTo(name)
	BUI.db:SetProfile(name)
	Notify('Now using "' .. name .. '"', DescribeProfile(name))
end

local function RequestSwitch(name)
	if name == BUI.db:GetCurrentProfile() then return end
	if not BUI.SpecProfiles.IsEnabled() then
		SwitchTo(name)
		return
	end
	Modals.Confirm({
		title = 'Spec Profiles Are On',
		message = 'This character picks its profile from your specialization.\n\nSwitching to "' .. name
			.. '" works now, but the next spec change will override it.',
		confirmText = 'Switch Anyway',
		onConfirm = function() SwitchTo(name) end,
	})
end

local function CreateProfile(name, copyFrom, isSwitching)
	local previous = BUI.db:GetCurrentProfile()
	BUI._suppressProfileCallback = true
	BUI.db:SetProfile(name)
	if copyFrom then
		BUI.db:CopyProfile(copyFrom, true)
	else
		BUI.ExportImport.ApplyDefaultProfile(BUI.GetDB())
	end
	BUI.MigrateProfile(BUI.GetDB())
	if not isSwitching then BUI.db:SetProfile(previous) end
	BUI._suppressProfileCallback = nil
	RefreshEverything()
end

local function RenameProfile(oldName, newName)
	local profileKeys = BUI.db.sv.profileKeys
	local characters = {}
	for character, name in pairs(profileKeys) do
		if name == oldName then table.insert(characters, character) end
	end

	-- no rename in the library, so it's a copy and the old one goes
	local previous = BUI.db:GetCurrentProfile()
	BUI._suppressProfileCallback = true
	BUI.db:SetProfile(newName)
	BUI.db:CopyProfile(oldName, true)
	if previous ~= oldName then BUI.db:SetProfile(previous) end
	BUI.db:DeleteProfile(oldName, true)
	for _, character in ipairs(characters) do profileKeys[character] = newName end
	ReplaceName(oldName, newName)
	BUI._suppressProfileCallback = nil

	Notify('Renamed to "' .. newName .. '"', 'Was "' .. oldName .. '"')
	RefreshEverything()
end

local function DeleteProfile(name)
	BUI.db:DeleteProfile(name, true)
	ReplaceName(name, nil)
	Notify('Deleted "' .. name .. '"', 'Characters that used it fall back to Default')
	Kit.RebuildPage()
end

local function UseEverywhere(name)
	local profileKeys = BUI.db.sv.profileKeys
	for character in pairs(profileKeys) do profileKeys[character] = name end
	BUI.db.global.defaultProfile = name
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

local function AskNewEmpty()
	AskName({
		title = 'New Profile',
		message = 'Starts from BluUI defaults.',
		defaultText = '',
		confirmText = 'Create',
		onName = function(name)
			CreateProfile(name, nil, true)
			Notify('Now using "' .. name .. '"', 'Started from BluUI defaults')
		end,
	})
end

local function AskNewCopy(source)
	AskName({
		title = 'New Profile',
		message = 'Starts as a copy of "' .. source .. '".',
		defaultText = source .. ' Copy',
		confirmText = 'Create',
		onName = function(name)
			CreateProfile(name, source, true)
			Notify('Now using "' .. name .. '"', 'Copied from "' .. source .. '"')
		end,
	})
end

local function AskDuplicate(source)
	AskName({
		title = 'Duplicate Profile',
		message = 'Name the copy of "' .. source .. '".',
		defaultText = source .. ' Copy',
		confirmText = 'Create',
		onName = function(name)
			CreateProfile(name, source, false)
			Notify('Created "' .. name .. '"', 'Copy of "' .. source .. '"')
		end,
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
			.. '", including ones you create later?\n\nTo undo this, set each character back by hand.',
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

local function OpenNewMenu(anchor)
	local current = BUI.db:GetCurrentProfile()
	OpenMenu({
		{ text = 'Create A Profile', title = true },
		{ text = 'Empty profile', callback = AskNewEmpty },
		{ text = 'Copy of "' .. current .. '"', callback = function() AskNewCopy(current) end },
	}, anchor)
end

local function OpenProfileMenu(name, anchor)
	local isActive = name == BUI.db:GetCurrentProfile()
	local lock = name == 'Default' and 'locked' or nil
	local deleteLock = isActive and 'in use' or lock
	local items = { { text = name, title = true } }

	local function Add(text, Action, note)
		table.insert(items, { text = text, sub = note, disabled = note ~= nil, callback = function() Action(name) end })
	end

	if not isActive then Add('Use on this character', RequestSwitch) end
	Add('Duplicate...', AskDuplicate)
	Add('Rename...', AskRename, lock)
	if isActive then
		Add('Reset to defaults', ConfirmReset)
		-- wait for this menu to close, or it takes the next one with it
		Add('Copy another profile in...', function() BUILib.Defer(function() OpenCopyMenu(name, anchor) end) end)
	end
	Add('Use on every character', ConfirmEverywhere)
	table.insert(items, { separator = true })
	Add('Delete...', ConfirmDelete, deleteLock)
	items[#items].color = { BUI.ThemeColor('danger') }
	OpenMenu(items, anchor)
end

local function ProfileCard(name)
	local isActive = name == BUI.db:GetCurrentProfile()
	local specs = SpecsUsing(name)
	local note = name == 'Default' and 'Built in, cannot be removed' or nil
	return {
		name = name,
		sub = UsageText(name),
		note = specs and 'Paired with ' .. specs or note,
		active = isActive,
		activeText = 'Active',
		useText = 'Use',
		menuTip = 'More',
		onUse = function() RequestSwitch(name) end,
		onMenu = function(anchor) OpenProfileMenu(name, anchor) end,
	}
end

local function ProfileDeck(ui, parent, width)
	local cards = {}
	for index, name in ipairs(SortedProfiles()) do cards[index] = ProfileCard(name) end
	return ui.Deck(parent, width, {
		title = 'Profiles',
		description = 'A profile is one complete set of BluUI settings. Every character uses one at a time.',
		cards = cards,
		blank = { label = 'New profile', sub = 'Empty, or a copy of the active one', onClick = OpenNewMenu },
	})
end

local function PairedProfile(spec)
	return BUI.SpecProfiles.GetProfileForSpec(spec.id) or BUI.db:GetCurrentProfile()
end

local function SpecMenu(spec)
	local entries = {}
	for index, name in ipairs(SortedProfiles()) do entries[index] = { value = name, text = name } end
	return Kit.MenuItems(entries, PairedProfile(spec), function(name)
		BUI.SpecProfiles.SetSpecProfile(spec.id, name)
		Kit.Repaint()
	end)
end

local function AddSpecRow(ui, section, spec)
	local row = section:AddRow(spec.name)
	local icon = row:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(28, 28)
	icon:SetPoint('LEFT', ui.AVATAR_X, 0)
	icon:SetTexture(spec.icon)
	icon:SetMask(BUILib.GetLibMedia('circle_mask'))
	ui.RowTitle(row, spec.name, 'Loaded whenever you play ' .. spec.name, ui.NAME_X, 260)

	local dropdown = ui.Dropdown(row, 200, function() return SpecMenu(spec) end)
	dropdown:SetPoint('LEFT', PROFILE_COLUMN, 0)
	ui.Bind(row, function()
		row:SetAlpha(BUI.SpecProfiles.IsEnabled() and 1 or 0.4)
		dropdown.label:SetText(PairedProfile(spec))
	end)
end

local function SpecSection(ui, parent, width)
	local SpecProfiles = BUI.SpecProfiles
	local specs = SpecProfiles.GetPlayerSpecs()
	if #specs == 0 then return nil end

	local section = ui.Section(parent, width, {
		title = 'Spec profiles',
		description = 'Let the specialization choose the profile. Changing spec loads the profile paired with it.',
		columns = { { 'Specialization', ui.AVATAR_X }, { 'Profile', PROFILE_COLUMN } },
	})
	local row = section:AddRow('switch profile with spec')
	ui.RowTitle(row, 'Switch profile with spec', 'Off keeps whichever profile you picked by hand', ui.ROW_INSET, 380)
	ui.Switch(row, SpecProfiles.IsEnabled, function(enabled)
		SpecProfiles.SetEnabled(enabled)
		Kit.Repaint()
	end):SetPoint('RIGHT', -ui.ROW_INSET, 0)

	for _, spec in ipairs(specs) do AddSpecRow(ui, section, spec) end
	return section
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

function TransferMixin:OnTextChanged()
	-- a readable listing is no profile string, leave our own line up
	if self.isListing then
		self.isListing = false
		return
	end
	self:SetReadout(Summarize(self.edit:GetText()))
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
	self.isListing = true
	self.edit:SetText(listing)
	self.edit:SetCursorPosition(0)
	self:SetReadout('Readable listing, paste the string again to import it', 'faint')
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
	self.edit:SetText(text)
	self.edit:SetCursorPosition(0)
	self.edit:SetFocus()
	self.edit:HighlightText()
	self:SetReadout(('Exported "%s", %.1f KB, press Ctrl+C to copy it'):format(name, #text / 1024), 'text')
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
	return block
end

local function AddonBoard(ui, parent, width)
	local board = ui.Board(parent, width, { title = 'Other addons', description = 'Give the BluUI nameplate profile to Platynator.' })
	if not (Platynator and Platynator.API and Platynator.API.ImportString) then
		board:AddRow('Nothing to import', 'This fills in when Platynator is installed')
		return board
	end

	local note = 'Adds the BluUI profile to Platynator. Updated ' .. BUI.PlatynatorProfileDate .. '.'
	local row = board:AddRow('Platynator nameplates', note, 150)
	ui.Button(row, 'Import', 'control', BUI.ImportPlatynatorProfile):SetPoint('RIGHT', -ui.ROW_INSET, 0)
	return board
end

local PANES = { profiles = ProfileDeck, transfer = TransferBlock, addons = AddonBoard, specs = SpecSection }

BUI.PageEngine.RegisterPage('exportimport', {
	title = 'Profiles',
	buttonText = 'Profiles',
	icon = 'profile',
	OnBuild = function(pageFrame)
		local page = Layout.Page(pageFrame, 960)
		local rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'Profiles',
			placeholder = 'Search profiles...',
			tabs = { 'profiles', 'transfer', 'addons', 'specs' },
			rail = { groups = RAIL_GROUPS },
			build = function(ui, _, parent, width, item) return { PANES[item.id](ui, parent, width) } end,
		})
		pageFrame._page = rail.adapter
		page:AutoRefresh()
	end,
})
