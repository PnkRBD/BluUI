local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout, Theme = BUILib.Layout, BUILib.Theme
local Pixel = BUI.Pixel
local ActionBars = BUI.ActionBars

local PAGE_WIDTH = 960
local PREVIEW = { height = 112, pad = 14, minFont = 6, tick = 0.5 }
local TEXT_OFFSET = { min = -30, max = 30, step = 1 }
local BAR_SCALE = { min = 50, max = 200, step = 1 }
local APPLY_DELAY = 0.15
local MOCK_FILL = { 0.16, 0.17, 0.2, 1 }
local MOCK_PLAIN_FILL = { 0.11, 0.115, 0.13, 1 }

-- how big Blizzard's own buttons are, for when none of them are up
local MICRO = { width = 32, height = 40, count = 13, overlap = -5 }
local BAG = { size = 30, count = 6, gap = 4 }

local GROWTHS = {
	{ value = 'TOPLEFT', text = 'Top left' },
	{ value = 'TOPRIGHT', text = 'Top right' },
	{ value = 'BOTTOMLEFT', text = 'Bottom left' },
	{ value = 'BOTTOMRIGHT', text = 'Bottom right' },
}
local PICKUP_KEYS = {
	{ value = 'SHIFT', text = 'Shift' },
	{ value = 'CTRL', text = 'Ctrl' },
	{ value = 'ALT', text = 'Alt' },
	{ value = 'NONE', text = 'Never' },
}
local MODIFIER_PAGES = {
	{ value = 0, text = 'Off' },
	{ value = 2, text = 'Page 2' },
	{ value = 3, text = 'Page 3, bar 4 slots' },
	{ value = 4, text = 'Page 4, bar 5 slots' },
	{ value = 5, text = 'Page 5, bar 3 slots' },
	{ value = 6, text = 'Page 6, bar 2 slots' },
}
local GLOW_STYLES = {
	{ value = 'proc', text = 'Proc' },
	{ value = 'pixel', text = 'Pixel' },
	{ value = 'autocast', text = 'Autocast' },
	{ value = 'button', text = 'Button' },
}

-- region is what the label is called on a real button
local LABELS = {
	{ key = 'hotkey', region = 'HotKey', shownBy = 'showHotkey', title = 'Hotkey text', description = 'Keybind label on each button', sizeMax = 20 },
	{ key = 'count', region = 'Count', title = 'Count text', description = 'Stack and charge counts', sizeMax = 20 },
	{ key = 'macro', region = 'Name', shownBy = 'showMacroText', title = 'Macro text', description = 'Macro and spell names along the bottom edge', sizeMax = 16 },
}
local BUTTON_SWITCHES = {
	showHotkey = { label = 'Hotkeys', tip = 'Keybind labels on this bar' },
	showMacroText = { label = 'Macro text', tip = 'Macro and spell names on this bar' },
	hideEmptyButtons = { label = 'Hide empty buttons', tip = 'Collapse slots with nothing in them' },
	clickThrough = { label = 'Click through', tip = 'Clicks pass through this bar, keybinds and tooltips still work' },
}
local NUMBERED_SWITCHES = { 'showHotkey', 'showMacroText', 'hideEmptyButtons', 'clickThrough' }

local EXTRA_BARS = {
	{
		key = 'pet', title = 'Pet bar', icon = 'paw', selfTag = 'BUI_PetBar', maxButtons = 10,
		description = 'Replaces the Blizzard pet bar. Turning it off needs a reload to bring the Blizzard one back.',
		summary = 'On or off, position, fill direction and layer',
		switches = { 'showHotkey', 'hideEmptyButtons', 'clickThrough' },
	},
	{
		key = 'stance', title = 'Stance bar', icon = 'stance', selfTag = 'BUI_StanceBar', maxButtons = 10,
		description = 'Replaces the Blizzard stance and form bar. Turning it off needs a reload to bring the Blizzard one back.',
		summary = 'On or off, position, fill direction and layer',
		countLabel = 'Max buttons, one per stance',
		switches = { 'showHotkey', 'clickThrough' },
	},
	{
		key = 'vehicle', title = 'Vehicle exit', icon = 'exit',
		description = 'One button to leave a vehicle, land a taxi early or cancel possession. Only shows when it can act.',
		summary = 'On or off, position and layer',
		toggles = { { key = 'clickThrough', label = 'Click through' } },
	},
	{
		key = 'micro', title = 'Micro menu', icon = 'apps',
		description = 'The Blizzard micro buttons on a bar you control.',
		summary = 'On or off, position and layer',
		toggles = { { key = 'clickThrough', label = 'Click through' } },
	},
	{
		key = 'bags', title = 'Bag bar', icon = 'bag', scaleOnly = true,
		description = 'The Blizzard bag buttons on a bar you control.',
		summary = 'On or off, position, scale and layer',
		toggles = { { key = 'singleBag', label = 'Single bag' } },
	},
	{
		key = 'extra', title = 'Extra action', icon = 'sparkle', scaleOnly = true,
		description = 'The Blizzard extra action and zone ability buttons on a bar you control. Turning it off needs a reload to bring the Blizzard one back.',
		summary = 'On or off, position, scale and layer',
		toggles = { { key = 'clickThrough', label = 'Click through' }, { key = 'blizzardArt', label = 'Blizzard art' } },
	},
}
local EXTRA_BY_KEY = {}
for _, extra in ipairs(EXTRA_BARS) do EXTRA_BY_KEY[extra.key] = extra end

local Kit = BUI.OptionsKit
local Window, Repaint, Option, Toggle, Color = Kit.Window, Kit.Repaint, Kit.Option, Kit.Toggle, Kit.Color

local selected = 'general'
local preview

-- 'bar3' is just bar 3 everywhere else
local function BarKey(id)
	return tonumber(id:match('^bar(%d+)$')) or id
end

local function RefreshPreview()
	if preview then preview:Update() end
end

local Apply = BUI.Dispatcher.NewDelayed(function()
	ActionBars.Refresh()
	RefreshPreview()
end, APPLY_DELAY)

local function NewBarApply(key)
	return BUI.Dispatcher.NewDelayed(function()
		ActionBars.RefreshOnly(key)
		RefreshPreview()
	end, APPLY_DELAY)
end

local barApplies = {}

local function ApplyFor(key)
	barApplies[key] = barApplies[key] or NewBarApply(key)
	return barApplies[key]
end

local function AddSwitch(board, db, key, label, tip, apply)
	local option = Toggle(db, label, key, { onChange = apply })
	board:AddSwitch(label, option.get, option.set, tip)
end

local function TextPosition(db, prefix)
	return Kit.Position({
		Option(db, 'Anchor', prefix .. 'Anchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS_SHORT }),
		Kit.Pixels(Option(db, 'Horizontal', prefix .. 'OffsetX', TEXT_OFFSET)),
		Kit.Pixels(Option(db, 'Vertical', prefix .. 'OffsetY', TEXT_OFFSET)),
	})
end

local function TextBoard(ui, parent, width, db)
	local board = ui.Board(parent, width, { title = 'Button text', description = 'The labels drawn on every button.' })
	for _, label in ipairs(LABELS) do
		board:AddTools(label.title, label.description, {
			{ icon = 'text', title = label.title, options = {
				Color(db, label.title .. ' color', label.key .. 'Color'),
				Option(db, 'Size', label.key .. 'FontSize', { min = 6, max = label.sizeMax, step = 1 }),
			} },
			TextPosition(db, label.key),
		}, Apply)
	end
	board:AddTools('Cooldown text', 'Countdown on a button on cooldown, each bar turns it on and sets its size', {
		Color(db, 'Countdown color', 'cooldownColor'),
		{ title = 'Cooldown text', options = {
			Toggle(db, 'Decimals', 'showCooldownDecimals'),
			Option(db, 'Decimals under seconds', 'cooldownDecimalThreshold', { min = 1, max = 30, step = 1 }),
			Option(db, 'Warning under seconds', 'cooldownThreshold', { min = 0, max = 10, step = 1 }),
			Color(db, 'Warning color', 'cooldownThresholdColor'),
		} },
		TextPosition(db, 'cooldown'),
	}, Apply)
	board:AddTools('Item rank', 'Crafting quality badge on potions, flasks and other ranked items', {
		{ title = 'Item rank', options = { Option(db, 'Size', 'itemRankSize', { min = 8, max = 48, step = 1 }) } },
		TextPosition(db, 'itemRank'),
		Toggle(db, nil, 'showItemRank'),
	}, Apply)
	return board
end

local function ResetIcon(tooltip, Reset)
	return { icon = 'reset', tooltip = tooltip, onClick = function()
		Reset()
		Apply()
		Repaint()
	end }
end

local function PetColor(db)
	return {
		kind = 'swatch', tooltip = 'Active pet ability color',
		get = function()
			local chosen = db.petActiveColor or { Theme.GetAccent() }
			return chosen[1], chosen[2], chosen[3], 1
		end,
		set = function(red, green, blue) db.petActiveColor = { red, green, blue, 1 } end,
	}
end

local function LookBoard(ui, parent, width, db)
	local board = ui.Board(parent, width, { title = 'Buttons', description = 'Borders, backgrounds and effects shared by every bar.' })
	board:AddTools('Border', 'Pixel outline around every button', {
		Color(db, 'Border color', 'borderColor'),
		{ title = 'Border', options = { Option(db, 'Thickness', 'borderSize', { min = 1, max = 4, step = 1 }) } },
	}, Apply)
	board:AddTools('Active pet ability', 'Outline on pet abilities that are autocasting or set as the active mode, follows the accent until you pick a color', {
		PetColor(db),
		ResetIcon('Follow the accent color again', function() db.petActiveColor = false end),
	}, Apply)
	board:AddTools('Cooldown swipe', 'The dark sweep that drains while a cooldown runs', {
		Color(db, 'Swipe color', 'swipeColor'),
	}, Apply)
	board:AddTools('Empty buttons', 'Background behind slots with nothing in them', {
		Color(db, 'Background color', 'emptyButtonColor'),
		ResetIcon('Back to the default color', function() db.emptyButtonColor = CopyTable(BUI.Defaults.profile.actionBars.emptyButtonColor) end),
		Toggle(db, nil, 'emptyButtonBackground'),
	}, Apply)
	board:AddTools('Key presses', 'Flash a button while its keybind is held', {
		Color(db, 'Flash color', 'pressColor', { opacity = false }),
		{ title = 'Key presses', options = { Option(db, 'Flash opacity %', 'pressOpacity', { min = 5, max = 100, step = 1 }) } },
		Toggle(db, nil, 'showKeyPresses'),
	}, Apply)
	board:AddTools('Proc glow', 'Glow when a spell procs', {
		Color(db, 'Glow tint', 'procGlowColor', { opacity = false }),
		Kit.Menu(db, 'procGlowStyle', GLOW_STYLES),
		{ title = 'Proc glow', options = {
			Option(db, 'Speed %', 'procGlowSpeed', { min = 25, max = 400, step = 25 }),
			Option(db, 'Lines, pixel style', 'procGlowLines', { min = 4, max = 16, step = 1 }),
			Option(db, 'Thickness, pixel style', 'procGlowThickness', { min = 1, max = 5, step = 1 }),
		} },
		Toggle(db, nil, 'procGlow'),
	}, Apply)
	AddSwitch(board, db, 'castAnimation', 'Cast animation', 'The Blizzard fill sweep and burst while a spell casts or channels', Apply)
	AddSwitch(board, db, 'showAssistedCombat', 'Assisted combat', 'The Blizzard rotation helper markers on the buttons', Apply)
	AddSwitch(board, db.microBar, 'hidden', 'Hide the micro menu', 'Remove the Blizzard micro buttons entirely instead of carrying them on the Micro menu bar', Apply)
	AddSwitch(board, db.bagBar, 'hidden', 'Hide the bag bar', 'Remove the Blizzard bag buttons entirely instead of carrying them on the Bag bar', Apply)
	return board
end

local function ControlBoard(ui, parent, width, db)
	local board = ui.Board(parent, width, { title = 'Keybinds and moving', description = 'Binding keys, locking spells in place and dragging bars around.' })
	board:AddTools('Keybind mode', 'Hover any button and press a key or mouse button to bind it, Escape clears it. Also /bui keybind', {
		{ text = 'Start', onClick = ActionBars.ToggleKeybindMode },
	})
	board:AddTools('Lock buttons', 'Spells only leave a button while the pick-up key is held', {
		{ title = 'Lock buttons', options = { Option(db, 'Pick-up key', 'pickupKey', { entries = PICKUP_KEYS }) } },
		Toggle(db, nil, 'lockButtons'),
	}, Apply)
	board:AddTools('Unlock bars', 'Drag handles on every bar. Bars snap to each other and the screen edges, hold Shift to drag freely', {
		{ title = 'Moving bars', options = {
			Toggle(db, 'Snap while dragging', 'snapBars'),
			Option(db, 'Snap gap in pixels', 'snapGap', { min = 0, max = 12, step = 1 }),
		} },
		{ get = ActionBars.MoversUnlocked, set = ActionBars.SetMoversUnlocked },
	})
	return board
end

local function BarTools(key, db, bar)
	local options = { Option(db, 'Layer', 'frameStrata', { entries = BUI.C.STRATA_OPTIONS }) }
	if bar.maxButtons then table.insert(options, 1, Option(db, 'Fill from', 'growth', { entries = GROWTHS })) end
	for _, toggle in ipairs(bar.toggles or {}) do table.insert(options, Toggle(db, toggle.label, toggle.key)) end

	local tools = {
		BUI.PositionTool(db, { selfTag = bar.selfTag }),
		{ title = bar.title, options = options },
		Kit.Eye('Unlock to drag it', function() return ActionBars.BarUnlocked(key) end, function(value) ActionBars.SetBarUnlocked(key, value) end),
		Toggle(db, nil, 'enabled'),
	}
	if bar.scaleOnly then
		table.insert(tools, 2, { icon = 'resize', title = bar.title, options = { Option(db, 'Scale %', 'scale', BAR_SCALE) } })
	end
	return tools
end

local function AddButtonsRow(board, db, bar, apply)
	board:AddTools('Buttons', 'How many, how big and how they are spaced, height 0 keeps buttons square', {
		{ title = bar.title, options = {
			Option(db, bar.countLabel or 'Buttons', 'buttonCount', { min = 1, max = bar.maxButtons, step = 1 }),
			Option(db, 'Per row', 'buttonsPerRow', { min = 1, max = bar.maxButtons, step = 1 }),
		} },
		{ icon = 'resize', title = bar.title, options = {
			Option(db, 'Button size', 'buttonSize', { min = 20, max = 64, step = 1 }),
			Option(db, 'Height', 'buttonHeight', { min = 0, max = 64, step = 1 }),
			Option(db, 'Spacing', 'spacing', { min = 0, max = 16, step = 1 }),
			Option(db, 'Scale %', 'scale', BAR_SCALE),
		} },
	}, apply)
end

local function AddVehicleRow(board, db, bar, apply)
	board:AddTools('Size', 'Button size and overall scale', {
		{ icon = 'resize', title = bar.title, options = {
			Option(db, 'Button size', 'buttonSize', { min = 24, max = 80, step = 1 }),
			Option(db, 'Scale %', 'scale', BAR_SCALE),
		} },
	}, apply)
end

local function AddMicroRow(board, db, bar, apply)
	board:AddTools('Arrangement', 'Buttons per row, spacing and scale, or a vertical stack', {
		{ icon = 'resize', title = bar.title, options = {
			Option(db, 'Per row', 'buttonsPerRow', { min = 1, max = MICRO.count, step = 1 }),
			Option(db, 'Spacing', 'spacing', { min = -3, max = 12, step = 1 }),
			Option(db, 'Scale %', 'scale', BAR_SCALE),
			Toggle(db, 'Vertical', 'vertical'),
		} },
	}, apply)
end

local function AddPagingRow(board, db, description, apply)
	board:AddTools('Page switching', description, {
		{ title = 'Modifier pages', options = {
			Option(db.modifierPages, 'Ctrl page', 'ctrl', { entries = MODIFIER_PAGES }),
			Option(db.modifierPages, 'Alt page', 'alt', { entries = MODIFIER_PAGES }),
			Option(db.modifierPages, 'Shift page', 'shift', { entries = MODIFIER_PAGES }),
		} },
		Toggle(db, nil, 'pagingEnabled'),
	}, apply)
end

local function BarBoard(ui, parent, width, key, db, bar)
	local apply = ApplyFor(key)
	local board = ui.Board(parent, width, { title = bar.title, description = bar.description })
	board:AddTools(bar.title, bar.summary, BarTools(key, db, bar), apply)
	if bar.maxButtons then
		AddButtonsRow(board, db, bar, apply)
	elseif key == 'vehicle' then
		AddVehicleRow(board, db, bar, apply)
	elseif key == 'micro' then
		AddMicroRow(board, db, bar, apply)
	end
	board:AddTools('Mouseover fade', 'Fade the bar out until the cursor is over it', {
		{ title = 'Mouseover fade', options = {
			Option(db, 'Bar opacity %', 'alpha', { min = 10, max = 100, step = 1 }),
			Option(db, 'Faded opacity %', 'fadeAlpha', { min = 0, max = 100, step = 1 }),
			Option(db, 'Fade time in seconds', 'fadeDuration', { min = 0, max = 1, step = 0.05 }),
		} },
		Toggle(db, nil, 'fadeEnabled'),
	}, apply)
	if bar.paging then AddPagingRow(board, db, bar.paging, apply) end
	return board
end

local function ButtonsBoard(ui, parent, width, key, db, switches)
	local apply = ApplyFor(key)
	local board = ui.Board(parent, width, { title = 'Buttons', description = 'What the buttons on this bar show.' })
	for _, setting in ipairs(switches) do
		local switch = BUTTON_SWITCHES[setting]
		AddSwitch(board, db, setting, switch.label, switch.tip, apply)
	end
	board:AddTools('Cooldown text', 'Countdown numbers on this bar', {
		{ icon = 'text', title = 'Cooldown text', options = { Option(db, 'Text size', 'cooldownFontSize', { min = 8, max = 24, step = 1 }) } },
		Toggle(db, nil, 'showCooldownText'),
	}, apply)
	return board
end

local function NumberedBar(index)
	return {
		title = 'Bar ' .. index,
		description = 'Its keybinds follow the matching Blizzard bar, which is hidden while this is on. Turning it off needs a reload to bring the Blizzard one back.',
		summary = 'On or off, position, fill direction and layer',
		selfTag = 'BUI_ActionBar' .. index,
		maxButtons = 12,
		switches = NUMBERED_SWITCHES,
		paging = index == 1 and 'Vehicles, stances, possession and the page arrows swap what this bar shows'
			or 'Stances, possession and the modifier pages swap what this bar shows',
	}
end

local function Panes(ui, _, parent, width, item)
	if item.id == 'general' then
		local settings = ActionBars.GetSettings()
		return { TextBoard(ui, parent, width, settings), LookBoard(ui, parent, width, settings), ControlBoard(ui, parent, width, settings) }
	end

	local key = BarKey(item.id)
	local db = ActionBars.GetBarSettings(key)
	local bar = EXTRA_BY_KEY[key] or NumberedBar(key)
	local boards = { BarBoard(ui, parent, width, key, db, bar) }
	if bar.switches then boards[2] = ButtonsBoard(ui, parent, width, key, db, bar.switches) end
	return boards
end

local function MicroButtons()
	local buttons = {}
	for _, child in ipairs({ MicroMenu:GetChildren() }) do
		if child.layoutIndex and child:IsShown() then table.insert(buttons, child) end
	end
	table.sort(buttons, function(first, second) return first.layoutIndex < second.layoutIndex end)
	return buttons
end

local function BagButtons()
	local buttons = {}
	local names = ActionBars.BAG_BUTTON_NAMES
	for index = #names, 1, -1 do
		local button = _G[names[index]]
		if button:IsShown() then table.insert(buttons, button) end
	end
	return buttons
end

-- a bar that was never on has no frame yet
local function BarButtons(key)
	local bar = ActionBars.bars[key]
	local buttons = {}
	for _, button in ipairs(bar and bar.buttons or {}) do
		if button:IsShown() then table.insert(buttons, button) end
	end
	return buttons
end

local function BlizzardItems(live, count, width, height)
	local items = {}
	for index = 1, #live > 0 and #live or count do
		local item = { real = live[index], width = width, height = height }
		if item.real then item.width, item.height = item.real:GetSize() end
		items[index] = item
	end
	return items
end

local function BarItems(key, db)
	local live = BarButtons(key)
	local count = db.buttonCount
	local forms = key == 'stance' and GetNumShapeshiftForms() or 0
	if #live > 0 then
		count = #live
	elseif forms > 0 then
		count = math.min(count, forms)
	end

	local items, height = {}, db.buttonHeight > 0 and db.buttonHeight or db.buttonSize
	for index = 1, count do items[index] = { real = live[index], width = db.buttonSize, height = height } end
	return items
end

-- what's on the bar, how many go in a row and the gap between them
local function PreviewItems(key, db)
	if key == 'micro' then
		return BlizzardItems(MicroButtons(), MICRO.count, MICRO.width, MICRO.height), db.vertical and 1 or db.buttonsPerRow, MICRO.overlap + db.spacing
	elseif key == 'bags' then
		local items = BlizzardItems(BagButtons(), BAG.count, BAG.size, BAG.size)
		return items, #items, BAG.gap
	end
	return BarItems(key, db), db.buttonsPerRow, db.spacing
end

local function Rows(items, perRow, spacing)
	local rows = {}
	local width, height = 0, -spacing
	for index, item in ipairs(items) do
		local number = math.ceil(index / perRow)
		rows[number] = rows[number] or { width = -spacing, height = 0 }
		local row = rows[number]
		table.insert(row, item)
		row.width = row.width + spacing + item.width
		row.height = math.max(row.height, item.height)
	end
	for _, row in ipairs(rows) do
		width = math.max(width, row.width)
		height = height + spacing + row.height
	end
	return rows, width, height
end

local function NewMock(stage)
	local mock = CreateFrame('Frame', nil, stage)
	mock.fill = mock:CreateTexture(nil, 'BACKGROUND')
	mock.fill:SetAllPoints()
	mock.fill:SetTexture(BUI.C.FALLBACK_TEXTURE)
	mock.icon = mock:CreateTexture(nil, 'ARTWORK')
	mock.icon:SetAllPoints()
	for _, label in ipairs(LABELS) do
		mock[label.key] = mock:CreateFontString(nil, 'OVERLAY')
		Pixel.ApplyFont(mock[label.key], PREVIEW.minFont, BUI.GetAddonFont(), 'OUTLINE')
	end
	return mock
end

local function CopyArt(icon, texture)
	local atlas = texture:GetAtlas()
	if atlas then
		icon:SetAtlas(atlas)
	else
		icon:SetTexture(texture:GetTexture())
	end
	icon:SetTexCoord(texture:GetTexCoord())
	icon:SetVertexColor(texture:GetVertexColor())
end

-- micro buttons have no icon, just a normal texture and a greyed out one
local function ArtOf(button)
	if button.icon then return button.icon end
	return not button:IsEnabled() and button:GetDisabledTexture() or button:GetNormalTexture()
end

local function MirrorArt(mock, button)
	local portrait = button.Portrait
	if portrait and portrait:IsShown() then
		SetPortraitTexture(mock.icon, 'player')
		mock.icon:SetTexCoord(portrait:GetTexCoord())
		mock.icon:SetVertexColor(portrait:GetVertexColor())
		return true
	end

	local art = ArtOf(button)
	if art then CopyArt(mock.icon, art) end
	return art ~= nil
end

local function MirrorBlizzard(mock, button)
	local hasArt = button ~= nil and MirrorArt(mock, button)
	mock.icon:SetShown(hasArt)
	mock.fill:SetShown(not hasArt)
	if hasArt then
		Pixel.HideBorder(mock)
	else
		mock.fill:SetVertexColor(unpack(MOCK_PLAIN_FILL))
		Pixel.ApplyBorder(mock, 1, unpack(Theme.border.light))
	end
end

local function LabelText(button, label, db)
	local region = button[label.region]
	if not region or label.shownBy and not db[label.shownBy] then return '' end
	return region:GetText()
end

local function MirrorLabel(mock, label, settings, scale, text)
	local prefix = label.key
	local fontString = mock[prefix]
	local anchor = settings[prefix .. 'Anchor']
	Pixel.ApplyFont(fontString, math.max(PREVIEW.minFont, settings[prefix .. 'FontSize'] * scale), BUI.GetAddonFont(), 'OUTLINE')
	fontString:ClearAllPoints()
	fontString:SetPoint(anchor, mock, anchor, settings[prefix .. 'OffsetX'] * scale, settings[prefix .. 'OffsetY'] * scale)
	fontString:SetTextColor(unpack(settings[prefix .. 'Color']))
	fontString:SetText(text)
end

local function MirrorButton(mock, button, db, scale)
	local settings = ActionBars.GetSettings()
	local hasAction = button ~= nil and button:HasAction()
	local hasArt = hasAction and MirrorArt(mock, button)
	mock.icon:SetShown(hasArt)
	if button and not hasArt then
		mock.fill:SetVertexColor(ActionBars.EmptyButtonColor())
	else
		mock.fill:SetVertexColor(unpack(MOCK_FILL))
	end
	mock.fill:Show()

	if hasAction or not button or settings.emptyButtonBackground then
		Pixel.ApplyBorder(mock, settings.borderSize, unpack(settings.borderColor))
	else
		Pixel.HideBorder(mock)
	end
	if not button then return end
	for _, label in ipairs(LABELS) do MirrorLabel(mock, label, settings, scale, LabelText(button, label, db)) end
end

local function FillStage(band, stage, mocks, key, db)
	local items, perRow, spacing = PreviewItems(key, db)
	local rows, width, height = Rows(items, perRow, spacing)
	local room = PREVIEW.pad * 2
	local scale = math.min(db.scale / 100, (band:GetWidth() - room) / width, (PREVIEW.height - room) / height)
	local isBlizzard = key == 'micro' or key == 'bags'
	stage:SetSize(width * scale, height * scale)

	local used, y = 0, 0
	for _, row in ipairs(rows) do
		local x = 0
		for _, item in ipairs(row) do
			used = used + 1
			mocks[used] = mocks[used] or NewMock(stage)
			local mock = mocks[used]
			mock:SetSize(item.width * scale, item.height * scale)
			mock:SetPoint('TOPLEFT', x * scale, -(y + (row.height - item.height) / 2) * scale)
			for _, label in ipairs(LABELS) do mock[label.key]:SetText('') end
			if isBlizzard then
				MirrorBlizzard(mock, item.real)
			else
				MirrorButton(mock, item.real, db, scale)
			end
			mock:Show()
			x = x + item.width + spacing
		end
		y = y + row.height + spacing
	end
	for index = used + 1, #mocks do mocks[index]:Hide() end
end

local function BuildPreview(band, kit)
	local stage = CreateFrame('Frame', nil, band)
	stage:SetPoint('CENTER')
	stage:SetSize(1, 1)
	local note = kit.Text(band, 'Pick a bar from the rail to see it here', 12, 'muted')
	note:SetPoint('CENTER')
	local mocks = {}
	local ticker

	function band:Update()
		local key = BarKey(selected)
		-- the general page has no bar
		local db = ActionBars.GetBarSettings(key)
		note:SetShown(not db)
		stage:SetShown(db ~= nil)
		if db then FillStage(band, stage, mocks, key, db) end
	end

	band:HookScript('OnShow', function()
		band:Update()
		ticker = C_Timer.NewTicker(PREVIEW.tick, function() band:Update() end)
	end)
	band:HookScript('OnHide', function()
		if ticker then ticker:Cancel() end
		ticker = nil
	end)
	preview = band
end

local function RailGroups()
	local bars, extras = {}, {}
	for index = 1, ActionBars.BAR_COUNT do bars[index] = { id = 'bar' .. index, label = 'Bar ' .. index, icon = 'key' .. index } end
	for index, extra in ipairs(EXTRA_BARS) do extras[index] = { id = extra.key, label = extra.title, icon = extra.icon } end
	return {
		{ title = 'Settings', items = { { id = 'general', label = 'General', icon = 'cog' } } },
		{ title = 'Bars', items = bars },
		{ title = 'Other bars', items = extras },
	}
end

local function IsOn()
	return BUI.IsModuleEnabled('actionBars')
end

BUI.PageEngine.RegisterPage('actionbars', {
	title = 'Action Bars',
	buttonText = 'Action Bars',
	icon = 'dashboard',
	OnBuild = function(pageFrame)
		local page = Layout.Page(pageFrame, PAGE_WIDTH)
		-- the bars need a reload to come or go, so this one stays what it was
		local enabled = IsOn()
		local rail = Layout.RailPage(page:GetTab(1), { window = Window() }, {
			title = 'Action Bars',
			placeholder = 'Search action bar settings...',
			tools = {
				{
					icon = 'enable', tooltip = 'Turn the action bars module on or off, needs a reload', get = IsOn,
					set = function(value) BUI.ModulesPage.ConfirmReload('actionBars', value, Repaint) end,
				},
				Kit.Eye('Unlock to drag it', function() return enabled and ActionBars.MoversUnlocked() end, function(value)
					if enabled then ActionBars.SetMoversUnlocked(value) end
				end),
			},
			preview = enabled and { height = PREVIEW.height, build = BuildPreview } or nil,
			rail = { groups = RailGroups(), selected = selected },
			disabled = function() return not enabled end,
			build = Panes,
		})
		page:AutoRefresh()
		if not enabled then return end

		local Select = rail.Select
		function rail:Select(id)
			selected = id
			Select(self, id)
			Repaint()
			RefreshPreview()
		end
		-- the search box jumps to a bar with this
		pageFrame._selectModule = function(id) rail:Select(id) end
		ActionBars.OnMoversChanged('ActionBarsPage', Repaint)
		RefreshPreview()
	end,
})
