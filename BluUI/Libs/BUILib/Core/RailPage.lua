local BUILib = LibStub("BUILib")
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Layout = BUILib.Layout

local RAIL_WIDTH = 160
local RAIL_GAP = 32
local RAIL_SCROLL = 16
local SCROLL_PAD = 4
local BLOCK_GAP = 8
local BOTTOM_GAP = 24

function Layout.RailPage(tab, shell, spec)
	local window = shell.window
	local kit = Layout.TableKit(window)
	local railWidth = spec.rail.width or RAIL_WIDTH
	local contentX = railWidth + RAIL_GAP
	local contentWidth = tab.width - contentX
	local query, current = '', nil
	local panes = {}
	local page = {}
	local adapter

	local tall = spec.rail.tall
	local block = CreateFrame('Frame', nil, tab.child)
	block:SetWidth(tab.width)
	local head, top, Align, headTop, ShowPreview = Layout.PinnedHead(tab, kit, spec, block, spec.placeholder and function(text)
		query = text
		page:Resize()
	end, tall and contentX)
	local tabPadding = tab.topPadding or Layout.DEFAULT_PADDING
	local blockGap = spec.plain and -tabPadding or BLOCK_GAP
	local padding = tabPadding + blockGap
	local contentTop = top + padding
	local railTop = tall and (headTop + padding) or contentTop

	local railScroll = Controls.ScrollFrame(head, railWidth + SCROLL_PAD * 2, 1, railWidth)
	railScroll:ClearAllPoints()
	railScroll:SetPoint('TOPLEFT', -SCROLL_PAD, -(railTop - SCROLL_PAD))
	railScroll:SetPoint('BOTTOM', tab.frame, 'BOTTOM', 0, -SCROLL_PAD)
	local rail = Layout.Rail(window, railScroll.child, railWidth - RAIL_SCROLL, {
		style = spec.rail.style,
		groups = spec.rail.groups,
		isDone = spec.rail.isDone,
		onSelect = function(item) page:Select(item.id) end,
	})
	rail.frame:SetPoint('TOPLEFT')
	railScroll:SetChildHeight(rail.height)

	if spec.tabs then
		local index, contents = {}, {}
		for position, id in ipairs(spec.tabs) do
			if type(id) == 'string' then index[id] = position end
			contents[position] = tab
		end
		adapter = { tabContents = contents, index = index }
		function adapter:SetTab(position)
			local id = spec.tabs[position]
			if type(id) == 'function' then id = id() end
			page:Select(id or rail.entries[1].item.id)
		end
		page.adapter = adapter
	end

	local divider = window:Fill(head, 'rule', 'ARTWORK')
	divider:SetPoint('TOP', head, 'TOP', 0, tall and 0 or -contentTop)
	divider:SetPoint('LEFT', head, 'LEFT', railWidth + math.floor(RAIL_GAP / 2), 0)
	divider:SetPoint('BOTTOM', tab.frame, 'BOTTOM', 0, 0)
	BUILib.Widget.HairlineWidth(divider)

	local blocker
	local function PlaceBlocker()
		blocker:SetPoint('TOPLEFT', head, 'TOPLEFT', railWidth + math.floor(RAIL_GAP / 2) + 1, -(contentTop - SCROLL_PAD))
	end

	local function FitPreview()
		local preview = spec.preview
		if not preview or not preview.shown then return end
		contentTop = ShowPreview(preview.shown(current)) + padding
		if not tall then
			railScroll:SetPoint('TOPLEFT', -SCROLL_PAD, -(contentTop - SCROLL_PAD))
			divider:SetPoint('TOP', head, 'TOP', 0, -contentTop)
		end
		if blocker then PlaceBlocker() end
	end

	local content = CreateFrame('Frame', nil, block)
	content:SetPoint('TOPLEFT', contentX, 0)
	content:SetSize(contentWidth, 1)

	local function Place()
		local height = 0
		if current then
			for _, section in ipairs(panes[current.id].sections) do
				if section.frame then
					height = section:Layout(height, query)
				else
					section:ClearAllPoints()
					section:SetPoint('TOPLEFT', 0, -height)
					height = height + section:GetHeight()
				end
			end
		end
		content:SetHeight(math.max(1, height))
		return height + BOTTOM_GAP
	end

	function page:Resize()
		local height = Place()
		block:SetHeight(height)
		block.layoutHeight = height
		BUILib.Defer(function()
			Align()
			tab:Refresh()
		end)
	end

	function page:Select(id)
		local previous = current and panes[current.id]
		if previous then previous.frame:Hide() end
		if not current or current.id ~= id then tab.scroll:ScrollToTop() end
		current = rail.byID[id].item
		if adapter then adapter.currentTab = adapter.index[id] end
		rail:Select(id)
		railScroll:SetChildHeight(rail.height)
		FitPreview()
		local pane = panes[id]
		if not pane then
			local frame = CreateFrame('Frame', nil, content)
			frame:SetAllPoints()
			frame:Hide()
			pane = { frame = frame, sections = spec.build(kit, shell, frame, contentWidth, current, page) }
			panes[id] = pane
		end
		pane.frame:Show()
		self:Resize()
	end

	function page:RefreshRail()
		rail:Refresh()
		railScroll:SetChildHeight(rail.height)
	end

	function page:RebuildCurrent()
		if current then self:Rebuild(current.id) end
	end

	function page:Rebuild(id)
		for paneID, pane in pairs(panes) do
			if id == nil or paneID == id then
				pane.frame:Hide()
				pane.frame:SetParent(nil)
				panes[paneID] = nil
			end
		end
		if current and (id == nil or current.id == id) then self:Select(current.id) end
	end

	function page:Reset()
		self:Select(rail.entries[1].item.id)
	end

	tab.frame:GetParent().railPage = page
	page:Select(spec.rail.selected or rail.entries[1].item.id)
	if spec.disabled then
		blocker = Layout.DisableWhen(window, function() return spec.disabled(current) end, head, { block })
		PlaceBlocker()
		blocker:SetPoint('BOTTOMRIGHT', tab.frame, 'BOTTOMRIGHT')
	end
	Layout.Add(tab, block, blockGap)
	Align()
	tab:Refresh()
	return page
end
