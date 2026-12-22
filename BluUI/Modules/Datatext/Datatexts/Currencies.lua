local _, BUI = ...

local Datatext = BUI.Datatext
local Tip = Datatext.Tip

local BAR_ICON = '|T%s:12:12:0:0:64:64:5:59:5:59|t '
local TIP_ICON = '|T%s:14:14:0:0:64:64:5:59:5:59|t  %s'

local tracked = {}

local function Matches(before)
	if #before ~= #tracked then return false end
	for index, currency in ipairs(tracked) do
		if currency.currencyTypesID ~= before[index].currencyTypesID or currency.quantity ~= before[index].quantity then return false end
	end
	return true
end

Datatext.Register('currency', {
	name = 'Currencies', show = 'showCurrency', label = 'Cur:',
	events = { 'CURRENCY_DISPLAY_UPDATE', 'PLAYER_ENTERING_WORLD' },
	-- comes in bursts, once is enough
	OnEvent = BUI.Dispatcher.New(function() Datatext.Update('currency') end),
	Read = function()
		local before = tracked
		tracked = {}
		repeat
			local currency = C_CurrencyInfo.GetBackpackCurrencyInfo(#tracked + 1)
			tracked[#tracked + 1] = currency
		until not currency
		return not Matches(before)
	end,
	Value = function(_, Colored)
		if #tracked == 0 then return Datatext.Tint(Datatext.DIM, 'None') end
		local words = {}
		for index, currency in ipairs(tracked) do
			words[index] = BAR_ICON:format(currency.iconFileID) .. Colored(BreakUpLargeNumbers(currency.quantity))
		end
		return table.concat(words, ' ')
	end,
	Sample = function(_, Colored) return BAR_ICON:format(134400) .. Colored('1,250') end,
	OnClick = function(button)
		if button ~= 'LeftButton' or InCombatLockdown() then return end
		Datatext.OpenCurrencies()
		return true
	end,
	secure = Datatext.CurrencyClick,
	OnEnter = function(hit)
		Tip.Open(hit, 'Tracked Currencies')
		if #tracked == 0 then Tip.Note('Right-click a currency in the Currencies panel and pick Track on Backpack') end
		for _, currency in ipairs(tracked) do
			local amount = BreakUpLargeNumbers(currency.quantity)
			local cap = BUI.Currency.Cap(currency.currencyTypesID)
			if cap > 0 then amount = amount .. ' / ' .. BreakUpLargeNumbers(cap) end
			GameTooltip:AddDoubleLine(TIP_ICON:format(currency.iconFileID, currency.name), amount, 0.85, 0.85, 0.88, 1, 1, 1)
		end
		Tip.Hints('Left-Click', 'Currencies')
	end,
})
