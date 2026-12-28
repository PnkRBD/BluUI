local BUI = BluUI
local Layout = BUI.BUILibClient.Layout
local Kit = BUI.OptionsKit

local PAGE_WIDTH = 960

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

-- these open from the skins list, not from the sidebar
local function RegisterSkinPage(id, title)
	BUI.PageEngine.RegisterPage(id, {
		title = title,
		buttonText = title,
		hidden = true,
		navParent = 'settings',
		OnBuild = function(pageFrame)
			local skin = BUI.Skinning.GetSkinRegistry()[id]
			local page = Layout.Page(pageFrame, PAGE_WIDTH)
			Layout.TablePage(page:GetTab(1), { window = Kit.Window() }, {
				title = title,
				placeholder = 'Search ' .. title:lower() .. ' settings...',
				disabled = function() return not BUI.Skinning.IsSkinEnabled(id) end,
				back = { label = 'skins', onClick = function() BUI.PageEngine.NavigateToTab('settings', 'skinning') end },
				tools = PageTools(id, skin),
				preview = skin.preview,
				tabs = { { label = title, build = function(ui, _, parent, width) return skin.buildBoards(ui, parent, width) end } },
			})
			pageFrame._page = page
			page:AutoRefresh()
		end,
	})
end

RegisterSkinPage('chat', 'Chat')
RegisterSkinPage('objectivetracker', 'Objective Tracker')
