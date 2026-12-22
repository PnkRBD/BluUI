local _, BUI = ...

local ActionBars = BUI.ActionBars

local bindings = CreateFrame('Frame', 'BUI_ActionBarBindings', UIParent)

local function BindButton(button, command, clickButton)
	local firstKey, secondKey = GetBindingKey(command)
	if firstKey then SetOverrideBindingClick(bindings, false, firstKey, button:GetName(), clickButton) end
	if secondKey then SetOverrideBindingClick(bindings, false, secondKey, button:GetName(), clickButton) end
end

-- the player's binds still say Blizzard's bars, we just point them at our buttons
function ActionBars.RouteKeybinds()
	ClearOverrideBindings(bindings)
	if not BUI.IsModuleEnabled('actionBars') then return end

	for _, bar in pairs(ActionBars.bars) do
		if bar.command and ActionBars.GetBarSettings(bar.key).enabled then
			for index, button in ipairs(bar.buttons) do BindButton(button, bar.command .. index, bar.clickButton) end
		end
	end
end

BUI.Events:Register('UPDATE_BINDINGS', 'ActionBars.Keybinds', function()
	ActionBars.RunSecure('Keybinds', ActionBars.RouteKeybinds)
end)
