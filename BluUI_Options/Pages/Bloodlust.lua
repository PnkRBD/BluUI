local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local Bloodlust = BUI.Bloodlust

local PAGE_WIDTH = 960
local MENU_WIDTH = 160
local HOLD = { min = 0.5, max = 10, step = 0.5 }
local FLASH = { min = 0.2, max = 5, step = 0.1 }

local Kit = BUI.OptionsKit
local Option = Kit.Option
local fonts, sounds

local function Settings()
	return BUI.GetDB().bloodlust
end

local function Text(db, label, key)
	return Option(db, label, key, { kind = 'input', placeholder = 'Nothing' })
end

local function Sound(db, label, key)
	return Option(db, label, key, {
		entries = sounds,
		width = MENU_WIDTH,
		onChange = function() BUI.PlaySoundByName(db[key]) end,
	})
end

-- every alert has the same two in its T
local function Wording(db, title, colorKey, textKey)
	return { icon = 'text', title = title, options = {
		Kit.Color(db, 'Text color', colorKey),
		Text(db, 'Text', textKey),
	} }
end

local function DisplayBoard(ui, parent, width, db)
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		title = 'Display',
		description = 'Text or one icon, and where it sits. Use [spell] for the buff name and [time] for the countdown.',
	}))
	board:AddTools('Look', 'Text or icon, font, size and position', {
		Kit.Menu(db, 'style', BUI.C.TEXT_OR_ICON_OPTIONS, MENU_WIDTH),
		{ icon = 'text', title = 'Text', options = {
			Option(db, 'Font', 'font', { entries = fonts, width = MENU_WIDTH }),
			Option(db, 'Font size', 'fontSize', { min = 8, max = 48, step = 1 }),
		} },
		{ title = 'Icon', options = {
			Option(db, 'Icon beside text', 'showIcon'),
			Option(db, 'Size beside text', 'iconSize', { min = 12, max = 64, step = 1 }),
			Option(db, 'Icon look size', 'tileSize', { min = 24, max = 96, step = 1, separator = true }),
		} },
		BUI.PositionTool(db),
	}, Bloodlust.Refresh)
	return board
end

local function AlertsBoard(ui, parent, width, db)
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		title = 'Alerts',
		description = 'One-off announcements, each with its own sound.',
	}))
	board:AddTools('Used', 'When someone pops Bloodlust', {
		Sound(db, 'Sound', 'soundOnUsed'),
		Wording(db, 'Used', 'usedColor', 'usedFormat'),
		{ title = 'Used', options = {
			Option(db, 'Hold seconds', 'usedHoldDuration', HOLD),
			Option(db, 'Flash', 'flashOnUsed'),
			Option(db, 'Flash seconds', 'flashDuration', FLASH),
			Option(db, 'Speak', 'ttsOnUsed'),
			Text(db, 'Speak text', 'ttsUsedText'),
		} },
	}, Bloodlust.Refresh)
	board:AddTools('Available', 'When Bloodlust comes off cooldown', {
		Sound(db, 'Sound', 'soundOnReady'),
		Wording(db, 'Available', 'readyColor', 'readyFormat'),
		{ title = 'Available', options = {
			Option(db, 'Hold seconds', 'readyHoldDuration', HOLD),
			Option(db, 'Keep on screen', 'showWhenReady'),
			Option(db, 'Hide in town', 'readyHideInTown'),
			Option(db, 'Dungeons only', 'readyDungeonOnly'),
			Option(db, 'Flash', 'flashOnReady'),
			Option(db, 'Flash seconds', 'flashReadyDuration', FLASH),
			Option(db, 'Speak', 'ttsOnReady'),
			Text(db, 'Speak text', 'ttsReadyText'),
		} },
	}, Bloodlust.Refresh)
	return board
end

local function CountdownsBoard(ui, parent, width, db)
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		title = 'Countdowns',
		description = 'Live timers while the buff runs or recharges.',
	}))
	board:AddTools('Active', 'Timer while the buff runs', {
		Wording(db, 'Active', 'activeColor', 'activeFormat'),
		Option(db, nil, 'showWhenActive'),
	}, Bloodlust.Refresh)
	board:AddTools('On cooldown', 'Timer until Bloodlust is ready, with an optional warning before', {
		Wording(db, 'On cooldown', 'cdColor', 'cdFormat'),
		{ title = 'On cooldown', options = {
			Option(db, 'Hide in town', 'cdHideInTown'),
			Option(db, 'Dungeons only', 'cdDungeonOnly'),
			Option(db, 'Warn seconds before', 'warnBeforeReady', { min = 0, max = 60, step = 1 }),
			Sound(db, 'Warn sound', 'soundOnWarn'),
			Option(db, 'Speak warning', 'ttsOnWarn'),
			Text(db, 'Warning text', 'ttsWarnText'),
		} },
		Option(db, nil, 'showWhenCD'),
	}, Bloodlust.Refresh)
	return board
end

local function Boards(ui, _, parent, width)
	local db = Settings()
	return {
		DisplayBoard(ui, parent, width, db),
		AlertsBoard(ui, parent, width, db),
		CountdownsBoard(ui, parent, width, db),
	}
end

local function HeaderTools()
	return {
		{
			icon = 'enable',
			tooltip = 'Turn Bloodlust tracking on or off',
			get = function() return Settings().enabled == true end,
			set = function(value)
				Settings().enabled = value
				Bloodlust.Refresh()
			end,
		},
		{
			icon = 'eye',
			tooltip = 'Preview the alerts',
			get = Bloodlust.IsPreviewing,
			set = function(value)
				if value then Bloodlust.StartPreview() else Bloodlust.StopPreview() end
			end,
		},
	}
end

BUI.PageEngine.RegisterPage('bloodlust', {
	title = 'Bloodlust',
	buttonText = 'Bloodlust',
	hidden = true,
	navParent = 'auras',
	OnBuild = function(pageFrame)
		fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		sounds = BUI.BuildSoundDropdownItems()
		local page = Layout.Page(pageFrame, PAGE_WIDTH)
		Layout.TablePage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'Bloodlust',
			placeholder = 'Search Bloodlust settings...',
			disabled = function() return Settings().enabled ~= true end,
			back = { label = 'Weaker Auras', onClick = function() BUI.PageEngine.NavigateToID('auras') end },
			tools = HeaderTools(),
			tabs = { { label = 'Bloodlust', build = Boards } },
		})
		BUI.OnModuleChange('bloodlust', Kit.Repaint)
		pageFrame._page = page
		page:AutoRefresh()
	end,
	OnHide = function()
		if Bloodlust.IsPreviewing() then Bloodlust.StopPreview() end
	end,
})
