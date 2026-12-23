local _, BUI = ...

local Dispatcher = {}
BUI.Dispatcher = Dispatcher

-- call it as often as you like, it runs once on the next frame
function Dispatcher.New(callback)
	local pending = false
	local frame = CreateFrame('Frame')
	frame:Hide()
	frame:SetScript('OnUpdate', function()
		frame:Hide()
		pending = false
		callback()
	end)

	return function()
		if pending then return end
		pending = true
		frame:Show()
	end
end

function Dispatcher.NewDelayed(callback, delay)
	local pending = false
	local function Run()
		pending = false
		callback()
	end

	return function()
		if pending then return end
		pending = true
		C_Timer.After(delay, Run)
	end
end
