local BUI = BluUI
local Kit = BUI.OptionsKit
local Option = Kit.Option

local function IsOn()
	return BUI.IsModuleEnabled('markers')
end

BUI.MarkersPage = {}

function BUI.MarkersPage.Sections(ui, _, parent, width)
	local db = BUI.GetDB().markers
	local Apply = BUI.Markers.Refresh
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		compact = true,
		title = 'Markers',
		description = 'Click a tile to mark your target, Shift-Click to place a world marker.',
	}))
	board:AddTools('Marker bar', 'Size, display and position', {
		BUI.PositionTool(db, { selfTag = 'BUI_MarkerBar', noCenter = true, matchWidth = true }),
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
		Kit.Eye('Unlock to drag it', function() return not db.locked end, function(value) BUI.Markers.SetLocked(not value) end),
		{ get = IsOn, set = function(value) BUI.SetModuleEnabled('markers', value) end },
	}, Apply)
	board:AddTools('Utility tiles', 'Clear, ready check and countdown', {
		disabled = function() return not IsOn() end,
		{ icon = 'clock', tooltip = 'Countdown seconds', title = 'Countdowns', options = {
			Option(db, 'Primary countdown', 'countdownTime', { min = 0, max = 60, step = 1 }),
			-- right-click on the timer tile
			Option(db, 'Secondary countdown', 'countdownTime2', { min = 0, max = 60, step = 1 }),
		} },
		Kit.Toggle(db, nil, 'showControls'),
	}, Apply)
	-- the bar can lock itself, the eye has to notice
	BUI.OnModuleChange('markerLock', Kit.Repaint)
	return { board }
end
