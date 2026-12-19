local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local PADDING = 12
local TITLE_HEIGHT = 22
local SHADOW_ALPHAS = { 0.10, 0.06 }

local activePopover
local watcher = CreateFrame('Frame')

local function ClosePopover()
	if activePopover and activePopover:IsShown() then Widget.HideMenuAnimated(activePopover) end
	activePopover = nil
end

local function AddShadow(frame)
	for layer, alpha in ipairs(SHADOW_ALPHAS) do
		local shadow = frame:CreateTexture(nil, 'BACKGROUND', nil, -8 + layer)
		shadow:SetTexture(Widget.WHITE)
		shadow:SetVertexColor(0, 0, 0, alpha)

		local inset = 3 - layer
		shadow:SetPoint('TOPLEFT', frame, 'TOPLEFT', -inset, inset)
		shadow:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', inset, -inset)
	end
end

local function MouseDown()
	return IsMouseButtonDown('LeftButton') or IsMouseButtonDown('RightButton')
end

local function WatchClicks(frame, anchor)
	local armed = not MouseDown()

	watcher:SetScript('OnUpdate', function()
		if not frame:IsShown() then
			watcher:SetScript('OnUpdate', nil)
			return
		end

		if not anchor:IsVisible() then return ClosePopover() end

		local down = MouseDown()
		if not armed then
			armed = not down
			return
		end

		local clickedAway = down and not frame:IsMouseOver() and not anchor:IsMouseOver()
		if clickedAway and (BUILib._popupCount or 0) == 0 then ClosePopover() end
	end)
end

function Controls.Popover(options)
	local anchor = Widget.Unwrap(options.anchor)

	if activePopover and activePopover:IsShown() and activePopover.anchor == anchor then
		ClosePopover()
		return
	end
	ClosePopover()

	local contentTop = PADDING + TITLE_HEIGHT
	local totalHeight = contentTop + options.height + PADDING

	local frame = Widget.New(UIParent, 'Frame', nil, {
		bg = options.bg or Theme.bg.dark,
		border = options.border or Theme.border.light,
		size = { options.width, totalHeight },
	}).frame
	Widget.LiftAbove(frame, anchor)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:Hide()
	AddShadow(frame)

	local title = frame:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(title, BUILib.Font, 12, '')
	title:SetPoint('TOPLEFT', PADDING, -PADDING)
	title:SetText(options.title)
	title:SetTextColor(Theme.text.muted[1], Theme.text.muted[2], Theme.text.muted[3], 1)

	local panel = CreateFrame('Frame', nil, frame)
	panel:SetPoint('TOPLEFT', PADDING, -contentTop)
	panel:SetPoint('TOPRIGHT', -PADDING, -contentTop)
	panel:SetHeight(options.height)
	panel.width = options.width - PADDING * 2
	options.build(panel)

	Widget.MatchScale(frame, anchor)
	frame:ClearAllPoints()
	frame:SetPoint('TOPRIGHT', anchor, 'BOTTOMRIGHT', 0, -4)

	frame.anchor = anchor
	frame:SetScript('OnShow', frame.Raise)
	frame:SetScript('OnHide', function()
		if activePopover ~= frame then return end

		watcher:SetScript('OnUpdate', nil)
		activePopover = nil
	end)

	WatchClicks(frame, anchor)
	activePopover = frame
	Widget.ShowMenuAnimated(frame)
	return panel
end

Controls.ClosePopover = ClosePopover
