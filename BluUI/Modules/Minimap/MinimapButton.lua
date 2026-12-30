local _, BUI = ...

local LibDBIcon = LibStub('LibDBIcon-1.0')

local launcher = LibStub('LibDataBroker-1.1'):NewDataObject(BUI.ADDON_NAME, {
	type = 'launcher',
	text = BUI.ADDON_NAME,
	icon = BUI.C.ROUND_ICON_PATH,
	OnClick = function(_, button)
		if button == 'LeftButton' then BUI.PageEngine.Toggle() end
		if button == 'RightButton' then BUI.EditMode.Toggle() end
	end,
	OnTooltipShow = function(tooltip)
		tooltip:AddLine(BUI.ADDON_NAME, 1, 1, 1)
		tooltip:AddLine('Left-click to open settings', 0.7, 0.7, 0.7)
		tooltip:AddLine('Right-click for edit mode', 0.7, 0.7, 0.7)
	end,
})

local function Saved()
	return BUI.GetDB().general.minimapButton
end

function BUI.InitializeMinimapButton()
	LibDBIcon:Register(BUI.ADDON_NAME, launcher, Saved())
end

-- a new profile brings its own settings, so hand them over again
function BUI.RefreshMinimapButton()
	LibDBIcon:Refresh(BUI.ADDON_NAME, Saved())
end

function BUI.IsMinimapButtonHidden()
	return Saved().hide
end

function BUI.SetMinimapButtonHidden(hide)
	Saved().hide = hide
	BUI.RefreshMinimapButton()
	BUI.AddonButtons.Refresh()
end
