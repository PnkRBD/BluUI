local BUI = BluUI
local BUILib = BUI.BUILibClient
local Kit = BUI.OptionsKit
local Widget = BUILib.Widget

local BLU_PROFILE = 'Blu'
local SCALE_KEY = 'Setup.ScaleApply'
local COLUMNS = 3
local CARD_RADIUS = 8

local STEP = { pad = 24, height = 580, button = 30, gap = 28 }
local TILE = { gap = 16, pad = 20 }
local HERO = { width = 180, height = 240 }
local PROFILE = { height = 124, avatar = 32 }
local SCALE = { height = 108, pad = 18, readout = 44 }
local MOCK = { width = 172, height = 80, tab = 22 }
local SKIN = { height = 238, inset = 12, preview = 150, gap = 20 }
local THEME = { height = 110, swatchWidth = 96, swatchHeight = 34, band = 124, gap = 16, row = 48, control = 300 }
local BARS = { height = 72, gap = 10, textX = 66, stateRight = 52, stateWidth = 120 }
local SUMMARY = { height = 148, avatar = 28, readout = 40 }

local STEPS = {
	{ id = 'welcome', label = 'Welcome', sub = 'What this does' },
	{ id = 'profile', label = 'Profile', sub = 'Start from one' },
	{ id = 'scale', label = 'Scale', sub = 'Sharp on your monitor' },
	{ id = 'skins', label = 'Skins', sub = 'Blizzard windows, but dark' },
	{ id = 'theme', label = 'Theme', sub = 'Your bars, your colors' },
	{ id = 'bars', label = 'Action bars', sub = 'Ours or yours' },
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
local GROUP_LOOK_KEYS = { 'transparentHealth', 'healthOpacity', 'useClassColor', 'healthColor', 'bgColor' }

local BLIZZARD_BACKDROP = {
	bgFile = 'Interface\\Tooltips\\UI-Tooltip-Background',
	edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
	tile = true, tileEdge = true, tileSize = 16, edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local BAR_ADDONS = { 'Bartender4', 'Dominos', 'Neuron', 'RazerNaga' }
-- one of these is enough to get asked about the bars
local OTHER_UI = { 'Tukui', 'Baganator', 'Bagnon', 'AdiBags', 'ArkInventory', 'BetterBags' }
local SUITE_PREFIX = '^EllesmereUI'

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
	for _, group in ipairs({ profile.groupFrames.party, profile.groupFrames.raid }) do
		for _, key in ipairs(GROUP_LOOK_KEYS) do table.insert(places, { group, key }) end
		table.insert(places, { group.absorb, 'color' })
		table.insert(places, { group.healAbsorb, 'color' })
	end
	return places
end

local function CaptureLook(profile)
	local look = { scale = profile.uiScale.scale }
	for index, place in ipairs(LookPlaces(profile)) do look[index] = CopyValue(place[1][place[2]]) end
	return look
end

local function WriteTheme(profile, look)
	for index, place in ipairs(LookPlaces(profile)) do place[1][place[2]] = CopyValue(look[index]) end
end

local function WriteScale(profile, look)
	if look.scale then profile.uiScale.scale = look.scale end
end

local function RestoreLook()
	WriteTheme(BUI.GetDB(), session.openingLook)
	WriteScale(BUI.GetDB(), session.openingLook)
end

local function ProfileExists(name)
	return tContains(BUI.db:GetProfiles(), name)
end

-- the steps change the profile you came in with, so hand it back the way it was
local function CommitProfile()
	local name = session.profile
	if name == BUI.db:GetCurrentProfile() then return end
	local look = CaptureLook(BUI.GetDB())
	local isNew = not ProfileExists(name)
	RestoreLook()

	BUI._suppressProfileCallback = true
	BUI.db:SetProfile(name)
	if isNew then BUI.ExportImport.ApplyDefaultProfile(BUI.GetDB()) end
	BUI.MigrateProfile(BUI.GetDB())
	BUI._suppressProfileCallback = nil

	if session.visited.theme then WriteTheme(BUI.GetDB(), look) end
	if session.visited.scale then WriteScale(BUI.GetDB(), look) end
end

local function RestoreOpeningLook()
	if session.isFinishing or session.profile == session.openingProfile then return end
	BUI.Events:AfterCombat(function()
		RestoreLook()
		BUI.ApplyScale()
		BUI.Scale.SyncButtons()
		BUI.ExportImport.RefreshAllModules()
	end, 'Setup.RestoreOpeningLook')
end

local function UsedProfiles()
	local used = { Default = true, [BUI.db:GetCurrentProfile()] = true }
	for _, name in pairs(BUI.db.sv.profileKeys) do used[name] = true end
	for _, character in pairs(BUI.db.sv.char) do
		local specProfiles = character.specProfiles
		for _, name in pairs(specProfiles and specProfiles.map or {}) do used[name] = true end
	end
	return used
end

local function CharacterNames()
	local names = {}
	for character in pairs(BUI.db.sv.profileKeys) do
		local name = character:match('^(.-) %- ')
		if name then names[name] = true end
	end
	return names
end

-- ours or named after a character, and nobody is on it
local function RemoveLeftoverProfiles()
	local used, characters = UsedProfiles(), CharacterNames()
	for _, name in ipairs(BUI.db:GetProfiles()) do
		local owner = name:match('^(.-) %d+$') or name
		if not used[name] and (characters[owner] or name == BLU_PROFILE) then BUI.db:DeleteProfile(name, true) end
	end
end

local function UsageText(name)
	local count, isMine = Kit.ProfileUsers(name)
	if isMine and count == 1 then return 'This character only' end
	if isMine then return ('This character and %d more'):format(count - 1) end
	if count == 0 then return 'Not used by any character yet' end
	return ('Used by %d character%s'):format(count, count == 1 and '' or 's')
end

local function FreshProfileName()
	local base = UnitName('player')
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
	local forward = kit.Button(frame, text, 'primary', Forward)
	forward:SetPoint('BOTTOMRIGHT', 0, STEP.pad + 1)
	if Back then kit.Button(frame, 'Back', 'secondary', Back):SetPoint('RIGHT', forward, 'LEFT', -10, 0) end

	local rule = kit.DottedRule(frame)
	rule:SetPoint('BOTTOMLEFT')
	rule:SetPoint('BOTTOMRIGHT')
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

local function LogoAvatar(parent)
	local logo = parent:CreateTexture(nil, 'ARTWORK')
	logo:SetTexture(BUI.C.ICON_PATH)
	logo:SetSize(PROFILE.avatar, PROFILE.avatar)
	return logo
end

-- a whole letter, some of them take more than one byte
local function FirstLetter(word)
	return (word:match('[%z\1-\127\194-\244][\128-\191]*') or ''):upper()
end

local function InitialsAvatar(kit, parent, name)
	local first, second = name:match('^%s*(%S*)%s*(%S*)')
	return kit.Initials(parent, PROFILE.avatar, FirstLetter(first) .. FirstLetter(second))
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
		"Start from Blu's profile, one of yours, or your own",
		'Pick a scale that is sharp on your screen',
		'Decide if Blizzard windows get the dark look',
		'Pick how your unit frames look',
		'Choose who runs your action bars',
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

local function NeedsBarsStep()
	if #RivalBars() > 0 then return true end
	for _, name in ipairs(OTHER_UI) do
		if C_AddOns.DoesAddOnExist(name) and IsOnHere(name) then return true end
	end
	for _, name in ipairs(SuiteAddons()) do
		if IsOnHere(name) then return true end
	end
	return false
end

local function BarOptions()
	local isOurs = BUI.GetDB().modules.actionBars ~= false
	local options = { { key = 'ours', title = "BluUI's action bars", owner = 'BluUI', isOn = isOurs } }
	local rivals = RivalBars()
	for _, rival in ipairs(rivals) do
		table.insert(options, { key = rival.name, title = rival.label, owner = rival.owner, isOn = rival.isOn, isRival = true })
	end
	if #rivals == 0 then
		table.insert(options, { key = 'blizzard', title = "Blizzard's action bars", owner = 'Blizzard', isOn = not isOurs })
	end
	return options, #rivals > 0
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
	if not session.visited.bars then return end
	BUI.GetDB().modules.actionBars = session.bars == 'ours'
	for _, rival in ipairs(RivalBars()) do SwitchRival(rival, rival.name == session.bars) end
	C_AddOns.SaveAddOns()
end

local function PickProfile(page, tile)
	session.profile, session.isNewProfile = tile.name, tile.isNew == true
	page:Rebuild('profile')
end

local function ProfileTiles()
	local current = session.openingProfile
	local tiles = { { name = BLU_PROFILE, title = BLU_PROFILE, note = "Bluhu's profile, ready to play" } }
	if current ~= BLU_PROFILE then table.insert(tiles, { name = current, title = current, note = UsageText(current) }) end

	local fresh = session.isNewProfile and session.profile or FreshProfileName()
	table.insert(tiles, {
		name = fresh, title = 'Make your own', isNew = true,
		note = ('A new profile called %s, starting from the defaults'):format(fresh),
	})
	return tiles
end

local function ProfileAvatar(kit, card, tile)
	if tile.isNew then return kit.IconAvatar(card, PROFILE.avatar, 'plus') end
	if tile.name == BLU_PROFILE then return LogoAvatar(card) end
	return InitialsAvatar(kit, card, tile.name)
end

local function Profile(kit, parent, width, page)
	local frame, y = StepFrame(kit, parent, width, 'Pick a profile',
		"A profile is one full set of BluUI settings. Start from Blu's, keep the one you're on, or make your own. "
		.. 'The next steps change whichever one you pick.')
	local tiles = ProfileTiles()
	local tileWidth = TileWidth(width, COLUMNS)
	local textWidth = tileWidth - TILE.pad * 2
	for index, tile in ipairs(tiles) do
		local x, down = TileSpot(index, tileWidth, PROFILE.height)
		local isPicked = session.isNewProfile == (tile.isNew == true) and session.profile == tile.name
		local card = kit.ChoiceCard(frame, x, y + down, tileWidth, PROFILE.height, isPicked, function() PickProfile(page, tile) end)
		ProfileAvatar(kit, card, tile):SetPoint('TOPLEFT', TILE.pad, -TILE.pad)
		local title = OneLine(kit, card, tile.title, 13, 'text', textWidth)
		title:SetPoint('TOPLEFT', TILE.pad, -(TILE.pad + PROFILE.avatar + 14))
		kit.Text(card, tile.note, 11, 'muted', textWidth):SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -6)
	end

	AddFooter(kit, frame, y + TilesHeight(#tiles, PROFILE.height) + STEP.gap, 'Next', function()
		if session.profile ~= BLU_PROFILE then
			NextStep(page, 'scale')
			return
		end
		-- that one comes with a look of its own, so skip those steps
		session.done.profile = true
		ShowStep(page, NeedsBarsStep() and 'bars' or 'finish')
	end, function() page:Select('welcome') end)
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

-- all but the experience bar, that one is never on after a setup
local function SkinnedWindows()
	local _, order = BUI.Skinning.GetSkinRegistry()
	local windows = {}
	for _, id in ipairs(order) do
		if id ~= 'experiencebar' then windows[id] = true end
	end
	return windows, CountTable(windows)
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

	local red, green, blue = 0, 0, 0
	if not style.dark then red, green, blue = BUI.Tools.GetUnitClassColor('player') end
	local health = swatch:CreateTexture(nil, 'ARTWORK')
	health:SetTexture(Widget.WHITE)
	Widget.PixelPoint(health, 'TOPLEFT', nil, nil, 1, -1)
	Widget.PixelPoint(health, 'BOTTOMLEFT', nil, nil, 1, 1)
	health:SetWidth((THEME.swatchWidth - 2) * 0.72)
	health:SetVertexColor(red, green, blue, style.glass and 0.45 or 1)

	local missing = swatch:CreateTexture(nil, 'ARTWORK')
	missing:SetTexture(Widget.WHITE)
	missing:SetPoint('TOPLEFT', health, 'TOPRIGHT')
	Widget.PixelPoint(missing, 'BOTTOMRIGHT', nil, nil, -1, 1)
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
	stage:SetAllPoints()
	stage:SetClipsChildren(true)
	themeStage = stage

	local captions = { kit.Text(stage, 'PLAYER', 9, 'faint'), kit.Text(stage, 'TARGET', 9, 'faint') }
	local notice = kit.Text(stage, 'Preview after combat', 12, 'muted')
	notice:SetPoint('CENTER')

	local function Paint()
		local isLocked = UnitFrames.StageLocked()
		notice:SetShown(isLocked)
		for _, caption in ipairs(captions) do caption:Hide() end
		if isLocked then return end

		UnitFrames.ClearStage(stage)
		local spots = { UnitFrames.StagePair(stage, kit, 320, 80, 18, { bare = true, absorbs = 'both' }) }
		for index, x in ipairs(spots) do
			captions[index]:ClearAllPoints()
			captions[index]:SetPoint('CENTER', x, 12 - THEME.band / 2)
			captions[index]:Show()
		end
	end

	Paint()
	UnitFrames.WatchStage(stage, Paint)
	return Paint
end

local function MatchSwitch(kit, row)
	return kit.Switch(row, BUI.Installer.MatchesGroupFrames, function(isOn)
		BUI.Installer.SetMatchGroupFrames(isOn)
		BUI.Installer.SyncGroupFrames()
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
	{ title = 'Match party and raid frames', note = 'Party and raid frames get the same look', Control = MatchSwitch },
	{ title = 'Health fill opacity', note = 'How see-through the health bar is', Control = OpacitySlider },
	{ title = 'Absorb colors', note = 'Shields and heal absorbs on the health bar', Control = AbsorbSwatches },
}

local function AddThemeRows(kit, frame, y, width, Apply)
	local card = CreateFrame('Frame', nil, frame)
	card:SetPoint('TOPLEFT', 0, -y)
	card:SetSize(width, #THEME_ROWS * THEME.row)
	kit.RoundBox(card, CARD_RADIUS, 'card', 'cardEdge')
	for index, spec in ipairs(THEME_ROWS) do
		local row = CreateFrame('Frame', nil, card)
		row:SetPoint('TOPLEFT', 0, -(index - 1) * THEME.row)
		row:SetSize(width, THEME.row)
		kit.Text(row, spec.title, 13, 'text'):SetPoint('BOTTOMLEFT', row, 'LEFT', TILE.pad, 2)
		kit.Text(row, spec.note, 11, 'muted'):SetPoint('TOPLEFT', row, 'LEFT', TILE.pad, -4)
		spec.Control(kit, row, Apply):SetPoint('RIGHT', -TILE.pad, 0)
		if index > 1 then
			local rule = kit.Fill(row, 'cardEdge', 'ARTWORK')
			rule:SetPoint('TOPLEFT', TILE.pad, 0)
			rule:SetPoint('TOPRIGHT', -TILE.pad, 0)
			Widget.HairlineHeight(rule)
		end
	end
end

local function Theme(kit, parent, width, page)
	local frame, y = StepFrame(kit, parent, width, 'Unit frames',
		'Pick a look. The preview shows your real frames, and it changes as you click.')
	AddStyleTiles(kit, frame, y, width, page)
	y = y + THEME.height + THEME.gap
	local band = kit.PreviewBand(frame, width, THEME.band)
	band:SetPoint('TOPLEFT', 0, -y)
	local PaintStage = AddStage(kit, band)
	y = y + THEME.band + THEME.gap

	AddThemeRows(kit, frame, y, width, BUI.Dispatcher.NewDelayed(function()
		BUI.UnitFrames:Refresh()
		BUI.Installer.SyncGroupFrames()
		PaintStage()
	end, 0.15))
	y = y + #THEME_ROWS * THEME.row + STEP.gap
	AddFooter(kit, frame, y, 'Next', function() NextStep(page, 'bars') end, function() page:Select('skins') end)
	return frame
end

local function AddonAvatar(parent, name)
	local atlas = C_AddOns.GetAddOnMetadata(name, 'IconAtlas')
	local texture = C_AddOns.GetAddOnMetadata(name, 'IconTexture')
	if not texture and not atlas then return nil end

	local icon = parent:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(PROFILE.avatar, PROFILE.avatar)
	if atlas then
		icon:SetAtlas(atlas)
		return icon
	end
	icon:SetTexture(texture)
	-- the game's own icons are square with a border
	if texture:lower():find('^interface.icons.') then
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		icon:SetMask(BUILib.GetLibMedia('circle_mask'))
	end
	return icon
end

local function BarAvatar(kit, row, option)
	if option.key == 'ours' then return LogoAvatar(row) end
	if option.key == 'blizzard' then return kit.IconAvatar(row, PROFILE.avatar, 'order') end
	return AddonAvatar(row, option.key) or InitialsAvatar(kit, row, option.owner)
end

local function BarNote(option)
	if option.key == 'ours' then return 'Built into BluUI' end
	if option.key == 'blizzard' then return "The game's own action bars" end
	return option.isOn and 'Installed and on right now' or 'Installed, switched off on this character'
end

local function BarState(option, isPicked)
	if isPicked then return option.isOn and 'Stays on' or 'Turns on' end
	return option.isOn and 'Turns off' or 'Stays off'
end

local function AddBarRow(kit, frame, y, width, option, page)
	local isPicked = option.key == session.bars
	local row = kit.ChoiceCard(frame, 0, y, width, BARS.height, isPicked, function()
		session.bars = option.key
		page:Rebuild('bars')
	end)
	BarAvatar(kit, row, option):SetPoint('LEFT', TILE.pad, 0)
	row.ring:ClearAllPoints()
	row.ring:SetPoint('RIGHT', -TILE.pad, 0)

	local textWidth = width - BARS.textX - BARS.stateRight - BARS.stateWidth - TILE.pad
	OneLine(kit, row, option.title, 14, 'text', textWidth, 'title'):SetPoint('BOTTOMLEFT', row, 'LEFT', BARS.textX, 2)
	OneLine(kit, row, BarNote(option), 11, 'muted', textWidth):SetPoint('TOPLEFT', row, 'LEFT', BARS.textX, -4)
	local state = kit.Text(row, BarState(option, isPicked), 13, isPicked and 'text' or 'muted', BARS.stateWidth, 'title')
	state:SetJustifyH('RIGHT')
	state:SetPoint('RIGHT', -BARS.stateRight, 0)
end

local function Bars(kit, parent, width, page)
	local options, hasRivals = BarOptions()
	local isStillThere = FindInTableIf(options, function(option) return option.key == session.bars end)
	if not isStillThere then session.bars = 'ours' end

	local text = "Pick who runs your action bars. BluUI's bars, or the game's own."
	if hasRivals then
		text = "Our action bars don't get along with other bar addons. Pick the one you want and we'll switch the rest off."
	end
	local frame, y = StepFrame(kit, parent, width, 'Action bars', text)
	for _, option in ipairs(options) do
		AddBarRow(kit, frame, y, width, option, page)
		y = y + BARS.height + BARS.gap
	end
	AddFooter(kit, frame, y - BARS.gap + STEP.gap, 'Next', function() NextStep(page, 'finish') end, function()
		page:Select(session.profile == BLU_PROFILE and 'profile' or 'theme')
	end)
	return frame
end

local function ProfileSummary()
	if session.isNewProfile then return session.profile, 'A new profile, made when you finish' end
	if not ProfileExists(session.profile) then return session.profile, "Bluhu's profile, added when you finish" end
	return session.profile, UsageText(session.profile)
end

local function ScaleSummary()
	local scale = UIParent:GetScale()
	local status = BUI.ApproxEqual(scale, BUI.ClampedUIScale()) and 'Pixel-perfect for %d x %d' or 'Off the pixel grid for %d x %d'
	return ('%.4f'):format(scale), status:format(GetPhysicalScreenSize())
end

local function SkinsSummary()
	if not session.visited.skins then return 'Unchanged', 'From the profile' end
	if not session.isSkinned then return 'Off', "Blizzard windows keep Blizzard's look" end
	local _, count = SkinnedWindows()
	return 'All', ('Every one of the %d Blizzard windows gets the dark look'):format(count)
end

local function ThemeSummary()
	local style = BUI.Installer.AppliedStyle()
	if not style then return 'Unchanged', 'Pick a look on the Theme step' end
	return style.name, BUI.Installer.MatchesGroupFrames() and 'Party and raid frames match' or 'Party and raid frames keep their own look'
end

local function BarsSummary()
	if not session.visited.bars then
		return BUI.GetDB().modules.actionBars ~= false and 'BluUI' or 'Off', 'From the profile'
	end
	local owner, changes = 'BluUI', {}
	for _, option in ipairs((BarOptions())) do
		local isPicked = option.key == session.bars
		if isPicked then owner = option.owner end
		if option.isRival and option.isOn ~= isPicked then
			table.insert(changes, option.title .. (isPicked and ' turns on' or ' turns off'))
		end
	end
	return owner, changes[1] and table.concat(changes, ', ') or 'No other bar addons change'
end

local SUMMARY_CARDS = {
	{ step = 'profile', icon = 'profile', label = 'Profile', Read = ProfileSummary },
	{ step = 'scale', icon = 'resize', label = 'Scale', Read = ScaleSummary },
	{ step = 'skins', icon = 'eye', label = 'Skins', Read = SkinsSummary },
	{ step = 'theme', icon = 'layout', label = 'Unit frames', Read = ThemeSummary },
	{ step = 'bars', icon = 'order', label = 'Action bars', Read = BarsSummary },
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
	local value = OneLine(kit, card, picked, SUMMARY.readout, 'text', width - TILE.pad * 2)
	value:SetPoint('TOPLEFT', TILE.pad, -(TILE.pad + SUMMARY.avatar + 14))
	OneLine(kit, card, note, 11, 'muted', width - TILE.pad * 2):SetPoint('TOPLEFT', value, 'BOTTOMLEFT', 0, -6)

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

local function FinishSetup()
	BUI.Events:AfterCombat(function()
		session.isFinishing = true
		CommitProfile()
		if session.visited.skins then BUI.Skinning.WriteSkinsEnabled(session.isSkinned and SkinnedWindows() or {}) end
		ApplyBars()
		BUI.Reload()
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
	frame:SetScript('OnShow', function() BUI.Confetti.Burst(window.frame) end)

	y = y + TilesHeight(#SUMMARY_CARDS, SUMMARY.height) + STEP.gap
	AddFooter(kit, frame, y, 'Finish and reload', FinishSetup, function()
		local hadBars = session.profile ~= BLU_PROFILE or NeedsBarsStep()
		page:Select(hadBars and 'bars' or 'profile')
	end)
	return frame
end

local BUILDERS = { welcome = Welcome, profile = Profile, scale = Scale, skins = Skins, theme = Theme, bars = Bars, finish = Finish }

BUI.OptionsWindow.New('setup', {
	globalName = 'BluUISetupFrame',
	onOpen = function(shell)
		RemoveLeftoverProfiles()
		local profile = BUI.db:GetCurrentProfile()
		session = {
			openingProfile = profile, openingLook = CaptureLook(BUI.GetDB()),
			profile = profile, isNewProfile = false,
			isSkinned = true, bars = 'ours',
			visited = {}, done = {},
		}
		shell:RebuildPage('setup')
	end,
	onClosed = RestoreOpeningLook,
	build = function(tab, shell)
		BUILib.Layout.RailPage(tab, shell, {
			title = 'Setup BluUI',
			rail = { style = 'steps', groups = { { items = STEPS } }, isDone = function(step) return session.done[step.id] end },
			build = function(kit, _, parent, width, step, page)
				session.visited[step.id] = true
				return { BUILDERS[step.id](kit, parent, width, page, shell.window) }
			end,
		})
	end,
})
