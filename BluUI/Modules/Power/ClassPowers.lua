local _, BUI = ...

local ClassPowers = {}
BUI.ClassPowers = ClassPowers

local PowerType = Enum.PowerType
local BALANCE = 102
-- the game says mana for these two
local SPEC_POWER = {
	[258] = PowerType.Insanity,
	[262] = PowerType.Maelstrom,
}
-- protection, retribution, enhancement, warlocks, fire and frost mages, devastation and augmentation
-- they all have mana and none of them ever look at it
local NEVER_WATCH_MANA = {
	[66] = true, [70] = true, [263] = true,
	[265] = true, [266] = true, [267] = true,
	[63] = true, [64] = true,
	[1467] = true, [1473] = true,
}
local CAT, BEAR, TRAVEL, MOONKIN = 1, 5, 3, 31
-- travel, swim and both flight forms are one, so are all the moonkin looks
local FORMS = {
	[1] = CAT, [5] = BEAR,
	[3] = TRAVEL, [4] = TRAVEL, [27] = TRAVEL, [29] = TRAVEL,
	[31] = MOONKIN, [32] = MOONKIN, [33] = MOONKIN, [34] = MOONKIN, [35] = MOONKIN,
}

local _, playerClass = UnitClass('player')
local isDruid = playerClass == 'DRUID'
local specID

-- LunarPower turns into LUNAR_POWER, that's how the events spell it
local TOKENS = {}
for name, powerType in pairs(PowerType) do
	TOKENS[powerType] = name:gsub('(%l)(%u)', '%1_%2'):upper()
end

function ClassPowers.PowerToken(powerType) return TOKENS[powerType] end
function ClassPowers.IsDruid() return isDruid end

-- comes back empty or 0 while logging in, keep the last one
function ClassPowers.UpdateSpecID()
	local current = PlayerUtil.GetCurrentSpecID()
	if current and current > 0 then specID = current end
	return specID
end

function ClassPowers.GetSpecID()
	return specID or ClassPowers.UpdateSpecID()
end

function ClassPowers.IsBalance() return ClassPowers.GetSpecID() == BALANCE end

function ClassPowers.IsInCatForm()
	return isDruid and GetShapeshiftFormID() == CAT
end

-- what the druid picked for the form they're in
function ClassPowers.FormPick(picks)
	if not isDruid or GetNumShapeshiftForms() == 0 then return nil end
	return picks[FORMS[GetShapeshiftFormID()] or 0]
end

function ClassPowers.GetDruidAutoPowerForForm(formID)
	local form = FORMS[formID]
	if form == CAT then return PowerType.Energy end
	if form == BEAR then return PowerType.Rage end
	return ClassPowers.IsBalance() and PowerType.LunarPower or PowerType.Mana
end

local function DruidPower()
	local pick = ClassPowers.FormPick(BUI.Power.GetPrimaryDB().formPowerOverrides)
	if type(pick) == 'number' then return pick end
	if GetNumShapeshiftForms() > 0 then return ClassPowers.GetDruidAutoPowerForForm(GetShapeshiftFormID()) end

	-- forms aren't loaded yet
	local powerType = UnitPowerType('player')
	return powerType == PowerType.LunarPower and not ClassPowers.IsBalance() and PowerType.Mana or powerType
end

function ClassPowers.GetAutoPowerType()
	if isDruid then return DruidPower() end
	return SPEC_POWER[ClassPowers.GetSpecID()] or (UnitPowerType('player'))
end

function ClassPowers.GetPrimaryPowerType()
	local source = BUI.Power.GetPrimaryDB().source
	return type(source) == 'number' and source or ClassPowers.GetAutoPowerType()
end

-- automatic has nothing to show, picking mana by hand still does
function ClassPowers.SkipsMana()
	return NEVER_WATCH_MANA[ClassPowers.GetSpecID()] == true
end

function ClassPowers.IsPrimaryOff()
	local source = BUI.Power.GetPrimaryDB().source
	return source == 'none' or not source and ClassPowers.SkipsMana()
end

function ClassPowers.IsPrimaryHiddenForForm()
	return ClassPowers.FormPick(BUI.Power.GetPrimaryDB().formPowerOverrides) == 'none'
end
