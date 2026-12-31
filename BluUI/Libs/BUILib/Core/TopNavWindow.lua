local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Widget = BUILib.Widget

local BAR = { height = 40, titleX = 16, titleSize = 13, logo = 20, logoGap = 10, button = 28, glyph = 14, edge = 9 }
local CARD = { height = 40, fade = 90, logo = 32, text = 15, gap = 8, split = 16, splitLeft = 16, splitRight = 12 }
local NAV = { inset = 12, top = 22 }
local FOOTER = { height = 56, gap = 8 }
local BUTTON = { height = 30, dot = 8, dotX = 12, textX = 14, dotTextX = 26, pad = 14 }
local INSET = 16
local PAGE = { margin = 48, minHeight = 240 }

local function BarIcon(window, parent, glyph, tooltip, onClick)
	local icon = Controls.Icon(parent, { size = BAR.button, iconScale = BAR.glyph / BAR.button, texture = BUILib.GetLibMedia(glyph), tooltip = tooltip, onClick = onClick })
	local button = Widget.Unwrap(icon)
	window:Bind(button, function() icon:SetIdleColor(window:Color('barIcon')) end)

	local hover = window:Fill(button, 'hover')
	hover:SetAllPoints()
	hover:Hide()
	button:HookScript('OnEnter', function() hover:Show() end)
	button:HookScript('OnLeave', function() hover:Hide() end)
	return button
end

local function CardFrame(window, onRestore)
	local frame = window.frame
	local card = CreateFrame('Button', nil, UIParent)
	card:SetHeight(CARD.height)
	card:SetFrameStrata(frame:GetFrameStrata())
	card:SetFrameLevel(frame:GetFrameLevel())
	card:SetMovable(true)
	card:SetClampedToScreen(true)
	card:RegisterForDrag('LeftButton')
	card:SetScript('OnDragStart', card.StartMoving)
	card:SetScript('OnDragStop', function()
		card:StopMovingOrSizing()
		Widget.PinToPixels(card)
	end)
	card:SetScript('OnClick', onRestore)
	card:Hide()
	card._paintOwner = frame
	Layout.FadedBand(card, CARD.fade)
	return card
end

-- what's left of the window when it's minimized. hands back the function that does it
local function MinimizedCard(window, config, windowClose)
	local frame = window.frame
	local isMinimized = false
	local closedCallbacks = {}

	local function Closed()
		for _, callback in ipairs(closedCallbacks) do callback() end
	end

	local card = CardFrame(window, config.card.onRestore)
	local logo = Widget.SharpPicture(card, config.icon, CARD.logo)
	logo:SetPoint('LEFT')
	local heading = window:Text(card, '', CARD.text, 'barText')
	heading:SetPoint('LEFT', logo, 'RIGHT', CARD.gap, 0)

	local function HideCard()
		isMinimized = false
		card:Hide()
	end

	local close = Controls.SharpButton(card, 'cross', BAR.button, 'Close', function()
		HideCard()
		Closed()
	end)
	close:SetPoint('RIGHT')
	local open = Controls.SharpButton(card, 'open', BAR.button, 'Open', config.card.onRestore)
	open:SetPoint('RIGHT', close, 'LEFT', -CARD.gap, 0)
	local split = Layout.BandSplit(card, CARD.split)
	split:SetPoint('RIGHT', open, 'LEFT', -CARD.splitRight, 0)

	local function FitCard()
		local right = CARD.splitLeft + CARD.splitRight + BAR.button * 2 + CARD.gap
		card:SetWidth(Widget.EvenSize(logo:GetWidth() + CARD.gap + heading:GetStringWidth() + right))
	end

	frame:HookScript('OnShow', HideCard)
	frame:HookScript('OnHide', function()
		if not isMinimized then Closed() end
	end)

	function window:OnClosed(callback)
		table.insert(closedCallbacks, callback)
	end

	return function()
		-- both close buttons end up in the same spot
		local x, y = windowClose:GetCenter()
		isMinimized = true
		frame:Hide()

		card:SetScale(frame:GetScale())
		Widget.RefreshHairlines()
		heading:SetText(config.card.heading())
		FitCard()
		card:ClearAllPoints()
		card:SetPoint('TOPRIGHT', UIParent, 'BOTTOMLEFT', x + BAR.button / 2, y + CARD.height / 2)
		Widget.PinToPixels(card)
		card:Show()
	end
end

local function TitleBar(window, config)
	local bar = CreateFrame('Frame', nil, window.frame)
	Widget.PixelPoint(bar, 'TOPLEFT', nil, nil, 1, -1)
	Widget.PixelPoint(bar, 'TOPRIGHT', nil, nil, -1, -1)
	bar:SetHeight(BAR.height)
	window:DragWith(bar)
	window:Fill(bar, 'bar'):SetAllPoints()

	if config.brand ~= false then
		local logo = bar:CreateTexture(nil, 'ARTWORK')
		logo:SetSize(BAR.logo, BAR.logo)
		logo:SetPoint('LEFT', BAR.titleX, 0)
		logo:SetTexture(config.icon)
		window:Text(bar, Widget.StripColorCodes(config.title), BAR.titleSize, 'barText'):SetPoint('LEFT', logo, 'RIGHT', BAR.logoGap, 0)
		if config.onLogoRightClick then
			local button = CreateFrame('Button', nil, bar)
			button:SetAllPoints(logo)
			button:RegisterForClicks('RightButtonUp')
			button:SetScript('OnClick', config.onLogoRightClick)
			Layout.RowTip(button, config.logoTip)
		end
	end

	local close = BarIcon(window, bar, 'x', 'Close', function() window:Hide() end)
	close:SetPoint('RIGHT', -BAR.edge, 0)
	if not config.card then return end

	local Minimize
	BarIcon(window, bar, 'minus', 'Minimize', function() Minimize() end):SetPoint('RIGHT', close, 'LEFT')
	Minimize = MinimizedCard(window, config, close)
end

-- pages nobody put in a section go at the bottom
local function NavGroups(nav)
	local groups, isPlaced = {}, {}

	local function AddGroup(title, pageIDs)
		local items = {}
		for _, pageID in ipairs(pageIDs) do
			local page = nav.pages[pageID]
			if page and not page.hidden and not isPlaced[pageID] then
				isPlaced[pageID] = true
				table.insert(items, { id = pageID, label = Widget.StripColorCodes(page.buttonText or page.title), icon = page.icon })
			end
		end
		if #items > 0 then table.insert(groups, { title = title, items = items }) end
	end

	for _, section in ipairs(nav.sections) do AddGroup(section.header, section.ids) end
	AddGroup(nil, nav.pageOrder)
	return groups
end

local function Sidebar(window, width, footerHeight)
	local sidebar = CreateFrame('Frame', nil, window.frame)
	sidebar:SetPoint('TOPLEFT', 1, -(BAR.height + 1))
	Widget.PixelPoint(sidebar, 'BOTTOMLEFT', nil, nil, 1, 1)
	sidebar:SetWidth(width)
	window:Fill(sidebar, 'sidebar'):SetAllPoints()

	local edge = window:Fill(sidebar, 'sidebarEdge', 'ARTWORK')
	edge:SetPoint('TOPRIGHT', 0, -INSET)
	edge:SetPoint('BOTTOMRIGHT', 0, footerHeight + INSET)
	Widget.HairlineWidth(edge)

	window.sidebar = sidebar
	function window:SetNavStyle(nav)
		local rail = Layout.Rail(self, sidebar, width - NAV.inset * 2, {
			groups = NavGroups(nav),
			onSelect = function(item) nav.showPage(item.id) end,
		})
		rail.frame:SetPoint('TOPLEFT', NAV.inset, -NAV.top)
		self:SetMinimum('nav', 0, BAR.height + NAV.top + rail.height + FOOTER.height)
		return rail
	end
end

local function FooterButton(window, kit, footer, spec)
	local button = CreateFrame('Button', nil, footer)
	window:Fill(button, 'secondary'):SetAllPoints()
	kit.Hover(button)

	local textX = BUTTON.textX
	local dot
	if spec.indicator then
		dot = window:Fill(button, 'faint', 'OVERLAY')
		dot:SetSize(BUTTON.dot, BUTTON.dot)
		dot:SetPoint('LEFT', BUTTON.dotX, 0)
		textX = BUTTON.dotTextX
	end

	local label = kit.Text(button, spec.text, 12, 'secondaryText')
	label:SetPoint('LEFT', textX, 0)
	button:SetSize(Widget.EvenSize(textX + label:GetStringWidth() + BUTTON.pad), BUTTON.height)
	button:SetScript('OnClick', function() spec.callback() end)

	function button:SetActive(active)
		if dot then window:Paint(dot, active and 'accent' or 'faint') end
		window:Paint(label, active and 'text' or 'secondaryText')
	end

	return button
end

local function Footer(window, buttons, sidebarWidth, version)
	local footer = CreateFrame('Frame', nil, window.frame)
	footer:SetPoint('BOTTOMLEFT', sidebarWidth + 1, 1)
	Widget.PixelPoint(footer, 'BOTTOMRIGHT', nil, nil, -1, 1)
	footer:SetHeight(FOOTER.height)

	local rule = window:Fill(footer, 'rule', 'ARTWORK')
	rule:SetPoint('TOPLEFT', INSET, 0)
	rule:SetPoint('TOPRIGHT', -INSET, 0)
	Widget.HairlineHeight(rule)

	window.footerVersion = window:Text(footer, 'v' .. version, 12, 'faint')
	window.footerVersion:SetPoint('LEFT', INSET, 0)

	local kit = Layout.TableKit(window)
	window.footerButtons = {}
	for index = #buttons, 1, -1 do
		local spec = buttons[index]
		local button = FooterButton(window, kit, footer, spec)
		if window.footerLeftmost then
			button:SetPoint('RIGHT', window.footerLeftmost, 'LEFT', -FOOTER.gap, 0)
		else
			button:SetPoint('RIGHT', -INSET, 0)
		end
		window.footerButtons[spec.key] = button
		window.footerLeftmost = button
	end
end

function Layout.TopNavWindow(config)
	local window = Layout.WindowFrame(config)
	local sidebarWidth = config.sidebarWidth or 0
	local footerHeight = config.footerButtons and FOOTER.height or 0

	TitleBar(window, config)
	if config.sidebarWidth then Sidebar(window, sidebarWidth, footerHeight) end
	if config.footerButtons then Footer(window, config.footerButtons, sidebarWidth, config.version) end

	window.content = CreateFrame('Frame', nil, window.frame)
	window.content:SetPoint('TOPLEFT', sidebarWidth + 1, -(BAR.height + 1))
	window.content:SetPoint('BOTTOMRIGHT', -1, footerHeight + 1)

	window:SetMinimum('page', config.pageWidth + PAGE.margin + sidebarWidth, BAR.height + footerHeight + PAGE.minHeight)
	function window:SetContentMinSize(width, height)
		self:SetMinimum('content', width + 2 + sidebarWidth, height + BAR.height + footerHeight + 2)
	end

	return window
end
