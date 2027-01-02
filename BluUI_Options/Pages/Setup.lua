local BUI = BluUI
local BUILib = BUI.BUILibClient
local Kit = BUI.OptionsKit
local Widget = BUILib.Widget

local SCALE_KEY = 'Setup.ScaleApply'
local COLUMNS = 3
local CARD_RADIUS = 8

local STEP = { pad = 24, height = 580, button = 30, gap = 28 }
local TILE = { gap = 16, pad = 20 }
local HERO = { width = 180, height = 240 }
local CHOICE = { top = 81, room = 426, textX = 52, textWidth = 340 }
local FIELD = { width = 330, height = 38, right = 14, inset = 14, clearRoom = 40 }
local SCALE = { height = 108, pad = 18, readout = 44 }
local MOCK = { width = 172, height = 80, tab = 22 }
local SKIN = { height = 238, inset = 12, preview = 150, gap = 20 }
local THEME = { height = 110, swatchWidth = 96, swatchHeight = 34, band = 124, gap = 16, row = 48, control = 300 }
-- player and target on the left, the groups next to them
local PREVIEW = { units = 444, unit = 190, height = 80, gap = 12, captionY = 12 - THEME.band / 2 }
local SAMPLE = { health = 0.75, absorb = 0.15, healAbsorb = 0.1 }
local GROUPS = {
	{
		section = 'party', caption = 'PARTY', x = 520, width = 136, height = PREVIEW.height, room = 0, sample = SAMPLE,
		layouts = { { columns = 1, count = 3 }, { columns = 2, count = 4 } },
	},
	{
		section = 'raid', caption = 'RAID', x = 680, width = 136, height = PREVIEW.height, room = 0, sample = SAMPLE,
		layouts = { { columns = 3, count = 9 } },
	},
}
local SUMMARY = { height = 148, avatar = 28, readout = 40, name = 18, noteY = 108 }

-- something behind the bars, or you can't tell glass from solid
local ART = { file = 'Interface\\AddOns\\BluUI\\Media\\Textures\\vale_blur.tga' }

local STEPS = {
	{ id = 'welcome', label = 'Welcome', sub = 'What this does' },
	{ id = 'profile', label = 'Profile', sub = 'Start from one' },
	{ id = 'scale', label = 'Scale', sub = 'Sharp on your monitor' },
	{ id = 'skins', label = 'Skins', sub = 'Dark windows' },
	{ id = 'theme', label = 'Unit frames', sub = 'Pick a look' },
	{ id = 'bars', label = 'Action bars', sub = 'Ours or yours' },
	{ id = 'nameplates', label = 'Nameplates', sub = 'Ours or yours' },
	{ id = 'finish', label = 'Finish', sub = 'Check and reload' },
}

local SCREENS = {
	{ key = '1080', title = '1080p', height = 1080, note = '1920 x 1080' },
	{ key = '1440', title = '1440p', height = 1440, note = '2560 x 1440' },
	{ key = '4k', title = '4K', height = 2160, note = '3840 x 2160' },
}

local STYLE_NOTES = {
	classglass = 'Class color, glass',
	classsolid = 'Class color, solid',
	darkglass = 'Black on white, glass',
	darksolid = 'Black on white, solid',
}

local UNIT_LOOK_KEYS = {
	'frameStyle', 'matchGroups', 'transparentHealth', 'healthBarAlpha', 'classColorHealth', 'classColorPower',
	'bgColor', 'healthColor', 'shieldColor', 'healAbsorbColor',
}
local PORTRAIT_UNITS = { 'player', 'target' }
local GROUP_LOOK_KEYS = { 'transparentHealth', 'healthOpacity', 'useClassColor', 'healthColor', 'bgColor' }

local BLIZZARD_BACKDROP = {
	bgFile = 'Interface\\Tooltips\\UI-Tooltip-Background',
	edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
	tile = true, tileEdge = true, tileSize = 16, edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local BAR_ADDONS = { 'Bartender4', 'Dominos', 'Neuron', 'RazerNaga' }
local SUITE_PREFIX = '^EllesmereUI'

local INSTALL_NOTES = 'Made at 1440p with a scale of 0.5333\nOther screens may need a few things moved'

local AFTER_PROFILE = 'Next: scale, skins, unit frames, action bars and nameplates.'

-- what got picked since the window opened
local session
local themeStage, pendingScale, scalePage

local function CopyValue(value)
	return type(value) == 'table' and CopyTable(value) or value
end

-- where everything the theme step can change is kept
local function LookPlaces(profile)
	local places = {}
	for _, key in ipairs(UNIT_LOOK_KEYS) do table.insert(places, { profile.unitFrames, key }) end
	for _, unit in ipairs(PORTRAIT_UNITS) do table.insert(places, { profile.unitFrames[unit], 'portrait' }) end
	for _, group in ipairs({ profile.groupFrames.party, profile.groupFrames.raid }) do
		for _, key in ipairs(GROUP_LOOK_KEYS) do table.insert(places, { group, key }) end
		table.insert(places, { group.absorb, 'color' })
		table.insert(places, { group.healAbsorb, 'color' })
	end
	return places
end

local function CaptureLook(profile)
	local theme = {}
	for index, place in ipairs(LookPlaces(profile)) do theme[index] = CopyValue(place[1][place[2]]) end
	return { theme = theme, scale = profile.uiScale.scale }
end

local function WriteTheme(profile, theme)
	for index, place in ipairs(LookPlaces(profile)) do place[1][place[2]] = CopyValue(theme[index]) end
end

local function WriteLook(look)
	local profile = BUI.GetDB()
	WriteTheme(profile, look.theme)
	profile.uiScale.scale = look.scale
end

local function HasPortraits()
	local settings = BUI.GetDB().unitFrames
	return ContainsIf(PORTRAIT_UNITS, function(unit) return settings[unit].portrait ~= 'none' end)
end

local function SetPortraits(isOn)
	local settings = BUI.GetDB().unitFrames
	for _, unit in ipairs(PORTRAIT_UNITS) do settings[unit].portrait = isOn and 'behind' or 'none' end
end

local function ApplyLook()
	BUI.Events:AfterCombat(function()
		BUI.ApplyScale()
		BUI.Scale.SyncButtons()
		BUI.ExportImport.RefreshAllModules()
	end, 'Setup.ApplyLook')
end

local function ProfileExists(name)
	return tContains(BUI.db:GetProfiles(), name)
end

local function PickedInstalls()
	local picked = {}
	for _, install in ipairs(BUI.Installs) do
		if session.picked[install.name] then table.insert(picked, install) end
	end
	return picked
end

-- yours if there is one for your class
local function BestInstall(installs)
	local class = UnitClassBase('player')
	for _, install in ipairs(installs) do
		if install.class == class then return install end
	end
	return installs[1]
end

local function PickedInstall()
	return BestInstall(PickedInstalls())
end

-- nil when you make your own
local function PickedSource()
	if session.choice == 'install' then return PickedInstall() end
	if session.choice == 'import' then return session.import end
end

local function IsCurrent(source)
	return source ~= nil and source.name == BUI.db:GetCurrentProfile()
end

local function SourceProfile(source)
	local ExportImport = BUI.ExportImport
	if session.choice == 'import' then return ExportImport.ReadProfile(source.data) end
	if not ProfileExists(source.name) then return ExportImport.ReadProfile(ExportImport.DecodeImportString(source.data)) end

	local profile = CopyTable(BUI.db.profiles[source.name])
	-- only the one you're on has its defaults in there
	ExportImport.MergeDefaults(profile, BUI.Defaults.profile)
	return profile
end

local function RestoreOpeningLook()
	if session.isFinishing or not session.hasStarted or IsCurrent(session.source) then return end
	WriteLook(session.openingLook)
	ApplyLook()
end

local function FreshProfileName(base)
	local name, suffix = base, 1
	while ProfileExists(name) do
		suffix = suffix + 1
		name = ('%s %d'):format(base, suffix)
	end
	return name
end

local function ShowStep(page, id)
	if id == 'finish' then page:Rebuild('finish') end
	page:Select(id)
end

local function NextStep(page, id)
	for index, step in ipairs(STEPS) do
		if step.id == id then session.done[STEPS[index - 1].id] = true end
	end
	ShowStep(page, id)
end

local function StepFrame(kit, parent, width, title, text, textWidth)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetWidth(width)
	local heading = kit.Text(frame, title, 13, 'text')
	heading:SetPoint('TOPLEFT', 0, -(STEP.pad + 2))
	local body = kit.Text(frame, text, 12, 'muted', math.min(textWidth or width, 520))
	body:SetSpacing(4)
	body:SetPoint('TOPLEFT', heading, 'BOTTOMLEFT', 0, -8)
	return frame, STEP.pad * 2 + 2 + kit.Height(heading) + 8 + kit.Height(body)
end

local function AddFooter(kit, frame, y, text, Forward, Back)
	frame:SetHeight(math.max(y + STEP.button + STEP.pad + 1, STEP.height))
	local forward = kit.Button(frame, text, 'secondary', Forward)
	forward:SetPoint('BOTTOMRIGHT', 0, STEP.pad + 1)
	if Back then kit.Button(frame, 'Back', 'secondary', Back):SetPoint('RIGHT', forward, 'LEFT', -10, 0) end

	local rule = kit.DottedRule(frame)
	rule:SetPoint('BOTTOMLEFT')
	rule:SetPoint('BOTTOMRIGHT')
	return forward
end

local function TileWidth(width, columns)
	return math.floor((width - TILE.gap * (columns - 1)) / columns)
end

local function TileSpot(index, width, height)
	local column, row = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
	return column * (width + TILE.gap), row * (height + TILE.gap)
end

local function TilesHeight(count, height)
	local rows = math.ceil(count / COLUMNS)
	return rows * height + (rows - 1) * TILE.gap
end

local function OneLine(kit, parent, text, size, role, width, fontRole)
	local label = kit.Text(parent, text, size, role, width, fontRole)
	label:SetWordWrap(false)
	return label
end

local function Hero(frame)
	local hero = CreateFrame('PlayerModel', nil, frame)
	hero:SetSize(HERO.width, HERO.height)
	hero:SetPoint('TOPRIGHT', 0, -STEP.pad)
	hero:SetUnit('player')
	hero:SetFacing(0.35)
	-- wave, then stand there
	hero:SetAnimation(67)
	C_Timer.After(2.4, function()
		if hero:IsVisible() then hero:SetAnimation(0) end
	end)
end

local function Welcome(kit, parent, width, page)
	local frame, y = StepFrame(kit, parent, width, ('Hey %s.'):format(UnitName('player')),
		'A few quick picks and you are back in the game. Everything applies as you go and nothing is permanent, '
		.. 'so change your mind later in settings.', width - HERO.width - STEP.pad)
	for index, line in ipairs({
		'Pick one that is ready to play, import a profile, or make your own',
		'Pick a scale that is sharp on your screen',
		'Decide if Blizzard windows get the dark look',
		'Pick how your unit frames look',
		'Choose your action bars and nameplates',
		'Check the summary and reload',
	}) do
		local disc = kit.Disc(frame, 20, 'secondary')
		disc:SetPoint('TOPLEFT', 0, -y)
		kit.Text(frame, tostring(index), 10, 'secondaryText'):SetPoint('CENTER', disc)
		kit.Text(frame, line, 12, 'text'):SetPoint('LEFT', disc, 'RIGHT', 12, 0)
		y = y + 32
	end
	Hero(frame)
	AddFooter(kit, frame, math.max(y, STEP.pad + HERO.height) + 12, 'Start', function() NextStep(page, 'profile') end)
	return frame
end

local function IsOnHere(name)
	return C_AddOns.IsAddOnLoaded(name) or C_AddOns.GetAddOnEnableState(name, UnitName('player')) > 0
end

-- this one has its bars inside, so there's no addon of its own to switch off
local function SuiteBarSettings()
	local engine = C_AddOns.IsAddOnLoaded('ElvUI') and ElvUI and ElvUI[1]
	local private = type(engine) == 'table' and engine.private
	local bars = type(private) == 'table' and private.actionbar
	return type(bars) == 'table' and bars or nil
end

local function SuiteAddons()
	local names = {}
	for index = 1, C_AddOns.GetNumAddOns() do
		local name = C_AddOns.GetAddOnInfo(index)
		if name:match(SUITE_PREFIX) then table.insert(names, name) end
	end
	return names
end

local function RivalBars()
	local rivals = {}
	for _, name in ipairs(BAR_ADDONS) do
		if C_AddOns.DoesAddOnExist(name) then
			table.insert(rivals, { name = name, owner = name, label = name, isOn = IsOnHere(name) })
		end
	end
	if C_AddOns.DoesAddOnExist('ElvUI') then
		local bars = SuiteBarSettings()
		local isOn = bars ~= nil and bars.enable ~= false
		table.insert(rivals, { name = 'ElvUI', owner = 'ElvUI', label = "ElvUI's action bars", isBuiltIn = true, isOn = isOn })
	end
	for _, name in ipairs(SuiteAddons()) do
		if name:lower():find('actionbar', 1, true) then
			table.insert(rivals, { name = name, owner = 'EllesmereUI', label = "EllesmereUI's action bars", isOn = IsOnHere(name) })
		end
	end
	return rivals
end

-- bartender is in there twice, once with our profile
local function BarAddons()
	local addons = {}
	for _, rival in ipairs(RivalBars()) do
		local label = rival.label
		if rival.name == 'Bartender4' then
			table.insert(addons, { key = 'bui', name = rival.name, owner = rival.owner, label = 'BUI Bartender4 profile' })
			label = 'Your own Bartender4 profile'
		end
		table.insert(addons, { key = rival.name, name = rival.name, owner = rival.owner, label = label })
	end
	return addons
end

local function PickedBarAddon()
	local _, addon = FindInTableIf(BarAddons(), function(addon) return addon.key == session.barAddon end)
	return addon
end

local function RunsBars(rival)
	return session.bars == 'other' and PickedBarAddon().name == rival.name
end

local function BarChanges()
	local changes = {}
	if session.bars == 'other' and session.barAddon == 'bui' then table.insert(changes, 'Bartender4 gets the BUI profile') end
	for _, rival in ipairs(RivalBars()) do
		local isPicked = RunsBars(rival)
		if rival.isOn ~= isPicked then table.insert(changes, rival.label .. (isPicked and ' turns on' or ' turns off')) end
	end
	return changes[1] and table.concat(changes, ', ')
end

local function EnableWithDependencies(name, character, seen)
	if seen[name] then return end
	seen[name] = true
	for _, dependency in ipairs({ C_AddOns.GetAddOnDependencies(name) }) do
		if C_AddOns.DoesAddOnExist(dependency) then EnableWithDependencies(dependency, character, seen) end
	end
	C_AddOns.EnableAddOn(name, character)
end

local function SwitchRival(rival, isPicked)
	local character = UnitName('player')
	local bars = rival.isBuiltIn and SuiteBarSettings()
	if bars then
		if rival.isOn ~= isPicked then bars.enable = isPicked end
	elseif isPicked and not rival.isOn then
		EnableWithDependencies(rival.name, character, {})
	elseif rival.isOn and not isPicked then
		C_AddOns.DisableAddOn(rival.name, character)
	end
end

local function ApplyBars()
	for _, rival in ipairs(RivalBars()) do SwitchRival(rival, RunsBars(rival)) end
	C_AddOns.SaveAddOns()
	BUI.db.char.wantsBartenderProfile = session.bars == 'other' and session.barAddon == 'bui' or nil
end

local function ApplyNameplates()
	if not C_AddOns.IsAddOnLoaded('Platynator') then return end
	-- they just answered, so no popup about it later
	if session.nameplates == 'bui' then BUI.ImportPlatynatorProfile() else BUI.DismissPlatynatorProfile() end
end

local function ProfileProblem()
	if session.choice == 'import' and not session.import then return 'Paste a profile first.' end
	if session.choice == 'install' and not next(session.picked) then return 'Pick at least one first.' end
	if session.choice ~= 'own' then return nil end
	if session.ownName == '' then return 'Give it a name first.' end
	if ProfileExists(session.ownName) then return ('You already have a profile called %s.'):format(session.ownName) end
end

local function Field(kit, row)
	local field = CreateFrame('Frame', nil, row)
	field:SetSize(FIELD.width, FIELD.height)
	field:SetPoint('RIGHT', -FIELD.right, 0)
	kit.Box(field, 'input', 'inputEdge')
	return field
end

local function ImportNote()
	local found = session.import
	if found then return found.name .. '   ' .. found.madeWith end
	return session.importProblem or ''
end

local function ImportField(kit, row, window, Pick)
	local field = Field(kit, row)
	local label = OneLine(kit, field, '', 12, 'text', FIELD.width - FIELD.inset - FIELD.clearRoom)
	label:SetPoint('LEFT', FIELD.inset, 0)
	local note = OneLine(kit, row, '', 12, 'text', FIELD.width)
	note:SetPoint('TOPLEFT', field, 'BOTTOMLEFT', 0, -10)

	local area = CreateFrame('Frame', nil, field)
	area:SetAllPoints()
	local edit = Kit.LineEdit(window, area, FIELD.width, FIELD.inset)
	local function Read()
		session.import, session.importProblem = BUI.ImportParts.Read(edit:GetText())
		if session.import then session.import.name = FreshProfileName(session.import.name) end
		edit:SetText('')
		Pick('import')
	end
	edit:SetScript('OnTextChanged', function(_, isTyped)
		if isTyped then BUILib.Defer(Read) end
	end)
	edit:SetScript('OnEditFocusGained', function() Pick('import') end)

	local clear = kit.IconButton(field, 'x', 'Clear', function()
		session.import = nil
		Pick('import')
		edit:SetFocus()
	end, 'danger')
	clear:SetPoint('RIGHT', -8, 0)
	kit.Bind(field, function()
		local found = session.import
		label:SetText(found and found.text or 'Click here and press Ctrl+V')
		window:Paint(label, found and 'text' or 'faint')
		note:SetText(ImportNote())
		area:SetShown(not found)
		clear:SetShown(found ~= nil)
	end)
end

local function NameField(kit, row, _, Pick)
	local field = Field(kit, row)
	local edit = kit.EditBox(field)
	edit:SetPoint('LEFT', FIELD.inset, 0)
	edit:SetPoint('RIGHT', -FIELD.inset, 0)
	edit:SetHeight(FIELD.height)
	edit:SetMaxLetters(50)
	edit:SetText(session.ownName)
	local hint = kit.Hint(edit, 'Profile name', 'faint')
	edit:SetScript('OnTextChanged', function(_, isTyped)
		hint:SetShown(edit:GetText() == '')
		if not isTyped then return end
		session.ownName = strtrim(edit:GetText())
		Pick('own')
	end)
	hint:SetShown(session.ownName == '')
	edit:SetScript('OnEditFocusGained', function() Pick('own') end)
	edit:SetScript('OnEnterPressed', edit.ClearFocus)
	edit:SetScript('OnEscapePressed', edit.ClearFocus)
	kit.ClickToType(field, edit)
end

local function InstallItems(Pick)
	local items = {}
	for _, install in ipairs(BUI.Installs) do
		table.insert(items, {
			text = install.name,
			sub = ProfileExists(install.name) and 'Already yours' or nil,
			checked = session.picked[install.name] == true,
			callback = function(item)
				item.checked = not item.checked
				session.picked[install.name] = item.checked or nil
				Pick('install')
				return true
			end,
		})
	end
	return items
end

local function ListField(kit, row, Items)
	local field = kit.Dropdown(row, FIELD.width, Items)
	field:SetHeight(FIELD.height)
	field:SetPoint('RIGHT', -FIELD.right, 0)
	field.label:SetPoint('LEFT', FIELD.inset, 0)
	return field
end

local function InstallField(kit, row, _, Pick)
	local field = ListField(kit, row, function() return InstallItems(Pick) end)
	local notes = kit.Text(row, INSTALL_NOTES, 12, 'text', FIELD.width)
	notes:SetSpacing(4)
	notes:SetPoint('TOPLEFT', field, 'BOTTOMLEFT', 0, -8)

	kit.Bind(field, function()
		local more = #PickedInstalls() - 1
		local label = more < 0 and 'Pick one or more' or PickedInstall().name
		if more > 0 then label = ('%s and %d more'):format(label, more) end
		field.label:SetText(label)
	end)
end

local function InstallWords()
	local start = PickedInstall()
	if not start then return 'Pick an install', 'You can pick more than one' end

	local note = 'Ready to play'
	if #PickedInstalls() > 1 then
		note = 'You start on this one, the others get added too'
	elseif ProfileExists(start.name) then
		note = 'You already have this one, it stays the way you left it'
	end
	return start.name, note
end

local PROFILES = {
	{ key = 'install', Words = InstallWords, Side = InstallField },
	{ key = 'import', title = 'Import a profile', note = 'Bring one in from somebody else', Side = ImportField },
	{ key = 'own', title = 'Make your own', note = 'Starts on the defaults, you change it in the next steps', Side = NameField },
}

local function AddRowLine(kit, frame, y)
	local line = kit.Fill(frame, 'captionLine', 'ARTWORK')
	line:SetPoint('TOPLEFT', 0, -y)
	line:SetPoint('TOPRIGHT', 0, -y)
	Widget.HairlineHeight(line)
end

-- spec.field is where in the session the pick goes
local function AddChoice(kit, window, frame, y, height, choice, spec)
	local row = CreateFrame('Button', nil, frame)
	row:SetPoint('TOPLEFT', 0, -y)
	row:SetPoint('TOPRIGHT', 0, -y)
	row:SetHeight(height)
	local missing = choice.Missing and choice.Missing()
	if missing then
		row:SetAlpha(0.4)
	else
		row:SetScript('OnClick', function() spec.Pick(choice.key) end)
		kit.Hover(row)
	end
	AddRowLine(kit, frame, y)

	local mark = kit.Fill(row, 'accent', 'ARTWORK')
	mark:SetPoint('TOPLEFT')
	mark:SetPoint('BOTTOMLEFT')
	Widget.HairlineWidth(mark, 2)
	local check = kit.Glyph(row, 'check', 16, 'accent')
	check:SetPoint('CENTER', row, 'LEFT', CHOICE.textX / 2, 0)

	-- not kit.Text, that one goes back to the window font
	local title = row:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(title, BUI.C.FONT_PATH, 24, '')
	window:Paint(title, 'text')
	title:SetPoint('BOTTOMLEFT', row, 'LEFT', CHOICE.textX, -4)
	local note = OneLine(kit, row, '', 12, 'text', CHOICE.textWidth)
	note:SetPoint('TOPLEFT', row, 'LEFT', CHOICE.textX, -8)
	if choice.Side and not missing then choice.Side(kit, row, window, spec.Pick) end

	kit.Bind(row, function()
		local isPicked = session[spec.field] == choice.key
		mark:SetShown(isPicked)
		check:SetShown(isPicked)
		local name, words = choice.title, missing or choice.note
		if choice.Words then name, words = choice.Words() end
		title:SetText(name)
		note:SetText(words)
	end)
end

local function ChoiceStep(kit, parent, width, window, spec)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetWidth(width)
	kit.Text(frame, spec.title, 18, 'text'):SetPoint('TOPLEFT', 0, -(STEP.pad + 1))
	kit.Text(frame, spec.lead, 12, 'text'):SetPoint('TOPLEFT', 0, -51)

	local height = CHOICE.room / #spec.choices
	for index, choice in ipairs(spec.choices) do
		AddChoice(kit, window, frame, CHOICE.top + (index - 1) * height, height, choice, spec)
	end
	local bottom = CHOICE.top + CHOICE.room
	AddRowLine(kit, frame, bottom)

	local forward = AddFooter(kit, frame, bottom + 18, 'Next', spec.Next, spec.Back)
	local footnote = kit.Text(frame, '', 12, 'text')
	footnote:SetPoint('LEFT', frame, 'BOTTOMLEFT', 0, STEP.pad + 1 + STEP.button / 2)
	kit.Bind(frame, function() footnote:SetText(spec.Footnote()) end)
	return frame, forward
end

-- all but the experience bar, that one is never on after a setup
local function SkinnedWindows()
	local _, order = BUI.Skinning.GetSkinRegistry()
	local windows = {}
	for _, id in ipairs(order) do
		if id ~= 'experiencebar' then windows[id] = true end
	end
	return windows, CountTable(windows)
end

local function HasSkins(profile)
	for id in pairs(SkinnedWindows()) do
		if profile.skinning[id] ~= false then return true end
	end
	return false
end

-- the next steps start on what the picked profile has
local function StartOnPicked()
	local source = PickedSource()
	if session.hasStarted and source == session.source then return end

	session.hasStarted = true
	local profile = BUI.GetDB()
	session.source = source
	session.startLook = session.openingLook
	if source and not IsCurrent(source) then
		profile = SourceProfile(source)
		session.startLook = CaptureLook(profile)
	end
	session.isSkinned = not source or HasSkins(profile)
	session.pickedSkins = false
	session.scale = nil
	WriteLook(session.startLook)
	-- a new profile starts without them, whatever the one you came in with has
	if not source then SetPortraits(false) end
	ApplyLook()
end

local function Profile(kit, parent, width, page, window)
	local frame, forward = ChoiceStep(kit, parent, width, window, {
		title = 'Pick a profile',
		lead = 'Pick one that is ready to play, bring one in, or make your own. Only hunter, paladin and shaman are ready so far.',
		field = 'choice', choices = PROFILES,
		Pick = function(choice)
			session.choice = choice
			-- the later steps depend on this one, so no jumping ahead anymore
			session.done = { welcome = true }
			window:Repaint()
			page:RefreshRail()
		end,
		Footnote = function() return ProfileProblem() or AFTER_PROFILE end,
		Next = function()
			StartOnPicked()
			for _, step in ipairs({ 'scale', 'skins', 'theme' }) do page:Rebuild(step) end
			NextStep(page, 'scale')
		end,
		Back = function() page:Select('welcome') end,
	})
	BUILib.Layout.DisableWhen(window, function() return ProfileProblem() ~= nil end, frame, { forward }):SetAllPoints(forward)
	return frame
end

local function ApplyScale(value)
	BUI.GetDB().uiScale.scale = value
	BUI.ApplyScale()
	BUI.Scale.SyncButtons()
	C_Timer.After(0.05, function() scalePage:Rebuild('scale') end)
end

-- let go of the slider first, or it moves away under the mouse
BUI.Scheduler.RegisterUpdate(SCALE_KEY, function()
	if IsMouseButtonDown('LeftButton') then return end
	BUI.Scheduler.SetUpdateEnabled(SCALE_KEY, false)
	ApplyScale(pendingScale)
end, 0.1, false)

local function ExactScale(value)
	return ('%.16g'):format(value)
end

local function CurrentScale()
	local saved = BUI.GetDB().uiScale.scale
	if saved and BUI.ApproxEqual(saved, UIParent:GetScale()) then return saved end
	return UIParent:GetScale()
end

local function ScaleChoices(screenHeight)
	local choices = { { key = 'auto', title = 'Auto', note = 'Your screen', value = BUI.ClampedUIScale(), height = screenHeight } }
	for _, screen in ipairs(SCREENS) do
		table.insert(choices, { key = screen.key, title = screen.title, note = screen.note, value = 768 / screen.height, height = screen.height })
	end
	table.insert(choices, { key = 'custom', title = 'Custom', note = 'Use the slider' })
	return choices
end

local function PickedScale(choices, current)
	local _, picked = FindInTableIf(choices, function(choice)
		if session.scale then return choice.key == session.scale end
		return not choice.value or BUI.ApproxEqual(current, choice.value)
	end)
	session.scale = picked.key
	return picked
end

local function ScaleStatus(choice, value)
	if choice.height then
		return ('768 / %d. Pixel-perfect on a screen %d pixels tall.'):format(choice.height, choice.height)
	end
	if BUI.ApproxEqual(value, BUI.ClampedUIScale()) then
		return ('Pixel-perfect for your %d x %d screen.'):format(GetPhysicalScreenSize())
	end
	return 'Not pixel-perfect, so some lines may look soft.'
end

local function AddScaleTile(kit, frame, x, y, width, choice, isPicked, page)
	local tile = kit.ChoiceCard(frame, x, y, width, SCALE.height, isPicked, function()
		session.scale = choice.key
		if choice.value then ApplyScale(choice.value) else page:Rebuild('scale') end
	end)
	local textWidth = width - SCALE.pad * 2
	local title = OneLine(kit, tile, choice.title, 15, 'text', textWidth, 'title')
	title:SetPoint('TOPLEFT', SCALE.pad, -SCALE.pad)
	OneLine(kit, tile, choice.note, 12, 'muted', textWidth):SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -8)

	local value = choice.value or (isPicked and CurrentScale())
	local exact = OneLine(kit, tile, value and ExactScale(value) or 'Your own size', 12, 'muted', textWidth)
	exact:SetPoint('BOTTOMLEFT', SCALE.pad, SCALE.pad)
end

local function Scale(kit, parent, width, page)
	scalePage = page
	local _, screenHeight = GetPhysicalScreenSize()
	local choices = ScaleChoices(screenHeight)
	local picked = PickedScale(choices, CurrentScale())
	local frame, y = StepFrame(kit, parent, width, 'Interface scale',
		('Pixel-perfect means one point of the UI lands on exactly one pixel of your screen, so every border is a crisp line. '
		.. 'The scale for that is 768 divided by your screen height. Yours is %d pixels tall.'):format(screenHeight))

	local readout = kit.Text(frame, '', SCALE.readout, 'text', nil, 'title')
	readout:SetPoint('TOPLEFT', 0, -y)
	local status = kit.Text(frame, '', 12, 'muted')
	status:SetPoint('TOPLEFT', readout, 'BOTTOMLEFT', 0, -8)
	local function Paint(value)
		readout:SetText(ExactScale(value))
		status:SetText(ScaleStatus(picked, value))
	end
	Paint(picked.value or CurrentScale())
	y = y + SCALE.readout + 24 + STEP.pad

	local tileWidth = TileWidth(width, COLUMNS)
	for index, choice in ipairs(choices) do
		local x, down = TileSpot(index, tileWidth, SCALE.height)
		AddScaleTile(kit, frame, x, y + down, tileWidth, choice, choice == picked, page)
	end
	y = y + TilesHeight(#choices, SCALE.height)

	if picked.key == 'custom' then
		local minimum, maximum = BUI.ScaleBounds()
		kit.Slider(frame, 520, {
			min = minimum, max = maximum, step = 0.001,
			precise = true, boxWidth = 160, format = ExactScale,
			get = CurrentScale,
			set = function(value)
				pendingScale = value
				Paint(value)
				BUI.Scheduler.SetUpdateEnabled(SCALE_KEY, true)
			end,
		}):SetPoint('TOPLEFT', 0, -(y + 20))
		y = y + 20 + STEP.button
	end
	AddFooter(kit, frame, y + STEP.gap, 'Next', function() NextStep(page, 'skins') end, function() page:Select('profile') end)
	return frame
end

local function MockRow(mock, index)
	local row = CreateFrame('Frame', nil, mock)
	row:SetPoint('TOPLEFT', 8, -34 - (index - 1) * 18)
	row:SetPoint('TOPRIGHT', -8, -34 - (index - 1) * 18)
	row:SetHeight(16)
	return row
end

local function SkinnedTab(mock, text, isSelected)
	local tab = CreateFrame('Button', nil, mock)
	tab:SetHeight(MOCK.tab)
	BUI.Skinning.TipTab(tab, true)
	tab:SetText(text)
	tab.Text = tab:GetFontString()
	tab:EnableMouse(false)
	BUI.Skinning.TipTabSelected(tab, isSelected)
	if isSelected then
		tab.Text:SetTextColor(1, 1, 1, 1)
	else
		tab.Text:SetTextColor(0.6, 0.62, 0.66, 1)
	end
	return tab
end

local function SkinnedMock(parent, kit)
	local mock = CreateFrame('Frame', nil, parent)
	mock:SetSize(MOCK.width, MOCK.height)
	BUI.Skinning.TipShell(mock)
	kit.Text(mock, 'Contacts', 12, 'text'):SetPoint('TOPLEFT', 10, -9)
	local line = mock:CreateTexture(nil, 'BORDER')
	line:SetPoint('TOPLEFT', 8, -27)
	line:SetPoint('TOPRIGHT', -8, -27)
	Widget.HairlineHeight(line)
	line:SetColorTexture(1, 1, 1, 0.1)

	local first = MockRow(mock, 1)
	local highlight = first:CreateTexture(nil, 'BACKGROUND')
	highlight:SetAllPoints()
	BUI.Skinning.SelectedTexture(highlight, 0.12)
	kit.Text(first, 'Bluhu', 11, 'text'):SetPoint('LEFT', 4, 0)
	kit.Text(first, 'Online', 11, 'faint'):SetPoint('RIGHT', -4, 0)
	local second = MockRow(mock, 2)
	kit.Text(second, 'Target', 11, 'muted'):SetPoint('LEFT', 4, 0)
	kit.Text(second, 'Away', 11, 'faint'):SetPoint('RIGHT', -4, 0)

	BUILib.Skin.LayoutTabStrip(mock, { SkinnedTab(mock, 'Friends', true), SkinnedTab(mock, 'Who', false) })
	return mock
end

local function GameText(parent, font, text, point, x, y)
	local label = parent:CreateFontString(nil, 'OVERLAY', font)
	label:SetPoint(point, x, y)
	label:SetText(text)
end

local function BlizzardMock(parent)
	local mock = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	mock:SetSize(MOCK.width, MOCK.height)
	mock:SetBackdrop(BLIZZARD_BACKDROP)
	GameText(mock, 'GameFontNormal', 'Contacts', 'TOPLEFT', 10, -9)
	local first = MockRow(mock, 1)
	GameText(first, 'GameFontHighlightSmall', 'Bluhu', 'LEFT', 4, 0)
	GameText(first, 'GameFontDisableSmall', 'Online', 'RIGHT', -4, 0)
	local second = MockRow(mock, 2)
	GameText(second, 'GameFontNormalSmall', 'Target', 'LEFT', 4, 0)
	GameText(second, 'GameFontDisableSmall', 'Away', 'RIGHT', -4, 0)
	return mock
end

local function AddSkinTile(kit, frame, x, y, width, spec)
	local tile = kit.ChoiceCard(frame, x, y, width, SKIN.height, spec.isPicked, spec.onClick)
	local well = CreateFrame('Frame', nil, tile)
	well:SetPoint('TOPLEFT', SKIN.inset, -SKIN.inset)
	well:SetPoint('TOPRIGHT', -SKIN.inset, -SKIN.inset)
	well:SetHeight(SKIN.preview)
	kit.RoundBox(well, CARD_RADIUS, 'page', 'cardEdge')
	-- the tabs hang off the bottom, so half of one up looks centered
	spec.Mock(well, kit):SetPoint('CENTER', 0, MOCK.tab / 2)

	local textTop = SKIN.inset + SKIN.preview + SKIN.gap
	tile.ring:ClearAllPoints()
	tile.ring:SetPoint('TOPRIGHT', -TILE.pad, -textTop)
	local textWidth = width - TILE.pad * 3 - 16
	local title = kit.Text(tile, spec.title, 14, 'text', textWidth, 'title')
	title:SetPoint('TOPLEFT', TILE.pad, -textTop)
	kit.Text(tile, spec.note, 12, 'muted', textWidth):SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -8)
end

local function Skins(kit, parent, width, page)
	local frame, y = StepFrame(kit, parent, width, 'Skins',
		'Give every Blizzard window the same dark look as BluUI. Nothing changes until you finish, '
		.. 'and you can switch single windows on or off later in Settings.')
	local _, count = SkinnedWindows()
	local tileWidth = TileWidth(width, 2)

	local function Pick(isSkinned)
		session.isSkinned = isSkinned
		session.pickedSkins = true
		page:Rebuild('skins')
	end

	AddSkinTile(kit, frame, 0, y, tileWidth, {
		title = 'Skin everything',
		note = ('All %d Blizzard windows get the dark look'):format(count),
		isPicked = session.isSkinned,
		Mock = SkinnedMock,
		onClick = function() Pick(true) end,
	})
	AddSkinTile(kit, frame, tileWidth + TILE.gap, y, tileWidth, {
		title = "Keep Blizzard's look",
		note = 'Every window stays the way Blizzard made it',
		isPicked = not session.isSkinned,
		Mock = BlizzardMock,
		onClick = function() Pick(false) end,
	})
	AddFooter(kit, frame, y + SKIN.height + STEP.gap, 'Next', function() NextStep(page, 'theme') end, function() page:Select('scale') end)
	return frame
end

local function StyleSwatch(kit, tile, style)
	local swatch = CreateFrame('Frame', nil, tile)
	swatch:SetSize(THEME.swatchWidth, THEME.swatchHeight)
	swatch:SetPoint('TOPLEFT', TILE.pad, -TILE.pad)
	kit.Box(swatch, 'input', 'rule')
	local inside = kit.ArtCard(swatch, THEME.swatchWidth - 2, THEME.swatchHeight - 2, ART)
	inside:SetPoint('CENTER')

	local red, green, blue = 0, 0, 0
	if not style.dark then red, green, blue = BUI.Tools.GetUnitClassColor('player') end
	local health = inside:CreateTexture(nil, 'ARTWORK')
	health:SetTexture(Widget.WHITE)
	health:SetPoint('TOPLEFT')
	health:SetPoint('BOTTOMLEFT')
	health:SetWidth((THEME.swatchWidth - 2) * 0.72)
	health:SetVertexColor(red, green, blue, style.glass and 0.45 or 1)

	local missing = inside:CreateTexture(nil, 'ARTWORK')
	missing:SetTexture(Widget.WHITE)
	missing:SetPoint('TOPLEFT', health, 'TOPRIGHT')
	missing:SetPoint('BOTTOMRIGHT')
	missing:SetVertexColor(unpack(style.uf.bgColor))
end

local function AddStyleTiles(kit, frame, y, width, page)
	local tileWidth = TileWidth(width, 4)
	local applied = BUI.Installer.AppliedStyle()
	for index, style in ipairs(BUI.Installer.FRAME_STYLES) do
		local x = (index - 1) * (tileWidth + TILE.gap)
		local tile = kit.ChoiceCard(frame, x, y, tileWidth, THEME.height, applied == style, function()
			BUI.Installer.ApplyFrameStyle(style)
			page:Rebuild('theme')
		end)
		StyleSwatch(kit, tile, style)
		local textTop = TILE.pad + THEME.swatchHeight + 16
		kit.Text(tile, style.name, 13, 'text'):SetPoint('TOPLEFT', TILE.pad, -textTop)
		kit.Text(tile, STYLE_NOTES[style.key], 11, 'muted', tileWidth - TILE.pad * 2):SetPoint('TOPLEFT', TILE.pad, -(textTop + 20))
	end
end

-- your real frames, so nothing to see while you fight
local function AddStage(kit, band)
	local UnitFrames = BUI.UnitFrames
	if themeStage then UnitFrames.ReleaseStage(themeStage) end
	local stage = CreateFrame('Frame', nil, band)
	stage:SetPoint('TOPLEFT')
	stage:SetPoint('BOTTOMLEFT')
	stage:SetWidth(PREVIEW.units)
	stage:SetClipsChildren(true)
	themeStage = stage

	local captions = { kit.Shadowed(stage, 'PLAYER', 9), kit.Shadowed(stage, 'TARGET', 9) }
	local notice = kit.Shadowed(stage, 'Preview after combat', 12)
	notice:SetPoint('CENTER')

	local function Paint()
		local isLocked = UnitFrames.StageLocked()
		notice:SetShown(isLocked)
		for _, caption in ipairs(captions) do caption:Hide() end
		if isLocked then return end

		UnitFrames.ClearStage(stage)
		local spots = { UnitFrames.StagePair(stage, PREVIEW.unit, PREVIEW.height, PREVIEW.gap, { bare = true, absorbs = 'both' }) }
		for index, x in ipairs(spots) do
			captions[index]:ClearAllPoints()
			captions[index]:SetPoint('CENTER', x, PREVIEW.captionY)
			captions[index]:Show()
		end
	end

	Paint()
	UnitFrames.WatchStage(stage, Paint)
	return Paint
end

local function AddGroupGrids(kit, band)
	local grids = {}
	for index, spec in ipairs(GROUPS) do
		local spot = CreateFrame('Frame', nil, band)
		spot:SetSize(spec.width, spec.height)
		spot:SetPoint('CENTER', band, 'LEFT', spec.x, 0)
		kit.Shadowed(spot, spec.caption, 9):SetPoint('CENTER', 0, PREVIEW.captionY)
		grids[index] = BUI.GroupGrid(spot, spec)
		grids[index]:SetPoint('CENTER')
		grids[index]:Paint()
	end
	return grids
end

local function MatchSwitch(kit, cell, Apply)
	return kit.Switch(cell, BUI.Installer.MatchesGroupFrames, function(isOn)
		BUI.Installer.SetMatchGroupFrames(isOn)
		Apply()
	end)
end

local function PortraitSwitch(kit, cell, Apply)
	return kit.Switch(cell, HasPortraits, function(isOn)
		SetPortraits(isOn)
		Apply()
	end)
end

local function OpacitySlider(kit, row, Apply)
	local settings = BUI.GetDB().unitFrames
	return kit.Slider(row, THEME.control, {
		min = 0, max = 100, step = 5,
		get = function() return settings.transparentHealth and math.round(settings.healthBarAlpha * 100) or 100 end,
		set = function(value)
			settings.healthBarAlpha = value / 100
			settings.transparentHealth = value < 100
			Apply()
		end,
	})
end

local function AbsorbSwatch(kit, holder, label, key, Apply)
	local settings = BUI.GetDB().unitFrames
	return kit.ColorSwatch(holder, {
		opacity = true,
		tooltip = label,
		get = function()
			local red, green, blue, alpha = unpack(settings[key])
			return red, green, blue, alpha or 1
		end,
		set = function(red, green, blue, alpha) settings[key] = { red, green, blue, alpha } end,
	}, Apply)
end

local function AbsorbSwatches(kit, row, Apply)
	local holder = CreateFrame('Frame', nil, row)
	holder:SetSize(THEME.control, THEME.row)
	local healLabel = kit.Text(holder, 'Heal absorb', 12, 'muted')
	healLabel:SetPoint('RIGHT')
	local healSwatch = AbsorbSwatch(kit, holder, 'Heal absorb', 'healAbsorbColor', Apply)
	healSwatch:SetPoint('RIGHT', healLabel, 'LEFT', -8, 0)
	local damageLabel = kit.Text(holder, 'Damage absorb', 12, 'muted')
	damageLabel:SetPoint('RIGHT', healSwatch, 'LEFT', -28, 0)
	AbsorbSwatch(kit, holder, 'Damage absorb', 'shieldColor', Apply):SetPoint('RIGHT', damageLabel, 'LEFT', -8, 0)
	return holder
end

local THEME_ROWS = {
	{
		{ title = 'Match party and raid frames', note = 'Party and raid frames get the same look', Control = MatchSwitch },
		{ title = 'Character portraits', note = 'Faces in the player and target frames', Control = PortraitSwitch },
	},
	{ { title = 'Health fill opacity', note = 'How see-through the health bar is', Control = OpacitySlider } },
	{ { title = 'Absorb colors', note = 'Shields and heal absorbs on the health bar', Control = AbsorbSwatches } },
}

local function AddThemeCell(kit, row, index, width, spec, Apply)
	local cell = CreateFrame('Frame', nil, row)
	cell:SetPoint('TOPLEFT', (index - 1) * width, 0)
	cell:SetSize(width, THEME.row)
	kit.Text(cell, spec.title, 13, 'text'):SetPoint('BOTTOMLEFT', cell, 'LEFT', TILE.pad, 2)
	kit.Text(cell, spec.note, 11, 'muted'):SetPoint('TOPLEFT', cell, 'LEFT', TILE.pad, -4)
	spec.Control(kit, cell, Apply):SetPoint('RIGHT', -TILE.pad, 0)
	if index == 1 then return end

	local rule = kit.Fill(cell, 'cardEdge', 'ARTWORK')
	rule:SetPoint('TOPLEFT', 0, -10)
	rule:SetPoint('BOTTOMLEFT', 0, 10)
	Widget.HairlineWidth(rule)
end

local function AddThemeRows(kit, frame, y, width, Apply)
	local card = CreateFrame('Frame', nil, frame)
	card:SetPoint('TOPLEFT', 0, -y)
	card:SetSize(width, #THEME_ROWS * THEME.row)
	kit.RoundBox(card, CARD_RADIUS, 'card', 'cardEdge')
	for index, cells in ipairs(THEME_ROWS) do
		local row = CreateFrame('Frame', nil, card)
		row:SetPoint('TOPLEFT', 0, -(index - 1) * THEME.row)
		row:SetSize(width, THEME.row)
		for position, spec in ipairs(cells) do AddThemeCell(kit, row, position, width / #cells, spec, Apply) end
		if index > 1 then
			local rule = kit.Fill(row, 'cardEdge', 'ARTWORK')
			rule:SetPoint('TOPLEFT', TILE.pad, 0)
			rule:SetPoint('TOPRIGHT', -TILE.pad, 0)
			Widget.HairlineHeight(rule)
		end
	end
end

local function ThemeLead()
	if session.choice == 'own' then return 'Pick a look. The preview shows your real frames, and it changes as you click.' end
	-- an imported one can have a name as long as this line
	if session.choice == 'import' then return 'This profile already has a look. Keep it, or pick another one.' end
	local other = #PickedInstalls() > 1 and 'one for all of them' or 'another one'
	return ('%s already has a look. Keep it, or pick %s.'):format(session.source.name, other)
end

local function Theme(kit, parent, width, page)
	local frame, y = StepFrame(kit, parent, width, 'Unit frames', ThemeLead())
	AddStyleTiles(kit, frame, y, width, page)
	y = y + THEME.height + THEME.gap
	local band = kit.ArtCard(frame, width, THEME.band, ART)
	band:SetPoint('TOPLEFT', 0, -y)
	local PaintStage = AddStage(kit, band)
	local grids = AddGroupGrids(kit, band)
	y = y + THEME.band + THEME.gap

	AddThemeRows(kit, frame, y, width, BUI.Dispatcher.NewDelayed(function()
		BUI.UnitFrames:Refresh()
		BUI.Installer.SyncGroupFrames()
		PaintStage()
		for _, grid in ipairs(grids) do grid:Paint() end
	end, 0.15))
	y = y + #THEME_ROWS * THEME.row + STEP.gap
	AddFooter(kit, frame, y, 'Next', function() NextStep(page, 'bars') end, function() page:Select('skins') end)
	return frame
end

local function BarAddonItems(Pick)
	local items = {}
	for _, addon in ipairs(BarAddons()) do
		table.insert(items, {
			text = addon.label,
			checked = session.bars == 'other' and addon.key == session.barAddon,
			callback = function()
				session.barAddon = addon.key
				Pick('other')
			end,
		})
	end
	return items
end

local function BarAddonField(kit, row, _, Pick)
	local field = ListField(kit, row, function() return BarAddonItems(Pick) end)
	kit.Bind(field, function() field.label:SetText(PickedBarAddon().label) end)
end

local BARS = {
	{ key = 'blizzard', title = "Blizzard's bars", note = 'Leave them the way they are' },
	{ key = 'ours', title = "BluUI's bars", note = 'Built into BluUI' },
	{
		key = 'other', title = "Somebody else's", note = 'Our Bartender4 profile, or the bar addon you have', Side = BarAddonField,
		Missing = function() return not session.barAddon and "You don't have another bar addon" end,
	},
}

local function Bars(kit, parent, width, page, window)
	return (ChoiceStep(kit, parent, width, window, {
		title = 'Action bars',
		lead = 'Only one can run your bars. Pick one and the rest gets switched off.',
		field = 'bars', choices = BARS,
		Pick = function(choice)
			session.bars = choice
			window:Repaint()
		end,
		Footnote = function()
			local changes = BarChanges()
			return changes and changes .. ' when you finish.' or 'No other bar addons change.'
		end,
		Next = function() NextStep(page, 'nameplates') end,
		Back = function() page:Select('theme') end,
	}))
end

local NAMEPLATES = {
	{
		key = 'bui', title = 'BUI Platynator profile', note = 'Added next to yours',
		Missing = function() return not C_AddOns.IsAddOnLoaded('Platynator') and 'You need Platynator for this one' end,
	},
	{ key = 'mine', title = 'Keep mine', note = 'Whatever you have now stays' },
}

local function Nameplates(kit, parent, width, page, window)
	return (ChoiceStep(kit, parent, width, window, {
		title = 'Nameplates',
		lead = 'We have a Platynator profile that goes with the rest. Your own profiles stay.',
		field = 'nameplates', choices = NAMEPLATES,
		Pick = function(choice)
			session.nameplates = choice
			window:Repaint()
		end,
		Footnote = function()
			return session.nameplates == 'bui' and 'Platynator gets the BUI profile when you finish.' or 'Your nameplates stay the way they are.'
		end,
		Next = function() NextStep(page, 'finish') end,
		Back = function() page:Select('bars') end,
	}))
end

local function ProfileSummary()
	if session.choice == 'own' then return session.ownName, 'A new profile, made when you finish' end
	if session.choice == 'import' then return session.import.name, 'Imported when you finish' end

	local name, more = PickedInstall().name, #PickedInstalls() - 1
	if more > 0 then return name, ('And %d more, added when you finish'):format(more) end
	return name, ProfileExists(name) and 'The way you left it' or 'Added when you finish'
end

local function ScaleSummary()
	local scale = UIParent:GetScale()
	local status = BUI.ApproxEqual(scale, BUI.ClampedUIScale()) and 'Pixel-perfect for %d x %d' or 'Off the pixel grid for %d x %d'
	return ('%.4f'):format(scale), status:format(GetPhysicalScreenSize())
end

local function SkinsSummary()
	if session.source and not session.pickedSkins then return 'Unchanged', 'From the profile' end
	if not session.isSkinned then return 'Off', "Blizzard windows keep Blizzard's look" end
	local _, count = SkinnedWindows()
	return 'All', ('All %d windows get the dark look'):format(count)
end

local function ThemeSummary()
	local style = BUI.Installer.AppliedStyle()
	if not style then return 'Unchanged', 'Pick a look on the Unit frames step' end
	return style.name, BUI.Installer.MatchesGroupFrames() and 'Party and raid frames match' or 'Party and raid frames keep their own look'
end

local function BarsSummary()
	local owner = session.bars == 'ours' and 'BluUI' or 'Blizzard'
	if session.bars == 'other' then owner = PickedBarAddon().owner end
	return owner, BarChanges() or 'No other bar addons change'
end

local function NameplatesSummary()
	if session.nameplates == 'bui' then return 'BUI', 'Added to Platynator' end
	return 'Yours', 'They stay the way they are'
end

local SUMMARY_CARDS = {
	{ step = 'profile', icon = 'card', label = 'Profile', size = SUMMARY.name, Read = ProfileSummary },
	{ step = 'scale', icon = 'resize', label = 'Scale', Read = ScaleSummary },
	{ step = 'skins', icon = 'eye', label = 'Skins', Read = SkinsSummary },
	{ step = 'theme', icon = 'layout', label = 'Unit frames', Read = ThemeSummary },
	{ step = 'bars', icon = 'order', label = 'Action bars', Read = BarsSummary },
	{ step = 'nameplates', icon = 'card', label = 'Nameplates', Read = NameplatesSummary },
}

local function AddSummaryCard(kit, window, frame, x, y, width, spec, page)
	local card = CreateFrame('Button', nil, frame)
	card:SetPoint('TOPLEFT', x, -y)
	card:SetSize(width, SUMMARY.height)
	local edge = kit.RoundBox(card, CARD_RADIUS, 'card', 'cardEdge')
	local avatar = kit.IconAvatar(card, SUMMARY.avatar, spec.icon)
	avatar:SetPoint('TOPLEFT', TILE.pad, -TILE.pad)
	kit.Text(card, spec.label, 12, 'muted'):SetPoint('LEFT', avatar, 'RIGHT', 10, 0)
	local change = kit.Text(card, 'Change', 11, 'faint')
	change:SetPoint('RIGHT', card, 'TOPRIGHT', -TILE.pad, -(TILE.pad + SUMMARY.avatar / 2))

	local picked, note = spec.Read()
	local value = OneLine(kit, card, picked, spec.size or SUMMARY.readout, 'text', width - TILE.pad * 2)
	value:SetPoint('BOTTOMLEFT', card, 'TOPLEFT', TILE.pad, 6 - SUMMARY.noteY)
	OneLine(kit, card, note, 11, 'muted', width - TILE.pad * 2):SetPoint('TOPLEFT', TILE.pad, -SUMMARY.noteY)

	card:SetScript('OnEnter', function()
		window:Paint(edge, 'faint')
		window:Paint(change, 'text')
	end)
	card:SetScript('OnLeave', function()
		window:Paint(edge, 'cardEdge')
		window:Paint(change, 'faint')
	end)
	card:SetScript('OnClick', function() page:Select(spec.step) end)
end

-- goes in first, a new profile gets fitted to the screen at this scale
local function WriteScale(look)
	if look.scale and (not session.source or look.scale ~= session.startLook.scale) then BUI.GetDB().uiScale.scale = look.scale end
end

-- your own profile gets every pick, the others only what you changed
local function WritePicks(look)
	local profile, start = BUI.GetDB(), session.startLook
	local isOwn = not session.source
	if isOwn or not tCompare(look.theme, start.theme, 2) then WriteTheme(profile, look.theme) end
	if isOwn or session.pickedSkins then BUI.Skinning.WriteSkinsEnabled(session.isSkinned and SkinnedWindows() or {}) end
	profile.modules.actionBars = session.bars == 'ours'
end

local function SwitchTo(name)
	BUI._suppressProfileCallback = true
	BUI.SpecProfiles.SwitchTo(name)
	BUI._suppressProfileCallback = nil
end

local function LoadInstall(install, look)
	local isNew = not ProfileExists(install.name)
	SwitchTo(install.name)
	WriteScale(look)
	if isNew then BUI.ExportImport.ApplyInstall(BUI.GetDB(), install) end
	BUI.MigrateProfile(BUI.GetDB())
	WritePicks(look)
end

local LOADERS = {
	install = function(look)
		local start = PickedInstall()
		for _, install in ipairs(PickedInstalls()) do
			if install ~= start then LoadInstall(install, look) end
		end
		-- last, it's the one you stay on
		LoadInstall(start, look)
	end,
	import = function(look)
		local import = session.import
		BUI.ExportImport.LoadProfile(import.name, import.data, BUI.ImportParts.Wanted(BUI.ImportParts.Compare(import.data, {})))
		WriteScale(look)
		BUI.MigrateProfile(BUI.GetDB())
		WritePicks(look)
	end,
	own = function(look)
		SwitchTo(session.ownName)
		WriteScale(look)
		BUI.ExportImport.ApplyDefaultProfile(BUI.GetDB())
		BUI.MigrateProfile(BUI.GetDB())
		WritePicks(look)
	end,
}

local function FinishSetup(window)
	BUI.Events:AfterCombat(function()
		session.isFinishing = true
		-- the steps change the profile you came in with, so hand it back the way it was
		local look = CaptureLook(BUI.GetDB())
		WriteLook(session.openingLook)
		LOADERS[session.choice](look)
		ApplyBars()
		ApplyNameplates()
		if session.choice == 'import' then
			-- its pop-ups would open behind this window
			window:Hide()
			BUI.ExportImport.FinishImport(session.import.name, session.import.data)
		else
			BUI.Reload()
		end
	end, 'Setup.Finish')
end

local function Finish(kit, parent, width, page, window)
	local frame, y = StepFrame(kit, parent, width, "You're all set",
		'Here is what you picked. Click a card to change it, or finish to reload and keep it.')
	local cardWidth = TileWidth(width, COLUMNS)
	for index, spec in ipairs(SUMMARY_CARDS) do
		local x, down = TileSpot(index, cardWidth, SUMMARY.height)
		AddSummaryCard(kit, window, frame, x, y + down, cardWidth, spec, page)
	end

	y = y + TilesHeight(#SUMMARY_CARDS, SUMMARY.height) + STEP.gap
	AddFooter(kit, frame, y, 'Finish and reload', function() FinishSetup(window) end, function() page:Select('nameplates') end)
	return frame
end

local BUILDERS = { welcome = Welcome, profile = Profile, scale = Scale, skins = Skins, theme = Theme, bars = Bars, nameplates = Nameplates, finish = Finish }

BUI.OptionsWindow.New('setup', {
	globalName = 'BluUISetupFrame',
	onOpen = function(shell)
		local install = BestInstall(BUI.Installs)
		local hasInstall = install.class == UnitClassBase('player')
		local barAddon = BarAddons()[1]
		session = {
			openingLook = CaptureLook(BUI.GetDB()),
			choice = hasInstall and 'install' or 'own',
			picked = hasInstall and { [install.name] = true } or {},
			ownName = '',
			isSkinned = true,
			bars = 'ours', barAddon = barAddon and barAddon.key,
			nameplates = C_AddOns.IsAddOnLoaded('Platynator') and 'bui' or 'mine',
			done = {},
		}
		shell:RebuildPage('setup')
	end,
	onClosed = RestoreOpeningLook,
	build = function(tab, shell)
		BUILib.Layout.RailPage(tab, shell, {
			title = 'Setup BluUI',
			rail = { style = 'steps', groups = { { items = STEPS } }, isDone = function(step) return session.done[step.id] end },
			build = function(kit, _, parent, width, step, page)
				return { BUILDERS[step.id](kit, parent, width, page, shell.window) }
			end,
		})
	end,
})
