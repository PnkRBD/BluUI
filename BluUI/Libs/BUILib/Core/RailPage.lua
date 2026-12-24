local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Widget = BUILib.Widget

local RAIL = { width = 160, gap = 32, scrollRoom = 16 }
local SCROLL_PAD = 4
local BLOCK_GAP = 8
local BOTTOM_GAP = 24

local function RailScroll(tab, head, width)
	local scroll = Controls.ScrollFrame(head.frame, width + SCROLL_PAD * 2, 1, width)
	scroll:ClearAllPoints()
	scroll:SetPoint('BOTTOM', tab.frame, 'BOTTOM', 0, -SCROLL_PAD)
	return scroll
end

-- search results only know tab numbers, this turns them into rail items
local function TabAdapter(tab, page, rail, ids)
	local adapter = { tabContents = {}, index = {} }
	for position, id in ipairs(ids) do
		adapter.tabContents[position] = tab
		if type(id) == 'string' then adapter.index[id] = position end
	end

	function adapter:SetTab(position)
		local id = ids[position]
		if type(id) == 'function' then id = id() end
		page:Select(id or rail.entries[1].item.id)
	end

	return adapter
end

-- most panes hand over boards, a few hand over plain frames
local function StackSections(sections, query)
	local height = 0
	for _, section in ipairs(sections) do
		if section.frame then
			height = section:Layout(height, query)
		else
			section:ClearAllPoints()
			section:SetPoint('TOPLEFT', 0, -height)
			height = height + section:GetHeight()
		end
	end
	return height
end

function Layout.RailPage(tab, shell, spec)
	local window = shell.window
	local kit = Layout.TableKit(window)
	local isTall = spec.rail.tall
	local railWidth = spec.rail.width or RAIL.width
	local dividerX = railWidth + math.floor(RAIL.gap / 2)
	local contentX = railWidth + RAIL.gap
	local contentWidth = tab.width - contentX

	local page = {}
	local panes = {}
	local query = ''
	local current

	local head = Layout.PinnedHead(tab, kit, window, spec, spec.placeholder and function(text)
		query = text
		page:Resize()
	end, isTall and contentX)
	local blockGap = spec.plain and -Layout.DEFAULT_PADDING or BLOCK_GAP
	local padding = Layout.DEFAULT_PADDING + blockGap

	local railScroll = RailScroll(tab, head, railWidth)
	local rail = Layout.Rail(window, railScroll.child, railWidth - RAIL.scrollRoom, {
		style = spec.rail.style,
		groups = spec.rail.groups,
		isDone = spec.rail.isDone,
		onSelect = function(item) page:Select(item.id) end,
	})
	rail.frame:SetPoint('TOPLEFT')

	local divider = window:Fill(head.frame, 'rule', 'ARTWORK')
	divider:SetPoint('LEFT', head.frame, 'LEFT', dividerX, 0)
	divider:SetPoint('BOTTOM', tab.frame, 'BOTTOM')
	Widget.HairlineWidth(divider)

	local content = CreateFrame('Frame', nil, head.block)
	content:SetPoint('TOPLEFT', contentX, 0)
	content:SetSize(contentWidth, 1)

	local blocker
	local headHeight = head.height

	-- a tall rail starts beside the preview, a normal one under it
	local function PlaceUnderHead()
		local top = headHeight + padding
		local railTop = isTall and head.shortHeight + padding or top
		railScroll:SetPoint('TOPLEFT', -SCROLL_PAD, -(railTop - SCROLL_PAD))
		divider:SetPoint('TOP', head.frame, 'TOP', 0, isTall and 0 or -top)
		if blocker then blocker:SetPoint('TOPLEFT', head.frame, 'TOPLEFT', dividerX + 1, -(top - SCROLL_PAD)) end
	end
	PlaceUnderHead()

	local function BuildPane(id)
		local frame = CreateFrame('Frame', nil, content)
		frame:SetAllPoints()
		frame:Hide()
		panes[id] = { frame = frame, sections = spec.build(kit, shell, frame, contentWidth, current, page) }
	end

	function page:Resize()
		local height = StackSections(panes[current.id].sections, query)
		content:SetHeight(math.max(1, height))
		head.FitBlock(height + BOTTOM_GAP)
	end

	function page:Select(id)
		if current and panes[current.id] then panes[current.id].frame:Hide() end
		if not current or current.id ~= id then tab.scroll:ScrollToTop() end

		current = rail.byID[id].item
		if self.adapter then self.adapter.currentTab = self.adapter.index[id] end
		rail:Select(id)
		railScroll:SetChildHeight(rail.height)
		if spec.preview and spec.preview.shown then
			headHeight = head.ShowPreview(spec.preview.shown(current))
			PlaceUnderHead()
		end

		if not panes[id] then BuildPane(id) end
		panes[id].frame:Show()
		self:Resize()
	end

	function page:RefreshRail()
		rail:Refresh()
		railScroll:SetChildHeight(rail.height)
	end

	function page:RebuildCurrent()
		self:Rebuild(current.id)
	end

	-- no id means every pane
	function page:Rebuild(id)
		for paneID, pane in pairs(panes) do
			if not id or paneID == id then
				pane.frame:Hide()
				pane.frame:SetParent(nil)
				panes[paneID] = nil
			end
		end
		if not id or current.id == id then self:Select(current.id) end
	end

	function page:Reset()
		self:Select(rail.entries[1].item.id)
	end

	if spec.tabs then page.adapter = TabAdapter(tab, page, rail, spec.tabs) end
	tab.frame:GetParent().railPage = page
	page:Select(spec.rail.selected or rail.entries[1].item.id)

	-- asks about the current item, so it needs one first
	if spec.disabled then
		blocker = Layout.DisableWhen(window, function() return spec.disabled(current) end, head.frame, { head.block })
		blocker:SetPoint('BOTTOMRIGHT', tab.frame, 'BOTTOMRIGHT')
		PlaceUnderHead()
	end
	head.AddBlock(blockGap)
	return page
end
