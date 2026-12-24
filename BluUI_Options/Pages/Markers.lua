local BUI = BluUI
local Layout = BUI.BUILibClient.Layout
local Kit = BUI.OptionsKit
local Option = Kit.Option

local function Settings()
	return BUI.GetDB().markers
end

local function IsOn()
	return BUI.IsModuleEnabled('markers')
end

local function MarkerBoard(ui, _, parent, width)
	local db = Settings()
	local Apply = BUI.Markers.Refresh
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		title = 'Marker bar',
		description = 'Click a tile to mark your target, Shift-Click to place a world marker.',
	}))
	board:AddTools('Bar', 'Size, display and position', {
		{ icon = 'resize', title = 'Size', options = {
			Option(db, 'Icon size', 'iconSize', { min = 16, max = 40, step = 1 }),
			Option(db, 'Spacing', 'spacing', { min = 0, max = 12, step = 1 }),
		} },
		{ title = 'Display', options = {
			Option(db, 'Only in a group', 'onlyInGroup'),
			Option(db, 'Tooltips', 'tooltips'),
			Option(db, 'Fade until moused over', 'fadeEnabled', { separator = true }),
			Option(db, 'Bar opacity', 'alpha', { min = 10, max = 100, step = 1 }),
			Option(db, 'Faded opacity', 'fadeAlpha', { min = 0, max = 100, step = 1 }),
			Option(db, 'Fade time', 'fadeDuration', { min = 0, max = 1, step = 0.05 }),
		} },
		BUI.PositionTool(db, { selfTag = 'BUI_MarkerBar', noCenter = true, matchWidth = true }),
	}, Apply)
	board:AddTools('Utility tiles', 'Clear, ready check and countdown', {
		{ icon = 'clock', tooltip = 'Countdown seconds', title = 'Countdowns', options = {
			Option(db, 'Primary countdown', 'countdownTime', { min = 0, max = 60, step = 1 }),
			-- right-click on the timer tile
			Option(db, 'Secondary countdown', 'countdownTime2', { min = 0, max = 60, step = 1 }),
		} },
		Kit.Toggle(db, nil, 'showControls'),
	}, Apply)
	return { board }
end

BUI.PageEngine.RegisterPage('markers', {
	title = 'Markers',
	buttonText = 'Markers',
	icon = 'markers',
	OnBuild = function(pageFrame)
		local page = Layout.Page(pageFrame, 960)
		Layout.TablePage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'Markers',
			placeholder = 'Search marker settings...',
			disabled = function() return not IsOn() end,
			tools = {
				{
					icon = 'enable', tooltip = 'Turn the marker bar on or off', get = IsOn,
					set = function(value) BUI.SetModuleEnabled('markers', value) end,
				},
				{
					icon = 'eye', tooltip = 'Unlock to drag it',
					get = function() return not Settings().locked end,
					set = function(value) BUI.Markers.SetLocked(not value) end,
				},
			},
			tabs = { { label = 'Markers', build = MarkerBoard } },
		})
		BUI.OnModuleChange('markerLock', Kit.Repaint)
		pageFrame._page = page
		page:AutoRefresh()
	end,
})
