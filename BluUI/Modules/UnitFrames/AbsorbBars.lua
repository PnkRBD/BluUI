local _, BUI = ...

local UnitFrames = BUI.UnitFrames
local AttachSide = UnitFrames.AttachSide

local UnitGetDetailedHealPrediction = UnitGetDetailedHealPrediction

local WHITE_TEXTURE = [[Interface\Buttons\WHITE8x8]]
local STRIPES_TEXTURE = BUI.C.MEDIA_PATH .. 'stripes.tga'
local DAMAGE, HEAL, BOTH = 1, 2, 3
local SHIELD_EVENTS = { UNIT_ABSORB_AMOUNT_CHANGED = DAMAGE, UNIT_HEAL_ABSORB_AMOUNT_CHANGED = HEAL, UNIT_MAXHEALTH = BOTH }
local DAMAGE_CLAMP = Enum.UnitDamageAbsorbClampMode
local MISSING_HEALTH = DAMAGE_CLAMP.MissingHealthWithoutIncomingHeals

local function CreateStripes(bar)
	local stripes = bar:CreateTexture(nil, 'OVERLAY')
	stripes:SetTexture(STRIPES_TEXTURE, 'REPEAT', 'REPEAT')
	stripes:SetHorizTile(true)
	stripes:SetVertTile(true)
	return stripes
end

function UnitFrames.ApplyAbsorbVisual(bar, textureKey, color, alpha)
	if bar.Excess then UnitFrames.ApplyAbsorbVisual(bar.Excess, textureKey, color, alpha) end
	bar:SetStatusBarTexture(WHITE_TEXTURE)
	bar:SetStatusBarColor(color[1], color[2], color[3], alpha or color[4])

	local isStriped = textureKey ~= 'Solid'
	if isStriped and not bar.stripes then bar.stripes = CreateStripes(bar) end
	if not bar.stripes then return end
	bar.stripes:SetAllPoints(bar:GetStatusBarTexture())
	bar.stripes:SetShown(isStriped)
end

-- the bit of a shield that doesn't fit over your health
function UnitFrames.AddAbsorbExcess(absorb)
	local clip = CreateFrame('Frame', nil, absorb)
	clip:SetClipsChildren(true)
	absorb.Excess = CreateFrame('StatusBar', nil, clip)
end

local function AnchorExcess(excess, health, healthTexture, fill, isShown)
	local clip = excess:GetParent()
	clip:SetShown(isShown)
	if not isShown then return end
	clip:ClearAllPoints()
	AttachSide(clip, fill.start, healthTexture, fill.lead)
	AttachSide(clip, fill.lead, health, fill.lead)
	excess:ClearAllPoints()
	excess:SetOrientation(fill.orientation)
	excess:SetReverseFill(fill.reverse)
	AttachSide(excess, fill.start, health, fill.start)
end

-- right grows into missing health, left eats back into health, edge comes from the far end
function UnitFrames.AnchorAbsorb(absorb, health, healthTexture, direction, fill)
	fill = fill or UnitFrames.FillDirection('RIGHT')
	absorb:ClearAllPoints()
	absorb:SetOrientation(fill.orientation)
	if direction == 'right' then
		absorb:SetReverseFill(fill.reverse)
		AttachSide(absorb, fill.start, healthTexture, fill.lead)
	else
		absorb:SetReverseFill(not fill.reverse)
		AttachSide(absorb, fill.lead, direction == 'left' and healthTexture or health, fill.lead)
	end
	if absorb.Excess then AnchorExcess(absorb.Excess, health, healthTexture, fill, direction == 'left') end
end

local function SetLengths(bars, length, isVertical)
	local function SetLength(bar)
		if isVertical then bar:SetHeight(length) else bar:SetWidth(length) end
	end
	SetLength(bars.Damage)
	SetLength(bars.Heal)
	if bars.Damage.Excess then SetLength(bars.Damage.Excess) end
end

local function Fit(bars)
	local health = bars.__owner.Health
	local isVertical = health:GetOrientation() == 'VERTICAL'
	SetLengths(bars, isVertical and health:GetHeight() or health:GetWidth(), isVertical)
end

function UnitFrames.FitAbsorbBars(frame, length, isVertical)
	SetLengths(frame.AbsorbBars, length, isVertical)
end

local function Fill(bar, maxHealth, amount)
	bar:SetMinMaxValues(0, maxHealth)
	bar:SetValue(amount)
	local excess = bar.Excess
	if not excess then return end
	excess:SetMinMaxValues(0, maxHealth)
	excess:SetValue(amount)
end
UnitFrames.FillAbsorb = Fill

local function Update(frame, unit, part)
	local bars = frame.AbsorbBars
	local damage, heal = bars.Damage, bars.Heal
	local fillDamage = part ~= HEAL and damage:IsShown()
	local fillHeal = part ~= DAMAGE and heal:IsShown()
	if not fillDamage and not fillHeal then return end

	local values = bars.values
	UnitGetDetailedHealPrediction(unit, 'player', values)
	local maxHealth = values:GetMaximumHealth()
	if fillDamage then
		local amount, isClamped = values:GetDamageAbsorbs()
		Fill(damage, maxHealth, amount)
		if bars.Overflow then bars.Overflow:SetAlphaFromBoolean(isClamped, 1, 0) end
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

local function OnShield(frame, event, unit)
	if frame.__unit == unit then Mark(frame, SHIELD_EVENTS[event]) end
end

local function OnHealth(frame, _, unit)
	if frame.__unit == unit then Mark(frame, DAMAGE) end
end

-- only the "shield is bigger than missing health" mark needs every health tick
function UnitFrames.SetAbsorbOverflow(frame, shown)
	local bars = frame.AbsorbBars
	bars.Overflow:SetShown(shown)
	bars.damageClamp = shown and MISSING_HEALTH or DAMAGE_CLAMP.MaximumHealth
	bars.values:SetDamageAbsorbClampMode(bars.damageClamp)
	if frame:IsElementPaused('AbsorbBars') then return end
	if shown then
		frame:RegisterEvent('UNIT_HEALTH', OnHealth)
	else
		frame:UnregisterEvent('UNIT_HEALTH', OnHealth)
	end
end

local function Refresh(frame, event, unit)
	if event ~= 'OnUpdate' then Fit(frame.AbsorbBars) end
	if frame.__unit == unit then Update(frame, unit, BOTH) end
end

local function ForceUpdate(bars)
	Refresh(bars.__owner, 'ForceUpdate', bars.__owner.__unit)
end

local function CreateValues(frame, bars)
	bars.values = CreateUnitHealPredictionCalculator()
	bars.values:SetDamageAbsorbClampMode(bars.damageClamp or DAMAGE_CLAMP.MaximumHealth)
	bars.values:SetHealAbsorbClampMode(Enum.UnitHealAbsorbClampMode.MaximumHealth)
	frame.Health:HookScript('OnSizeChanged', function() Fit(bars) end)
end

local function Enable(frame)
	local bars = frame.AbsorbBars
	if not bars then return end
	bars.__owner = frame
	bars.ForceUpdate = ForceUpdate
	if not bars.values then CreateValues(frame, bars) end
	for event in pairs(SHIELD_EVENTS) do frame:RegisterEvent(event, OnShield) end
	if bars.damageClamp == MISSING_HEALTH then frame:RegisterEvent('UNIT_HEALTH', OnHealth) end
	return true
end

local function Disable(frame)
	if not frame.AbsorbBars then return end
	for event in pairs(SHIELD_EVENTS) do frame:UnregisterEvent(event, OnShield) end
	frame:UnregisterEvent('UNIT_HEALTH', OnHealth)
end

BUI.oUF:AddElement('AbsorbBars', Refresh, Enable, Disable)
