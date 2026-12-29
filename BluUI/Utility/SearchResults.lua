local _, BUI = ...

local Pixel = BUI.Pixel
local BUILib = BUI.BUILibClient
local Theme, Widget = BUILib.Theme, BUILib.Widget

local SearchResults = {}
BUI.SearchResults = SearchResults

local ROW = { width = 280, height = 28, visible = 10 }
local LIST_PAD = 4
local SCROLL_SECONDS = 0.3
local GLOW = { red = 0.04, green = 0.73, blue = 0.71, pulse = 4, fade = 1 }

local dropdown, list
local rows = {}
local scroller, pulser = CreateFrame('Frame'), CreateFrame('Frame')
local bar, litLabel

local function BuildDropdown()
	dropdown = Widget.New(BUI.PageEngine.frame, 'Frame', { bg = Theme.bg.panel, border = Theme.border.dark, size = { 300, 100 } }).frame
	dropdown:SetFrameStrata('FULLSCREEN_DIALOG')
	dropdown:SetFrameLevel(500)
	dropdown:EnableKeyboard(false)
	dropdown:EnableMouse(true)

	local scroll = BUILib.Controls.ScrollFrame(dropdown)
	scroll:SetPoint('TOPLEFT', Pixel.Scale(LIST_PAD), Pixel.Scale(-LIST_PAD))
	scroll:SetPoint('BOTTOMRIGHT', Pixel.Scale(-LIST_PAD), Pixel.Scale(LIST_PAD))
	list = scroll.child
end

local function OnRowClick(row)
	SearchResults.Hide()
	SearchResults.NavigateTo(row.result)
	local searchBox = BUI.PageEngine.searchBox
	searchBox:SetValue('')
	searchBox.frame.editbox:ClearFocus()
end

local function NewRowText(row, size, y)
	local text = row:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, BUILib.Font, '')
	text:SetPoint('TOPLEFT', Pixel.Scale(8), Pixel.Scale(y))
	return text
end

local function NewRow(index)
	local row = CreateFrame('Button', nil, list)
	row:SetSize(Pixel.Scale(ROW.width), Pixel.Scale(ROW.height))
	row:SetPoint('TOPLEFT', 0, Pixel.Scale(-(index - 1) * ROW.height))

	local hover = row:CreateTexture(nil, 'HIGHLIGHT')
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.06)

	row.crumb = NewRowText(row, 10, -3)
	row.crumb:SetTextColor(0.5, 0.5, 0.5)
	row.label = NewRowText(row, 12, -14)
	row.label:SetTextColor(1, 1, 1)
	row:SetScript('OnClick', OnRowClick)
	return row
end

local function FillRow(row, result)
	local crumb = result.pageTitle
	if result.tabName then crumb = crumb .. ' > ' .. result.tabName end
	if result.panel then crumb = crumb .. ' > ' .. result.panel end
	row.crumb:SetText(crumb)
	row.label:SetText(result.label)
	row.result = result
	row:Show()
end

function SearchResults.Show(results, anchor)
	if not dropdown then BuildDropdown() end

	for index, result in ipairs(results) do
		rows[index] = rows[index] or NewRow(index)
		FillRow(rows[index], result)
	end
	for index = #results + 1, #rows do rows[index]:Hide() end

	list:SetHeight(Pixel.Scale(#results * ROW.height))
	dropdown:SetHeight(Pixel.Scale(math.min(#results, ROW.visible) * ROW.height + 16))
	dropdown:ClearAllPoints()
	dropdown:SetPoint('BOTTOMLEFT', anchor, 'TOPLEFT', 0, Pixel.Scale(2))
	dropdown:SetPoint('BOTTOMRIGHT', anchor, 'TOPRIGHT', 0, Pixel.Scale(2))
	dropdown:Show()
end

function SearchResults.Hide()
	if dropdown then dropdown:Hide() end
end

local function FindLabel(frame, text, depth)
	if depth > 8 then return nil end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType('FontString') and region:GetText() == text then return region end
	end
	for _, child in ipairs({ frame:GetChildren() }) do
		local found = child:IsShown() and FindLabel(child, text, depth + 1)
		if found then return found end
	end
end

local function ScrollTo(scroll, goal)
	local view = scroll.scrollFrame
	local start, elapsed = view:GetVerticalScroll(), 0
	scroller:SetScript('OnUpdate', function(_, seconds)
		elapsed = elapsed + seconds
		local left = 1 - math.min(elapsed / SCROLL_SECONDS, 1)
		view:SetVerticalScroll(goal + (start - goal) * left * left)
		scroll:UpdateScroll()
		if left == 0 then scroller:SetScript('OnUpdate', nil) end
	end)
end

local function ScrollIntoView(scroll, page, label)
	local view = scroll.scrollFrame
	local labelTop, viewTop, pageTop = label:GetTop(), view:GetTop(), page:GetTop()
	-- closed again before we got here
	if not (labelTop and viewTop and pageTop) then return end

	local viewHeight = view:GetHeight()
	local inUpperPart = labelTop <= viewTop and labelTop >= viewTop - viewHeight * 0.4
	if inUpperPart and label:GetBottom() >= view:GetBottom() then return end
	local furthest = math.max(0, page:GetHeight() - viewHeight)
	ScrollTo(scroll, math.clamp(pageTop - labelTop - viewHeight * 0.3, 0, furthest))
end

local function ClearHighlight()
	pulser:SetScript('OnUpdate', nil)
	if not litLabel then return end
	bar:Hide()
	bar:SetParent(nil)
	litLabel:SetTextColor(bar.red, bar.green, bar.blue)
	litLabel = nil
end

local function BuildBar()
	bar = CreateFrame('Frame')
	local fill = bar:CreateTexture(nil, 'OVERLAY')
	fill:SetAllPoints()
	fill:SetColorTexture(GLOW.red, GLOW.green, GLOW.blue)
end

local function Highlight(label)
	ClearHighlight()
	if not bar then BuildBar() end

	local row = label:GetParent()
	bar:SetParent(row)
	bar:ClearAllPoints()
	bar:SetPoint('LEFT', row, 'LEFT', Pixel.Scale(-4), 0)
	bar:SetPoint('RIGHT', row, 'RIGHT', Pixel.Scale(4), 0)
	bar:SetPoint('TOP', label, 'TOP', 0, Pixel.Scale(8))
	bar:SetPoint('BOTTOM', label, 'BOTTOM', 0, Pixel.Scale(-8))
	bar:SetFrameLevel(row:GetFrameLevel() + 100)
	bar:SetAlpha(0.6)
	bar:Show()

	litLabel = label
	bar.red, bar.green, bar.blue = label:GetTextColor()
	label:SetTextColor(GLOW.red, GLOW.green, GLOW.blue)

	local elapsed = 0
	pulser:SetScript('OnUpdate', function(_, seconds)
		elapsed = elapsed + seconds
		if elapsed < GLOW.pulse then
			bar:SetAlpha(0.4 + 0.2 * math.sin(elapsed * 8))
		elseif elapsed < GLOW.pulse + GLOW.fade then
			bar:SetAlpha(0.6 * (1 - (elapsed - GLOW.pulse) / GLOW.fade))
		else
			ClearHighlight()
		end
	end)
end

local function ShowSetting(pageFrame, result)
	local page = pageFrame._page
	if not page then return end
	local tab = page.tabContents[result.tab or 1]
	-- headings are in capitals
	local label = tab and tab.child and (FindLabel(tab.child, result.label, 0) or FindLabel(tab.child, result.label:upper(), 0))
	if not label then return end
	ScrollIntoView(tab.scroll, tab.child, label)
	Highlight(label)
end

local function OpenTab(pageFrame, result)
	if result.sidebar then
		-- not there while action bars are off
		if pageFrame._selectModule then pageFrame._selectModule(result.sidebar) end
		return
	end
	local page = pageFrame._page
	if not page or not result.tab then return end
	page:SetTab(result.tab)
	local tab = page.tabContents[result.tab]
	if tab and tab.scroll then
		tab.scroll.scrollFrame:SetVerticalScroll(0)
		tab.scroll:UpdateScroll()
	end
end

function SearchResults.NavigateTo(result)
	local PageEngine = BUI.PageEngine
	PageEngine.NavigateToID(result.page)

	-- the page needs a moment to lay itself out
	C_Timer.After(0, function()
		local pageFrame = PageEngine.pages[result.page].frame
		if not pageFrame then return end
		OpenTab(pageFrame, result)
		C_Timer.After(0.15, function() ShowSetting(pageFrame, result) end)
	end)
end
