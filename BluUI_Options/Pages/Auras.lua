local BUI = BluUI
local Layout = BUI.BUILibClient.Layout
local Kit = BUI.OptionsKit
local Repaint, Option, Toggle, Color, TableColor = Kit.Repaint, Kit.Option, Kit.Toggle, Kit.Color, Kit.TableColor

local TITLE = '|cffFF0000Weaker|r Auras'
local PAGE_WIDTH = 960
local MENU_WIDTH = 150
local TEXT_OFFSET = { min = -60, max = 60, step = 1 }
local SCREEN_OFFSET = { min = -500, max = 500, step = 1 }

local STYLES = {
	{ value = 'cross', text = 'Cross' },
	{ value = 'dot', text = 'Dot' },
}
local LOW_HP_FIELDS = {
	posX = 'lowHpPosX', posY = 'lowHpPosY',
	anchorFrame = 'lowHpAnchorFrame', anchorPoint = 'lowHpAnchorPoint',
	anchorOffsetX = 'lowHpAnchorOffsetX', anchorOffsetY = 'lowHpAnchorOffsetY',
	centerHorizontally = 'lowHpCenterHorizontally',
}

local fonts, sounds
local specs
local previews = {}

local function Font(db, key)
	return Option(db, 'Font', key or 'font', { entries = fonts, width = MENU_WIDTH })
end

local function TextTool(options)
	return { icon = 'text', title = 'Text', slot = 'text', options = options }
end

local function Cog(title, options)
	return { title = title, slot = 'settings', options = options }
end

local function PageCog(label, id)
	return { icon = 'cog', tooltip = 'Open the ' .. label .. ' page', slot = 'settings', onClick = function() BUI.PageEngine.NavigateToID(id) end }
end

local function SoundOption(db)
	return {
		label = 'Sound', entries = sounds,
		get = function() return db.sound end,
		set = function(value)
			db.sound = value
			BUI.PlaySoundByName(value)
		end,
	}
end

local function Pin(db, options)
	local tool = BUI.PositionTool(db, options)
	tool.slot = 'position'
	return tool
end

local function Eye(tooltip, get, set)
	return { icon = 'eye', tooltip = tooltip, get = get, set = set }
end

local function LockEye(db, module, key)
	key = key or 'locked'
	return Eye('Preview, drag to move', function() return not db[key] end, function(value) module.SetLocked(not value) end)
end

local function AnchorEye(db, module, tooltip)
	return Eye(tooltip, function() return db.showAnchor == true end, function(value)
		db.showAnchor = value
		module.Refresh()
	end)
end

local function ArrayColor(db, label, key)
	return {
		kind = 'swatch', label = label, tooltip = label, opacity = false,
		get = function()
			local color = db[key]
			return color[1], color[2], color[3], 1
		end,
		set = function(red, green, blue) db[key] = { red, green, blue } end,
	}
end

local function ChannelColor(db, label, alphaKey)
	return {
		kind = 'swatch', label = label, tooltip = label, opacity = alphaKey ~= nil,
		get = function() return db.colorR, db.colorG, db.colorB, alphaKey and db[alphaKey] or 1 end,
		set = function(red, green, blue, alpha)
			db.colorR, db.colorG, db.colorB = red, green, blue
			if alphaKey then db[alphaKey] = alpha end
		end,
	}
end

local function CombatTimerRow()
	local db = BUI.GetDB().combatTimer
	return {
		id = 'combatTimer', name = 'Combat Timer', sub = 'How long you have been in combat',
		module = BUI.CombatTimer, switch = Toggle(db, nil, 'enabled'), eye = LockEye(db, BUI.CombatTimer),
		tools = {
			TextTool({
				Font(db),
				ChannelColor(db, 'Text color'),
				Option(db, 'Font size', 'fontSize', { min = 10, max = 40, step = 1 }),
			}),
			Cog('Combat timer', { Option(db, 'Milliseconds', 'showMilliseconds') }),
			Pin(db, { selfTag = 'BUI_CombatTimer' }),
		},
	}
end

local function CombatResRow()
	local db = BUI.GetDB().combatRes
	return {
		id = 'combatRes', name = 'Combat Rez', sub = 'Charges and recharge time in raids and keys',
		module = BUI.CombatRes, switch = Toggle(db, nil, 'enabled'), eye = LockEye(db, BUI.CombatRes),
		tools = {
			TextTool({
				Font(db),
				TableColor(db, 'Text color', 'textColor'),
				TableColor(db, 'No charges color', 'emptyColor'),
				Option(db, 'Show timer', 'showTimer'),
				Option(db, 'Timer size', 'timerSize', { min = 8, max = 40, step = 1 }),
				Option(db, 'Timer position', 'timerPosition', { entries = BUI.C.TEXT_PLACEMENT_OPTIONS, width = MENU_WIDTH }),
				Kit.Pixels(Option(db, 'Timer horizontal', 'timerOffsetX', TEXT_OFFSET)),
				Kit.Pixels(Option(db, 'Timer vertical', 'timerOffsetY', TEXT_OFFSET)),
				Option(db, 'Show charges', 'showCharges', { separator = true }),
				Option(db, 'Charges size', 'chargesSize', { min = 8, max = 40, step = 1 }),
				Option(db, 'Charges position', 'chargesPosition', { entries = BUI.C.TEXT_PLACEMENT_OPTIONS, width = MENU_WIDTH }),
				Kit.Pixels(Option(db, 'Charges horizontal', 'chargesOffsetX', TEXT_OFFSET)),
				Kit.Pixels(Option(db, 'Charges vertical', 'chargesOffsetY', TEXT_OFFSET)),
			}),
			Cog('Icon', {
				Option(db, 'Show icon', 'showIcon'),
				TableColor(db, 'Border color', 'borderColor'),
				Option(db, 'Icon size', 'size', { min = 24, max = 96, step = 1 }),
				Option(db, 'Recharge swipe', 'showSwipe'),
			}),
			Pin(db, { selfTag = 'BUI_CombatRes' }),
		},
	}
end

local function CombatMessagesRow()
	local db = BUI.GetDB().combatMessage
	return {
		id = 'combatMessage', name = 'Combat Messages', sub = 'Text when combat starts and ends',
		module = BUI.CombatMessage, switch = Toggle(db, nil, 'enabled'), eye = LockEye(db, BUI.CombatMessage),
		tools = {
			TextTool({
				Font(db),
				Color(db, 'Enter combat', 'enterColor'),
				Color(db, 'Leave combat', 'leaveColor'),
				Option(db, 'Font size', 'fontSize', { min = 10, max = 40, step = 1 }),
			}),
			Cog('Messages', { Option(db, 'Fade time', 'fadeTime', { min = 0.2, max = 3, step = 0.1 }) }),
			Pin(db, { selfTag = 'BUI_CombatMessage' }),
		},
	}
end

local function SecondaryStatsRow()
	local db = BUI.GetDB().secondaryStats
	return {
		id = 'secondaryStats', name = 'Secondary Stats', sub = 'Your stats on screen',
		module = BUI.Auras.SecondaryStats, switch = Toggle(db, nil, 'enabled'), eye = LockEye(db, BUI.Auras.SecondaryStats),
		tools = {
			PageCog('Secondary Stats', 'secondaryStats'),
			Pin(db, { selfTag = 'BUI_SecondaryStats' }),
		},
	}
end

local function KeystoneReminderRow()
	local db = BUI.GetDB().keystoneReminder
	return {
		id = 'keystoneReminder', name = 'Keystone Reminder', sub = 'Dungeon and teleport when a key group forms',
		module = BUI.Auras.KeystoneReminder, switch = Toggle(db, nil, 'enabled'), eye = LockEye(db, BUI.Auras.KeystoneReminder),
		tools = { Pin(db, { selfTag = 'BUI_KeystoneReminder' }) },
	}
end

local function KeyRerollRow()
	local db = BUI.GetDB().keyReroll
	return {
		id = 'keyReroll', name = 'Key Re-roll', sub = 'Your new key when a key ends',
		module = BUI.Auras.KeyReroll, switch = Toggle(db, nil, 'enabled'), eye = AnchorEye(db, BUI.Auras.KeyReroll, 'Unlock, drag to move'),
		tools = {
			TextTool({
				Font(db),
				TableColor(db, 'Text color', 'textColor', true),
				Option(db, 'Text', 'customText', { kind = 'input', placeholder = 'Text above the key' }),
				Option(db, 'Font size', 'textSize', { min = 10, max = 48, step = 1 }),
			}),
			{ icon = 'sound', title = 'Key re-roll', slot = 'settings', options = {
				SoundOption(db),
				Option(db, 'Show for (seconds)', 'duration', { min = 5, max = 60, step = 1, separator = true }),
			} },
			Pin(db, { selfTag = 'BUI_KeyReroll' }),
		},
	}
end

local function TalentReminderRow()
	local db = BUI.GetDB().talentReminder
	return {
		id = 'talentReminder', name = 'Talent Reminder', sub = 'Your spec and loadout on ready check',
		module = BUI.Auras.TalentReminder, switch = Toggle(db, nil, 'enabled'), eye = LockEye(db, BUI.Auras.TalentReminder),
		tools = {
			TextTool({
				Font(db),
				TableColor(db, 'Text color', 'textColor', true),
				Option(db, 'Font size', 'fontSize', { min = 10, max = 60, step = 1 }),
			}),
			Cog('Talent reminder', {
				Option(db, 'On ready check', 'onReadyCheck'),
				Option(db, 'On pull countdown', 'onCountdown'),
				Option(db, 'On entering a dungeon or raid', 'onInstance'),
				Option(db, 'In raids', 'inRaids', { separator = true }),
				Option(db, 'In dungeons', 'inDungeons'),
				Option(db, 'Everywhere else', 'elsewhere'),
				Option(db, 'Show for (seconds)', 'duration', { min = 2, max = 15, step = 1, separator = true }),
			}),
			Pin(db, { selfTag = 'BUI_TalentReminder' }),
		},
	}
end

local function PrivateWarningRow()
	local db = BUI.GetDB().privateWarning
	return {
		id = 'privateWarning', name = 'Private raid warning', sub = "Moves Blizzard's private boss warnings",
		module = BUI.Auras.PrivateWarning, switch = Toggle(db, nil, 'enabled'), eye = LockEye(db, BUI.Auras.PrivateWarning),
		tools = {
			TextTool({ Option(db, 'Scale', 'scale', { min = 50, max = 200, step = 5 }) }),
			Pin(db),
		},
	}
end

local function LowHpRow()
	local db = BUI.GetDB().auras
	return {
		id = 'lowHp', name = 'Low HP Warning', sub = 'Text when your health is low',
		module = BUI.Auras.LowHealth, switch = Toggle(db, nil, 'lowHpWarning'), eye = LockEye(db, BUI.Auras.LowHealth, 'lowHpLocked'),
		tools = {
			TextTool({
				Font(db, 'lowHpFont'),
				TableColor(db, 'Text color', 'lowHpColor', true),
				Option(db, 'Warning text', 'lowHpText', { kind = 'input', placeholder = 'Warning text' }),
				Option(db, 'Font size', 'lowHpFontSize', { min = 10, max = 60, step = 1 }),
			}),
			Cog('Low HP warning', { Option(db, 'Threshold %', 'lowHpThreshold', { min = 5, max = 95, step = 5 }) }),
			Pin(db, { selfTag = 'BUI_LowHpWarning', fields = LOW_HP_FIELDS }),
		},
	}
end

local function DurabilityWarningRow()
	local db = BUI.GetDB().durabilityWarning
	local DurabilityWarning = BUI.Auras.DurabilityWarning
	local cog = Cog('Durability warning', { Option(db, 'Threshold %', 'threshold', { min = 5, max = 95, step = 5 }) })
	cog.onShow = function() DurabilityWarning.SetPreview(true) end
	cog.onHide = function() DurabilityWarning.SetPreview(false) end
	return {
		id = 'durabilityWarning', name = 'Durability Warning', sub = 'Text when your gear needs repair',
		module = DurabilityWarning, switch = Toggle(db, nil, 'enabled'), eye = LockEye(db, DurabilityWarning),
		tools = {
			TextTool({
				Font(db),
				TableColor(db, 'Text color', 'textColor', true),
				Option(db, 'Warning text', 'text', { kind = 'input', placeholder = 'Warning text' }),
				Option(db, 'Font size', 'fontSize', { min = 10, max = 60, step = 1 }),
				Option(db, 'Show percent', 'showPercent'),
			}),
			cog,
			Pin(db, { selfTag = 'BUI_DurabilityWarning' }),
		},
	}
end

local function PetWarningsRow()
	local db = BUI.GetDB().auras
	return {
		id = 'petWarnings', name = 'Pet Warnings', sub = 'Dead, missing, idle or hurt pet',
		module = BUI.Auras.PetWarnings, switch = Toggle(db, nil, 'petWarningsEnabled'), eye = LockEye(db, BUI.Auras.PetWarnings),
		tools = {
			TextTool({
				Font(db),
				TableColor(db, 'Warning color', 'warningColor', true),
				Option(db, 'Font size', 'fontSize', { min = 14, max = 48, step = 1 }),
			}),
			Cog('Pet warnings', {
				Toggle(db.petAttackWarning, 'Pet not attacking', 'enabled'),
				Toggle(db.petDeadWarning, 'Pet dead or missing', 'enabled'),
				Toggle(db.grimoireSacrificeWarning, 'Grimoire of Sacrifice', 'enabled'),
				Toggle(db.playDeadWarning, 'Playing dead', 'enabled'),
				Toggle(db.petHealthWarning, 'Pet low health', 'enabled'),
				Option(db.petHealthWarning, 'Low health %', 'threshold', { min = 10, max = 80, step = 5 }),
			}),
			Pin(db, { selfTag = 'BUI_PetWarning' }),
		},
	}
end

local function GatewayRow()
	local db = BUI.GetDB().gatewayAlert
	return {
		id = 'gatewayAlert', name = 'Gateway Alert', sub = 'Text when a Demonic Gateway is in reach',
		module = BUI.Auras.GatewayAlert, switch = Toggle(db, nil, 'enabled'), eye = AnchorEye(db, BUI.Auras.GatewayAlert, 'Unlock, drag to move'),
		tools = {
			TextTool({
				Font(db),
				TableColor(db, 'Text color', 'textColor', true),
				Option(db, 'Text', 'customText', { kind = 'input', placeholder = 'Alert text' }),
				Option(db, 'Font size', 'textSize', { min = 10, max = 48, step = 1 }),
			}),
			{ icon = 'sound', title = 'Gateway alert', slot = 'settings', options = { SoundOption(db) } },
			Pin(db, { selfTag = 'BUI_GatewayAlert' }),
		},
	}
end

local function BloodlustRow()
	local db = BUI.GetDB().bloodlust
	local Bloodlust = BUI.Bloodlust
	return {
		id = 'bloodlust', name = 'Bloodlust', sub = 'Lust timers and alerts',
		module = Bloodlust, switch = Toggle(db, nil, 'enabled'),
		eye = Eye('Preview the alerts', Bloodlust.IsPreviewing, function(value)
			if value then Bloodlust.StartPreview() else Bloodlust.StopPreview() end
		end),
		tools = {
			Kit.Menu(db, 'style', BUI.C.TEXT_OR_ICON_OPTIONS),
			TextTool({
				Font(db),
				Option(db, 'Font size', 'fontSize', { min = 8, max = 48, step = 1 }),
			}),
			PageCog('Bloodlust', 'bloodlust'),
			Pin(db),
		},
	}
end

local function CDAnnouncerRow()
	local db = BUI.GetDB().cdAnnouncer
	return {
		id = 'cdAnnouncer', name = 'Cooldown Announcer', sub = 'Countdowns for cooldowns you pick',
		module = BUI.CDAnnouncer, switch = Toggle(db, nil, 'enabled'),
		eye = AnchorEye(db, BUI.CDAnnouncer, 'Unlock the anchor to drag it, right-click it to lock'),
		tools = {
			PageCog('Cooldown Announcer', 'cdAnnouncer'),
			Pin(db, { noAnchor = true }),
		},
	}
end

local function CooldownFlashRow()
	local db = BUI.GetDB().cooldownFlash
	return {
		id = 'cooldownFlash', name = 'Cooldown Flash', sub = 'Flashes spells as they come off cooldown',
		module = BUI.CooldownFlash, switch = Toggle(db, nil, 'enabled'),
		eye = AnchorEye(db, BUI.CooldownFlash, 'Unlock to drag the icons, right-click them to lock'),
		tools = {
			PageCog('Cooldown Flash', 'cooldownFlash'),
			Pin(db, { selfTag = 'BUI_CooldownFlash' }),
		},
	}
end

local function LoadSpecs()
	specs = {}
	for classID = 1, GetNumClasses() do
		local className, classFile = GetClassInfo(classID)
		local colorText = RAID_CLASS_COLORS[classFile].colorStr
		for specIndex = 1, C_SpecializationInfo.GetNumSpecializationsForClassID(classID) do
			local specID, specName = GetSpecializationInfoForClassID(classID, specIndex)
			local text = ('|c%s%s|r  |cff888888%s|r'):format(colorText, specName, className)
			table.insert(specs, { id = specID, className = className, text = text })
		end
	end
	table.sort(specs, function(left, right)
		if left.className ~= right.className then return left.className < right.className end
		return left.text < right.text
	end)
end

-- nothing saved means every spec has it
local function IsPicked(db, spec)
	return not db.specs or db.specs[spec.id] == true
end

local function SpecCountText(db)
	local count = 0
	for _, spec in ipairs(specs) do
		if IsPicked(db, spec) then count = count + 1 end
	end
	if count == #specs then return 'All specs' end
	return count == 0 and 'No specs' or count .. ' specs'
end

local function PickSpecs(db, Wants)
	local picked = {}
	for _, spec in ipairs(specs) do
		if Wants(spec) then picked[spec.id] = true end
	end
	db.specs = picked
	BUI.Crosshair.Refresh()
	Repaint()
end

local function SpecMenu(db)
	local melee = BUI.Crosshair.MELEE_SPEC_IDS
	local items = {
		{ text = 'Select all', callback = function() PickSpecs(db, function() return true end) end },
		{ text = 'Deselect all', callback = function() PickSpecs(db, function() return false end) end },
		{ text = 'Melee only', callback = function() PickSpecs(db, function(spec) return melee[spec.id] end) end },
		{ separator = true },
	}
	for _, spec in ipairs(specs) do
		local item = { text = spec.text, checked = IsPicked(db, spec) }
		-- true keeps the menu open
		function item.callback()
			item.checked = not IsPicked(db, spec)
			PickSpecs(db, function(other)
				if other == spec then return item.checked end
				return IsPicked(db, other)
			end)
			return true
		end
		table.insert(items, item)
	end
	return items
end

local function SpecsTool(ui, db)
	if not specs then LoadSpecs() end
	return {
		kind = 'custom',
		build = function(parent)
			local dropdown = ui.Dropdown(parent, MENU_WIDTH, function() return SpecMenu(db) end)
			ui.Bind(dropdown, function() dropdown.label:SetText(SpecCountText(db)) end)
			return dropdown
		end,
	}
end

local function CrosshairRow(ui)
	local db = BUI.GetDB().crosshair
	local Crosshair = BUI.Crosshair
	return {
		id = 'crosshair', name = 'Crosshair', sub = 'A reticle at the center of your screen',
		module = Crosshair, switch = Toggle(db, nil, 'enabled'), eye = Eye('Preview', Crosshair.IsPreviewing, Crosshair.SetPreview),
		tools = {
			ChannelColor(db, 'Crosshair color', 'alpha'),
			Kit.Menu(db, 'style', STYLES),
			SpecsTool(ui, db),
			Cog('Crosshair', {
				Option(db, 'Size', 'size', { min = 5, max = 100, step = 1 }),
				Option(db, 'Thickness', 'thickness', { min = 1, max = 10, step = 1 }),
				Option(db, 'Center gap', 'gap', { min = 0, max = 30, step = 1 }),
				Option(db, 'Hide out of combat', 'hideOutOfCombat'),
				Option(db, 'Hide in town', 'hideInTown'),
				Option(db, 'Range indicator, ' .. Crosshair.RangeLabel(), 'rangeIndicator'),
				ArrayColor(db, 'In range color', 'inRangeColor'),
				ArrayColor(db, 'Out of range color', 'outOfRangeColor'),
			}),
			Kit.Position({
				Kit.Pixels(Option(db, 'Horizontal', 'offsetX', SCREEN_OFFSET)),
				Kit.Pixels(Option(db, 'Vertical', 'offsetY', SCREEN_OFFSET)),
			}, 'position'),
		},
	}
end

local ROWS = {
	CombatTimerRow, CombatResRow, CombatMessagesRow, SecondaryStatsRow, KeystoneReminderRow, KeyRerollRow, TalentReminderRow, PrivateWarningRow,
	LowHpRow, DurabilityWarningRow, PetWarningsRow, GatewayRow, BloodlustRow, CDAnnouncerRow, CooldownFlashRow, CrosshairRow,
}

local function General(ui, _, parent, width, page)
	local items = {}
	previews = {}
	for index, Row in ipairs(ROWS) do
		local item = Row(ui)
		item.after = item.module.Refresh
		table.insert(item.tools, item.eye)
		BUI.OnModuleChange(item.id, Repaint)
		items[index] = item
		previews[index] = { on = item.switch.get, eye = item.eye, after = item.after }
	end
	return { ui.GroupBoard(parent, width, {
		title = 'General',
		description = 'Drop one row on another to make a group. The eye shows an alert so you can move it.',
		layout = BUI.GetDB().auraGroups,
		items = items,
		noun = { 'aura', 'auras' },
		resize = function() page:Resize() end,
		rebuild = BUI.PageEngine.RefreshCurrentPage,
	}) }
end

local function AllPreviews()
	local all = CopyTable(previews, true)
	tAppendAll(all, BUI.BuffTrackingPage.Previews())
	return all
end

local function IsAnyShown()
	return ContainsIf(AllPreviews(), function(preview) return preview.eye.get() end)
end

-- one that's off stays off
local function ShowAll(value)
	for _, preview in ipairs(AllPreviews()) do
		local isShown = preview.eye.get()
		if (value and not isShown and preview.on()) or (not value and isShown) then
			preview.eye.set(value)
			preview.after()
		end
	end
end

local function PageTools(isOn)
	return {
		{
			icon = 'enable', tooltip = 'Turn the auras module on or off, needs a reload',
			get = function() return BUI.IsModuleEnabled('auras') end,
			set = function(value) BUI.ModulesPage.ConfirmReload('auras', value, Repaint) end,
		},
		Eye('Preview every aura that is on, so you can move them', function() return isOn and IsAnyShown() end, function(value)
			if not isOn then return end
			ShowAll(value)
			Repaint()
		end),
	}
end

local function OnBuild(pageFrame)
	fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	sounds = BUI.BuildSoundDropdownItems()
	local isOn = BUI.IsModuleEnabled('auras')
	local page = Layout.Page(pageFrame, PAGE_WIDTH)
	pageFrame._page = Layout.TablePage(page:GetTab(1), { window = Kit.Window() }, {
		title = TITLE,
		placeholder = 'Search auras...',
		disabled = function() return not isOn end,
		tools = PageTools(isOn),
		tabs = {
			{ label = 'General', build = General },
			{ label = 'GCD History', build = BUI.StreamerToolsPage.GCDHistory },
			{ label = 'Class', build = BUI.BuffTrackingPage.Class },
		},
	})
	page:AutoRefresh()
end

local function OnHide()
	BUI.Auras.LockAll()
	BUI.Crosshair.SetPreview(false)
	if BUI.Bloodlust.IsPreviewing() then BUI.Bloodlust.StopPreview() end
	if not BUI.GetDB().gcdHistory.locked then BUI.GCDHistory.SetLocked(true) end
	local KillCommand = BUI.BuffTracking.KillCommandOverlay
	if KillCommand.IsPreviewing() then KillCommand.StopPreview() end
end

BUI.PageEngine.RegisterPage('auras', {
	title = TITLE,
	buttonText = TITLE,
	icon = 'glow',
	OnBuild = OnBuild,
	OnHide = OnHide,
})
