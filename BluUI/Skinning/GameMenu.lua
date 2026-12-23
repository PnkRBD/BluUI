local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning

local BUTTON = { height = 30, inset = 1, side = 18, sectionGap = 12 }
local BUTTON_INSETS = { left = BUTTON.side, right = BUTTON.side, top = BUTTON.inset, bottom = BUTTON.inset }
local PANEL_PAD = 24

local context = Skin.Define('gameMenu', {
	name = 'Game Menu',
	description = 'The Escape menu in the dark shell, with card buttons and a BluUI shortcut on top.',
	icon = 'Interface/Icons/INV_Misc_Gear_01',
	newLook = true,
})
local Fade, Card = context.Fade, context.Card

local shortcut, dim

local function SkinButton(button)
	if not button._buiMenuButton then
		button._buiMenuButton = true
		BUILib.Skin.StripButton(button)
		Skin.TipButtonFonts(button)
		button:SetHeight(BUTTON.height)
	end
	if button.topPadding then button.topPadding = BUTTON.sectionGap end

	-- Blizzard sets the hover scripts from scratch every time it opens, and ours go with them
	button._buiHoverEdge = nil
	Card(button, BUTTON_INSETS)
end

local function SkinButtons(menu)
	for button in menu.buttonPool:EnumerateActive() do SkinButton(button) end
end

local function SkinMenu(menu)
	Fade(menu.Border)
	Fade(menu.Header)
	Fade(menu.NewOptionsFrame)
	Fade(menu.NewExternalEventFrame)
	context.Shell(menu, {
		left = menu.leftPadding + BUTTON.side - PANEL_PAD,
		right = menu.rightPadding + BUTTON.side - PANEL_PAD,
		top = menu.topPadding - BUTTON.sectionGap - BUTTON.height + BUTTON.inset - PANEL_PAD,
		bottom = menu.bottomPadding + BUTTON.inset - PANEL_PAD,
	})
	Card(shortcut, BUTTON_INSETS)
	Skin.SetAccentEdge(shortcut, true)
	shortcut:Show()
	SkinButtons(menu)
end

local function ShowDim(menu)
	dim:SetFrameStrata(menu:GetFrameStrata())
	dim:SetFrameLevel(math.max(0, menu:GetFrameLevel() - 1))
	dim:Show()
end

local function BringMenuBack()
	if not GameMenuFrame._buiSuppressActive then return end
	Skin.RestoreBlizzardFrame(GameMenuFrame)
	if GameMenuFrame:IsShown() then ShowDim(GameMenuFrame) end
end

local isWatchingOptions = false

local function WatchOptions()
	local options = BUI.PageEngine.window
	if isWatchingOptions or not options then return end
	isWatchingOptions = true
	options:OnClosed(BringMenuBack)
end

local function OpenBluUI()
	if InCombatLockdown() then return BUI.PageEngine.Show() end
	Skin.SuppressBlizzardFrame(GameMenuFrame)
	dim:Hide()
	BUI.PageEngine.Show()

	-- there is no window until it was opened once
	WatchOptions()
	C_Timer.After(0, WatchOptions)
end

local function Shortcut(menu)
	local button = CreateFrame('Button', nil, menu)
	local bottom = BUTTON.sectionGap - menu.topPadding
	button:SetPoint('BOTTOMLEFT', menu, 'TOPLEFT', menu.leftPadding, bottom)
	button:SetPoint('BOTTOMRIGHT', menu, 'TOPRIGHT', -menu.rightPadding, bottom)
	button:SetHeight(BUTTON.height)
	button:SetScript('OnClick', OpenBluUI)
	Skin.TipButtonFonts(button)
	button:SetText('BluUI')
	button:Hide()
	return button
end

local function Dim()
	local frame = CreateFrame('Frame', nil, UIParent)
	frame:SetAllPoints()
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	frame:SetScript('OnMouseWheel', nop)
	local fill = BUI.Painter.Fill(frame:CreateTexture(nil, 'BACKGROUND'), 'skinBackground')
	fill:SetAllPoints()
	fill:SetAlpha(0.6)
	frame:Hide()
	return frame
end

context.Window('GameMenuFrame', {
	skin = SkinMenu,
	show = ShowDim,
	install = function(menu)
		shortcut, dim = Shortcut(menu), Dim()
		context.Hook(menu, 'InitButtons', SkinButtons)
		menu:HookScript('OnHide', function()
			dim:Hide()
			Skin.RestoreBlizzardFrame(menu)
		end)
	end,
})

context.OnDisable(function()
	if not shortcut then return end
	shortcut:Hide()
	dim:Hide()
end)
