local _, BUI = ...

local oUF = BUI.oUF
local UnitFrames = BUI.UnitFrames
local UnitGetDetailedHealPrediction = UnitGetDetailedHealPrediction
local CreateUnitHealPredictionCalculator = CreateUnitHealPredictionCalculator

local DAMAGE, HEAL, BOTH = 1, 2, 3
local SHIELD_EVENTS = { UNIT_ABSORB_AMOUNT_CHANGED = DAMAGE, UNIT_HEAL_ABSORB_AMOUNT_CHANGED = HEAL, UNIT_MAXHEALTH = BOTH }
local DAMAGE_CLAMP = Enum.UnitDamageAbsorbClampMode
local MISSING_HEALTH = DAMAGE_CLAMP.MissingHealthWithoutIncomingHeals

local function Fit(bars)
	local health = bars.__owner.Health
	local excess = bars.Damage.Excess
	if health:GetOrientation() == 'VERTICAL' then
		local height = health:GetHeight()
		bars.Damage:SetHeight(height)
		bars.Heal:SetHeight(height)
		if excess then excess:SetHeight(height) end
		return
	end
	local width = health:GetWidth()
	bars.Damage:SetWidth(width)
	bars.Heal:SetWidth(width)
	if excess then excess:SetWidth(width) end
end

BUI.Perf.Track('UnitFrames.AbsorbBars.Fit', Fit)

function UnitFrames.FitAbsorbBars(frame)
	Fit(frame.AbsorbBars)
end

local function Fill(bar, maxHealth, amount)
	bar:SetMinMaxValues(0, maxHealth)
	bar:SetValue(amount)
	local excess = bar.Excess
	if excess then
		excess:SetMinMaxValues(0, maxHealth)
		excess:SetValue(amount)
	end
end
UnitFrames.FillAbsorb = Fill

local function Update(self, unit, part)
	local bars = self.AbsorbBars
	local damage, heal = bars.Damage, bars.Heal
	local fillDamage = part ~= HEAL and damage:IsShown()
	local fillHeal = part ~= DAMAGE and heal:IsShown()
	if not fillDamage and not fillHeal then return end
	local values = bars.values
	UnitGetDetailedHealPrediction(unit, 'player', values)
	local maxHealth = values:GetMaximumHealth()
	if fillDamage then
		local amount, overflow = values:GetDamageAbsorbs()
		Fill(damage, maxHealth, amount)
		if bars.Overflow then bars.Overflow:SetAlphaFromBoolean(overflow, 1, 0) end
	end
	if fillHeal then Fill(heal, maxHealth, (values:GetHealAbsorbs())) end
end

local pending = {}

local FlushPending = BUI.Dispatcher.New(function()
	for frame, part in pairs(pending) do
		pending[frame] = nil
		Update(frame, frame.__unit, part)
	end
end)

local function Mark(frame, part)
	local queued = pending[frame]
	pending[frame] = queued and queued ~= part and BOTH or part
	FlushPending()
end

local function Queue(self, event, unit)
	if self.__unit == unit then Mark(self, SHIELD_EVENTS[event]) end
end

local function QueueOnHealth(self, _, unit)
	if self.__unit == unit then Mark(self, DAMAGE) end
end

function UnitFrames.SetAbsorbOverflow(frame, shown)
	local bars = frame.AbsorbBars
	bars.Overflow:SetShown(shown)
	bars.damageClamp = shown and MISSING_HEALTH or DAMAGE_CLAMP.MaximumHealth
	bars.values:SetDamageAbsorbClampMode(bars.damageClamp)
	if frame:IsElementPaused('AbsorbBars') then return end
	if shown then
		frame:RegisterEvent('UNIT_HEALTH', QueueOnHealth)
	else
		frame:UnregisterEvent('UNIT_HEALTH', QueueOnHealth)
	end
end

local function Refresh(self, event, unit)
	if event ~= 'OnUpdate' then Fit(self.AbsorbBars) end
	if self.__unit == unit then Update(self, unit, BOTH) end
end

local function ForceUpdate(bars)
	Refresh(bars.__owner, 'ForceUpdate', bars.__owner.__unit)
end

local function Enable(self)
	local bars = self.AbsorbBars
	if not bars then return end
	bars.__owner = self
	bars.ForceUpdate = ForceUpdate
	if not bars.values then
		bars.values = CreateUnitHealPredictionCalculator()
		bars.values:SetDamageAbsorbClampMode(bars.damageClamp or DAMAGE_CLAMP.MaximumHealth)
		bars.values:SetHealAbsorbClampMode(Enum.UnitHealAbsorbClampMode.MaximumHealth)
		self.Health:HookScript('OnSizeChanged', function() Fit(bars) end)
	end
	for event in pairs(SHIELD_EVENTS) do self:RegisterEvent(event, Queue) end
	if bars.damageClamp == MISSING_HEALTH then self:RegisterEvent('UNIT_HEALTH', QueueOnHealth) end
	return true
end

local function Disable(self)
	if not self.AbsorbBars then return end
	for event in pairs(SHIELD_EVENTS) do self:UnregisterEvent(event, Queue) end
	self:UnregisterEvent('UNIT_HEALTH', QueueOnHealth)
end

oUF:AddElement('AbsorbBars', Refresh, Enable, Disable)
