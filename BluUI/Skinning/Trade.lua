local _, BUI = ...

local ipairs = ipairs

local Skin = BUI.Skinning
local BUILib = BluUI.BUILibClient

local SIDES = {
	{
		item = 'TradePlayerItem',
		highlight = 'TradeHighlightPlayer',
		insets = { 'TradePlayerItemsInset', 'TradePlayerEnchantInset' },
		name = 'TradeFramePlayerNameText',
		enchant = 'TradeFramePlayerEnchantText',
	},
	{
		item = 'TradeRecipientItem',
		highlight = 'TradeHighlightRecipient',
		insets = { 'TradeRecipientItemsInset', 'TradeRecipientEnchantInset' },
		name = 'TradeFrameRecipientNameText',
		enchant = 'TradeFrameRecipientEnchantText',
	},
}
local COINS = { { x = 6, width = 67 }, { x = 78, width = 40 }, { x = 123, width = 40 } }
local WIDE_GOLD = 75
local GOLD_ONLY = 1000000 * 10000

local context = Skin.Define('trade', {
	name = 'Trade',
	description = 'The trade window: card item rows with quality edges, framed money boxes and buttons, green edge on the side that accepted. No preview: it only opens while trading with another player.',
	icon = 'Interface/Icons/INV_Misc_Coin_01',
	newLook = true,
})
local Fade, FadeRegions, FadeArt = context.Fade, context.FadeRegions, context.FadeArt
local Shell, Button = context.Shell, context.Button

local coinBoxes = {}

local function EachItem(Act)
	for _, side in ipairs(SIDES) do
		for index = 1, 7 do Act(side.item .. index) end
	end
end

local function RefreshItem(name)
	local button = _G[name .. 'ItemButton']
	Skin.SetIconEdgeQuality(button.icon, button.IconBorder)
end

local function Plate(row, button)
	local plate = CreateFrame('Frame', nil, row)
	plate:SetFrameLevel(row:GetFrameLevel())
	plate:SetPoint('TOPLEFT', button, 'TOPRIGHT', 4, 0)
	plate:SetPoint('BOTTOMRIGHT')
	return plate
end

local function SkinItem(name)
	local row, button = _G[name], _G[name .. 'ItemButton']
	Fade(row.SlotTexture)
	Fade(_G[name .. 'NameFrame'])
	context.Face(_G[name .. 'Name'])
	row._buiPlate = row._buiPlate or Plate(row, button)
	context.Card(row._buiPlate)

	Fade(button.NormalTexture)
	Fade(button.IconBorder)
	Skin.SquareIcon(button, button.icon)
	Skin.FlatTexture(button:GetHighlightTexture(), 1, 1, 1, 0.2)
	Skin.TipCount(button.Count)
	RefreshItem(name)
end

local function Panel(inset)
	FadeArt(inset)
	Shell(inset)
end

local function RefreshAccepted(side)
	local hasAccepted = _G[side.highlight]:IsShown()
	for _, name in ipairs(side.insets) do
		Skin.TipShellEdges(_G[name], hasAccepted and Skin.PALETTE.positive)
	end
end

local function SkinHighlight(frame, name)
	local red, green, blue = unpack(Skin.PALETTE.positive)
	for _, part in ipairs({ 'Top', 'Middle', 'Bottom' }) do
		_G[name .. part]:SetColorTexture(red, green, blue, 0.1)
	end
	_G[name]:SetFrameLevel(frame:GetFrameLevel() + 6)
end

local function SkinSide(frame, side)
	context.Title(_G[side.name])
	Skin.TipFont(_G[side.enchant], 'label')
	for _, name in ipairs(side.insets) do Panel(_G[name]) end
	SkinHighlight(frame, side.highlight)
	SkinHighlight(frame, side.highlight .. 'Enchant')
end

local function Strip(box, first, second)
	local strip = box:CreateTexture(nil, 'BACKGROUND')
	strip:SetPoint(first)
	strip:SetPoint(second)
	BUI.Painter.Fill(strip, 'skinBackground')
	return strip
end

-- blizzard's coin boxes stay as they are, this only covers their rim
local function CoinBox(frame, coin)
	local box = context.Own(CreateFrame('Frame', nil, frame))
	box:SetFrameLevel(frame:GetFrameLevel() + 10)
	box:SetPoint('TOPLEFT', coin.x, -61)
	box:SetSize(coin.width, 20)
	Strip(box, 'TOPLEFT', 'TOPRIGHT'):SetHeight(3)
	Strip(box, 'BOTTOMLEFT', 'BOTTOMRIGHT'):SetHeight(3)
	Strip(box, 'TOPLEFT', 'BOTTOMLEFT'):SetWidth(5)
	Strip(box, 'TOPRIGHT', 'BOTTOMRIGHT'):SetWidth(3)
	Shell(box)
	BUILib.Skin.SetShellFill(box, { 0, 0, 0, 0 })
	return box
end

local function LayoutCoins()
	local gold, silver, copper = unpack(coinBoxes)
	if not gold then return end
	local isGoldOnly = GetPlayerTradeMoney() >= GOLD_ONLY
	gold:SetWidth(isGoldOnly and WIDE_GOLD or COINS[1].width)
	silver:SetShown(not isGoldOnly)
	copper:SetShown(not isGoldOnly)
end

local function SkinMoney(frame)
	for index, coin in ipairs(COINS) do
		coinBoxes[index] = coinBoxes[index] or CoinBox(frame, coin)
	end
	FadeArt(TradePlayerInputMoneyInset)
	Panel(TradeRecipientMoneyInset)
	FadeRegions(TradeRecipientMoneyBg)
	Skin.TipFaceTree(TradeRecipientMoneyFrame, 2)
end

context.Window('TradeFrame', {
	skin = function(frame)
		context.Chrome(frame)
		Fade(frame.RecipientOverlay.portrait)
		Fade(frame.RecipientOverlay.portraitFrame)
		for _, side in ipairs(SIDES) do SkinSide(frame, side) end
		EachItem(SkinItem)
		SkinMoney(frame)
		context.Keep(TradeFrameTradeButton.WarningIcon)
		Button(TradeFrameTradeButton)
		Button(TradeFrameCancelButton)
	end,
	show = function()
		LayoutCoins()
		for _, side in ipairs(SIDES) do RefreshAccepted(side) end
		EachItem(RefreshItem)
	end,
	install = function()
		BUI.Events:Register('PLAYER_TRADE_MONEY', 'Skin.Trade coin covers', context.Guard(LayoutCoins))
		context.Hook('TradeFrame_UpdatePlayerItem', function(index) RefreshItem('TradePlayerItem' .. index) end)
		context.Hook('TradeFrame_UpdateTargetItem', function(index) RefreshItem('TradeRecipientItem' .. index) end)
		for _, side in ipairs(SIDES) do
			local Refresh = context.Guard(function() RefreshAccepted(side) end)
			_G[side.highlight]:HookScript('OnShow', Refresh)
			_G[side.highlight]:HookScript('OnHide', Refresh)
		end
	end,
})
