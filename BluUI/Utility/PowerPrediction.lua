local _, BUI = ...

local PowerPrediction = {}
BUI.PowerPrediction = PowerPrediction

local CAST_EVENTS = {
	'UNIT_SPELLCAST_START', 'UNIT_SPELLCAST_STOP', 'UNIT_SPELLCAST_INTERRUPTED',
	'UNIT_SPELLCAST_CHANNEL_START', 'UNIT_SPELLCAST_CHANNEL_STOP',
}

local LINE_WIDTH = 2

local predictions = {}
local active = {}

-- hangs off the end of the filled part and eats backwards into it
local function Place(prediction)
	local bar, parent = prediction.bar, prediction.parent
	local fill = parent:GetStatusBarTexture()
	prediction.fill = fill
	bar:ClearAllPoints()
	bar:SetPoint('TOP', parent)
	bar:SetPoint('BOTTOM', parent)
	bar:SetPoint('RIGHT', fill or parent)

	-- 200 until the parent has a real size, OnSizeChanged brings us back
	local width = parent:GetWidth()
	bar:SetWidth(width > 0 and width or 200)
end

local function CostOf(spellID, powerType)
	local costs = C_Spell.GetSpellPowerCost(spellID) or {}
	for _, cost in ipairs(costs) do
		-- more than one cost means it depends on the form or buff you're in
		local applies = #costs == 1 or cost.hasRequiredAura
		if applies and cost.type == powerType and cost.cost > 0 then return cost.cost end
	end
end

local function Update(prediction)
	local bar = prediction.bar
	if not prediction.enabled() then return bar:Hide() end
	if prediction.fill ~= prediction.parent:GetStatusBarTexture() then Place(prediction) end

	local spellID = select(9, UnitCastingInfo('player')) or select(8, UnitChannelInfo('player'))
	if not spellID then return bar:Hide() end

	local powerType = prediction.powerType and prediction.powerType() or UnitPowerType('player')
	local cost = CostOf(spellID, powerType)
	local maxPower = cost and UnitPowerMax('player', powerType)
	if not cost or maxPower <= 0 then return bar:Hide() end

	bar:SetMinMaxValues(0, maxPower)
	bar:SetValue(cost)
	bar:Show()
end

local function UpdateActive()
	for prediction in pairs(active) do Update(prediction) end
end

function PowerPrediction.SetActive(bar, wanted)
	local prediction = predictions[bar]
	wanted = wanted and true or nil
	if active[prediction] == wanted then return end

	local wasListening = next(active) ~= nil
	active[prediction] = wanted
	if not wanted then bar:Hide() end
	if not next(active) then
		BUI.Events:UnregisterAll('PowerPredict')
	elseif not wasListening then
		for _, event in ipairs(CAST_EVENTS) do BUI.Events:RegisterUnit(event, 'player', 'PowerPredict', UpdateActive) end
	end
end

function PowerPrediction.Restyle(bar, texture, red, green, blue, alpha)
	bar:SetStatusBarTexture(texture)
	bar:GetStatusBarTexture():SetTexCoord(0.01, 0.99, 0.01, 0.99)
	bar:SetStatusBarColor(red, green, blue, alpha)
end

-- only a line where you end up, the shaded part goes away
function PowerPrediction.ShowAsLine(bar, isLine, ...)
	local shade = bar:GetStatusBarTexture()
	if not bar.line then
		bar.line = bar:CreateTexture(nil, 'OVERLAY')
		bar.line:SetWidth(BUI.Pixel.Scale(LINE_WIDTH))
		bar.line:SetPoint('TOPLEFT', shade)
		bar.line:SetPoint('BOTTOMLEFT', shade)
	end
	bar.line:SetColorTexture(...)
	bar.line:SetShown(isLine)
	if isLine then bar:SetStatusBarColor(0, 0, 0, 0) end
end

function PowerPrediction.Attach(parent, options)
	local bar = CreateFrame('StatusBar', nil, parent)
	bar:SetReverseFill(true)
	bar:SetFrameLevel(parent:GetFrameLevel() + 1)
	bar:Hide()

	local prediction = { bar = bar, parent = parent, enabled = options.enabled, powerType = options.powerType }
	predictions[bar] = prediction
	Place(prediction)
	parent:HookScript('OnSizeChanged', function() Place(prediction) end)
	return bar
end
