local _, BUI = ...

local ActionBars = BUI.ActionBars

local PAGE_COUNT = 18
local MODIFIER_ORDER = { 'ctrl', 'alt', 'shift' }
local SKYRIDING_PAGE = 11
local FALLBACK_POSSESS_PAGE = 12

local PAGE_SNIPPET = [[
	local page = newstate
	if page == 'possess' then
		if HasVehicleActionBar() then
			page = GetVehicleBarIndex()
		elseif HasOverrideActionBar() then
			page = GetOverrideBarIndex()
		elseif HasTempShapeshiftActionBar() then
			page = GetTempShapeshiftBarIndex()
		elseif HasBonusActionBar() then
			page = GetBonusBarIndex()
		else
			page = %d
		end
	end
	self:SetAttribute('state', page)
	control:ChildUpdate('state', page)
]]

function ActionBars.SetPagingStates(button, buttonIndex)
	for page = 1, PAGE_COUNT do
		button:SetState(page, 'action', (page - 1) * ActionBars.BUTTONS_PER_PAGE + buttonIndex)
	end
end

-- first match wins, so the order here matters
local function PagingRules(barSettings, barIndex)
	local rules = { '[overridebar][possessbar][shapeshift][vehicleui] possess' }
	for _, modifier in ipairs(MODIFIER_ORDER) do
		local page = barSettings.modifierPages[modifier]
		if page > 0 then rules[#rules + 1] = ('[mod:%s] %d'):format(modifier, page) end
	end
	if barIndex == 1 then
		for page = 2, 6 do rules[#rules + 1] = ('[bar:%d] %d'):format(page, page) end
		rules[#rules + 1] = '[bonusbar:5] ' .. SKYRIDING_PAGE
		-- druid forms and stealth
		for bonus = 1, 4 do rules[#rules + 1] = ('[bonusbar:%d] %d'):format(bonus, 6 + bonus) end
	end
	rules[#rules + 1] = ActionBars.PAGE_FOR_BAR[barIndex]
	return table.concat(rules, '; ')
end

function ActionBars.RefreshBarPaging(barIndex)
	local bar = ActionBars.bars[barIndex]
	if not bar then return end

	local header = bar.header
	local barSettings = ActionBars.GetBarSettings(barIndex)
	local ownPage = ActionBars.PAGE_FOR_BAR[barIndex]
	if not bar.pagingReady then
		bar.pagingReady = true
		header:SetAttribute('_onstate-page', PAGE_SNIPPET:format(barIndex == 1 and FALLBACK_POSSESS_PAGE or ownPage))
	end

	if barSettings.enabled and barSettings.pagingEnabled then
		RegisterStateDriver(header, 'page', PagingRules(barSettings, barIndex))
	else
		UnregisterStateDriver(header, 'page')
		header:SetAttribute('state', ownPage)
		header:Execute(([[control:ChildUpdate('state', %d)]]):format(ownPage))
	end
end

function ActionBars.RefreshPaging()
	for barIndex = 1, ActionBars.BAR_COUNT do ActionBars.RefreshBarPaging(barIndex) end
end
