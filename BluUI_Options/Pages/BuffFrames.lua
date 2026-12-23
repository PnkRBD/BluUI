local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout, Widget = BUILib.Controls, BUILib.Layout, BUILib.Widget

local MODULE_KEY = 'buffFrames'
local WIDE_MENU = 200

local GROWTH_SIDEWAYS = {
	{ value = 'LEFT', text = 'Left' },
	{ value = 'RIGHT', text = 'Right' },
}
local GROWTH_ROWS = {
	{ value = 'DOWN', text = 'Down' },
	{ value = 'UP', text = 'Up' },
}
local TEXT_OFFSET = { min = -40, max = 40, step = 1 }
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

local KINDS = {
	{ key = 'buffs', title = 'Buffs', frameName = 'BUI_BuffFrame', sub = 'Your buffs and weapon enchants', cancel = true },
	{ key = 'debuffs', title = 'Debuffs', frameName = 'BUI_DebuffFrame', sub = 'Edged in their dispel type color' },
}

local GAP = 8
local FILTER_ROW = 40
local CHOICE_WIDTH = 180
local RULE_WIDTH = 110
local BLOCKED_ALPHA = 0.35
local FOUND = { width = 360, row = 30, icon = 20, shown = 8 }
local RULES = { { value = false, text = 'Pin' }, { value = true, text = 'Hide' } }
local BUFF_LENGTHS = {
	{ value = 0, text = 'Off' },
	{ value = 60, text = 'Over 1 minute' },
	{ value = 600, text = 'Over 10 minutes' },
	{ value = 1800, text = 'Over 30 minutes' },
	{ value = 3600, text = 'Over 1 hour' },
}
-- every class leaves its own debuff after a lust, in here they're all one
local LUST_IDS = GetKeysArray(BUI.GroupFrames.AuraRegistry.satedIDs)
table.sort(LUST_IDS)
local LUST_NAME = 'Lust debuffs'
local LUST_TIP = 'Sated, Exhaustion, Temporal Displacement, Insanity and Fatigued'
local LUST_WORDS = 'lust debuffs bloodlust heroism'
local DEBUFF_TYPES = {
	{ id = 'bossAura', label = 'Boss and role debuffs' },
	{ id = 'crowdControl', label = 'Crowd control' },
	{ id = 'dispellable', label = 'Dispellable by me' },
	{ id = 'anyDispellable', label = 'Dispellable by anyone' },
	{ id = 'npcHarmful', label = 'From monsters' },
	{ id = 'priorityDebuff', label = 'Priority debuffs' },
}

local fonts

local Option = BUI.OptionsKit.Option

local function Config()
	return BUI.GetDB().buffFrames
end

local function Apply()
	BUI.BuffFrames.Refresh()
end

local function AddKind(board, spec)
	local db = Config()[spec.key]
	local behavior = {
		Option(db, 'Sort by', 'sortMethod', { entries = BUI.BuffFrames.SORT_METHODS, width = WIDE_MENU }),
		Option(db, 'Reverse the order', 'sortReverse'),
		Option(db, 'Cooldown swipe', 'swipe', { separator = true }),
		Option(db, 'Reverse the swipe', 'swipeReverse'),
		Option(db, 'Bright edge', 'swipeEdge'),
		Option(db, 'Tooltips on mouseover', 'tooltips', { separator = true }),
		Option(db, 'Tooltips in combat', 'tooltipsInCombat'),
	}
	if spec.cancel then behavior[#behavior + 1] = Option(db, 'Right-click a buff to cancel it', 'rightClickCancel', { separator = true }) end
	return board:AddTools(spec.title, spec.sub, {
		BUI.PositionTool(db, { selfTag = spec.frameName }),
		{ icon = 'resize', title = spec.title, options = {
			Option(db, 'Icon size', 'size', { min = 16, max = 64, step = 1 }),
			Option(db, 'Per row', 'perRow', { min = 1, max = 40, step = 1 }),
			Option(db, 'Rows', 'rows', { min = 1, max = 8, step = 1 }),
			Option(db, 'Spacing', 'spacing', { min = 0, max = 20, step = 1, separator = true }),
			Option(db, 'Row spacing', 'rowSpacing', { min = 0, max = 40, step = 1 }),
			Option(db, 'Grow sideways', 'growX', { entries = GROWTH_SIDEWAYS, separator = true }),
			Option(db, 'Grow rows', 'growY', { entries = GROWTH_ROWS }),
		} },
		{ icon = 'text', title = spec.title, options = {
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
		} },
		{ title = spec.title, options = behavior },
		{ icon = 'eye', tooltip = 'Unlock to drag it', noReset = true, get = function() return db.locked == false end, set = function(value)
			db.locked = not value
			Apply()
		end },
		Option(db, nil, 'enabled'),
	}, Apply)
end

local function IsOn()
	return BUI.IsModuleEnabled(MODULE_KEY)
end

local function Sections(ui, _, parent, width)
	fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	local board = BUI.FullResetBoard(ui, ui.Board(parent, width, { stacked = true, compact = true, title = 'Frames' }))
	board:AddTools('Buffs and debuffs', 'Turn the buff and debuff frames on or off', {
		{ get = IsOn, set = function(value) BUI.SetModuleEnabled(MODULE_KEY, value) end, noReset = true },
	})
	for _, spec in ipairs(KINDS) do
		local row = AddKind(board, spec)
		Layout.DisableWhen(BUI.OptionsKit.Window(), function() return not IsOn() end, row, { row }):SetAllPoints(row)
	end
	return { board }
end

local function NothingPicked(list)
	local settings = Config()
	return next(settings.pinned[list]) == nil and not (list == 'debuff' and next(settings.debuffTypes))
end

-- a leftover 'only' from before would hide everything else on the first pick
local function ForgetOnly(list)
	if NothingPicked(list) then Config().pinnedOnly[list] = false end
end

local function SetRule(list, ids, rule)
	local settings = Config()
	if rule == 'pin' then ForgetOnly(list) end
	for _, spellID in ipairs(ids) do
		settings.pinned[list][spellID] = rule == 'pin' or nil
		settings.blacklist[list][spellID] = rule == 'hide' or nil
	end
	Apply()
end

local function RuleOf(list, spellID)
	local settings = Config()
	if settings.blacklist[list][spellID] then return 'hide' end
	return settings.pinned[list][spellID] and 'pin' or nil
end

local function IsLust(spellID)
	return BUI.GroupFrames.AuraRegistry.satedIDs[spellID] == true
end

local function FindSpells(kind, query)
	local ids, seen = {}, {}
	local function Take(spellID)
		if seen[spellID] or not C_Spell.GetSpellName(spellID) then return end
		-- found one, found them all
		for _, id in ipairs(IsLust(spellID) and LUST_IDS or { spellID }) do
			seen[id] = true
			ids[#ids + 1] = id
		end
	end
	-- too long to be a spell ID
	if tonumber(query) and #query > 9 then return ids end

	local harmful = kind.polarity == 'HARMFUL'
	if harmful then
		if LUST_WORDS:find(query, 1, true) then Take(LUST_IDS[1]) end
		for _, spellID in ipairs(BUI.AuraBlacklist.KnownDebuffs()) do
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
		if not IsLust(spellID) then others[#others + 1] = spellID end
	end
	local groups = BUI.AuraLists.GroupByName(others)
	if #others < #ids then
		table.insert(groups, 1, { name = LUST_NAME, tip = LUST_TIP, ids = LUST_IDS, icon = C_Spell.GetSpellTexture(LUST_IDS[1]) })
	end
	return groups
end

local function CommonFirst(ids)
	local groups = Groups(ids)
	table.insert(groups, 1, { heading = 'Bloodlust and Heroism' })
	table.insert(groups, 3, { heading = 'Others' })
	return groups
end

-- the ones blizzard won't let us touch go last
local function FoundGroups(kind, query)
	local open, blocked = {}, {}
	for _, spellID in ipairs(FindSpells(kind, query)) do
		local list = BUI.AuraBlacklist.HidesOnFriendly(spellID, kind.polarity) and open or blocked
		list[#list + 1] = spellID
	end
	if query == '' then return kind.polarity == 'HARMFUL' and CommonFirst(open) or open end
	local groups = Groups(open)
	for _, group in ipairs(BUI.AuraLists.GroupByName(blocked)) do
		group.blocked = true
		groups[#groups + 1] = group
	end
	return groups
end

local function GroupNote(list, group)
	if group.blocked then return 'Blizzard blocks this one' end
	local rule
	for _, spellID in ipairs(group.ids) do
		rule = RuleOf(list, spellID)
		if not rule then return '' end
	end
	return rule == 'hide' and 'Hidden' or 'Pinned'
end

local function AddList(ui, kind, onChanged)
	local rows = {}
	local query = ''
	local scroll, empty
	local Fill

	local function Row(index)
		if rows[index] then return rows[index] end
		local row = CreateFrame('Button', nil, scroll.child)
		row:SetSize(scroll.child:GetWidth(), FOUND.row)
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
		row:HookScript('OnEnter', function() if row.listed then Widget.ShowTip(row, 'Take it off the list') end end)
		row:HookScript('OnLeave', Widget.HideTip)
		row:SetScript('OnClick', function()
			Widget.HideTip()
			SetRule(kind.list, row.ids, not row.listed and 'pin' or nil)
			onChanged()
			Fill()
		end)
		rows[index] = row
		return row
	end

	Fill = function()
		local groups = FoundGroups(kind, query)
		for index, group in ipairs(groups) do
			local row = Row(index)
			local status = group.heading and '' or GroupNote(kind.list, group)
			row.ids = group.ids
			row.heading:SetText(group.heading or '')
			row.icon:SetShown(not group.heading)
			row.icon:SetTexture(group.icon)
			row.icon:SetDesaturated(group.blocked == true)
			row.name:SetText(group.name or '')
			row.status:SetText(status)
			row.listed = not group.blocked and status ~= ''
			row.cross:SetShown(row.listed)
			row:SetEnabled(not group.blocked and not group.heading)
			row:SetAlpha(group.blocked and BLOCKED_ALPHA or 1)
			row:Show()
		end
		for index = #groups + 1, #rows do rows[index]:Hide() end
		empty:SetText(query == '' and 'Type a name to find a buff.' or 'Nothing matches.')
		empty:SetShown(#groups == 0)
		scroll:SetChildHeight(math.max(1, #groups * FOUND.row))
	end

	return {
		width = FOUND.width,
		fromLeft = true,
		build = function(frame, x, y, width)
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
		end,
		onShow = Fill,
	}
end

local function DarkRow(ui, row)
	row:SetHeight(FILTER_ROW)
	local base = ui.Fill(row, 'panel', 'BACKGROUND', 1)
	base:SetPoint('TOPLEFT', 0, -1)
	base:SetPoint('BOTTOMRIGHT', 0, 1)
end

local function ShowTool(board, kind, half)
	local settings, list = Config(), kind.list
	local row = board:AddTools('Show', kind.onlyTip, {
		half = half,
		{ kind = 'choice', width = CHOICE_WIDTH, choices = kind.choices,
			get = function() return settings.pinnedOnly[list] and not NothingPicked(list) end,
			set = function(value) settings.pinnedOnly[list] = value end },
	}, Apply)
	local blocker = Layout.DisableWhen(BUI.OptionsKit.Window(), function() return NothingPicked(list) end, row, { row })
	blocker:SetAllPoints(row)
	Layout.RowTip(blocker, kind.pickTip)
	return row
end

local function BuffRows(ui, board, kind)
	local left, right = board:AddHalves()
	DarkRow(ui, left:GetParent())
	ShowTool(board, kind, left)
	board:AddTools('Hide long buffs', 'Buffs with no timer hide too. Pinned ones always show.', {
		half = right,
		Option(Config(), nil, 'maxBuffDuration', { entries = BUFF_LENGTHS }),
	}, Apply)
end

local function DebuffRows(ui, board, kind, onChanged)
	DarkRow(ui, ShowTool(board, kind))
	-- same thing as the lust row in the list below
	DarkRow(ui, (board:AddTools(LUST_NAME, LUST_TIP, {
		{ get = function() return RuleOf('debuff', LUST_IDS[1]) == 'pin' end, set = function(value)
			SetRule('debuff', LUST_IDS, value and 'pin' or nil)
			onChanged()
		end },
	})))
	local picked = Config().debuffTypes
	local left, right
	for index, spec in ipairs(DEBUFF_TYPES) do
		local isLeft = index % 2 == 1
		if isLeft then
			left, right = board:AddHalves()
			DarkRow(ui, left:GetParent())
		end
		board:AddTools(spec.label, BUI.AuraRules.Description(spec.id), {
			half = isLeft and left or right,
			{ get = function() return picked[spec.id] == true end, set = function(value)
				if value then ForgetOnly('debuff') end
				picked[spec.id] = value or nil
			end },
		}, Apply)
	end
end

local function RowTip(kind, group)
	if group.tip then return group.tip end
	local tip = 'Spell ' .. table.concat(group.ids, ', ')
	if group.blocked then return tip .. '\nBlizzard blocks this one on you, so it does nothing here.' end
	if kind.polarity == 'HELPFUL' and BUI.AuraLists.WrongKind(group.ids[1], 'HELPFUL') then return tip .. '\nThis is a debuff, so it never shows here.' end
	return tip
end

local function SpellRow(ui, board, kind, group, onRemoved)
	local row = board:AddTools(group.name, RowTip(kind, group), {
		{ kind = 'choice', slot = 'button', width = RULE_WIDTH, choices = RULES,
			get = function() return RuleOf(kind.list, group.ids[1]) == 'hide' end,
			set = function(hidden) SetRule(kind.list, group.ids, hidden and 'hide' or 'pin') end },
		{ slot = 'erase', icon = 'x', size = Layout.ERASE_SIZE, hover = 'danger', tooltip = 'Take it off the list', onClick = function()
			SetRule(kind.list, group.ids, nil)
			onRemoved()
		end },
	}, nil, group.icon)
	DarkRow(ui, row)
	if group.blocked then
		row.icon:SetDesaturated(true)
		row.icon:SetAlpha(BLOCKED_ALPHA)
	end
end

local function PickedGroups(kind)
	local settings = Config()
	local ids = {}
	for spellID in pairs(settings.pinned[kind.list]) do ids[#ids + 1] = spellID end
	for spellID in pairs(settings.blacklist[kind.list]) do
		if not settings.pinned[kind.list][spellID] then ids[#ids + 1] = spellID end
	end
	local groups = Groups(ids)
	for _, group in ipairs(groups) do
		for _, spellID in ipairs(group.ids) do
			if not BUI.AuraBlacklist.HidesOnFriendly(spellID, kind.polarity) then group.blocked = true end
		end
	end
	return groups
end

-- a wide button looked bad up here, so it's just a plus by the name
local function AddButton(ui, title, tip, popup)
	local window = BUI.OptionsKit.Window()
	local button = CreateFrame('Button', nil, title:GetParent())
	button:SetSize(24, 24)
	button:SetPoint('LEFT', title, 'RIGHT', 12, 0)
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

local function FilterBoard(ui, parent, width, kind, page)
	local board = ui.Board(parent, width, { stacked = true, compact = true, striped = false })
	local heading = board:AddHeading(44)
	local title = ui.Text(heading, kind.title, 18, 'text', nil, 'title')
	title:SetPoint('LEFT')
	local Refill
	local function OnChanged() Refill() end
	AddButton(ui, title, kind.add, AddList(ui, kind, OnChanged))

	kind.AddRows(ui, board, kind, OnChanged)
	board:AddHeading(10)
	local above = #board.rows
	local function FillList()
		local groups = PickedGroups(kind)
		for _, group in ipairs(groups) do SpellRow(ui, board, kind, group, Refill) end
		if #groups == 0 then DarkRow(ui, (board:AddRow('Nothing here yet'))) end
	end

	-- just the list, rebuilding the page would close the add box
	Refill = function()
		for _ = above + 1, #board.rows do
			local frame = table.remove(board.rows).frame
			frame:Hide()
			frame:SetParent(nil)
		end
		FillList()
		page:Resize()
		BUI.OptionsKit.Repaint()
	end
	FillList()
	return board
end

local FILTERS = {
	{ list = 'buff', polarity = 'HELPFUL', title = 'Buffs', add = 'Add a buff', AddRows = BuffRows,
		choices = { { value = false, text = 'Everything' }, { value = true, text = 'Pinned only' } },
		onlyTip = 'Pinned only leaves out every other buff and your weapon enchants',
		pickTip = 'Pin a buff first' },
	{ list = 'debuff', polarity = 'HARMFUL', title = 'Debuffs', add = 'Add a debuff', AddRows = DebuffRows,
		choices = { { value = false, text = 'Everything' }, { value = true, text = 'Picked only' } },
		onlyTip = 'Picked only shows the types you turn on and the debuffs you pin',
		pickTip = 'Turn on a type or pin a debuff first' },
}

local function FilterSections(ui, parent, width, page)
	local boards = {}
	for index, kind in ipairs(FILTERS) do boards[index] = FilterBoard(ui, parent, width, kind, page) end
	return boards
end

local ITEMS = {
	{ id = 'buffFrames', label = 'Frames', icon = 'updown' },
	{ id = 'buffBlacklist', label = 'Filters', icon = 'x' },
}
local OWNED = {}
for _, item in ipairs(ITEMS) do OWNED[item.id] = true end

BUI.BuffFramesPage = {
	group = { title = 'Buffs and debuffs', items = ITEMS },
	Owns = function(id) return OWNED[id] == true end,
	Disabled = function(id) return id ~= 'buffFrames' and not IsOn() end,
	Build = function(ui, shell, parent, width, item, page)
		if item.id == 'buffBlacklist' then return FilterSections(ui, parent, width, page) end
		return Sections(ui, shell, parent, width)
	end,
}
