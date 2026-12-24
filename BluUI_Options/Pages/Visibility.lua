local BUI = BluUI
local ShiftBlock = BUI.BUILibClient.Layout.ShiftBlock
local Visibility = BUI.Visibility
local Kit = BUI.OptionsKit

local SLIDER_WIDTH = 220
local CONTROL_ROOM = SLIDER_WIDTH + 12

local STATES = {
	outOfCombat = { label = 'Out of combat', sub = 'The fallback when nothing else applies' },
	combat = { label = 'In combat', sub = 'While you are fighting' },
	mounted = { label = 'Mounted', sub = 'On a mount or in travel form' },
	flying = { label = 'Flying', sub = 'In the air' },
	vehicle = { label = 'In a vehicle', sub = 'Riding a vehicle' },
	inInstance = { label = 'In an instance', sub = 'Dungeons, raids, arenas and battlegrounds' },
	dead = { label = 'Dead', sub = 'Dead or a ghost' },
	override = { label = 'Override or puzzle', sub = 'An override bar or a puzzle is up' },
	petBattle = { label = 'Pet battle', sub = 'During a pet battle' },
}

-- every key a module registers with needs a name in here
local MODULE_LABELS = {
	UnitFrames = 'Unit Frames',
	CastBars = 'Cast Bars',
	CDM = 'Cooldown Manager',
	CustomBars = 'Custom Bars',
	BuffTracking = 'Buff Tracking',
	CDAnnouncer = 'CD Announcer',
	CooldownFlash = 'Cooldown Flash',
	Markers = 'Markers',
	PowerBar = 'Power Bar',
	SecondaryPower = 'Secondary Power',
}

local function General()
	return BUI.GetDB().general
end

local function Apply()
	Visibility.Update(true)
end

local function AddModules(board)
	local disabled = General().visibilityModulesDisabled
	local keys = Visibility.GetRegisteredKeys()
	table.sort(keys, function(first, second) return MODULE_LABELS[first] < MODULE_LABELS[second] end)

	board:AddCaption('Modules', 'The modules that follow the state opacity below. Anything off here stays at full opacity.')
	for _, key in ipairs(keys) do
		board:AddSwitchRow(MODULE_LABELS[key], nil, function() return not disabled[key] end, function(follows)
			disabled[key] = not follows or nil
			Apply()
		end)
	end
end

local function ResetOrder(page)
	local priority = General().visibilityPriority
	wipe(priority)
	tAppendAll(priority, Visibility.DEFAULT_PRIORITY)
	Apply()
	page:Rebuild('visibility')
end

local function ShowEverywhere()
	local opacity = General().visibilityOpacity
	for state in pairs(STATES) do opacity[state] = 100 end
	Apply()
	Kit.Repaint()
end

local function AddOpacity(ui, row, state)
	local opacity = General().visibilityOpacity
	local slider = ui.Slider(row, SLIDER_WIDTH, {
		min = 0, max = 100, step = 1,
		get = function() return opacity[state] end,
		set = function(value)
			opacity[state] = value
			Apply()
		end,
	})
	slider:SetPoint('RIGHT', -ui.ROW_INSET, 0)
end

local function AddStates(ui, board, page)
	local priority = General().visibilityPriority
	board:AddCaption('State opacity', 'How see-through the modules go in each state. Drag to reorder, higher rows win and out of combat is the fallback.', {
		{ text = 'Reset order', icon = 'reset', onClick = function() ResetOrder(page) end },
		{ text = 'All to 100', style = 'primary', onClick = ShowEverywhere },
	})
	board:DragList(function(index, delta, count)
		ShiftBlock(priority, index, delta, count)
		page:Resize()
	end, Apply)

	for _, state in ipairs(priority) do
		local row = board:AddDragRow(STATES[state].label, CONTROL_ROOM, STATES[state].sub)
		AddOpacity(ui, row, state)
	end
	local fallback = STATES.outOfCombat
	AddOpacity(ui, board:AddRow(fallback.label, fallback.sub, CONTROL_ROOM), 'outOfCombat')
end

BUI.VisibilityPage = {}

function BUI.VisibilityPage.Sections(ui, _, parent, width, page)
	local board = ui.Board(parent, width, {
		compact = true,
		title = 'Visibility',
		description = 'Which modules fade, and how see-through they go in each state. Drag a state to reorder it, higher ones win.',
	})
	AddModules(board)
	AddStates(ui, board, page)
	return { board }
end
