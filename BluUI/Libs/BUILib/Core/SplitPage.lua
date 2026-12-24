local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Widget = BUILib.Widget

local LIVE = { dot = 7, x = 16, y = 20, gap = 8 }
local CAPTION_Y = 24
local SELECT = { height = 34, radius = 6, pad = 12, icon = 14, gap = 12, dividerInset = 8, chevron = 9, chevronGap = 8, menuWidth = 220 }
-- share of the width
local ART_EDGE = 0.022

-- our own pictures are twice as wide as tall, show the middle
local function FileArt(picture, width, height, art)
	local cut = (1 - 2 * height / width) / 2
	picture:SetTexture(art.file)
	picture:SetTexCoord(0, 1, cut, 1 - cut)
end

-- blizzard baked a dark smudge around it, cut that off
local function AtlasArt(picture, width, height, art)
	local atlas = C_Texture.GetAtlasInfo(art.atlas)
	if not atlas then return end

	local edge = atlas.width * ART_EDGE
	local acrossPixel = (atlas.rightTexCoord - atlas.leftTexCoord) / atlas.width
	local downPixel = (atlas.bottomTexCoord - atlas.topTexCoord) / atlas.height
	local top = atlas.topTexCoord + (edge + atlas.height * art.top) * downPixel
	local shown = (atlas.width - edge * 2) * height / width * downPixel
	picture:SetTexture(atlas.file or atlas.filename)
	picture:SetTexCoord(atlas.leftTexCoord + edge * acrossPixel, atlas.rightTexCoord - edge * acrossPixel, top, top + shown)
	picture:SetVertexColor(art.shade, art.shade, art.shade)
end

Layout.ExtendKit(function(kit, window)
	function kit.Shadowed(parent, text, size)
		local label = kit.Text(parent, text, size, 'text')
		BUILib.ShadowText(label, 1, 0.9)
		return label
	end

	function kit.ArtCard(parent, width, height, art, title)
		local card = CreateFrame('Frame', nil, parent)
		card:SetSize(width, height)
		kit.Fill(card, 'card'):SetAllPoints()

		if art then
			local picture = card:CreateTexture(nil, 'BACKGROUND', nil, 1)
			picture:SetAllPoints()
			local PaintArt = art.file and FileArt or AtlasArt
			PaintArt(picture, width, height, art)
		end

		if title then
			local dot = kit.Disc(card, LIVE.dot, 'positive')
			dot:SetPoint('LEFT', card, 'TOPLEFT', LIVE.x, -LIVE.y)
			kit.Shadowed(card, title:upper(), 10):SetPoint('LEFT', dot, 'RIGHT', LIVE.gap, 0)
		end
		return card
	end

	function kit.BoardItem(parent, width, build)
		local item = CreateFrame('Frame', nil, parent)
		local board = build(kit, item, width)
		-- boards pad their own top, bottom too is a canyon
		board.isLast = true
		function item:Measure()
			return board:Layout(0, '')
		end
		return item
	end

	function kit.Select(parent, spec)
		local button = CreateFrame('Button', nil, parent)
		button:SetHeight(SELECT.height)
		local edge = window:Paint(Widget.DrawOutline(button, SELECT.radius, { 1, 1, 1, 1 }, 'BACKGROUND', 1), 'cardEdge')

		kit.Glyph(button, spec.icon, SELECT.icon, 'text'):SetPoint('LEFT', SELECT.pad, 0)
		local labelX = SELECT.pad + SELECT.icon + SELECT.gap
		local label = kit.Text(button, spec.label, 12, 'text')
		label:SetPoint('LEFT', labelX, 0)
		local divider = kit.Fill(button, 'cardEdge', 'ARTWORK')
		divider:SetSize(1, SELECT.height - SELECT.dividerInset * 2)
		divider:SetPoint('LEFT', label, 'RIGHT', SELECT.gap, 0)
		local value = kit.Text(button, '', 12, 'text')
		value:SetPoint('LEFT', divider, 'RIGHT', SELECT.gap, 0)
		local chevron = kit.Glyph(button, 'dropdown', SELECT.chevron, 'muted')
		chevron:SetPoint('LEFT', value, 'RIGHT', SELECT.chevronGap, 0)

		window:Bind(button, function()
			value:SetText(spec.value())
			local words = label:GetStringWidth() + SELECT.gap * 2 + 1 + value:GetStringWidth()
			button:SetWidth(math.ceil(labelX + words + SELECT.chevronGap + SELECT.chevron + SELECT.pad))
		end)

		button:SetScript('OnEnter', function()
			window:Paint(edge, 'faint')
			window:Paint(chevron, 'text')
		end)
		button:SetScript('OnLeave', function()
			window:Paint(edge, 'cardEdge')
			window:Paint(chevron, 'muted')
		end)
		button:SetScript('OnClick', function()
			chevron:SetRotation(math.pi)
			Controls.ContextMenu(spec.items(), {
				anchor = button,
				width = math.max(button:GetWidth(), SELECT.menuWidth),
				offsetY = -4,
				window = window,
				onClose = function() chevron:SetRotation(0) end,
			})
		end)
		return button
	end
end)

local function PreviewStage(kit, window, card, spec)
	local stage = CreateFrame('Frame', nil, card)
	stage:SetAllPoints()
	stage:SetClipsChildren(true)
	kit.Shadowed(stage, spec.preview.caption, 12):SetPoint('BOTTOM', 0, CAPTION_Y)
	spec.preview.build(stage, kit)
	Layout.DisableWhen(window, spec.disabled, card, { card }):SetAllPoints()
end

local function StackItems(items, width)
	local y = 0
	for _, item in ipairs(items) do
		local height = item:Measure()
		item:ClearAllPoints()
		item:SetPoint('TOPLEFT', 0, -y)
		item:SetSize(width, height)
		y = y + height
	end
	return y
end

function Layout.SplitPage(tab, shell, spec)
	local window = shell.window
	local kit = Layout.TableKit(window)

	-- same head as the rail pages, or the page jumps when you switch
	local head = Layout.PinnedHead(tab, kit, window, {
		plain = true,
		title = spec.title,
		tools = { { icon = 'enable', get = spec.enable.get, set = spec.enable.set } },
		preview = {
			title = spec.preview.title,
			art = spec.preview.art,
			build = function(card) PreviewStage(kit, window, card, spec) end,
		},
	})

	local main = CreateFrame('Frame', nil, head.block)
	main:SetPoint('TOPLEFT')
	local items = spec.build(kit, main, tab.width)
	Layout.DisableWhen(window, spec.disabled, main, { main }):SetAllPoints()

	local function Resize()
		local height = StackItems(items, tab.width)
		main:SetSize(tab.width, height)
		head.FitBlock(height)
	end
	tab.frame:HookScript('OnShow', Resize)

	Resize()
	head.AddBlock(-Layout.DEFAULT_PADDING)
end
