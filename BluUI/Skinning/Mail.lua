local _, BUI = ...

local ipairs = ipairs

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning
local Painter = BUI.Painter

local HTML_SIZES = { P = 12, H1 = 16, H2 = 14, H3 = 13 }

local context = Skin.Define('mail', {
	name = 'Mail',
	description = 'The mailbox: inbox rows, the open-mail letter with its invoice and attachments, and the send-mail form.',
	icon = 'Interface/MailFrame/Mail-Icon',
})
local Hook, Once = context.Hook, context.Once
local Fade, FadeRegions = context.Fade, context.FadeRegions
local Shell, Button, EditBox = context.Shell, context.Button, context.EditBox
local ScrollBar, Body, Title = context.ScrollBar, context.Body, context.Title

local function SetColor(fontString, role)
	fontString:SetTextColor(Painter.Color(role))
end

-- blizzard greys these out when there is nothing to do, ours have to stay grey too
local function RecolorText(fontString)
	SetColor(fontString, fontString:GetTextColor() < 0.6 and 'skinLabel' or 'skinText')
end

local function Panel(frame)
	context.FadeArt(frame)
	Fade(frame.PortraitContainer.portrait)
	Shell(frame)
	Title(frame.TitleContainer.TitleText)
	context.Close(frame.CloseButton)
end

local function InboxRow(row)
	local rowName, button = row:GetName(), row.Button
	local buttonName = button:GetName()
	FadeRegions(row)
	Fade(_G[buttonName .. 'Slot'])
	Fade(button.IconOverlay)
	Fade(button.IconOverlay2)
	Fade(_G[buttonName .. 'CODBackground'])
	Skin.SquareIcon(button, button.Icon)
	Body(_G[buttonName .. 'Count'])
	Body(_G[buttonName .. 'COD'])
	Skin.TipFace(_G[rowName .. 'Sender'], 'title')
	Skin.TipFace(_G[rowName .. 'Subject'], 'body')
	Skin.TipFace(_G[rowName .. 'ExpireTime']:GetFontString(), 'body')
end

local function SkinInboxRow(row)
	Once(row, InboxRow)
	if row._buiFill then return end
	local fill = context.Own(row:CreateTexture(nil, 'BACKGROUND'))
	fill:SetPoint('TOPLEFT')
	fill:SetPoint('BOTTOMRIGHT', 0, 2)
	Skin.FlatTexture(fill, 1, 1, 1, 0.03)
	row._buiFill = fill
end

local function RefreshInbox()
	local inbox = InboxFrame
	for index = 1, INBOXITEMS_TO_DISPLAY do
		local rowName = 'MailItem' .. index
		local row = _G[rowName]
		if row._buiFill and row.Button:IsShown() then
			local mail = (inbox.pageNum - 1) * INBOXITEMS_TO_DISPLAY + index
			local wasRead = select(9, GetInboxHeaderInfo(mail))
			SetColor(_G[rowName .. 'Sender'], wasRead and 'skinLabel' or 'skinTitle')
			SetColor(_G[rowName .. 'Subject'], wasRead and 'skinLabel' or 'skinText')
		end
	end
	Skin.RefreshPageButtons(inbox.PrevPageButton, inbox.NextPageButton)
end

local function SkinInbox(inbox)
	Fade(InboxFrameBg)
	Body(InboxCurrentPage)
	Body(InboxTooMuchMailText)
	context.PageButton(inbox.PrevPageButton, 'previous')
	context.PageButton(inbox.NextPageButton, 'next')
	Button(OpenAllMail)
	for index = 1, INBOXITEMS_TO_DISPLAY do SkinInboxRow(_G['MailItem' .. index]) end
end

local function ReceivedArt(button)
	Fade(button:GetNormalTexture())
	Fade(button.IconOverlay)
	Skin.SquareIcon(button, button.icon)
	Skin.TipCount(button.Count)
end

local function SkinReceived(button)
	Once(button, ReceivedArt)
end

local function SkinInvoice(invoice)
	Body(OpenMailInvoiceItemLabel)
	Body(OpenMailInvoicePurchaser)
	Body(OpenMailInvoiceSalePrice)
	Body(OpenMailInvoiceDeposit)
	Body(OpenMailInvoiceHouseCut)
	Body(OpenMailInvoiceAmountReceived)
	Body(OpenMailInvoiceNotYetSent)
	Body(OpenMailInvoiceMoneyDelay)

	Body(invoice.OpeningText)
	Body(invoice.CrafterText)
	Body(invoice.CommissionReceived)
	Body(invoice.CrafterNote)
	Body(invoice.ConsortiumNote)
	Body(invoice.CommissionPaidText)
end

local function SkinLetter(letter)
	Fade(OpenStationeryBackgroundLeft)
	Fade(OpenStationeryBackgroundRight)
	Shell(OpenMailScrollFrame)
	ScrollBar(OpenMailScrollFrame.ScrollBar)
	for element, size in pairs(HTML_SIZES) do
		BUI.Pixel.SetHTMLFont(letter, element, BUILib.Font, size)
		letter:SetTextColor(element, Painter.Color('skinText'))
	end
end

local function SkinOpenMail(frame)
	Panel(frame)
	Skin.TipFont(OpenMailSenderLabel, 'label')
	Skin.TipFont(OpenMailSubjectLabel, 'label')
	Body(OpenMailSubject)
	Title(OpenMailSender.Name)
	Body(OpenMailAttachmentText)
	Button(OpenMailReportSpamButton)
	Button(OpenMailReplyButton)
	Button(OpenMailDeleteButton)
	Button(OpenMailCancelButton)

	SkinLetter(OpenMailBodyText)
	SkinInvoice(ConsortiumMailFrame)
	SkinReceived(OpenMailLetterButton)
	SkinReceived(OpenMailMoneyButton)
	for _, button in ipairs(frame.OpenMailAttachments) do SkinReceived(button) end
end

local function RefreshOpenMail()
	RecolorText(OpenMailAttachmentText)
end

local function SentArt(button)
	for _, region in ipairs({ button:GetRegions() }) do
		if region:IsObjectType('Texture') and region:GetDrawLayer() == 'BACKGROUND' then Fade(region) end
	end
	Fade(button.IconOverlay)
	Fade(button.IconOverlay2)
	Skin.TipCount(button.Count)
	Skin.TipIconFrame(button, button)
end

local function SkinSent(button)
	Once(button, SentArt)
	Skin.CropIcon(button:GetNormalTexture())
end

local function RefreshSendMail()
	RecolorText(SendMailCODButtonText)
	for _, button in ipairs(SendMailFrame.SendMailAttachments) do SkinSent(button) end
end

local function SkinMoney(sendMoney, cod)
	Skin.TipFont(SendMailMoneyText, 'label')
	context.CheckBox(sendMoney, 0)
	context.CheckBox(cod, 0)
	cod:ClearAllPoints()
	cod:SetPoint('TOPLEFT', sendMoney, 'BOTTOMLEFT', 0, -4)

	EditBox(SendMailMoneyGold)
	EditBox(SendMailMoneySilver)
	EditBox(SendMailMoneyCopper)
	FadeRegions(SendMailMoneyInset)
	Fade(SendMailMoneyInset.NineSlice)
	FadeRegions(SendMailMoneyBg)
end

local function SkinSendMail(frame)
	FadeRegions(frame)
	Fade(SendStationeryBackgroundLeft)
	Fade(SendStationeryBackgroundRight)
	EditBox(SendMailNameEditBox)
	EditBox(SendMailSubjectEditBox)

	Shell(SendMailScrollFrame)
	ScrollBar(SendMailScrollFrame.ScrollBar)
	BUI.SetFont(SendMailBodyEditBox, BUILib.Font, 12, '')
	SetColor(SendMailBodyEditBox, 'skinText')

	SkinMoney(SendMailSendMoneyButton, SendMailCODButton)
	Button(SendMailMailButton)
	Button(SendMailCancelButton)
	for _, button in ipairs(frame.SendMailAttachments) do SkinSent(button) end
end

context.Window('MailFrame', {
	skin = function(frame)
		Panel(frame)
		SkinInbox(InboxFrame)
		Skin.RegisterTabStrip(frame, { MailFrameTab1, MailFrameTab2 }, context)
		SkinSendMail(SendMailFrame)
	end,
	show = function(frame)
		Skin.RefreshTabStrip(frame)
		RefreshInbox()
		RefreshSendMail()
	end,
	install = function()
		Hook(InboxFrame, 'Update', RefreshInbox)
		Hook(OpenMailFrame, 'Update', RefreshOpenMail)
		Hook('SendMailFrame_Update', RefreshSendMail)
	end,
})
context.Window('OpenMailFrame', { skin = SkinOpenMail, show = RefreshOpenMail })
