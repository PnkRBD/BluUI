local _, BUI = ...

local ActionBars = BUI.ActionBars
local BUILib = BUI.BUILibClient

local ICON_FRACTION = 0.45

local bar

local function OnEnter(button)
	GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
	GameTooltip:SetText(LEAVE_VEHICLE)
	GameTooltip:Show()
end

-- the macro only does vehicles, taxis and mind control want their own calls
local function OnPostClick()
	if UnitOnTaxi('player') then return TaxiRequestEarlyLanding() end
	if not CanExitVehicle() then CancelPetPossess() end
end

local function FlatTexture(button, layer, shade, alpha)
	local texture = button:CreateTexture(nil, layer)
	texture:SetAllPoints()
	texture:SetTexture(BUI.C.FALLBACK_TEXTURE)
	texture:SetVertexColor(shade, shade, shade, alpha)
end

local function CreateButton()
	local button = CreateFrame('Button', 'BUI_VehicleExitButton', bar.header, 'SecureActionButtonTemplate')
	button:SetAttribute('type', 'macro')
	button:SetAttribute('macrotext', '/leavevehicle')
	button:SetAttribute('useOnKeyDown', false)
	button:RegisterForClicks('AnyUp')
	button:SetScript('PostClick', OnPostClick)
	button:SetScript('OnEnter', OnEnter)
	button:SetScript('OnLeave', GameTooltip_Hide)

	FlatTexture(button, 'BACKGROUND', 0, 0.85)
	FlatTexture(button, 'HIGHLIGHT', 1, 0.15)

	button.icon = button:CreateTexture(nil, 'ARTWORK')
	BUILib.Widget.SetGlyph(button.icon, BUILib.GetLibMedia('x'))
	button.icon:SetVertexColor(0.92, 0.25, 0.25)
	button.icon:SetPoint('CENTER')

	-- everything that walks the bars asks buttons these
	button.HasAction = function() return true end
	button.GetSpellId = function() return nil end
	button._buiBar = 'vehicle'
	button.config = { showGrid = true }
	return button
end

function ActionBars.RefreshVehicleBar()
	if not ActionBars.GetBarSettings('vehicle').enabled then
		if bar then ActionBars.SetBarActive(bar, false) end
		return
	end

	if not bar then
		bar = ActionBars.NewBar({
			key = 'vehicle',
			frameName = 'BUI_VehicleExitBar',
			visibility = '[canexitvehicle][possessbar] show; hide',
		})
		bar.buttons[1] = CreateButton()
	end

	ActionBars.LayoutBar(bar, 1)
	local button = bar.buttons[1]
	local iconSize = button:GetWidth() * ICON_FRACTION
	button.icon:SetSize(iconSize, iconSize)
	ActionBars.ApplyBorder(button)

	ActionBars.ApplyBarMouse(bar)
	ActionBars.PositionBar(bar)
	ActionBars.SetBarActive(bar, true)
	ActionBars.HideBlizzardFrame(MainMenuBarVehicleLeaveButton)
end
