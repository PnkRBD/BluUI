local _, BUI = ...

local oUF = BUI.oUF
local UnitFrames = BUI.UnitFrames
local Pixel = BUI.Pixel
local SetColorTex = BUI.Tools.SetColorTex

local UnitExists = UnitExists
local UnitHealth = UnitHealth
local UnitHealthMax = UnitHealthMax
local UnitIsConnected = UnitIsConnected
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local IsSecret = BUI.Tools.IsSecretValue

local OVERFLOW_WIDTH = 6
local LEVELS = { text = 20, icons = 50 }
local LEADER_ATLAS = 'UI-HUD-UnitFrame-Player-Group-LeaderIcon'
local PORTRAIT_TURN = math.rad(30)
local ASSISTANT_ATLAS = 'UI-HUD-UnitFrame-Party-PortraitOn-Icon-Assist'
local HEALTH_VALUE_EVENTS = { UNIT_HEALTH = true, UNIT_MAXHEALTH = true }
local POWER_VALUE_EVENTS = { UNIT_POWER_FREQUENT = true, UNIT_MAXPOWER = true }

-- the raid page owns the dead color, everybody else borrows it
local function DeadColor(frame)
	if frame.lifeState ~= 'dead' and frame.lifeState ~= 'ghost' then return end
	local raid = BUI.GroupFrames.GetDB().raid
	return raid.deadBackground and raid.deadBackgroundColor or nil
end

local function UpdateHealthColor(frame, event, unit)
	if HEALTH_VALUE_EVENTS[event] or not unit or frame.unit ~= unit then return end
	local deadColor = DeadColor(frame)
	if deadColor then
		frame.Health:SetStatusBarColor(unpack(deadColor, 1, 4))
		return
	end

	local settings = UnitFrames.GetSettings()
	local red, green, blue
	if unit ~= 'player' and not UnitIsConnected(unit) then
		red, green, blue = frame.colors.disconnected:GetRGB()
	else
		red, green, blue = UnitFrames.GetHealthColor(unit, settings)
	end
	frame.Health:SetStatusBarColor(red, green, blue, settings.transparentHealth and settings.healthBarAlpha or 1)
end

local function UpdatePowerColor(frame, event, unit)
	if POWER_VALUE_EVENTS[event] or frame.__unit ~= unit then return end
	local settings = UnitFrames.GetSettings()
	if settings.classColorPower and not settings.useClassColorPowerBar then
		local colors = frame.colors.power
		local powerType, powerToken, customRed = UnitPowerType(unit)
		-- unknown power with its own color, GetPowerColor deals with it
		if colors[powerToken] or not customRed then
			local color = colors[powerToken] or colors[powerType] or colors.MANA
			frame.Power:SetStatusBarColor(color:GetRGB())
			return
		end
	end
	frame.Power:SetStatusBarColor(UnitFrames.GetPowerColor(unit, settings, UnitFrames.GetUnitSettings(frame.unitType)))
end

local function ReadLifeState(unit)
	if not unit or not UnitExists(unit) then return end
	if not UnitIsConnected(unit) then return 'offline' end
	if UnitIsGhost(unit) then return 'ghost' end
	if UnitIsDead(unit) then return 'dead' end
end

local function PaintDeadBackground(frame)
	if frame.frozen then return end
	local deadColor = DeadColor(frame)
	if not deadColor and not frame.deadPainted then return end
	frame.deadPainted = deadColor ~= nil

	local settings = UnitFrames.GetSettings()
	local color = deadColor or frame.unitType == 'pet' and settings.petBgColor or settings.bgColor
	SetColorTex(frame.FrameBG, color[1], color[2], color[3], settings.transparentHealth and 0 or color[4])
	SetColorTex(frame.Health.Deficit, unpack(deadColor or settings.bgColor, 1, 4))
	UpdateHealthColor(frame, nil, frame.unit)
end

local function ApplyLifeVisuals(frame)
	local unitSettings = UnitFrames.GetUnitSettings(frame.unitType)
	frame.StatusText:SetShown(unitSettings.showStatusText)
	-- "Dead" says it, no need for 0% next to it
	frame.HealthText:SetShown(unitSettings.showHealthText and not frame.lifeState)
	PaintDeadBackground(frame)
end

function UnitFrames.RefreshLifeVisuals()
	for _, frame in ipairs(oUF.objects) do
		if frame.style == 'BluUI' and not frame.frozen then ApplyLifeVisuals(frame) end
	end
end

local function UpdateLifeState(frame, unit)
	local state = ReadLifeState(unit)
	if state == frame.lifeState then return false end
	frame.lifeState = state
	ApplyLifeVisuals(frame)
	frame:UpdateTags()
	return true
end

local function UpdateHealthValue(frame, event, unit)
	if not unit or frame.__unit ~= unit then return end
	local health = frame.Health
	if event ~= 'UNIT_HEALTH' or health.emptied then
		health.emptied = nil
		health:SetMinMaxValues(0, UnitHealthMax(unit))
	end
	health:SetValue(UnitIsConnected(unit) and UnitHealth(unit) or UnitHealthMax(unit), health.smoothing)

	-- dead means an empty bar, whatever the numbers say
	local isDead = UnitIsDeadOrGhost(unit)
	if isDead then
		health:SetMinMaxValues(0, 1)
		health:SetValue(0)
		health.emptied = true
	end
	if isDead or frame.lifeState then UpdateLifeState(frame, unit) end
end

local function OnUnitFlags(frame, event)
	if UpdateLifeState(frame, frame.unit) then
		frame.Health:ForceUpdate()
	else
		UpdateHealthColor(frame, event, frame.unit)
	end
end

local function AfterUpdate(frame, event)
	local unit = frame.unit
	if not unit or not UnitExists(unit) then return end
	if event == 'OnUpdate' then UnitFrames.RefreshEventlessAuras(frame) end
	frame.Name:SetTextColor(UnitFrames.GetNameColor(unit, UnitFrames.GetUnitSettings(frame.unitType)))
	UnitFrames.FollowDispelUnit(frame)
	if not UpdateLifeState(frame, unit) then ApplyLifeVisuals(frame) end
	UnitFrames.UpdateBossTarget(frame)
end

local function CreateHealth(frame)
	local health = CreateFrame('StatusBar', nil, frame)
	UnitFrames.StyleBar(health)
	health.UpdateColor = UpdateHealthColor
	health.Override = UpdateHealthValue
	frame.Health = health
	frame.FrameBG = frame:CreateTexture(nil, 'BACKGROUND', nil, -8)

	local deficit, filled = frame:CreateTexture(nil, 'ARTWORK', nil, -1), health:GetStatusBarTexture()
	deficit:SetPoint('TOPLEFT', filled, 'TOPRIGHT')
	deficit:SetPoint('BOTTOMLEFT', filled, 'BOTTOMRIGHT')
	deficit:SetPoint('RIGHT', health, 'RIGHT')
	health.Deficit = deficit
end

local function CreateAbsorbs(frame)
	local clip = CreateFrame('Frame', nil, frame.Health)
	clip:SetAllPoints(frame.Health)
	clip:SetClipsChildren(true)
	clip:SetFrameLevel(frame.Health:GetFrameLevel() + 1)

	local function Bar(levelOffset)
		local bar = CreateFrame('StatusBar', nil, clip)
		bar:SetFrameLevel(clip:GetFrameLevel() + levelOffset)
		return bar
	end
	frame.Absorb = Bar(1)
	frame.HealAbsorb = Bar(2)
	UnitFrames.AddAbsorbExcess(frame.Absorb)

	-- little mark at the end, the shield is bigger than what's missing
	local overflow = Bar(1)
	overflow:SetPoint('TOPRIGHT')
	overflow:SetPoint('BOTTOMRIGHT')
	overflow:SetWidth(Pixel.Scale(OVERFLOW_WIDTH))
	overflow:SetMinMaxValues(0, 1)
	overflow:SetValue(1)
	overflow:SetAlpha(0)
	frame.AbsorbBars = { Damage = frame.Absorb, Heal = frame.HealAbsorb, Overflow = overflow }
end

local function CreatePower(frame)
	local power = CreateFrame('StatusBar', nil, frame)
	UnitFrames.StyleBar(power)
	power.frequentUpdates = true
	power.UpdateColor = UpdatePowerColor
	frame.Power = power
	frame.PowerBG = frame:CreateTexture(nil, 'BACKGROUND', nil, -7)
	frame.PowerBG:SetAllPoints(power)

	frame.PowerBorderFrame = CreateFrame('Frame', nil, frame)
	frame.PowerBorderFrame:SetFrameLevel(power:GetFrameLevel() + 5)
	frame.PowerBorder = frame.PowerBorderFrame:CreateTexture(nil, 'OVERLAY', nil, 7)
	frame.PowerBorder:SetAllPoints()

	if frame.unitType ~= 'player' then return end
	power.prediction = BUI.PowerPrediction.Attach(power, {
		enabled = function() return UnitFrames.GetUnitSettings('player').powerPrediction end,
	})
end

local function CreateTexts(frame)
	local overlay = CreateFrame('Frame', nil, frame)
	overlay:SetFrameLevel(frame:GetFrameLevel() + LEVELS.text)
	overlay:EnableMouse(false)
	frame.TextOverlay = overlay
	for _, key in ipairs(UnitFrames.TAG_FIELDS) do frame[key] = overlay:CreateFontString(nil, 'OVERLAY') end
	frame.Name:SetWordWrap(false)
	frame.Name:SetNonSpaceWrap(false)
end

local function HideWhenMuted(icon)
	if icon.muted then icon:Hide() end
end

local function CreateIcons(frame)
	local overlay = CreateFrame('Frame', nil, frame)
	overlay:SetAllPoints(frame)
	overlay:SetFrameLevel(frame:GetFrameLevel() + LEVELS.icons)
	overlay:EnableMouse(false)

	local marker = overlay:CreateTexture(nil, 'OVERLAY', nil, 7)
	marker:SetTexture(BUI.C.RAID_ICON_TEXTURE)
	marker:Hide()
	marker.PostUpdate = HideWhenMuted
	frame.RaidTargetIndicator = marker

	local function GroupIcon(atlas, HasRank)
		local icon = overlay:CreateTexture(nil, 'OVERLAY', nil, 7)
		icon:SetAtlas(atlas)
		icon.Override = function() icon:SetShown(not icon.muted and HasRank(frame.unit)) end
		return icon
	end
	frame.LeaderIndicator = GroupIcon(LEADER_ATLAS, BUI.Tools.UnitLeadsGroup)
	frame.AssistantIndicator = GroupIcon(ASSISTANT_ATLAS, BUI.Tools.UnitAssistsGroup)
end

-- dungeons keep some units secret, asking for the model of one is an error
local function HasModel(unit)
	return UnitIsConnected(unit) and UnitIsVisible(unit) and not C_Secrets.ShouldUnitIdentityBeSecret(unit)
end

local function ShowModel(model, unit)
	model:ClearModel()
	model:SetPortraitZoom(1)
	model:SetPosition(0, 0, 0)
	model:SetUnit(unit)
end

local function UseCamera(model, index)
	model:SetCamera(index)
	model:MakeCurrentCameraCustom()
	local x, y, z = model:GetCameraPosition()
	local targetX, targetY, targetZ = model:GetCameraTarget()
	return math.sqrt((x - targetX) ^ 2 + (y - targetY) ^ 2 + (z - targetZ) ^ 2)
end

-- a model has one for the face and one for the whole body, in any order. the face one is closer
local function UseFaceCamera(model)
	local first, second = UseCamera(model, 0), UseCamera(model, 1)
	if second == 0 or first <= second then UseCamera(model, 0) end
end

-- every model has a portrait camera of its own, some see the left cheek and some the right one.
-- models can't be flipped, so ours always goes to the side that has them look at the middle
local function AimCamera(model)
	UseFaceCamera(model)
	local x, y, z = model:GetCameraPosition()
	local targetX, targetY, targetZ = model:GetCameraTarget()
	local ahead, across = x - targetX, y - targetY
	if across * model.side < 0 then targetY = -targetY end

	-- a few stare right at you, those get turned a bit
	local angle = math.max(math.abs(math.atan2(across, ahead)), PORTRAIT_TURN) * model.side
	local reach = math.sqrt(ahead ^ 2 + across ^ 2) * model.distance
	model:SetCameraTarget(targetX, targetY, targetZ)
	model:SetCameraPosition(
		targetX + math.cos(angle) * reach,
		targetY + math.sin(angle) * reach,
		targetZ + (z - targetZ) * model.distance
	)
end

-- the first way to stand is the calm one. in the others they lean over and the face leaves its spot
local function StandCalmly(model)
	model:SetAnimation(0, 0)
end

local function OnModelLoaded(model)
	StandCalmly(model)
	AimCamera(model)
end

local function ShowFace(face, unit, wantsClassIcon)
	local _, class = UnitClass(unit)
	if wantsClassIcon and UnitIsPlayer(unit) and not IsSecret(class) and class then
		face:SetAtlas('classicon-' .. class)
		return
	end
	-- the class icon leaves its own cut behind
	face:SetTexCoord(0, 1, 0, 1)
	SetPortraitTexture(face, unit, true)
end

function UnitFrames.PaintPortrait(frame, unit)
	local portrait, unitSettings = frame.Portrait, UnitFrames.GetUnitSettings(frame.unitType)
	local isBehind = unitSettings.portrait == 'behind'
	local showsModel = isBehind and HasModel(unit)
	portrait.Model:SetShown(showsModel)
	portrait.Face:SetShown(not showsModel)
	if showsModel then
		ShowModel(portrait.Model, unit)
		UnitFrames.PaintOpacity(frame)
	else
		ShowFace(portrait.Face, unit, unitSettings.portraitClassIcon and not isBehind)
	end
end

local function UpdatePortrait(frame, _, unit)
	if not unit or frame.__unit == unit then UnitFrames.PaintPortrait(frame, frame.__unit) end
end

function UnitFrames.CreatePortrait(frame)
	local portrait = CreateFrame('Frame', nil, frame)
	portrait:SetFrameLevel(frame.Health:GetFrameLevel() + 1)
	portrait:SetClipsChildren(true)

	portrait.Back = portrait:CreateTexture(nil, 'BACKGROUND')
	portrait.Back:SetAllPoints()
	portrait.Back:SetColorTexture(0, 0, 0)
	portrait.Face = portrait:CreateTexture(nil, 'ARTWORK')
	portrait.Model = CreateFrame('PlayerModel', nil, portrait)
	portrait.Model:SetFrameLevel(portrait:GetFrameLevel())
	portrait.Model.side = frame.unitType == 'player' and -1 or 1
	portrait.Model:SetScript('OnModelLoaded', OnModelLoaded)
	portrait.Model:SetScript('OnAnimFinished', StandCalmly)

	portrait.Override = UpdatePortrait
	-- previews get no events, and a model is gone once it was hidden
	portrait:SetScript('OnShow', function()
		if frame.frozen then UnitFrames.PaintPortrait(frame, 'player') end
	end)
	frame.Portrait = portrait
end

local function SetHovered(frame, hovered)
	frame.hovered = hovered
	UnitFrames.UpdateBossMouseover(frame)
end

local function WatchBoss(frame)
	-- RefreshBosses does this one, and only when the boss really changed
	frame:UnregisterEvent('INSTANCE_ENCOUNTER_ENGAGE_UNIT', frame.UpdateAllElements)
	frame:HookScript('OnEnter', function() SetHovered(frame, true) end)
	frame:HookScript('OnLeave', function() SetHovered(frame, false) end)
	frame:HookScript('OnHide', function() frame.bossGUID = nil end)
end

local function TooltipAnchor()
	return UnitFrames.GetSettings().showTooltips and UIParent or nil
end

-- just the pieces, ApplySettings sizes and colors them right after
local function Style(frame, unit)
	frame.unitType = unit:gsub('%d+$', '')
	frame.bossIndex = tonumber(unit:match('^boss(%d)$'))
	local unitSettings = UnitFrames.GetUnitSettings(frame.unitType)
	local position = unitSettings.position

	frame:SetSize(Pixel.Scale(unitSettings.width), Pixel.Scale(unitSettings.height))
	frame:ClearAllPoints()
	frame:SetPoint(position.point, UIParent, position.relPoint, Pixel.Scale(position.x), Pixel.Scale(position.y))
	frame:SetFrameStrata('LOW')
	frame:RegisterForClicks('AnyUp')
	frame:SetAttribute('*type1', UnitFrames.GetSettings().clickToTarget and 'target' or nil)

	CreateHealth(frame)
	CreateAbsorbs(frame)
	CreatePower(frame)
	CreateTexts(frame)
	CreateIcons(frame)
	if UnitFrames.AURA_UNITS[frame.unitType] then UnitFrames.CreateAuraElements(frame) end
	if frame.bossIndex and not frame.staged then WatchBoss(frame) end
	if not frame.staged and frame.unitType ~= 'pet' and frame.unitType ~= 'targettarget' then BUI.CastBar.Create(frame) end

	frame.PostUpdate = AfterUpdate
	frame:RegisterEvent('UNIT_FLAGS', OnUnitFlags)
	frame:RegisterEvent('UNIT_CONNECTION', OnUnitFlags)
	frame:RegisterEvent('UNIT_FACTION', UpdateHealthColor)
	frame:RegisterEvent('UNIT_FACTION', UpdatePowerColor)
	BUI.Tools.HookUnitTooltip(frame, TooltipAnchor)
end

oUF:RegisterStyle('BluUI', Style)
-- copies of the frames that sit inside the options window
oUF:RegisterStyle('BluUIStage', function(frame, unit)
	frame.staged = true
	Style(frame, unit)
end)
oUF:SetActiveStyle('BluUI')
