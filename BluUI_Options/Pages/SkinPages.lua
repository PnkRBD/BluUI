local BUI = BluUI
local Layout = BUI.BUILibClient.Layout
local Kit = BUI.OptionsKit

local PAGE_WIDTH = 960
local RAIL_WIDTH = 176

local function PageTools(id, skin)
	local Skin = BUI.Skinning
	local tools = {
		{
			icon = 'enable',
			get = function() return Skin.IsSkinEnabled(id) end,
			set = function(value)
				Skin.SetSkinEnabled(id, value)
				if not value then BUI.SkinningPage.ConfirmReload(skin) end
			end,
		},
	}
	if skin.reset then
		table.insert(tools, 1, { text = 'Reset', onClick = function()
			skin.reset()
			Kit.RebuildPage()
		end })
	end
	return tools
end

-- without these it forgets which tab was open when the page gets rebuilt
local function RailIDs(groups)
	local ids = {}
	for _, group in ipairs(groups) do
		for _, item in ipairs(group.items) do table.insert(ids, item.id) end
	end
	return ids
end

-- an icon puts it in the sidebar, the rest open from the skins list
local function RegisterSkinPage(id, title, icon)
	local isInSidebar = icon ~= nil
	local back
	if not isInSidebar then
		back = { label = 'skins', onClick = function() BUI.PageEngine.NavigateToTab('settings', 'skinning') end }
	end

	BUI.PageEngine.RegisterPage(id, {
		title = title,
		buttonText = title,
		icon = icon,
		hidden = not isInSidebar,
		navParent = not isInSidebar and 'settings' or nil,
		OnBuild = function(pageFrame)
			local skin = BUI.Skinning.GetSkinRegistry()[id]
			local page = Layout.Page(pageFrame, PAGE_WIDTH)
			local spec = {
				title = title,
				placeholder = 'Search ' .. title:lower() .. ' settings...',
				disabled = function() return not BUI.Skinning.IsSkinEnabled(id) end,
				back = back,
				tools = PageTools(id, skin),
				plain = isInSidebar,
			}

			if skin.rail then
				spec.rail = { groups = skin.rail.groups, width = isInSidebar and RAIL_WIDTH or nil, tall = isInSidebar }
				spec.build = function(ui, _, parent, width, item) return skin.buildBoards(ui, parent, width, item) end
				spec.tabs = RailIDs(skin.rail.groups)
				pageFrame._page = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, spec).adapter
			else
				spec.tabs = { { label = title, build = function(ui, _, parent, width) return skin.buildBoards(ui, parent, width) end } }
				Layout.TablePage(page:GetTab(1), { window = Kit.Window() }, spec)
				pageFrame._page = page
			end
			page:AutoRefresh()
		end,
	})
end

RegisterSkinPage('chat', 'Chat')
RegisterSkinPage('objectivetracker', 'Objective Tracker')
RegisterSkinPage('tooltips', 'Tooltips', 'chat')
