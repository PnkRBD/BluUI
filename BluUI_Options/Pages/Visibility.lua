local BUI = BluUI

local BUILib = BluUI.BUILibClient
local Visibility = BUI.Visibility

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

local Window = BUI.OptionsKit.Window

local function AddModules(board)
	local disabled = BUI.GetDB().general.visibilityModulesDisabled
	local keys = Visibility.GetRegisteredKeys()
	table.sort(keys, function(left, right) return (MODULE_LABELS[left] or left) < (MODULE_LABELS[right] or right) end)

	board:AddCaption('Modules', 'The modules that follow the state opacity below. Anything off here stays at full opacity.')
	for _, key in ipairs(keys) do
		board:AddSwitchRow(MODULE_LABELS[key] or key, nil, function() return not disabled[key] end, function(follows)
			disabled[key] = not follows or nil
			Visibility.Update(true)
		end)
	end
end

local function AddStates(ui, board, page)
	local db = BUI.GetDB()
	local opacity = db.general.visibilityOpacity
	local priority = db.general.visibilityPriority

	board:AddCaption('State opacity', 'How see-through the modules go in each state. Drag to reorder, higher rows win and out of combat is the fallback.', {
		{ text = 'Reset order', icon = 'reset', onClick = function()
			for index, conditionKey in ipairs(Visibility.DEFAULT_PRIORITY) do priority[index] = conditionKey end
			for index = #Visibility.DEFAULT_PRIORITY + 1, #priority do priority[index] = nil end
			Visibility.Update(true)
			page:Rebuild('visibility')
		end },
		{ style = 'primary', text = 'All to 100', onClick = function()
			for key in pairs(STATES) do opacity[key] = 100 end
			Visibility.Update(true)
			Window():Repaint()
		end },
	})
	board:DragList(function(index, delta, count)
		BUILib.Layout.ShiftBlock(priority, index, delta, count)
		page:Resize()
	end, function()
		Visibility.Update(true)
	end)
	local function OpacitySlider(row, key)
		ui.Slider(row, SLIDER_WIDTH, { min = 0, max = 100, step = 1, get = function() return opacity[key] end, set = function(value)
			opacity[key] = value
			Visibility.Update(true)
		end }):SetPoint('RIGHT', -ui.ROW_INSET, 0)
	end
	for _, key in ipairs(priority) do
		local state = STATES[key]
		OpacitySlider(board:AddDragRow(state.label, CONTROL_ROOM, state.sub), key)
	end
	local fallback = STATES.outOfCombat
	OpacitySlider(board:AddRow(fallback.label, fallback.sub, CONTROL_ROOM), 'outOfCombat')
end

BUI.VisibilityPage = {}

function BUI.VisibilityPage.Sections(ui, _, parent, width, page)
	local board = ui.Board(parent, width, {
		stacked = true,
		compact = true,
		title = 'Visibility',
		description = 'Which modules fade, and how see-through they go in each state. Drag a state to reorder it, higher ones win.',
	})
	AddModules(board)
	AddStates(ui, board, page)
	return { board }
end
