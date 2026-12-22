local _, BUI = ...
local Navigation = {}
BUI.Nav = Navigation

local SECTIONS = {
	{header = 'General',  ids = {'dashboard', 'cursor', 'minimap', 'datatext', 'tooltips', 'markers', 'auras'}},
	{header = 'Combat',   ids = {'actionbars', 'power', 'cdm', 'castbars', 'unitframes'}},
	{header = 'Quality of life', ids = {'qol'}},
	{header = 'System',   ids = {'settings', 'exportimport'}},
}

function Navigation.Apply()
	local engine = BUI.PageEngine
	engine.buttons = engine.window:SetNavStyle({
		pageOrder = engine.pageOrder,
		pages     = engine.pages,
		showPage  = engine.ShowPage,
		sections  = SECTIONS,
	})
end

function Navigation.CurrentTitle()
	local engine = BUI.PageEngine
	local page = engine.pages[engine.GetCurrentPage()]
	return BUI.BUILibClient.Widget.StripColorCodes(page.buttonText or page.title)
end
