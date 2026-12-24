local BUILib = LibStub('BUILib')
local Layout = BUILib.Layout
local Widget = BUILib.Widget

local PAD = 24
local TITLE_GAP = 8
local CARDS_GAP = 20
local SIDE_GAP = 40
local GAP = 16
local CARD = { minWidth = 280, height = 128, radius = 8, pad = 16, titleY = 16, subY = 40, noteY = 58, footerY = 16, statusY = 23, menuInset = 10, menuRoom = 30 }
local BLANK = { glyph = 18, lift = 18 }

local Deck = {}
Deck.__index = Deck

local function PlaceCards(deck, frames, top)
	local columns = math.max(1, math.floor((deck.width + GAP) / (CARD.minWidth + GAP)))
	local cardWidth = math.floor((deck.width - GAP * (columns - 1)) / columns)
	for index, frame in ipairs(frames) do
		local column = (index - 1) % columns
		local row = math.floor((index - 1) / columns)
		frame:ClearAllPoints()
		frame:SetPoint('TOPLEFT', column * (cardWidth + GAP), -(top + row * (CARD.height + GAP)))
		frame:SetWidth(cardWidth)
	end
	return top + math.ceil(#frames / columns) * (CARD.height + GAP) - GAP
end

function Deck:Layout(y, query)
	local shown = {}
	for _, card in ipairs(self.cards) do
		local isMatch = query == '' or card.search:find(query, 1, true) ~= nil
		card.frame:SetShown(isMatch)
		if isMatch then table.insert(shown, card.frame) end
	end
	self.blank:SetShown(query == '')
	if query == '' then table.insert(shown, self.blank) end

	if #shown == 0 then
		self.frame:Hide()
		return y
	end

	self.description:SetWidth(self.width - SIDE_GAP)
	local headHeight = 2 + math.ceil(self.title:GetStringHeight()) + TITLE_GAP + math.ceil(self.description:GetStringHeight())
	local height = PlaceCards(self, shown, PAD + headHeight + CARDS_GAP) + PAD + 1
	self.frame:ClearAllPoints()
	self.frame:SetPoint('TOPLEFT', 0, -y)
	self.frame:SetHeight(height)
	self.frame:Show()
	return y + height
end

local function CardLine(kit, card, text, size, role, y, rightRoom)
	local line = kit.Text(card, text, size, role)
	line:SetPoint('TOPLEFT', CARD.pad, -y)
	line:SetPoint('RIGHT', -(CARD.pad + rightRoom), 0)
	line:SetWordWrap(false)
end

local function Card(kit, parent, spec)
	local card = CreateFrame('Frame', nil, parent)
	card:SetSize(CARD.minWidth, CARD.height)
	kit.RoundBox(card, CARD.radius, 'card', spec.active and 'accent' or 'cardEdge')

	CardLine(kit, card, spec.name, 14, 'text', CARD.titleY, CARD.menuRoom)
	CardLine(kit, card, spec.sub, 11, 'muted', CARD.subY, 0)
	if spec.note then CardLine(kit, card, spec.note, 11, 'faint', CARD.noteY, 0) end

	if spec.active then
		kit.Status(card, spec.activeText):SetPoint('BOTTOMLEFT', CARD.pad, CARD.statusY)
	elseif spec.onUse then
		kit.Button(card, spec.useText, 'control', spec.onUse):SetPoint('BOTTOMLEFT', CARD.pad, CARD.footerY)
	end

	local menu
	menu = kit.IconButton(card, 'more', spec.menuTip, function() spec.onMenu(menu) end)
	menu:SetPoint('TOPRIGHT', -CARD.menuInset, -CARD.menuInset)
	return { frame = card, search = spec.name:lower() }
end

-- the empty card at the end that makes a new one
local function BlankCard(kit, window, parent, spec)
	local card = CreateFrame('Button', nil, parent)
	card:SetSize(CARD.minWidth, CARD.height)
	window:Paint(Widget.DrawOutline(card, CARD.radius, { 1, 1, 1, 1 }, 'BACKGROUND', 1, 0), 'cardEdge')
	kit.Hover(card)

	local glyph = kit.Glyph(card, 'plus', BLANK.glyph, 'muted')
	glyph:SetPoint('CENTER', 0, BLANK.lift)
	local label = kit.Text(card, spec.label, 12, 'text')
	label:SetPoint('TOP', glyph, 'BOTTOM', 0, -10)
	kit.Text(card, spec.sub, 11, 'faint'):SetPoint('TOP', label, 'BOTTOM', 0, -6)

	card:SetScript('OnClick', function() spec.onClick(card) end)
	return card
end

Layout.ExtendKit(function(kit, window)
	function kit.Deck(parent, width, spec)
		local frame = CreateFrame('Frame', nil, parent)
		frame:SetWidth(width)
		local deck = setmetatable({ frame = frame, width = width, cards = {} }, Deck)

		deck.title = kit.Text(frame, spec.title, 13, 'text')
		deck.title:SetPoint('TOPLEFT', 0, -(PAD + 2))
		deck.description = kit.Text(frame, spec.description, 12, 'muted')
		deck.description:SetWordWrap(true)
		deck.description:SetSpacing(4)
		deck.description:SetPoint('TOPLEFT', deck.title, 'BOTTOMLEFT', 0, -TITLE_GAP)

		for index, cardSpec in ipairs(spec.cards) do deck.cards[index] = Card(kit, frame, cardSpec) end
		deck.blank = BlankCard(kit, window, frame, spec.blank)

		local rule = kit.DottedRule(frame)
		rule:SetPoint('BOTTOMLEFT')
		rule:SetPoint('BOTTOMRIGHT')
		return deck
	end
end)
