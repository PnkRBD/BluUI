local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Layout = BUILib.Layout
local Widget = BUILib.Widget

Layout.DEFAULT_PADDING = 20

local LIST_GAP = 14
local SCROLL_LEFT_PAD = 4
local SCROLL_BOTTOM_PAD = 20

local deferred = {}
local queued = {}
local deferFrame = CreateFrame('Frame', 'BUILib_DeferFrame')
deferFrame:Hide()

deferFrame:SetScript('OnUpdate', function(self)
	local callbacks = deferred
	deferred = {}
	self:Hide()

	for _, callback in ipairs(callbacks) do queued[callback] = nil end
	for _, callback in ipairs(callbacks) do callback() end
end)

function BUILib.Defer(callback)
	if queued[callback] then return end
	queued[callback] = true
	deferred[#deferred + 1] = callback
	deferFrame:Show()
end

local ContentMixin = {}

function ContentMixin:AddY(amount)
	self.y = math.floor(self.y - amount)
end

function ContentMixin:GetAnchor(topMargin)
	if self.lastControl then return self.lastControl, math.floor(-topMargin) end
	return nil, -(self.topPadding or Layout.DEFAULT_PADDING)
end

function ContentMixin:GetContentHeight()
	local top = self.child:GetTop()
	local lowest = 0
	if top then
		for _, child in ipairs({ self.child:GetChildren() }) do
			if child:IsShown() and child:GetHeight() > 0 then
				local bottom = child:GetBottom()
				if bottom then lowest = math.max(lowest, top - bottom) end
			end
		end
	end

	if lowest > 0 then return lowest end
	return math.abs(self.y)
end

function ContentMixin:Refresh()
	if self.refreshing then return end

	local frameHeight = Widget.SafeGetHeight(self.frame) - self.pinnedHeight
	if frameHeight < 50 then return end
	self.refreshing = true

	local rawHeight = self:GetContentHeight()
	local contentHeight = math.max(rawHeight + SCROLL_BOTTOM_PAD, 100)
	self.child:SetHeight(contentHeight)

	local visibleHeight = frameHeight - 8
	local needsScroll = rawHeight > visibleHeight
	self.scroll:SetChildHeight(needsScroll and contentHeight or visibleHeight)
	self.scroll.scrollFrame:SetPoint('BOTTOMRIGHT', needsScroll and -14 or -4, 4)
	self.refreshing = false
end

function Layout.ApplyContentMixin(content)
	for key, method in pairs(ContentMixin) do
		if not content[key] then content[key] = method end
	end
	content.y = content.y or -Layout.DEFAULT_PADDING
	return content
end

function Layout.PositionInTab(tab, control, height, topMargin)
	local anchor, offset = tab:GetAnchor(topMargin)
	if anchor then
		control:SetPoint('TOPLEFT', anchor, 'BOTTOMLEFT', 0, offset)
	else
		control:SetPoint('TOPLEFT', Layout.DEFAULT_PADDING, offset - topMargin)
	end

	tab.lastControl = Widget.Unwrap(control)
	tab:AddY(topMargin + height)
end

function Layout.Add(tab, control, topMargin)
	if not control.layoutHeight then control:SetWidth(tab.width) end
	local height = math.floor((control.layoutHeight or control:GetHeight()) + 0.5)
	Layout.PositionInTab(tab, control, height, topMargin)
end

function Layout.ItemList(tab, options)
	options.width = tab.width
	local list = BUILib.Controls.ItemList(tab.child, options)
	Layout.PositionInTab(tab, list, 44 + options.height, LIST_GAP)
	return list
end

function Layout.Page(parent, width)
	local container = CreateFrame('Frame', nil, parent)
	container:SetPoint('TOPLEFT', 0, 0)
	container:SetPoint('BOTTOMRIGHT', 0, 14)
	container:Hide()

	local scroll = BUILib.Controls.ScrollFrame(container)

	local pinned = CreateFrame('Frame', nil, container)
	pinned:SetPoint('TOPLEFT', container, 'TOPLEFT', 0, 0)
	pinned:SetPoint('TOPRIGHT', container, 'TOPRIGHT', 0, 0)
	pinned:SetHeight(1)
	pinned:Hide()

	local wrapper = CreateFrame('Frame', nil, scroll.child)
	wrapper:SetWidth(width)
	wrapper:SetHeight(100)
	wrapper:SetPoint('TOPLEFT', scroll.child, 'TOPLEFT', 0, 0)

	local content = Layout.ApplyContentMixin({
		frame = container,
		scroll = scroll,
		child = wrapper,
		pinned = pinned,
		pinnedHeight = 0,
		width = width,
	})

	local function AnchorScroll()
		scroll:ClearAllPoints()
		scroll:SetPoint('TOPLEFT', container, 'TOPLEFT', 0, -content.pinnedHeight)
		scroll:SetPoint('BOTTOMRIGHT', container, 'BOTTOMRIGHT', 0, 0)
	end
	AnchorScroll()

	function content:SetPinnedHeight(height)
		self.pinnedHeight = height
		pinned:SetShown(height > 0)
		pinned:SetHeight(height > 0 and height or 1)
		AnchorScroll()
	end

	local function UpdateWrapperPosition()
		local containerWidth = container:GetWidth()
		if containerWidth < 50 or container:GetHeight() < 50 then return end

		scroll.child:SetWidth(math.max(containerWidth - 24, width))
		local indent = math.max(0, (containerWidth - width) / 2 - SCROLL_LEFT_PAD)
		local pixel = PixelUtil.GetPixelToUIUnitFactor() / wrapper:GetEffectiveScale()
		wrapper:ClearAllPoints()
		wrapper:SetPoint('TOPLEFT', scroll.child, 'TOPLEFT', Widget.SnapX(indent - Layout.DEFAULT_PADDING, pixel), 0)
	end

	local function RefreshContent()
		content:Refresh()
	end

	container:SetScript('OnSizeChanged', function()
		UpdateWrapperPosition()
		if content.refreshing then return end
		BUILib.Defer(RefreshContent)
	end)

	container:SetScript('OnShow', function()
		UpdateWrapperPosition()
		BUILib.Defer(RefreshContent)
	end)
	UpdateWrapperPosition()

	local page = { tabContents = { content }, currentTab = 1 }

	function page:GetTab(index)
		return self.tabContents[index]
	end

	function page:SetTab() end

	function page:AutoRefresh()
		BUILib.Defer(RefreshContent)
	end

	container:Show()
	return page
end
