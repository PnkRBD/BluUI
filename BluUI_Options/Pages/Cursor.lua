local BUI = BluUI
local Layout = BUI.BUILibClient.Layout
local MouseCursor = BUI.MouseCursor
local Kit = BUI.OptionsKit
local Option = Kit.Option

local POINTER = { size = 18, tipX = 5, tipY = 2 }
-- pretend spells for the preview, in seconds
local SWIPES = { gcd = 1.2, cast = 1.8 }

local SHAPES = {
	{ value = 'line', text = 'Line' },
	{ value = 'brackets', text = 'Brackets' },
	{ value = 'dashes', text = 'Dashes' },
	{ value = 'double', text = 'Double' },
	{ value = 'dot', text = 'Dot' },
	{ value = 'circledot', text = 'Ring + dot' },
}
local SHAPE_BUTTON = { width = 126, height = 30, ring = 20, thickest = 3, biggestDot = 4, pad = 10, gap = 8 }
local TILE = { width = 60, height = 72, gap = 7, ring = 44, ringY = -6, nameY = 7 }
local SIZE_ROW = { height = 28, above = 12 }
local POPOVER_PAD = 16

local RINGS = {
	{ key = 'main', name = 'Main ring', about = 'Your primary cursor outline' },
	{ key = 'inner', name = 'Inner ring', about = 'Sits inside the main ring' },
	{ key = 'outer', name = 'Outer ring', about = 'Sits outside the main ring' },
}

local BEHAVIORS = {
	{ value = 'static', text = 'Always visible' },
	{ value = 'click', text = 'On click' },
	{ value = 'gcd', text = 'GCD swipe' },
	{ value = 'cast', text = 'Cast progress' },
}

-- the cottage after dark. top is how far down the picture starts
local PREVIEW_ART = { atlas = 'housing-dashboard-bg-empty', top = 0.15, shade = 0.85 }

local preview

local function Settings()
	return BUI.GetDB().cursor
end

local function IsOn()
	return BUI.IsModuleEnabled('cursor')
end

local PreviewMixin = {}

function PreviewMixin:UpdateRings()
	local level = self.holder:GetFrameLevel()
	for key, ring in pairs(self.rings) do
		local settings = Settings().slots[key]
		ring.kind = settings.enabled and settings.kind or 'none'
		ring.still:Hide()
		ring.cooldown:Hide()
		if ring.kind ~= 'none' then
			MouseCursor.StyleRing(ring, key, level)
			ring.still:SetShown(ring.kind == 'static' or (ring.kind == 'click' and self.isPressed))
		end
	end
end

function PreviewMixin:Press(isPressed)
	self.isPressed = isPressed
	for _, ring in pairs(self.rings) do
		if ring.kind == 'click' then
			ring.still:SetShown(isPressed)
		elseif isPressed and SWIPES[ring.kind] then
			ring.cooldown:Show()
			ring.cooldown:SetCooldown(GetTime(), SWIPES[ring.kind])
		end
	end
end

function PreviewMixin:Follow()
	local x, y = GetCursorPosition()
	if x == self.lastX and y == self.lastY then return end

	self.lastX, self.lastY = x, y
	local stage = self.stage
	local scale = stage:GetEffectiveScale()
	self.holder:SetPoint('CENTER', stage, 'BOTTOMLEFT', x / scale - stage:GetLeft(), y / scale - stage:GetBottom())
end

function PreviewMixin:Rest()
	self.stage:SetScript('OnUpdate', nil)
	self.lastX, self.lastY = nil, nil
	if self.isPressed then self:Press(false) end
	self.holder:SetPoint('CENTER', self.stage:GetParent(), 'CENTER')
	self.pointer:Show()
end

local function AddPointer(kit, holder)
	local layer = CreateFrame('Frame', nil, holder)
	layer:SetSize(1, 1)
	layer:SetPoint('CENTER')
	layer:SetFrameLevel(holder:GetFrameLevel() + 20)
	local pointer = kit.Glyph(layer, 'cursor', POINTER.size, 'text', 'OVERLAY')
	pointer:SetPoint('TOPLEFT', layer, 'CENTER', -POINTER.tipX, POINTER.tipY)
	return pointer
end

local function BuildPreview(stage, kit)
	local holder = CreateFrame('Frame', nil, stage)
	holder:SetSize(1, 1)
	holder:SetPoint('CENTER', stage:GetParent(), 'CENTER')
	local rings = {}
	for _, ring in ipairs(RINGS) do rings[ring.key] = MouseCursor.NewRing(holder) end

	preview = Mixin({ stage = stage, holder = holder, rings = rings, pointer = AddPointer(kit, holder), isPressed = false }, PreviewMixin)
	local view = preview
	local function Rest() view:Rest() end
	local function Follow() view:Follow() end

	stage:EnableMouse(true)
	stage:SetScript('OnEnter', function()
		view.pointer:Hide()
		stage:SetScript('OnUpdate', Follow)
	end)
	stage:SetScript('OnLeave', Rest)
	stage:SetScript('OnMouseDown', function(_, button)
		if button == 'LeftButton' then view:Press(true) end
	end)
	stage:SetScript('OnMouseUp', function(_, button)
		if button == 'LeftButton' then view:Press(false) end
	end)
	stage:HookScript('OnShow', function() view:UpdateRings() end)
	stage:HookScript('OnHide', Rest)
	view:UpdateRings()
end

local function Restyle()
	MouseCursor.Restyle()
	preview:UpdateRings()
end

local function Apply()
	MouseCursor.Apply()
	preview:UpdateRings()
end

local function RingColor(ring)
	local function Channels(settings)
		return settings.colorR, settings.colorG, settings.colorB, settings.alpha
	end

	return {
		kind = 'swatch', opacity = true, tooltip = 'Ring color',
		get = function() return Channels(ring) end,
		set = function(red, green, blue, alpha)
			ring.colorR, ring.colorG, ring.colorB, ring.alpha = red, green, blue, alpha
			Restyle()
		end,
		default = function() return Channels(BUI.FactoryOf(ring)) end,
	}
end

local function RingPicture(parent, size)
	local picture = CreateFrame('Frame', nil, parent)
	picture:SetSize(size, size)
	picture.ring = picture:CreateTexture(nil, 'ARTWORK')
	picture.dot = picture:CreateTexture(nil, 'ARTWORK')
	picture.ring:SetAllPoints()
	picture.dot:SetAllPoints()
	return picture
end

local function PaintPicture(picture, settings, shape, thickness, dotSize)
	local look = { shape = shape, thickness = thickness, dotSize = dotSize }
	MouseCursor.DrawRing(picture.ring, look, picture:GetWidth())
	MouseCursor.DrawDot(picture.dot, look, picture:GetWidth())
	picture.ring:SetVertexColor(settings.colorR, settings.colorG, settings.colorB)
	picture.dot:SetVertexColor(settings.colorR, settings.colorG, settings.colorB)
end

local function RestyleAndRepaint()
	Restyle()
	Kit.Repaint()
end

-- white outline on the one you have
local function ShapeTile(kit, parent, shape, settings)
	local tile = CreateFrame('Button', nil, parent)
	tile:SetSize(TILE.width, TILE.height)
	local edges = kit.Box(tile, 'input', 'inputEdge')
	kit.Hover(tile)
	local picture = RingPicture(tile, TILE.ring)
	picture:SetPoint('TOP', 0, TILE.ringY)
	kit.Text(tile, shape.text, 11, 'text'):SetPoint('BOTTOM', 0, TILE.nameY)
	tile:SetScript('OnClick', function()
		settings.shape = shape.value
		RestyleAndRepaint()
	end)

	kit.Bind(tile, function()
		local role = settings.shape == shape.value and 'text' or 'inputEdge'
		for _, edge in ipairs(edges) do Kit.Window():Paint(edge, role) end
		PaintPicture(picture, settings, shape.value, settings.thickness, settings.dotSize)
	end)
	return tile
end

local function SizeRow(kit, parent, settings, label, key, isOff)
	local row = CreateFrame('Frame', nil, parent)
	row:SetHeight(SIZE_ROW.height)
	kit.Text(row, label, 12, 'text'):SetPoint('LEFT')
	kit.Tool(row, Option(settings, nil, key, { min = 1, max = 10, step = 1, compact = true, onChange = RestyleAndRepaint })):SetPoint('RIGHT')
	Layout.DisableWhen(Kit.Window(), isOff, row, { row }):SetAllPoints(row)
	return row
end

local function BuildShapes(kit, settings, frame, x, y, width)
	for index, shape in ipairs(SHAPES) do
		local tile = ShapeTile(kit, frame, shape, settings)
		tile:SetPoint('TOPLEFT', x + (index - 1) * (TILE.width + TILE.gap), -y)
	end

	local top = y + TILE.height + SIZE_ROW.above
	local thickness = SizeRow(kit, frame, settings, 'Thickness', 'thickness', function() return settings.shape == 'dot' end)
	thickness:SetPoint('TOPLEFT', x, -top)
	thickness:SetWidth(width)
	local dot = SizeRow(kit, frame, settings, 'Dot size', 'dotSize', function() return settings.shape ~= 'dot' and settings.shape ~= 'circledot' end)
	dot:SetPoint('TOPLEFT', thickness, 'BOTTOMLEFT', 0, -SIZE_ROW.above / 2)
	dot:SetWidth(width)
	frame:SetHeight(top + SIZE_ROW.height * 2 + SIZE_ROW.above / 2 + POPOVER_PAD)
end

local function ShapeButton(kit, parent, ring, settings)
	local popover = {
		title = ring.name,
		width = #SHAPES * (TILE.width + TILE.gap) - TILE.gap + POPOVER_PAD * 2,
		build = function(frame, x, y, width) BuildShapes(kit, settings, frame, x, y, width) end,
	}

	local button = CreateFrame('Button', nil, parent)
	button:SetSize(SHAPE_BUTTON.width, SHAPE_BUTTON.height)
	kit.Box(button, 'input', 'inputEdge')
	kit.Hover(button)
	Layout.RowTip(button, 'Shape and size')
	button:SetScript('OnClick', function() kit.Popover(button, popover) end)

	local picture = RingPicture(button, SHAPE_BUTTON.ring)
	picture:SetPoint('LEFT', SHAPE_BUTTON.pad, 0)
	local label = kit.Text(button, '', 12, 'text', nil, 'control')
	label:SetPoint('LEFT', picture, 'RIGHT', SHAPE_BUTTON.gap, 0)
	kit.Glyph(button, 'dropdown', 9, 'text'):SetPoint('RIGHT', -12, 0)

	kit.Bind(button, function()
		PaintPicture(picture, settings, settings.shape, math.min(settings.thickness, SHAPE_BUTTON.thickest), math.min(settings.dotSize, SHAPE_BUTTON.biggestDot))
		for _, shape in ipairs(SHAPES) do
			if shape.value == settings.shape then label:SetText(shape.text) end
		end
	end)
	return button
end

local function RingShape(kit, ring, settings)
	-- the shipped profile is older than the shapes
	local shipped = BUI.Defaults.profile.cursor.slots[ring.key]
	return {
		build = function(parent) return ShapeButton(kit, parent, ring, settings) end,
		get = function() return settings.shape, settings.thickness, settings.dotSize end,
		set = function(shape, thickness, dotSize)
			settings.shape, settings.thickness, settings.dotSize = shape, thickness, dotSize
			Restyle()
		end,
		default = function() return shipped.shape, shipped.thickness, shipped.dotSize end,
	}
end

local function RingsBoard(kit, parent, width)
	local board = BUI.ResetLinkBoard(kit, kit.Board(parent, width, { compact = true, title = 'Rings' }), 'Reset all rings')
	for _, ring in ipairs(RINGS) do
		local settings = Settings().slots[ring.key]
		board:AddTools(ring.name, ring.about, {
			RingShape(kit, ring, settings),
			Option(settings, nil, 'kind', { entries = BEHAVIORS, width = 170, onChange = Apply }),
			RingColor(settings),
			{ title = ring.name, options = {
				Option(settings, 'Size offset', 'offset', {
					min = -40, max = 80, step = 1, onChange = Restyle,
					disabled = function() return not MouseCursor.UsesOffset(ring.key) end,
				}),
				Option(settings, 'Layer', 'zOrder', { min = 1, max = 10, step = 1, onChange = Restyle }),
			} },
			Option(settings, nil, 'enabled', { onChange = Apply }),
		})
	end
	return board
end

local function VisibilityItem(text, combatOnly)
	return {
		text = text,
		checked = Settings().combatOnly == combatOnly,
		callback = function()
			Settings().combatOnly = combatOnly
			MouseCursor.Refresh()
			Kit.Repaint()
		end,
	}
end

local function CursorBoard(kit, parent, width)
	local board = kit.Board(parent, width, { compact = true })
	local left, right = board:AddHalves()
	kit.RowTitle(left, 'Cursor size', nil, kit.ROW_INSET)
	local size = Option(Settings(), nil, 'size', { min = 8, max = 160, step = 1, onChange = Restyle })
	kit.Slider(left, 240, size):SetPoint('RIGHT', -kit.ROW_INSET, 0)

	kit.RowTitle(right, 'Show the rings', nil, kit.ROW_INSET)
	kit.Select(right, {
		icon = 'eye',
		label = 'Visibility',
		value = function() return Settings().combatOnly and 'In combat only' or 'Always shown' end,
		items = function() return { VisibilityItem('Always shown', false), VisibilityItem('In combat only', true) } end,
	}):SetPoint('RIGHT', -kit.ROW_INSET, 0)

	board:AddTools('Rings touch', 'The inner and outer ring sit right against the main one', {
		Option(Settings(), nil, 'touching', { onChange = Restyle }),
	})
	return board
end

BUI.PageEngine.RegisterPage('cursor', {
	title = 'Cursor',
	buttonText = 'Cursor',
	icon = 'cursor',
	OnBuild = function(pageFrame)
		local page = Layout.Page(pageFrame, 960)
		Layout.SplitPage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'Cursor',
			disabled = function() return not IsOn() end,
			enable = { get = IsOn, set = function(value) BUI.SetModuleEnabled('cursor', value) end },
			build = function(kit, main, width)
				return { kit.BoardItem(main, width, CursorBoard), kit.BoardItem(main, width, RingsBoard) }
			end,
			preview = {
				title = 'Live preview',
				caption = 'Move and click here to try it',
				art = PREVIEW_ART,
				build = BuildPreview,
			},
		})
		pageFrame._page = page
		page:AutoRefresh()
	end,
})
