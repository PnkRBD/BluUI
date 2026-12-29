local BUI = BluUI
local BUILib = BUI.BUILibClient
local Widget = BUILib.Widget

local WINDOW = { width = 1100, height = 780, page = 960 }

local OptionsWindow = {}
BUI.OptionsWindow = OptionsWindow

local windows = {}

-- darkens the game behind the window and eats the clicks
local function DimScreen(frame)
	local overlay = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
	overlay:SetAllPoints(UIParent)
	overlay:SetFrameStrata('FULLSCREEN_DIALOG')
	overlay:SetFrameLevel(frame:GetFrameLevel() - 1)
	overlay:EnableMouse(true)
	overlay:SetBackdrop(Widget.BACKDROP_BORDERLESS)
	overlay:SetBackdropColor(0, 0, 0, 0.6)
	frame:HookScript('OnShow', function() overlay:Show() end)
	frame:HookScript('OnHide', function() overlay:Hide() end)
end

function OptionsWindow.New(id, spec)
	local shell = BUILib.Layout.Shell({
		brand = false,
		width = WINDOW.width, height = WINDOW.height,
		minWidth = WINDOW.width, minHeight = WINDOW.height,
		pageWidth = WINDOW.page,
		strata = 'FULLSCREEN_DIALOG', frameLevel = 200,
		globalName = spec.globalName,
		resizable = false,
		theme = BUI.GetDB().windowTheme,
		resolveFont = BUI.FetchFont,
		onWindowCreated = function(window)
			window.frame:SetScale(BUI.db.global.windowScale / 100)
			Widget.RefreshHairlines()
			-- first, so the screen never stays dark
			DimScreen(window.frame)
			window.frame:HookScript('OnHide', spec.onClosed)
		end,
	})
	shell:AddPage(id, { build = spec.build })
	windows[id] = { shell = shell, onOpen = spec.onOpen }
end

function OptionsWindow.Open(id)
	local window = windows[id]
	if not window.shell:IsShown() then window.onOpen(window.shell) end
	window.shell:Open(id)
end
