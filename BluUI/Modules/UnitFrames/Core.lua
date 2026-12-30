local _, BUI = ...

local Pixel = BUI.Pixel
local Motion = BUI.BUILibClient.Motion
local IsSecret = BUI.Tools.IsSecretValue
local SetColorTex = BUI.Tools.SetColorTex

local UnitFrames = {}
BUI.UnitFrames = UnitFrames

-- target of target goes last, it usually hangs off one of the others
UnitFrames.SINGLES = { 'player', 'target', 'focus', 'pet', 'targettarget' }
UnitFrames.AURA_UNITS = { player = true, target = true, targettarget = true, focus = true, boss = true }

local BOSS_COUNT = 5
local PLACEMENT_HOLD_SECONDS = 5
local OPACITY_FADE_SECONDS = 0.3
local OUTLINE = { thickness = 2, aggroLevel = 15, mouseoverLevel = 16, targetLevel = 17 }
local REACTION = { friendly = { 0.2, 0.8, 0.2 }, neutral = { 0.8, 0.8, 0.2 }, hostile = { 0.8, 0.2, 0.2 } }

local FILLS = {
	RIGHT = { orientation = 'HORIZONTAL', reverse = false, start = 'LEFT', lead = 'RIGHT' },
	LEFT = { orientation = 'HORIZONTAL', reverse = true, start = 'RIGHT', lead = 'LEFT' },
	UP = { orientation = 'VERTICAL', reverse = false, start = 'BOTTOM', lead = 'TOP' },
	DOWN = { orientation = 'VERTICAL', reverse = true, start = 'TOP', lead = 'BOTTOM' },
}

UnitFrames.SIDE_CORNERS = {
	LEFT = { 'TOPLEFT', 'BOTTOMLEFT' },
	RIGHT = { 'TOPRIGHT', 'BOTTOMRIGHT' },
	TOP = { 'TOPLEFT', 'TOPRIGHT' },
	BOTTOM = { 'BOTTOMLEFT', 'BOTTOMRIGHT' },
}

function UnitFrames.FillDirection(key)
	return FILLS[key] or FILLS.RIGHT
end

function UnitFrames.AttachSide(region, side, target, targetSide)
	local from, to = UnitFrames.SIDE_CORNERS[side], UnitFrames.SIDE_CORNERS[targetSide]
	region:SetPoint(from[1], target, to[1])
	region:SetPoint(from[2], target, to[2])
end

function UnitFrames.GetSettings()
	return BUI.GetDB().unitFrames
end

function UnitFrames.GetUnitSettings(unitType)
	return UnitFrames.GetSettings()[unitType]
end

-- a unit without its own text setting uses the shared one
function UnitFrames.TextSetting(unitSettings, key)
	local value = unitSettings[key]
	if value == nil then return UnitFrames.GetSettings()[key] end
	return value
end

function UnitFrames.GetTexture()
	return BUI.Tools.ResolveBarTexture(UnitFrames.GetSettings().texture)
end

function UnitFrames.GetFont()
	return BUI.GetFontByName(UnitFrames.GetSettings().font)
end

function UnitFrames.GetBarSmoothing()
	local smoothing = Enum.StatusBarInterpolation
	return BUI.GetDB().general.smoothBars and smoothing.ExponentialEaseOut or smoothing.Immediate
end

function UnitFrames.EachBoss(Action)
	for index = 1, BOSS_COUNT do
		local frame = UnitFrames['boss' .. index]
		if frame then Action(frame, index) end
	end
end

local function EachSingle(Action)
	for _, unitType in ipairs(UnitFrames.SINGLES) do
		local frame = UnitFrames[unitType]
		if frame then Action(frame, unitType) end
	end
end

function UnitFrames.ApplyClickToTarget()
	local action = UnitFrames.GetSettings().clickToTarget and 'target' or nil
	BUI.Events:AfterCombat(function()
		for _, frame in ipairs(BUI.oUF.objects) do
			if frame.style == 'BluUI' then frame:SetAttribute('*type1', action) end
		end
	end, 'UF.ClickToTarget')
end

function UnitFrames.ReactionColor(unitSettings, reaction)
	local key = reaction >= 5 and 'friendlyNameColor' or reaction >= 4 and 'neutralNameColor' or 'hostileNameColor'
	return unpack(unitSettings[key], 1, 3)
end

function UnitFrames.GetHealthColor(unit, settings)
	if unit == 'pet' then return unpack(settings.petHealthColor, 1, 4) end
	if settings.classColorHealth then
		if UnitIsPlayer(unit) then
			local red, green, blue = BUI.Tools.GetUnitClassColor(unit)
			if red then return red, green, blue, 1 end
		end
		local reaction = UnitReaction(unit, 'player')
		if reaction then
			local color = reaction >= 5 and REACTION.friendly or reaction >= 4 and REACTION.neutral or REACTION.hostile
			return color[1], color[2], color[3], 1
		end
	end
	return unpack(settings.healthColor, 1, 4)
end

function UnitFrames.GetPowerColor(unit, settings, unitSettings)
	if unit == 'pet' then return unpack(settings.petPowerColor, 1, 4) end
	if settings.useClassColorPowerBar then
		local red, green, blue
		if UnitIsPlayer(unit) then
			red, green, blue = BUI.Tools.GetUnitClassColor(unit)
		else
			local reaction = UnitReaction(unit, 'player')
			if reaction then red, green, blue = UnitFrames.ReactionColor(unitSettings, reaction) end
		end
		if red then return red, green, blue, 1 end
	end
	if settings.classColorPower then
		local powerType, powerToken = UnitPowerType(unit)
		local color = PowerBarColor[powerToken or powerType]
		if color then return color.r, color.g, color.b, 1 end
	end
	return unpack(settings.powerColor, 1, 4)
end

function UnitFrames.GetNameColor(unit, unitSettings)
	if unitSettings.classColorName and unit ~= 'pet' then
		if UnitIsPlayer(unit) then
			local red, green, blue = BUI.Tools.GetUnitClassColor(unit)
			if red then return red, green, blue end
		end
		local reaction = UnitReaction(unit, 'player')
		if reaction then return UnitFrames.ReactionColor(unitSettings, reaction) end
	end
	return unpack(UnitFrames.GetSettings().nameColor, 1, 3)
end

-- cooldown rows get wider without moving, so their own numbers count too
local SHAPE_FIELDS = {
	'_topEdgeOffset', '_bottomEdgeOffset', '_row1CenterOffsetX', '_topRowCenterOffsetX', '_bottomRowCenterOffsetX',
	'_topRowW', '_bottomRowW', '_row1W', '_layoutW', '_castbarIconWidth', '_cachedScaledH',
}
local SHAPE_START = 6
local shape = {}

function UnitFrames.AnchorGeometryChanged(holder, target, extra)
	wipe(shape)
	shape[1], shape[2] = target, extra
	if target then
		shape[3], shape[4] = target:GetLeft(), target:GetBottom()
		shape[5], shape[6] = target:GetSize()
		for index, field in ipairs(SHAPE_FIELDS) do shape[SHAPE_START + index] = target[field] end
	end

	local last = holder.anchorShape
	if not last then
		last = {}
		holder.anchorShape = last
	end
	local changed = false
	for index = 1, SHAPE_START + #SHAPE_FIELDS do
		if last[index] ~= shape[index] then
			last[index] = shape[index]
			changed = true
		end
	end
	return changed
end

-- anchors are still loading at login, so frames sit where they were last time for a few seconds
local holdUntil = math.huge
local heldPlacements

local function PlacementStamp(unitSettings)
	local screenWidth, screenHeight = GetPhysicalScreenSize()
	return strjoin('|', tostringall(BUI.db:GetCurrentProfile(), unitSettings.anchorFrame, unitSettings.anchorPoint,
		unitSettings.anchorOffsetX, unitSettings.anchorOffsetY, screenWidth, screenHeight, UIParent:GetScale()))
end

local function HeldPlacement(unitType, unitSettings)
	if not heldPlacements or GetTime() >= holdUntil then return end
	local held = heldPlacements[unitType]
	if held and held.stamp == PlacementStamp(unitSettings) then return held end
end

local function RememberPlacement(frame, unitSettings)
	if GetTime() < holdUntil then return end
	local intent = frame._pixelIntent
	if not intent or intent.relativeTo ~= UIParent then
		frame.goodPlacement = nil
		return
	end
	frame.goodPlacement = {
		stamp = PlacementStamp(unitSettings),
		point = intent.point,
		relativePoint = intent.relativePoint,
		x = intent.x,
		y = intent.y,
		width = unitSettings.matchAnchorWidth and frame:GetWidth() or nil,
	}
end

local function EndPlacementHold()
	EachSingle(function(frame) frame.anchorShape = nil end)
	UnitFrames.RefreshAnchoredFrames()
end

local function SavePlacements()
	local char, buildKey = BUI.db.char, BUI.CDM.GetBuildKey()
	char.unitFramePlacement = char.unitFramePlacement or {}
	local saved = char.unitFramePlacement[buildKey] or {}
	char.unitFramePlacement[buildKey] = saved
	EachSingle(function(frame, unitType) saved[unitType] = frame.goodPlacement or saved[unitType] end)
end

function UnitFrames.HoldPlacements()
	local store = BUI.db.char.unitFramePlacement
	heldPlacements = store and store[BUI.CDM.GetBuildKey()]
	BUI.Events:Once('PLAYER_ENTERING_WORLD', 'UF.PlacementHold', function()
		holdUntil = GetTime() + PLACEMENT_HOLD_SECONDS
		C_Timer.After(PLACEMENT_HOLD_SECONDS + 0.1, EndPlacementHold)
	end)
	BUI.Events:Register('PLAYER_LOGOUT', 'UF.PlacementHold', SavePlacements)
end

local function PlaceHeld(frame, held)
	frame:ClearAllPoints()
	BUI.Anchor.PlaceOnPixels(frame, held.point, UIParent, held.relativePoint, held.x, held.y)
	if held.width then frame:SetWidth(held.width) end
	frame._isAnchored = true
	frame.anchorShape = nil
	frame.goodPlacement = held
end

local function PlaceOnAnchor(frame, unitSettings)
	local held = unitSettings.anchorFrame ~= '' and HeldPlacement(frame.unitType, unitSettings)
	if held then
		PlaceHeld(frame, held)
		return true
	end

	local target = BUI.ResolveAnchorFrame(unitSettings.anchorFrame)
	UnitFrames.AnchorGeometryChanged(frame, target, BUI.Anchor.GetAnchorHeight(unitSettings))
	if not target then return false end

	local anchor = {
		anchorFrame = unitSettings.anchorFrame,
		anchorPoint = unitSettings.anchorPoint,
		anchorOffsetX = unitSettings.anchorOffsetX,
		anchorOffsetY = unitSettings.anchorOffsetY,
		matchAnchorWidth = unitSettings.matchAnchorWidth,
		horizontalMode = true,
		scaleOffsets = true,
	}
	BUI.Anchor.ApplyPosition(frame, anchor)
	local width = BUI.Anchor.GetAnchorWidth(frame, anchor)
	if width then frame:SetWidth(width) end
	RememberPlacement(frame, unitSettings)
	return true
end

local function BossOffset(unitSettings, index)
	local castbar = BUI.CastBar.GetSettings('boss')
	local castbarHeight = castbar.enabled and castbar.height + 1 or 0
	local offset = (index - 1) * (unitSettings.height + castbarHeight + unitSettings.spacing)
	return unitSettings.growthDirection == 'UP' and offset or -offset
end

function UnitFrames.ApplyPosition(frame)
	local unitSettings = UnitFrames.GetUnitSettings(frame.unitType)
	if not frame.bossIndex and PlaceOnAnchor(frame, unitSettings) then return end
	frame._anchorTarget = nil

	local position = unitSettings.position
	local x, y = position.x, position.y
	if frame.bossIndex then y = y + BossOffset(unitSettings, frame.bossIndex) end

	if position.point == 'CENTER' and position.relPoint == 'CENTER' then
		BUI.Anchor.SetCentered(frame, Pixel.Scale(x), Pixel.Scale(y))
	else
		frame:ClearAllPoints()
		BUI.Anchor.PlaceOnPixels(frame, position.point, UIParent, position.relPoint, Pixel.Scale(x), Pixel.Scale(y))
	end
end

-- visibility fade and range fade share one alpha
function UnitFrames.PaintOpacity(frame)
	local alpha = (frame.opacity or 1) * (frame.rangeAlpha or 1)
	frame:SetAlpha(alpha)
	-- models don't fade along with their frame
	if frame.Portrait then frame.Portrait.Model:SetModelAlpha(alpha) end
end

function UnitFrames.ApplyFrameOpacity(frame, opacity)
	frame.opacity = opacity
	UnitFrames.PaintOpacity(frame)
end

Motion.RegisterProperty('ufOpacity', function(frame) return frame.opacity or 1 end, UnitFrames.ApplyFrameOpacity)

BUI.Visibility.Register('UnitFrames', function(instant)
	local opacity = BUI.Visibility.GetContextualOpacity('UnitFrames') / 100
	local duration = instant and 0 or OPACITY_FADE_SECONDS
	local function Fade(frame) Motion.To(frame, 'ufOpacity', opacity, duration) end
	EachSingle(Fade)
	UnitFrames.EachBoss(Fade)
end, true)

function UnitFrames.BorderColor(unitType, inCombat)
	local settings, unitSettings = UnitFrames.GetSettings(), UnitFrames.GetUnitSettings(unitType)
	if unitSettings.combatBorder and inCombat then return unpack(unitSettings.combatBorderColor, 1, 4) end
	return unpack(unitType == 'pet' and settings.petBorderColor or settings.borderColor, 1, 4)
end

local function UpdateAggroOutline(frame, unitType, inCombat)
	local unitSettings = UnitFrames.GetUnitSettings(unitType)
	local outline = frame.AggroOutline
	if not unitSettings.aggroBorder then
		if outline then outline:Empty() end
		return
	end
	if not outline then
		outline = BUI.Tools.AggroOutline(frame, OUTLINE.aggroLevel)
		frame.AggroOutline = outline
	end
	local red, green, blue, alpha = unpack(unitSettings.aggroBorderColor, 1, 4)
	outline:SetLook(red, green, blue, alpha, OUTLINE.thickness)
	if inCombat then
		outline:TrackThreat(frame.unit or unitType)
	else
		outline:Empty()
	end
end

local inCombat = false

local PaintCombatBorders = BUI.Dispatcher.New(function()
	EachSingle(function(frame, unitType)
		local red, green, blue, alpha = UnitFrames.BorderColor(unitType, inCombat)
		Pixel.SetBorderColor(frame, red, green, blue, alpha)
		SetColorTex(frame.PowerBorder, red, green, blue, alpha)
		UpdateAggroOutline(frame, unitType, inCombat)
	end)
	if not inCombat then UnitFrames.RefreshAnchoredFrames() end
end)

local function OnCombatChanged(event)
	inCombat = event == 'PLAYER_REGEN_DISABLED'
	PaintCombatBorders()
end

BUI.Events:Register('PLAYER_REGEN_DISABLED', 'UF.CombatBorder', OnCombatChanged)
BUI.Events:Register('PLAYER_REGEN_ENABLED', 'UF.CombatBorder', OnCombatChanged)
BUI.Events:RegisterUnit('UNIT_THREAT_SITUATION_UPDATE', 'player', 'UF.CombatBorder', function()
	local outline = UnitFrames.player and UnitFrames.player.AggroOutline
	if outline and InCombatLockdown() and UnitFrames.GetUnitSettings('player').aggroBorder then outline:TrackThreat('player') end
end)

local function BossOutline(frame, key, enabled, color, level)
	local outline = frame[key]
	if not enabled then
		if outline then outline:Hide() end
		return
	end
	if not outline then
		outline = BUI.Tools.OutlineFrame(frame, level)
		frame[key] = outline
	end
	Pixel.SetTemplate(outline, 0, 0, 0, 0, color[1], color[2], color[3], color[4], OUTLINE.thickness)
	outline:Show()
end

function UnitFrames.UpdateBossTarget(frame)
	local outline = frame.TargetOutline
	if not outline or not outline:IsShown() then return end
	if frame.unit then
		outline:SetAlphaFromBoolean(UnitIsUnit('target', frame.unit), 1, 0)
	else
		outline:SetAlpha(0)
	end
end

function UnitFrames.UpdateBossMouseover(frame)
	if frame.MouseoverOutline then frame.MouseoverOutline:SetAlpha(frame.hovered and 1 or 0) end
end

function UnitFrames.ApplyBossOutlines(frame)
	local unitSettings = UnitFrames.GetUnitSettings('boss')
	BossOutline(frame, 'TargetOutline', unitSettings.targetBorder, unitSettings.targetBorderColor, OUTLINE.targetLevel)
	BossOutline(frame, 'MouseoverOutline', unitSettings.mouseoverBorder, unitSettings.mouseoverBorderColor, OUTLINE.mouseoverLevel)
	UnitFrames.UpdateBossTarget(frame)
	UnitFrames.UpdateBossMouseover(frame)
end

BUI.Events:Register('PLAYER_TARGET_CHANGED', 'UF.BossTarget', function() UnitFrames.EachBoss(UnitFrames.UpdateBossTarget) end)

local function IsNewBoss(frame)
	local guid = UnitGUID(frame.unit)
	if guid == nil or IsSecret(guid) then
		frame.bossGUID = nil
		return true
	end
	local changed = guid ~= frame.bossGUID
	frame.bossGUID = guid
	return changed
end

-- bosses swap mid fight and the frame never hides, so nobody tells it
local RefreshBosses = BUI.Dispatcher.New(function()
	UnitFrames.EachBoss(function(frame)
		if not frame.unit or not frame:IsEnabled() then return end
		if not UnitExists(frame.unit) then
			frame.bossGUID = nil
		elseif IsNewBoss(frame) then
			UnitFrames.RebindAuras(frame)
			if frame:IsVisible() then frame:UpdateAllElements('INSTANCE_ENCOUNTER_ENGAGE_UNIT') end
		end
	end)
end)

BUI.Events:Register('INSTANCE_ENCOUNTER_ENGAGE_UNIT', 'UF.BossEngage', RefreshBosses)
