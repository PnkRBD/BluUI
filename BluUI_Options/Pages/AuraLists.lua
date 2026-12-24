local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout = BUILib.Controls, BUILib.Layout
local Window = BUI.OptionsKit.Window

local INPUT_WIDTH = 260
local RESULTS_WIDTH = 280
local STRIP = { icon = 26, gap = 4, most = 12 }
local RULES = { width = 320, height = 254, list = 176, listY = 34 }
local DEFAULT_ICON = 134400
local OTHER_KIND = { HELPFUL = 'debuff', HARMFUL = 'buff' }
local SWITCH_KEYS = { 'only', 'anyone' }

local ENEMIES_ONLY_TIP = 'Blizzard does not let addons hide this debuff on you or your group, so it only hides on enemies.'
local RULES_TIP = 'Pick which auras show here. The top rule claims its auras first; untick a rule to hide what it claims'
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
	if #items == 0 then board:AddRow('Nothing pinned', 'Only the rules decide what shows') end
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

local function HideRule(rules, id, hide)
	rules.hidden = rules.hidden or {}
	rules.hidden[id] = hide or nil
	if not next(rules.hidden) then rules.hidden = nil end
end

local function FillRules(list, rules)
	local AuraRules = BUI.AuraRules
	list:ClearItems()
	for _, id in ipairs(rules) do
		local shown = not (rules.hidden and rules.hidden[id])
		local item = list:AddItem(AuraRules.Icon(id), AuraRules.Label(id), id, true, shown)
		item.data.tip = AuraRules.Description(id)
	end
end

local function RuleList(panel, rules, onChanged)
	return Controls.ItemList(panel, {
		width = panel.width,
		height = RULES.list,
		hideID = true,
		orderable = true,
		showCheckbox = true,
		onRemove = function(item)
			tDeleteItem(rules, item.id)
			HideRule(rules, item.id, false)
			onChanged()
		end,
		onReorder = function(items)
			for index, item in ipairs(items) do rules[index] = item.id end
			onChanged()
		end,
		onCheckboxChange = function(id, shown)
			HideRule(rules, id, not shown)
			onChanged()
		end,
	})
end

local function BuildRules(panel, options, rules)
	local list = RuleList(panel, rules, options.onChanged)
	list:SetPoint('TOPLEFT', 0, -RULES.listY)
	FillRules(list, rules)

	local entries = BUI.AuraRules.DropdownItems(options.polarity, options.withoutSorts)
	local picker = Controls.Dropdown(panel, entries, nil, function(id)
		if tContains(rules, id) then return end
		table.insert(rules, id)
		FillRules(list, rules)
		options.onChanged()
	end, 'Add a rule', panel.width)
	picker:SetPoint('TOPLEFT', 0, 0)
end

function AuraLists.Rules(ui, options)
	return { build = function(row)
		local button
		button = ui.Button(row, 'Priority rules', 'secondary', function()
			local rules = options.getRules()
			Controls.Popover({
				anchor = button, width = RULES.width, height = RULES.height, title = 'PRIORITY RULES, TOP WINS',
				bg = { Window():Color('input') }, border = { Window():Color('inputEdge') },
				build = function(panel) BuildRules(panel, options, rules) end,
			})
		end)
		Layout.RowTip(button, RULES_TIP)
		return button
	end }
end
