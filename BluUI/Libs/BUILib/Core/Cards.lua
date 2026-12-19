local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Layout = BUILib.Layout
local Widget = BUILib.Widget

local PAD = 20
local RADIUS = 10

function Layout.CardKit(window)
	local kit = Layout.TableKit(window)
	local cards = { PAD = PAD }

	function cards.Card(parent, x, y, width, height)
		local card = CreateFrame('Frame', nil, parent)
		card:SetPoint('TOPLEFT', x, -y)
		card:SetSize(width, height)

		local fill, edge = Widget.DrawCardShape(card, RADIUS, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, 'BACKGROUND', 0, 0)
		window:Paint(fill, 'card')
		window:Paint(edge, 'cardEdge')
		return card
	end

	function cards.Title(card, text)
		local title = kit.Text(card, text, 13, 'text')
		title:SetPoint('TOPLEFT', PAD, -18)
		return title
	end

	function cards.Description(parent, text, x, y, width)
		local label = kit.Text(parent, text, 11, 'muted', width)
		label:SetPoint('TOPLEFT', x, -y)
		label:SetSpacing(2)
		return label
	end

	function cards.Readout(parent, x, y, size)
		local label = kit.Text(parent, '', size, 'accent', nil, 'title')
		label:SetPoint('TOPLEFT', x, -y)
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
			FrameUtil.RegisterFrameForEvents(listener, events)
			update()
		end

		local function Stop()
			listener:UnregisterAllEvents()
		end

		frame:HookScript('OnShow', Start)
		frame:HookScript('OnHide', Stop)

		if frame:IsVisible() then
			Start()
		else
			update()
		end
	end

	return cards
end
