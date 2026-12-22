local _, BUI = ...

local IsSecret = BUI.Tools.IsSecretValue

local ActionBars = {}
BUI.ActionBars = ActionBars

ActionBars.bars = {}
ActionBars.BAR_COUNT = 8
ActionBars.BUTTONS_PER_PAGE = 12

-- not in order because Blizzard's aren't either
ActionBars.PAGE_FOR_BAR = { 1, 6, 5, 3, 4, 13, 14, 15 }

ActionBars.COMMAND_FOR_BAR = {
	'ACTIONBUTTON',
	'MULTIACTIONBAR1BUTTON',
	'MULTIACTIONBAR2BUTTON',
	'MULTIACTIONBAR3BUTTON',
	'MULTIACTIONBAR4BUTTON',
	'MULTIACTIONBAR5BUTTON',
	'MULTIACTIONBAR6BUTTON',
	'MULTIACTIONBAR7BUTTON',
}

local NAMED_BARS = {
	pet = { settings = 'petBar', label = 'Pet Bar' },
	stance = { settings = 'stanceBar', label = 'Stance Bar' },
	vehicle = { settings = 'vehicleBar', label = 'Vehicle Exit' },
	micro = { settings = 'microBar', label = 'Micro Menu' },
	bags = { settings = 'bagBar', label = 'Bag Bar' },
	extra = { settings = 'extraBar', label = 'Extra Action' },
}

function ActionBars.GetSettings()
	return BUI.GetDB().actionBars
end

function ActionBars.GetBarSettings(key)
	local settings = ActionBars.GetSettings()
	if type(key) == 'number' then return settings.bars[key] end

	-- flyout buttons aren't on a bar, they get nothing
	local named = NAMED_BARS[key]
	return named and settings[named.settings]
end

-- bars with a visibility rule are ours and secure, the rest hold Blizzard's frames
function ActionBars.NewBar(bar)
	local header = CreateFrame('Frame', bar.frameName, UIParent, bar.visibility and 'SecureHandlerStateTemplate' or nil)
	header:SetSize(1, 1)
	header:SetPoint('CENTER')

	bar.header = header
	bar.label = NAMED_BARS[bar.key] and NAMED_BARS[bar.key].label or 'Bar ' .. bar.key
	bar.buttons = {}
	bar.hoverCount = 0
	ActionBars.bars[bar.key] = bar
	return bar
end

function ActionBars.JustifyForAnchor(anchor)
	return anchor:match('LEFT') or anchor:match('RIGHT') or 'CENTER'
end

function ActionBars.ForEachButton(callback)
	for _, bar in pairs(ActionBars.bars) do
		for _, button in ipairs(bar.buttons) do callback(button) end
	end
end

function ActionBars.Plain(value)
	if IsSecret(value) then return nil end
	return value
end

-- runs right away out of combat, waits for the end of it otherwise
function ActionBars.RunSecure(key, task)
	BUI.Events:AfterCombat(task, 'ActionBars.' .. key)
end
