local _, BUI = ...

local Navigation = {}
BUI.Nav = Navigation

-- a page missing from here still shows up, just at the bottom with no heading
local SECTIONS = {
	{ header = 'General', ids = { 'dashboard', 'cursor', 'minimap', 'datatext', 'tooltips', 'markers', 'auras' } },
	{ header = 'Combat', ids = { 'actionbars', 'power', 'cdm', 'castbars', 'unitframes', 'damagemeter' } },
	{ header = 'Quality of life', ids = { 'qol' } },
	{ header = 'System', ids = { 'settings', 'exportimport' } },
}

function Navigation.Build(window)
	local engine = BUI.PageEngine
	return window:SetNavStyle({
		pageOrder = engine.pageOrder,
		pages = engine.pages,
		showPage = engine.NavigateToID,
		sections = SECTIONS,
	})
end

function Navigation.CurrentTitle()
	local page = BUI.PageEngine.pages[BUI.PageEngine.GetCurrentPage()]
	return BUI.BUILibClient.Widget.StripColorCodes(page.buttonText or page.title)
end
