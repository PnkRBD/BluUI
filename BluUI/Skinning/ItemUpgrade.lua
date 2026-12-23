local _, BUI = ...

local ipairs = ipairs

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning

local PREVIEWS = { 'LeftItemPreviewFrame', 'RightItemPreviewFrame', 'ItemHoverPreviewFrame' }

local context = Skin.Define('itemupgrade', {
	name = 'Item Upgrade',
	description = 'The item upgrade window: dark shell over the stone panels, framed item slot and currency icons, library fonts on the upgrade previews, level dropdown and cost strip.',
	icon = 'Interface/Icons/UI_ItemUpgrade',
	newLook = true,
})
local Hook = context.Hook
local Fade, Card = context.Fade, context.Card
local Body, Face = context.Body, context.Face

local topCard

local function TopCard(frame)
	local card = context.Own(CreateFrame('Frame', nil, frame))
	card:SetFrameLevel(frame:GetFrameLevel())
	card:SetPoint('TOPLEFT', 15, -30)
	card:SetPoint('BOTTOMRIGHT', frame, 'TOPRIGHT', -15, -172)
	return card
end

local function Plus(slot)
	local plus = context.Own(slot:CreateTexture(nil, 'OVERLAY'))
	BUILib.Widget.SetGlyph(plus, BUILib.GetLibMedia('plus'))
	plus:SetSize(22, 22)
	plus:SetPoint('CENTER')
	BUI.Painter.Tint(plus, 'skinLabel')
	return plus
end

local function Hide(texture)
	if texture then texture:SetAlpha(0) end
end

-- blizzard keeps putting the slot art back, so this runs on every change
local function RefreshSlot(slot)
	slot.PulseEmptySlotGlow:Stop()
	Hide(slot:GetNormalTexture())
	Hide(slot:GetPushedTexture())
	if slot._buiPlus then slot._buiPlus:SetShown(not ItemUpgradeFrame.upgradeInfo) end
	Skin.SetIconEdgeQuality(slot.icon, slot.IconBorder)
end

local function SkinSlot(slot)
	context.FadeKeys(slot, { 'ButtonFrame', 'EmptySlotGlow', 'IconBorder' })
	Skin.SquareIcon(slot, slot.icon)
	Skin.FlatTexture(slot:GetHighlightTexture(), 1, 1, 1, 0.2)
	Skin.TipCount(slot.Count)
	slot._buiPlus = slot._buiPlus or Plus(slot)
	slot:ClearAllPoints()
	slot:SetPoint('TOPLEFT', 141, -72)
	RefreshSlot(slot)
end

local function RefreshItem(item)
	Body(item.MissingItemText)
	Face(item.ItemName)
	Body(item.UpgradeProgress)
	Skin.TipFont(item.UpgradeTo, 'label')
	context.Dropdown(item.Dropdown)
end

local function RefreshCurrencies(currencies)
	Skin.TipFont(currencies.Label, 'label')
	if currencies.quantityPool then
		for quantity in currencies.quantityPool:EnumerateActive() do Face(quantity) end
	end
	if currencies.iconPool then
		for icon in currencies.iconPool:EnumerateActive() do Skin.SquareIcon(icon, icon.Icon) end
	end
	Skin.TipFaceTree(currencies.MoneyCostFrame, 2)
end

local function RefreshPreview(preview)
	local name = preview:GetName()
	for index = 1, preview:NumLines() do
		Face(_G[name .. 'TextLeft' .. index])
		Face(_G[name .. 'TextRight' .. index])
	end
end

local function SkinPreview(preview, SkinBox)
	Fade(preview.NineSlice)
	SkinBox(preview)
	RefreshPreview(preview)
end

local function RefreshCost(frame)
	RefreshSlot(frame.UpgradeItemButton)
	RefreshCurrencies(frame.UpgradeCostFrame)
	RefreshCurrencies(frame.PlayerCurrencies)
end

local function Refresh(frame)
	RefreshCost(frame)
	RefreshItem(frame.ItemInfo)
	for _, key in ipairs(PREVIEWS) do RefreshPreview(frame[key]) end
end

context.Window('ItemUpgradeFrame', {
	skin = function(frame)
		context.Chrome(frame)
		topCard = topCard or TopCard(frame)
		Card(topCard)
		SkinSlot(frame.UpgradeItemButton)
		context.Button(frame.UpgradeButton)
		Body(frame.MissingDescription)
		Face(frame.FrameErrorText)
		Face(frame.LeftPreviewBigText)
		Face(frame.RightPreviewBigText)
		Fade(frame.UpgradeCostFrame.BGTex)
		context.FadeRegions(frame.PlayerCurrenciesBorder)
		SkinPreview(frame.LeftItemPreviewFrame, Card)
		SkinPreview(frame.RightItemPreviewFrame, Card)
		SkinPreview(frame.ItemHoverPreviewFrame, context.Shell)
	end,
	show = Refresh,
	install = function(frame)
		Hook(frame, 'UpdateUpgradeItemInfo', Refresh)
		Hook(frame, 'PopulatePreviewFrames', RefreshCost)
		Hook(frame.ItemInfo, 'Setup', RefreshItem)
		for _, key in ipairs(PREVIEWS) do Hook(frame[key], 'GeneratePreviewTooltip', RefreshPreview) end
	end,
})
