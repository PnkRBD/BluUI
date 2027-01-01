local _, BUI = ...

local pairs, ipairs, wipe = pairs, ipairs, wipe
local GetTime = GetTime
local GetSpellCooldown, GetSpellCooldownDuration = C_Spell.GetSpellCooldown, C_Spell.GetSpellCooldownDuration

local CDM = BUI.CDM
local Tools = BUI.Tools
local Pixel = BUI.Pixel
local IsSecret = Tools.IsSecretValue
local FrameData, GetFrameData = CDM.FrameData, CDM.GetFrameData

local BLANK = BUI.C.FALLBACK_TEXTURE
local GLOBAL_COOLDOWN = 61304
local COUNT_LEVEL = 30
-- the bleeds you keep up on a target. a rogue's Garrote, Rupture and Crimson Tempest, a warrior's Rend under both its numbers,
-- a druid's Rake, Rip and Thrash as a cat, as a bear and before it picks one
local BLEEDS = {
	[703] = true, [1943] = true, [121411] = true,
	[772] = true, [388539] = true,
	[1822] = true, [1079] = true, [106830] = true, [77758] = true, [106832] = true,
}

-- cooldowns that wear our look right now
local styled = setmetatable({}, { __mode = 'k' })

-- one read per spell and frame, every icon asks for the same ones
local cooldowns, durations = {}, {}
local readAt = -1

local function ReadOnce(reads, Read, spellID)
	local now = GetTime()
	if now ~= readAt then
		readAt = now
		wipe(cooldowns)
		wipe(durations)
	end
	local found = reads[spellID]
	if found == nil then
		found = Read(spellID) or false
		reads[spellID] = found
	end
	return found or nil
end

function CDM.GetCachedSpellCooldown(spellID)
	return ReadOnce(cooldowns, GetSpellCooldown, spellID)
end

local function CachedDuration(spellID)
	return ReadOnce(durations, GetSpellCooldownDuration, spellID)
end

local showsCooldown = false
local greysBleeds = false
local BLEED_KEY = 'CDM.Bleeds'
local RepaintBleeds

function CDM.RefreshBuffOverrideCache()
	local settings = BUI.GetDB().cdm
	showsCooldown = settings.showBuffDuration == false
	greysBleeds = settings.greyBleeds
	BUI.Events:UnregisterAll(BLEED_KEY)
	if greysBleeds then BUI.Events:Register('PLAYER_TARGET_CHANGED', BLEED_KEY, RepaintBleeds) end
end

-- a bleed has no cooldown worth watching, so the game never greys its icon. with the option it's grey until the bleed is on your target
local function IsBleed(icon)
	if FrameData[icon].viewerKey == 'buffs' then return false end
	local baseID, overrideID = CDM.CooldownSpellIDs(icon.cooldownInfo)
	return BLEEDS[baseID] or BLEEDS[overrideID] or false
end

-- nil when the time Blizzard puts on the icon is fine as it is. with the option on that's every bleed: it shows the bleed, never its spell
local function SpellBehindBuff(icon)
	if not showsCooldown or FrameData[icon].viewerKey == 'buffs' then return nil end
	if greysBleeds and IsBleed(icon) then return nil end
	local fromAura = icon.wasSetFromAura
	if not IsSecret(fromAura) and fromAura == false then return nil end
	local baseID, overrideID = CDM.CooldownSpellIDs(icon.cooldownInfo)
	return overrideID or baseID
end

local isReplacing = false

local function ReplaceBuffTime(cooldown)
	if isReplacing then return end
	local icon = cooldown:GetParent()
	local spellID = SpellBehindBuff(icon)
	if not spellID then return end

	local duration = icon:HasVisualDataSource_Charges() and C_Spell.GetSpellChargeDuration(spellID) or CachedDuration(spellID)
	if not duration then return end
	isReplacing = true
	cooldown:SetCooldownFromDurationObject(duration)
	isReplacing = false
end

local globalCurve = C_CurveUtil.CreateCurve()
globalCurve:SetType(Enum.LuaCurveType.Step)
local curveBuiltAt = -1

-- gray unless what is left is exactly the rest of the global cooldown
local function GrayPastGlobal(duration)
	local global = CDM.GetCachedSpellCooldown(GLOBAL_COOLDOWN)
	if not global or global.duration <= 0 then return nil end
	local now = GetTime()
	local remaining = math.floor((global.startTime + global.duration - now) * 1000 + 0.5) / 1000
	if remaining <= 0.0011 then return nil end

	if curveBuiltAt ~= now then
		curveBuiltAt = now
		globalCurve:ClearPoints()
		globalCurve:AddPoint(0, 0)
		globalCurve:AddPoint(0.0001, 1)
		globalCurve:AddPoint(remaining - 0.001, 0)
		globalCurve:AddPoint(remaining + 0.001, 0)
		globalCurve:AddPoint(remaining + 0.0011, 1)
	end
	return duration:EvaluateRemainingDuration(globalCurve, 0)
end

local function WantedGray(icon, spellID)
	if icon:HasVisualDataSource_Charges() then return 0 end
	local cooldown = CDM.GetCachedSpellCooldown(spellID)
	if not cooldown or not cooldown.isActive then return 0 end
	local duration = CachedDuration(spellID)
	if not duration then return 1 end

	local gray = (cooldown.isOnGCD or icon.isOnGCD) and GrayPastGlobal(duration) or nil
	if gray ~= nil then return gray end
	return duration:EvaluateRemainingDuration(Tools.OnCooldownCurve, 0)
end

local isGraying = false

local function ApplyGray(texture)
	local icon = texture:GetParent()
	local spellID = SpellBehindBuff(icon)
	if not spellID then return end
	local gray = WantedGray(icon, spellID)
	isGraying = true
	texture:SetDesaturation(gray)
	isGraying = false
end

-- with the option on, a bleed your target doesn't have. with nothing targeted there's nothing it's missing on
local function IsMissingBleed(icon)
	if not greysBleeds or not IsBleed(icon) or not UnitExists('target') then return false end
	local isUp = icon.wasSetFromAura
	return not IsSecret(isUp) and not isUp
end

-- the game's icon shows the bleed's time while it's on the target
local function PaintBleed(texture)
	local icon = texture:GetParent()
	if IsSecret(icon.wasSetFromAura) then return end
	isGraying = true
	texture:SetDesaturation(IsMissingBleed(icon) and 1 or 0)
	isGraying = false
end

-- a missing one shows no time at all, not the cooldown of its spell either
local function HidesCooldown(cooldown)
	if not IsMissingBleed(cooldown:GetParent()) then return false end
	cooldown:Clear()
	return true
end

-- the game only looks at an icon again on a new target when its spell has a range, and Thrash has none
RepaintBleeds = function()
	for cooldown in pairs(styled) do
		local icon = cooldown:GetParent()
		if IsBleed(icon) and not FrameData[icon].hidden then
			PaintBleed(icon.Icon)
			HidesCooldown(cooldown)
		end
	end
end

-- a bleed goes by its own rule, the rest by their cooldown while buff time is off
local function PaintGray(texture)
	if greysBleeds and IsBleed(texture:GetParent()) then return PaintBleed(texture) end
	if showsCooldown then ApplyGray(texture) end
end

local function OnGrayChanged(texture)
	if isGraying or FrameData[texture:GetParent()].hidden then return end
	PaintGray(texture)
end

local function PutCooldownBack(cooldown)
	local baseID, overrideID = CDM.CooldownSpellIDs(cooldown:GetParent().cooldownInfo)
	local duration = CachedDuration(overrideID or baseID)
	if duration then cooldown:SetCooldownFromDurationObject(duration) end
end

function CDM.SetGreyBleeds(isOn)
	BUI.GetDB().cdm.greyBleeds = isOn
	CDM.RefreshBuffOverrideCache()
	for cooldown in pairs(styled) do
		local icon = cooldown:GetParent()
		if IsBleed(icon) then
			PaintBleed(icon.Icon)
			HidesCooldown(cooldown)
			-- switched off: the time we took away comes back now, not with the game's next look at the icon
			local isUp = icon.wasSetFromAura
			if not isOn and not IsSecret(isUp) and not isUp then PutCooldownBack(cooldown) end
		end
	end
end

function CDM.SetShowBuffDuration(show)
	BUI.GetDB().cdm.showBuffDuration = show
	CDM.RefreshBuffOverrideCache()
	for cooldown in pairs(styled) do
		ReplaceBuffTime(cooldown)
		local texture = cooldown:GetParent().Icon
		if show then texture:SetDesaturation(0) else PaintGray(texture) end
	end
end

local function OnDurationSet(cooldown)
	if not styled[cooldown] or FrameData[cooldown:GetParent()].hidden then return end
	if HidesCooldown(cooldown) then return end
	ReplaceBuffTime(cooldown)
end

-- Blizzard puts its own swipe color, swipe and edge back every time
local function OnCooldownSet(cooldown)
	if not styled[cooldown] or FrameData[cooldown:GetParent()].hidden then return end
	if HidesCooldown(cooldown) then return end
	ReplaceBuffTime(cooldown)
	if not EditModeManagerFrame:IsShown() then cooldown:SetDrawSwipe(true) end

	local cooldownData = FrameData[cooldown]
	cooldown:SetDrawEdge(cooldownData.showEdge)
	cooldown:SetSwipeColor(cooldownData.swipeRed, cooldownData.swipeGreen, cooldownData.swipeBlue, cooldownData.swipeAlpha)
end

local function OnReverseSet(cooldown, reverse)
	if not styled[cooldown] then return end
	local wanted = FrameData[cooldown].reverseSwipe
	if IsSecret(reverse) or (reverse and true or false) ~= wanted then cooldown:SetReverse(wanted) end
end

local function OnBlingSet(cooldown, bling)
	if styled[cooldown] and (IsSecret(bling) or bling) then cooldown:SetDrawBling(false) end
end

function CDM.ReclaimShownIconStyle(icon)
	OnCooldownSet(icon.Cooldown)
	PaintGray(icon.Icon)
end

function CDM.RefreshCooldownStyleFlags()
	for cooldown in pairs(styled) do
		local showEdge = CDM.GetSettings(FrameData[cooldown:GetParent()].viewerKey).showEdge
		FrameData[cooldown].showEdge = showEdge
		cooldown:SetDrawEdge(showEdge)
	end
end

local isPainting = false

local function PaintTexture(texture, wanted)
	isPainting = true
	texture:SetTexture(wanted)
	isPainting = false
end

local function ChosenTexture(icon)
	local iconData = FrameData[icon]
	if iconData.customIcon then return nil end
	local baseID, overrideID = CDM.CooldownSpellIDs(icon.cooldownInfo)
	local overrides = CDM.GetIconOverrides(CDM.GetSettings(iconData.viewerKey))
	return overrideID and overrides[overrideID] or baseID and overrides[baseID]
end

local function ApplyChosenTexture(texture)
	if isPainting then return end
	local wanted = ChosenTexture(texture:GetParent())
	if not wanted then return end
	local current = texture:GetTexture()
	if IsSecret(current) or current ~= wanted then PaintTexture(texture, wanted) end
end

function CDM.RefreshIconOverrideForSpell(spellID)
	CDM.ForAllIcons(function(icon)
		if FrameData[icon].customIcon then return end
		local baseID, overrideID = CDM.CooldownSpellIDs(icon.cooldownInfo)
		if baseID ~= spellID and overrideID ~= spellID then return end
		local wanted = ChosenTexture(icon)
			or overrideID and C_Spell.GetSpellTexture(overrideID)
			or baseID and C_Spell.GetSpellTexture(baseID)
		if wanted then PaintTexture(icon.Icon, wanted) end
	end)
end

local function KeepHidden(region)
	region:Hide()
	region:SetAlpha(0)
end

local function Suppress(region)
	KeepHidden(region)
	hooksecurefunc(region, 'Show', KeepHidden)
end

local function StripBlizzardArt(icon)
	for _, region in ipairs({ icon:GetRegions() }) do
		local atlas = region:IsObjectType('Texture') and region:GetAtlas()
		if atlas and atlas:find('CoolDownManager.*Overlay') then
			region:SetTexture(nil)
			region:SetAtlas(nil)
			Suppress(region)
		end
	end
	if icon.DebuffBorder then
		Suppress(icon.DebuffBorder)
		Suppress(icon.DebuffBorder.Texture)
	end
end

-- the flash is the end of a cooldown, and a bleed that isn't on the target shows none
local function IsFlashOff(icon)
	return IsMissingBleed(icon) or not CDM.GetSettings(FrameData[icon].viewerKey).showFlash
end

local function StopFlash(flash)
	flash:Hide()
	flash.FlashAnim:Stop()
end

local function OnFlashShow(flash)
	if IsFlashOff(flash:GetParent()) then StopFlash(flash) end
end

local function OnFlashPlay(animation)
	OnFlashShow(animation:GetParent())
end

local function HideTip()
	if not BUI.GetDB().cdm.showTooltips then GameTooltip:Hide() end
end

-- hooks stay for good, so once per icon
local function PrepareIcon(icon)
	local iconData = FrameData[icon]
	if iconData.prepared then return end
	iconData.prepared = true

	StripBlizzardArt(icon)
	hooksecurefunc(icon.Icon, 'SetTexture', ApplyChosenTexture)
	hooksecurefunc(icon.Icon, 'SetDesaturation', OnGrayChanged)
	hooksecurefunc(icon.Icon, 'SetDesaturated', OnGrayChanged)
	hooksecurefunc(icon.Cooldown, 'SetCooldown', OnCooldownSet)
	hooksecurefunc(icon.Cooldown, 'SetCooldownFromDurationObject', OnDurationSet)
	hooksecurefunc(icon.Cooldown, 'SetReverse', OnReverseSet)
	hooksecurefunc(icon.Cooldown, 'SetDrawBling', OnBlingSet)
	if icon.CooldownFlash then
		hooksecurefunc(icon.CooldownFlash, 'Show', OnFlashShow)
		hooksecurefunc(icon.CooldownFlash.FlashAnim, 'Play', OnFlashPlay)
	end
	if not iconData.customIcon then icon:HookScript('OnEnter', HideTip) end
end

function CDM.RemoveMasks(texture)
	local mask = texture:GetMaskTexture(1)
	while mask do
		texture:RemoveMaskTexture(mask)
		mask = texture:GetMaskTexture(1)
	end
end

-- cuts the sides that would get squashed
function CDM.GetAspectTexCoords(zoom, width, height, keepAspect)
	local cutX, cutY = 0, 0
	if keepAspect then
		local visible = 1 - 2 * zoom
		cutX = visible * (1 - math.min(width / height, 1)) / 2
		cutY = visible * (1 - math.min(height / width, 1)) / 2
	end
	return zoom + cutX, 1 - zoom - cutX, zoom + cutY, 1 - zoom - cutY
end

local function InsetIn(region, icon, inset)
	region:ClearAllPoints()
	region:SetPoint('TOPLEFT', icon, 'TOPLEFT', inset, -inset)
	region:SetPoint('BOTTOMRIGHT', icon, 'BOTTOMRIGHT', -inset, inset)
end

local function StopSnapping(texture)
	texture:SetSnapToPixelGrid(false)
	texture:SetTexelSnappingBias(0)
end

local function SkinTexture(icon, settings)
	local texture = icon.Icon
	ApplyChosenTexture(texture)
	CDM.RemoveMasks(texture)
	InsetIn(texture, icon, Pixel.Scale(settings.borderSize))
	StopSnapping(texture)
	texture:SetTexCoord(CDM.GetAspectTexCoords(settings.zoom, settings.iconWidth, settings.iconHeight, settings.keepAspectRatio))

	local shadow = icon.OutOfRange
	if not shadow then return end
	shadow:ClearAllPoints()
	shadow:SetAllPoints(texture)
	StopSnapping(shadow)
end

local function SkinCooldownText(cooldown, settings)
	local text = Tools.CooldownFontString(cooldown)
	if not text then return end
	local size, color = settings.cooldownTextSize, settings.cooldownTextColor
	Pixel.ApplyFont(text, size, BUI.GetCDMFont())
	Tools.PlaceCooldownText(text, cooldown, settings.cooldownTextPosition, settings.cooldownTextOffsetX, settings.cooldownTextOffsetY, size)
	text:SetTextColor(color[1], color[2], color[3], color[4])
	text:SetDrawLayer('OVERLAY', 7)
end

local function SkinCooldown(icon, settings)
	local cooldown = icon.Cooldown
	local cooldownData = GetFrameData(cooldown)
	local color = settings.swipeColor
	cooldownData.reverseSwipe = settings.reverseSwipe
	cooldownData.showEdge = settings.showEdge
	-- the numbers and not the table, a profile you switch away from gets its tables emptied
	cooldownData.swipeRed, cooldownData.swipeGreen, cooldownData.swipeBlue, cooldownData.swipeAlpha = color[1], color[2], color[3], color[4]
	if not styled[cooldown] then
		styled[cooldown] = true
		cooldown:SetDrawSwipe(true)
		cooldown:SetHideCountdownNumbers(false)
	end

	-- it sits one pixel over the border
	local borderSize = settings.borderSize
	InsetIn(cooldown, icon, borderSize > 0 and Pixel.Scale(borderSize) - Pixel.PixelSize(1) or 0)
	cooldown:SetUseCircularEdge(false)
	cooldown:SetSwipeTexture(BLANK)
	cooldown:SetDrawBling(false)
	cooldown:SetDrawEdge(settings.showEdge)
	cooldown:SetReverse(settings.reverseSwipe)
	cooldown:SetSwipeColor(color[1], color[2], color[3], color[4])

	local decimals = settings.showCooldownDecimals and settings.cooldownDecimalThreshold or 0
	cooldown:SetCountdownMillisecondsThreshold(decimals)
	cooldown:SetCountdownFormatter(BUI.TimeFormat.GetFormatter(decimals, settings.cooldownWarnSeconds, settings.cooldownWarnColor))
	SkinCooldownText(cooldown, settings)
end

function CDM.ApplyFlashGeometry(icon, settings)
	local flash = icon.CooldownFlash
	if not flash then return end
	local x = Pixel.Scale(settings.iconWidth * 0.12 - 4)
	local y = Pixel.Scale(settings.iconHeight * 0.12 - 4)
	flash:ClearAllPoints()
	flash:SetPoint('TOPLEFT', icon, 'TOPLEFT', -x, y)
	flash:SetPoint('BOTTOMRIGHT', icon, 'BOTTOMRIGHT', x, -y)
end

local function SkinFlash(icon, settings)
	local flash = icon.CooldownFlash
	if not flash then return end
	flash:SetAlpha(1)
	CDM.ApplyFlashGeometry(icon, settings)
	flash.Flipbook:SetBlendMode('ADD')
	if not settings.showFlash then StopFlash(flash) end
end

local function CountText(icon)
	return icon.ChargeCount and icon.ChargeCount.Current or icon.Applications and icon.Applications.Applications or icon.Count
end

local function SkinCount(icon, settings)
	local count = CountText(icon)
	if not count then return end
	local holder = count:GetParent()
	if holder ~= icon then holder:SetFrameLevel(icon:GetFrameLevel() + COUNT_LEVEL) end

	local point, color = settings.textPosition, settings.textColor
	count:SetDrawLayer('OVERLAY', 7)
	count:ClearAllPoints()
	count:SetPoint(point, icon.Icon, point, settings.textOffsetX, settings.textOffsetY)
	Pixel.ApplyFont(count, settings.textSize, BUI.GetCDMFont())
	local red, green, blue = BUI.Lookup.ItemCountColor(FrameData[icon].itemID)
	count:SetTextColor(red or color[1], green or color[2], blue or color[3], color[4])
end

function CDM.SkinIcon(icon, settings, key)
	local iconData = GetFrameData(icon)
	iconData.viewerKey = key
	if iconData.skinVer == CDM.state.skinVersion then return end

	PrepareIcon(icon)
	SkinTexture(icon, settings)
	SkinCooldown(icon, settings)
	SkinFlash(icon, settings)
	SkinCount(icon, settings)
	CDM.HideBlizzardGlow(icon)

	local color = settings.borderColor
	if settings.borderSize > 0 then
		Pixel.ApplyBorder(icon, settings.borderSize, color[1], color[2], color[3], color[4])
	else
		Pixel.HideBorder(icon)
	end

	iconData.skinVer = CDM.state.skinVersion
	ApplyGray(icon.Icon)
end
