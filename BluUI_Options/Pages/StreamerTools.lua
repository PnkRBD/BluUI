local BUI = BluUI
local ERASE_SIZE = BUI.BUILibClient.Layout.ERASE_SIZE
local Kit = BUI.OptionsKit
local Option, Toggle = Kit.Option, Kit.Toggle

local NAME_WIDTH = 300

local GROWTH = {
	{ value = 'LEFT', text = 'Grow left' },
	{ value = 'RIGHT', text = 'Grow right' },
}

local function Settings()
	return BUI.GetDB().gcdHistory
end

local function HistoryBoard(ui, parent, width)
	local GCDHistory = BUI.GCDHistory
	local Refresh = GCDHistory.UpdateAppearance
	local db = Settings()
	BUI.OnModuleChange('gcdHistory', Kit.Repaint)
	local board = ui.Board(parent, width, {
		title = 'GCD History',
		description = 'A rolling strip of the spells you cast, newest first.',
	})
	board:AddTools('Strip', 'Turn it on, or unlock it to drag it around, right-click it to lock it again', {
		{
			icon = 'eye', tooltip = 'Unlock to drag it',
			get = function() return not db.locked end,
			set = function(value) GCDHistory.SetLocked(not value) end,
		},
		Toggle(db, nil, 'enabled', { onChange = function() GCDHistory.Toggle(db.enabled) end }),
	})
	board:AddTools('Icons', 'Size, count, spacing and border of the strip', {
		Kit.Color(db, nil, 'borderColor', { tooltip = 'Border color' }),
		Option(db, nil, 'growDirection', { entries = GROWTH, width = 140 }),
		{ title = 'Icons', options = {
			Option(db, 'Icon size', 'iconSize', { min = 20, max = 80, step = 1 }),
			Option(db, 'Max icons', 'maxIcons', { min = 1, max = 20, step = 1 }),
			Option(db, 'Spacing', 'spacing', { min = -10, max = 20, step = 1 }),
			Option(db, 'Icon zoom', 'zoom', { min = 0, max = 0.2, step = 0.01 }),
			Option(db, 'Border size', 'borderSize', { min = 0, max = 4, step = 1 }),
		} },
		BUI.PositionTool(db, { noCenter = true }),
	}, Refresh)
	board:AddTools('Active cast', 'Enlarged icon for the spell you are casting or channeling', {
		{ title = 'Active cast', options = {
			Option(db, 'Scale', 'activeCastScale', { min = 1, max = 2, step = 0.1 }),
		} },
		Option(db, nil, 'showActiveCast'),
	}, Refresh)
	board:AddTools('Auto-expire', 'Fade icons out after they have been on screen for a while', {
		{ title = 'Auto-expire', options = {
			Option(db, 'Lifetime in seconds', 'fadeTime', { min = 1, max = 15, step = 0.5 }),
		} },
		Option(db, nil, 'fadeOldIcons'),
	}, Refresh)
	local autoAttacks = Toggle(db, nil, 'hideAutoAttacks')
	board:AddSwitch('Hide auto attacks', autoAttacks.get, autoAttacks.set, 'Skip melee and ranged auto attacks')
	-- not saved, it's gone after a reload
	board:AddSwitch('Debug to chat', function() return GCDHistory.debug == true end, GCDHistory.SetDebug, 'Print every recorded cast to the chat frame')
	return board
end

local function Blacklist(spellID, isListed)
	Settings().blacklist[spellID] = isListed
	Kit.RebuildPage()
end

local function BlacklistedSpells()
	local spells = {}
	for spellID in pairs(Settings().blacklist) do
		local icon, name = BUI.Lookup.GetSpellInfo(spellID)
		table.insert(spells, { id = spellID, icon = icon, name = name or 'Spell ' .. spellID })
	end
	table.sort(spells, function(first, second) return first.name < second.name end)
	return spells
end

local function AddSpell(ui, section, spell)
	local row = section:AddRow(spell.name)
	local icon = row:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(24, 24)
	icon:SetPoint('LEFT', ui.AVATAR_X, 0)
	icon:SetTexture(spell.icon)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	ui.RowTitle(row, spell.name, 'Spell ' .. spell.id, ui.NAME_X, NAME_WIDTH)

	local remove = ui.IconButton(row, 'x', 'Remove ' .. spell.name, function() Blacklist(spell.id, nil) end, 'danger', ERASE_SIZE)
	remove:SetPoint('RIGHT', -18, 0)
end

local function BlacklistSection(ui, parent, width)
	local section = ui.Section(parent, width, {
		title = 'Blacklist',
		description = 'Spells that never show on the strip. Type a name or paste an ID or link, then press Enter.',
		columns = { { 'Spell', ui.AVATAR_X } },
	})
	local row = section:AddRow('add a spell')
	ui.RowTitle(row, 'Add a spell', 'Name, ID or spell link', ui.AVATAR_X, NAME_WIDTH)
	local box
	box = ui.Input(row, 260, {
		placeholder = 'Search...',
		get = function() return '' end,
		set = function(text)
			BUI.AuraLists.Search(box, text, function(spellID) Blacklist(spellID, true) end)
		end,
	})
	box:SetPoint('RIGHT', -ui.ROW_INSET, 0)

	local spells = BlacklistedSpells()
	for _, spell in ipairs(spells) do AddSpell(ui, section, spell) end
	if #spells == 0 then
		local empty = section:AddRow('nothing blacklisted')
		ui.RowTitle(empty, 'Nothing blacklisted', 'Every cast shows on the strip', ui.AVATAR_X, NAME_WIDTH)
	end
	return section
end

BUI.StreamerToolsPage = {}

function BUI.StreamerToolsPage.GCDHistory(ui, _, parent, width)
	return { HistoryBoard(ui, parent, width), BlacklistSection(ui, parent, width) }
end
