local _, BUI = ...

local Currency = {}
BUI.Currency = Currency

-- this one has no cap of its own, a second currency counts it
local CAP_TRACKER = { [3418] = 3420 }

local function ProgressOf(info)
	if not info then return end
	if info.maxQuantity > 0 then
		return info.useTotalEarnedForMaxQty and info.totalEarned or info.quantity, info.maxQuantity, false
	end
	if info.maxWeeklyQuantity > 0 then
		return info.quantityEarnedThisWeek, info.maxWeeklyQuantity, true
	end
end

function Currency.Progress(currencyID, info)
	local earned, cap, weekly = ProgressOf(info or C_CurrencyInfo.GetCurrencyInfo(currencyID))
	if earned then return earned, cap, weekly end
	local trackerID = CAP_TRACKER[currencyID]
	if trackerID then return ProgressOf(C_CurrencyInfo.GetCurrencyInfo(trackerID)) end
end

function Currency.Cap(currencyID)
	local _, cap = Currency.Progress(currencyID)
	return cap or 0
end
