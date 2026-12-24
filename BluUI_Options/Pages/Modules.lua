local BUI = BluUI
local BUILib = BUI.BUILibClient
local Kit = BUI.OptionsKit

local SECTIONS = {
	{ caption = 'Frames and bars', modules = {
		{ key = 'actionBars', name = 'Action Bars', sub = 'Skinned bars with keybinds and cooldown text' },
		{ key = 'unitFrames', name = 'Unit Frames', sub = 'Player, target, focus, pet and boss frames' },
		{ key = 'groupFrames', name = 'Group Frames', sub = 'Party and raid frames' },
		{ key = 'castBars', name = 'Cast Bars', sub = 'Player, target, focus and boss cast bars' },
		{ key = 'power', name = 'Power Bars', sub = 'Primary and secondary power bars' },
	} },
	{ caption = 'Cooldowns and auras', modules = {
		{ key = 'cdm', name = 'Cooldown Manager', sub = 'Cooldown viewers and custom bars' },
		{ key = 'auras', name = 'Auras', sub = 'Low health, marks, crosshair and gateway alerts' },
		{ key = 'buffTracking', name = 'Buff Tracking', sub = 'Trackers for buffs you want to keep up' },
		{ key = 'buffFrames', name = 'Buffs & Debuffs', sub = 'Your own buff and debuff icons' },
	} },
	{ caption = 'Interface', modules = {
		{ key = 'minimap', name = 'Minimap', sub = 'The square minimap and its buttons' },
		{ key = 'datatext', name = 'Datatext', sub = 'Datatext bars and the minimap stats' },
		{ key = 'cursor', name = 'Cursor', sub = 'Rings around your cursor' },
		{ key = 'markers', name = 'Markers', sub = 'Raid and world markers' },
		{ key = 'damageMeter', name = 'Damage Meter', sub = 'Damage, healing, interrupts and deaths, in as many windows as you like' },
		{ key = 'streamerTools', name = 'Streamer Tools', sub = 'Overlays for streaming, like the GCD history' },
	} },
}
local MODULES = {}
for _, section in ipairs(SECTIONS) do tAppendAll(MODULES, section.modules) end

local function NeedsReload(key)
	if BUI.ModuleControls[key] then return false end
	return BUI.IsModuleEnabled(key) ~= (BUI.bootedModules[key] ~= false)
end

local function Switch(modules, enabled)
	local needsReload = false
	for _, module in ipairs(modules) do
		if BUI.IsModuleEnabled(module.key) ~= enabled then
			BUI.SetModuleEnabled(module.key, enabled)
			needsReload = needsReload or NeedsReload(module.key)
		end
	end
	if not needsReload then return end

	BUILib.Toast.Warning('Reload needed', 'Some modules only change after a /reload', { style = 'bar', parent = Kit.Window().frame })
end

local function AreAll(enabled)
	for _, module in ipairs(MODULES) do
		if BUI.IsModuleEnabled(module.key) ~= enabled then return false end
	end
	return true
end

-- lit while every module is already that way
local function AllButton(text, enabled)
	return {
		text = text, icon = 'check',
		active = function() return AreAll(enabled) end,
		onClick = function()
			Switch(MODULES, enabled)
			Kit.Repaint()
		end,
	}
end

local function AddModule(ui, board, module)
	local _, row, title = board:AddSwitchRow(module.name, module.sub,
		function() return BUI.IsModuleEnabled(module.key) end,
		function(enabled) Switch({ module }, enabled) end)
	ui.Bind(row, function()
		title:SetText(NeedsReload(module.key) and module.name .. ', after reload' or module.name)
	end)
end

BUI.ModulesPage = {}

function BUI.ModulesPage.Sections(ui, _, parent, width)
	local board = ui.Board(parent, width, {
		compact = true,
		title = 'Modules',
		description = 'Turn parts of BluUI on or off. Some only change after a /reload.',
		buttons = { AllButton('All off', false), AllButton('All on', true) },
	})
	for _, section in ipairs(SECTIONS) do
		board:AddCaption(section.caption)
		for _, module in ipairs(section.modules) do AddModule(ui, board, module) end
	end
	return { board }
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
