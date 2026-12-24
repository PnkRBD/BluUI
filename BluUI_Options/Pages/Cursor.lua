local BUI = BluUI
local Layout = BUI.BUILibClient.Layout
local MouseCursor = BUI.MouseCursor
local Kit = BUI.OptionsKit
local Option = Kit.Option

local POINTER = { size = 18, tipX = 5, tipY = 2 }
-- pretend spells for the preview, in seconds
local SWIPES = { gcd = 1.2, cast = 1.8 }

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
		ring.texture:Hide()
		ring.cooldown:Hide()
		if ring.kind ~= 'none' then
			MouseCursor.StyleRing(ring, settings, level)
			ring.texture:SetShown(ring.kind == 'static' or (ring.kind == 'click' and self.isPressed))
		end
	end
end

function PreviewMixin:Press(isPressed)
	self.isPressed = isPressed
	for _, ring in pairs(self.rings) do
		if ring.kind == 'click' then
			ring.texture:SetShown(isPressed)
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

local function RingsBoard(kit, parent, width)
	local board = BUI.ResetLinkBoard(kit, kit.Board(parent, width, { compact = true, title = 'Rings' }), 'Reset all rings')
	for _, ring in ipairs(RINGS) do
		local settings = Settings().slots[ring.key]
		board:AddTools(ring.name, ring.about, {
			Option(settings, nil, 'kind', { entries = BEHAVIORS, width = 170, onChange = Apply }),
			RingColor(settings),
			{ title = ring.name, options = {
				Option(settings, 'Size offset', 'offset', { min = -40, max = 80, step = 1, onChange = Restyle }),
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
