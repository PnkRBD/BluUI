local BUI = BluUI
local BUILib = BluUI.BUILibClient
local Layout = BUILib.Layout

local WINDOW_WIDTH, WINDOW_HEIGHT = 1100, 780
local PAGE_WIDTH = 960
local MODAL_DIM = 0.6

BUI.OptionsWindow = {}
local OptionsWindow = BUI.OptionsWindow
local windows = {}

function OptionsWindow.New(id, config)
	local shell = Layout.Shell({
		brand = config.brand,
		width = WINDOW_WIDTH, height = WINDOW_HEIGHT,
		minWidth = WINDOW_WIDTH, minHeight = WINDOW_HEIGHT,
		pageWidth = PAGE_WIDTH,
		strata = 'FULLSCREEN_DIALOG', frameLevel = 200,
		globalName = config.globalName,
		resizable = false,
		theme = BUI.GetDB().windowTheme,
		resolveFont = BUI.FetchFont,
		onWindowCreated = function(window)
			window.frame:SetScale(BUI.db.global.windowScale / 100)
			BUILib.Widget.RefreshHairlines()
			if config.onClosed then
				window.frame:HookScript('OnHide', config.onClosed)
			end
			if config.modal then
				local overlay = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
				overlay:SetAllPoints(UIParent)
				overlay:SetFrameStrata('FULLSCREEN_DIALOG')
				overlay:SetFrameLevel(window.frame:GetFrameLevel() - 1)
				overlay:EnableMouse(true)
				overlay:SetBackdrop(BUILib.Widget.BACKDROP_BORDERLESS)
				overlay:SetBackdropColor(0, 0, 0, MODAL_DIM)
				window.frame:HookScript('OnShow', function() overlay:Show() end)
				window.frame:HookScript('OnHide', function() overlay:Hide() end)
				overlay:SetShown(window.frame:IsShown())
			end
		end,
	})
	shell:AddPage(id, { build = config.build })
	windows[id] = { shell = shell, onOpen = config.onOpen }
	return shell
end

function OptionsWindow.Open(id)
	local entry = windows[id]
	if not entry.shell:IsShown() and entry.onOpen then entry.onOpen(entry.shell) end
	entry.shell:Open(id)
end
