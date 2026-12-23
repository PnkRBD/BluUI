local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout

local RAIL_GROUPS = {
	{ title = 'Damage meter', items = {
		{ id = 'windows', label = 'Windows', icon = 'layout' },
		{ id = 'look', label = 'Look', icon = 'palette' },
		{ id = 'bars', label = 'Bars', icon = 'order' },
		{ id = 'text', label = 'Text', icon = 'text' },
		{ id = 'switching', label = 'Switching', icon = 'shuffle' },
		{ id = 'behavior', label = 'Behavior', icon = 'cog' },
	} },
}
local TAB_IDS = { 'windows', 'look', 'bars', 'text', 'switching', 'behavior' }
-- the ones a window can have its own version of
local LOOK_PAGES = { 'look', 'bars', 'text' }
local PAGE_WIDTH = 960
local MENU_WIDTH = 170
-- past this many the size box runs off the screen, those get dragged
local MOST_SIZES = 4

-- the game does this one itself, we only flip its setting
local CLEAR_ON_ENTER = 'damageMeterResetOnNewInstance'

local SHOW = {
	{ value = 'always', text = 'Always' },
	{ value = 'combat', text = 'In combat' },
	{ value = 'group', text = 'In a group' },
	{ value = 'instance', text = 'In dungeons and raids' },
}
local FOLLOW_CHAT = {
	{ value = 'off', text = 'Off' },
	{ value = 'size', text = 'Same size' },
	{ value = 'mirror', text = 'Same size, mirrored' },
}
local CLICKS_THROUGH = {
	{ value = 'never', text = 'Never' },
	{ value = 'combat', text = 'In a fight' },
	{ value = 'always', text = 'Always' },
}
local ROLES = {
	{ role = 'TANK', name = 'As a tank' },
	{ role = 'HEALER', name = 'As a healer' },
	{ role = 'DAMAGER', name = 'As damage' },
}
local ALL, KEEP = 'all', 'keep'
local OUTLINES = {
	{ value = BUI.C.GLOBAL_OPTION, text = 'Same as BluUI' },
	{ value = '', text = 'None' },
	{ value = 'OUTLINE', text = 'Outline' },
	{ value = 'THICKOUTLINE', text = 'Thick outline' },
}

local Kit = BUI.OptionsKit
local Option, Toggle, Color = Kit.Option, Kit.Toggle, Kit.Color
local fonts, textures, pictures
local rail
-- which window the look pages change, nil is all of them
local lookWindow
local switchWindow = 1

local function Settings()
	return BUI.GetDB().damageMeter
end

local function Apply()
	BUI.DamageMeter.Refresh()
end

local function IsOpen(index)
	for _, window in ipairs(BUI.DamageMeter.OpenWindows()) do
		if window.index == index then return true end
	end
	return false
end

-- what the look pages write to
local function LookSettings()
	return lookWindow and BUI.DamageMeter.Themes.SettingsOf(lookWindow) or Settings()
end

local function RebuildLater(pages)
	BUILib.Defer(function()
		for _, id in ipairs(pages) do rail:Rebuild(id) end
	end)
end

local function WindowEntries(first)
	local entries = { first }
	for number, window in ipairs(BUI.DamageMeter.OpenWindows()) do
		local list = BUI.DamageMeter.Fights.KINDS[window:Choice().kind].name
		table.insert(entries, { value = window.index, text = ('%d, %s'):format(number, list) })
	end
	return entries
end

local function ThemeEntries()
	local entries = {}
	for index, theme in ipairs(BUI.DamageMeter.Themes.LIST) do entries[index] = { value = theme.key, text = theme.name } end
	return entries
end

-- reset goes back to what the theme ships with
local function LookOption(db, label, key, extra)
	extra = extra or {}
	extra.default = function() return BUI.DamageMeter.Themes.Shipped(db, key) end
	return Option(db, label, key, extra)
end

local function LookColor(db, label, key, extra)
	extra = extra or {}
	extra.default = function()
		local color = BUI.DamageMeter.Themes.Shipped(db, key)
		return color[1], color[2], color[3], color[4] or 1
	end
	return Color(db, label, key, extra)
end

local function HasChatLook()
	return BUI.DamageMeter.HasChatLook(lookWindow)
end

local function PickLookWindow(value)
	lookWindow = value ~= ALL and value or nil
	if lookWindow then
		local choice = Settings().windows[lookWindow]
		choice.own = choice.own or { looks = {} }
	end
	RebuildLater(LOOK_PAGES)
end

local function DropOwnLook()
	Settings().windows[lookWindow].own = nil
	lookWindow = nil
	Apply()
	RebuildLater(LOOK_PAGES)
end

local function AddLookPicker(board)
	local tools = {
		{
			entries = WindowEntries({ value = ALL, text = 'All windows' }),
			width = MENU_WIDTH,
			get = function() return lookWindow or ALL end,
			set = PickLookWindow,
		},
	}
	if lookWindow then
		table.insert(tools, { text = 'Same as the rest', style = 'control', tooltip = 'Drops everything you changed on just this window', onClick = DropOwnLook })
	end
	board:AddTools('Settings for', 'Pick a window to change only that one', tools)
end

-- linked windows share one of the two, the first in line decides
local function SizeOption(db, index, label, side)
	local limits = BUI.DamageMeter.LIMITS[side]
	return Option(db.windows[index], label, side, {
		min = limits[1], max = limits[2], step = 1,
		disabled = function() return BUI.DamageMeter.TakesFromOther(index, side) end,
	})
end

local function SizeOptions(db)
	local options = {}
	for number, window in ipairs(BUI.DamageMeter.OpenWindows()) do
		if number > MOST_SIZES then break end
		table.insert(options, SizeOption(db, window.index, ('Window %d width'):format(number), 'width'))
		table.insert(options, SizeOption(db, window.index, ('Window %d height'):format(number), 'height'))
	end
	table.insert(options, Option(db, 'Extra rows when pulled up', 'stretchRows', { min = 1, max = 35, step = 1 }))
	return options
end

local function AddWindow()
	local open = BUI.DamageMeter.OpenWindows()
	BUI.DamageMeter.AddWindow(open[#open])
end

local function CloseLast()
	local open = BUI.DamageMeter.OpenWindows()
	if #open > 1 then BUI.DamageMeter.CloseWindow(open[#open]) end
end

local function WindowBoard(ui, parent, width, db)
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		stacked = true,
		compact = true,
		title = 'Windows',
		description = 'Unlocked, drag a window to move it and pull the bar on any side to size it. Drop one against another to link them, then the bar between them gives one more room. Pull the title up to see more rows.',
	}))
	board:AddTools('Window', 'Size and when it shows', {
		Option(db, nil, 'show', { entries = SHOW, width = MENU_WIDTH }),
		{ icon = 'resize', title = 'Size', options = SizeOptions(db) },
		{ icon = 'cog', title = 'Options', options = {
			Option(db, 'Seconds to stay after combat', 'stayFor', { min = 0, max = 60, step = 1, disabled = function() return db.show ~= 'combat' end }),
			Option(db, 'Lock in place', 'locked', { separator = true }),
		} },
	}, Apply)
	board:AddTools('Click through', 'Clicks go to the game behind it, only while the windows are locked', {
		Option(db, nil, 'clickThrough', { entries = CLICKS_THROUGH, width = MENU_WIDTH }),
	}, Apply)
	board:AddTools('Follow the chat', 'As big as the chat, mirrored also puts it on the other side of the screen', {
		Option(db, nil, 'followChat', { entries = FOLLOW_CHAT, width = MENU_WIDTH }),
		{ icon = 'cog', title = 'Options', options = {
			Option(db, 'Same background and title height', 'chatLook', { disabled = function() return db.followChat == 'off' end }),
		} },
	}, function()
		Apply()
		Kit.Repaint()
	end)
	board:AddTools('More windows', 'As many as you like, each one also closes from its own gear', {
		{ text = 'Close last', style = 'control', onClick = CloseLast },
		{ text = 'Add', style = 'control', icon = 'plus', onClick = AddWindow },
	})
	return board
end

local function LookBoard(ui, parent, width)
	local db = LookSettings()
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, { stacked = true, compact = true, title = 'Look' }))
	AddLookPicker(board)
	board:AddTools('Theme', 'Each one keeps the changes you make to it', {
		{
			entries = ThemeEntries(),
			width = MENU_WIDTH,
			get = function() return db.theme end,
			set = function(value) BUI.DamageMeter.Themes.Pick(db, value) end,
			default = function() return 'thin' end,
		},
	}, function()
		Apply()
		Kit.Repaint()
	end)
	board:AddTools('Background', 'All the way down is see-through', {
		LookColor(db, 'Border color', 'borderColor', { disabled = HasChatLook }),
		LookColor(db, 'Title bar color', 'titleColor', { disabled = HasChatLook }),
		LookColor(db, 'Background color', 'fillColor', { opacity = false, disabled = HasChatLook }),
		LookOption(db, nil, 'opacity', { min = 0, max = 100, step = 1, disabled = HasChatLook }),
	}, Apply)
	board:AddTools('Picture', 'Sits behind the bars. Full bars cover it, unless the color behind them is see-through', {
		LookOption(db, nil, 'picture', { entries = pictures, width = MENU_WIDTH }),
		{ icon = 'cog', title = 'Options', options = {
			LookOption(db, 'Picture opacity', 'pictureOpacity', { min = 5, max = 100, step = 1, disabled = function() return db.picture == 'none' end }),
		} },
	}, Apply)
	board:AddTools('Title bar', 'Where it goes and what is on it', {
		{ icon = 'resize', title = 'Size', options = {
			LookOption(db, 'Title bar height', 'titleHeight', { min = 20, max = 40, step = 1, disabled = HasChatLook }),
		} },
		{ icon = 'cog', title = 'Options', options = {
			LookOption(db, 'At the bottom', 'titleBottom'),
			LookOption(db, 'Fight time', 'showTime', { separator = true }),
			LookOption(db, 'Pick a fight button', 'showFights'),
			LookOption(db, 'Clear button', 'showClear'),
			LookOption(db, 'Options button', 'showCog'),
			LookOption(db, 'Lock button', 'showLock'),
		} },
	}, Apply)
	return board
end

local function BarBoard(ui, parent, width)
	local db = LookSettings()
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, { stacked = true, compact = true, title = 'Bars' }))
	local function HasFullBars()
		return BUI.DamageMeter.Themes.Of(db).behind == true
	end
	local function HasNoTexture()
		local theme = BUI.DamageMeter.Themes.Of(db)
		return not theme.behind or theme.art ~= nil
	end
	AddLookPicker(board)
	board:AddTools('Bar', 'How it looks and how tall it is', {
		LookColor(db, 'Color behind the bar', 'trackColor'),
		{ icon = 'resize', title = 'Size', options = {
			LookOption(db, 'Bar height', 'rowHeight', { min = 18, max = 40, step = 1 }),
			LookOption(db, 'Line thickness, thin lines only', 'lineHeight', { min = 1, max = 8, step = 1, disabled = HasFullBars }),
			LookOption(db, 'Space between bars', 'rowGap', { min = 0, max = 10, step = 1 }),
		} },
		{ icon = 'cog', title = 'Options', options = {
			LookOption(db, 'Bar opacity', 'barOpacity', { min = 10, max = 100, step = 1 }),
			LookOption(db, 'Texture, full bars only', 'texture', { entries = textures, width = MENU_WIDTH, disabled = HasNoTexture }),
			LookOption(db, 'Bars slide to their new length', 'smooth'),
			LookOption(db, 'Fill from the right', 'fillFromRight', { separator = true }),
			LookOption(db, 'First bar at the bottom', 'growUp'),
		} },
	}, Apply)
	board:AddTools('Class colors', 'Off uses the one color you pick here', {
		LookColor(db, 'Bar color', 'barColor', { opacity = false }),
		LookOption(db, nil, 'classBars'),
	}, Apply)
	board:AddTools('Your own bar', 'Gives you a color nobody else has', {
		LookColor(db, 'Your color', 'ownColor', { opacity = false }),
		LookOption(db, nil, 'ownBar'),
	}, Apply)
	board:AddTools('Total bar', 'Everyone added up, before the first bar', {
		LookColor(db, 'Total bar color', 'totalColor', { opacity = false }),
		LookOption(db, nil, 'totalBar'),
	}, Apply)
	board:AddTools('Icons', 'Spec icon for players, spell icon for spells', {
		{ icon = 'resize', title = 'Size', options = {
			LookOption(db, 'Icon size, %', 'iconSize', { min = 50, max = 130, step = 1 }),
		} },
		LookOption(db, nil, 'icons'),
	}, Apply)
	board:AddTools('Outline', 'A thin line around every bar and icon', {
		LookColor(db, 'Outline color', 'edgeColor'),
		LookOption(db, nil, 'edges'),
	}, Apply)
	return board
end

local function TextBoard(ui, parent, width)
	local db = LookSettings()
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, { stacked = true, compact = true, title = 'Text and numbers' }))
	AddLookPicker(board)
	board:AddTools('Outline', 'An edge around every name, number and title', {
		LookColor(db, 'Outline color', 'outlineColor', { opacity = false }),
		LookOption(db, nil, 'outline', { entries = OUTLINES, width = MENU_WIDTH }),
		{ icon = 'cog', title = 'Options', options = {
			LookOption(db, 'Shadow when there is no outline', 'shadow', { disabled = function() return db.outline ~= '' end }),
		} },
	}, Apply)
	board:AddTools('Font', 'Font and size, and the color of the titles', {
		{ icon = 'text', title = 'Text', options = {
			LookOption(db, 'Font', 'font', { entries = fonts, width = MENU_WIDTH }),
			LookOption(db, 'Row text size', 'textSize', { min = 8, max = 18, step = 1 }),
			LookOption(db, 'Title text size', 'titleSize', { min = 8, max = 16, step = 1 }),
			LookColor(db, 'Title color', 'titleTextColor'),
		} },
	}, Apply)
	board:AddTools('Names', 'What a name shows and its color', {
		{ icon = 'text', title = 'Text', options = {
			LookColor(db, 'Name color', 'nameColor', { disabled = function() return db.classNames end }),
		} },
		{ icon = 'cog', title = 'Options', options = {
			LookOption(db, 'Rank number', 'ranks'),
			LookOption(db, 'Class colored names', 'classNames'),
			LookOption(db, 'Realm names', 'realms'),
		} },
	}, Apply)
	board:AddTools('Numbers', 'Which numbers each row shows', {
		{ icon = 'text', title = 'Text', options = {
			LookColor(db, 'Main number color', 'numberColor'),
			LookColor(db, 'Other numbers color', 'smallNumberColor'),
		} },
		{ icon = 'cog', title = 'Options', options = {
			LookOption(db, 'Total', 'showAmount'),
			LookOption(db, 'Per second', 'showRate'),
			LookOption(db, 'Percent, after the fight', 'showShare'),
			LookOption(db, 'One more digit, 81.3M', 'longNumbers', { separator = true }),
		} },
	}, Apply)
	return board
end

local function ListEntries()
	local Fights = BUI.DamageMeter.Fights
	local entries = { { value = KEEP, text = 'Leave it' } }
	for _, kinds in ipairs(Fights.KIND_GROUPS) do
		for _, kind in ipairs(kinds) do table.insert(entries, { value = kind, text = Fights.KINDS[kind].name }) end
	end
	return entries
end

local function RoleTool(choice, role)
	return {
		entries = ListEntries(),
		width = MENU_WIDTH,
		get = function() return choice.byRole and choice.byRole[role] or KEEP end,
		set = function(value)
			choice.byRole = choice.byRole or {}
			choice.byRole[role] = value ~= KEEP and value or nil
			-- forget the last one, so it switches right away
			choice.role = nil
		end,
		default = function() return KEEP end,
	}
end

local function BossTool(choice, key)
	return {
		entries = ListEntries(),
		width = MENU_WIDTH,
		get = function() return choice[key] or KEEP end,
		set = function(value) choice[key] = value ~= KEEP and value or nil end,
		default = function() return KEEP end,
	}
end

local function SwitchingBoard(ui, parent, width, db)
	local choice = db.windows[switchWindow]
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		stacked = true,
		compact = true,
		title = 'Switching',
		description = 'A window can change its list by itself. After a boss it goes back when the next fight starts.',
	}))
	board:AddTools('Settings for', 'Each window switches on its own', {
		{
			entries = WindowEntries(),
			width = MENU_WIDTH,
			get = function() return switchWindow end,
			set = function(value)
				switchWindow = value
				RebuildLater({ 'switching' })
			end,
		},
	})
	for _, entry in ipairs(ROLES) do
		board:AddTools(entry.name, 'What it shows when you change to this role', { RoleTool(choice, entry.role) }, Apply)
	end
	board:AddTools('After a boss kill', 'Until the next fight', { BossTool(choice, 'afterKill') }, Apply)
	board:AddTools('After a wipe', 'Until the next fight', { BossTool(choice, 'afterWipe') }, Apply)
	return board
end

local function BehaviorBoard(ui, parent, width, db)
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, { stacked = true, compact = true, title = 'Behavior' }))
	board:AddTools('Update every', 'Seconds between updates, lower is smoother but costs more', {
		Option(db, nil, 'updateEvery', { min = 0.1, max = 3, step = 0.1 }),
	}, Apply)
	board:AddTools('Always show me', 'Takes the last row when you are further down the list', { Toggle(db, nil, 'alwaysMe') }, Apply)
	board:AddTools('Back to the live fight', 'A new fight closes old fights and spell lists', { Toggle(db, nil, 'backToLive') }, Apply)
	board:AddTools('Hover panel', 'Spells and targets when you point at a player', {
		{ icon = 'cog', title = 'Options', options = {
			Option(db, 'Spells', 'hoverSpells', { min = 3, max = 20, step = 1 }),
			Option(db, 'Targets', 'hoverTargets', { min = 0, max = 10, step = 1 }),
		} },
		Toggle(db, nil, 'hover'),
	}, Apply)
	board:AddTools('Ask before clearing', 'So a stray click on the clear button costs nothing', { Toggle(db, nil, 'confirmClear') }, Apply)
	board:AddTools('Clear by itself', 'A finished run is kept in the fight list, under the skull', {
		{ icon = 'cog', title = 'Clear when', options = {
			{
				label = 'You enter a new dungeon or raid',
				get = function() return C_CVar.GetCVarBool(CLEAR_ON_ENTER) end,
				set = function(value) C_CVar.SetCVar(CLEAR_ON_ENTER, value and '1' or '0') end,
			},
			Option(db, 'A Mythic+ key starts', 'clearOnKey'),
			Option(db, 'A Mythic+ key or queued dungeon is done', 'clearOnFinish'),
			Option(db, 'You join a new group', 'clearOnGroup'),
		} },
	}, Apply)
	return board
end

local BOARDS = {
	windows = WindowBoard,
	look = LookBoard,
	bars = BarBoard,
	text = TextBoard,
	switching = SwitchingBoard,
	behavior = BehaviorBoard,
}

local function IsOn()
	return BUI.IsModuleEnabled('damageMeter')
end

-- a closed window can't be the one you're changing
local function RebuildAll()
	if lookWindow and not IsOpen(lookWindow) then lookWindow = nil end
	if not IsOpen(switchWindow) then switchWindow = 1 end
	BUILib.Defer(function() rail:Rebuild() end)
end

BUI.PageEngine.RegisterPage('damagemeter', {
	title = 'Damage meter',
	buttonText = 'Damage meter',
	icon = 'order',
	OnBuild = function(pageFrame)
		fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		textures = BUI.BuildTextureDropdownItems(BUI.C.GLOBAL_OPTION)
		pictures = BUI.DamageMeter.PictureEntries()
		lookWindow, switchWindow = nil, 1
		local page = Layout.Page(pageFrame, PAGE_WIDTH)
		rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'Damage meter',
			placeholder = 'Search damage meter settings...',
			disabled = function() return not IsOn() end,
			tools = {
				{ icon = 'enable', tooltip = 'Turn the damage meter on or off', get = IsOn, set = function(value) BUI.SetModuleEnabled('damageMeter', value) end },
				{ icon = 'eye', tooltip = 'Show test bars, so you can see what you change', get = BUI.DamageMeter.IsTesting, set = BUI.DamageMeter.SetTesting },
			},
			tabs = TAB_IDS,
			rail = { groups = RAIL_GROUPS },
			build = function(ui, _, parent, width, item)
				return { BOARDS[item.id](ui, parent, width, Settings()) }
			end,
		})
		BUI.OnModuleChange('damageMeterLook', Kit.Repaint)
		BUI.OnModuleChange('damageMeterWindows', RebuildAll)
		BUI.OnModuleChange('damageMeterLists', RebuildAll)
		pageFrame._page = rail.adapter
		page:AutoRefresh()
	end,
	OnHide = function()
		if BUI.DamageMeter.IsTesting() then BUI.DamageMeter.SetTesting(false) end
	end,
})
