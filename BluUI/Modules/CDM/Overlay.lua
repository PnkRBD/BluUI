local _, BUI = ...

local CDM = BUI.CDM
local Pixel = BUI.Pixel
local Painter = BUI.Painter

local BRAND = '|cff' .. BUI.C.COLOR_BRAND

-- until the panel is closed again
local isDismissed = false

local function OverlayText(overlay, size, look, text)
	local label = overlay:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(label, size)
	label:SetText(text)
	Painter.Text(label, look)
	return label
end

local function DismissButton(overlay)
	local Skin = BUI.Skinning
	local button = CreateFrame('Button', nil, overlay, 'BackdropTemplate')
	button:SetSize(Pixel.Scale(80), Pixel.Scale(22))
	Painter.Custom(button, Skin.PaintPanelBackdrop)
	OverlayText(button, 12, 'skinText', 'Dismiss'):SetPoint('CENTER')
	button:SetScript('OnEnter', function() button:SetBackdropBorderColor(unpack(Skin.HoverColor())) end)
	button:SetScript('OnLeave', Skin.PaintPanelBackdrop)
	button:SetScript('OnClick', function()
		isDismissed = true
		overlay:Hide()
	end)
	return button
end

local function PanelOverlay()
	local overlay = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
	overlay:SetFrameStrata('TOOLTIP')
	overlay:SetAllPoints(CooldownViewerSettings)
	overlay:EnableMouse(true)
	overlay:Hide()
	Painter.Custom(overlay, BUI.Skinning.PaintPanelBackdrop)

	local title = OverlayText(overlay, 16, 'skinTitle', BRAND .. 'BluUI|r is controlling icon order.')
	title:SetPoint('CENTER', overlay, 'CENTER', 0, Pixel.Scale(10))
	local note = OverlayText(overlay, 12, 'skinLabel', 'Disable in ' .. BRAND .. '/bluui|r > CDM > Blizzard Panel Overlay.')
	note:SetPoint('TOP', title, 'BOTTOM', 0, Pixel.Scale(-6))
	DismissButton(overlay):SetPoint('TOP', note, 'BOTTOM', 0, Pixel.Scale(-10))
	return overlay
end

local function IsWanted()
	local cdm = BUI.GetDB().cdm
	if not cdm.showBlizzardOverlay or isDismissed then return false end
	if not cdm.essential.enabled and not cdm.utility.enabled then return false end
	return CooldownViewerSettings:IsShown() and CooldownViewerSettings.displayMode == 'spells'
end

function CDM.SetupBlizzardOverlay()
	local overlay = PanelOverlay()

	local function Refresh()
		overlay:SetShown(IsWanted())
	end

	hooksecurefunc(CooldownViewerSettings, 'SetDisplayMode', Refresh)
	CooldownViewerSettings:HookScript('OnShow', Refresh)
	CooldownViewerSettings:HookScript('OnHide', function()
		overlay:Hide()
		isDismissed = false
	end)
	Refresh()
end
