local BUILib = LibStub('BUILib')
local Layout = BUILib.Layout

local PAD = 20
local RADIUS = 10

function Layout.CardKit(window)
	local kit = Layout.TableKit(window)
	local cards = { PAD = PAD }

	function cards.Card(parent, x, y, width, height)
		local card = CreateFrame('Frame', nil, parent)
		card:SetPoint('TOPLEFT', x, -y)
		card:SetSize(width, height)
		kit.RoundBox(card, RADIUS, 'card', 'cardEdge')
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

	-- only hears the events while you can see the card
	function cards.Listen(frame, events, update)
		local listener = CreateFrame('Frame', nil, frame)
		listener:SetScript('OnEvent', function() update() end)

		local function Start()
			FrameUtil.RegisterFrameForEvents(listener, events)
			update()
		end

		frame:HookScript('OnShow', Start)
		frame:HookScript('OnHide', function() listener:UnregisterAllEvents() end)

		if frame:IsVisible() then
			Start()
		else
			update()
		end
	end

	return cards
end
