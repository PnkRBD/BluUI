local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local PADDING = 12
local TITLE_HEIGHT = 22

local popover, armed
local watcher = CreateFrame('Frame')

local function Close()
	watcher:SetScript('OnUpdate', nil)
	if popover then Widget.HideMenuAnimated(popover) end
	popover = nil
end

local function WatchClicks()
	if not popover.anchor:IsVisible() then return Close() end

	-- the click that opened it doesn't count
	local down = Controls.MouseDown()
	if not armed then
		armed = not down
		return
	end

	if not down or popover:IsMouseOver() or popover.anchor:IsMouseOver() then return end
	-- a dropdown in here hangs outside the box
	if Controls.openMenus == 0 then Close() end
end

local function AddShadow(frame, outset, alpha)
	local shadow = frame:CreateTexture(nil, 'BACKGROUND', nil, -5 - outset)
	shadow:SetTexture(Widget.WHITE)
	shadow:SetVertexColor(0, 0, 0, alpha)
	shadow:SetPoint('TOPLEFT', -outset, outset)
	shadow:SetPoint('BOTTOMRIGHT', outset, -outset)
end

local function Panel(frame, options)
	local top = -(PADDING + TITLE_HEIGHT)
	local panel = CreateFrame('Frame', nil, frame)
	panel:SetPoint('TOPLEFT', PADDING, top)
	panel:SetPoint('TOPRIGHT', -PADDING, top)
	panel:SetHeight(options.height)
	panel.width = options.width - PADDING * 2
	options.build(panel)
end

function Controls.Popover(options)
	local anchor = Widget.Unwrap(options.anchor)
	local isOpen = popover and popover.anchor == anchor
	Close()
	if isOpen then return end

	local frame = Widget.New(UIParent, 'Frame', {
		bg = options.bg,
		border = options.border,
		size = { options.width, options.height + TITLE_HEIGHT + PADDING * 2 },
	}).frame
	BUILib.Float(frame)
	frame.anchor = anchor
	Widget.LiftAbove(frame, anchor)
	Widget.MatchScale(frame, anchor)
	frame:SetPoint('TOPRIGHT', anchor, 'BOTTOMRIGHT', 0, -4)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:Hide()

	AddShadow(frame, 2, 0.10)
	AddShadow(frame, 1, 0.06)

	local title = Controls.Text(frame, options.title, 12, Theme.text.muted)
	title:SetPoint('TOPLEFT', PADDING, -PADDING)
	Panel(frame, options)

	frame:SetScript('OnShow', frame.Raise)
	frame:SetScript('OnHide', function()
		frame:Hide()
		if popover ~= frame then return end

		watcher:SetScript('OnUpdate', nil)
		popover = nil
	end)

	popover = frame
	armed = not Controls.MouseDown()
	watcher:SetScript('OnUpdate', WatchClicks)
	Widget.ShowMenuAnimated(frame)
end
