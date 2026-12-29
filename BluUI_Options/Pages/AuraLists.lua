local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout = BUILib.Controls, BUILib.Layout
local AuraBlacklist = BUI.AuraBlacklist
local Kit = BUI.OptionsKit
local Window = Kit.Window

local RESULTS_WIDTH = 280
local RULE_WIDTH = 110
local SCOPE_WIDTH = 220
local LONGEST_ID = 9
local BOX = { width = 700, kind = 40, top = 26, headY = 22, closeX = 12, slider = 176, menu = 168 }
local DEFAULT_ICON = 134400
local RULES = { { value = false, text = 'Pin' }, { value = true, text = 'Hide' } }
local SCOPES = { { value = false, text = 'Unit frames' }, { value = true, text = 'Group frames' } }
local FILTERS = {
	{
		polarity = 'HELPFUL', title = 'Buffs', add = 'Add a buff', start = 'Type a name to find a buff.',
		only = { label = 'Only show pinned buffs', tip = 'Only your pinned buffs show. Enemies then show no buffs, since Blizzard blocks picking their buffs by spell' },
		anyone = { label = 'Show anyone\'s pinned buffs', key = 'buffPinsAnyone' },
	},
	{
		polarity = 'HARMFUL', title = 'Debuffs', add = 'Add a debuff',
		only = { label = 'Only show pinned debuffs', tip = 'Only your pinned debuffs show. You and your group then show no debuffs, since Blizzard blocks picking those by spell' },
		anyone = { label = 'Show anyone\'s pinned debuffs', key = 'debuffPinsAnyone' },
	},
}

local GROUP_ONLY_TIP = 'The buff row shows nothing but your pinned buffs'
local ANYONE_TIP = 'On the unit frames. Off shows only the ones you or your pet cast'
local NO_PIN_TIP = 'Blizzard does not let addons pin debuffs on your group'
local ENEMIES_ONLY_TIP = 'Blizzard does not let addons hide this debuff on you or your group, so it only hides on enemies.'
local LONGER_TIP = 'Hides auras that last longer than this, and auras with no duration'

local AuraLists = {}
BUI.AuraLists = AuraLists

AuraLists.MAX_DURATIONS = {
	{ value = 0, text = 'No limit' },
	{ value = 30, text = '30 seconds', tip = LONGER_TIP },
	{ value = 60, text = '1 minute', tip = LONGER_TIP },
	{ value = 120, text = '2 minutes', tip = LONGER_TIP },
	{ value = 300, text = '5 minutes', tip = LONGER_TIP },
	{ value = 600, text = '10 minutes', tip = LONGER_TIP },
	{ value = 1800, text = '30 minutes', tip = LONGER_TIP },
	{ value = 3600, text = '1 hour', tip = LONGER_TIP },
}

local function ByName(first, second)
	return first.name < second.name
end

-- same name, different IDs, that's one row
function AuraLists.GroupByName(ids)
	local byName, groups = {}, {}
	for _, spellID in ipairs(ids) do
		local spell = C_Spell.GetSpellInfo(spellID)
		local name = spell and spell.name or 'Spell ' .. spellID
		if not byName[name] then
			byName[name] = { name = name, ids = {}, icon = spell and spell.iconID or DEFAULT_ICON }
			table.insert(groups, byName[name])
		end
		table.insert(byName[name].ids, spellID)
	end

	table.sort(groups, ByName)
	for _, group in ipairs(groups) do table.sort(group.ids) end
	return groups
end

function AuraLists.WrongKind(spellID, polarity)
	local helpful, harmful = C_Spell.IsSpellHelpful(spellID), C_Spell.IsSpellHarmful(spellID)
	if polarity == 'HARMFUL' then return helpful and not harmful end
	return harmful and not helpful
end

function AuraLists.Search(anchor, text, Add)
	local spellID = BUI.Lookup.ParseSpellInput(text)
	if spellID then return Add(spellID) end
	local hits = BUI.Lookup.SearchSpells(text)
	if #hits == 1 then return Add(hits[1].id) end

	local menu = {}
	for index, hit in ipairs(hits) do
		menu[index] = { text = hit.name, icon = hit.icon, callback = function() Add(hit.id) end }
	end
	if #menu == 0 then menu[1] = { text = 'Nothing found', disabled = true } end
	Controls.ContextMenu(menu, { anchor = anchor, width = RESULTS_WIDTH, window = Window() })
end

-- the debuffs we know come first, then the spellbook, then an ID or a link
function AuraLists.FindSpells(polarity, query, Take)
	if tonumber(query) and #query > LONGEST_ID then return end

	local harmful = polarity == 'HARMFUL'
	if harmful then
		for _, spellID in ipairs(AuraBlacklist.KnownDebuffs()) do
			local name = C_Spell.GetSpellName(spellID)
			if name and name:lower():find(query, 1, true) then Take(spellID) end
		end
	end
	for _, hit in ipairs(BUI.Lookup.SearchSpells(query)) do
		if not harmful or not AuraLists.WrongKind(hit.id, 'HARMFUL') then Take(hit.id) end
	end
	local exact = BUI.Lookup.ParseSpellInput(query)
	if exact then Take(exact) end
end

-- only counts once all of its spells have one
function AuraLists.RuleNote(ids, RuleOf)
	local rule
	for _, spellID in ipairs(ids) do
		rule = RuleOf(spellID)
		if not rule then return '' end
	end
	return rule == 'hide' and 'Hidden' or 'Pinned'
end

-- pin or hide, and the x that takes it off the list
function AuraLists.RuleTools(GetRule, SetRule)
	return {
		{
			kind = 'choice', slot = 'button', width = RULE_WIDTH, choices = RULES,
			get = function() return GetRule() == 'hide' end,
			set = function(hidden) SetRule(hidden and 'hide' or 'pin') end,
		},
		{ slot = 'erase', icon = 'x', size = Layout.ERASE_SIZE, hover = 'danger', tooltip = 'Take it off the list', onClick = function() SetRule(nil) end },
	}
end

local function OnlyOnEnemies(group, polarity)
	for _, spellID in ipairs(group.ids) do
		if not AuraBlacklist.HidesOnFriendly(spellID, polarity) then return true end
	end
	return false
end

local function EnemiesOnlyNote(ui)
	return { slot = 'swatch', build = function(row)
		local note = CreateFrame('Frame', nil, row)
		local words = ui.Text(note, 'Enemies only', 11, 'muted')
		words:SetPoint('LEFT')
		note:SetSize(math.ceil(words:GetStringWidth()), ui.Height(words))
		return note
	end }
end

local function SpellRow(ui, group, polarity, scope, SetRule)
	local tools = AuraLists.RuleTools(function() return AuraBlacklist.RuleOf(scope, polarity, group.ids[1]) end, SetRule)
	-- the name again, a long one gets cut in half a row
	local tip = ('%s\nSpell %s'):format(group.name, table.concat(group.ids, ', '))
	if OnlyOnEnemies(group, polarity) then
		tip = tip .. '\n' .. ENEMIES_ONLY_TIP
		table.insert(tools, EnemiesOnlyNote(ui))
	end
	if AuraLists.WrongKind(group.ids[1], polarity) then
		tip = ('%s\nThis is a %s, so it never shows here.'):format(tip, polarity == 'HELPFUL' and 'debuff' or 'buff')
	end
	if scope == 'group' and polarity == 'HARMFUL' then
		tools[1].disabled = function() return true end
		tools[1].disabledTip = NO_PIN_TIP
	end
	local name = #group.ids > 1 and ('%s, %d spells'):format(group.name, #group.ids) or group.name
	return { name = name, tip = tip, tools = tools, icon = group.icon }
end

local function ListOptions(filter, scope)
	local polarity = filter.polarity
	local isGroup = scope == 'group'
	-- nothing to pin there, so nothing to set
	if isGroup and polarity == 'HARMFUL' then return nil end

	local options = { {
		label = filter.only.label, tip = isGroup and GROUP_ONLY_TIP or filter.only.tip,
		get = function() return AuraBlacklist.ShowsOnlyPins(scope, polarity) end,
		set = function(isOnly) AuraBlacklist.SetOnlyPins(scope, polarity, isOnly) end,
	} }
	if not isGroup then
		table.insert(options, Kit.Toggle(BUI.GetDB().auraFilters, filter.anyone.label, filter.anyone.key, { tip = ANYONE_TIP }))
	end
	return options
end

local function SpellFinder(ui, filter, scope, Pick)
	local polarity = filter.polarity
	return Kit.Finder(ui, {
		hint = 'Name, ID or spell link', start = filter.start, Pick = Pick,
		Find = function(query)
			-- buffs you have to type, there's no list to start from
			if query == '' and polarity == 'HELPFUL' then return {} end
			local ids = {}
			AuraLists.FindSpells(polarity, query, function(spellID)
				if not tContains(ids, spellID) then table.insert(ids, spellID) end
			end)
			return AuraLists.GroupByName(ids)
		end,
		Note = function(group)
			return AuraLists.RuleNote(group.ids, function(spellID) return AuraBlacklist.RuleOf(scope, polarity, spellID) end)
		end,
	})
end

local function SpellBoard(ui, parent, width, page, filter, scope, Refresh)
	local polarity = filter.polarity
	local board = ui.Board(parent, width, { compact = true, title = filter.title })
	local Fill

	local function SetRule(ids, rule)
		for _, spellID in ipairs(ids) do AuraBlacklist.SetRule(scope, polarity, spellID, rule) end
		Refresh()
	end

	local function Refill()
		Kit.ClearRows(board)
		Fill()
		page:Resize()
		Kit.Repaint()
	end

	function Fill()
		local rows = {}
		for index, group in ipairs(AuraLists.GroupByName(AuraBlacklist.ListedSpells(scope, polarity))) do
			rows[index] = SpellRow(ui, group, polarity, scope, function(rule)
				SetRule(group.ids, rule)
				if not rule then Refill() end
			end)
		end
		Kit.AddPairs(board, rows)
		if #rows == 0 then board:AddRow('Nothing pinned or hidden') end
	end

	local finder = SpellFinder(ui, filter, scope, function(group, isListed)
		SetRule(group.ids, not isListed and 'hide' or nil)
		Refill()
	end)
	Kit.AddPlus(ui, board, filter.add, function(button) ui.Popover(button, finder) end)
	local options = ListOptions(filter, scope)
	if options then board:AddTitleLink(ui.Tool(board.frame, { title = filter.title, options = options }, Refresh)) end
	Fill()
	return board
end

-- which lists you're looking at once they're not the same anymore
local showsGroup = false

function AuraLists.FilterBoards(ui, parent, width, page, RefreshUnits)
	local isShared = AuraBlacklist.IsShared()
	local scope = not isShared and showsGroup and 'group' or 'unit'
	local function Refresh()
		AuraBlacklist.RefreshConsumers(scope)
		RefreshUnits()
	end

	local rows = {
		{ name = 'Same lists on every frame', tip = 'Off gives the unit frames and the group frames their own', tools = { {
			get = AuraBlacklist.IsShared,
			set = function(shared)
				AuraBlacklist.SetShared(shared)
				AuraBlacklist.RefreshConsumers()
				RefreshUnits()
				Kit.RebuildPane(page)
			end,
		} } },
		{ name = 'Hide my pet\'s debuffs', tip = 'Pet and summon debuffs stay off the unit frames', Refresh = RefreshUnits, tools = {
			Kit.Toggle(BUI.GetDB().auraFilters, nil, 'hidePetDebuffs'),
		} },
	}
	if not isShared then
		table.insert(rows, { name = 'Lists for', tools = { {
			kind = 'choice', slot = 'button', width = SCOPE_WIDTH, choices = SCOPES,
			get = function() return showsGroup end,
			set = function(isGroup)
				showsGroup = isGroup
				Kit.RebuildPane(page)
			end,
		} } })
	end

	local boards = { Kit.PairedBoard(ui, parent, width, 'Filters', rows) }
	for _, filter in ipairs(FILTERS) do table.insert(boards, SpellBoard(ui, parent, width, page, filter, scope, Refresh)) end
	return boards
end

local function BoxHead(ui, frame, pad, title, Reset)
	ui.Text(frame, title, 14, 'text'):SetPoint('TOPLEFT', pad, -pad)
	local close = ui.IconButton(frame, 'x', 'Close', function() frame:Hide() end)
	close:SetPoint('RIGHT', frame, 'TOPRIGHT', -BOX.closeX, -BOX.headY)
	ui.Button(frame, 'Defaults', 'secondary', Reset):SetPoint('RIGHT', close, 'LEFT', -8, 0)
end

local function BoxRows(ui, frame, pad, width, spec, Fill)
	local holder = CreateFrame('Frame', nil, frame)
	holder:SetPoint('TOPLEFT', pad, -BOX.top)
	local board = ui.Board(holder, width, spec)
	board.isLast = true
	Fill(board)

	local height = board:Layout(0, '')
	holder:SetSize(width, height)
	frame:SetHeight(BOX.top + height + pad)
end

local function AddKind(ui, board, id, half, options)
	local AuraRules = BUI.AuraRules
	local rule = AuraRules.BY_ID[id]
	local row, _, note = board:AddTools(rule.label, rule.note, {
		half = half,
		{
			get = function() return AuraRules.IsShown(options.getRules(), id) end,
			set = function(shown) AuraRules.SetShown(options.getRules(), id, shown, options.kinds) end,
		},
	}, options.onChanged)
	row:SetHeight(BOX.kind)
	Layout.RowTip(row, rule.desc)
	ui.Bind(row, function()
		note:SetText(AuraRules.KeepsHidden(options.getRules(), id) and 'Always hidden, even if another one fits' or rule.note)
	end)
end

local function ShippedRules(options)
	local factory = BUI.FactoryOf(options.settings)
	return factory and factory[options.key]
end

local function RestoreRules(options)
	local shipped = ShippedRules(options)
	-- nothing shipped for this frame, then the module fills it in
	options.settings[options.key] = shipped and CopyTable(shipped)
end

local function BuildRules(ui, frame, pad, width, options)
	BoxHead(ui, frame, pad, options.title, function()
		RestoreRules(options)
		options.onChanged()
		Window():Repaint()
	end)

	local heading = options.polarity == 'HARMFUL' and 'Show these debuffs' or 'Show these buffs'
	BoxRows(ui, frame, pad, width, { title = heading, compactRow = BOX.kind }, function(board)
		for index = 1, #options.kinds, 2 do
			local first, second = options.kinds[index], options.kinds[index + 1]
			if second then
				local left, right = board:AddHalves()
				AddKind(ui, board, first, left, options)
				AddKind(ui, board, second, right, options)
			else
				AddKind(ui, board, first, nil, options)
			end
		end
	end)
end

local function RulesAsText(rules)
	return table.concat(rules, ',') .. ' ' .. BUI.AuraEngine.SortedKeys(rules.hidden or {})
end

-- row says which kinds it offers, key is where settings keeps the list
function AuraLists.Rules(ui, options)
	local rules = options.getRules()
	options.kinds = BUI.AuraRules.Kinds(options.row, rules)
	-- only one kind and it's on, the row has a switch for that already
	if #options.kinds == 1 and BUI.AuraRules.IsShown(rules, options.kinds[1]) then return nil end

	return {
		kind = 'options', icon = 'filter', tooltip = 'What shows', width = BOX.width, onShow = options.onOpen,
		-- the whole list as one setting, that's all the Defaults link needs
		get = function() return RulesAsText(options.getRules()) end,
		set = function() RestoreRules(options) end,
		default = function()
			local shipped = ShippedRules(options)
			return shipped and RulesAsText(shipped)
		end,
		build = function(frame, pad, _, width) BuildRules(ui, frame, pad, width, options) end,
	}
end

local function RestoreShipped(options)
	for _, option in ipairs(options) do
		if option.default then option.set(option.default()) end
	end
end

-- the cog, two settings to a row
function AuraLists.Placement(ui, spec)
	for _, option in ipairs(spec.options) do option.width = option.entries and BOX.menu or BOX.slider end

	local function Build(frame, pad, _, width)
		BoxHead(ui, frame, pad, spec.title, function()
			RestoreShipped(spec.options)
			spec.onChanged()
			Window():Repaint()
		end)
		BoxRows(ui, frame, pad, width, { title = 'Size and position', compact = true }, function(board)
			for index = 1, #spec.options, 2 do
				Kit.AddRow(board, { spec.options[index], spec.options[index + 1] }, spec.onChanged)
			end
		end)
	end
	return { kind = 'options', options = spec.options, width = BOX.width, onShow = spec.onOpen, build = Build }
end
