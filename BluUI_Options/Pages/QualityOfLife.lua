local BUI = BluUI
local BUILib = BUI.BUILibClient
local Kit = BUI.OptionsKit
local Controls, Layout, Modals, Widget = BUILib.Controls, BUILib.Layout, BUILib.Modals, BUILib.Widget

local SLIDER_WIDTH = 220
local BUTTON_ROOM = 130
local BUTTON_GAP = 10
local DIALOG = { width = 660, height = 720, padding = 24, listTop = 76, listBottom = 66, scrollRoom = 28, rowRoom = 220 }
local READOUT = { gap = 16, arrow = 10, arrowGap = 8 }
local GATE = { padding = 24, bleed = 8 }
local STEP_GAP = 0.3

local RAIL_GROUPS = {
	{ title = 'Game', items = {
		{ id = 'combat', label = 'Combat', icon = 'power' },
		{ id = 'interface', label = 'Interface', icon = 'eye' },
		{ id = 'automation', label = 'Automation', icon = 'reload' },
		{ id = 'mythicplus', label = 'Celebrations', icon = 'sparkle' },
	} },
	{ title = 'System', items = {
		{ id = 'graphics', label = 'Graphics', icon = 'checker' },
		{ id = 'danger', label = 'Danger zone', icon = 'skull' },
	} },
}
-- the settings search counts along this list, not down the rail
local TAB_IDS = { 'combat', 'interface', 'automation', 'graphics', 'danger', 'mythicplus' }

local BOARDS = {
	combat = {
		title = 'Combat',
		description = 'The numbers that float up over your target, casting, how early the next spell queues, '
			.. 'and combat logs that start on their own.',
		headers = { 'Target Combat Text', 'Casting', 'Combat Logging' },
	},
	interface = {
		title = 'Interface',
		description = 'Blizzard frames and messages you would rather not see, and a faster item delete.',
		headers = { 'Interface' },
	},
	automation = {
		title = 'Automation',
		description = 'Loot, sell, repair, quest and accept invites without the clicks. Hold shift to skip a repair or a quest once.',
		headers = { 'Looting', 'Merchant', 'Questing', 'Auction House', 'Social' },
	},
}

local FPS_GROUPS = {
	{ label = 'Shadows', { 'graphicsShadowQuality', '0' }, { 'entityShadowFadeScale', '15' } },
	{ label = 'Anti-aliasing', { 'MSAAQuality', '0' }, { 'ffxAntiAliasingMode', '0' } },
	{ label = 'View distance', { 'graphicsViewDistance', '3' }, { 'farclip', '5000' }, { 'horizonStart', '1000' }, { 'horizonClip', '5000' } },
	{
		label = 'Ground clutter',
		{ 'graphicsGroundClutter', '0' },
		{ 'graphicsEnvironmentDetail', '0' },
		{ 'doodadLodScale', '50' },
		{ 'groundEffectDist', '40' },
	},
	{
		label = 'Particles and spell density',
		{ 'graphicsParticleDensity', '5' },
		{ 'graphicsSpellDensity', '0' },
		{ 'spellClutter', '1' },
		{ 'spellVisualDensityFilterSetting', '1' },
		{ 'particulatesEnabled', '0' },
	},
	{
		label = 'Lighting and reflections',
		{ 'graphicsSSAO', '0' },
		{ 'graphicsDepthEffects', '0' },
		{ 'graphicsComputeEffects', '0' },
		{ 'volumeFogLevel', '0' },
		{ 'reflectionMode', '0' },
		{ 'ffxGlow', '0' },
		{ 'clusteredShading', '0' },
	},
	{ label = 'Water and weather', { 'graphicsLiquidDetail', '1' }, { 'waterDetail', '1' }, { 'rippleDetail', '0' }, { 'weatherDensity', '3' } },
	{ label = 'Textures', { 'graphicsTextureResolution', '2' }, { 'textureFilteringMode', '5' } },
	{ label = 'Frame rate cap', { 'maxFPS', '144' }, { 'maxFPSBk', '60' }, { 'targetFPS', '61' }, { 'useTargetFPS', '0' } },
	{ label = 'Camera', { 'cameraFov', '90' }, { 'cameraDistanceMaxZoomFactor', '2.6' }, { 'CameraReduceUnexpectedMovement', '1' } },
	{
		label = 'Other',
		{ 'Brightness', '50' },
		{ 'Gamma', '1' },
		{ 'LowLatencyMode', '3' },
		{ 'OutlineEngineMode', '1' },
		{ 'ResampleAlwaysSharpen', '1' },
		{ 'ResampleQuality', '4' },
		{ 'ResampleSharpness', '0.2' },
		{ 'TerrainLodDiv', '512' },
		{ 'entityLodDist', '7' },
		{ 'graphicsOutlineMode', '1' },
		{ 'graphicsProjectedTextures', '1' },
		{ 'graphicsQuality', '9' },
		{ 'lodObjectCullSize', '35' },
		{ 'lodObjectFadeScale', '50' },
		{ 'lodObjectMinSize', '0' },
		{ 'physicsLevel', '0' },
		{ 'projectedTextures', '1' },
		{ 'terrainLodDist', '350' },
		{ 'vsync', '0' },
	},
}

local LIGHT_GROUPS = {
	{ label = 'Quality', { 'graphicsQuality', '9' } },
	{
		label = 'Shadows and water',
		{ 'graphicsShadowQuality', '0' },
		{ 'graphicsLiquidDetail', '0' },
		{ 'waterDetail', '0' },
		{ 'weatherDensity', '0' },
	},
	{
		label = 'Spell effects',
		{ 'graphicsParticleDensity', '3' },
		{ 'graphicsSpellDensity', '0' },
		{ 'graphicsProjectedTextures', '1' },
		{ 'graphicsOutlineMode', '2' },
	},
	{ label = 'Lighting', { 'graphicsSSAO', '0' }, { 'graphicsDepthEffects', '0' }, { 'graphicsComputeEffects', '0' }, { 'shadowrt', '0' } },
	{
		label = 'Distance and detail',
		{ 'graphicsViewDistance', '0' },
		{ 'graphicsEnvironmentDetail', '0' },
		{ 'graphicsGroundClutter', '0' },
		{ 'graphicsTextureResolution', '2' },
		{ 'textureFilteringMode', '5' },
	},
	{
		label = 'Display',
		{ 'vsync', '0' },
		{ 'gxMaxFrameLatency', '2' },
		{ 'renderScale', '1' },
		{ 'useTargetFPS', '0' },
		{ 'vrsValar', '0' },
	},
	{ label = 'Anti-aliasing', { 'MSAAQuality', '0' }, { 'ffxAntiAliasingMode', '0' } },
	{ label = 'Addons', { 'scriptProfile', '0' } },
}

local GATE_TEXT = 'These tools permanently delete loadouts, macros or quests, or put every BluUI setting back to default. '
	.. 'There is no undo.\n\nBy clicking below, I solemnly swear not to cry in Discord when my stuff disappears '
	.. 'because I clearly cannot read.'

local function Preset(title, sub, groups)
	local values = {}
	for _, group in ipairs(groups) do
		for _, setting in ipairs(group) do values[setting[1]] = setting[2] end
	end
	return { title = title, sub = sub, groups = groups, values = values }
end

local PRESETS = {
	Preset('FPS preset', 'Shadows, distance and particles', FPS_GROUPS),
	Preset('FPS preset 2', 'Lighter effects, clear mechanics', LIGHT_GROUPS),
}

local function Confirm(title, message, confirmText, onConfirm)
	Modals.Confirm({ parent = Kit.Window().frame, title = title, message = message, confirmText = confirmText, onConfirm = onConfirm })
end

local function Read(item)
	local cvar = item.cvar or item.cvarInit
	if cvar then return C_CVar.GetCVarBool(cvar) end
	return BUI.GetDB()[item.db][item.key]
end

local function Write(item, checked)
	if item.fct then
		BUI.Settings.SetCombatText(item.cvar, checked and 1 or 0)
		return
	end
	if item.cvar then
		C_CVar.SetCVar(item.cvar, checked and '1' or '0')
		return
	end

	BUI.GetDB()[item.db][item.key] = checked
	local Changed = item.apply or item.onChange
	if Changed then Changed(checked) end
end

local function ReadNumber(item)
	if item.fct then return tonumber(C_CVar.GetCVar(item.cvar)) end
	return BUI.GetDB()[item.db][item.key] or tonumber(C_CVar.GetCVar(item.cvarInit))
end

local function WriteNumber(item, value)
	if item.fct then
		BUI.Settings.SetCombatText(item.cvar, value)
		return
	end
	BUI.GetDB()[item.db][item.key] = value
	item.apply(value)
end

local function AddSetting(ui, board, item)
	if item.type == 'slider' then
		ui.Slider(board:AddRow(item.label, item.sub, SLIDER_WIDTH), SLIDER_WIDTH, {
			min = item.min, max = item.max, step = item.step,
			get = function() return ReadNumber(item) end,
			set = function(value) WriteNumber(item, value) end,
		}):SetPoint('RIGHT', -ui.ROW_INSET, 0)
		return
	end
	if item.type == 'button' then
		local row = board:AddRow(item.label, item.sub, BUTTON_ROOM)
		ui.Button(row, item.buttonText, 'control', item.onClick):SetPoint('RIGHT', -ui.ROW_INSET, 0)
		return
	end

	local switch = board:AddSwitchRow(item.label, item.sub, function() return Read(item) end, function(checked) Write(item, checked) end)
	-- the quest switches are on the tracker too, this keeps the two the same
	if item.key then BUI.Settings.pageSwitches[item.key] = switch.Refresh end
end

local function SettingsUnder(header)
	for _, section in ipairs(BUI.Settings.sections) do
		if section.header == header then return section.items end
	end
end

local function SettingBoard(ui, parent, width, spec)
	local board = ui.Board(parent, width, { compact = true, title = spec.title, description = spec.description })
	for _, header in ipairs(spec.headers) do
		if #spec.headers > 1 then board:AddCaption(header) end
		for _, item in ipairs(SettingsUnder(header)) do AddSetting(ui, board, item) end
	end
	return board
end

local function CelebrationBoard(ui, parent, width)
	local settings = BUI.GetDB().celebrations
	local board = ui.Board(parent, width, {
		compact = true,
		title = 'Celebrations',
		description = 'Confetti across your screen when something goes right.',
		buttons = { { text = 'Try it', icon = 'play', onClick = BUI.Confetti.BurstOnScreen } },
	})

	local function AddSwitch(label, sub, key)
		board:AddSwitchRow(label, sub, function() return settings[key] end, function(value) settings[key] = value end)
	end

	AddSwitch('Timed keys', 'When you finish a Mythic+ key in time', 'timedKey')
	AddSwitch('Raid bosses', 'When your raid kills a boss', 'raidBoss')
	AddSwitch('Dungeon bosses', 'When your group kills a dungeon boss, keys included', 'dungeonBoss')
	return board
end

-- 1 and 1.0 count as the same
local function SameValue(current, target)
	local currentNumber, targetNumber = tonumber(current), tonumber(target)
	if currentNumber and targetNumber then return currentNumber == targetNumber end
	return current == target
end

local function CountOn(flags)
	local count = 0
	for _, isOn in pairs(flags) do
		if isOn then count = count + 1 end
	end
	return count
end

local function PresetStatus(preset)
	local differing, known = 0, 0
	for cvar, value in pairs(preset.values) do
		local current = C_CVar.GetCVar(cvar)
		if current then
			known = known + 1
			if not SameValue(current, value) then differing = differing + 1 end
		end
	end
	if differing == 0 then return 'At the preset' end
	return differing .. ' of ' .. known .. ' differ'
end

local function BackUp(preset)
	local global = BUI.db.global
	global.cvarBackup = global.cvarBackup or {}
	for cvar in pairs(preset.values) do
		global.cvarBackup[cvar] = global.cvarBackup[cvar] or C_CVar.GetCVar(cvar)
	end
end

local function SetWhenDifferent(cvar, value)
	local current = C_CVar.GetCVar(cvar)
	if current and value and not SameValue(current, value) then C_CVar.SetCVar(cvar, value) end
end

local function SetPicked(preset, picked, ValueOf)
	BackUp(preset)
	-- this one can drag the others along, so it goes first
	if picked.graphicsQuality then SetWhenDifferent('graphicsQuality', ValueOf('graphicsQuality')) end
	for cvar, isPicked in pairs(picked) do
		if isPicked then SetWhenDifferent(cvar, ValueOf(cvar)) end
	end
	Kit.Repaint()
end

local function RestoreBackup()
	local global = BUI.db.global
	if not global.cvarBackup then return end
	SetWhenDifferent('graphicsQuality', global.cvarBackup.graphicsQuality)
	for cvar, value in pairs(global.cvarBackup) do SetWhenDifferent(cvar, tostring(value)) end
	global.cvarBackup = nil
	Kit.Repaint()
end

local function Readout(kit, row, switch, current, target)
	local now = kit.Text(row, current, 12, 'text')
	if SameValue(current, target) then
		now:SetPoint('RIGHT', switch, 'LEFT', -READOUT.gap, 0)
		return
	end

	local after = kit.Text(row, target, 12, 'accent')
	after:SetPoint('RIGHT', switch, 'LEFT', -READOUT.gap, 0)
	local arrow = kit.Glyph(row, 'dropdown', READOUT.arrow, 'faint')
	arrow:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
	arrow:SetPoint('RIGHT', after, 'LEFT', -READOUT.arrowGap, 0)
	now:SetPoint('RIGHT', arrow, 'LEFT', -READOUT.arrowGap, 0)
end

local function PresetRowNote(cvar, isChanged)
	local default = C_CVar.GetCVarDefault(cvar)
	local note = default and ('Blizzard default ' .. default)
	if isChanged then return note or '' end
	return note and ('At the preset  ·  ' .. note) or 'At the preset'
end

local function ShowPreset(preset)
	local window = Kit.Window()
	local kit = Layout.TableKit(window)
	local _, dialog, Close = Modals.CreateBase(DIALOG.width, DIALOG.height, true, window.frame)
	Modals.CreateTitle(dialog, preset.title)
	local summary = Modals.CreateMessage(dialog, '', 'LEFT', -6)

	local listWidth = DIALOG.width - DIALOG.padding * 2
	local boardWidth = listWidth - DIALOG.scrollRoom
	local list = Controls.ScrollFrame(dialog, listWidth, DIALOG.height - DIALOG.listTop - DIALOG.listBottom, boardWidth)
	Widget.Unwrap(list):SetPoint('TOPLEFT', DIALOG.padding, -DIALOG.listTop)

	local picked, differs, switches = {}, {}, {}

	local function UpdateSummary()
		summary:SetText(('%d of %d differ from the preset  ·  %d selected'):format(CountOn(differs), CountTable(differs), CountOn(picked)))
	end

	local function Pick(IsPicked)
		for cvar, switch in pairs(switches) do
			picked[cvar] = IsPicked(cvar)
			switch.Refresh()
		end
		UpdateSummary()
	end

	local board = kit.Board(list.child, boardWidth, {
		title = 'Settings in the preset',
		description = 'Switch on the ones to change. Apply sets them to the preset value, '
			.. "Blizzard defaults puts them back to the game's own value.",
		buttons = {
			{ text = 'Changed', onClick = function() Pick(function(cvar) return differs[cvar] end) end },
			{ text = 'All', onClick = function() Pick(function() return true end) end },
			{ text = 'None', onClick = function() Pick(function() return false end) end },
		},
	})

	local function AddSwitch(cvar, current, target)
		local isChanged = not SameValue(current, target)
		differs[cvar] = isChanged
		picked[cvar] = isChanged

		local row = board:AddRow(cvar, PresetRowNote(cvar, isChanged), DIALOG.rowRoom)
		local switch = kit.Switch(row, function() return picked[cvar] end, function(value)
			picked[cvar] = value
			UpdateSummary()
		end)
		switch:SetPoint('RIGHT', -kit.ROW_INSET, 0)
		switches[cvar] = switch
		Readout(kit, row, switch, current, target)
	end

	for _, group in ipairs(preset.groups) do
		local hasCaption = false
		for _, setting in ipairs(group) do
			local current = C_CVar.GetCVar(setting[1])
			if current and not hasCaption then
				hasCaption = true
				board:AddCaption(group.label)
			end
			if current then AddSwitch(setting[1], current, setting[2]) end
		end
	end
	list:SetChildHeight(board:Layout(0, ''))
	UpdateSummary()

	local function CloseAndSet(ValueOf)
		return function()
			Close()
			SetPicked(preset, picked, ValueOf)
		end
	end

	Modals.LayoutButtons(dialog, {
		{ text = 'Apply', color = Modals.BTN_CONFIRM, onClick = CloseAndSet(function(cvar) return preset.values[cvar] end) },
		{ text = 'Blizzard defaults', color = Modals.BTN_NEUTRAL, onClick = CloseAndSet(C_CVar.GetCVarDefault) },
		{ text = 'Cancel', color = Modals.BTN_CANCEL },
	}, Close)
end

local function TrackedQuestTitles()
	local titles = {}
	local function Add(questID)
		if questID then table.insert(titles, C_QuestLog.GetTitleForQuestID(questID) or ('Quest ' .. questID)) end
	end
	for index = 1, C_QuestLog.GetNumQuestWatches() do Add(C_QuestLog.GetQuestIDForQuestWatchIndex(index)) end
	for index = 1, C_QuestLog.GetNumWorldQuestWatches() do Add(C_QuestLog.GetQuestIDForWorldQuestWatchIndex(index)) end
	return titles
end

local function TrackedSummary()
	local titles = TrackedQuestTitles()
	if #titles == 0 then return 'Nothing tracked' end
	if #titles == 1 then return 'Tracking ' .. titles[1] end
	return ('Tracking %d quests, hover to see them'):format(#titles)
end

local function UntrackEverything()
	if InCombatLockdown() then return end
	for index = 1, C_QuestLog.GetNumQuestLogEntries() do
		local quest = C_QuestLog.GetInfo(index)
		if quest and not quest.isHeader then C_QuestLog.RemoveQuestWatch(quest.questID) end
	end
	-- backwards, the list closes up behind every one we take out
	for index = C_QuestLog.GetNumQuestWatches(), 1, -1 do
		C_QuestLog.RemoveQuestWatch(C_QuestLog.GetQuestIDForQuestWatchIndex(index))
	end
	for index = C_QuestLog.GetNumWorldQuestWatches(), 1, -1 do
		C_QuestLog.RemoveWorldQuestWatch(C_QuestLog.GetQuestIDForWorldQuestWatchIndex(index))
	end
end

local function ConfirmUntrack()
	if InCombatLockdown() then return end
	local message = 'This untracks every quest, hidden ones and world quests included. Old characters can carry hundreds of hidden ones '
		.. 'that cost FPS. Track the quests you want again from the quest log.'
	Confirm('Untrack All Quests', message, 'Untrack', UntrackEverything)
end

local function AddTrackedQuests(ui, board)
	local row, _, sub = board:AddRow('Tracked quests', TrackedSummary(), BUTTON_ROOM)
	ui.Button(row, 'Untrack all', 'control', ConfirmUntrack):SetPoint('RIGHT', -ui.ROW_INSET, 0)

	local function Update()
		sub:SetText(TrackedSummary())
	end

	row:EnableMouse(true)
	row:RegisterEvent('QUEST_WATCH_LIST_CHANGED')
	row:SetScript('OnEvent', Update)
	row:HookScript('OnShow', Update)
	row:HookScript('OnEnter', function()
		local titles = TrackedQuestTitles()
		if #titles > 1 then Widget.ShowTip(row, table.concat(titles, '\n')) end
	end)
	row:HookScript('OnLeave', Widget.HideTip)
end

local function GraphicsBoard(ui, parent, width)
	local board = ui.Board(parent, width, {
		title = 'Graphics',
		description = 'Performance presets for the graphics CVars. Your current values are backed up the first time one is applied, '
			.. 'and Restore puts them back.',
		buttons = { { text = 'Restore', icon = 'reset', onClick = RestoreBackup } },
	})

	local restore = board.buttons[1]
	ui.Bind(restore, function()
		local hasBackup = BUI.db.global.cvarBackup ~= nil
		restore:SetEnabled(hasBackup)
		restore:SetAlpha(hasBackup and 1 or 0.4)
	end)

	for _, preset in ipairs(PRESETS) do
		local row = board:AddRow(preset.title, preset.sub, 170)
		local apply = ui.Button(row, 'Apply', 'control', function() ShowPreset(preset) end)
		apply:SetPoint('RIGHT', -ui.ROW_INSET, 0)
		local status = ui.Text(row, '', 11, 'muted')
		status:SetPoint('RIGHT', apply, 'LEFT', -BUTTON_GAP, 0)
		ui.Bind(row, function() status:SetText(PresetStatus(preset)) end)
	end
	AddTrackedQuests(ui, board)
	return board
end

-- the next one only starts once the game says the last one is through
local function OneByOne(queue, event, Start, IsDone, giveUpAfter)
	local watcher = CreateFrame('Frame')
	local position = 0
	local waitingFor, timer, Next

	local function NextIn(seconds)
		if timer then timer:Cancel() end
		timer = C_Timer.NewTimer(seconds, Next)
	end

	function Next()
		position = position + 1
		waitingFor = queue[position]
		if not waitingFor then
			watcher:UnregisterAllEvents()
			return
		end

		if not Start(waitingFor) then
			waitingFor = nil
			NextIn(STEP_GAP)
		elseif waitingFor and giveUpAfter then
			NextIn(giveUpAfter)
		end
	end

	watcher:RegisterEvent(event)
	watcher:SetScript('OnEvent', function(_, _, answer)
		if not waitingFor or not IsDone(answer, waitingFor) then return end
		waitingFor = nil
		NextIn(STEP_GAP)
	end)
	Next()
end

local function IsSame(answer, waitingFor)
	return answer == waitingFor
end

local function AfterTalentsLoad(Run)
	C_AddOns.LoadAddOn('Blizzard_PlayerSpells')
	C_Timer.After(0.2, Run)
end

local function Loadouts()
	local specID = PlayerUtil.GetCurrentSpecID()
	return specID and C_ClassTalents.GetConfigIDsBySpecID(specID) or {}
end

local function CreateTestLoadouts()
	if InCombatLockdown() then return end
	AfterTalentsLoad(function()
		local names = {}
		for number = 1, 10 do names[number] = ('test_%s_%d'):format(time(), number) end
		OneByOne(names, 'TRAIT_CONFIG_CREATED', C_ClassTalents.RequestNewConfig, function() return true end)
	end)
end

local function DeleteLoadouts()
	if InCombatLockdown() then return end
	local message = 'Delete every talent loadout for this spec? Other specs must be cleaned from those specs.'
	Confirm('Delete Talent Loadouts', message, 'Delete', function()
		AfterTalentsLoad(function()
			OneByOne(Loadouts(), 'TRAIT_CONFIG_DELETED', C_ClassTalents.DeleteConfig, IsSame)
		end)
	end)
end

local function DeleteMacros(first, last)
	if InCombatLockdown() then return end
	for index = last, first, -1 do DeleteMacro(index) end
end

local function DeleteGeneralMacros()
	Confirm('Delete General Macros', 'This will delete ALL account-wide (General) macros. This cannot be undone.', 'Delete', function()
		local count = GetNumMacros()
		DeleteMacros(1, count)
	end)
end

local function DeleteCharacterMacros()
	Confirm('Delete Character Macros', 'This will delete ALL character-specific macros on this toon. This cannot be undone.', 'Delete', function()
		local _, count = GetNumMacros()
		local accountSlots = Constants.MacroConsts.MAX_ACCOUNT_MACROS
		DeleteMacros(accountSlots + 1, accountSlots + count)
	end)
end

local function AbandonableQuests()
	local quests, seen = {}, {}
	for index = 1, C_QuestLog.GetNumQuestLogEntries() do
		local quest = C_QuestLog.GetInfo(index)
		local questID = quest and not quest.isHeader and quest.questID
		if questID and not seen[questID] and C_QuestLog.CanAbandonQuest(questID) then
			seen[questID] = true
			table.insert(quests, questID)
		end
	end
	return quests
end

local function AbandonQuest(questID)
	C_QuestLog.SetSelectedQuest(questID)
	C_QuestLog.SetAbandonQuest()
	C_QuestLog.AbandonQuest()
	return true
end

local function AbandonQuests()
	if InCombatLockdown() then return end
	local message = 'This will abandon every quest in your log that can be abandoned. Campaign and account quests will be skipped. '
		.. 'This cannot be undone.'
	Confirm('Abandon All Quests', message, 'Abandon', function()
		OneByOne(AbandonableQuests(), 'QUEST_REMOVED', AbandonQuest, IsSame, 3)
	end)
end

local function ResetSettings()
	Confirm('Reset All Settings', 'This will reset ALL BluUI settings to their defaults. This cannot be undone.', 'Reset', function()
		BUI.db:ResetDB()
		BUI.Reload()
	end)
end

local DANGER_ROWS = {
	{
		title = 'Talent loadouts',
		events = { 'TRAIT_CONFIG_LIST_UPDATED', 'TRAIT_CONFIG_CREATED', 'TRAIT_CONFIG_DELETED', 'ACTIVE_PLAYER_SPECIALIZATION_CHANGED' },
		read = function()
			local count = #Loadouts()
			return count, count .. ' on this spec'
		end,
		buttons = {
			{ text = 'Delete all', onClick = DeleteLoadouts },
			{ text = 'Create 10', style = 'control', always = true, onClick = CreateTestLoadouts },
		},
	},
	{
		title = 'Quest log',
		events = { 'QUEST_LOG_UPDATE', 'QUEST_ACCEPTED', 'QUEST_REMOVED' },
		read = function()
			local count = #AbandonableQuests()
			return count, count .. (count == 1 and ' quest can be abandoned' or ' quests can be abandoned')
		end,
		buttons = { { text = 'Abandon all', onClick = AbandonQuests } },
	},
	{
		title = 'Character macros',
		events = { 'UPDATE_MACROS' },
		read = function()
			local _, count = GetNumMacros()
			return count, ('%d of %d on this character'):format(count, Constants.MacroConsts.MAX_CHARACTER_MACROS)
		end,
		buttons = { { text = 'Delete all', onClick = DeleteCharacterMacros } },
	},
	{
		title = 'General macros',
		events = { 'UPDATE_MACROS' },
		read = function()
			local count = GetNumMacros()
			return count, ('%d of %d account wide'):format(count, Constants.MacroConsts.MAX_ACCOUNT_MACROS)
		end,
		buttons = { { text = 'Delete all', onClick = DeleteGeneralMacros } },
	},
	{
		title = 'BluUI settings',
		events = {},
		read = function()
			local saved = #BUI.db:GetProfiles()
			return 1, ('%s, %d %s saved'):format(BUI.db:GetCurrentProfile(), saved, saved == 1 and 'profile' or 'profiles')
		end,
		buttons = { { text = 'Reset', always = true, onClick = ResetSettings } },
	},
}

local function AddDangerRow(ui, board, cards, spec)
	local row, _, sub = board:AddRow(spec.title, ' ')
	local needsSome, previous = {}, nil
	for _, action in ipairs(spec.buttons) do
		local button = ui.Button(row, action.text, action.style or 'danger', action.onClick)
		button:SetMinWidth(110)
		if previous then
			button:SetPoint('RIGHT', previous, 'LEFT', -BUTTON_GAP, 0)
		else
			button:SetPoint('RIGHT', -ui.ROW_INSET, 0)
		end
		previous = button
		if not action.always then table.insert(needsSome, button) end
	end

	cards.Listen(row, spec.events, function()
		local count, text = spec.read()
		sub:SetText(text)
		for _, button in ipairs(needsSome) do
			button:SetEnabled(count > 0)
			button:SetAlpha(count > 0 and 1 or 0.4)
		end
	end)
end

local function AddDangerGate(ui, board)
	local gate = CreateFrame('Frame', nil, board.panel)
	gate:SetPoint('TOPLEFT', -GATE.bleed, GATE.bleed)
	gate:SetPoint('BOTTOMRIGHT', GATE.bleed, -GATE.bleed)
	gate:SetFrameLevel(board.panel:GetFrameLevel() + 20)
	gate:EnableMouse(true)
	ui.Fill(gate, 'card'):SetAllPoints()

	local warning = ui.Text(gate, GATE_TEXT, 12, 'danger', board.panelWidth - GATE.padding * 2)
	warning:SetJustifyH('CENTER')
	warning:SetSpacing(3)
	warning:SetPoint('CENTER', 0, 24)
	ui.Button(gate, 'I confirm I will be careful', 'control', function() gate:Hide() end):SetPoint('TOP', warning, 'BOTTOM', 0, -16)
end

local function DangerBoard(ui, parent, width)
	local cards = Layout.CardKit(Kit.Window())
	local board = ui.Board(parent, width, {
		title = 'Danger zone',
		description = 'Delete loadouts, macros or quests, or put every BluUI setting back. None of it can be undone.',
	})
	for _, spec in ipairs(DANGER_ROWS) do AddDangerRow(ui, board, cards, spec) end
	AddDangerGate(ui, board)
	return board
end

local OTHER_BOARDS = { mythicplus = CelebrationBoard, graphics = GraphicsBoard, danger = DangerBoard }

BUI.PageEngine.RegisterPage('qol', {
	title = 'Quality of life',
	buttonText = 'Quality of life',
	icon = 'plus',
	OnBuild = function(pageFrame)
		local page = Layout.Page(pageFrame, 960)
		local rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'Quality of life',
			placeholder = 'Search quality of life settings...',
			tabs = TAB_IDS,
			rail = { groups = RAIL_GROUPS },
			build = function(ui, _, parent, width, item)
				local spec = BOARDS[item.id]
				if spec then return { SettingBoard(ui, parent, width, spec) } end
				return { OTHER_BOARDS[item.id](ui, parent, width) }
			end,
		})
		pageFrame._page = rail.adapter
		page:AutoRefresh()
	end,
})
