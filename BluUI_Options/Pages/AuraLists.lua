local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout = BUILib.Controls, BUILib.Layout
local Kit = BUI.OptionsKit
local Window = Kit.Window

local INPUT_WIDTH = 260
local RESULTS_WIDTH = 280
local STRIP = { icon = 26, gap = 4, most = 12 }
local BOX = { width = 700, kind = 40, top = 26, headY = 22, closeX = 12, slider = 176, menu = 168 }
local DEFAULT_ICON = 134400
local OTHER_KIND = { HELPFUL = 'debuff', HARMFUL = 'buff' }
local SWITCH_KEYS = { 'only', 'anyone' }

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

local function AddSearchRow(ui, board, Add)
	local row = board:AddRow('Add a spell', 'Name, ID or spell link, then press Enter', INPUT_WIDTH)
	local box
	box = ui.Input(row, INPUT_WIDTH, {
		placeholder = 'Search...',
		get = function() return '' end,
		set = function(text) AuraLists.Search(box, text, Add) end,
	})
	box:SetPoint('RIGHT', -ui.ROW_INSET, 0)
end

local function AddSpellRow(board, icon, name, sub, tooltip, onRemove)
	return board:AddTools(name, sub, {
		{ slot = 'erase', icon = 'x', size = Layout.ERASE_SIZE, hover = 'danger', tooltip = tooltip, onClick = onRemove },
	}, nil, icon)
end

local function StripButton(strip, index, spellID, onClick)
	local button = CreateFrame('Button', nil, strip)
	button:SetSize(STRIP.icon, STRIP.icon)
	button:SetPoint('LEFT', (index - 1) * (STRIP.icon + STRIP.gap), 0)

	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetAllPoints()
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetTexture(C_Spell.GetSpellTexture(spellID) or DEFAULT_ICON)
	local highlight = button:CreateTexture(nil, 'HIGHLIGHT')
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 1, 1, 0.25)

	button:SetScript('OnClick', function()
		GameTooltip:Hide()
		onClick()
	end)
	button:SetScript('OnEnter', function()
		GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
		GameTooltip:SetSpellByID(spellID)
		GameTooltip:AddLine('Spell ' .. spellID, 0.5, 0.5, 0.5)
		GameTooltip:AddLine('Click to turn it back on', 1, 0.82, 0)
		GameTooltip:Show()
	end)
	button:SetScript('OnLeave', GameTooltip_Hide)
end

local function AddTurnedOff(board, groups, TurnOn)
	board:AddTools('Built-ins turned off', 'Click one to turn it back on', {
		{ build = function(row)
			local strip = CreateFrame('Frame', nil, row)
			strip:SetSize(STRIP.most * (STRIP.icon + STRIP.gap) - STRIP.gap, STRIP.icon)
			for index = 1, math.min(#groups, STRIP.most) do
				local group = groups[index]
				StripButton(strip, index, group.ids[1], function() TurnOn(group) end)
			end
			return strip
		end },
	})
end

-- the built-in list goes in between the player's own
local function BlacklistGroups(scope, polarity)
	local AuraBlacklist = BUI.AuraBlacklist
	local shown = AuraLists.GroupByName(AuraBlacklist.UserEntries(scope, polarity))
	if not AuraBlacklist.ShowsBuiltIns(scope, polarity) then return shown, {} end

	local active, turnedOff = {}, {}
	for _, entry in ipairs(AuraBlacklist.BuiltInEntries(polarity)) do
		table.insert(entry.hidden and active or turnedOff, entry.id)
	end
	for _, group in ipairs(AuraLists.GroupByName(active)) do
		group.builtin = true
		table.insert(shown, group)
	end
	table.sort(shown, ByName)
	return shown, AuraLists.GroupByName(turnedOff)
end

local function OnlyOnEnemies(group, polarity)
	for _, spellID in ipairs(group.ids) do
		if not BUI.AuraBlacklist.HidesOnFriendly(spellID, polarity) then return true end
	end
	return false
end

local function AddBlacklisted(board, group, polarity, Remove)
	local enemiesOnly = OnlyOnEnemies(group, polarity)
	local name = #group.ids > 1 and ('%s, %d spells'):format(group.name, #group.ids) or group.name
	local sub = 'Spell ' .. table.concat(group.ids, ', ')
	if group.builtin then sub = sub .. ', built in' end
	if enemiesOnly then sub = sub .. ', enemies only' end

	local tooltip = group.builtin and 'Turn this built-in off' or 'Remove ' .. group.name
	local row = AddSpellRow(board, group.icon, name, sub, tooltip, function() Remove(group) end)
	if enemiesOnly then Layout.RowTip(row, ENEMIES_ONLY_TIP) end
end

function AuraLists.Blacklist(ui, parent, width, page, options)
	local AuraBlacklist = BUI.AuraBlacklist
	local scope, polarity = options.scope, options.polarity
	local board = ui.Board(parent, width, { title = options.title, description = options.description })

	local function Changed()
		AuraBlacklist.RefreshConsumers(scope)
		-- only the unit frames send one along
		if options.onChange then options.onChange() end
		page:RebuildCurrent()
	end

	local function SetBuiltIns(group, hidden)
		for _, spellID in ipairs(group.ids) do AuraBlacklist.SetBuiltInHidden(polarity, spellID, hidden) end
	end

	local function Remove(group)
		if group.builtin then
			SetBuiltIns(group, false)
		else
			for _, spellID in ipairs(group.ids) do AuraBlacklist.UserRemove(scope, polarity, spellID) end
		end
		Changed()
	end

	AddSearchRow(ui, board, function(spellID)
		if AuraBlacklist.Set(scope, polarity)[spellID] then return end
		AuraBlacklist.UserAdd(scope, polarity, spellID)
		Changed()
	end)
	local shown, turnedOff = BlacklistGroups(scope, polarity)
	for _, group in ipairs(shown) do AddBlacklisted(board, group, polarity, Remove) end
	if #shown == 0 then board:AddRow('Nothing blacklisted', 'Every aura shows') end
	if #turnedOff > 0 then
		AddTurnedOff(board, turnedOff, function(group)
			SetBuiltIns(group, true)
			Changed()
		end)
	end
	return board
end

function AuraLists.Pinned(ui, parent, width, page, options)
	local list, polarity = options.list, options.polarity
	local board = ui.Board(parent, width, { title = options.title, description = options.description })
	for _, key in ipairs(SWITCH_KEYS) do
		local switch = options[key]
		if switch then
			board:AddSwitch(switch.label, switch.get, function(value)
				switch.set(value)
				options.onChange()
			end, switch.tip)
		end
	end

	local function Pin(spellID, pinned)
		list[spellID] = pinned
		options.onChange()
		page:RebuildCurrent()
	end

	AddSearchRow(ui, board, function(spellID)
		if not list[spellID] then Pin(spellID, true) end
	end)
	local items = BUI.SpellListItems(list)
	for _, item in ipairs(items) do
		local sub = 'Spell ' .. item.id
		if AuraLists.WrongKind(item.id, polarity) then sub = ('%s, a %s, never shows here'):format(sub, OTHER_KIND[polarity]) end
		AddSpellRow(board, item.icon or DEFAULT_ICON, item.name, sub, 'Unpin ' .. item.name, function() Pin(item.id, nil) end)
	end
	if #items == 0 then board:AddRow('Nothing pinned', 'Only the What shows switches decide') end
	return board
end

function AuraLists.ShareCell(board, label)
	local AuraBlacklist = BUI.AuraBlacklist
	board:AddSwitch(label, AuraBlacklist.IsShared, function(value)
		AuraBlacklist.SetShared(value)
		AuraBlacklist.RefreshConsumers()
		BUILib.Defer(BUI.PageEngine.RebuildAllPages)
	end, 'Both frame modules use one combined blacklist')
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

local function BuildRules(ui, frame, pad, width, options)
	BoxHead(ui, frame, pad, options.title, function()
		local factory = BUI.FactoryOf(options.settings)
		-- nothing shipped for this frame, then the module fills it in
		options.settings[options.key] = factory and factory[options.key] and CopyTable(factory[options.key])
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

-- row says which kinds it offers, key is where settings keeps the list
function AuraLists.Rules(ui, options)
	local rules = options.getRules()
	options.kinds = BUI.AuraRules.Kinds(options.row, rules)
	-- only one kind and it's on, the row has a switch for that already
	if #options.kinds == 1 and BUI.AuraRules.IsShown(rules, options.kinds[1]) then return nil end

	return {
		kind = 'options', icon = 'filter', tooltip = 'What shows', width = BOX.width, onShow = options.onOpen,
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
