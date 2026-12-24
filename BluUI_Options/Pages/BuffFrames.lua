local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout, Widget = BUILib.Controls, BUILib.Layout, BUILib.Widget
local AuraBlacklist = BUI.AuraBlacklist
local Kit = BUI.OptionsKit
local Option = Kit.Option

local MODULE_KEY = 'buffFrames'
local WIDE_MENU = 200
local GAP = 8
local FILTER = { choice = 180, rule = 110, plus = 22, gap = 12 }
local FOUND = { width = 360, row = 30, icon = 20, shown = 8 }
local BLOCKED_ALPHA = 0.35

-- the beach from a loading screen, and the same map as on the Map page
local SCENE = { height = 170, inset = 12, map = 146, icon = 32, gap = 4, most = 10, art = { file = 1864572 }, picture = 207727 }
local PINNED_EDGE = { 1, 1, 1 }
local LONGEST_ID = 9

local TEXT_OFFSET = { min = -40, max = 40, step = 1 }
local GROWTH_SIDEWAYS = {
	{ value = 'LEFT', text = 'Left' },
	{ value = 'RIGHT', text = 'Right' },
}
local GROWTH_ROWS = {
	{ value = 'DOWN', text = 'Down' },
	{ value = 'UP', text = 'Up' },
}
local TIMER_PLACES = {
	{ value = 'below', text = 'Text' },
	{ value = 'icon', text = 'Cooldown numbers' },
	{ value = 'none', text = 'Hidden' },
}
local OUTLINES = {
	{ value = '', text = 'None' },
	{ value = 'OUTLINE', text = 'Outline' },
	{ value = 'THICKOUTLINE', text = 'Thick outline' },
}
local FRAMES = {
	{ key = 'buffs', title = 'Buffs', frameName = 'BUI_BuffFrame', sub = 'Your buffs and weapon enchants', cancel = true },
	{ key = 'debuffs', title = 'Debuffs', frameName = 'BUI_DebuffFrame', sub = 'Edged in their dispel type color' },
}

local RULES = { { value = false, text = 'Pin' }, { value = true, text = 'Hide' } }
local BUFF_LENGTHS = {
	{ value = 0, text = 'Off' },
	{ value = 60, text = 'Over 1 minute' },
	{ value = 600, text = 'Over 10 minutes' },
	{ value = 1800, text = 'Over 30 minutes' },
	{ value = 3600, text = 'Over 1 hour' },
	{ value = 7200, text = 'Over 2 hours' },
}
local DEBUFF_TYPES = {
	{ id = 'bossAura', label = 'Boss and role debuffs' },
	{ id = 'crowdControl', label = 'Crowd control' },
	{ id = 'dispellable', label = 'Dispellable by me' },
	{ id = 'anyDispellable', label = 'Dispellable by anyone' },
	{ id = 'npcHarmful', label = 'From monsters' },
	{ id = 'priorityDebuff', label = 'Priority debuffs' },
}

-- every class leaves its own debuff after a lust, in here they're all one
local LUST = {
	ids = GetKeysArray(BUI.GroupFrames.AuraRegistry.satedIDs),
	name = 'Lust debuffs',
	tip = 'Sated, Exhaustion, Temporal Displacement, Insanity and Fatigued',
	words = 'lust debuffs bloodlust heroism',
}
table.sort(LUST.ids)

local function Settings()
	return BUI.GetDB().buffFrames
end

local function IsOn()
	return BUI.IsModuleEnabled(MODULE_KEY)
end

local function Apply()
	BUI.BuffFrames.Refresh()
end

local function SizeOptions(db)
	return {
		Option(db, 'Icon size', 'size', { min = 16, max = 64, step = 1 }),
		Option(db, 'Per row', 'perRow', { min = 1, max = 40, step = 1 }),
		Option(db, 'Rows', 'rows', { min = 1, max = 8, step = 1 }),
		Option(db, 'Spacing', 'spacing', { min = 0, max = 20, step = 1, separator = true }),
		Option(db, 'Row spacing', 'rowSpacing', { min = 0, max = 40, step = 1 }),
		Option(db, 'Grow sideways', 'growX', { entries = GROWTH_SIDEWAYS, separator = true }),
		Option(db, 'Grow rows', 'growY', { entries = GROWTH_ROWS }),
	}
end

local function TextOptions(db, fonts)
	return {
		Option(db, 'Font', 'font', { entries = fonts, width = WIDE_MENU }),
		Option(db, 'Outline', 'fontOutline', { entries = OUTLINES, width = WIDE_MENU }),
		Option(db, 'Timer', 'timer', { entries = TIMER_PLACES, width = WIDE_MENU, separator = true }),
		Option(db, 'Timer size', 'durationSize', { min = 6, max = 24, step = 1 }),
		Option(db, 'Compact timer, 11s', 'compactTimer'),
		Option(db, 'Decimals', 'showCooldownDecimals'),
		Option(db, 'Decimals under seconds', 'cooldownDecimalThreshold', { min = 1, max = 30, step = 1 }),
		Option(db, 'Timer anchor', 'durationAnchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS, width = WIDE_MENU }),
		Option(db, 'Timer X offset', 'durationOffsetX', TEXT_OFFSET),
		Option(db, 'Timer Y offset', 'durationOffsetY', TEXT_OFFSET),
		Option(db, 'Stack size', 'countSize', { min = 6, max = 24, step = 1, separator = true }),
		Option(db, 'Stack anchor', 'countAnchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS, width = WIDE_MENU }),
		Option(db, 'Stack X offset', 'countOffsetX', TEXT_OFFSET),
		Option(db, 'Stack Y offset', 'countOffsetY', TEXT_OFFSET),
	}
end

local function BehaviorOptions(db, canCancel)
	local options = {
		Option(db, 'Sort by', 'sortMethod', { entries = BUI.BuffFrames.SORT_METHODS, width = WIDE_MENU }),
		Option(db, 'Reverse the order', 'sortReverse'),
		Option(db, 'Cooldown swipe', 'swipe', { separator = true }),
		Option(db, 'Reverse the swipe', 'swipeReverse'),
		Option(db, 'Bright edge', 'swipeEdge'),
		Option(db, 'Tooltips on mouseover', 'tooltips', { separator = true }),
		Option(db, 'Tooltips in combat', 'tooltipsInCombat'),
	}
	if canCancel then table.insert(options, Option(db, 'Right-click a buff to cancel it', 'rightClickCancel', { separator = true })) end
	return options
end

local function AddFrameRow(board, frame, fonts)
	local db = Settings()[frame.key]
	local title = frame.title
	return board:AddTools(title, frame.sub, {
		BUI.PositionTool(db, { selfTag = frame.frameName }),
		{ icon = 'resize', title = title, options = SizeOptions(db) },
		{ icon = 'text', title = title, options = TextOptions(db, fonts) },
		{ title = title, options = BehaviorOptions(db, frame.cancel) },
		{
			icon = 'eye', tooltip = 'Unlock to drag it', noReset = true,
			get = function() return db.locked == false end,
			set = function(value)
				db.locked = not value
				Apply()
			end,
		},
		Option(db, nil, 'enabled'),
	}, Apply)
end

local function FramesBoard(ui, parent, width)
	local fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	local board = BUI.FullResetBoard(ui, ui.Board(parent, width, { compact = true, title = 'Frames' }))
	board:AddTools('Buffs and debuffs', 'Turn the buff and debuff frames on or off', {
		{ get = IsOn, set = function(value) BUI.SetModuleEnabled(MODULE_KEY, value) end, noReset = true },
	})
	for _, frame in ipairs(FRAMES) do
		local row = AddFrameRow(board, frame, fonts)
		Layout.DisableWhen(Kit.Window(), function() return not IsOn() end, row, { row }):SetAllPoints(row)
	end
	return board
end

local function NothingPicked(list)
	local settings = Settings()
	return next(settings.pinned[list]) == nil and not (list == 'debuff' and next(settings.debuffTypes))
end

-- a leftover 'only' from before would hide everything else on the first pick
local function ForgetOnly(list)
	if NothingPicked(list) then Settings().pinnedOnly[list] = false end
end

-- rule is 'pin', 'hide' or nothing
local function SetRule(list, ids, rule)
	local settings = Settings()
	if rule == 'pin' then ForgetOnly(list) end
	for _, spellID in ipairs(ids) do
		settings.pinned[list][spellID] = rule == 'pin' or nil
		settings.blacklist[list][spellID] = rule == 'hide' or nil
	end
	Apply()
end

local function RuleOf(list, spellID)
	local settings = Settings()
	if settings.blacklist[list][spellID] then return 'hide' end
	return settings.pinned[list][spellID] and 'pin' or nil
end

local function IsLust(spellID)
	return BUI.GroupFrames.AuraRegistry.satedIDs[spellID] ~= nil
end

local function FindSpells(kind, query)
	local ids, seen = {}, {}
	local function Take(spellID)
		if seen[spellID] or not C_Spell.GetSpellName(spellID) then return end
		-- found one, found them all
		for _, id in ipairs(IsLust(spellID) and LUST.ids or { spellID }) do
			seen[id] = true
			table.insert(ids, id)
		end
	end
	if tonumber(query) and #query > LONGEST_ID then return ids end

	local harmful = kind.polarity == 'HARMFUL'
	if harmful then
		if LUST.words:find(query, 1, true) then Take(LUST.ids[1]) end
		for _, spellID in ipairs(AuraBlacklist.KnownDebuffs()) do
			local name = C_Spell.GetSpellName(spellID)
			if name and name:lower():find(query, 1, true) then Take(spellID) end
		end
	end
	for _, hit in ipairs(BUI.Lookup.SearchSpells(query)) do
		if not harmful or not BUI.AuraLists.WrongKind(hit.id, 'HARMFUL') then Take(hit.id) end
	end
	local exact = BUI.Lookup.ParseSpellInput(query)
	if exact then Take(exact) end
	return ids
end

-- lust goes on top, that's what everybody comes here for
local function Groups(ids)
	local others = {}
	for _, spellID in ipairs(ids) do
		if not IsLust(spellID) then table.insert(others, spellID) end
	end
	local groups = BUI.AuraLists.GroupByName(others)
	if #others < #ids then
		table.insert(groups, 1, { name = LUST.name, tip = LUST.tip, ids = LUST.ids, icon = C_Spell.GetSpellTexture(LUST.ids[1]) })
	end
	return groups
end

-- the ones blizzard won't let us touch go last
local function FoundGroups(kind, query)
	-- there's a list of debuffs to start from, buffs you have to type
	if query == '' and kind.polarity == 'HELPFUL' then return {} end

	local open, blocked = {}, {}
	for _, spellID in ipairs(FindSpells(kind, query)) do
		table.insert(AuraBlacklist.HidesOnFriendly(spellID, kind.polarity) and open or blocked, spellID)
	end
	local groups = Groups(open)
	if query == '' then
		table.insert(groups, 1, { heading = 'Bloodlust and Heroism' })
		table.insert(groups, 3, { heading = 'Others' })
		return groups
	end

	for _, group in ipairs(BUI.AuraLists.GroupByName(blocked)) do
		group.blocked = true
		table.insert(groups, group)
	end
	return groups
end

local function GroupNote(list, group)
	if group.heading then return '' end
	if group.blocked then return 'Blizzard blocks this one' end
	local rule
	for _, spellID in ipairs(group.ids) do
		rule = RuleOf(list, spellID)
		if not rule then return '' end
	end
	return rule == 'hide' and 'Hidden' or 'Pinned'
end

local function FoundRow(ui, parent, index)
	local row = CreateFrame('Button', nil, parent)
	row:SetSize(parent:GetWidth(), FOUND.row)
	row:SetPoint('TOPLEFT', 0, -(index - 1) * FOUND.row)
	ui.Hover(row)

	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(FOUND.icon, FOUND.icon)
	row.icon:SetPoint('LEFT', 8, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.status = ui.Text(row, '', 11, 'muted')
	row.status:SetPoint('RIGHT', -30, 0)
	row.cross = ui.Glyph(row, 'x', 10, 'text')
	row.cross:SetPoint('RIGHT', -10, 0)
	row.name = ui.Text(row, '', 12, 'text')
	row.name:SetPoint('LEFT', row.icon, 'RIGHT', GAP, 0)
	row.name:SetPoint('RIGHT', row.status, 'LEFT', -GAP, 0)
	row.name:SetWordWrap(false)
	row.heading = ui.Text(row, '', 11, 'muted')
	row.heading:SetPoint('LEFT', 8, 0)

	row:HookScript('OnEnter', function()
		if row.listed then Widget.ShowTip(row, 'Take it off the list') end
	end)
	row:HookScript('OnLeave', Widget.HideTip)
	return row
end

local function ShowFound(row, group, note)
	local blocked = group.blocked == true
	row.ids = group.ids
	row.listed = not blocked and note ~= ''
	row.heading:SetText(group.heading or '')
	row.icon:SetShown(not group.heading)
	row.icon:SetTexture(group.icon)
	row.icon:SetDesaturated(blocked)
	row.name:SetText(group.name or '')
	row.status:SetText(note)
	row.cross:SetShown(row.listed)
	row:SetEnabled(not blocked and not group.heading)
	row:SetAlpha(blocked and BLOCKED_ALPHA or 1)
	row:Show()
end

local function SearchPopup(ui, kind, onChanged)
	local rows = {}
	local query = ''
	local scroll, empty
	local Fill

	local function Row(index)
		if rows[index] then return rows[index] end
		local row = FoundRow(ui, scroll.child, index)
		row:SetScript('OnClick', function()
			Widget.HideTip()
			SetRule(kind.list, row.ids, not row.listed and 'pin' or nil)
			onChanged()
			Fill()
		end)
		rows[index] = row
		return row
	end

	function Fill()
		local groups = FoundGroups(kind, query)
		for index, group in ipairs(groups) do ShowFound(Row(index), group, GroupNote(kind.list, group)) end
		for index = #groups + 1, #rows do rows[index]:Hide() end
		empty:SetText(query == '' and 'Type a name to find a buff.' or 'Nothing matches.')
		empty:SetShown(#groups == 0)
		scroll:SetChildHeight(math.max(1, #groups * FOUND.row))
	end

	local function Build(frame, x, y, width)
		local search = ui.Search(frame, 'Name, ID or spell link', function(text)
			query = strtrim(text)
			Fill()
		end)
		search:SetPoint('TOPLEFT', x, -y)
		search:SetWidth(width)

		y = y + search:GetHeight() + GAP
		scroll = Widget.Unwrap(Controls.ScrollFrame(frame, width, FOUND.row * FOUND.shown, width - 16))
		scroll:SetPoint('TOPLEFT', x, -y)
		empty = ui.Text(scroll.child, '', 12, 'muted')
		empty:SetPoint('TOPLEFT', 8, -8)
		frame:SetHeight(y + scroll:GetHeight() + x)
	end

	return { width = FOUND.width, fromLeft = true, build = Build, onShow = Fill }
end

local function PinsOnly(list)
	return Settings().pinnedOnly[list] and not NothingPicked(list)
end

local function ShowOption(kind)
	return {
		label = 'Show', kind = 'choice', width = FILTER.choice, choices = kind.choices, tip = kind.onlyTip,
		get = function() return PinsOnly(kind.list) end,
		set = function(value) Settings().pinnedOnly[kind.list] = value end,
		disabled = function() return NothingPicked(kind.list) end,
		disabledTip = kind.pickTip,
	}
end

local function BuffOptions(kind)
	return {
		ShowOption(kind),
		Option(Settings(), 'Hide long buffs', 'maxBuffDuration', {
			entries = BUFF_LENGTHS, width = FILTER.choice, tip = 'Buffs with no timer hide too. Pinned ones always show.',
		}),
	}
end

local function TypeOption(spec)
	local picked = Settings().debuffTypes
	return {
		label = spec.label, tip = BUI.AuraRules.Description(spec.id),
		get = function() return picked[spec.id] == true end,
		set = function(value)
			if value then ForgetOnly('debuff') end
			picked[spec.id] = value or nil
		end,
	}
end

local function DebuffOptions(kind, onChanged)
	local options = {
		ShowOption(kind),
		-- same thing as the lust row in the list
		{
			label = LUST.name, tip = LUST.tip, separator = true,
			get = function() return RuleOf('debuff', LUST.ids[1]) == 'pin' end,
			set = function(value)
				SetRule('debuff', LUST.ids, value and 'pin' or nil)
				onChanged()
			end,
		},
	}
	for _, spec in ipairs(DEBUFF_TYPES) do table.insert(options, TypeOption(spec)) end
	return options
end

local FILTERS = {
	{
		list = 'buff', polarity = 'HELPFUL', title = 'Buffs', add = 'Add a buff', Options = BuffOptions, edge = { 0, 0, 0 },
		-- seconds, 0 has no timer
		samples = {
			{ id = 21562, lasts = 3600 }, { id = 1459, lasts = 3600 }, { id = 6673, lasts = 3600 }, { id = 1126, lasts = 3600 },
			{ id = 465, lasts = 0 }, { id = 1044, lasts = 8 }, { id = 31884, lasts = 20 },
		},
		choices = { { value = false, text = 'Everything' }, { value = true, text = 'Pinned only' } },
		onlyTip = 'Pinned only leaves out every other buff and your weapon enchants',
		pickTip = 'Pin a buff first',
	},
	{
		list = 'debuff', polarity = 'HARMFUL', title = 'Debuffs', add = 'Add a debuff', Options = DebuffOptions, edge = { 0.64, 0.15, 0.15 },
		samples = {
			{ id = LUST.ids[1] },
			{ id = 118, types = { 'crowdControl', 'dispellable', 'anyDispellable' } },
			{ id = 702, types = { 'dispellable', 'anyDispellable' } },
			{ id = 240443, types = { 'bossAura', 'npcHarmful' } },
			{ id = 2818, types = { 'anyDispellable', 'npcHarmful' } },
			{ id = 25771, types = { 'priorityDebuff' } },
			{ id = 26013 },
		},
		choices = { { value = false, text = 'Everything' }, { value = true, text = 'Picked only' } },
		onlyTip = 'Picked only shows the types you turn on and the debuffs you pin',
		pickTip = 'Turn on a type or pin a debuff first',
	},
}

local function SpellTip(kind, group)
	if group.tip then return group.tip end
	local tip = 'Spell ' .. table.concat(group.ids, ', ')
	if group.blocked then return tip .. '\nBlizzard blocks this one on you, so it does nothing here.' end
	if kind.polarity == 'HELPFUL' and BUI.AuraLists.WrongKind(group.ids[1], 'HELPFUL') then
		return tip .. '\nThis is a debuff, so it never shows here.'
	end
	return tip
end

local function AddSpellRow(ui, board, kind, group, onRemoved)
	local row = board:AddTools(group.name, SpellTip(kind, group), {
		{
			kind = 'choice', slot = 'button', width = FILTER.rule, choices = RULES,
			get = function() return RuleOf(kind.list, group.ids[1]) == 'hide' end,
			set = function(hidden) SetRule(kind.list, group.ids, hidden and 'hide' or 'pin') end,
		},
		{ slot = 'erase', icon = 'x', size = Layout.ERASE_SIZE, hover = 'danger', tooltip = 'Take it off the list', onClick = function()
			SetRule(kind.list, group.ids, nil)
			onRemoved()
		end },
	}, nil, group.icon)
	if group.blocked then
		row.icon:SetDesaturated(true)
		row.icon:SetAlpha(BLOCKED_ALPHA)
	end
end

local function PickedGroups(kind)
	local settings = Settings()
	local picked = CopyTable(settings.pinned[kind.list])
	MergeTable(picked, settings.blacklist[kind.list])
	local groups = Groups(GetKeysArray(picked))
	for _, group in ipairs(groups) do
		for _, spellID in ipairs(group.ids) do
			if not AuraBlacklist.HidesOnFriendly(spellID, kind.polarity) then group.blocked = true end
		end
	end
	return groups
end

local function AddSpellRows(ui, board, kind, onRemoved)
	local groups = PickedGroups(kind)
	for _, group in ipairs(groups) do AddSpellRow(ui, board, kind, group, onRemoved) end
	if #groups == 0 then board:AddRow('Nothing pinned or hidden') end
end

-- a wide button looked bad up here, so it's just a plus by the name
local function AddButton(ui, board, tip, popup)
	local window = Kit.Window()
	local button = CreateFrame('Button', nil, board.frame)
	button:SetSize(FILTER.plus, FILTER.plus)
	button:SetPoint('LEFT', board.title, 'RIGHT', FILTER.gap, 0)
	board.line:SetPoint('LEFT', button, 'RIGHT', FILTER.gap, 0)
	local fill = ui.Fill(button, 'secondary')
	fill:SetAllPoints()
	local plus = ui.Glyph(button, 'plus', 10, 'text')
	plus:SetPoint('CENTER')

	button:SetScript('OnEnter', function()
		window:Paint(fill, 'text')
		window:Paint(plus, 'card')
		Widget.ShowTip(button, tip)
	end)
	button:SetScript('OnLeave', function()
		window:Paint(fill, 'secondary')
		window:Paint(plus, 'text')
		Widget.HideTip()
	end)
	button:SetScript('OnClick', function()
		Widget.HideTip()
		ui.Popover(button, popup)
	end)
end

-- everything but the list itself is in here
local function AddCog(ui, board, kind, onChanged)
	local cog = ui.Tool(board.frame, { title = kind.title, options = kind.Options(kind, onChanged) }, Apply)
	board:AddTitleLink(cog)
	cog:ClearAllPoints()
	cog:SetPoint('RIGHT', board.strip)
end

local function FilterBoard(ui, parent, width, kind, page)
	local board = ui.Board(parent, width, { compact = true, title = kind.title })

	-- just the list, rebuilding the page would close the add box
	local function Refill()
		for _, row in ipairs(board.rows) do
			row.frame:Hide()
			row.frame:SetParent(nil)
		end
		wipe(board.rows)
		AddSpellRows(ui, board, kind, Refill)
		page:Resize()
		Kit.Repaint()
	end

	AddButton(ui, board, kind.add, SearchPopup(ui, kind, Refill))
	AddCog(ui, board, kind, Refill)
	AddSpellRows(ui, board, kind, Refill)
	return board
end

local function IsPicked(sample)
	for _, id in ipairs(sample.types or {}) do
		if Settings().debuffTypes[id] then return true end
	end
	return false
end

local function IsShort(sample)
	local longest = Settings().maxBuffDuration
	return not sample.lasts or longest == 0 or (sample.lasts > 0 and sample.lasts <= longest)
end

local function AddSamples(shown, kind, wantsPicked)
	for _, sample in ipairs(kind.samples) do
		local icon = C_Spell.GetSpellTexture(sample.id)
		if icon and not RuleOf(kind.list, sample.id) and IsShort(sample) and IsPicked(sample) == wantsPicked then
			local name = IsLust(sample.id) and LUST.name or C_Spell.GetSpellName(sample.id)
			table.insert(shown, { name = name, icon = icon })
		end
	end
end

-- your pins first, then the types you turned on, then the rest, same as the real ones
local function ShownIcons(kind)
	local shown = {}
	for _, group in ipairs(PickedGroups(kind)) do
		if not group.blocked and RuleOf(kind.list, group.ids[1]) == 'pin' then
			table.insert(shown, { name = group.name, icon = group.icon, pinned = true })
		end
	end
	AddSamples(shown, kind, true)
	if not PinsOnly(kind.list) then AddSamples(shown, kind, false) end
	return shown
end

local function InsetByPixel(region, pixel)
	region:SetPoint('TOPLEFT', pixel, -pixel)
	region:SetPoint('BOTTOMRIGHT', -pixel, pixel)
end

local function SceneTile(card, size, right, y)
	local tile = CreateFrame('Frame', nil, card)
	tile:SetSize(size, size)
	tile:SetPoint('TOPRIGHT', -right, -y)
	tile.edge = tile:CreateTexture(nil, 'BACKGROUND')
	tile.edge:SetAllPoints()
	tile.icon = tile:CreateTexture(nil, 'ARTWORK')
	Widget.KeepHairline(tile.icon, InsetByPixel)
	return tile
end

local function SceneMap(card)
	local map = SceneTile(card, SCENE.map, SCENE.inset, SCENE.inset)
	map.edge:SetColorTexture(0, 0, 0)
	map.icon:SetTexture(SCENE.picture)
end

local function SceneIcon(card, position, y)
	local tile = SceneTile(card, SCENE.icon, SCENE.inset + SCENE.map + 8 + (position - 1) * (SCENE.icon + SCENE.gap), y)
	tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Layout.RowTip(tile, function() return tile.spell end)
	return tile
end

local function SceneLine(card, y)
	local tiles = {}
	for position = 1, SCENE.most do tiles[position] = SceneIcon(card, position, y) end
	return tiles
end

local function FillLine(tiles, kind)
	local shown = ShownIcons(kind)
	for position, tile in ipairs(tiles) do
		local entry = shown[position]
		tile:SetShown(entry ~= nil)
		if entry then
			tile.spell = entry.name
			tile.icon:SetTexture(entry.icon)
			tile.edge:SetColorTexture(unpack(entry.pinned and PINNED_EDGE or kind.edge))
		end
	end
end

-- not your real buffs, half of those can't be read in a fight
local function Scene(ui, parent, width)
	local card = ui.ArtCard(parent, width, SCENE.height, SCENE.art)
	local shade = card:CreateTexture(nil, 'BACKGROUND', nil, 2)
	shade:SetAllPoints()
	shade:SetColorTexture(1, 1, 1)
	shade:SetGradient('HORIZONTAL', CreateColor(0.02, 0.02, 0.05, 0.6), CreateColor(0.02, 0.02, 0.05, 0.15))
	ui.Shadowed(card, 'What shows with these settings', 12):SetPoint('TOPLEFT', 16, -16)
	SceneMap(card)

	local lines = {}
	for index in ipairs(FILTERS) do lines[index] = SceneLine(card, SCENE.inset + (index - 1) * (SCENE.icon + SCENE.inset)) end
	ui.Bind(card, function()
		for index, kind in ipairs(FILTERS) do FillLine(lines[index], kind) end
	end)
	return card
end

BUI.BuffFramesPage = {
	group = { title = 'Buffs and debuffs', items = {
		{ id = 'buffFrames', label = 'Frames', icon = 'updown' },
		{ id = 'buffBlacklist', label = 'Filters', icon = 'x' },
	} },
}

function BUI.BuffFramesPage.Owns(id)
	return id == 'buffFrames' or id == 'buffBlacklist'
end

function BUI.BuffFramesPage.Disabled(id)
	return id == 'buffBlacklist' and not IsOn()
end

function BUI.BuffFramesPage.Build(ui, parent, width, id, page)
	if id == 'buffFrames' then return { FramesBoard(ui, parent, width) } end

	local sections = { Scene(ui, parent, width) }
	for _, kind in ipairs(FILTERS) do table.insert(sections, FilterBoard(ui, parent, width, kind, page)) end
	return sections
end
