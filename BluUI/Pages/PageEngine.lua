local _, BUI = ...

local Pixel = BUI.Pixel
local SearchIndex, SearchResults = BUI.SearchIndex, BUI.SearchResults
local BUILib = BUI.BUILibClient
local Controls, Layout, Widget = BUILib.Controls, BUILib.Layout, BUILib.Widget

local OPTIONS_ADDON = 'BluUI_Options'
local WINDOW = { width = 1228, height = 848 }

local PageEngine = { pages = {}, pageOrder = {} }
BUI.PageEngine = PageEngine

local currentID = 'dashboard'
local navRail
local waitingForCombat = false

function PageEngine.RegisterPage(id, page)
	PageEngine.pages[id] = page
	table.insert(PageEngine.pageOrder, id)
end

function PageEngine.GetCurrentPage()
	return currentID
end

local function HidePage(page)
	if not page.frame:IsShown() then return end
	if page.OnHide then page.OnHide() end
	page.frame:Hide()
	-- it put its samples away, edit mode can have the same ones up
	BUI.EditMode.BringBackPreviews()
end

-- frames can't be deleted, so orphan it and build a new one next time
local function DiscardPage(page)
	HidePage(page)
	page.frame:SetParent(nil)
	page.frame = nil
	page.stale = nil
end

local function LeaveCurrentPage()
	local frame = PageEngine.pages[currentID].frame
	if not frame or not frame:IsShown() then return end

	HidePage(PageEngine.pages[currentID])
	if frame.railPage then frame.railPage:Reset() end
end

local function BuildSearch(window)
	local leftmost = window.footerLeftmost
	local search = Controls.SearchBox(leftmost:GetParent(), 'Search...', function(query)
		local results = SearchIndex.Search(query)
		if #results > 0 then
			SearchResults.Show(results, PageEngine.searchBox.frame)
		else
			SearchResults.Hide()
		end
	end, 200)
	PageEngine.searchBox = search

	local frame = search.frame
	frame:SetPoint('TOP', leftmost, 'TOP')
	frame:SetPoint('BOTTOM', leftmost, 'BOTTOM')
	frame:SetPoint('LEFT', window.footerVersion, 'RIGHT', Pixel.Scale(12), 0)
	frame:SetPoint('RIGHT', leftmost, 'LEFT', Pixel.Scale(-8), 0)
	frame.editbox:SetScript('OnEnterPressed', function(self)
		local best = SearchIndex.Search(self:GetText())[1]
		if not best then return end

		SearchResults.NavigateTo(best)
		self:SetText('')
		self:ClearFocus()
	end)
end

-- the window would be in the way. in combat edit mode doesn't open, so it stays
function PageEngine.OpenEditMode(key)
	if not InCombatLockdown() then PageEngine.window:Hide() end
	BUI.EditMode.OpenAt(key)
end

local function OpenEditMode() PageEngine.OpenEditMode() end

local function FooterButtons()
	local buttons = BUI.Scale.GetFooterButtons()
	table.insert(buttons, 1, { key = 'editMode', text = 'Edit mode', callback = OpenEditMode })
	return buttons
end

local function CreateWindow()
	local window = Layout.TopNavWindow({
		title = 'BluUI',
		icon = BUI.C.ICON_PATH,
		version = BUI.Version,
		globalName = 'BluUIFrame',
		width = WINDOW.width,
		height = WINDOW.height,
		minWidth = WINDOW.width,
		minHeight = WINDOW.height,
		pageWidth = 960,
		sidebarWidth = 220,
		strata = 'FULLSCREEN_DIALOG',
		frameLevel = 200,
		theme = BUI.GetDB().windowTheme,
		resolveFont = BUI.FetchFont,
		footerButtons = FooterButtons(),
		onLogoRightClick = OpenEditMode,
		logoTip = 'Right-click for edit mode',
		card = { onRestore = PageEngine.Show, heading = BUI.Nav.CurrentTitle },
	})
	PageEngine.window = window
	PageEngine.frame = window.frame

	BUILib.Float(window.frame)
	window.frame:Hide()
	window.frame:SetScale(BUI.db.global.windowScale / 100)
	Widget.RefreshHairlines()
	window:SetContentMinSize(895, 0)
	window:OnClosed(LeaveCurrentPage)

	BUI.Tools.AddPageWatermark(window.content)
	BUI.Scale.SetupButtons(window)
	BuildSearch(window)
	navRail = BUI.Nav.Build(window)
end

-- the center stays put, otherwise the window walks away from the slider
function PageEngine.SetWindowScale(percent)
	BUI.db.global.windowScale = percent
	local frame = PageEngine.frame
	local centerX, centerY = frame:GetCenter()
	local ratio = frame:GetScale() * 100 / percent
	frame:SetScale(percent / 100)
	frame:ClearAllPoints()
	frame:SetPoint('CENTER', UIParent, 'BOTTOMLEFT', centerX * ratio, centerY * ratio)

	Widget.PinToPixels(frame)
	Widget.RefreshHairlines()
	Pixel.RefreshBorders()
	PageEngine.MarkPagesStale()
end

local function BuildPage(page)
	page.frame = CreateFrame('Frame', nil, PageEngine.window.content)
	page.frame:SetAllPoints()
	page.frame:Hide()
	page.OnBuild(page.frame)
end

function PageEngine.NavigateToID(id)
	-- Show is still waiting on combat or the options addon, it'll open this one
	if not PageEngine.window then
		currentID = id
		return
	end

	local page = PageEngine.pages[id]
	if id == currentID and page.frame and page.frame:IsShown() then return end

	LeaveCurrentPage()
	if page.stale and page.frame then DiscardPage(page) end
	if not page.frame then BuildPage(page) end
	page.frame:Show()
	currentID = id
	navRail:Select(page.navParent or id)
end

function PageEngine.NavigateToTab(id, tab)
	PageEngine.NavigateToID(id)
	local frame = PageEngine.pages[id].frame
	if frame then frame.railPage:Select(tab) end
end

function PageEngine.EnsureLoaded()
	if C_AddOns.IsAddOnLoaded(OPTIONS_ADDON) then return true end

	local loaded, reason = C_AddOns.LoadAddOn(OPTIONS_ADDON)
	if not loaded then
		BUI.Print(('Could not load the BluUI_Options folder (%s). Reinstall BluUI so both the BluUI and BluUI_Options folders are present.'):format(tostring(reason)))
	end
	return loaded
end

local function ShowAfterCombat()
	if waitingForCombat then return end

	waitingForCombat = true
	BUI.Print('Settings will open when combat ends.')
	BUI.Events:AfterCombat(function()
		waitingForCombat = false
		PageEngine.Show()
	end, 'PageEngine.Show')
end

function PageEngine.Show()
	if InCombatLockdown() then return ShowAfterCombat() end

	if not C_AddOns.IsAddOnLoaded(OPTIONS_ADDON) then
		-- loading it is slow enough, build the window next frame
		if PageEngine.EnsureLoaded() then C_Timer.After(0, PageEngine.Show) end
		return
	end

	if not PageEngine.window then CreateWindow() end
	PageEngine.window:Show()
	PageEngine.NavigateToID(currentID)
	-- last, a page from the profile you left has nothing to paint with
	BUI.ReassertBUILib()
end

function PageEngine.Toggle()
	if PageEngine.frame and PageEngine.frame:IsShown() then
		PageEngine.window:Hide()
	else
		PageEngine.Show()
	end
end

-- the page being looked at only gets flagged, everything else goes now
function PageEngine.MarkPagesStale()
	for id, page in pairs(PageEngine.pages) do
		if page.frame then
			if id == currentID and page.frame:IsVisible() then
				page.stale = true
			else
				DiscardPage(page)
			end
		end
	end
end

function PageEngine.RefreshCurrentPage()
	if not PageEngine.frame or not PageEngine.frame:IsShown() then return end

	local page = PageEngine.pages[currentID]
	local tabs = page.frame._page
	local openTab = tabs and tabs.currentTab
	DiscardPage(page)
	PageEngine.NavigateToID(currentID)

	-- a new spec can have fewer tabs than the last one
	tabs = page.frame._page
	if openTab and openTab > 1 and tabs.tabContents[openTab] then tabs:SetTab(openTab) end
end

function PageEngine.RebuildAllPages()
	PageEngine.MarkPagesStale()
	PageEngine.RefreshCurrentPage()
end
