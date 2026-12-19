local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Layout = BUILib.Layout

local Shell = {}
Shell.__index = Shell

local function BuildPage(shell, page)
	local container = CreateFrame('Frame', nil, shell.window.content)
	container:SetAllPoints()

	local layoutPage = Layout.Page(container, shell.config.pageWidth)
	page.build(layoutPage:GetTab(1), shell)
	layoutPage:AutoRefresh()
	page.container = container
end

local function DiscardPage(page)
	page.container:Hide()
	page.container:SetParent(nil)
	page.container = nil
end

function Shell:AddPage(pageID, page)
	self.pages[pageID] = page
end

function Shell:ShowPage(pageID)
	local page = self.pages[pageID]
	local previous = self.current and self.pages[self.current]
	if previous and previous ~= page and previous.container then previous.container:Hide() end

	if page.container then
		page.container:Show()
	else
		BuildPage(self, page)
	end
	self.current = pageID
end

function Shell:RebuildPage(pageID)
	local page = self.pages[pageID]
	if not page.container then return end

	DiscardPage(page)
	if self.current == pageID then self:ShowPage(pageID) end
end

function Shell:Open(pageID)
	if not self.window then
		self.window = Layout.TopNavWindow(self.config)
		self.config.onWindowCreated(self.window)
	end

	BUILib.SetPopupParent(self.window.frame)
	self.window:Show()
	self:ShowPage(pageID)
end

function Shell:IsShown()
	return self.window ~= nil and self.window.frame:IsShown()
end

function Layout.Shell(config)
	return setmetatable({ config = config, pages = {} }, Shell)
end
