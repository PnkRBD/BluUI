local BUILib = LibStub('BUILib')
local Layout = BUILib.Layout

local Shell = {}
Shell.__index = Shell

local function BuildPage(shell, page)
	page.container = CreateFrame('Frame', nil, shell.window.content)
	page.container:SetAllPoints()

	local layoutPage = Layout.Page(page.container, shell.config.pageWidth)
	page.build(layoutPage:GetTab(1), shell)
	layoutPage:AutoRefresh()
end

function Shell:AddPage(pageID, page)
	self.pages[pageID] = page
end

function Shell:RebuildPage(pageID)
	local page = self.pages[pageID]
	if not page.container then return end

	page.container:Hide()
	page.container:SetParent(nil)
	BuildPage(self, page)
end

-- nothing gets built until somebody opens it
function Shell:Open(pageID)
	if not self.window then
		self.window = Layout.TopNavWindow(self.config)
		self.config.onWindowCreated(self.window)
	end

	BUILib.SetPopupParent(self.window.frame)
	self.window:Show()
	local page = self.pages[pageID]
	if not page.container then BuildPage(self, page) end
end

function Shell:IsShown()
	return self.window ~= nil and self.window.frame:IsShown()
end

function Layout.Shell(config)
	return setmetatable({ config = config, pages = {} }, Shell)
end
