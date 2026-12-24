local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout, Modals = BUILib.Layout, BUILib.Modals
local CDAnnouncer = BUI.CDAnnouncer
local Pixel = BUI.Pixel
local TimeFormat = BUI.TimeFormat

local PAGE_WIDTH = 960
local MENU_WIDTH = 150
local SEARCH_WIDTH = 260
local NAME_WIDTH = 300
local ROW_TOOLS = { inset = 18, gap = 12, room = 174 }
local OFFSET_X = { min = -1500, max = 1500, step = 1 }
local OFFSET_Y = { min = -1000, max = 1000, step = 1 }
local ICON_TIME_OFFSET = { min = -30, max = 30, step = 1 }

-- one round of the preview, the parts add up to 1
local LOOP = { seconds = 7, countdown = 0.55, low = 0.2, ready = 0.25 }
local NEXT_PART = { countdown = LOOP.countdown, low = LOOP.countdown + LOOP.low, ready = 0 }
local LOW_COLOR = { r = 1, g = 0.2, b = 0.2, a = 1 }
local TEXT_SPOTS = {
	right = { icon = 'LEFT', side = 'RIGHT', x = 6, y = 0 },
	top = { icon = 'BOTTOM', side = 'TOP', x = 0, y = 4 },
	bottom = { icon = 'TOP', side = 'BOTTOM', x = 0, y = -4 },
}

local GROWTH = {
	{ value = 'center', text = 'Grow from the middle' },
	{ value = 'down', text = 'Grow down' },
	{ value = 'up', text = 'Grow up' },
}
local READY_MODES = {
	{ value = 'flash', text = 'Flash and hide' },
	{ value = 'persist', text = 'Stay shown' },
}
local FLASH_SCOPES = {
	{ value = 'both', text = 'Icon and text' },
	{ value = 'icon', text = 'Icon only' },
	{ value = 'text', text = 'Text only' },
}
local TEXT_SIDES = {
	{ value = 'right', text = 'Right of the icon' },
	{ value = 'top', text = 'Above the icon' },
	{ value = 'bottom', text = 'Below the icon' },
}

local Kit = BUI.OptionsKit
local Repaint, RebuildPage, Option, Toggle = Kit.Repaint, Kit.RebuildPage, Kit.Option, Kit.Toggle
local fonts, sounds
local selectedID, selectedEntry
-- the one running on screen while you tune it
local liveID
local railItems = {}
local preview

local function Settings()
	return BUI.GetDB().cdAnnouncer
end

local function Pick(spellID)
	selectedID = spellID
	selectedEntry = spellID and CDAnnouncer.FindEntry(spellID)
end

local function Apply()
	CDAnnouncer.Refresh()
	preview:Update()
end

local function StopLive()
	if not liveID then return end
	liveID = nil
	CDAnnouncer.StopLivePreview()
end

local function KindName(entry)
	return (entry.kind == 'item' and 'Item ' or 'Spell ') .. entry.spellID
end

local function Describe(entry)
	local Find = entry.kind == 'item' and BUI.Lookup.GetItemInfo or BUI.Lookup.GetSpellInfo
	local icon, name = Find(entry.spellID)
	return icon or 134400, name or KindName(entry)
end

local function MaxCharges(entry)
	if entry.kind == 'item' then return end
	local charges = C_Spell.GetSpellCharges(entry.spellID)
	local most = charges and BUI.Tools.SafeNum(charges.maxCharges)
	if most and most > 1 then return most end
end

local function Timing(entry)
	local charges = MaxCharges(entry)
	local seconds = entry.duration
	if not seconds or seconds <= 0 then return charges and ('%d charges'):format(charges) or 'no cooldown duration yet' end
	if charges then return ('%d charges, %gs recharge'):format(charges, seconds) end
	return ('%gs cooldown'):format(seconds)
end

local function Subtitle(entry)
	local subtitle = KindName(entry) .. ', ' .. Timing(entry)
	local aliases = entry.aliases
	if not aliases or #aliases == 0 then return subtitle end
	return subtitle .. (', %d extra trigger IDs'):format(#aliases)
end

local function IconTimeSize(entry)
	return entry.iconTimeSize or math.max(8, math.floor(entry.iconSize * 0.45))
end

-- which part of the round this is, and the seconds it would say
local function PartAt(entry, position)
	local duration = entry.duration and entry.duration > 0 and entry.duration or 30
	local low = math.min(entry.lowThreshold, duration)
	if position < LOOP.countdown then return 'countdown', low + (duration - low) * (1 - position / LOOP.countdown) end
	if position < NEXT_PART.low then return 'low', low * (1 - (position - LOOP.countdown) / LOOP.low) end

	local tail = entry.readyMode == 'persist' and 2 or math.max(0.5, entry.glowDuration)
	return 'ready', tail * ((position - NEXT_PART.low) / LOOP.ready)
end

local function IsPartOn(entry, part)
	if part == 'ready' then return entry.readyPhase end
	return entry.cdPhase or part == 'low' and entry.lowPhase
end

local function SkipOffParts(entry, position)
	for _ = 1, 3 do
		local part = PartAt(entry, position)
		if IsPartOn(entry, part) then return position end
		position = NEXT_PART[part]
	end
	return position
end

local function PartColor(entry, part)
	if part == 'ready' then return entry.readyColor or Settings().readyColor end
	if part == 'low' and entry.lowPhase then return entry.lowColor or LOW_COLOR end
	return entry.color or Settings().cdColor
end

local function ShownPieces(entry, part)
	if part ~= 'ready' then return entry.showIcon, entry.showText end
	local isFlash = entry.readyMode ~= 'persist'
	local showIcon = entry.showIconReady and not (isFlash and entry.flashScope == 'text')
	local showText = entry.showTextReady and not (isFlash and entry.flashScope == 'icon')
	return showIcon, showText
end

local Preview = { position = 0 }

local function Pulse(region)
	local pulse = region:CreateAnimationGroup()
	pulse:SetLooping('BOUNCE')
	local fade = pulse:CreateAnimation('Alpha')
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.45)
	fade:SetDuration(0.35)
	fade:SetSmoothing('IN_OUT')
	return pulse
end

local function RunPulse(pulse, region, isOn)
	if isOn and not pulse:IsPlaying() then
		pulse:Play()
	elseif not isOn and pulse:IsPlaying() then
		pulse:Stop()
		region:SetAlpha(1)
	end
end

function Preview:Build(kit)
	local stage = CreateFrame('Frame', nil, self)
	stage:SetPoint('CENTER')
	stage:SetSize(10, 10)
	self.stage = stage
	self.icon = stage:CreateTexture(nil, 'ARTWORK')
	self.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	self.text = stage:CreateFontString(nil, 'OVERLAY')
	self.iconTime = stage:CreateFontString(nil, 'OVERLAY')
	self.note = kit.Text(self, '', 12, 'muted')
	self.note:SetPoint('CENTER')
	self.textPulse, self.stagePulse = Pulse(self.text), Pulse(stage)

	self:SetScript('OnUpdate', self.Advance)
	self:HookScript('OnShow', self.Update)
end

-- fonts and sizes only move when a setting does, no need to do these every frame
function Preview:Style(entry)
	local font = BUI.GetModuleFont(entry.font ~= BUI.C.GLOBAL_OPTION and entry or Settings())
	Pixel.ApplyFont(self.text, entry.fontSize, font, BUI.GetFontOutline())
	self.icon:SetSize(entry.iconSize, entry.iconSize)
	if not entry.timeInIcon then return end

	Pixel.ApplyFont(self.iconTime, IconTimeSize(entry), font, BUI.GetFontOutline())
	self.iconTime:ClearAllPoints()
	self.iconTime:SetPoint(entry.iconTimeAnchor, self.icon, entry.iconTimeAnchor, entry.iconTimeX, entry.iconTimeY)
end

function Preview:Arrange(entry, showIcon, showText)
	local icon, text, spot = self.icon, self.text, TEXT_SPOTS[entry.textAnchor]
	icon:SetShown(showIcon)
	text:SetShown(showText)
	icon:ClearAllPoints()
	text:ClearAllPoints()

	local width = showText and text:GetStringWidth() or 0
	local height = showText and text:GetStringHeight() or 0
	if showIcon then
		icon:SetPoint(spot.icon)
		text:SetPoint(spot.icon, icon, spot.side, spot.x, spot.y)
		local size = entry.iconSize
		if entry.textAnchor == 'right' then
			width, height = size + (showText and spot.x + width or 0), math.max(size, height)
		else
			width, height = math.max(width, size), size + (showText and height + math.abs(spot.y) or 0)
		end
	else
		text:SetPoint('CENTER')
	end
	self.stage:SetSize(math.max(width, 10), math.max(height, 10))
end

function Preview:ShowNote(text)
	self.stage:Hide()
	self.note:Show()
	self.note:SetText(text)
end

function Preview:Paint(entry)
	local part, seconds = PartAt(entry, self.position)
	local isReady = part == 'ready'
	if not IsPartOn(entry, part) then
		return self:ShowNote(isReady and 'The ready alert is off, nothing shows when it comes back up'
			or 'The countdown is off, nothing shows while it is on cooldown')
	end
	self.note:Hide()
	self.stage:Show()

	local icon, name = Describe(entry)
	local time = not isReady and TimeFormat.Format(seconds, 10) or nil
	local color = PartColor(entry, part)
	local showIcon, showText = ShownPieces(entry, part)
	self.icon:SetTexture(icon)
	self.text:SetText(CDAnnouncer.Fill(isReady and entry.readyDisplayFormat or entry.cdDisplayFormat, name, time))
	self.text:SetTextColor(color.r, color.g, color.b, color.a or 1)

	local showTime = time and entry.timeInIcon and showIcon
	self.iconTime:SetShown(showTime)
	if showTime then
		self.iconTime:SetText(time)
		self.iconTime:SetTextColor(color.r, color.g, color.b, color.a or 1)
	end

	self:Arrange(entry, showIcon, showText)
	RunPulse(self.textPulse, self.text, part == 'low' and entry.flashLow and entry.lowPhase)
	RunPulse(self.stagePulse, self.stage, isReady and entry.readyMode ~= 'persist')
end

function Preview:Update()
	if selectedEntry then
		self:Style(selectedEntry)
		self:Paint(selectedEntry)
	elseif #CDAnnouncer.GetSpells() > 0 then
		self:ShowNote('Pick a cooldown from the rail to see it here')
	else
		self:ShowNote('Nothing here yet, add a cooldown below')
	end
end

function Preview:Advance(elapsed)
	local entry = selectedEntry
	if not entry then return end

	self.position = SkipOffParts(entry, (self.position + elapsed / LOOP.seconds) % 1)
	self:Paint(entry)
	if liveID then
		local part, seconds = PartAt(entry, self.position)
		CDAnnouncer.DriveLivePreview(liveID, part, seconds)
	end
end

-- without a color of its own it follows the shared one
local function EntryColor(entry, label, key, Shared)
	return {
		kind = 'swatch',
		label = label,
		tooltip = label,
		opacity = true,
		get = function()
			local color = entry[key] or Shared()
			return color.r, color.g, color.b, color.a or 1
		end,
		set = function(red, green, blue, alpha) entry[key] = { r = red, g = green, b = blue, a = alpha } end,
	}
end

local function Font(db)
	return Option(db, 'Font', 'font', { entries = fonts, width = MENU_WIDTH })
end

local function Sound(entry, key)
	return {
		entries = sounds,
		width = MENU_WIDTH,
		get = function() return entry[key] or 'None' end,
		set = function(value)
			entry[key] = value ~= 'None' and value or nil
			BUI.PlaySoundByName(value)
		end,
	}
end

-- emptied out, it goes back to the stock words
local function Words(entry, label, key, stock)
	return {
		label = label,
		kind = 'input',
		placeholder = stock,
		get = function() return entry[key] end,
		set = function(text) entry[key] = text ~= '' and text or stock end,
	}
end

local function SpeechTools(entry, switchKey, key, stock, saysTime)
	local function Speak()
		local _, name = Describe(entry)
		local time = saysTime and tostring(math.max(1, math.floor(entry.lowThreshold))) or nil
		BUI.TTS.Speak(CDAnnouncer.Fill(entry[key], name, time))
	end
	return {
		{ icon = 'text', title = 'Phrase', options = { Words(entry, 'Phrase, [spell] and [time] fill in', key, stock) } },
		{ text = 'Test', onClick = Speak },
		Toggle(entry, nil, switchKey),
	}
end

local function ConfirmDelete(entry)
	local _, name = Describe(entry)
	Modals.Confirm({
		parent = Kit.Window().frame,
		title = 'Stop announcing ' .. name,
		message = 'Remove "' .. name .. '" and its announcement settings?',
		confirmText = 'Remove',
		cancelText = 'Cancel',
		onConfirm = function()
			StopLive()
			CDAnnouncer.RemoveSpell(entry.spellID)
			Pick(nil)
			RebuildPage()
		end,
	})
end

local function PromptDuplicate(entry)
	local _, name = Describe(entry)
	Modals.Input({
		parent = Kit.Window().frame,
		title = 'Duplicate ' .. name,
		message = 'Which spell or item should announce with the same settings? Name, ID or link.',
		confirmText = 'Duplicate',
		onConfirm = function(text)
			local id, isItem = BUI.Lookup.ParseSpellOrItemInput(text)
			local newID = id and CDAnnouncer.DuplicateSpell(entry.spellID, id, isItem)
			if not newID then return end
			Pick(newID)
			RebuildPage()
		end,
	})
end

local function ReadAliases(text, spellID)
	local aliases = {}
	for part in text:gmatch('[^,%s]+') do
		local id = tonumber(part)
		if id and id ~= spellID then table.insert(aliases, id) end
	end
	return #aliases > 0 and aliases or nil
end

local function CooldownOptions(entry)
	local id = entry.spellID
	local options = {
		{
			label = 'Cooldown in seconds',
			kind = 'input',
			placeholder = 'Seconds',
			get = function() return entry.duration and tostring(entry.duration) or '' end,
			set = function(text)
				local seconds = tonumber(text)
				if seconds and seconds > 0 then entry.duration = seconds end
			end,
		},
		{
			label = 'Read it from the tooltip',
			text = 'Auto',
			onClick = function()
				local seconds = CDAnnouncer.ResolveCooldownSeconds(id, entry.kind)
				if not seconds then return end
				entry.duration = seconds
				Apply()
				Repaint()
			end,
		},
	}
	if entry.kind == 'item' then return options end

	table.insert(options, {
		label = 'Extra trigger IDs',
		kind = 'input',
		placeholder = 'Comma separated',
		get = function() return table.concat(entry.aliases or {}, ', ') end,
		set = function(text) entry.aliases = ReadAliases(text, id) end,
	})
	return options
end

local function AddCountdownRows(board, entry)
	board:AddTools('Countdown', 'Remaining time while it is on cooldown', {
		{ icon = 'text', title = 'Countdown', options = {
			EntryColor(entry, 'Countdown color', 'color', function() return Settings().cdColor end),
			Words(entry, 'Text, [spell] and [time] fill in', 'cdDisplayFormat', '[spell] [time]'),
			Toggle(entry, 'Show text', 'showText'),
			Toggle(entry, 'Show spell icon', 'showIcon'),
		} },
		{ title = 'Cooldown', options = CooldownOptions(entry) },
		Toggle(entry, nil, 'cdPhase'),
	}, Apply)
	board:AddTools('Countdown inside icon', 'Remaining seconds drawn on the spell icon', {
		{ icon = 'text', title = 'Countdown inside icon', options = {
			{
				label = 'Text size',
				min = 6,
				max = 40,
				step = 1,
				get = function() return IconTimeSize(entry) end,
				set = function(value) entry.iconTimeSize = value end,
			},
			Option(entry, 'Placement', 'iconTimeAnchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS_SHORT }),
		} },
		Kit.Position({
			Kit.Pixels(Option(entry, 'Horizontal', 'iconTimeX', ICON_TIME_OFFSET)),
			Kit.Pixels(Option(entry, 'Vertical', 'iconTimeY', ICON_TIME_OFFSET)),
		}),
		Toggle(entry, nil, 'timeInIcon'),
	}, Apply)
	board:AddTools('Final seconds', 'Recolor the countdown when it is almost ready', {
		EntryColor(entry, 'Final seconds color', 'lowColor', function() return LOW_COLOR end),
		Sound(entry, 'soundLow'),
		{ title = 'Final seconds', options = {
			Option(entry, 'Starts at seconds left', 'lowThreshold', { min = 1, max = 30, step = 1 }),
			Toggle(entry, 'Flash the text', 'flashLow'),
		} },
		Toggle(entry, nil, 'lowPhase'),
	}, Apply)
	board:AddTools('Speak the countdown', 'Read the final seconds aloud',
		SpeechTools(entry, 'countdownLow', 'countdownText', '[spell] in [time]', true), Apply)
end

local function AddReadyRows(board, entry)
	board:AddTools('Ready', 'The moment it is back up', {
		Kit.Menu(entry, 'readyMode', READY_MODES),
		Sound(entry, 'soundReady'),
		{ icon = 'text', title = 'Ready', options = {
			EntryColor(entry, 'Ready color', 'readyColor', function() return Settings().readyColor end),
			Words(entry, 'Text, [spell] fills in', 'readyDisplayFormat', '[spell] Ready'),
			Toggle(entry, 'Show text', 'showTextReady'),
			Toggle(entry, 'Show spell icon', 'showIconReady'),
		} },
		{ title = 'Ready', options = {
			Option(entry, 'Flash', 'flashScope', { entries = FLASH_SCOPES }),
			Option(entry, 'Flash for seconds', 'glowDuration', { min = 0.25, max = 5, step = 0.25 }),
		} },
		Toggle(entry, nil, 'readyPhase'),
	}, Apply)
	board:AddTools('Speak when ready', 'Say a phrase when it comes off cooldown', SpeechTools(entry, 'tts', 'ttsText', '[spell] ready'), Apply)
end

local function AddLookRows(board, entry)
	board:AddTools('Text and icon', 'Font, sizes and where the text sits', {
		{ icon = 'text', title = 'Text', options = {
			Font(entry),
			Option(entry, 'Font size', 'fontSize', { min = 8, max = 48, step = 1 }),
		} },
		{ title = 'Text and icon', options = {
			Option(entry, 'Icon size', 'iconSize', { min = 12, max = 64, step = 1 }),
			Option(entry, 'Text sits', 'textAnchor', { entries = TEXT_SIDES }),
		} },
	}, Apply)
	board:AddTools('Own position', 'Somewhere other than the shared anchor', {
		Kit.Position({
			Option(entry, 'Anchor', 'posAnchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
			Kit.Pixels(Option(entry, 'Horizontal', 'posX', OFFSET_X)),
			Kit.Pixels(Option(entry, 'Vertical', 'posY', OFFSET_Y)),
		}),
		Toggle(entry, nil, 'useCustomPos'),
	}, Apply)
end

local function EnabledSwitch(entry)
	return {
		get = function() return entry.enabled ~= false end,
		set = function(value) CDAnnouncer.SetSpellEnabled(entry.spellID, value) end,
	}
end

local function SpellBoard(ui, parent, width, entry)
	local id = entry.spellID
	local _, name = Describe(entry)
	local board = ui.Board(parent, width, {
		title = name,
		description = Subtitle(entry) .. '. The preview above cycles through the countdown, the final seconds and the ready alert.',
		buttons = {
			{ text = 'Duplicate', icon = 'copy', onClick = function() PromptDuplicate(entry) end },
			{ text = 'Remove', style = 'danger', onClick = function() ConfirmDelete(entry) end },
		},
	})
	board:AddTools('Announce', 'Turn this announcement on, or run it on screen while you tune it', {
		Kit.Eye('Run the preview on screen', function() return liveID == id end, function(value)
			StopLive()
			if value then liveID = id end
		end),
		EnabledSwitch(entry),
	}, Apply)
	AddCountdownRows(board, entry)
	AddReadyRows(board, entry)
	AddLookRows(board, entry)
	return board
end

local function AnnouncerBoard(ui, parent, width)
	local db = Settings()
	local board = ui.Board(parent, width, {
		title = 'Announcer',
		description = 'Shared by every announced cooldown. Unlock the anchor with the eye in the header to drag it, right-click it to lock it again.',
	})
	board:AddSwitch('Hide unusable spells', function() return db.hideUnusable == true end, function(value)
		db.hideUnusable = value
		Apply()
	end, 'Skip cooldowns you cannot use right now')
	board:AddTools('Announcements', 'Default colors, font, stacking and the shared position', {
		{ icon = 'text', title = 'Announcements', options = {
			Font(db),
			Kit.TableColor(db, 'Countdown color', 'cdColor', true),
			Kit.TableColor(db, 'Ready color', 'readyColor', true),
		} },
		Kit.Menu(db, 'growth', GROWTH),
		BUI.PositionTool(db, { noAnchor = true }),
	}, Apply)
	return board
end

-- lined up with the rows you can drag
local function PlainRow(ui, board, search, title, sub)
	local row = Layout.TableSection.AddRow(board, search)
	ui.RowTitle(row, title, sub, Layout.DRAG_TITLE_X, NAME_WIDTH)
	return row
end

local function AddSearchRow(ui, board)
	local row = PlainRow(ui, board, 'add a cooldown', 'Add a cooldown', 'Name, ID or link')
	local search = BUI.SpellSearch(ui, row, SEARCH_WIDTH, { onPick = function(hit)
		if not CDAnnouncer.AddSpell(hit.id, hit.isItem) then return end
		Pick(hit.id)
		RebuildPage()
	end })
	search:SetPoint('RIGHT', -ui.ROW_INSET, 0)
end

local function AddCooldownRow(ui, board, entry, page)
	local id = entry.spellID
	local icon, name = Describe(entry)
	local row = board:AddDragRow(name, ROW_TOOLS.room, Subtitle(entry), icon)
	local switch = EnabledSwitch(entry)
	local controls = {
		ui.IconButton(row, 'x', 'Stop announcing ' .. name, function() ConfirmDelete(entry) end, 'danger', Layout.ERASE_SIZE),
		ui.Switch(row, switch.get, function(value)
			switch.set(value)
			preview:Update()
		end),
		ui.IconButton(row, 'eye', 'Preview it on screen', function() CDAnnouncer.PreviewSpell(id, 8) end),
		ui.IconButton(row, 'cog', 'Tune the announcement', function() page:Select('spell' .. id) end),
	}

	local x = ROW_TOOLS.inset
	for _, control in ipairs(controls) do
		control:SetPoint('RIGHT', -x, 0)
		x = x + control:GetWidth() + ROW_TOOLS.gap
	end
end

local function CooldownsBoard(ui, parent, width, page)
	local entries = CopyTable(CDAnnouncer.GetSpells(), true)
	local board = ui.Board(parent, width, {
		title = 'Cooldowns',
		description = 'Announced in this order, top to bottom. Drag a row to reorder it, pick one from the rail to tune it. '
			.. 'Type a name, paste an ID or a link, then press Enter.',
		columns = { { 'Spell or item', Layout.DRAG_TITLE_X } },
	})
	AddSearchRow(ui, board)

	board:DragList(function(index, delta, count)
		Layout.ShiftBlock(entries, index, delta, count)
		page:Resize()
	end, function()
		local ids = {}
		for position, entry in ipairs(entries) do ids[position] = entry.spellID end
		CDAnnouncer.ReorderSpells(ids)
		RebuildPage()
	end)
	for _, entry in ipairs(entries) do AddCooldownRow(ui, board, entry, page) end
	if #entries == 0 then
		PlainRow(ui, board, 'nothing announced yet', 'Nothing announced yet', 'Search above to add a spell or an item')
	end
	return board
end

local function Pane(ui, _, parent, width, item, page)
	if not item.spellID then return { AnnouncerBoard(ui, parent, width), CooldownsBoard(ui, parent, width, page) } end

	local entry = CDAnnouncer.FindEntry(item.spellID)
	CDAnnouncer.ApplyEntryDefaults(entry)
	return { SpellBoard(ui, parent, width, entry) }
end

local function RailGroups()
	local cooldowns = {}
	for index, entry in ipairs(CDAnnouncer.GetSpells()) do
		local icon, name = Describe(entry)
		cooldowns[index] = { id = 'spell' .. entry.spellID, label = name, texture = icon, spellID = entry.spellID }
	end
	if #cooldowns == 0 then cooldowns[1] = { id = 'none', label = 'Nothing announced yet', icon = 'sound', disabled = true } end

	local shared = { id = 'announcer', label = 'Announcer', icon = 'cog' }
	railItems = { announcer = shared }
	for _, item in ipairs(cooldowns) do railItems[item.id] = item end
	return {
		{ title = 'Settings', items = { shared } },
		{ title = 'Cooldowns', items = cooldowns },
	}
end

local function HeaderSwitch(icon, tooltip, key)
	return {
		icon = icon,
		tooltip = tooltip,
		get = function() return Settings()[key] == true end,
		set = function(value)
			Settings()[key] = value
			Apply()
		end,
	}
end

BUI.PageEngine.RegisterPage('cdAnnouncer', {
	title = 'CD Announcer',
	buttonText = 'CD Announcer',
	icon = 'clock',
	hidden = true,
	navParent = 'auras',
	OnBuild = function(pageFrame)
		fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		sounds = BUI.BuildSoundDropdownItems()
		-- another profile has another list
		Pick(selectedID)
		local page = Layout.Page(pageFrame, PAGE_WIDTH)
		local rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'CD Announcer',
			placeholder = 'Search announcer settings...',
			tabs = { 'announcer' },
			disabled = function() return Settings().enabled ~= true end,
			back = { label = 'Weaker Auras', onClick = function() BUI.PageEngine.NavigateToID('auras') end },
			tools = {
				HeaderSwitch('enable', 'Turn the announcer on or off', 'enabled'),
				HeaderSwitch('eye', 'Unlock to drag it', 'showAnchor'),
			},
			preview = { height = 110, build = function(band, kit)
				preview = Mixin(band, Preview)
				preview:Build(kit)
			end },
			rail = { groups = RailGroups(), selected = selectedEntry and 'spell' .. selectedID or 'announcer' },
			build = Pane,
		})

		local Select = rail.Select
		function rail:Select(id)
			StopLive()
			Pick(railItems[id].spellID)
			Select(self, id)
			Repaint()
			preview:Update()
		end
		pageFrame._page = rail.adapter
		preview:Update()
		BUI.OnModuleChange('cdAnnouncer', Repaint)
		page:AutoRefresh()
	end,
	OnHide = StopLive,
})
