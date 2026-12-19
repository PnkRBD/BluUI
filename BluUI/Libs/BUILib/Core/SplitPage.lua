local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local PREVIEW_HEIGHT = 240
local BLOCK_GAP = 12
local HEAD_HEIGHT = 44
local HEAD_GAP = 20
local ICON_SIZE = 18
local BADGE_SIZE = 44
local BADGE_FILL_ALPHA = 0.16
local BADGE_EDGE_ALPHA = 0.45
local TITLE_X = 58
local ENABLE_GAP = 12
local SEARCH_GAP = 20
local CARD_RADIUS = 8
local INSET_RADIUS = 6
local CARD_PAD = 16
local SELECT_HEIGHT = 34
local SELECT_PAD = 12
local SELECT_ICON = 14
local SELECT_GAP = 12
local SELECT_DIVIDER_INSET = 8
local SELECT_CHEVRON = 9
local SELECT_CHEVRON_GAP = 8
local SELECT_MENU_WIDTH = 220
local QUARTER_TURN = math.pi / 2
local LIVE_DOT = 7
local LIVE_Y = 22
local LIVE_GAP = 10
local STAGE_TOP = 42
local STAGE_INSET = 12
local STAGE_CAPTION = 12
local LINK_HEIGHT = 20
local WHITE = { 1, 1, 1, 1 }

local Stack = {}

function Stack:Add(item)
	self.items[#self.items + 1] = item
end

function Stack:Filter(query)
	for _, item in ipairs(self.items) do
		item.filtered = not (item:Filter(query) or query == '')
	end
end

function Stack:Measure(width)
	local y, placed = 0, false
	for _, item in ipairs(self.items) do
		item:SetShown(not item.filtered)
		if not item.filtered then
			if placed then y = y + BLOCK_GAP end
			local height = item:Measure()
			item:ClearAllPoints()
			item:SetPoint('TOPLEFT', 0, -y)
			item:SetSize(width, height)
			y = y + height
			placed = true
		end
	end
	return y
end

local function AccentTint(alpha)
	return function(region)
		local red, green, blue = Theme.GetAccent()
		region:SetVertexColor(red, green, blue, alpha)
	end
end

Layout.TableKitExtensions[#Layout.TableKitExtensions + 1] = function(kit, window)
	function kit.BoardItem(parent, width, build)
		local item = CreateFrame('Frame', nil, parent)
		local board = build(kit, item, width)
		local query = ''
		function item:Filter(text)
			query = text
			return board:Layout(0, query) > 0
		end
		function item:Measure()
			return board:Layout(0, query)
		end
		function item:SetLast(last)
			board:SetLast(last)
		end
		return item
	end

	function kit.Select(parent, spec)
		local button = CreateFrame('Button', nil, parent)
		button:SetHeight(SELECT_HEIGHT)
		local edge = Widget.DrawOutline(button, INSET_RADIUS, WHITE, 'BACKGROUND', 1)
		window:Paint(edge, 'cardEdge')

		kit.Glyph(button, spec.icon, SELECT_ICON, 'text'):SetPoint('LEFT', SELECT_PAD, 0)
		local x = SELECT_PAD + SELECT_ICON + SELECT_GAP
		local label = kit.Text(button, spec.label, 12, 'text')
		label:SetPoint('LEFT', x, 0)
		local divider = kit.Fill(button, 'cardEdge', 'ARTWORK')
		divider:SetSize(1, SELECT_HEIGHT - SELECT_DIVIDER_INSET * 2)
		divider:SetPoint('LEFT', label, 'RIGHT', SELECT_GAP, 0)
		local value = kit.Text(button, '', 12, 'text')
		value:SetPoint('LEFT', divider, 'RIGHT', SELECT_GAP, 0)
		local chevron = kit.Glyph(button, 'dropdown', SELECT_CHEVRON, 'muted')
		chevron:SetPoint('LEFT', value, 'RIGHT', SELECT_CHEVRON_GAP, 0)

		window:Bind(button, function()
			value:SetText(spec.value())
			button:SetWidth(math.ceil(x + label:GetStringWidth() + SELECT_GAP * 2 + 1 + value:GetStringWidth() + SELECT_CHEVRON_GAP + SELECT_CHEVRON + SELECT_PAD))
		end)
		button:SetScript('OnEnter', function()
			window:Paint(edge, 'faint')
			window:Paint(chevron, 'text')
		end)
		button:SetScript('OnLeave', function()
			window:Paint(edge, 'cardEdge')
			window:Paint(chevron, 'muted')
		end)
		button:SetScript('OnClick', function(self)
			chevron:SetRotation(QUARTER_TURN * 2)
			Controls.ContextMenu(spec.items(), {
				anchor = self, width = math.max(self:GetWidth(), SELECT_MENU_WIDTH), offsetY = -4, window = window,
				onClose = function() chevron:SetRotation(0) end,
			})
		end)
		return button
	end
end

local function Header(kit, window, head, spec, onSearch)
	local badge = CreateFrame('Frame', nil, head)
	badge:SetSize(BADGE_SIZE, BADGE_SIZE)
	badge:SetPoint('TOPLEFT')
	local badgeFill, badgeEdge = Widget.DrawCardShape(badge, CARD_RADIUS, WHITE, WHITE, 'ARTWORK', 0, 0)
	window:Paint(badgeFill, AccentTint(BADGE_FILL_ALPHA))
	window:Paint(badgeEdge, AccentTint(BADGE_EDGE_ALPHA))
	kit.Glyph(badge, spec.icon, ICON_SIZE, 'text', 'OVERLAY'):SetPoint('CENTER')

	local title = kit.Text(head, spec.title, 22, 'text')
	title:SetPoint('TOPLEFT', TITLE_X, -1)
	kit.Text(head, spec.subtitle, 12, 'muted'):SetPoint('TOPLEFT', title, 'BOTTOMLEFT')

	local search = kit.Search(head, spec.placeholder, onSearch)
	search:SetPoint('TOPRIGHT', 0, -(BADGE_SIZE - search:GetHeight()) / 2)

	local switch = kit.Switch(head, spec.enable.get, function(value)
		spec.enable.set(value)
		window:Repaint()
	end)
	switch:SetPoint('RIGHT', search, 'LEFT', -SEARCH_GAP, 0)
	kit.Text(head, 'Enabled', 13, 'text'):SetPoint('RIGHT', switch, 'LEFT', -ENABLE_GAP, 0)
end

local function PreviewCard(kit, window, parent, width, spec)
	local card = CreateFrame('Frame', nil, parent)
	card:SetPoint('TOPLEFT')
	card:SetSize(width, PREVIEW_HEIGHT)
	local fill, edge = Widget.DrawCardShape(card, CARD_RADIUS, WHITE, WHITE, 'BACKGROUND', 0, 0)
	window:Paint(fill, 'card')
	window:Paint(edge, 'cardEdge')
	local dot = kit.Disc(card, LIVE_DOT, 'positive')
	dot:SetPoint('CENTER', card, 'TOPLEFT', CARD_PAD + LIVE_DOT / 2, -LIVE_Y)
	kit.Text(card, spec.title:upper(), 10, 'muted'):SetPoint('LEFT', dot, 'RIGHT', LIVE_GAP, 0)

	local stage = CreateFrame('Frame', nil, card)
	stage:SetPoint('TOPLEFT', STAGE_INSET, -STAGE_TOP)
	stage:SetPoint('BOTTOMRIGHT', -STAGE_INSET, STAGE_INSET)
	stage:SetClipsChildren(true)

	local caption = kit.Text(stage, spec.caption, 12, 'text')
	caption:SetShadowColor(0, 0, 0, 0.9)
	caption:SetShadowOffset(1, -1)
	caption:SetPoint('BOTTOM', 0, STAGE_CAPTION)

	local button = CreateFrame('Button', nil, card)
	button:SetHeight(LINK_HEIGHT)
	button:SetPoint('RIGHT', card, 'TOPRIGHT', -CARD_PAD, -LIVE_Y)
	local label = kit.Text(button, spec.action.text, 11, 'muted')
	label:SetPoint('RIGHT')
	window:Bind(button, function() button:SetWidth(math.ceil(label:GetStringWidth())) end)
	button:SetScript('OnEnter', function() window:Paint(label, 'text') end)
	button:SetScript('OnLeave', function() window:Paint(label, 'muted') end)
	button:SetScript('OnClick', spec.action.onClick)

	spec.build(stage, kit)
	return card
end

function Layout.SplitPage(tab, shell, spec)
	local window = shell.window
	local kit = Layout.TableKit(window)
	local width = tab.width
	local block = CreateFrame('Frame', nil, tab.child)
	block:SetWidth(width)

	PreviewCard(kit, window, block, width, spec.preview)
	local main = Mixin(CreateFrame('Frame', nil, block), Stack)
	main.items = {}
	for _, item in ipairs(spec.build(kit, main, width)) do main:Add(item) end
	Layout.DisableWhen(window, spec.disabled, block, { block }):SetAllPoints()

	local query = ''
	local head = CreateFrame('Frame', nil, tab.pinned)
	head:SetPoint('TOPLEFT')
	head:SetSize(width, HEAD_HEIGHT)
	Header(kit, window, head, spec, function(text)
		if text == query then return end
		query = text
		main:Filter(query)
		kit.Relayout()
	end)
	tab:SetPinnedHeight(HEAD_HEIGHT + HEAD_GAP)
	local Align = Layout.AlignPinned(tab, head, block)

	local function MarkLast()
		local last
		for _, item in ipairs(main.items) do
			if not item.filtered then last = item end
		end
		for _, item in ipairs(main.items) do item:SetLast(item == last) end
	end

	local function Resize()
		MarkLast()
		local height = main:Measure(width)
		main:ClearAllPoints()
		main:SetPoint('TOPLEFT', 0, -PREVIEW_HEIGHT)
		main:SetSize(width, height)
		block:SetHeight(PREVIEW_HEIGHT + height)
		block.layoutHeight = PREVIEW_HEIGHT + height
		BUILib.Defer(function()
			Align()
			tab:Refresh()
		end)
	end
	kit.Relayout = Resize
	tab.frame:HookScript('OnShow', Resize)

	Resize()
	Layout.Add(tab, block, -Layout.DEFAULT_PADDING)
	Align()
	tab:Refresh()
end
