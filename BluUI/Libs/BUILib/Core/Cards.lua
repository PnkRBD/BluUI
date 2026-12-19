local BUILib = LibStub("BUILib")
if not BUILib.__loadChildren then return end
local Layout = BUILib.Layout
local Widget = BUILib.Widget

local PAD = 20
local RADIUS = 10

function Layout.CardKit(window)
	local kit = Layout.TableKit(window)
	local cards = { PAD = PAD }

	function cards.Card(parent, x, y, width, height, opts)
		opts = opts or {}
		local card = CreateFrame(opts.onClick and 'Button' or 'Frame', nil, parent)
		card:SetPoint('TOPLEFT', x, -y)
		card:SetSize(width, height)
		card.fill, card.edge = Widget.DrawCardShape(card, RADIUS, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, 'BACKGROUND', 0, 0)
		window:Paint(card.fill, 'card')
		local edge = opts.edge or 'cardEdge'
		window:Paint(card.edge, edge)
		if opts.onClick then
			card:SetScript('OnEnter', function() window:Paint(card.edge, 'faint') end)
			card:SetScript('OnLeave', function() window:Paint(card.edge, edge) end)
			card:SetScript('OnClick', function() opts.onClick(card) end)
		end
		card.height = height
		return card
	end

	function cards.Label(parent, text, x, y, size, role)
		local label = kit.Text(parent, text, size, role)
		label:SetPoint('TOPLEFT', x, -y)
		return label
	end

	function cards.Title(card, text, y)
		return cards.Label(card, text, PAD, y or 18, 13, 'text')
	end

	function cards.Description(parent, text, x, y, width, role)
		local label = kit.Text(parent, text, 11, role or 'muted', width)
		label:SetPoint('TOPLEFT', x, -y)
		label:SetSpacing(2)
		return label
	end

	function cards.Readout(parent, x, y, size, width)
		local label = kit.Text(parent, '', size, 'accent', nil, 'title')
		label:SetPoint('TOPLEFT', x, -y)
		if width then
			label:SetWidth(width)
			label:SetWordWrap(false)
		end
		return label
	end

	function cards.Chevron(parent, size, role)
		local chevron = kit.Glyph(parent, 'dropdown', size, role)
		chevron:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
		return chevron
	end

	function cards.Listen(frame, events, update)
		local listener = CreateFrame('Frame', nil, frame)
		listener:SetScript('OnEvent', function() update() end)
		local function Start()
			for _, event in ipairs(events) do listener:RegisterEvent(event) end
			update()
		end
		frame:HookScript('OnShow', Start)
		frame:HookScript('OnHide', function() listener:UnregisterAllEvents() end)
		if frame:IsVisible() then Start() else update() end
	end

	return cards
end
