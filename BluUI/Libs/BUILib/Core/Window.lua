local BUILib = LibStub("BUILib")
if not BUILib.__loadChildren then return end
local Layout = BUILib.Layout
local Controls = BUILib.Controls
local Widget = BUILib.Widget
local Theme = BUILib.Theme

local TOPBAR_HEIGHT = 40
local NAV_TOP = 22
local FOOTER_HEIGHT = 56
local PAGE_MARGIN = 48
local PAGE_MIN_HEIGHT = 240
local MAX_WIDTH = 1700
local MAX_HEIGHT = 1100
local GRIP_SIZE = 14
local NAV_RAIL_INSET = 12
local BRAND_X = 16
local BRAND_SIZE = 13
local BAR_ICON_BOX = 28
local BAR_ICON_GLYPH = 14
local BAR_ICON_EDGE = 9
local CARD = { height = 36, logo = 20, logoX = 10, textGap = 10, buttonGap = 28 }
local BORDER_ACCENT_SCALE = 0.45
local GRIP_ACCENT_SCALE = 0.85
local GRIP_IDLE_ALPHA = 0.55
local BORDER_SIDES = {
	{ 'TOPLEFT', 'TOPRIGHT', 'SetHeight' },
	{ 'BOTTOMLEFT', 'BOTTOMRIGHT', 'SetHeight' },
	{ 'TOPLEFT', 'BOTTOMLEFT', 'SetWidth' },
	{ 'TOPRIGHT', 'BOTTOMRIGHT', 'SetWidth' },
}
local LOOK_ROLES = { page = 'background', bar = 'titleBar', barText = 'text', barIcon = 'icon', sidebar = 'sidebar', sidebarEdge = 'divider' }
local FONT_ROLES = { text = 'title', barText = 'title', barMuted = 'title', muted = 'body', faint = 'hint', controlText = 'control', onAccent = 'control', secondaryText = 'control' }

Layout.TITLE_BAR_HEIGHT = TOPBAR_HEIGHT
Layout.FOOTER_HEIGHT = FOOTER_HEIGHT

function Layout.DefaultColor(role, mode)
	local lookRole = LOOK_ROLES[role]
	return lookRole and Theme.window[mode][lookRole] or Theme.palettes[mode][role]
end

function Layout.ThemeOverride(theme, role, mode)
	local overrides = theme[mode or theme.mode or 'dark']
	return overrides and overrides[role]
end

function Layout.ThemeChromeColor(theme, role, mode)
	if role == 'edge' and theme.edgeAccent == true and not Layout.ThemeOverride(theme, 'edge', mode) then
		local red, green, blue = Theme.GetAccent()
		return { red * BORDER_ACCENT_SCALE, green * BORDER_ACCENT_SCALE, blue * BORDER_ACCENT_SCALE, 1 }
	end
end

function Layout.ThemeColor(theme, role, mode)
	if role == 'accent' then return Theme.GetAccent() end
	if role == 'onAccent' then return Theme.ReadableOn(Theme.GetAccent()) end
	mode = mode or theme.mode or 'dark'
	local color = Layout.ThemeChromeColor(theme, role, mode) or Layout.ThemeOverride(theme, role, mode) or Layout.DefaultColor(role, mode)
	return color[1], color[2], color[3], color[4] or 1
end

function Layout.ThemeFontPath(theme, fontRole, resolveFont, fallback)
	local fonts = theme.fonts
	local name = fonts and (fonts[fontRole] or fonts.base)
	return name and resolveFont(name) or fallback
end

function Layout.FrameChrome(frame)
	local edges = {}
	for index, side in ipairs(BORDER_SIDES) do
		local edge = frame:CreateTexture(nil, 'BACKGROUND', nil, 0)
		edge:SetTexture(Widget.WHITE)
		edge:SetPoint(side[1])
		edge:SetPoint(side[2])
		edge[side[3]](edge, 1)
		edges[index] = edge
	end
	local background = frame:CreateTexture(nil, 'BACKGROUND', nil, 1)
	Widget.PixelPoint(background, 'TOPLEFT', nil, nil, 1, -1)
	Widget.PixelPoint(background, 'BOTTOMRIGHT', nil, nil, -1, 1)
	background:SetTexture(Widget.WHITE)
	return edges, background
end

local function TrackNavFrame(window, navFrame)
	window.navFrames[#window.navFrames + 1] = navFrame
	return navFrame
end

local function NavGroups(navConfig)
	local groups, placed, indexOf = {}, {}, {}
	for index, pageID in ipairs(navConfig.pageOrder) do indexOf[pageID] = index end
	local function Item(pageID)
		local page = navConfig.pages[pageID]
		placed[pageID] = true
		return { id = pageID, index = indexOf[pageID], label = Widget.StripColorCodes(page.buttonText or page.title or pageID), icon = page.icon }
	end
	for _, section in ipairs(navConfig.sections or {}) do
		local items = {}
		for _, pageID in ipairs(section.ids) do
			local page = navConfig.pages[pageID]
			if page and indexOf[pageID] and not page.hidden then items[#items + 1] = Item(pageID) end
		end
		if #items > 0 then groups[#groups + 1] = { title = Widget.StripColorCodes(section.header), items = items } end
	end
	local rest = {}
	for _, pageID in ipairs(navConfig.pageOrder) do
		if not placed[pageID] and not navConfig.pages[pageID].hidden then rest[#rest + 1] = Item(pageID) end
	end
	if #rest > 0 then groups[#groups + 1] = { items = rest } end
	return groups
end

local function BarIcon(window, parent, glyph, tooltip, onClick)
	local icon = Controls.Icon(parent, { size = BAR_ICON_BOX, iconScale = BAR_ICON_GLYPH / BAR_ICON_BOX, texture = BUILib.GetLibMedia(glyph), tooltip = tooltip, onClick = onClick })
	local button = Widget.Unwrap(icon)
	window:Bind(button, function() icon:SetIdleColor(window:Color('barIcon')) end)
	local hover = window:Fill(button, 'hover')
	hover:SetAllPoints()
	hover:Hide()
	button:HookScript('OnEnter', function() hover:Show() end)
	button:HookScript('OnLeave', function() hover:Hide() end)
	return icon
end

function Layout.WindowFrame(config)
	local window = { navFrames = {} }

	local frame = CreateFrame('Frame', nil, UIParent)
	frame:SetSize(config.width, config.height)
	frame:SetPoint('CENTER')
	frame:SetFrameStrata(config.strata)
	frame:SetFrameLevel(config.frameLevel)
	frame:SetMovable(true)
	frame:SetResizable(config.resizable ~= false)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(false)
	window.frame = frame
	frame.window = window
	_G[config.globalName] = frame
	tinsert(UISpecialFrames, config.globalName)

	local minimums = {}

	local function ApplyBounds()
		local minWidth, minHeight = config.minWidth, config.minHeight
		for _, size in pairs(minimums) do
			minWidth = math.max(minWidth, size[1])
			minHeight = math.max(minHeight, size[2])
		end
		frame:SetResizeBounds(minWidth, minHeight, MAX_WIDTH, MAX_HEIGHT)
		local width, height = frame:GetSize()
		if width < minWidth then frame:SetWidth(minWidth) end
		if height < minHeight then frame:SetHeight(minHeight) end
	end
	ApplyBounds()

	function window:SetMinimum(key, width, height)
		minimums[key] = { width, height }
		ApplyBounds()
	end

	BUILib.SetPopupParent(frame)

	local borderEdges, backgroundTexture = Layout.FrameChrome(frame)

	local dragDriver = CreateFrame('Frame', nil, frame)
	local dragCursorX, dragCursorY, dragLeft, dragTop
	local function FollowCursor()
		local cursorX, cursorY = GetCursorPosition()
		local scale = frame:GetEffectiveScale()
		local pixel = PixelUtil.GetPixelToUIUnitFactor() / scale
		local left = dragLeft + (cursorX - dragCursorX) / scale
		local top = dragTop + (cursorY - dragCursorY) / scale
		frame:ClearAllPoints()
		frame:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', Widget.SnapX(left, pixel), Widget.SnapY(top, pixel))
	end
	local function StartMoving()
		dragLeft, dragTop = frame:GetLeft(), frame:GetTop()
		if not dragLeft or not dragTop then return end
		dragCursorX, dragCursorY = GetCursorPosition()
		dragDriver:SetScript('OnUpdate', FollowCursor)
	end
	local sizeCursorX, sizeCursorY, sizeWidth, sizeHeight
	local function FollowSize()
		local cursorX, cursorY = GetCursorPosition()
		local scale = frame:GetEffectiveScale()
		local pixel = PixelUtil.GetPixelToUIUnitFactor() / scale
		local minWidth, minHeight, maxWidth, maxHeight = frame:GetResizeBounds()
		local width = math.min(maxWidth, math.max(minWidth, sizeWidth + (cursorX - sizeCursorX) / scale))
		local height = math.min(maxHeight, math.max(minHeight, sizeHeight + (sizeCursorY - cursorY) / scale))
		frame:SetSize(Widget.SnapX(width, pixel), Widget.SnapX(height, pixel))
	end
	local function StartSizing()
		Widget.PinToPixels(frame)
		sizeWidth, sizeHeight = frame:GetSize()
		sizeCursorX, sizeCursorY = GetCursorPosition()
		dragDriver:SetScript('OnUpdate', FollowSize)
	end
	local function StopMoving()
		dragDriver:SetScript('OnUpdate', nil)
		frame:StopMovingOrSizing()
		local pixel = PixelUtil.GetPixelToUIUnitFactor() / frame:GetEffectiveScale()
		frame:SetSize(Widget.SnapX(frame:GetWidth(), pixel), Widget.SnapX(frame:GetHeight(), pixel))
		Widget.PinToPixels(frame)
	end

	function window:DragWith(region)
		region:EnableMouse(true)
		region:RegisterForDrag('LeftButton')
		region:HookScript('OnDragStart', StartMoving)
		region:HookScript('OnDragStop', StopMoving)
	end

	if config.resizable ~= false then
		local resize = CreateFrame('Button', nil, frame)
		resize:SetSize(GRIP_SIZE, GRIP_SIZE)
		resize:SetPoint('BOTTOMRIGHT', -3, 3)
		resize:SetFrameLevel(frame:GetFrameLevel() + 10)
		local grip = resize:CreateTexture(nil, 'OVERLAY')
		grip:SetTexture(BUILib.GetLibMedia('grabber'))
		grip:SetAllPoints()
		local function PaintGrip(red, green, blue)
			if resize:IsMouseOver() then
				grip:SetVertexColor(red, green, blue, 1)
			else
				grip:SetVertexColor(red * GRIP_ACCENT_SCALE, green * GRIP_ACCENT_SCALE, blue * GRIP_ACCENT_SCALE, GRIP_IDLE_ALPHA)
			end
		end
		local function RepaintGrip() PaintGrip(Theme.GetAccent()) end
		Theme.RegisterAccentElement(grip, function(_, red, green, blue) PaintGrip(red, green, blue) end)
		resize:SetScript('OnMouseDown', StartSizing)
		resize:SetScript('OnMouseUp', StopMoving)
		resize:SetScript('OnEnter', RepaintGrip)
		resize:SetScript('OnLeave', RepaintGrip)
		RepaintGrip()
	end

	local roles = setmetatable({}, { __mode = 'k' })
	local fonts = setmetatable({}, { __mode = 'k' })
	local theme = {}
	window.font = BUILib.Font

	function window:GetMode()
		return theme.mode or 'dark'
	end

	function window:Separators()
		return theme.separators or 'dotted'
	end

	function window:Override(role, mode)
		return Layout.ThemeOverride(theme, role, mode or self:GetMode())
	end

	function window:FontPath(fontRole)
		return Layout.ThemeFontPath(theme, fontRole, config.resolveFont, self.font)
	end

	function window:ChromeColor(role, mode)
		return Layout.ThemeChromeColor(theme, role, mode or self:GetMode())
	end

	function window:Color(role, mode)
		if role == 'accent' then return Theme.GetAccent() end
		if role == 'onAccent' then return Theme.ReadableOn(Theme.GetAccent()) end
		mode = mode or self:GetMode()
		local color = self:ChromeColor(role, mode) or self:Override(role, mode) or Layout.DefaultColor(role, mode)
		return color[1], color[2], color[3], color[4] or 1
	end

	local function PaintChrome()
		backgroundTexture:SetVertexColor(window:Color('page'))
		Widget.SetRectColor(borderEdges, window:Color('edge'))
	end

	local function Apply(region, role)
		if type(role) == 'function' then
			role(region)
		elseif region.SetTextColor then
			region:SetTextColor(window:Color(role))
			local fontRole = fonts[region]
			if fontRole then
				local path, size, flags = region:GetFont()
				local wanted = window:FontPath(fontRole)
				if path ~= wanted then BUILib.WriteFont(region, wanted, size, flags) end
			end
		else
			region:SetVertexColor(window:Color(role))
		end
	end

	function window:Paint(region, role)
		roles[region] = role
		Apply(region, role)
		return region
	end

	function window:Bind(region, update)
		return self:Paint(region, update)
	end

	function window:Fill(parent, role, layer, subLayer)
		local texture = parent:CreateTexture(nil, layer or 'BACKGROUND', nil, subLayer or 0)
		texture:SetTexture(Widget.WHITE)
		return self:Paint(texture, role)
	end

	function window:SetFontRole(region, fontRole)
		fonts[region] = fontRole
		local _, size, flags = region:GetFont()
		BUILib.WriteFont(region, self:FontPath(fontRole), size, flags)
		return region
	end

	function window:Text(parent, text, size, role, fontRole)
		local label = parent:CreateFontString(nil, 'OVERLAY')
		BUILib.WriteFont(label, self.font, size, '')
		label:SetText(text)
		fonts[label] = fontRole or FONT_ROLES[role]
		return self:Paint(label, role)
	end

	local function Attached(region)
		local parent = region:GetParent()
		while parent and parent ~= frame do parent = parent._paintOwner or parent:GetParent() end
		return parent == frame
	end

	function window:Repaint()
		for region, role in pairs(roles) do
			if Attached(region) then Apply(region, role) else roles[region] = nil end
		end
		PaintChrome()
	end
	Theme.RegisterAccentElement(frame, function() window:Repaint() end)

	function window:ApplyTheme(newTheme)
		theme = newTheme or {}
		self:Repaint()
	end

	function window:SetMode(mode)
		theme.mode = mode
		self:Repaint()
	end

	function window:ReleaseNav()
		for _, navFrame in ipairs(self.navFrames) do
			navFrame:Hide()
			navFrame:SetParent(nil)
		end
		wipe(self.navFrames)
	end

	function window:Show()
		frame:Show()
		frame:Raise()
	end
	function window:Hide() frame:Hide() end

	return window
end

function Layout.TitleBar(window, config)
	local bar = CreateFrame('Frame', nil, window.frame)
	Widget.PixelPoint(bar, 'TOPLEFT', nil, nil, 1, -1)
	Widget.PixelPoint(bar, 'TOPRIGHT', nil, nil, -1, -1)
	bar:SetHeight(TOPBAR_HEIGHT)
	window:DragWith(bar)
	window:Fill(bar, 'bar'):SetAllPoints()

	if config.brand ~= false then
		window:Text(bar, Widget.StripColorCodes(config.title), BRAND_SIZE, 'barText'):SetPoint('LEFT', BRAND_X, 0)
	end

	local close = BarIcon(window, bar, 'x', 'Close', function() window.frame:Hide() end)
	close:SetPoint('RIGHT', -BAR_ICON_EDGE, 0)

	if config.card then
		local minimize = BarIcon(window, bar, 'minus', 'Minimize', function() window:Minimize() end)
		minimize:SetPoint('RIGHT', Widget.Unwrap(close), 'LEFT')
		Layout.MinimizedCard(window, config, Widget.Unwrap(close))
	end

	return { frame = bar, close = close }
end

function Layout.MinimizedCard(window, config, windowClose)
	local frame, spec = window.frame, config.card
	local minimized, closedCallbacks = false, {}

	local card = CreateFrame('Button', nil, UIParent)
	card:SetHeight(CARD.height)
	card:SetFrameStrata(frame:GetFrameStrata())
	card:SetFrameLevel(frame:GetFrameLevel())
	card:SetMovable(true)
	card:SetClampedToScreen(true)
	card:RegisterForDrag('LeftButton')
	card:SetScript('OnDragStart', card.StartMoving)
	card:SetScript('OnDragStop', card.StopMovingOrSizing)
	card:SetScript('OnClick', spec.onRestore)
	card:Hide()
	card._paintOwner = frame
	local edges, background = Layout.FrameChrome(card)
	for _, edge in ipairs(edges) do window:Paint(edge, 'edge') end
	window:Paint(background, 'page')

	local logo = card:CreateTexture(nil, 'ARTWORK')
	logo:SetSize(CARD.logo, CARD.logo)
	logo:SetPoint('LEFT', CARD.logoX, 0)
	logo:SetTexture(config.icon)
	logo:SetMask(BUILib.GetLibMedia('circle_mask'))
	local heading = window:Text(card, '', BRAND_SIZE, 'barText')
	heading:SetPoint('LEFT', logo, 'RIGHT', CARD.textGap, 0)

	local function Closed()
		for _, callback in ipairs(closedCallbacks) do callback() end
	end
	local close = BarIcon(window, card, 'x', 'Close', function()
		minimized = false
		card:Hide()
		Closed()
	end)
	close:SetPoint('RIGHT', -BAR_ICON_EDGE, 0)
	local expand = BarIcon(window, card, 'resize', 'Expand', spec.onRestore)
	expand:SetPoint('RIGHT', Widget.Unwrap(close), 'LEFT')

	local function Refresh()
		heading:SetText(spec.heading())
		local left = CARD.logoX + CARD.logo + CARD.textGap
		local right = CARD.buttonGap + BAR_ICON_BOX * 2 + BAR_ICON_EDGE
		card:SetWidth(Widget.EvenSize(left + heading:GetStringWidth() + right))
	end

	frame:HookScript('OnShow', function()
		minimized = false
		card:Hide()
	end)
	frame:HookScript('OnHide', function()
		if not minimized then Closed() end
	end)

	function window:OnClosed(callback)
		closedCallbacks[#closedCallbacks + 1] = callback
	end

	function window:Minimize()
		local x, y = windowClose:GetCenter()
		minimized = true
		frame:Hide()
		card:SetScale(frame:GetScale())
		Refresh()
		card:ClearAllPoints()
		card:SetPoint('TOPRIGHT', UIParent, 'BOTTOMLEFT', x + BAR_ICON_BOX / 2 + BAR_ICON_EDGE, y + CARD.height / 2)
		card:Show()
	end
end

function Layout.ReservePage(window, pageWidth, sidebarWidth, footerHeight)
	window:SetMinimum('page', pageWidth + PAGE_MARGIN + sidebarWidth, TOPBAR_HEIGHT + footerHeight + PAGE_MIN_HEIGHT)
end

function Layout.SidebarRail(window, sidebar, sidebarWidth, navConfig)
	local rail = Layout.Rail(window, sidebar, sidebarWidth - NAV_RAIL_INSET * 2, {
		groups = NavGroups(navConfig),
		onSelect = function(item) navConfig.showPage(item.index) end,
	})
	rail.frame:SetPoint('TOPLEFT', NAV_RAIL_INSET, -NAV_TOP)
	TrackNavFrame(window, rail.frame)
	local buttons = {}
	for _, entry in ipairs(rail.entries) do
		function entry.button:SetSelected(isSelected)
			if isSelected then rail:Select(entry.item.id) end
		end
		buttons[entry.item.index] = entry.button
	end
	return buttons, rail.height + NAV_TOP
end

