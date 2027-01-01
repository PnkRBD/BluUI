local _, BUI = ...

local UnitFrames = BUI.UnitFrames
local Pixel = BUI.Pixel
local Engine = BUI.AuraEngine
local Examples = BUI.AuraRules.Examples
local GetAccent = BUI.BUILibClient.Colors.GetAccent

local TEST_ORDER = { 'player', 'target', 'targettarget', 'focus', 'pet', 'boss' }
local LIVE_ELEMENTS = { 'Health', 'Power', 'AbsorbBars', 'Portrait' }
local CLASSES = { 'WARRIOR', 'PRIEST', 'MAGE', 'ROGUE', 'SHAMAN', 'DRUID', 'PALADIN', 'HUNTER', 'WARLOCK', 'DEATHKNIGHT' }
local NAMES = { 'Arthas', 'Jaina', 'Thrall', 'Sylvanas', 'Illidan', 'Tyrande', "Gul'dan", 'Anduin', 'Valeera', 'Bolvar' }
local DEBUFF_TYPES = { 'Magic', 'Curse', 'Poison', 'Disease' }
local CAST_ICONS = { 136243, 136235, 136168, 136175 }
local CAST_SPEED = 25
local SAMPLE = { health = 75, power = 60, absorb = 15, healAbsorb = 10 }
local FOREVER = 1e9

local shown = {}
local casts = {}
local spotlight

local function Pick(list, index)
	return list[(index - 1) % #list + 1]
end

local function EachFrame(unitType, Action)
	if unitType == 'boss' then
		UnitFrames.EachBoss(Action)
	elseif UnitFrames[unitType] then
		Action(UnitFrames[unitType], 1)
	end
end

local function Notify()
	BUI.NotifyModuleChange('unitFramePreview')
end

-- cut it off from the real unit so our fake numbers stay put
local function Freeze(frame)
	frame.frozen = true
	frame.unit = nil
	for _, key in ipairs(UnitFrames.TAG_FIELDS) do frame:Untag(frame[key]) end
	local healthShown, powerShown = frame.Health:IsShown(), frame.Power:IsShown()
	for _, element in ipairs(LIVE_ELEMENTS) do frame:PauseElement(element) end
	frame.Health:SetShown(healthShown)
	frame.Power:SetShown(powerShown)
end

local function Thaw(frame)
	frame.frozen = nil
	frame.sample = nil
	frame.unit = frame.__unit
	for _, element in ipairs(LIVE_ELEMENTS) do frame:ResumeElement(element) end
end

local function NewSample(unitType, index)
	local isBoss = unitType == 'boss'
	return {
		health = isBoss and 95 - index * 8 or SAMPLE.health,
		power = isBoss and 100 - index * 7 or SAMPLE.power,
		class = Pick(CLASSES, index),
	}
end

local function ClassColor(frame)
	if frame.unitType == 'player' or frame.staged then return BUI.Tools.GetUnitClassColor('player') end
	local color = RAID_CLASS_COLORS[frame.sample.class]
	return color.r, color.g, color.b
end

local function NameColor(frame, unitSettings)
	if unitSettings.classColorName and frame.unitType == 'boss' then return unpack(unitSettings.hostileNameColor, 1, 3) end
	if unitSettings.classColorName and frame.unitType ~= 'pet' then return ClassColor(frame) end
	return unpack(UnitFrames.GetSettings().nameColor, 1, 3)
end

local function FillText(frame, key, prefix)
	if not frame[key]:IsShown() then return end
	local format = UnitFrames.ResolveTextFormat(UnitFrames.GetUnitSettings(frame.unitType), prefix .. 'Format')
	frame[key]:SetText(UnitFrames.ParsePreviewTags(format, frame.sample.health, frame.sample.power))
end

local function FillTexts(frame, unitSettings)
	if frame.sample.name then
		frame.Name:SetText(frame.sample.name)
	elseif unitSettings.customName and unitSettings.customName ~= '' then
		frame.Name:SetText(unitSettings.customName)
	else
		frame.Name:SetText(UnitFrames.ParsePreviewTags(UnitFrames.ResolveTextFormat(unitSettings, 'nameFormat'), frame.sample.health, frame.sample.power))
	end
	frame.Name:SetTextColor(NameColor(frame, unitSettings))
	FillText(frame, 'HealthText', 'health')
	FillText(frame, 'PowerText', 'power')
	FillText(frame, 'LevelText', 'level')

	UnitFrames.ApplyCustomTags(frame)
	for index, fontString in pairs(frame.customTags) do
		frame:Untag(fontString)
		if fontString:IsShown() then
			fontString:SetText(UnitFrames.ParsePreviewTags(unitSettings.customTags[index].tag, frame.sample.health, frame.sample.power))
		end
	end
end

local function FillBars(frame, unitSettings, absorbs)
	local settings, isPet = UnitFrames.GetSettings(), frame.unitType == 'pet'
	local colorUnit = isPet and 'pet' or 'player'

	local red, green, blue = UnitFrames.GetHealthColor(colorUnit, settings)
	if settings.classColorHealth and not isPet then red, green, blue = ClassColor(frame) end
	frame.Health:SetMinMaxValues(0, 100)
	frame.Health:SetValue(frame.sample.health)
	frame.Health:SetStatusBarColor(red, green, blue, settings.transparentHealth and settings.healthBarAlpha or 1)

	if frame.Power:IsShown() then
		red, green, blue = UnitFrames.GetPowerColor(colorUnit, settings, unitSettings)
		if settings.useClassColorPowerBar and not isPet then red, green, blue = ClassColor(frame) end
		frame.Power:SetMinMaxValues(0, 100)
		frame.Power:SetValue(frame.sample.power)
		frame.Power:SetStatusBarColor(red, green, blue)
	end

	-- in a window it isn't placed yet, and then the health bar says it's 0 wide
	UnitFrames.FitAbsorbBars(frame, frame:GetWidth() - UnitFrames.EdgeSize() * 2 - frame.portraitWidth)
	UnitFrames.FillAbsorb(frame.Absorb, 100, absorbs == 'healAbsorb' and 0 or SAMPLE.absorb)
	UnitFrames.FillAbsorb(frame.HealAbsorb, 100, (absorbs == 'healAbsorb' or absorbs == 'both') and SAMPLE.healAbsorb or 0)
end

local function FillSample(frame, absorbs)
	local unitSettings = UnitFrames.GetUnitSettings(frame.unitType)
	FillBars(frame, unitSettings, absorbs or spotlight)
	FillTexts(frame, unitSettings)
end

-- which absorb the options page is showing off right now
function UnitFrames.SetPreviewSpotlight(kind)
	spotlight = kind
end

function UnitFrames.GetPreviewSpotlight()
	return spotlight
end

local function CreateIcon(parent)
	local icon = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	Pixel.ApplyBorder(icon, 1, 0, 0, 0, 1)
	local inset = Pixel.PixelSize(1)
	icon.texture = icon:CreateTexture(nil, 'ARTWORK')
	icon.texture:SetPoint('TOPLEFT', inset, -inset)
	icon.texture:SetPoint('BOTTOMRIGHT', -inset, inset)
	icon.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	local overlay = CreateFrame('Frame', nil, icon)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(icon:GetFrameLevel() + 20)
	icon.stacks = overlay:CreateFontString(nil, 'OVERLAY')
	icon.countdown = overlay:CreateFontString(nil, 'OVERLAY')
	return icon
end

local function StyleIconTexts(icon, style)
	local point, x, y = unpack(Engine.StackAnchors[style.stackPos])
	Pixel.ApplyFont(icon.stacks, style.stackSize, style.font)
	icon.stacks:ClearAllPoints()
	icon.stacks:SetPoint(point, icon, point, x + style.stackOffsetX, y + style.stackOffsetY)
	icon.stacks:SetShown(style.showStack)

	Pixel.ApplyFont(icon.countdown, style.cdSize, style.font)
	icon.countdown:ClearAllPoints()
	icon.countdown:SetPoint(style.cdPos, icon, style.cdPos, style.cdOffsetX, style.cdOffsetY)
	icon.countdown:SetShown(style.showCd)
end

local function PaintDebuff(icon, index, style)
	local red, green, blue = unpack(style.baseColor)
	local dispelType = style.showDispelType and DEBUFF_TYPES[index]
	if dispelType then red, green, blue = Engine.DispelColorRGB(dispelType) end
	Pixel.SetBorderColor(icon, red, green, blue, 1)
	icon.stacks:SetText(index > 2 and tostring(index) or '')
	icon.countdown:SetText(tostring(10 + index))
end

local function PaintBuff(icon, index, style)
	Pixel.SetBorderColor(icon, unpack(style.baseColor))
	icon.stacks:SetText('')
	icon.countdown:SetText(tostring(30 + index * 5))
end

local function CreateAuraRow(frame, Paint)
	local holder = CreateFrame('Frame', nil, frame)
	holder:SetFrameLevel(frame:GetFrameLevel() + 15)
	return { holder = holder, icons = {}, Paint = Paint }
end

-- the examples repeat, or you couldn't see how many fit
local function FillAuraRow(row, style, examples)
	row.style = style
	row.count = style.shown and #examples > 0 and style.max or 0
	for index = 1, math.max(#row.icons, row.count) do
		local icon = row.icons[index] or CreateIcon(row.holder)
		row.icons[index] = icon
		icon:SetShown(index <= row.count)
		if index <= row.count then
			icon:SnapSize(style.size)
			StyleIconTexts(icon, style)
			icon.texture:SetTexture(Pick(examples, index).icon)
			row.Paint(icon, index, style)
		end
	end
end

local function PlaceIcons(frame, holder, icons, style)
	local count = #icons
	holder:SetShown(count > 0)
	if count == 0 then return end
	local size, gap, perRow = style.size, style.gap, style.perRow
	local rows = math.ceil(count / perRow)
	local corner = Engine.GrowthToAnchor(style.growX, style.growY)
	holder:ClearAllPoints()
	holder:SetPoint(corner, frame, style.anchorTo, Pixel.Scale(style.offsetX), Pixel.Scale(style.offsetY))
	holder:SnapSize(perRow * size + (perRow - 1) * gap, rows * size + (rows - 1) * gap)

	local toRight, goesUp = style.growX == 'RIGHT', style.growY == 'UP'
	for index, icon in ipairs(icons) do
		icon:ClearAllPoints()
		if (index - 1) % perRow > 0 then
			icon:SetPoint(toRight and 'LEFT' or 'RIGHT', icons[index - 1], toRight and 'RIGHT' or 'LEFT', toRight and gap or -gap, 0)
		elseif index > 1 then
			icon:SetPoint(goesUp and 'BOTTOM' or 'TOP', icons[index - perRow], goesUp and 'TOP' or 'BOTTOM', 0, goesUp and gap or -gap)
		else
			icon:SetPoint(corner, holder, corner)
		end
	end
end

local function PlaceAuraRow(frame, row)
	PlaceIcons(frame, row.holder, { unpack(row.icons, 1, row.count) }, row.style)
end

local function PlaceSharedRow(frame, leader, follower)
	local icons = { unpack(leader.icons, 1, leader.count) }
	tAppendAll(icons, { unpack(follower.icons, 1, follower.count) })
	PlaceIcons(frame, leader.holder, icons, leader.style)
	follower.holder:ClearAllPoints()
	follower.holder:SetAllPoints(leader.holder)
	follower.holder:Show()
end

local function HideAuras(frame)
	if not frame.auraRows then return end
	frame.auraRows.debuffs.holder:Hide()
	frame.auraRows.buffs.holder:Hide()
end

local function ShowAuras(frame)
	if not UnitFrames.AURA_UNITS[frame.unitType] then return end
	frame.DebuffContainer:Hide()
	frame.BuffContainer:Hide()
	-- the ones in a window are never in the way
	if BUI.EditMode.HidesAuras() and not frame.staged then return HideAuras(frame) end
	frame.auraRows = frame.auraRows or { debuffs = CreateAuraRow(frame, PaintDebuff), buffs = CreateAuraRow(frame, PaintBuff) }

	local unitSettings = UnitFrames.GetUnitSettings(frame.unitType)
	local debuffs, buffs = frame.auraRows.debuffs, frame.auraRows.buffs
	local debuffStyle = UnitFrames.ResolveAuraStyle(unitSettings, true)
	local buffStyle = UnitFrames.ResolveAuraStyle(unitSettings, false)
	local followerStyle, leaderStyle, stacked = UnitFrames.ResolveAuraFlow(unitSettings, debuffStyle, buffStyle)
	FillAuraRow(debuffs, debuffStyle, Examples('HARMFUL', UnitFrames.GetAuraRules(frame.unitType, true)))
	FillAuraRow(buffs, buffStyle, Examples('HELPFUL', UnitFrames.GetAuraRules(frame.unitType, false)))

	local leader, follower = debuffs, buffs
	if leaderStyle == buffStyle then leader, follower = buffs, debuffs end
	if followerStyle and not stacked then
		PlaceSharedRow(frame, leader, follower)
		return
	end
	PlaceAuraRow(frame, debuffs)
	PlaceAuraRow(frame, buffs)
	if stacked then UnitFrames.StackAuras(followerStyle, leaderStyle, follower.holder, leader.holder) end
end

-- the cast bar calls this too, after restyling itself
function UnitFrames.PaintSampleCast(frame)
	local cast = casts[frame]
	if not cast then return false end
	local castbar = frame.Castbar
	castbar.holdTime = FOREVER
	castbar:SetMinMaxValues(0, 100)
	castbar:SetValue(cast.value)
	castbar.Text:SetText(Pick(NAMES, cast.index) .. "'s Wrath")
	castbar.Text:Show()
	castbar.Time:SetFormattedText('%.1f', cast.value / CAST_SPEED)
	castbar.Time:Show()
	castbar.Icon:SetTexture(Pick(CAST_ICONS, cast.index))
	castbar:Show()
	castbar.box:Show()
	return true
end

function UnitFrames.HasSampleCast(frame)
	return casts[frame] ~= nil
end

function UnitFrames.ShowSampleCast(frame, index)
	if not frame.Castbar or not BUI.CastBar.GetSettings(frame.unitType).enabled then return end
	casts[frame] = { index = index, value = 30 + index * 12 }
	UnitFrames.PaintSampleCast(frame)
end

function UnitFrames.HideSampleCast(frame)
	if not casts[frame] then return end
	casts[frame] = nil
	BUI.CastBar.Hide(frame.Castbar)
end

-- bosses can't move theirs on its own, so it comes and goes with the rest of the small stuff
local function SyncBossCast(frame, index)
	if frame.unitType ~= 'boss' then return end
	if BUI.EditMode.HidesAuras() then
		UnitFrames.HideSampleCast(frame)
	elseif not casts[frame] then
		UnitFrames.ShowSampleCast(frame, index)
	end
end

local function PaintFrame(frame)
	FillSample(frame)
	ShowAuras(frame)
	-- there the boxes tell you which is which, and under them you want its own border
	if not BUI.EditMode.isOpen then Pixel.SetBorderColor(frame, GetAccent()) end
end

local function ShowFrame(frame, sample)
	if frame.unitType ~= 'player' then UnregisterUnitWatch(frame) end
	Freeze(frame)
	frame.sample = sample
	UnitFrames.ApplySettings(frame)
	PaintFrame(frame)
	frame:Show()
end

local function HideFrame(frame)
	UnitFrames.HideSampleCast(frame)
	HideAuras(frame)
	Thaw(frame)
	if frame.unitType ~= 'player' then RegisterUnitWatch(frame) end
end

local function SavePosition(unitType, x, y)
	local position = UnitFrames.GetUnitSettings(unitType).position
	position.x, position.y = BUI.Round(x), BUI.Round(y)
	return position
end

local function MakeDraggable(frame)
	local unitType = frame.unitType
	BUI.Dragging.MakeDraggable(frame, {
		snapCenter = true,
		showHint = true,
		skipClickThrough = true,
		isLocked = function() return BUI.ResolveAnchorFrame(UnitFrames.GetUnitSettings(unitType).anchorFrame) ~= nil end,
		onDragging = function(x, y)
			SavePosition(unitType, x, y)
			if unitType ~= 'boss' then return end
			UnitFrames.EachBoss(function(boss, index)
				if index > 1 then UnitFrames.ApplyPosition(boss) end
			end)
		end,
		onPositionChanged = function(x, y)
			local position = SavePosition(unitType, x, y)
			position.point, position.relPoint = 'CENTER', 'CENTER'
			UnitFrames.Refresh()
			UnitFrames.UpdatePreviews()
			Notify()
		end,
		onRightClick = function() UnitFrames.HidePreview(unitType) end,
	})
end

function UnitFrames.IsPreviewShown(unitType)
	return shown[unitType] == 'preview'
end

function UnitFrames.ShowPreview(unitType)
	if InCombatLockdown() then
		BUI.Print('Cannot preview during combat.')
		return
	end
	local first = UnitFrames[unitType == 'boss' and 'boss1' or unitType]
	if shown[unitType] or not first then return end
	shown[unitType] = 'preview'
	EachFrame(unitType, function(frame, index)
		ShowFrame(frame, NewSample(unitType, index))
		SyncBossCast(frame, index)
	end)
	if not BUI.EditMode.isOpen then MakeDraggable(first) end
	Notify()
end

function UnitFrames.HidePreview(unitType)
	if not shown[unitType] then return end
	BUI.Events:AfterCombat(function()
		if not shown[unitType] then return end
		shown[unitType] = nil
		BUI.Dragging.Release(UnitFrames[unitType == 'boss' and 'boss1' or unitType])
		EachFrame(unitType, HideFrame)
		UnitFrames.Refresh()
		Notify()
	end, 'UF.Preview.Hide.' .. unitType)
end

function UnitFrames.LockAllPreviews()
	for _, unitType in ipairs(TEST_ORDER) do
		if UnitFrames.IsPreviewShown(unitType) then UnitFrames.HidePreview(unitType) end
	end
end

function UnitFrames.UpdatePreviews()
	for unitType in pairs(shown) do
		EachFrame(unitType, function(frame, index)
			PaintFrame(frame)
			SyncBossCast(frame, index)
			UnitFrames.PaintSampleCast(frame)
		end)
	end
end

local function MoveCast(frame, elapsed)
	local cast = casts[frame]
	if not cast then return end
	cast.value = (cast.value + elapsed * CAST_SPEED) % 100
	frame.Castbar:SetValue(cast.value)
	frame.Castbar.Time:SetFormattedText('%.1f', cast.value / CAST_SPEED)
end

-- for the test fight in edit mode
function UnitFrames.MoveSample(frame, health, elapsed)
	local sample = frame.sample
	if not sample then return end
	frame.Health:SetValue(health)
	MoveCast(frame, elapsed)
	if math.round(health) == sample.health then return end
	sample.health = math.round(health)
	FillText(frame, 'HealthText', 'health')
end

function UnitFrames.ResetSamples()
	for unitType in pairs(shown) do
		EachFrame(unitType, function(frame, index) frame.sample = NewSample(unitType, index) end)
	end
	UnitFrames.UpdatePreviews()
end

-- /buitest, everything at once with moving bars
local test = { running = false, frames = {} }

local function AnimateFrame(frame, elapsed)
	local sample = frame.sample
	sample.healthWait = sample.healthWait - elapsed
	if sample.healthWait <= 0 then
		sample.healthWait = 0.4 + math.random() * 0.8
		sample.health = math.clamp(sample.health + (math.random() < 0.7 and -math.random(5, 20) or math.random(3, 10)), 15, 95)
		frame.Health:SetValue(sample.health)
		FillText(frame, 'HealthText', 'health')
	end
	sample.powerWait = sample.powerWait - elapsed
	if sample.powerWait <= 0 then
		sample.powerWait = 0.3 + math.random() * 0.5
		sample.power = math.clamp(sample.power + (math.random() < 0.5 and -math.random(10, 30) or math.random(5, 20)), 5, 95)
		if frame.Power:IsShown() then frame.Power:SetValue(sample.power) end
		FillText(frame, 'PowerText', 'power')
	end
	MoveCast(frame, elapsed)
end

local animator = CreateFrame('Frame')
animator:Hide()
animator:SetScript('OnUpdate', function(_, elapsed)
	for _, frame in ipairs(test.frames) do AnimateFrame(frame, elapsed) end
end)

local function ShowTestFrame(frame)
	test.frames[#test.frames + 1] = frame
	local index = #test.frames
	ShowFrame(frame, {
		health = math.max(15, 95 - index * 8),
		power = math.max(5, 100 - index * 7),
		healthWait = 0.5,
		powerWait = 0.6,
		class = Pick(CLASSES, index),
		name = Pick(NAMES, index),
	})
	UnitFrames.ShowSampleCast(frame, index)
	if index > 8 then return end
	SetRaidTargetIconTexture(frame.RaidTargetIndicator, index)
	frame.RaidTargetIndicator:Show()
end

local function StartTest()
	if InCombatLockdown() then
		BUI.Print('Cannot show test mode during combat.')
		return
	end
	test.running = true
	for _, unitType in ipairs(TEST_ORDER) do
		if not shown[unitType] and UnitFrames.GetUnitSettings(unitType).enabled then
			shown[unitType] = 'test'
			EachFrame(unitType, ShowTestFrame)
		end
	end
	animator:Show()
end

local function StopTest()
	if not test.running then return end
	test.running = false
	animator:Hide()
	for _, frame in ipairs(test.frames) do
		shown[frame.unitType] = nil
		HideFrame(frame)
		frame.RaidTargetIndicator:Hide()
	end
	wipe(test.frames)
	UnitFrames.Refresh()
end

UnitFrames.TestMode = {
	IsActive = function() return test.running end,
	Toggle = function()
		if test.running then
			BUI.Events:AfterCombat(StopTest, 'UF.Preview.StopTest')
		elseif not BUI.EditMode.isOpen then
			StartTest()
		end
	end,
}

-- frames inside the options window and the setup window
local stages = {}
local stageFrames = {}
local inCombat = false
local parking = CreateFrame('Frame', nil, UIParent)
parking:Hide()

function UnitFrames.StageLocked()
	return inCombat or InCombatLockdown()
end

local function Stage(stage)
	stages[stage] = stages[stage] or { frames = {} }
	return stages[stage]
end

-- Repaint runs again once combat is over
function UnitFrames.WatchStage(stage, Repaint)
	Stage(stage).Repaint = Repaint
end

local function SpawnStageFrame(unit)
	BUI.oUF:SetActiveStyle('BluUIStage')
	local frame = BUI.oUF:Spawn(unit, 'BUI_Stage_' .. unit)
	BUI.oUF:SetActiveStyle('BluUI')
	UnregisterUnitWatch(frame)
	frame:EnableMouse(false)
	stageFrames[unit] = frame
	return frame
end

local function PrepareStageFrame(stage, unitType, index, options)
	local unit = index and unitType .. index or unitType
	local frame = stageFrames[unit] or SpawnStageFrame(unit)
	frame:SetParent(stage)
	frame:SetFrameStrata(stage:GetFrameStrata())
	frame:SetFrameLevel(stage:GetFrameLevel() + 2)
	Freeze(frame)
	frame.sample = NewSample(unitType, index or 1)
	UnitFrames.ApplySettings(frame)
	FillSample(frame, options and options.absorbs)
	ShowAuras(frame)
	if options and options.bare then HideAuras(frame) end
	frame:Show()
	return frame
end

-- returns nothing in combat
function UnitFrames.StageInto(stage, unitType, index, maxWidth, maxHeight, options)
	if UnitFrames.StageLocked() then return end
	local frame = PrepareStageFrame(stage, unitType, index, options)
	local scale = math.min(1, maxWidth / frame:GetWidth(), maxHeight / frame:GetHeight())
	frame:SetScale(scale)

	local staged = Stage(stage)
	staged.frames[#staged.frames + 1] = frame
	return frame, frame:GetWidth() * scale, frame:GetHeight() * scale
end

function UnitFrames.PlaceStaged(frame, stage, x, y)
	local scale = frame:GetScale()
	frame:ClearAllPoints()
	frame:SetPoint('CENTER', stage, 'CENTER', x / scale, y / scale)
end

function UnitFrames.StagePair(stage, maxWidth, maxHeight, gap, options)
	local player, playerWidth = UnitFrames.StageInto(stage, 'player', nil, maxWidth, maxHeight, options)
	local target, targetWidth = UnitFrames.StageInto(stage, 'target', nil, maxWidth, maxHeight, options)
	if not player or not target then return end
	local playerX, targetX = -(playerWidth / 2 + gap), targetWidth / 2 + gap
	UnitFrames.PlaceStaged(player, stage, playerX, 0)
	UnitFrames.PlaceStaged(target, stage, targetX, 0)
	return playerX, targetX
end

function UnitFrames.ClearStage(stage)
	local staged = Stage(stage)
	for _, frame in ipairs(staged.frames) do
		-- another window may have grabbed it already
		if frame:GetParent() == stage then
			frame:Hide()
			frame:ClearAllPoints()
			frame:SetParent(parking)
		end
	end
	wipe(staged.frames)
end

function UnitFrames.ReleaseStage(stage)
	UnitFrames.ClearStage(stage)
	stages[stage] = nil
end

local function SetStagesLocked(locked)
	inCombat = locked
	for stage, staged in pairs(stages) do
		if locked then UnitFrames.ClearStage(stage) end
		if staged.Repaint and stage:IsVisible() then staged.Repaint() end
	end
end

-- once the fight is on we can't put them back anymore
BUI.Events:Register('PLAYER_REGEN_DISABLED', 'UnitFrames.Preview', UnitFrames.LockAllPreviews)
BUI.Events:Register('PLAYER_REGEN_DISABLED', 'UnitFrames.Preview.Stages', function() SetStagesLocked(true) end)
BUI.Events:Register('PLAYER_REGEN_ENABLED', 'UnitFrames.Preview.Stages', function() SetStagesLocked(false) end)
