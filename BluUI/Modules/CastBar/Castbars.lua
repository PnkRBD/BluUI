local _, BUI = ...

local CastBar = BUI.CastBar
local Anchor = BUI.Anchor
local Dragging = BUI.Dragging
local Pixel = BUI.Pixel

-- bosses follow their unit frame, these can go anywhere
local FREE_BARS = { 'player', 'target', 'focus' }
local BAR_NAMES = { player = 'Player', target = 'Target', focus = 'Focus' }
local PREVIEW_ICON = 136243
local FOREVER = 1e9

local function IconWidth(settings)
	return settings.showIcon and Pixel.ScaleEven(settings.height) + Pixel.PixelSize(1) or 0
end

-- the icon hangs off the left, so the bar slides over to keep the pair where you put it
local function IconShift(settings)
	if not settings.showIcon then return 0 end
	if settings.anchorFrame ~= '' then
		local _, ownPoint = Anchor.ResolveAnchorPoint(settings.anchorPoint)
		if ownPoint:match('LEFT') then return IconWidth(settings) end
		if ownPoint:match('RIGHT') then return 0 end
	end
	return IconWidth(settings) / 2
end

function CastBar.PlaceFree(box, settings)
	local iconWidth, shift = IconWidth(settings), IconShift(settings)
	box:SetSize(Pixel.Scale(settings.width) - iconWidth, Pixel.ScaleEven(settings.height))
	box._castbarIconWidth = iconWidth

	local centered = settings.centerHorizontally and (settings.anchorFrame == '' or Anchor.CentersOnAnchor(settings))
	Anchor.ApplyPosition(box, {
		anchorFrame = settings.anchorFrame,
		anchorPoint = settings.anchorPoint,
		anchorOffsetX = (centered and 0 or settings.anchorOffsetX) + shift,
		anchorOffsetY = settings.anchorOffsetY,
		posX = (centered and 0 or settings.posX) + shift,
		posY = settings.posY,
	})
	local anchorWidth = settings.matchAnchorWidth and Anchor.GetAnchorWidth(box, settings)
	if anchorWidth then box:SetWidth(anchorWidth - iconWidth) end
end

local function PlaceUnderBoss(box, frame, settings)
	local gap = Pixel.PixelSize(1)
	box:ClearAllPoints()
	box:SetPoint('TOPLEFT', frame, 'BOTTOMLEFT', IconWidth(settings), -gap)
	box:SetPoint('TOPRIGHT', frame, 'BOTTOMRIGHT', 0, -gap)
	box:SetHeight(Pixel.ScaleEven(settings.height))
end

local function AnchorMoved(box, settings)
	return BUI.UnitFrames.AnchorGeometryChanged(box, BUI.ResolveAnchorFrame(settings.anchorFrame))
end

function CastBar.Reposition(frame)
	local box, settings = frame.Castbar.box, CastBar.GetSettings(frame.unitType)
	if settings.enabled and AnchorMoved(box, settings) then CastBar.PlaceFree(box, settings) end
end

local function MakeDraggable(castbar)
	local box, barType = castbar.box, castbar.barType
	local function SaveDrop(x, y)
		-- in the stack it goes back where it was
		if BUI.Power.Container.PlaceMember(box) then return end
		local settings = CastBar.GetSettings(barType)
		local shift = IconShift(settings)
		local offsetX, offsetY = Anchor.SaveDragOffsets(box, settings)
		if offsetX then
			settings.anchorOffsetX, settings.anchorOffsetY = BUI.Round(offsetX - shift), BUI.Round(offsetY)
		else
			settings.posX, settings.posY = Anchor.HoldsCenter(settings) and 0 or BUI.Round(x - shift), BUI.Round(y)
		end
		CastBar.PlaceFree(box, settings)
	end

	Dragging.MakeDraggable(box, {
		isLocked = function() return CastBar.GetSettings(barType).locked end,
		onPositionChanged = SaveDrop,
		onRightClick = function()
			CastBar.GetSettings(barType).locked = true
			Dragging.SetLocked(box, true)
			BUI.NotifyModuleChange('castBar')
			CastBar.Hide(castbar)
		end,
	})
end

local function AddLatency(castbar)
	castbar.SafeZone = castbar:CreateTexture(nil, 'OVERLAY')
	castbar.SafeZone:SetBlendMode('ADD')
end

function CastBar.Create(frame)
	if frame.bossIndex then
		CastBar.AddKickMarks(CastBar.Build(frame, frame:GetFrameLevel() + 5))
		return
	end

	local castbar = CastBar.Build(frame, 10, 'BUI_Castbar_' .. frame.unitType)
	if frame.unitType == 'player' then
		CastBar.AddStages(castbar)
		AddLatency(castbar)
	else
		CastBar.AddKickMarks(castbar)
		castbar.UpdatePips = nop
	end
	MakeDraggable(castbar)
end

local function StyleFree(castbar, settings)
	castbar.textLayer:SetFixedFrameStrata(false)
	castbar.textLayer:SetFrameStrata(settings.textStrata)
	castbar.textLayer:SetFixedFrameStrata(true)
	if not castbar.SafeZone then return end
	castbar.SafeZone:SetColorTexture(unpack(settings.latencyColor))
	castbar.SafeZone:SetShown(settings.showLatency)
end

local function ShowUnlocked(castbar, settings)
	castbar.holdTime = FOREVER
	castbar:SetMinMaxValues(0, 1)
	castbar:SetValue(1)
	castbar:SetStatusBarColor(unpack(CastBar.BarColor(castbar, settings)))
	local hint = castbar.box._isAnchored and 'Anchored' or 'Drag to Reposition'
	castbar.Text:SetText(('%s - %s | Right-Click to Lock'):format(BAR_NAMES[castbar.barType], hint))
	castbar.Text:Show()
	castbar.Time:Hide()
	castbar.Icon:SetTexture(PREVIEW_ICON)
	castbar.box:Show()
	castbar:Show()
end

local function UpdateShown(frame, castbar, settings)
	if BUI.UnitFrames.PaintSampleCast(frame) then return end
	if castbar.casting or castbar.channeling or castbar.empowering then
		if castbar.kick then CastBar.RepaintKicks(castbar) end
	elseif not frame.bossIndex and not settings.locked then
		ShowUnlocked(castbar, settings)
	else
		CastBar.Hide(castbar)
	end
end

function CastBar.Apply(frame)
	-- the preview puts everything back when it ends
	if CastBar.IsPreviewingInterrupt(frame.unitType) then return end
	local castbar, settings = frame.Castbar, CastBar.GetSettings(frame.unitType)
	local box = castbar.box

	box:SetFrameStrata(settings.frameStrata)
	if frame.bossIndex then
		PlaceUnderBoss(box, frame, settings)
	else
		-- remembers where the anchor is now, or Reposition does all this again
		AnchorMoved(box, settings)
		CastBar.PlaceFree(box, settings)
		StyleFree(castbar, settings)
		Dragging.SetLocked(box, settings.locked)
	end

	if not settings.enabled or not BUI.IsModuleEnabled('castBars') then
		frame:DisableElement('Castbar')
		CastBar.Hide(castbar)
		return
	end
	frame:EnableElement('Castbar', frame.unit)
	CastBar.Style(castbar, settings)
	UpdateShown(frame, castbar, settings)
end

local function EachFree(callback)
	for _, barType in ipairs(FREE_BARS) do
		local frame = BUI.UnitFrames[barType]
		if frame then callback(frame) end
	end
end

function CastBar.RefreshAll()
	EachFree(CastBar.Apply)
end

Pixel.OnScaleChange('CastBars', CastBar.RefreshAll)

Anchor.RegisterCallback('CastBar', function()
	EachFree(function(frame)
		if Anchor.ShouldRefreshOnAnchorChange(CastBar.GetSettings(frame.unitType)) then CastBar.Reposition(frame) end
	end)
end)
