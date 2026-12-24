local BUI = BluUI
local Layout = BUI.BUILibClient.Layout
local SecondaryStats = BUI.Auras.SecondaryStats
local Kit = BUI.OptionsKit
local Option = Kit.Option

local MENU_WIDTH = 150

local STATS = {
	primary = { name = 'Primary stat', sub = 'Strength, Agility or Intellect, whichever your spec uses' },
	stamina = { name = 'Stamina', sub = 'Your total stamina' },
	crit = { name = 'Critical Strike', sub = 'Crit rating and chance' },
	haste = { name = 'Haste', sub = 'Haste rating and percent' },
	mastery = { name = 'Mastery', sub = 'Mastery rating and percent' },
	vers = { name = 'Versatility', sub = 'Versatility rating and damage bonus' },
	leech = { name = 'Leech', sub = 'Leech rating and percent' },
	avoidance = { name = 'Avoidance', sub = 'Avoidance rating and percent' },
	speed = { name = 'Speed', sub = 'Speed rating and percent' },
}

local ALIGNMENTS = {
	{ value = 'LEFT', text = 'Left' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'RIGHT', text = 'Right' },
}

local DISPLAYS = {
	{ value = 'both', text = 'Rating and percent' },
	{ value = 'percent', text = 'Percent' },
	{ value = 'rating', text = 'Rating' },
}

local function Settings()
	return BUI.GetDB().secondaryStats
end

local function StatColor(stat, name)
	return {
		kind = 'swatch', label = name, tooltip = name .. ' color',
		get = function() return unpack(stat.color, 1, 3) end,
		set = function(red, green, blue) stat.color = { red, green, blue } end,
	}
end

local function StatsBoard(ui, parent, width, page)
	local db = Settings()
	local order = SecondaryStats.Order()
	local board = ui.Board(parent, width, {
		title = 'Stats',
		description = 'Top to bottom here is top to bottom on screen. Drag a row to reorder it, the swatch sets its color and the switch shows or hides it.',
	})

	local function Move(index, delta, count)
		Layout.ShiftBlock(order, index, delta, count)
		page:Resize()
	end

	-- only saved once you let go
	local function Drop()
		db.order = order
		SecondaryStats.Refresh()
	end

	board:DragList(Move, Drop)
	for _, id in ipairs(order) do
		local stat, text = db.stats[id], STATS[id]
		board:AddDragTools(text.name, text.sub, nil, { StatColor(stat, text.name), Kit.Toggle(stat, nil, 'shown') }, SecondaryStats.Refresh)
	end
	return board
end

local function TextBoard(ui, parent, width)
	local db = Settings()
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		title = 'Text',
		description = 'How the readout looks, what each stat shows and where it sits.',
	}))
	board:AddTools('Text', 'Font, size, alignment and position', {
		{ icon = 'text', title = 'Text', options = {
			Option(db, 'Font', 'font', { entries = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION), width = MENU_WIDTH }),
			Option(db, 'Font size', 'fontSize', { min = 8, max = 40, step = 1 }),
			Option(db, 'Align', 'align', { entries = ALIGNMENTS }),
		} },
		BUI.PositionTool(db, { selfTag = 'BUI_SecondaryStats' }),
	}, SecondaryStats.Refresh)
	board:AddTools('Readout', 'Rating, percent or both for each stat, and when it shows', {
		Option(db, 'Show', 'display', { entries = DISPLAYS, width = MENU_WIDTH }),
		{ title = 'Readout', options = {
			Option(db, 'Combat only', 'combatOnly'),
		} },
	}, SecondaryStats.Refresh)
	return board
end

local function Sections(ui, _, parent, width, page)
	return { StatsBoard(ui, parent, width, page), TextBoard(ui, parent, width) }
end

BUI.PageEngine.RegisterPage('secondaryStats', {
	title = 'Secondary Stats',
	buttonText = 'Secondary Stats',
	hidden = true,
	navParent = 'auras',
	OnBuild = function(pageFrame)
		local page = Layout.Page(pageFrame, 960)
		Layout.TablePage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'Secondary Stats',
			placeholder = 'Search stats...',
			disabled = function() return Settings().enabled ~= true end,
			back = { label = 'Weaker Auras', onClick = function() BUI.PageEngine.NavigateToID('auras') end },
			tools = {
				{
					icon = 'enable', tooltip = 'Turn the readout on or off',
					get = function() return Settings().enabled == true end,
					set = function(value)
						Settings().enabled = value
						SecondaryStats.Refresh()
					end,
				},
				{
					icon = 'eye', tooltip = 'Unlock to drag it',
					get = function() return not Settings().locked end,
					set = function(value) SecondaryStats.SetLocked(not value) end,
				},
			},
			tabs = { { label = 'Secondary Stats', build = Sections } },
		})
		BUI.OnModuleChange('secondaryStats', Kit.Repaint)
		pageFrame._page = page
		page:AutoRefresh()
	end,
})
