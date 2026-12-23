local _, BUI = ...

local ipairs = ipairs

local Skin = BUI.Skinning

local PLATE = { left = 4, right = 4, top = 4, bottom = 3 }
local BUTTON_ART = { 'Background', 'PushedBackground', 'Shadow', 'PushedShadow' }

local context = Skin.Define('microbuttons', {
	name = 'Micro Menu',
	description = 'The row of game menu buttons: flat tiles with a thin border, lit on hover and while their window is open.',
	icon = 'Interface/Icons/INV_Misc_Gear_01',
})

local function EachButton(Act)
	for _, entry in ipairs(MicroMenu:GenerateButtonInfos()) do Act(entry.button) end
end

local function MarkOpen(button)
	Skin.SetActiveEdge(button, button.PushedBackground:IsShown())
end

-- blizzard's latency bar is one tall picture, ours is a thin line inside the plate
local function PlaceLatency()
	local bar = MainMenuMicroButton.MainMenuBarPerformanceBar
	if not bar then return end
	bar:SetTexture('Interface/Buttons/WHITE8X8')
	bar:ClearAllPoints()
	bar:SetPoint('BOTTOMLEFT', MainMenuMicroButton, 6, 5)
	bar:SetPoint('BOTTOMRIGHT', MainMenuMicroButton, -6, 5)
	bar:SetHeight(BUI.Pixel.PixelSizeFor(MainMenuMicroButton, 2))
end

local function RestoreLatency()
	local bar = MainMenuMicroButton.MainMenuBarPerformanceBar
	if not bar then return end
	bar:SetTexture('Interface/MainMenuBar/UI-MainMenuBar-PerformanceBar')
	bar:ClearAllPoints()
	bar:SetPoint('BOTTOM', MainMenuMicroButton, 0, -2)
	bar:SetSize(19, 39)
end

context.Window('MicroMenu', {
	install = function()
		EachButton(function(button)
			context.Hook(button, 'SetPushed', MarkOpen)
			context.Hook(button, 'SetNormal', MarkOpen)
		end)
	end,
	enable = function()
		EachButton(function(button)
			context.FadeKeys(button, BUTTON_ART)
			context.Card(button, PLATE)
			MarkOpen(button)
		end)
		PlaceLatency()
	end,
})
context.OnDisable(RestoreLatency)
