local BUILib = LibStub('BUILib')
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local Skin = {}
BUILib.Skin = Skin

local TAB = { inset = 3, padding = 14, overlap = -5 }

Skin.TAB_INSET = TAB.inset
Skin.COUNTDOWN_GREEN_COLOR = { 0.25, 1, 0.25, 1 }

local function Textures(frame)
	local textures = {}
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType('Texture') then table.insert(textures, region) end
	end
	return textures
end

function Skin.StripTextures(frame)
	for _, texture in ipairs(Textures(frame)) do
		texture:SetTexture(nil)
		texture:SetAtlas(nil)
	end
	for _, key in ipairs({ 'NineSlice', 'Border', 'Bg' }) do
		if frame[key] then frame[key]:SetAlpha(0) end
	end
end

local parking = CreateFrame('Frame')
parking:Hide()

function Skin.StripButton(button)
	for _, key in ipairs({ 'SetNormalTexture', 'SetPushedTexture', 'SetHighlightTexture', 'SetDisabledTexture' }) do
		local SetTexture = button[key]
		if SetTexture then SetTexture(button, BUILib.GetLibMedia('blank')) end
	end

	for _, texture in ipairs(Textures(button)) do
		if not texture.__buiSkin then
			texture:SetTexture(nil)
			texture:SetAtlas(nil)
			texture:Hide()
			texture:SetAlpha(0)
		end
	end

	local nineSlice = button.NineSlice
	if not nineSlice or nineSlice.__buiParked then return end
	nineSlice.__buiParked = true
	nineSlice:Hide()
	nineSlice:SetParent(parking)
end

function Skin.Backdrop(frame, look)
	if not frame.SetBackdrop then Mixin(frame, BackdropTemplateMixin) end
	Widget.HairlineBackdrop(frame)
	frame:SetBackdropColor(unpack(look and look.bg or Theme.bg.dark))
	frame:SetBackdropBorderColor(unpack(look and look.border or Theme.border.light))
end

local function PutBehind(backdrop, strata, level)
	backdrop:SetFrameStrata(strata)
	backdrop:SetFrameLevel(math.max(0, level - 1))
end

local function IsSecretSpot(strata, level)
	return issecretvalue(strata) or issecretvalue(level)
end

function Skin.ChildBackdrop(frame, look)
	local backdrop = Widget.New(frame:GetParent() or UIParent, 'Frame', look).frame
	backdrop:SetScript('OnSizeChanged', nil)
	backdrop:SetPoint('TOPLEFT', frame, 'TOPLEFT', 1, -1)
	backdrop:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -1, 1)
	frame:HookScript('OnHide', function() backdrop:Hide() end)

	local strata, level = frame:GetFrameStrata(), frame:GetFrameLevel()
	if not IsSecretSpot(strata, level) then
		PutBehind(backdrop, strata, level)
		return backdrop
	end

	-- secret right now, one more try on the next frame
	C_Timer.After(0, function()
		strata, level = frame:GetFrameStrata(), frame:GetFrameLevel()
		if not IsSecretSpot(strata, level) then PutBehind(backdrop, strata, level) end
	end)
	return backdrop
end

local aligners = setmetatable({}, { __mode = 'k' })
local movedHosts = {}
local everythingMoved = false
local alignQueued = false

local function PixelRect(region)
	local left, right, top, bottom = region:GetLeft(), region:GetRight(), region:GetTop(), region:GetBottom()
	if not left or not right or not top or not bottom then return end
	if issecretvalue(left) or issecretvalue(right) or issecretvalue(top) or issecretvalue(bottom) then return end
	return left, right, top, bottom, Widget.OnePixel(region)
end

local function IsSameSpot(spot, left, right, top, bottom, pixel)
	return spot.left == left and spot.right == right and spot.top == top and spot.bottom == bottom and spot.pixel == pixel
end

local function SetSpot(spot, left, right, top, bottom, pixel)
	spot.left, spot.right, spot.top, spot.bottom, spot.pixel = left, right, top, bottom, pixel
end

local function Align(entry, force)
	local left, right, top, bottom, pixel = PixelRect(entry.region)
	if not left then return end
	if not force and IsSameSpot(entry.spot, left, right, top, bottom, pixel) then return end
	SetSpot(entry.spot, left, right, top, bottom, pixel)
	entry.Apply(left, right, top, bottom, pixel)
end

local function AlignHost(host)
	for _, entry in ipairs(aligners[host].entries) do Align(entry) end
end

local function HasMoved(host)
	local left, right, top, bottom, pixel = PixelRect(host)
	return not left or not IsSameSpot(aligners[host].spot, left, right, top, bottom, pixel)
end

local function AnyMoved(hosts)
	for host in pairs(hosts) do
		if HasMoved(host) then return true end
	end
	return false
end

-- anything can hang off a host that moved, so then all of them get a look. a SetPoint to the same spot is only about itself
local function AlignMoved()
	local hosts = (everythingMoved or AnyMoved(movedHosts)) and aligners or movedHosts
	alignQueued = false
	everythingMoved = false
	movedHosts = {}

	for host in pairs(hosts) do
		if host:IsVisible() then
			AlignHost(host)
			SetSpot(aligners[host].spot, PixelRect(host))
		else
			aligners[host].spot.left = nil
		end
	end
end

local function QueueAlign()
	if alignQueued then return end
	alignQueued = true
	C_Timer.After(0, AlignMoved)
end

local function OnHostMoved(host)
	movedHosts[host] = true
	QueueAlign()
end

local function OnHostSizeChanged(host)
	AlignHost(host)
	OnHostMoved(host)
end

local scaleWatcher = CreateFrame('Frame')
scaleWatcher:RegisterEvent('UI_SCALE_CHANGED')
scaleWatcher:RegisterEvent('DISPLAY_SIZE_CHANGED')
scaleWatcher:SetScript('OnEvent', function()
	everythingMoved = true
	QueueAlign()
end)

local function WatchHost(host)
	aligners[host] = { entries = {}, spot = {} }
	host:HookScript('OnShow', AlignHost)
	host:HookScript('OnSizeChanged', OnHostSizeChanged)
	hooksecurefunc(host, 'SetPoint', OnHostMoved)
	SetSpot(aligners[host].spot, PixelRect(host))
end

function Skin.PixelAlign(host, region, Apply)
	if not aligners[host] then WatchHost(host) end
	local entry = { region = region, Apply = Apply, spot = {} }
	table.insert(aligners[host].entries, entry)
	Align(entry, true)
	OnHostMoved(host)
	return entry
end

function Skin.Realign(entry)
	Align(entry, true)
end

-- edges are always top, bottom, left, right
local function PlaceBox(owner, fill, edges, left, right, top, bottom)
	local topEdge, bottomEdge, leftEdge, rightEdge = unpack(edges)
	if fill then
		fill:SetPoint('TOPLEFT', owner, 'TOPLEFT', left, -top)
		fill:SetPoint('BOTTOMRIGHT', owner, 'BOTTOMRIGHT', -right, bottom)
	end
	topEdge:SetPoint('TOPLEFT', owner, 'TOPLEFT', left, -top)
	topEdge:SetPoint('TOPRIGHT', owner, 'TOPRIGHT', -right, -top)
	bottomEdge:SetPoint('BOTTOMLEFT', owner, 'BOTTOMLEFT', left, bottom)
	bottomEdge:SetPoint('BOTTOMRIGHT', owner, 'BOTTOMRIGHT', -right, bottom)
	leftEdge:SetPoint('TOPLEFT', owner, 'TOPLEFT', left, -top)
	leftEdge:SetPoint('BOTTOMLEFT', owner, 'BOTTOMLEFT', left, bottom)
	rightEdge:SetPoint('TOPRIGHT', owner, 'TOPRIGHT', -right, -top)
	rightEdge:SetPoint('BOTTOMRIGHT', owner, 'BOTTOMRIGHT', -right, bottom)
end

local function AlignBox(owner, fill, edges, insets)
	return Skin.PixelAlign(owner, owner, function(left, right, top, bottom, pixel)
		PlaceBox(owner, fill, edges,
			Widget.SnapX(left + insets.left, pixel) - left,
			right - Widget.SnapX(right - insets.right, pixel),
			top - Widget.SnapY(top - insets.top + insets.raise, pixel),
			Widget.SnapY(bottom + insets.bottom, pixel) - bottom)

		local size = math.max(1, math.round(1 / pixel)) * pixel
		edges[1]:SetHeight(size)
		edges[2]:SetHeight(size)
		edges[3]:SetWidth(size)
		edges[4]:SetWidth(size)
	end)
end

-- a plain fit first, the owner may have no place on the screen yet
local function FitBox(owner, fill, edges, insets)
	PlaceBox(owner, fill, edges, insets.left, insets.right, insets.top, insets.bottom)
	PixelUtil.SetHeight(edges[1], 1, 1)
	PixelUtil.SetHeight(edges[2], 1, 1)
	PixelUtil.SetWidth(edges[3], 1, 1)
	PixelUtil.SetWidth(edges[4], 1, 1)
	return AlignBox(owner, fill, edges, insets)
end

local function Insets(inset)
	if type(inset) ~= 'table' then inset = { all = inset } end
	local all = inset.all or 0
	return {
		left = inset.left or all,
		right = inset.right or all,
		top = inset.top or all,
		bottom = inset.bottom or all,
		raise = 0,
	}
end

function Skin.AlignEdges(host, fill, edges)
	AlignBox(host, fill, edges, Insets())
end

function Skin.PixelLine(line, reference, vertical, startInset, endInset)
	startInset = startInset or 0
	endInset = endInset or 0

	Skin.PixelAlign(line:GetParent(), reference, function(left, right, top, bottom, pixel)
		line:ClearAllPoints()
		if vertical then
			local x = Widget.SnapX((left + right - pixel) / 2, pixel) - left
			line:SetPoint('TOPLEFT', reference, 'TOPLEFT', x, Widget.SnapY(top - startInset, pixel) - top)
			line:SetPoint('BOTTOMLEFT', reference, 'BOTTOMLEFT', x, Widget.SnapY(bottom + endInset, pixel) - bottom)
			line:SetWidth(pixel)
		else
			local y = Widget.SnapY((top + bottom + pixel) / 2, pixel) - top
			line:SetPoint('TOPLEFT', reference, 'TOPLEFT', Widget.SnapX(left + startInset, pixel) - left, y)
			line:SetPoint('TOPRIGHT', reference, 'TOPRIGHT', Widget.SnapX(right - endInset, pixel) - right, y)
			line:SetHeight(pixel)
		end
	end)
end

local function Edges(frame)
	local edges = {}
	for index = 1, 4 do edges[index] = frame:CreateTexture(nil, 'BORDER') end
	return edges
end

function Skin.SetEdgeColor(edges, color)
	for _, edge in ipairs(edges) do edge:SetColorTexture(unpack(color)) end
end

function Skin.SquarePanel(frame, look)
	local fill = frame:CreateTexture(nil, 'BACKGROUND')
	fill:SetColorTexture(unpack(look.bg))
	local edges = Edges(frame)
	Skin.SetEdgeColor(edges, look.border)
	FitBox(frame, fill, edges, Insets())
	return { fill = fill, top = edges[1], bottom = edges[2], left = edges[3], right = edges[4] }
end

local shells = {}

local function PaintShell(shell)
	shell.fill:SetColorTexture(unpack(shell.fillColor))
	Skin.SetEdgeColor(shell.edges, shell.edgeColor)
end

local function SetShellShown(shell, shown)
	shell.fill:SetShown(shown)
	for _, edge in ipairs(shell.edges) do edge:SetShown(shown) end
end

-- marked so our own stripping and the game's layout both leave it alone
local function MarkOurs(texture)
	texture.__buiSkin = true
	texture.ignoreInLayout = true
end

function Skin.Shell(frame, style, inset)
	local shell = frame._buiShell
	if shell then
		SetShellShown(shell, true)
		Skin.Realign(shell.aligner)
		return shell
	end

	shell = {
		fill = frame:CreateTexture(nil, 'BACKGROUND', nil, -8),
		edges = Edges(frame),
		insets = Insets(inset),
		fillColor = style.fill,
		edgeColor = style.edge,
	}
	MarkOurs(shell.fill)
	for _, edge in ipairs(shell.edges) do MarkOurs(edge) end
	PaintShell(shell)

	frame._buiShell = shell
	shells[frame] = shell
	shell.aligner = FitBox(frame, shell.fill, shell.edges, shell.insets)
	return shell
end

function Skin.HideShell(frame)
	if frame._buiShell then SetShellShown(frame._buiShell, false) end
end

function Skin.SetShellEdges(frame, color)
	local shell = frame._buiShell
	if not shell then return end
	shell.edgeColor = color
	Skin.SetEdgeColor(shell.edges, color)
end

function Skin.SetShellFill(frame, color)
	local shell = frame._buiShell
	if not shell then return end
	shell.fillColor = color
	shell.fill:SetColorTexture(unpack(color))
end

function Skin.RepaintShells()
	for _, shell in pairs(shells) do PaintShell(shell) end
end

local function TabFont(name)
	local font = CreateFont('BUILib_Tab1' .. name)
	font:SetShadowColor(0, 0, 0, 0)
	font:SetShadowOffset(0, 0)
	return font
end

function Skin.TabStyle(style)
	style.fonts = {
		rest = TabFont('Rest'),
		hover = TabFont('Hover'),
		selected = TabFont('Selected'),
		disabled = TabFont('Disabled'),
	}
	Skin.RefreshTabStyle(style)
	return style
end

function Skin.RefreshTabStyle(style)
	local fonts = style.fonts
	for _, font in pairs(fonts) do BUILib.WriteFont(font, BUILib.Font, style.fontSize, '') end
	fonts.rest:SetTextColor(unpack(style.restText))
	fonts.hover:SetTextColor(unpack(style.hoverText))
	fonts.selected:SetTextColor(unpack(style.hoverText))
	fonts.disabled:SetTextColor(unpack(style.disabledText))
end

-- a selected tab in a strip has no top line and runs into the panel above it
local function FuseTab(tab, fused)
	local shell = tab._buiShell
	shell.insets.raise = fused and 1 or 0
	Skin.Realign(shell.aligner)
	shell.edges[1]:SetShown(not fused)
end

local function SetTabFonts(tab, rest, hover, disabled)
	tab:SetNormalFontObject(rest)
	tab:SetHighlightFontObject(hover)
	tab:SetDisabledFontObject(disabled)
end

function Skin.SetTabSelected(tab, selected)
	local ours = tab._buiTab
	if not ours then return end
	ours.selected = selected

	local style, fonts = ours.style, ours.style.fonts
	if selected then
		Skin.SetShellFill(tab, ours.fused and style.fill or style.selectedFill)
		SetTabFonts(tab, fonts.selected, fonts.selected, fonts.selected)
	else
		Skin.SetShellFill(tab, style.restFill)
		SetTabFonts(tab, fonts.rest, fonts.hover, fonts.disabled)
	end
	if ours.fused then FuseTab(tab, selected) end

	local text = tab.Text or tab:GetFontString()
	if not text then return end
	text:ClearAllPoints()
	text:SetPoint('CENTER', tab, 'CENTER', 0, 0)
end

local function OnTabEnter(tab)
	local ours = tab._buiTab
	if not ours.selected then Skin.SetShellFill(tab, ours.style.hoverFill) end
end

local function OnTabLeave(tab)
	local ours = tab._buiTab
	if not ours.selected then Skin.SetShellFill(tab, ours.style.restFill) end
end

function Skin.Tab(tab, style, fused)
	local ours = tab._buiTab
	if not ours then
		Skin.StripButton(tab)
		ours = { selected = false }
		tab._buiTab = ours
		tab:HookScript('OnEnter', OnTabEnter)
		tab:HookScript('OnLeave', OnTabLeave)
	end

	ours.style = style
	if fused ~= nil then ours.fused = fused end
	Skin.Shell(tab, style, TAB.inset)
	Skin.SetTabSelected(tab, ours.selected)
end

local function FitTab(tab)
	local text = tab.Text
	if not text then return end
	text:SetWidth(0)
	local width = math.ceil(text:GetStringWidth())
	tab:SetWidth(width + 2 * (TAB.padding + TAB.inset))
	text:SetWidth(width + 2)
end

function Skin.LayoutTabStrip(frame, tabs, relativePoint, x, y)
	local previous
	for _, tab in ipairs(tabs) do
		if tab._buiTab and tab:IsShown() then
			FitTab(tab)
			tab:ClearAllPoints()
			if previous then
				tab:SetPoint('TOPLEFT', previous, 'TOPRIGHT', TAB.overlap, 0)
			else
				tab:SetPoint('TOPLEFT', frame, relativePoint or 'BOTTOMLEFT', x or -TAB.inset, y or TAB.inset)
			end
			previous = tab
		end
	end
end

function Skin.RefreshTabStrip(frame, tabs, anchor)
	for index, tab in ipairs(tabs) do
		local id = tab:GetID()
		if id == 0 then id = index end
		Skin.SetTabSelected(tab, id == frame.selectedTab)
	end
	Skin.LayoutTabStrip(anchor or frame, tabs)
end

local COUNTDOWN_COLOR = { 1, 1, 1, 1 }
local LAST_SECONDS_COLOR = { 1, 0.25, 0.25, 1 }

function Skin.SetCountdownText(text, seconds, color)
	if seconds < 10 then color = LAST_SECONDS_COLOR end
	text:SetFormattedText('%ds', seconds)
	text:SetTextColor(unpack(color or COUNTDOWN_COLOR))
end
