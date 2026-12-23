local _, BUI = ...

local Skin = BUI.Skinning

local context = Skin.Define('catalogshop', {
	name = 'In-Game Shop',
	description = 'The Blizzard shop window: dark shell and title band, search box, scroll bars, library style buttons and a flat details panel. Category tabs and product cards are locked by Blizzard and keep their own art.',
	icon = 'Interface/Icons/INV_Misc_Coin_02',
	legacy = 'shop',
})
local Fade, FadeRegions = context.Fade, context.FadeRegions
local Shell, Button = context.Shell, context.Button

local titleBand

local function TitleBand(frame)
	local band = CreateFrame('Frame', nil, frame)
	band:SetPoint('TOPLEFT')
	band:SetPoint('BOTTOMRIGHT', frame.HeaderFrame)
	band:SetFrameLevel(frame.BackgroundContainer:GetFrameLevel() + 1)
	return band
end

local function SkinHeader(header)
	local back, forward = header.CatalogShopNavBar.ScrollBackwards, header.CatalogShopNavBar.ScrollForwards
	context.FadeKeys(header, { 'Background', 'DisabledBackground' })
	context.EditBox(header.SearchBox)
	Skin.TipPageButtons(back, forward)
	Fade(back.Arrow)
	Fade(forward.Arrow)
end

local function SkinProducts(products)
	FadeRegions(products.ShadowLayer)
	context.ScrollBar(products.ProductsScrollBoxContainer.ScrollBar)
end

local function SkinDetails(details)
	local buttons = details.ButtonContainer
	Fade(details.Border)
	Shell(details)

	Skin.TipFont(details.ProductName, 'title', 1.5)
	Skin.TipFont(details.ProductType, 'body', 1.1)
	Skin.TipFont(details.QuantityOwned, 'body', 1.1)
	Skin.TipFont(details.ProductDescription, 'body', 1.1)

	-- only the font here, these keep the color blizzard gave them
	Skin.TipFace(details.LegalDisclaimerText, 'body', 1.1)
	Skin.TipFace(details.HousingWarningText, 'body', 1.1)
	Skin.TipFace(buttons.NoPriceInGlues, 'body', 1.1)
	Skin.TipFace(buttons.PendingPurchasesText, 'body', 1.1)
	Skin.TipFace(buttons.DynamicBundleDiscountText, 'body', 1.1)

	Button(buttons.PurchaseButton)
	Button(buttons.DetailsButton)
	Button(details.ProductRefundContainer.RefundButton)
end

context.Window('CatalogShopFrame', {
	skin = function(frame)
		local singleProduct = frame.ProductDetailsContainerFrame
		Fade(frame.NineSlice)
		FadeRegions(frame)
		FadeRegions(frame.PortraitContainer)
		Shell(frame)
		context.Title(frame.TitleContainer.TitleText)
		context.Close(frame.CloseButton)
		titleBand = titleBand or TitleBand(frame)
		Shell(titleBand)

		SkinHeader(frame.HeaderFrame)
		SkinProducts(frame.ProductContainerFrame)
		Button(singleProduct.BackButton)
		SkinProducts(singleProduct.DetailsProductContainerFrame)
		SkinDetails(frame.CatalogShopDetailsFrame)
		Fade(frame.CatalogShopVCFrame.Border)
		Shell(frame.CatalogShopVCFrame)
	end,
})
