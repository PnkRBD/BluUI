local BUILib = LibStub('BUILib')
local Layout = BUILib.Layout
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local MAX_WIDTH, MAX_HEIGHT = 1700, 1100
local GRIP = { size = 14, inset = 3, restTone = 0.85, restAlpha = 0.55 }
local ACCENT_EDGE_TONE = 0.45
local BAND = { shade = 0.03, alpha = 0.93, line = 0.16 }
Layout.BAND = BAND

local BORDER_SIDES = {
	{ 'TOPLEFT', 'TOPRIGHT', 'SetHeight' },
	{ 'BOTTOMLEFT', 'BOTTOMRIGHT', 'SetHeight' },
	{ 'TOPLEFT', 'BOTTOMLEFT', 'SetWidth' },
	{ 'TOPRIGHT', 'BOTTOMRIGHT', 'SetWidth' },
}

local LOOK_ROLES = { page = 'background', sidebar = 'sidebar', sidebarEdge = 'divider' }
local FONT_ROLES = { text = 'title', barText = 'title', muted = 'body', faint = 'hint', controlText = 'control', onAccent = 'control', secondaryText = 'control' }

-- reset links use the accent until somebody picks a color
function Layout.DefaultColor(role, mode)
	if role == 'reset' then return { Theme.GetAccent() } end

	local lookRole = LOOK_ROLES[role]
	return lookRole and Theme.window[mode][lookRole] or Theme.palettes[mode][role]
end

function Layout.ThemeColor(theme, role, mode)
	if role == 'accent' then return Theme.GetAccent() end
	if role == 'onAccent' then return Theme.ReadableOn(Theme.GetAccent()) end

	mode = mode or theme.mode or 'dark'
	local color = theme[mode] and theme[mode][role]
	if role == 'edge' and theme.edgeAccent == true and not color then
		local red, green, blue = Theme.GetAccent()
		return red * ACCENT_EDGE_TONE, green * ACCENT_EDGE_TONE, blue * ACCENT_EDGE_TONE, 1
	end

	color = color or Layout.DefaultColor(role, mode)
	return color[1], color[2], color[3], color[4] or 1
end

function Layout.ThemeFontPath(theme, fontRole, resolveFont, fallback)
	local fonts = theme.fonts
	local name = fonts and (fonts[fontRole] or fonts.base)
	return name and resolveFont(name) or fallback
end

function Layout.FrameChrome(window, frame)
	for _, side in ipairs(BORDER_SIDES) do
		local from, to, SetThickness = unpack(side)
		local edge = frame:CreateTexture(nil, 'BACKGROUND', nil, 0)
		edge:SetTexture(Widget.WHITE)
		edge:SetPoint(from)
		edge:SetPoint(to)
		edge[SetThickness](edge, 1)
		window:Paint(edge, 'edge')
	end

	local background = frame:CreateTexture(nil, 'BACKGROUND', nil, 1)
	background:SetTexture(Widget.WHITE)
	Widget.PixelPoint(background, 'TOPLEFT', nil, nil, 1, -1)
	Widget.PixelPoint(background, 'BOTTOMRIGHT', nil, nil, -1, 1)
	window:Paint(background, 'page')
end

-- the game can't fade both ends of one texture, so it's three
local function FadedStrip(frame, layer, fade, shade, alpha)
	local clear, full = CreateColor(shade, shade, shade, 0), CreateColor(shade, shade, shade, alpha)
	local middle, left, right = frame:CreateTexture(nil, layer), frame:CreateTexture(nil, layer), frame:CreateTexture(nil, layer)
	middle:SetColorTexture(shade, shade, shade, alpha)
	for _, side in ipairs({ left, right }) do
		side:SetColorTexture(1, 1, 1)
		side:SetWidth(fade)
	end
	left:SetPoint('TOPRIGHT', middle, 'TOPLEFT')
	left:SetPoint('BOTTOMRIGHT', middle, 'BOTTOMLEFT')
	left:SetGradient('HORIZONTAL', clear, full)
	right:SetPoint('TOPLEFT', middle, 'TOPRIGHT')
	right:SetPoint('BOTTOMLEFT', middle, 'BOTTOMRIGHT')
	right:SetGradient('HORIZONTAL', full, clear)
	return middle
end

-- dark, gone at both ends, thin line under it. the ends hang outside the frame
function Layout.FadedBand(frame, fade)
	FadedStrip(frame, 'BACKGROUND', fade, BAND.shade, BAND.alpha):SetAllPoints()
	local line = FadedStrip(frame, 'BORDER', fade, 1, BAND.line)
	line:SetPoint('BOTTOMLEFT')
	line:SetPoint('BOTTOMRIGHT')
	Widget.HairlineHeight(line)
end

function Layout.BandSplit(band, height)
	local split = band:CreateTexture(nil, 'ARTWORK')
	split:SetColorTexture(1, 1, 1, BAND.line)
	split:SetHeight(height)
	Widget.HairlineWidth(split)
	return split
end

local Window = {}
Window.__index = Window

function Window:GetMode()
	return self.theme.mode or 'dark'
end

function Window:Separators()
	return self.theme.separators or 'dotted'
end

function Window:Color(role, mode)
	return Layout.ThemeColor(self.theme, role, mode)
end

function Window:FontPath(fontRole)
	return Layout.ThemeFontPath(self.theme, fontRole, self.resolveFont, BUILib.Font)
end

local function WriteRoleFont(window, region)
	local path, size, flags = region:GetFont()
	local wanted = window:FontPath(window.fontRoles[region])
	if path ~= wanted then BUILib.WriteFont(region, wanted, size, flags) end
end

local function Apply(window, region, role)
	if type(role) == 'function' then
		role(region)
	elseif region.SetTextColor then
		region:SetTextColor(window:Color(role))
		if window.fontRoles[region] then WriteRoleFont(window, region) end
	else
		region:SetVertexColor(window:Color(role))
	end
end

-- a role is a color name, or a function that does the painting
function Window:Paint(region, role)
	self.roles[region] = role
	Apply(self, region, role)
	return region
end

function Window:Bind(region, update)
	return self:Paint(region, update)
end

function Window:Fill(parent, role, layer, subLayer)
	local texture = parent:CreateTexture(nil, layer or 'BACKGROUND', nil, subLayer or 0)
	texture:SetTexture(Widget.WHITE)
	return self:Paint(texture, role)
end

function Window:SetFontRole(region, fontRole)
	self.fontRoles[region] = fontRole
	local _, size, flags = region:GetFont()
	BUILib.WriteFont(region, self:FontPath(fontRole), size, flags)
	return region
end

function Window:Text(parent, text, size, role, fontRole)
	local label = parent:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(label, BUILib.Font, size, '')
	label:SetText(text)
	self.fontRoles[label] = fontRole or FONT_ROLES[role]
	return self:Paint(label, role)
end

local function Attached(window, region)
	local parent = region:GetParent()
	while parent and parent ~= window.frame do parent = parent._paintOwner or parent:GetParent() end
	return parent == window.frame
end

function Window:Repaint()
	for region, role in pairs(self.roles) do
		if Attached(self, region) then
			Apply(self, region, role)
		else
			self.roles[region] = nil
		end
	end
end

function Window:SetMode(mode)
	self.theme.mode = mode
	self:Repaint()
end

function Window:Show()
	self.frame:Show()
	self.frame:Raise()
end

function Window:Hide()
	self.frame:Hide()
end

-- everybody who needs room asks under their own name, the biggest one wins
function Window:SetMinimum(name, minWidth, minHeight)
	self.minimums[name] = { width = minWidth, height = minHeight }
	for _, size in pairs(self.minimums) do
		minWidth = math.max(minWidth, size.width)
		minHeight = math.max(minHeight, size.height)
	end

	local frame = self.frame
	frame:SetResizeBounds(minWidth, minHeight, MAX_WIDTH, MAX_HEIGHT)
	if frame:GetWidth() < minWidth then frame:SetWidth(minWidth) end
	if frame:GetHeight() < minHeight then frame:SetHeight(minHeight) end
end

local function SnapSize(frame, width, height)
	local pixel = Widget.OnePixel(frame)
	frame:SetSize(Widget.SnapX(width, pixel), Widget.SnapX(height, pixel))
end

local function CursorTravel(window)
	local cursorX, cursorY = GetCursorPosition()
	local scale = window.frame:GetEffectiveScale()
	return (cursorX - window.grabX) / scale, (cursorY - window.grabY) / scale
end

local function StartFollowing(window, Follow)
	window.grabX, window.grabY = GetCursorPosition()
	window.driver:SetScript('OnUpdate', Follow)
end

local function StopFollowing(window)
	local frame = window.frame
	window.driver:SetScript('OnUpdate', nil)
	SnapSize(frame, frame:GetSize())
	Widget.PinToPixels(frame)
end

function Window:DragWith(region)
	local frame = self.frame
	local left, top

	local function FollowMove()
		local right, up = CursorTravel(self)
		Widget.PlaceOnPixels(frame, left + right, top + up)
	end

	region:EnableMouse(true)
	region:RegisterForDrag('LeftButton')
	region:HookScript('OnDragStart', function()
		left, top = frame:GetLeft(), frame:GetTop()
		StartFollowing(self, FollowMove)
	end)
	region:HookScript('OnDragStop', function() StopFollowing(self) end)
end

local function ResizeGrip(window)
	local frame = window.frame
	local button = CreateFrame('Button', nil, frame)
	button:SetSize(GRIP.size, GRIP.size)
	button:SetPoint('BOTTOMRIGHT', -GRIP.inset, GRIP.inset)
	button:SetFrameLevel(frame:GetFrameLevel() + 10)

	local grip = button:CreateTexture(nil, 'OVERLAY')
	grip:SetTexture(BUILib.GetLibMedia('grabber'))
	grip:SetAllPoints()

	local width, height
	local function FollowSize()
		local right, up = CursorTravel(window)
		local minWidth, minHeight, maxWidth, maxHeight = frame:GetResizeBounds()
		SnapSize(frame, math.clamp(width + right, minWidth, maxWidth), math.clamp(height - up, minHeight, maxHeight))
	end

	local function PaintGrip()
		local red, green, blue = Theme.GetAccent()
		local isOver = button:IsMouseOver()
		local tone = isOver and 1 or GRIP.restTone
		grip:SetVertexColor(red * tone, green * tone, blue * tone, isOver and 1 or GRIP.restAlpha)
	end

	button:SetScript('OnMouseDown', function()
		Widget.PinToPixels(frame)
		width, height = frame:GetSize()
		StartFollowing(window, FollowSize)
	end)
	button:SetScript('OnMouseUp', function() StopFollowing(window) end)
	button:SetScript('OnEnter', PaintGrip)
	button:SetScript('OnLeave', PaintGrip)
	Theme.RegisterAccentElement(grip, PaintGrip)
	PaintGrip()
end

function Layout.WindowFrame(config)
	local canResize = config.resizable ~= false
	local frame = CreateFrame('Frame', nil, UIParent)
	frame:SetSize(config.width, config.height)
	frame:SetPoint('CENTER')
	frame:SetFrameStrata(config.strata)
	frame:SetFrameLevel(config.frameLevel)
	frame:SetMovable(true)
	frame:SetResizable(canResize)
	frame:EnableMouse(true)
	BUILib.SetPopupParent(frame)
	_G[config.globalName] = frame
	table.insert(UISpecialFrames, config.globalName)

	local window = setmetatable({
		frame = frame,
		resolveFont = config.resolveFont,
		theme = config.theme,
		roles = setmetatable({}, { __mode = 'k' }),
		fontRoles = setmetatable({}, { __mode = 'k' }),
		minimums = {},
	}, Window)
	frame.window = window
	window:SetMinimum('window', config.minWidth, config.minHeight)

	Layout.FrameChrome(window, frame)
	window.driver = CreateFrame('Frame', nil, frame)
	if canResize then ResizeGrip(window) end
	Theme.RegisterAccentElement(frame, function() window:Repaint() end)
	return window
end
