local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Widget = BUILib.Widget

local PREVIEW_HEIGHT = 290
local ENABLE_GAP = 12
local INSET_RADIUS = 6
local CARD_PAD = 16
local ART_CROP = 0.08
local ART_SHADE_HEIGHT = 100
local ART_SHADE = { 0, 0, 0, 0.6 }
local ART_CLEAR = { 0, 0, 0, 0 }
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
local TITLE_Y = 30
local TITLE_SIZE = 24
local LIVE_Y = 60
local LIVE_GAP = 10
local STAGE_TOP = 80
local STAGE_INSET = 12
local STAGE_CAPTION = 12
local LINK_HEIGHT = 20
local WHITE = { 1, 1, 1, 1 }

local Stack = {}

function Stack:Add(item)
	self.items[#self.items + 1] = item
end

function Stack:Measure(width)
	local y = 0
	for _, item in ipairs(self.items) do
		local height = item:Measure()
		item:ClearAllPoints()
		item:SetPoint('TOPLEFT', 0, -y)
		item:SetSize(width, height)
		y = y + height
	end
	return y
end

Layout.TableKitExtensions[#Layout.TableKitExtensions + 1] = function(kit, window)
	function kit.BoardItem(parent, width, build)
		local item = CreateFrame('Frame', nil, parent)
		local board = build(kit, item, width)
		-- boards pad their own top, bottom too is a canyon
		board:SetLast(true)
		function item:Measure()
			return board:Layout(0, '')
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

local function CardEdges(kit, card)
	local top, bottom = kit.Fill(card, 'cardEdge', 'BORDER'), kit.Fill(card, 'cardEdge', 'BORDER')
	local left, right = kit.Fill(card, 'cardEdge', 'BORDER'), kit.Fill(card, 'cardEdge', 'BORDER')
	top:SetPoint('TOPLEFT')
	top:SetPoint('TOPRIGHT')
	bottom:SetPoint('BOTTOMLEFT')
	bottom:SetPoint('BOTTOMRIGHT')
	left:SetPoint('TOPLEFT')
	left:SetPoint('BOTTOMLEFT')
	right:SetPoint('TOPRIGHT')
	right:SetPoint('BOTTOMRIGHT')
	Widget.HairlineHeight(top)
	Widget.HairlineHeight(bottom)
	Widget.HairlineWidth(left)
	Widget.HairlineWidth(right)
end

local function CardArt(card, width, artName)
	local picture = card:CreateTexture(nil, 'BACKGROUND', nil, 1)
	picture:SetAllPoints()
	local shade = card:CreateTexture(nil, 'BACKGROUND', nil, 2)
	shade:SetPoint('TOPLEFT')
	shade:SetPoint('TOPRIGHT')
	shade:SetHeight(ART_SHADE_HEIGHT)
	shade:SetTexture(Widget.WHITE)
	Widget.PaintGradient(shade, 'VERTICAL', ART_SHADE, ART_CLEAR)

	-- no spec yet = no art, you get the plain card
	local function Refresh()
		local name = artName()
		local info = name and C_Texture.GetAtlasInfo(name)
		picture:SetShown(info ~= nil)
		if not info then return end
		local span = info.bottomTexCoord - info.topTexCoord
		local shown = span * (PREVIEW_HEIGHT / width) * (info.width / info.height)
		local top = info.topTexCoord + (span - shown) * ART_CROP
		picture:SetTexture(info.file or info.filename)
		picture:SetTexCoord(info.leftTexCoord, info.rightTexCoord, top, top + shown)
	end
	card:SetScript('OnShow', Refresh)
	Refresh()
end

local function Shadow(label)
	label:SetShadowColor(0, 0, 0, 0.9)
	label:SetShadowOffset(1, -1)
	return label
end

local function HeroTop(kit, window, card, spec)
	Shadow(kit.Text(card, spec.title, TITLE_SIZE, 'text')):SetPoint('LEFT', card, 'TOPLEFT', CARD_PAD, -TITLE_Y)
	local switch = kit.Switch(card, spec.enable.get, function(value)
		spec.enable.set(value)
		window:Repaint()
	end)
	switch:SetPoint('RIGHT', card, 'TOPRIGHT', -CARD_PAD, -TITLE_Y)
	Shadow(kit.Text(card, 'Enabled', 13, 'text')):SetPoint('RIGHT', switch, 'LEFT', -ENABLE_GAP, 0)
end

local function PreviewCard(kit, window, parent, width, page)
	local spec = page.preview
	local card = CreateFrame('Frame', nil, parent)
	card:SetPoint('TOPLEFT')
	card:SetSize(width, PREVIEW_HEIGHT)
	kit.Fill(card, 'card', 'BACKGROUND'):SetAllPoints()
	CardArt(card, width, spec.art)
	CardEdges(kit, card)
	HeroTop(kit, window, card, page)
	local dot = kit.Disc(card, LIVE_DOT, 'positive')
	dot:SetPoint('CENTER', card, 'TOPLEFT', CARD_PAD + LIVE_DOT / 2, -LIVE_Y)
	Shadow(kit.Text(card, spec.title:upper(), 10, 'text')):SetPoint('LEFT', dot, 'RIGHT', LIVE_GAP, 0)

	local stage = CreateFrame('Frame', nil, card)
	stage:SetPoint('TOPLEFT', STAGE_INSET, -STAGE_TOP)
	stage:SetPoint('BOTTOMRIGHT', -STAGE_INSET, STAGE_INSET)
	stage:SetClipsChildren(true)

	Shadow(kit.Text(stage, spec.caption, 12, 'text')):SetPoint('BOTTOM', 0, STAGE_CAPTION)

	local button = CreateFrame('Button', nil, card)
	button:SetHeight(LINK_HEIGHT)
	button:SetPoint('RIGHT', card, 'TOPRIGHT', -CARD_PAD, -LIVE_Y)
	local label = Shadow(kit.Text(button, spec.action.text, 11, 'text'))
	label:SetPoint('RIGHT')
	window:Bind(button, function() button:SetWidth(math.ceil(label:GetStringWidth())) end)
	button:SetScript('OnEnter', function() window:Paint(label, 'accent') end)
	button:SetScript('OnLeave', function() window:Paint(label, 'text') end)
	button:SetScript('OnClick', spec.action.onClick)

	spec.build(stage, kit)
	-- only the stage, or you can't switch it back on
	Layout.DisableWhen(window, page.disabled, stage, { stage }):SetAllPoints()
end

function Layout.SplitPage(tab, shell, spec)
	local window = shell.window
	local kit = Layout.TableKit(window)
	local width = tab.width
	local block = CreateFrame('Frame', nil, tab.child)
	block:SetWidth(width)

	PreviewCard(kit, window, block, width, spec)
	local main = Mixin(CreateFrame('Frame', nil, block), Stack)
	main.items = {}
	for _, item in ipairs(spec.build(kit, main, width)) do main:Add(item) end
	Layout.DisableWhen(window, spec.disabled, main, { main }):SetAllPoints()

	local function Resize()
		local height = main:Measure(width)
		main:ClearAllPoints()
		main:SetPoint('TOPLEFT', 0, -PREVIEW_HEIGHT)
		main:SetSize(width, height)
		block:SetHeight(PREVIEW_HEIGHT + height)
		block.layoutHeight = PREVIEW_HEIGHT + height
		BUILib.Defer(function() tab:Refresh() end)
	end
	kit.Relayout = Resize
	tab.frame:HookScript('OnShow', Resize)

	Resize()
	Layout.Add(tab, block, -Layout.DEFAULT_PADDING)
	tab:Refresh()
end
