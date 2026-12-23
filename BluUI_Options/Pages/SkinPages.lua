local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout

local PAGE_WIDTH = 960
local RAIL_WIDTH = 176

local Window = BUI.OptionsKit.Window

local function BackToSkins()
	BUI.PageEngine.NavigateToTab('settings', 'skinning')
end

-- an icon puts it in the sidebar, the rest open from the skins list
local function RegisterSkinPage(id, title, icon)
	local inSidebar = icon ~= nil
	local back = { label = 'skins', onClick = BackToSkins }
	if inSidebar then back = nil end
	BUI.PageEngine.RegisterPage(id, {
		title = title,
		buttonText = title,
		icon = icon,
		hidden = not inSidebar,
		navParent = not inSidebar and 'settings' or nil,
		OnBuild = function(pageFrame)
			local Skin = BUI.Skinning
			local info = Skin.GetSkinRegistry()[id]
			local page = Layout.Page(pageFrame, PAGE_WIDTH)
			local tools = {}
			if info.reset then
				tools[#tools + 1] = { text = 'Reset', onClick = function()
					info.reset()
					BUILib.Defer(BUI.PageEngine.RefreshCurrentPage)
				end }
			end
			tools[#tools + 1] = { icon = 'enable', get = function() return Skin.IsSkinEnabled(id) end, set = function(value)
				Skin.SetSkinEnabled(id, value)
				if not value then BUI.SkinningPage.ConfirmReload(info) end
			end }
			local spec = {
				title = title,
				placeholder = 'Search ' .. title:lower() .. ' settings...',
				disabled = function() return not Skin.IsSkinEnabled(id) end,
				back = back,
				tools = tools,
				plain = inSidebar,
			}
			if info.rail then
				spec.rail = { groups = info.rail.groups, width = inSidebar and RAIL_WIDTH or nil, tall = inSidebar }
				spec.build = function(ui, _, parent, width, item) return info.buildBoards(ui, parent, width, item) end
				Layout.RailPage(page:GetTab(1), { window = Window() }, spec)
			else
				spec.tabs = { { label = title, build = function(ui, _, parent, width) return info.buildBoards(ui, parent, width) end } }
				Layout.TablePage(page:GetTab(1), { window = Window() }, spec)
			end
			pageFrame._page = page
			page:AutoRefresh()
		end,
	})
end

RegisterSkinPage('chat', 'Chat')
RegisterSkinPage('objectivetracker', 'Objective Tracker')
RegisterSkinPage('tooltips', 'Tooltips', 'chat')
