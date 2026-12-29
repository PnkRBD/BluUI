local _, BUI = ...

local ActionBars = BUI.ActionBars

local BACKPACK_ICON = 133633
local MASKED_REGIONS = { 'icon', 'searchOverlay', 'ItemContextOverlay' }

ActionBars.BAG_BUTTON_NAMES = {
	'MainMenuBarBackpackButton', 'CharacterBag0Slot', 'CharacterBag1Slot', 'CharacterBag2Slot', 'CharacterBag3Slot',
	'CharacterReagentBag0Slot',
}

local bagBar
local QueueMeasure
local skinned = false
local singleBag = false

local function ShowSingleBag(single)
	-- never touch the player's cvar unless we were the ones who shut the bags
	if single or singleBag then C_CVar.SetCVar('expandBagBar', single and '0' or '1') end
	singleBag = single
	MainMenuBarBagManager:SetExpandBar(not single)
	CharacterReagentBag0Slot:SetShown(not single)
end

local function ShowExpandToggle(shown)
	if BagBarExpandToggle:IsShown() == shown then return end

	BagBarExpandToggle:SetShown(shown)
	BagsBar:Layout()
end

-- Blizzard leaves a hole where the arrow was
local function CloseToggleGap()
	if BagBarExpandToggle:IsShown() or MainMenuBarBackpackButton:GetParent() ~= BagsBar then return end

	local point, relativePoint, offsetX, offsetY = BagsBar:GetBagButtonAnchorPoints()
	for _, button in MainMenuBarBagManager:EnumerateBagButtons() do
		if button:IsShown() and button ~= MainMenuBarBackpackButton then
			button:ClearAllPoints()
			button:SetPoint(point, MainMenuBarBackpackButton, relativePoint, offsetX, offsetY)
			return
		end
	end
end

local function StyleBagState(button)
	button:GetNormalTexture():SetAlpha(0)
	button:GetPushedTexture():SetAlpha(0)

	local highlight = button:GetHighlightTexture()
	highlight:SetBlendMode('BLEND')
	highlight:SetAlpha(1)
	ActionBars.FlattenStateTexture(highlight, 1, 1, 1, 0.15)
	ActionBars.FlattenStateTexture(button.SlotHighlightTexture, 1, 1, 1, 0.3)
end

local function ShowFreeSlots(button)
	button.Count:SetText(button.freeSlots)
end

local function ShowBackpackIcon(button)
	button.icon:SetTexture(BACKPACK_ICON)
	button.icon:Show()
end

-- the game puts the whole picture back every time it sets an item icon
local function CropBagIcon(button)
	if not button.icon:GetAtlas() then ActionBars.ApplyIconCrop(button) end
end

local function SkinBagButton(button)
	for _, key in ipairs(MASKED_REGIONS) do
		local region = button[key]
		if region then region:RemoveMaskTexture(button.CircleMask) end
	end
	button.icon:ClearAllPoints()
	button.icon:SetAllPoints()
	button.icon:SetDrawLayer('BACKGROUND')
	ActionBars.ApplyIconCrop(button)
	hooksecurefunc(button, 'SetItemButtonTexture', CropBagIcon)

	StyleBagState(button)
	hooksecurefunc(button, 'UpdateTextures', StyleBagState)
	ActionBars.ApplyBorder(button)
	BUI.Pixel.ApplyFont(button.Count, 12, BUI.GetGlobalFont(), 'OUTLINE')
end

local function SkinBagButtons()
	if skinned then return end
	skinned = true

	for _, name in ipairs(ActionBars.BAG_BUTTON_NAMES) do SkinBagButton(_G[name]) end

	local backpack = MainMenuBarBackpackButton
	backpack.Count:ClearAllPoints()
	backpack.Count:SetPoint('BOTTOM', 0, 2)
	hooksecurefunc(backpack, 'UpdateFreeSlots', ShowFreeSlots)
	hooksecurefunc(backpack, 'SetItemButtonTexture', ShowBackpackIcon)
	ShowBackpackIcon(backpack)
	ShowFreeSlots(backpack)
end

local function ShownChildren()
	local shown = {}
	for _, child in ipairs({ BagsBar:GetChildren() }) do
		if child:IsShown() then shown[#shown + 1] = child end
	end
	return shown
end

local function SizeHeader(width, height)
	local scale = BagsBar:GetScale()
	bagBar.bar.header:SetSize(math.max(1, width * scale), math.max(1, height * scale))
end

-- BagsBar is bigger than what you see, so wrap the bar around the buttons
local function Measure()
	if not bagBar:Owned() or not bagBar:Enabled() then return end

	local left, right, top, bottom = ActionBars.Bounds(ShownChildren())
	local barLeft, barTop = BagsBar:GetLeft(), BagsBar:GetTop()
	if not left or not barLeft then return end

	bagBar:Apply(function()
		BagsBar:ClearAllPoints()
		BagsBar:SetPoint('TOPLEFT', bagBar.bar.header, barLeft - left, barTop - top)
		SizeHeader(right - left, top - bottom)
	end)
	ActionBars.PositionBar(bagBar.bar)
end

local function Retake(self)
	self:Apply(function()
		SkinBagButtons()
		ShowSingleBag(self:Settings().singleBag)
		BagsBar:Layout()
		ShowExpandToggle(false)
		self:Hold()
		SizeHeader(BagsBar:GetSize())
	end)
	ActionBars.PositionBar(self.bar)
	self:SyncHover()
	QueueMeasure()
end

local function Release()
	if singleBag then ShowSingleBag(false) end
	ShowExpandToggle(true)
	BagsBar:SetParent(UIParent)
	BagsBar:ClearAllPoints()
	BagsBar:SetPoint('BOTTOMRIGHT', -4, 4)
end

local function OnBlizzardAnchor()
	if bagBar:Active() then Retake(bagBar) end
end

local function OnBlizzardLayout()
	if bagBar:Active() then QueueMeasure() end
end

local function AfterBlizzardLayout()
	CloseToggleGap()
	OnBlizzardLayout()
end

local function WatchShown(frame)
	frame:HookScript('OnShow', OnBlizzardLayout)
	frame:HookScript('OnHide', OnBlizzardLayout)
end

local function InstallHooks()
	hooksecurefunc(BagsBar, 'ApplySystemAnchor', OnBlizzardAnchor)
	hooksecurefunc(BagsBar, 'Layout', AfterBlizzardLayout)
	hooksecurefunc(BagsBar, 'UpdateSystemSettingSize', OnBlizzardLayout)
	for _, name in ipairs(ActionBars.BAG_BUTTON_NAMES) do WatchShown(_G[name]) end
	WatchShown(BagBarExpandToggle)
end

bagBar = ActionBars.NewBlizzardBar({
	key = 'bags',
	frameName = 'BUI_BagBar',
	Frame = function() return BagsBar end,
	Retake = Retake,
	Release = Release,
	InstallHooks = InstallHooks,
})
QueueMeasure = BUI.Dispatcher.New(Measure)

function ActionBars.RefreshBagBar()
	bagBar:Refresh()
end
