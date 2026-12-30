local _, BUI = ...

local Events = BUI.Events
local Pixel = BUI.Pixel

local Crosshair = {}
BUI.Crosshair = Crosshair

local EVENT_KEY = 'Crosshair'
local MELEE_YARDS = 8
-- for a spec with no harmful spell to measure with
local FALLBACK_YARDS = 40
local MAX_YARDS = 60

Crosshair.MELEE_SPEC_IDS = {
	[250] = true, [251] = true, [252] = true,
	[577] = true, [581] = true,
	[103] = true, [104] = true,
	[255] = true,
	[268] = true, [269] = true,
	[66] = true, [70] = true,
	[259] = true, [260] = true, [261] = true,
	[263] = true,
	[71] = true, [72] = true, [73] = true,
}

-- what you can pick, on the page and in edit mode
Crosshair.STYLES = {
	{ value = 'cross', text = 'Cross' },
	{ value = 'dot', text = 'Dot' },
}

local frame
local lines = {}
local previewing = false
local inCombat = false
local rangeLimit, paintedNear

local function GetDB() return BUI.GetDB().crosshair end

local function IsMelee()
	return Crosshair.MELEE_SPEC_IDS[PlayerUtil.GetCurrentSpecID()] == true
end

-- the longest range we can check
local function FindLimit()
	if IsMelee() then return MELEE_YARDS end
	local longest = 0
	for range in LibStub('LibRangeCheck-3.0'):GetHarmCheckersNoItems() do
		if range <= MAX_YARDS then longest = math.max(longest, range) end
	end
	return longest > 0 and longest or FALLBACK_YARDS
end

-- the range check library calls this too when its list changes
local function ForgetLimit()
	rangeLimit = nil
end

function Crosshair.RangeLabel()
	return IsMelee() and 'melee' or ('%d yd'):format(FindLimit())
end

-- only true when we know for sure
local function IsTargetNear()
	local _, farthest = BUI.Range.SpellBracket('target')
	if not farthest then return false end
	rangeLimit = rangeLimit or FindLimit()
	return farthest <= rangeLimit
end

local function Paint()
	if not frame:IsShown() then return end
	local db = GetDB()
	local red, green, blue = db.colorR, db.colorG, db.colorB
	if db.rangeIndicator then
		local near = IsTargetNear()
		if near == paintedNear then return end
		paintedNear = near
		red, green, blue = unpack(near and db.inRangeColor or db.outOfRangeColor)
	end
	for _, line in ipairs(lines) do
		line:SetColorTexture(red, green, blue, db.alpha)
		line.shadow:SetColorTexture(0, 0, 0, db.alpha)
	end
end

local function AllowsSpec()
	local specs = GetDB().specs
	if not specs then return true end
	local spec = PlayerUtil.GetCurrentSpecID()
	if not spec then return next(specs) ~= nil end
	return specs[spec] == true
end

local function ShouldShow()
	if previewing then return true end
	local db = GetDB()
	if db.hideOutOfCombat and not inCombat then return false end
	if db.hideInTown and BUI.Tools.IsInTown() then return false end
	return AllowsSpec()
end

local function WatchRange()
	BUI.Scheduler.SetUpdateEnabled(EVENT_KEY, GetDB().rangeIndicator and frame:IsShown() and UnitExists('target'))
end

local function Update()
	frame:SetShown(ShouldShow())
	Paint()
	WatchRange()
end

local function OnCombat(event)
	inCombat = event == 'PLAYER_REGEN_DISABLED'
	Update()
end

local function OnTarget()
	Paint()
	WatchRange()
end

local function OnSpec()
	ForgetLimit()
	Update()
end

local function Build()
	if frame then return end
	frame = CreateFrame('Frame', 'BUI_Crosshair', UIParent)
	frame:SetFrameStrata('BACKGROUND')
	frame:SetFrameLevel(1)
	for index = 1, 4 do
		lines[index] = frame:CreateTexture(nil, 'ARTWORK')
		lines[index].shadow = frame:CreateTexture(nil, 'BACKGROUND')
	end
	BUI.Scheduler.RegisterUpdate(EVENT_KEY, Paint, 0.1, false)
	local ranges = LibStub('LibRangeCheck-3.0')
	ranges.RegisterCallback(Crosshair, ranges.CHECKERS_CHANGED, ForgetLimit)
	Pixel.OnScaleChange(EVENT_KEY, Crosshair.Refresh)
end

local function Place(line, width, height, point, x, y)
	line:SetSize(width, height)
	line:SetPoint(point, frame, 'CENTER', x, y)
	line:Show()

	local edge = Pixel.PixelSize(1)
	line.shadow:SetSize(width + edge * 2, height + edge * 2)
	line.shadow:SetPoint('CENTER', line)
	line.shadow:Show()
end

local function Style()
	local db = GetDB()
	local size, thickness, gap = Pixel.Scale(db.size), Pixel.Scale(db.thickness), Pixel.Scale(db.gap)
	frame:SetSize(size * 2, size * 2)
	frame:ClearAllPoints()
	frame:SetPoint('CENTER', UIParent, 'CENTER', Pixel.Scale(db.offsetX), Pixel.Scale(db.offsetY))
	for _, line in ipairs(lines) do
		line:ClearAllPoints()
		line:Hide()
		line.shadow:Hide()
	end

	if db.style == 'dot' then
		Place(lines[1], thickness * 2, thickness * 2, 'CENTER', 0, 0)
	elseif gap > 0 then
		local length = Pixel.Snap((size * 2 - gap) / 2)
		local half = Pixel.PixelSize(gap / 2)
		Place(lines[1], length, thickness, 'RIGHT', -half, 0)
		Place(lines[2], length, thickness, 'LEFT', half, 0)
		Place(lines[3], thickness, length, 'BOTTOM', 0, half)
		Place(lines[4], thickness, length, 'TOP', 0, -half)
	else
		Place(lines[1], size * 2, thickness, 'CENTER', 0, 0)
		Place(lines[3], thickness, size * 2, 'CENTER', 0, 0)
	end
end

function Crosshair.Disable()
	previewing = false
	Events:UnregisterAll(EVENT_KEY)
	BUI.Scheduler.SetUpdateEnabled(EVENT_KEY, false)
	if frame then frame:Hide() end
end

function Crosshair.Refresh()
	if not GetDB().enabled and not previewing then return Crosshair.Disable() end

	Build()
	Style()
	inCombat = InCombatLockdown()
	Events:Register('PLAYER_REGEN_DISABLED', EVENT_KEY, OnCombat)
	Events:Register('PLAYER_REGEN_ENABLED', EVENT_KEY, OnCombat)
	Events:Register('PLAYER_UPDATE_RESTING', EVENT_KEY, Update)
	Events:Register('ZONE_CHANGED_NEW_AREA', EVENT_KEY, Update)
	Events:Register('PLAYER_TARGET_CHANGED', EVENT_KEY, OnTarget)
	Events:Register('SPELLS_CHANGED', EVENT_KEY, ForgetLimit)
	Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', EVENT_KEY, OnSpec)
	ForgetLimit()
	paintedNear = nil
	Update()
end

function Crosshair.SetPreview(on)
	if on == previewing then return end
	previewing = on
	Crosshair.Refresh()
end

function Crosshair.IsPreviewing() return previewing end

BUI.Auras.Add('crosshair', Crosshair)
