local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Widget = BUILib.Widget

local INSET_RADIUS = 6
local CARD_PAD = 16
-- share of the width
local ART_EDGE = 0.022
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
local LIVE_Y = 20
local LIVE_GAP = 8
local STAGE_CAPTION = 24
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

local function CardArt(card, width, height, art)
	local picture = card:CreateTexture(nil, 'BACKGROUND', nil, 1)
	picture:SetAllPoints()
	if art.file then
		-- our own pictures are twice as wide as tall, show the middle
		local cut = (1 - 2 * height / width) / 2
		picture:SetTexture(art.file)
		picture:SetTexCoord(0, 1, cut, 1 - cut)
		return
	end
	local info = C_Texture.GetAtlasInfo(art.atlas)
	if not info then return end
	-- blizzard baked a dark smudge around it, cut that off
	local edge = info.width * ART_EDGE
	local acrossPixel = (info.rightTexCoord - info.leftTexCoord) / info.width
	local downPixel = (info.bottomTexCoord - info.topTexCoord) / info.height
	local top = info.topTexCoord + (edge + info.height * art.top) * downPixel
	local shown = (info.width - edge * 2) * height / width * downPixel
	picture:SetTexture(info.file or info.filename)
	picture:SetTexCoord(info.leftTexCoord + edge * acrossPixel, info.rightTexCoord - edge * acrossPixel, top, top + shown)
	picture:SetVertexColor(art.shade, art.shade, art.shade)
end

Layout.TableKitExtensions[#Layout.TableKitExtensions + 1] = function(kit, window)
	function kit.Shadowed(parent, text, size)
		local label = kit.Text(parent, text, size, 'text')
		label:SetShadowColor(0, 0, 0, 0.9)
		label:SetShadowOffset(1, -1)
		return label
	end

	function kit.ArtCard(parent, width, height, art, title)
		local card = CreateFrame('Frame', nil, parent)
		card:SetSize(width, height)
		kit.Fill(card, 'card', 'BACKGROUND'):SetAllPoints()
		if art then CardArt(card, width, height, art) end
		if not title then return card end
		local dot = kit.Disc(card, LIVE_DOT, 'positive')
		dot:SetPoint('LEFT', card, 'TOPLEFT', CARD_PAD, -LIVE_Y)
		kit.Shadowed(card, title:upper(), 10):SetPoint('LEFT', dot, 'RIGHT', LIVE_GAP, 0)
		return card
	end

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

local function PreviewStage(kit, window, card, page)
	local stage = CreateFrame('Frame', nil, card)
	stage:SetAllPoints()
	stage:SetClipsChildren(true)
	kit.Shadowed(stage, page.preview.caption, 12):SetPoint('BOTTOM', 0, STAGE_CAPTION)

	page.preview.build(stage, kit)
	Layout.DisableWhen(window, page.disabled, card, { card }):SetAllPoints()
end

function Layout.SplitPage(tab, shell, spec)
	local window = shell.window
	local kit = Layout.TableKit(window)
	local width = tab.width
	local block = CreateFrame('Frame', nil, tab.child)
	block:SetWidth(width)

	-- same head as the rail pages, or the page jumps when you switch
	local _, _, Align = Layout.PinnedHead(tab, kit, {
		plain = true,
		title = spec.title,
		tools = { { icon = 'enable', get = spec.enable.get, set = spec.enable.set } },
		preview = {
			title = spec.preview.title,
			art = spec.preview.art,
			build = function(card) PreviewStage(kit, window, card, spec) end,
		},
	}, block)

	local main = Mixin(CreateFrame('Frame', nil, block), Stack)
	main:SetPoint('TOPLEFT')
	main.items = {}
	for _, item in ipairs(spec.build(kit, main, width)) do main:Add(item) end
	Layout.DisableWhen(window, spec.disabled, main, { main }):SetAllPoints()

	local function Resize()
		local height = main:Measure(width)
		main:SetSize(width, height)
		block:SetHeight(height)
		block.layoutHeight = height
		BUILib.Defer(function()
			Align()
			tab:Refresh()
		end)
	end
	tab.frame:HookScript('OnShow', Resize)

	Resize()
	Layout.Add(tab, block, -Layout.DEFAULT_PADDING)
	Align()
	tab:Refresh()
end
