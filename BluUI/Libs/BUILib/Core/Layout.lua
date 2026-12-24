local BUILib = LibStub('BUILib')
local Layout = BUILib.Layout
local Widget = BUILib.Widget

Layout.DEFAULT_PADDING = 20

local deferred = {}
local queued = {}
local deferFrame = CreateFrame('Frame')
deferFrame:Hide()

deferFrame:SetScript('OnUpdate', function()
	local actions = deferred
	deferred = {}
	deferFrame:Hide()

	for _, Action in ipairs(actions) do queued[Action] = nil end
	for _, Action in ipairs(actions) do Action() end
end)

-- runs on the next frame, asking twice still runs it once
function BUILib.Defer(Action)
	if queued[Action] then return end
	queued[Action] = true
	table.insert(deferred, Action)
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

	local frameHeight = self.frame:GetHeight() - self.pinnedHeight
	if frameHeight < 50 then return end
	self.refreshing = true

	local rawHeight = self:GetContentHeight()
	local contentHeight = math.max(rawHeight + 20, 100)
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
	local height = math.round(control.layoutHeight or control:GetHeight())
	Layout.PositionInTab(tab, control, height, topMargin)
end

function Layout.ItemList(tab, settings)
	settings.width = tab.width
	local list = BUILib.Controls.ItemList(tab.child, settings)
	Layout.PositionInTab(tab, list, 44 + settings.height, 14)
	return list
end

local function PageFrame(parent)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetPoint('TOPLEFT', 0, 0)
	frame:SetPoint('BOTTOMRIGHT', 0, 14)
	frame:Hide()
	return frame
end

local function PinnedStrip(frame)
	local pinned = CreateFrame('Frame', nil, frame)
	pinned:SetPoint('TOPLEFT', frame, 'TOPLEFT', 0, 0)
	pinned:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', 0, 0)
	pinned:SetHeight(1)
	pinned:Hide()
	return pinned
end

local function PageContent(frame, width)
	local scroll = BUILib.Controls.ScrollFrame(frame)
	local child = CreateFrame('Frame', nil, scroll.child)
	child:SetPoint('TOPLEFT', scroll.child, 'TOPLEFT', 0, 0)
	child:SetSize(width, 100)

	return Layout.ApplyContentMixin({
		frame = frame,
		scroll = scroll,
		child = child,
		pinned = PinnedStrip(frame),
		pinnedHeight = 0,
		width = width,
	})
end

-- the pinned strip stays put above the part that scrolls
local function PlaceScroll(content)
	content.scroll:ClearAllPoints()
	content.scroll:SetPoint('TOPLEFT', content.frame, 'TOPLEFT', 0, -content.pinnedHeight)
	content.scroll:SetPoint('BOTTOMRIGHT', content.frame, 'BOTTOMRIGHT', 0, 0)
end

local function SetPinnedHeight(content, height)
	content.pinnedHeight = height
	content.pinned:SetShown(height > 0)
	content.pinned:SetHeight(height > 0 and height or 1)
	PlaceScroll(content)
end

local function CenterContent(content)
	local frameWidth = content.frame:GetWidth()
	if frameWidth < 50 or content.frame:GetHeight() < 50 then return end

	local child, scrollChild = content.child, content.scroll.child
	scrollChild:SetWidth(math.max(frameWidth - 24, content.width))
	local indent = math.max(0, (frameWidth - content.width) / 2 - 4)
	child:ClearAllPoints()
	child:SetPoint('TOPLEFT', scrollChild, 'TOPLEFT', Widget.SnapX(indent - Layout.DEFAULT_PADDING, Widget.OnePixel(child)), 0)
end

function Layout.Page(parent, width)
	local frame = PageFrame(parent)
	local content = PageContent(frame, width)
	content.SetPinnedHeight = SetPinnedHeight

	local function Refresh()
		content:Refresh()
	end

	frame:SetScript('OnSizeChanged', function()
		CenterContent(content)
		if not content.refreshing then BUILib.Defer(Refresh) end
	end)
	frame:SetScript('OnShow', function()
		CenterContent(content)
		BUILib.Defer(Refresh)
	end)

	-- the pinned strip reads this position while the page gets built, even when nothing is on screen yet
	PlaceScroll(content)
	CenterContent(content)
	frame:Show()

	return {
		tabContents = { content },
		currentTab = 1,
		GetTab = function(page, index) return page.tabContents[index] end,
		SetTab = nop,
		AutoRefresh = function() BUILib.Defer(Refresh) end,
	}
end
