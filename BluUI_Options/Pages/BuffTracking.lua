local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local BuffTracking = BUI.BuffTracking
local Display, Hunter = BuffTracking.Display, BuffTracking.Hunter

local PAGE_WIDTH = 960
local LABEL_RANGE = 50
local OVERLAY_RANGE = 30
local TEXT_SIZE = { min = 10, max = 48, step = 1 }

local ALERT_MODES = {
	{ value = 'flash', text = 'Flash briefly' },
	{ value = 'stay', text = 'Stay on screen' },
}
local PACK_LEADER_POSITION = { selfTag = 'BUI_PackLeader', noCenter = true }
local MARK_POSITION = { selfTag = 'BUI_MarkWarning', fields = {
	posX = 'markPosX',
	posY = 'markPosY',
	anchorFrame = 'markAnchorFrame',
	anchorPoint = 'markAnchorPoint',
	anchorOffsetX = 'markAnchorOffsetX',
	anchorOffsetY = 'markAnchorOffsetY',
	centerHorizontally = 'markCenterHorizontally',
} }

local Kit = BUI.OptionsKit
local Repaint, Option, Toggle, Color = Kit.Repaint, Kit.Option, Kit.Toggle, Kit.TableColor
local fonts, sounds
-- the alert the detail page is about
local current
local previews = {}

local function ReadMedia()
	fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	sounds = BUI.BuildSoundDropdownItems()
end

local function RefreshTracker(key)
	local tracker = Display.GetTracker(key)
	if tracker then tracker.Refresh() end
end

local function Switch(board, db, label, key, Refresh)
	board:AddSwitch(label, function() return db[key] == true end, function(value)
		db[key] = value
		Refresh()
	end)
end

local function Font(db, key)
	return Option(db, 'Font', key, { entries = fonts })
end

local function Words(db, label, key)
	return Option(db, label, key, { kind = 'input', placeholder = 'Text' })
end

local function Nudge(db, label, key, range, separator)
	return Kit.Pixels(Option(db, label, key, { min = -range, max = range, step = 1, separator = separator }))
end

local function Seconds(db, key, label)
	return {
		kind = 'input',
		label = label,
		width = 70,
		placeholder = 'Seconds',
		get = function() return ('%g'):format(db[key]) end,
		set = function(text)
			local seconds = tonumber(text)
			if seconds then db[key] = math.clamp(seconds, 0.5, 14) end
			Repaint()
		end,
	}
end

local function TextTool(title, options)
	return { icon = 'text', title = title, options = options }
end

local function UnlockEye(db, Refresh, key)
	BUI.OnModuleChange(key, Repaint)
	return {
		icon = 'eye',
		tooltip = 'Unlock to drag it',
		get = function() return db.showAnchor == true end,
		set = function(value)
			db.showAnchor = value
			Refresh()
		end,
	}
end

local function MarkEye(db, Refresh)
	BUI.OnModuleChange('markWarning', Repaint)
	return {
		icon = 'eye',
		tooltip = 'Unlock to drag it',
		get = function() return db.markLocked == false end,
		set = function(value)
			db.markLocked = not value
			Refresh()
		end,
	}
end

local function OverlayEye()
	local Overlay = BuffTracking.KillCommandOverlay
	return Kit.Eye('Preview', Overlay.IsPreviewing, function(value)
		if value then Overlay.StartPreview() else Overlay.StopPreview() end
	end)
end

local function OpenPage(alert)
	current = alert
	BUI.PageEngine.pages.classAlert.stale = true
	BUI.PageEngine.NavigateToID('classAlert')
end

-- one row on the class tab, the cog goes to a page of its own
local function Alert(board, alert)
	alert.flag = alert.flag or 'enabled'
	alert.refresh = alert.refresh or function() RefreshTracker(alert.key) end
	local db, Refresh = BUI.GetDB()[alert.key], alert.refresh

	local tools = { { icon = 'cog', tooltip = 'Open the ' .. alert.title .. ' page', onClick = function() OpenPage(alert) end } }
	if alert.position then table.insert(tools, BUI.PositionTool(db, alert.position)) end
	if alert.eye then
		local eye = alert.eye(db, Refresh, alert.key)
		table.insert(tools, eye)
		table.insert(previews, { on = function() return db[alert.flag] == true end, eye = eye, after = Refresh })
	end
	table.insert(tools, Toggle(db, nil, alert.flag))
	board:AddTools(alert.title, alert.description, tools, Refresh, C_Spell.GetSpellTexture(alert.spell))
end

local function AddTextRow(board, db, alert)
	local label = alert.textLabel or 'Text'
	if alert.counted then label = label .. ', [stacks] is the count' end
	local options = {
		Font(db, 'font'),
		Color(db, 'Text color', 'textColor', true),
		Words(db, label, 'customText'),
	}
	if alert.altTextLabel then table.insert(options, Words(db, alert.altTextLabel, 'customTextAlt')) end
	table.insert(options, Option(db, 'Text size', 'textSize', TEXT_SIZE))

	local tools = { TextTool('Text', options) }
	if alert.textSeconds then
		table.insert(tools, { title = 'Timing', options = { Seconds(db, alert.textSeconds, 'Show at seconds left') } })
	end
	table.insert(tools, BUI.PositionTool(db, alert.position))
	table.insert(tools, Toggle(db, nil, 'showText'))
	board:AddTools('Text', 'Wording, font, size, color and where it sits', tools, alert.refresh)
end

local function AddSoundRow(board, db, alert)
	local tools = {
		Option(db, nil, 'sound', { entries = sounds, onChange = function() BUI.PlaySoundByName(db.sound) end }),
		{ icon = 'sound', title = 'Sound', options = {
			Option(db, 'Spoken text', 'ttsText', { kind = 'input', placeholder = 'Same as the alert text' }),
			Toggle(db, 'Say it', 'tts'),
		} },
	}
	if alert.soundSeconds then
		table.insert(tools, { title = 'Timing', options = { Seconds(db, alert.soundSeconds, 'Play at seconds left') } })
	end
	table.insert(tools, { icon = 'play', tooltip = 'Hear it', onClick = function() Display.PlayAlert(db) end })
	table.insert(tools, Toggle(db, nil, 'playSound'))
	board:AddTools('Sound', 'A sound and spoken text when it shows', tools, alert.refresh)
end

local function TextAlert(board, alert)
	alert.eye = UnlockEye
	alert.position = { selfTag = alert.frame }
	alert.build = function(db, Board, Refresh)
		local page = Board(alert.title, alert.quiet and 'What it shows and when.' or 'What it shows and how it sounds.')
		AddTextRow(page, db, alert)
		if not alert.quiet then AddSoundRow(page, db, alert) end
		if alert.extra then alert.extra(page, db, Refresh) end
	end
	Alert(board, alert)
end

local function StackTools(db, alert)
	local tools = {}
	for stack = 1, alert.stacks do
		tools[stack] = Color(db, stack == 1 and '1 stack' or stack .. ' stacks', 'stack' .. stack .. 'Color', true)
	end
	table.insert(tools, TextTool('Text', {
		Font(db, 'font'),
		Color(db, 'Text color', 'textColor', true),
		Option(db, 'Text size', 'textSize', TEXT_SIZE),
	}))
	table.insert(tools, BUI.PositionTool(db, alert.position))
	return tools
end

local function AddBarSwitch(page, db, label, Refresh, tip)
	page:AddSwitch(label, function() return db.displayMode == 'BARS' end, function(value)
		db.displayMode = value and 'BARS' or 'TEXT'
		Refresh()
	end, tip)
end

local function BarWidth(db, label, min, max)
	return Option(db, label, 'barWidth', { min = min, max = max, step = 1, disabled = function()
		return db.matchAnchorWidth and db.anchorFrame ~= ''
	end })
end

local function StackAlert(board, alert)
	alert.eye = UnlockEye
	alert.position = { selfTag = alert.frame, matchWidth = true }
	alert.build = function(db, Board, Refresh)
		local page = Board(alert.title, 'The stack count as a number or as bars.')
		AddBarSwitch(page, db, 'Show bars', Refresh)
		Switch(page, db, 'Hide when no stacks', 'hideWhenEmpty', Refresh)
		Switch(page, db, 'Only in combat', 'showOnlyInCombat', Refresh)
		Switch(page, db, 'Color by stack count', 'colorByStacks', Refresh)
		page:AddTools('Text', 'A color per stack count, the number itself and where it sits', StackTools(db, alert), Refresh)
		page:AddTools('Bars', 'Filled, empty and border colors, and the size of each bar', {
			Color(db, 'Filled color', 'filledColor', true),
			Color(db, 'Empty color', 'emptyColor', true),
			Color(db, 'Border color', 'borderColor', true),
			{ title = 'Bars', options = {
				BarWidth(db, 'Bar width', 30, 200),
				Option(db, 'Bar height', 'barHeight', { min = 4, max = 50, step = 1 }),
				Option(db, 'Bar spacing', 'barSpacing', { min = 0, max = 20, step = 1 }),
				Option(db, 'Border thickness', 'borderThickness', { min = 0, max = 4, step = 1 }),
			} },
		}, Refresh)
	end
	Alert(board, alert)
end

local function SplitBarAlert(board, alert)
	alert.eye = UnlockEye
	alert.position = { selfTag = alert.frame, matchWidth = true }
	alert.build = function(db, Board, Refresh)
		local page = Board(alert.title, 'The stack count as a number or as one bar.')
		AddBarSwitch(page, db, 'Show a bar', Refresh, 'One bar with a block for every stack, instead of the text')
		Switch(page, db, 'Only in combat', 'showOnlyInCombat', Refresh)
		page:AddTools('Bar', 'Filled, empty and border colors, the size of the blocks and a number on top', {
			Color(db, 'Filled color', 'filledColor', true),
			Color(db, 'Empty color', 'emptyColor', true),
			Color(db, 'Border color', 'borderColor', true),
			TextTool('Number on the bar', {
				Option(db, 'Number', 'numberSpot', { entries = Display.NUMBER_PLACES }),
				Color(db, 'Number color', 'numberColor', true),
				Option(db, 'Number size', 'numberSize', { min = 6, max = 32, step = 1 }),
			}),
			{ title = 'Bar', options = {
				BarWidth(db, 'Width of one stack', 2, 40),
				Option(db, 'Bar height', 'barHeight', { min = 6, max = 50, step = 1 }),
				Option(db, 'Line between stacks', 'barSpacing', { min = 1, max = 6, step = 1 }),
				Option(db, 'Border thickness', 'borderThickness', { min = 0, max = 2, step = 1 }),
				Toggle(db, 'Hide when no stacks', 'hideWhenEmpty'),
			} },
		}, Refresh)
		AddTextRow(page, db, alert)
		if not alert.quiet then AddSoundRow(page, db, alert) end
	end
	Alert(board, alert)
end

local function PackLeaderPage(db, Board, Refresh)
	local page = Board('Pack Leader', 'The beast cycle icon, its labels and extras.')
	Switch(page, db, 'Countdown text', 'showCountdownText', Refresh)
	Switch(page, db, 'Next and USE! text', 'showNextText', Refresh)
	Switch(page, db, 'Show the next icon', 'showNextIcon', Refresh)
	Switch(page, db, 'Only in combat', 'showOnlyInCombat', Refresh)
	Switch(page, db, 'Glow when ready', 'glowOnReady', Refresh)
	Switch(page, db, 'Animate transitions', 'animateTransitions', Refresh)
	page:AddTools('Beasts', 'A color for each beast', {
		Color(db.beastColors, 'Wyvern', 'wyvern'),
		Color(db.beastColors, 'Bear', 'bear'),
		Color(db.beastColors, 'Boar', 'boar'),
	}, Refresh)
	page:AddTools('Labels', 'Size and placement of the countdown and the next beast', {
		TextTool('Labels', {
			Option(db, 'Label size', 'labelTextSize', { min = 6, max = 32, step = 1 }),
			Nudge(db, 'Top text horizontal', 'topTextOffsetX', LABEL_RANGE, true),
			Nudge(db, 'Top text vertical', 'topTextOffsetY', LABEL_RANGE),
			Nudge(db, 'Bottom text horizontal', 'bottomTextOffsetX', LABEL_RANGE, true),
			Nudge(db, 'Bottom text vertical', 'bottomTextOffsetY', LABEL_RANGE),
		}),
	}, Refresh)
	page:AddTools('Icons', 'Size of the current and next icon, the gap between them and where they sit', {
		{ title = 'Icons', options = {
			Option(db, 'Icon size', 'iconSize', { min = 16, max = 64, step = 1 }),
			Option(db, 'Next icon size', 'nextIconSize', { min = 8, max = 64, step = 1 }),
			Option(db, 'Spacing', 'spacing', { min = 0, max = 16, step = 1 }),
		} },
		BUI.PositionTool(db, PACK_LEADER_POSITION),
	}, Refresh)
end

local function OverlayPage(db, Board, Refresh)
	local page = Board('Kill Command overlay', 'The countdown and beast name drawn on the icon.')
	Switch(page, db, 'Timer', 'showTimer', Refresh)
	Switch(page, db, 'Beast name', 'showBeastName', Refresh)
	Switch(page, db, 'Decimals', 'showDecimals', Refresh)
	page:AddTools('Timer', 'Color, size and where it sits on the icon', {
		TextTool('Timer', {
			Color(db, 'Timer color', 'timerColor', false),
			Option(db, 'Timer size', 'timerSize', { min = 6, max = 72, step = 1 }),
			Option(db, 'Timer anchor', 'timerAnchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
			Nudge(db, 'Timer horizontal', 'timerOffsetX', OVERLAY_RANGE),
			Nudge(db, 'Timer vertical', 'timerOffsetY', OVERLAY_RANGE),
			Option(db, 'Decimals under seconds', 'decimalThreshold', { min = 1, max = 10, step = 1, separator = true }),
		}),
	}, Refresh)
	page:AddTools('Beast name', 'Size and where it sits on the icon', {
		TextTool('Beast name', {
			Option(db, 'Beast name size', 'beastSize', { min = 6, max = 24, step = 1 }),
			Option(db, 'Beast name anchor', 'beastAnchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
			Nudge(db, 'Beast name horizontal', 'beastOffsetX', OVERLAY_RANGE),
			Nudge(db, 'Beast name vertical', 'beastOffsetY', OVERLAY_RANGE),
		}),
	}, Refresh)
end

local function PackLeaderBoard(Board)
	local board = Board('Pack Leader', 'Beast cycle helpers for Pack Leader.')
	local Overlay = BuffTracking.KillCommandOverlay
	Alert(board, {
		key = 'packLeader', spell = 471876,
		title = 'Pack Leader',
		description = 'Beast cycle icon with the cooldown countdown and the next beast',
		refresh = function()
			RefreshTracker('packLeader')
			Overlay.Refresh()
		end,
		eye = UnlockEye,
		position = PACK_LEADER_POSITION,
		build = PackLeaderPage,
	})
	Alert(board, {
		key = 'killCommandOverlay', spell = 34026,
		title = 'Kill Command overlay',
		description = 'Pack Leader countdown and the ready beast on the Kill Command icon',
		refresh = Overlay.Refresh,
		eye = OverlayEye,
		build = OverlayPage,
	})
end

local function MisdirectPage(db, Board, Refresh)
	local SmartMisdirect = BuffTracking.SmartMisdirect
	local page = Board('Who it picks', 'Your override, focus, tank or pet.', { { text = 'Create macro', onClick = SmartMisdirect.CreateMacro } })
	Switch(page, db, 'Use your focus', 'useFocus', Refresh)
	Switch(page, db, 'Prefer the tank', 'preferTank', Refresh)
	Switch(page, db, 'Fall back to your pet', 'fallbackPet', Refresh)
	page:AddTools('Override and tank', 'A player to always pick, and how the tank is found', {
		{ title = 'Who it picks', options = {
			{
				label = 'Override target',
				kind = 'input',
				placeholder = 'Name',
				get = function() return db.overrideName end,
				set = function(text)
					db.overrideName = text
					db.overrideRealm = ''
				end,
			},
			Option(db, 'Which tank', 'tankMethod', { entries = SmartMisdirect.TANK_METHOD_ITEMS }),
		} },
	}, Refresh)
end

local function MarkPage(db, Board, Refresh)
	local page = Board("Hunter's Mark", 'The callout, its icon and when it shows.')
	Switch(page, db, 'Combat only', 'markCombatOnly', Refresh)
	Switch(page, db, 'Group only', 'markGroupOnly', Refresh)
	Switch(page, db, 'Hide in town', 'markHideInTown', Refresh)
	page:AddTools('Text', 'Wording, font, size, color and where it sits', {
		TextTool('Text', {
			Font(db, 'markFont'),
			Color(db, 'Text color', 'markColor', true),
			Words(db, 'Text', 'markText'),
			Option(db, 'Text size', 'markFontSize', TEXT_SIZE),
		}),
		BUI.PositionTool(db, MARK_POSITION),
	}, Refresh)
	page:AddTools('Icon', 'Spell icon beside the text', {
		{ icon = 'resize', title = 'Icon', options = {
			Option(db, 'Icon size', 'markIconSize', { min = 12, max = 56, step = 1 }),
			Toggle(db, 'Icon only', 'markIconOnly'),
			Toggle(db, 'Pulse', 'markPulse'),
		} },
		Toggle(db, nil, 'markShowIcon'),
	}, Refresh)
end

local function AddFlashRow(page, db, Refresh)
	page:AddTools('When it shows', 'Flash it briefly or keep it up', {
		Option(db, 'Show', 'alertMode', { entries = ALERT_MODES }),
		{ title = 'When it shows', options = {
			Option(db, 'Flash for seconds', 'flashSeconds', { min = 1, max = 10, step = 1 }),
			Toggle(db, 'Flash on cast', 'flashOnCast'),
			Toggle(db, 'Flash on target change', 'flashOnTargetChange'),
		} },
	}, Refresh)
end

local function HunterUtilityBoard(Board)
	local board = Board('Utility', "Misdirection and Hunter's Mark helpers.")
	Alert(board, {
		key = 'smartMisdirect', spell = 34477,
		title = 'Smart Misdirection',
		description = 'One button that aims at your override, focus, tank or pet. '
			.. 'Bind it in Key Bindings or macro /click BUI_SmartMisdirect LeftButton. Right-click a group member to pin them.',
		refresh = BuffTracking.SmartMisdirect.Refresh,
		build = MisdirectPage,
	})
	Alert(board, {
		key = 'auras', flag = 'markWarning', spell = 257284,
		title = "Hunter's Mark",
		description = "Callout while your target is missing Hunter's Mark",
		refresh = BUI.Auras.HuntersMark.Refresh,
		position = MARK_POSITION,
		eye = MarkEye,
		build = MarkPage,
	})
	TextAlert(board, {
		key = 'misdirectAlert', frame = 'BUI_MisdirectAlert', spell = 34477,
		title = 'Misdirect alert',
		description = 'On-screen text naming your current Misdirection target',
		textLabel = 'Prefix',
		extra = AddFlashRow,
	})
end

local function AddGlowRow(page, db, Refresh)
	page:AddTools('Icon glow', 'Its own color for the Cobra Shot glow in the cooldown manager, which lights up at 4 stacks', {
		Color(db, 'Glow color', 'glowColor', true),
		Toggle(db, nil, 'glowIcon'),
	}, Refresh)
end

local function BeastMastery(Board)
	PackLeaderBoard(Board)
	local procs = Board('Procs', 'Text callouts for procs and stacks. The eye on a row lets you drag it, right-click the text to lock it again.')
	TextAlert(procs, {
		key = 'hunterKillCommand', frame = 'BUI_BuffTrackingHunterKC', spell = 34026,
		title = 'Kill Command',
		description = 'Text alert when Kill Command procs',
	})
	TextAlert(procs, {
		key = 'hunterCobraFang', frame = 'BUI_BuffTrackingHunterCF', spell = 193455, counted = true,
		title = 'Cobra Fang',
		description = 'Live tier set stack count, spent by Cobra Shot, up to 4',
		refresh = function()
			RefreshTracker('hunterCobraFang')
			BUI.CDM.RefreshActiveGlows()
		end,
		extra = AddGlowRow,
	})
	HunterUtilityBoard(Board)
end

local function Survival(Board)
	local procs = Board('Procs', 'Stacks and text callouts. The eye on a row lets you drag it, right-click the text to lock it again.')
	StackAlert(procs, {
		key = 'hunterTip', frame = 'BUI_BuffTrackingHunterTip', spell = 260286, stacks = 3,
		title = 'Tip of the Spear',
		description = 'Stacks as bars or a number, up to 3',
	})
	TextAlert(procs, {
		key = 'hunterRaptorSwipe', frame = 'BUI_BuffTrackingHunterRS', spell = 1273155,
		title = 'Raptor Swipe',
		description = 'Text alert while Raptor Swipe is active',
		altTextLabel = 'Text without Tip stacks',
	})
	TextAlert(procs, {
		key = 'hunterRaptorPrompt', frame = 'BUI_BuffTrackingHunterRaptorPrompt', spell = 186270,
		title = 'Raptor Prompt',
		description = 'Reminder to cast Raptor Strike when nothing else is up',
	})
	TextAlert(procs, {
		key = 'hunterKillCommand', frame = 'BUI_BuffTrackingHunterKC', spell = 259489,
		title = 'Kill Command',
		description = 'Text alert when Kill Command procs',
	})
	TextAlert(procs, {
		key = 'hunterChakram', frame = 'BUI_BuffTrackingHunterChakram', spell = 1264949,
		title = 'Moonlight Chakram',
		description = 'Sentinel reminder from Takedown until you throw Moonlight Chakram',
	})
	PackLeaderBoard(Board)
	HunterUtilityBoard(Board)
end

local function Marksmanship(Board)
	local procs = Board('Procs', 'Text callouts for procs. The eye on a row lets you drag it, right-click the text to lock it again.')
	TextAlert(procs, {
		key = 'hunterPreciseShots', frame = 'BUI_BuffTrackingHunterPS', spell = 260242,
		title = 'Precise Shots',
		description = 'Text alert while Precise Shots is active',
	})
	TextAlert(procs, {
		key = 'hunterLockAndLoad', frame = 'BUI_BuffTrackingHunterLnL', spell = 194594,
		title = 'Lock and Load',
		description = 'Text alert when Lock and Load procs',
	})
	TextAlert(procs, {
		key = 'hunterBulletstorm', frame = 'BUI_BuffTrackingHunterBS', spell = 389019, counted = true,
		title = 'Bulletstorm',
		description = 'Empowered Aimed Shots left after Rapid Fire',
	})
	TextAlert(procs, {
		key = 'hunterChakram', frame = 'BUI_BuffTrackingHunterChakram', spell = 1264949,
		title = 'Moonlight Chakram',
		description = 'Sentinel reminder when your time to throw Moonlight Chakram after Trueshot is running out',
		textSeconds = 'lastCallSeconds',
	})
	HunterUtilityBoard(Board)
end

local function Mistweaver(Board)
	TextAlert(Board('Mistweaver', 'Reminders for Mistweaver procs.'), {
		key = 'monkVivaciousVivification', frame = 'BUI_MonkVivaciousVivification', spell = 392883,
		title = 'Vivacious Vivification',
		description = 'Reminder when your instant Vivify is ready',
	})
end

local function Restoration(Board)
	local board = Board('Restoration', 'Reminders for Restoration upkeep and procs.')
	TextAlert(board, {
		key = 'druidLifebloom', frame = 'BUI_DruidLifebloom', spell = 33763,
		title = 'Lifebloom refresh',
		description = 'REFRESH when your Lifebloom is about to fall off',
		textSeconds = 'refreshSeconds',
		soundSeconds = 'soundSeconds',
	})
	TextAlert(board, {
		key = 'druidClearcasting', frame = 'BUI_DruidClearcasting', spell = 16870,
		title = 'Clearcasting',
		description = 'Text alert while Clearcasting makes your next Regrowth free',
	})
end

local function Feral(Board)
	TextAlert(Board('Feral', 'Reminders for Feral procs.'), {
		key = 'druidClearcasting', frame = 'BUI_DruidClearcasting', spell = 135700,
		title = 'Clearcasting',
		description = 'Text alert while Clearcasting makes your next Shred, Thrash or Swipe free',
	})
end

local function Arcane(Board)
	SplitBarAlert(Board('Arcane', 'Stack callouts for Arcane. The eye on a row lets you drag it, right-click it to lock it again.'), {
		key = 'mageArcaneSalvo', frame = 'BUI_MageArcaneSalvo', spell = 1242974, counted = true,
		title = 'Arcane Salvo',
		description = 'Live stack count, built by Arcane Missiles and spent by Arcane Barrage',
		textLabel = 'Label',
	})
end

local function Frost(Board)
	SplitBarAlert(Board('Frost', 'Stack callouts for Frost. The eye on a row lets you drag it, right-click it to lock it again.'), {
		key = 'mageFreezing', frame = 'BUI_MageFreezing', spell = 1221389, counted = true, quiet = true,
		title = 'Freezing',
		description = 'Freezing stacks on your target, the ones Ice Lance shatters',
		textLabel = 'Label',
	})
end

local function AddBeaconSwitches(page, db, Refresh)
	Switch(page, db, 'Only in combat', 'showOnlyInCombat', Refresh)
	Switch(page, db, 'Only in a group', 'groupOnly', Refresh)
	Switch(page, db, 'Hide in town', 'hideInTown', Refresh)
end

local function Holy(Board)
	local beacons = Board('Beacons', 'Reminders for a beacon that is on nobody, and for Beacon of Virtue when you can cast it. The eye on a row lets you drag it, right-click the text to lock it again.')
	TextAlert(beacons, {
		key = 'paladinBeaconOfLight', frame = 'BUI_PaladinBeaconOfLight', spell = 53563, quiet = true,
		title = 'Beacon of Light',
		description = 'Text while nobody in your group has your Beacon of Light',
		extra = AddBeaconSwitches,
	})
	TextAlert(beacons, {
		key = 'paladinBeaconOfFaith', frame = 'BUI_PaladinBeaconOfFaith', spell = 156910, quiet = true,
		title = 'Beacon of Faith',
		description = 'Text while nobody in your group has your Beacon of Faith, only with the talent',
		extra = AddBeaconSwitches,
	})
	TextAlert(beacons, {
		key = 'paladinBeaconOfVirtue', frame = 'BUI_PaladinBeaconOfVirtue', spell = 200025, quiet = true,
		title = 'Beacon of Virtue',
		description = 'Text while Beacon of Virtue is ready to cast, in place of the other two with the talent',
		extra = AddBeaconSwitches,
	})

	local board = Board('Procs', 'Reminders for Holy procs.')
	TextAlert(board, {
		key = 'paladinInfusionOfLight', frame = 'BUI_PaladinInfusionOfLight', spell = 54149, counted = true,
		title = 'Infusion of Light',
		description = 'Reminder while your next Flash of Light is instant',
	})
	TextAlert(board, {
		key = 'paladinHandOfDivinity', frame = 'BUI_PaladinHandOfDivinity', spell = 414273, counted = true,
		title = 'Hand of Divinity',
		description = 'Reminder while your next Holy Light is instant at half mana',
	})
	TextAlert(board, {
		key = 'paladinEmpyreanLegacy', frame = 'BUI_PaladinEmpyreanLegacy', spell = 387178,
		title = 'Empyrean Legacy',
		description = 'Reminder while your next Word of Glory also casts Light of Dawn',
	})
end

local function Rogue(Board)
	local CDM = BUI.CDM
	local board = Board('Bleeds', 'Garrote, Rupture and Crimson Tempest on your cooldowns.')
	board:AddTools('Grey while missing', 'Their icons are grey with no timer until the bleed is on your target, then they show its time', {
		{ get = function() return BUI.GetDB().cdm.greyBleeds end, set = CDM.SetGreyBleeds },
	}, nil, C_Spell.GetSpellTexture(1943))
end

-- no tracker stands behind the bleeds, so nobody keeps a rogue's spec for us. Outlaw has none of the three
local function HasBleeds()
	local _, class = UnitClass('player')
	return class == 'ROGUE' and C_SpecializationInfo.GetSpecialization() ~= 2
end

local function IsSpec(class, index)
	return function() return BuffTracking.IsSpec(class, index) end
end

local SPECS = {
	{ IsActive = Hunter.IsBeastMastery, AddBoards = BeastMastery },
	{ IsActive = Hunter.IsSurvivalHunter, AddBoards = Survival },
	{ IsActive = Hunter.IsMarksmanshipHunter, AddBoards = Marksmanship },
	{ IsActive = IsSpec('MONK', 2), AddBoards = Mistweaver },
	{ IsActive = IsSpec('DRUID', 4), AddBoards = Restoration },
	{ IsActive = IsSpec('DRUID', 2), AddBoards = Feral },
	{ IsActive = IsSpec('MAGE', 1), AddBoards = Arcane },
	{ IsActive = IsSpec('MAGE', 3), AddBoards = Frost },
	{ IsActive = IsSpec('PALADIN', 1), AddBoards = Holy },
	{ IsActive = HasBleeds, AddBoards = Rogue },
}

local function AddModuleSwitch(board)
	board:AddSwitch('Buff tracking module', function() return BUI.IsModuleEnabled('buffTracking') end, function(value)
		BUI.ModulesPage.ConfirmReload('buffTracking', value, Repaint)
	end, 'Turning it on or off needs a reload')
end

local function ClassBoards(ui, _, parent, width)
	ReadMedia()
	previews = {}
	local boards = {}
	local function Board(title, description)
		local board = ui.Board(parent, width, { title = title, description = description })
		if #boards == 0 and not BUI.IsModuleEnabled('buffTracking') then AddModuleSwitch(board) end
		table.insert(boards, board)
		return board
	end

	for _, spec in ipairs(SPECS) do
		if spec.IsActive() then spec.AddBoards(Board) end
	end
	if #boards == 0 then
		local board = Board('Class', 'Trackers for the buffs and procs of your spec.')
		board:AddRow('Nothing for this spec yet', 'Hunters, Mistweaver Monks, Feral and Restoration Druids, Arcane and Frost Mages, Holy Paladins and Assassination and Subtlety Rogues have class trackers')
	end
	return boards
end

local function DetailBoards(ui, _, parent, width)
	local boards = {}
	local function Board(title, description, buttons)
		local board = ui.Board(parent, width, { title = title, description = description, buttons = buttons })
		table.insert(boards, board)
		return board
	end
	current.build(BUI.GetDB()[current.key], Board, current.refresh)
	return boards
end

BUI.BuffTrackingPage = { Class = ClassBoards, Previews = function() return previews end }

BUI.PageEngine.RegisterPage('classAlert', {
	title = 'Class alert',
	buttonText = 'Class alert',
	hidden = true,
	navParent = 'auras',
	OnBuild = function(pageFrame)
		ReadMedia()
		local alert, db = current, BUI.GetDB()[current.key]
		local function IsOn()
			return db[alert.flag] == true
		end
		local tools = { {
			icon = 'enable',
			tooltip = 'Turn it on or off',
			get = IsOn,
			set = function(value)
				db[alert.flag] = value
				alert.refresh()
			end,
		} }
		if alert.eye then table.insert(tools, alert.eye(db, alert.refresh, alert.key)) end

		local page = Layout.Page(pageFrame, PAGE_WIDTH)
		Layout.TablePage(page:GetTab(1), { window = Kit.Window() }, {
			title = alert.title,
			placeholder = 'Search ' .. alert.title .. '...',
			disabled = function() return not IsOn() end,
			back = { label = 'Weaker Auras', onClick = function() BUI.PageEngine.NavigateToID('auras') end },
			tools = tools,
			tabs = { { label = alert.title, build = DetailBoards } },
		})
		page:AutoRefresh()
	end,
})

BUI.Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'BuffTrackingPage', function()
	C_Timer.After(0.3, function()
		local page = BUI.PageEngine.pages.auras
		if page.frame then page.stale = true end
		if BUI.PageEngine.GetCurrentPage() == 'auras' then BUI.PageEngine.RefreshCurrentPage() end
	end)
end)
