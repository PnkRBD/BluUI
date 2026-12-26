local BUI = BluUI
local BUILib = BUI.BUILibClient
local Kit = BUI.OptionsKit

local GROUPS = {
	{ title = 'Frames and bars', modules = {
		{ key = 'actionBars', name = 'Action Bars', sub = 'Skinned bars with keybinds and cooldown text' },
		{ key = 'unitFrames', name = 'Unit Frames', sub = 'Player, target, focus, pet and boss frames' },
		{ key = 'groupFrames', name = 'Group Frames', sub = 'Party and raid frames' },
		{ key = 'castBars', name = 'Cast Bars', sub = 'Player, target, focus and boss cast bars' },
		{ key = 'power', name = 'Power Bars', sub = 'Primary and secondary power bars' },
	} },
	{ title = 'Cooldowns and auras', modules = {
		{ key = 'cdm', name = 'Cooldown Manager', sub = 'Cooldown viewers and custom bars' },
		{ key = 'auras', name = 'Auras', sub = 'Low health, marks, crosshair and gateway alerts' },
		{ key = 'buffTracking', name = 'Buff Tracking', sub = 'Trackers for buffs you want to keep up' },
		{ key = 'buffFrames', name = 'Buffs & Debuffs', sub = 'Your own buff and debuff icons' },
	} },
	{ title = 'Interface', modules = {
		{ key = 'minimap', name = 'Minimap', sub = 'The square minimap and its buttons' },
		{ key = 'datatext', name = 'Datatext', sub = 'Datatext bars and the minimap stats' },
		{ key = 'cursor', name = 'Cursor', sub = 'Rings around your cursor' },
		{ key = 'markers', name = 'Markers', sub = 'Raid and world markers' },
		{ key = 'damageMeter', name = 'Damage Meter', sub = 'Damage, healing, interrupts and deaths, in as many windows as you like' },
		{ key = 'streamerTools', name = 'Streamer Tools', sub = 'Overlays for streaming, like the GCD history' },
	} },
}

local function NeedsReload(key)
	if BUI.ModuleControls[key] then return false end
	return BUI.IsModuleEnabled(key) ~= (BUI.bootedModules[key] ~= false)
end

local function AnyNeedsReload()
	for _, group in ipairs(GROUPS) do
		for _, module in ipairs(group.modules) do
			if NeedsReload(module.key) then return true end
		end
	end
	return false
end

local function AddModule(ui, board, half, module)
	local key = module.key
	local row, title = board:AddTools(module.name, module.sub, {
		half = half,
		{
			get = function() return BUI.IsModuleEnabled(key) end,
			set = function(enabled) BUI.SetModuleEnabled(key, enabled) end,
		},
	})
	local note = ui.Text(row, 'after a reload', 11, 'secondaryText')
	ui.Bind(row, function()
		note:SetPoint('LEFT', title, 'LEFT', math.ceil(title:GetUnboundedStringWidth()) + 8, 0)
		note:SetShown(NeedsReload(key))
	end)
end

local function GroupBoard(ui, parent, width, group)
	local board = ui.Board(parent, width, { compact = true, title = group.title })
	for index = 1, #group.modules, 2 do
		local first, second = group.modules[index], group.modules[index + 1]
		local left, right
		if second then left, right = board:AddHalves() end
		AddModule(ui, board, left, first)
		if second then AddModule(ui, board, right, second) end
	end
	return board
end

-- a box over the window for every switch was too much, so it's up here once you need it
local function AddReload(ui, board)
	local reload = ui.Button(board.frame, 'Reload now', 'bright', BUI.Reload, 'reload')
	board:AddTitleLink(reload)
	ui.Bind(board.frame, function() reload:SetShown(AnyNeedsReload()) end)
end

BUI.ModulesPage = {}

function BUI.ModulesPage.Sections(ui, _, parent, width)
	local boards = {}
	for index, group in ipairs(GROUPS) do boards[index] = GroupBoard(ui, parent, width, group) end
	AddReload(ui, boards[1])
	return boards
end

-- the pages with their own switch ask this before they flip it
function BUI.ModulesPage.ConfirmReload(key, enabled, revert)
	BUILib.Modals.Confirm({
		parent = Kit.Window().frame,
		title = 'Reload required',
		message = enabled and 'Turning this module on needs a UI reload.' or 'Turning this module off needs a UI reload to put everything back.',
		confirmText = 'Reload now', cancelText = 'Cancel', laterText = 'Later',
		onConfirm = function()
			BUI.SetModuleEnabled(key, enabled)
			BUI.Reload()
		end,
		onLater = function()
			BUI.SetModuleEnabled(key, enabled)
			Kit.Repaint()
		end,
		onCancel = revert,
	})
end
