local BUI = BluUI
local BUILib = BluUI.BUILibClient
local Controls, Widget = BUILib.Controls, BUILib.Widget

local INPUT_WIDTH = 260
local ERASE_SIZE = BUILib.Layout.ERASE_SIZE
local RESULTS_WIDTH = 280
local STRIP_ICON = 26
local STRIP_GAP = 4
local STRIP_MAX = 12
local DEFAULT_ICON = 134400
local ENEMIES_ONLY_TIP = 'Blizzard does not let addons hide this debuff on you or your group, so it only hides on enemies.'
local SELF_LOCKED_TIP = 'Blizzard does not let addons hide this debuff on you, so it still shows on the debuff frame.'
local SELF_PIN_TIP = 'Blizzard does not let addons pick out this debuff on you, so pinning it does nothing here.'
local LOCKED_ALPHA = 0.35
local OTHER_KIND = { HELPFUL = 'debuff', HARMFUL = 'buff' }
local SWITCH_KEYS = { 'only', 'anyone' }
local RULES_TIP = 'Pick which auras show here. The top rule claims its auras first; untick a rule to hide what it claims'

local AuraLists = {}
BUI.AuraLists = AuraLists

local LONGER_TIP = 'Hides auras that last longer than this, and auras with no duration'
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

local Window = BUI.OptionsKit.Window

local function GroupByName(ids)
	local byName, groups = {}, {}
	for _, spellID in ipairs(ids) do
		local info = C_Spell.GetSpellInfo(spellID)
		local name = info and info.name or ('Spell ' .. spellID)
		local group = byName[name]
		if not group then
			group = { name = name, ids = {}, icon = info and info.iconID or DEFAULT_ICON }
			byName[name] = group
			groups[#groups + 1] = group
		end
		group.ids[#group.ids + 1] = spellID
	end
	table.sort(groups, function(left, right) return left.name < right.name end)
	for _, group in ipairs(groups) do table.sort(group.ids) end
	return groups
end

local function Strip(spells, tooltip, onPick)
	return { build = function(parent)
		local frame = CreateFrame('Frame', nil, parent)
		frame:SetSize(STRIP_MAX * (STRIP_ICON + STRIP_GAP) - STRIP_GAP, STRIP_ICON)
		local buttons = {}
		for index = 1, STRIP_MAX do
			local button = CreateFrame('Button', nil, frame)
			button:SetSize(STRIP_ICON, STRIP_ICON)
			button:SetPoint('LEFT', (index - 1) * (STRIP_ICON + STRIP_GAP), 0)
			local icon = button:CreateTexture(nil, 'ARTWORK')
			icon:SetAllPoints()
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			button.icon = icon
			local highlight = button:CreateTexture(nil, 'HIGHLIGHT')
			highlight:SetAllPoints()
			highlight:SetColorTexture(1, 1, 1, 0.25)
			button:SetScript('OnClick', function(self)
				GameTooltip:Hide()
				onPick(self.spellID)
			end)
			button:SetScript('OnEnter', function(self)
				GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
				GameTooltip:SetSpellByID(self.spellID)
				GameTooltip:AddLine('Spell ' .. self.spellID, 0.5, 0.5, 0.5)
				GameTooltip:AddLine(tooltip, 1, 0.82, 0)
				GameTooltip:Show()
			end)
			button:SetScript('OnLeave', function() GameTooltip:Hide() end)
			button:Hide()
			buttons[index] = button
		end
		local function Fill()
			local ids = spells()
			for index, button in ipairs(buttons) do
				local spellID = ids[index]
				button.spellID = spellID
				if spellID then
					local info = C_Spell.GetSpellInfo(spellID)
					button.icon:SetTexture(info and info.iconID or DEFAULT_ICON)
				end
				button:SetShown(spellID ~= nil)
			end
		end
		frame:SetScript('OnShow', Fill)
		Fill()
		return frame
	end }
end

local function Search(anchor, text, Add)
	local spellID = BUI.Lookup.ParseSpellInput(text)
	if spellID then return Add(spellID) end
	local hits = BUI.Lookup.SearchSpells(text)
	if #hits == 1 then return Add(hits[1].id) end
	local menu = {}
	for _, hit in ipairs(hits) do
		menu[#menu + 1] = { text = hit.name, icon = hit.icon, callback = function() Add(hit.id) end }
	end
	if #menu == 0 then menu[1] = { text = 'Nothing found', disabled = true } end
	Controls.ContextMenu(menu, { anchor = anchor, width = RESULTS_WIDTH, window = Window() })
end
AuraLists.Search = Search

local function WrongKind(spellID, polarity)
	local helpful, harmful = C_Spell.IsSpellHelpful(spellID), C_Spell.IsSpellHarmful(spellID)
	if polarity == 'HARMFUL' then return helpful and not harmful end
	return harmful and not helpful
end

-- debuffs on you, most of them blizzard wont let us touch so say so
local function SearchOwnDebuffs(anchor, text, Add)
	local AB = BUI.AuraBlacklist
	local open, blocked, seen = {}, {}, {}
	local function Take(spellID)
		if seen[spellID] then return end
		seen[spellID] = true
		local list = AB.HidesOnFriendly(spellID, 'HARMFUL') and open or blocked
		list[#list + 1] = spellID
	end
	local needle = text:lower()
	for _, spellID in ipairs(AB.KnownDebuffs()) do
		local name = C_Spell.GetSpellName(spellID)
		if name and name:lower():find(needle, 1, true) then Take(spellID) end
	end
	for _, hit in ipairs(BUI.Lookup.SearchSpells(text)) do
		if not WrongKind(hit.id, 'HARMFUL') then Take(hit.id) end
	end

	local function Pick(group)
		for _, spellID in ipairs(group.ids) do Add(spellID) end
	end
	local groups = GroupByName(open)
	if #groups == 1 and #blocked == 0 then return Pick(groups[1]) end
	local menu = {}
	for _, group in ipairs(groups) do
		menu[#menu + 1] = { text = group.name, icon = group.icon, callback = function() Pick(group) end }
	end
	for _, group in ipairs(GroupByName(blocked)) do
		menu[#menu + 1] = { text = group.name, icon = group.icon, sub = 'Blocked', disabled = true }
	end
	if #menu == 0 then menu[1] = { text = 'Nothing found', disabled = true } end
	Controls.ContextMenu(menu, { anchor = anchor, width = RESULTS_WIDTH, window = Window() })
end

local function AddRow(ui, board, Add, Find)
	Find = Find or Search
	local row = board:AddRow('Add a spell', 'Name, ID or spell link, then press Enter', INPUT_WIDTH)
	local box
	box = ui.Input(row, INPUT_WIDTH, { placeholder = 'Search...', get = function() return '' end, set = function(text) Find(box, text, Add) end })
	box:SetPoint('RIGHT', -ui.ROW_INSET, 0)
end

local function SpellRow(board, icon, name, sub, tooltip, onRemove)
	return board:AddTools(name, sub, {
		{ slot = 'erase', icon = 'x', size = ERASE_SIZE, hover = 'danger', tooltip = tooltip, onClick = onRemove },
	}, nil, icon)
end

function AuraLists.Blacklist(ui, parent, width, page, options)
	local AB = BUI.AuraBlacklist
	local scope, polarity = options.scope, options.polarity
	local lockedTip, lockedNote = ENEMIES_ONLY_TIP, ', enemies only'
	if scope == 'frames' then lockedTip, lockedNote = SELF_LOCKED_TIP, ', still shows' end
	local board = ui.Board(parent, width, {
		stacked = true,
		compact = options.compact,
		title = options.title,
		description = options.description,
	})
	local function Changed()
		AB.RefreshConsumers(scope)
		if options.onChange then options.onChange() end
		page:RebuildCurrent()
	end
	local function Add(spellID)
		local set = AB.Set(scope, polarity)
		if set[spellID] then return end
		AB.UserAdd(scope, polarity, spellID)
		Changed()
	end
	AddRow(ui, board, Add, scope == 'frames' and polarity == 'HARMFUL' and SearchOwnDebuffs or nil)
	AB.RecordUnitAuras(scope, polarity)
	if AB.RecentEntries(scope, polarity)[1] then
		board:AddTools('Recently seen', 'Click one to blacklist it', { Strip(function() return AB.RecentEntries(scope, polarity) end, 'Click to blacklist', Add) })
	end

	local entries = GroupByName(AB.UserEntries(scope, polarity))
	local showsBuiltIns = AB.ShowsBuiltIns(scope, polarity)
	local active, disabled = {}, {}
	if showsBuiltIns then
		for _, entry in ipairs(AB.BuiltInEntries(polarity)) do
			if entry.hidden then active[#active + 1] = entry.id else disabled[#disabled + 1] = entry.id end
		end
		for _, group in ipairs(GroupByName(active)) do
			group.builtin = true
			entries[#entries + 1] = group
		end
		table.sort(entries, function(left, right) return left.name < right.name end)
	end
	for _, group in ipairs(entries) do
		local enemiesOnly = false
		for _, spellID in ipairs(group.ids) do
			if not AB.HidesOnFriendly(spellID, polarity) then enemiesOnly = true end
		end
		local name = #group.ids > 1 and (group.name .. ', ' .. #group.ids .. ' spells') or group.name
		local sub = 'Spell ' .. table.concat(group.ids, ', ')
		if group.builtin then sub = sub .. ', built in' end
		if enemiesOnly then sub = sub .. lockedNote end
		local row = SpellRow(board, group.icon, name, sub, group.builtin and 'Turn this built-in off' or 'Remove ' .. group.name, function()
			for _, spellID in ipairs(group.ids) do
				if group.builtin then AB.SetBuiltInHidden(polarity, spellID, false) else AB.UserRemove(scope, polarity, spellID) end
			end
			Changed()
		end)
		if enemiesOnly then
			row:EnableMouse(true)
			row:SetScript('OnEnter', function(self) Widget.ShowTip(self, lockedTip) end)
			row:SetScript('OnLeave', Widget.HideTip)
		end
	end
	if #entries == 0 then board:AddRow('Nothing blacklisted', 'Every aura shows') end
	if disabled[1] then
		local groups = GroupByName(disabled)
		local ids = {}
		for index, group in ipairs(groups) do ids[index] = group.ids[1] end
		board:AddTools('Built-ins turned off', 'Click one to turn it back on', { Strip(function() return ids end, 'Click to turn it back on', function(spellID)
			for _, group in ipairs(groups) do
				if group.ids[1] == spellID then
					for _, id in ipairs(group.ids) do AB.SetBuiltInHidden(polarity, id, true) end
				end
			end
			Changed()
		end) })
	end
	return board
end

-- two to a row
local function TypeRows(board, types)
	local AuraRules = BUI.AuraRules
	local left, right
	for index, id in ipairs(types.ids) do
		if index % 2 == 1 then left, right = board:AddHalves() end
		board:AddTools(AuraRules.Label(id), AuraRules.Description(id), {
			half = index % 2 == 1 and left or right,
			{ get = function() return types.picked[id] == true end, set = function(value) types.picked[id] = value or nil end },
		}, types.onChange)
	end
end

function AuraLists.Pinned(ui, parent, width, page, options)
	local board = ui.Board(parent, width, {
		stacked = true,
		compact = options.compact,
		title = options.title,
		description = options.description,
	})
	local list = options.get()
	local types = options.types
	local function NothingPicked() return next(list) == nil and not (types and next(types.picked)) end
	local function Changed()
		options.onChange()
		page:RebuildCurrent()
	end
	for _, key in ipairs(SWITCH_KEYS) do
		local switch = options[key]
		if switch and options.noRules then
			-- does nothing until something is picked, so it reads off till then
			board:AddTools(switch.label, switch.tip, {
				disabled = NothingPicked,
				{ get = function() return switch.get() and not NothingPicked() end, set = switch.set },
			}, options.onChange)
		elseif switch then
			board:AddSwitch(switch.label, switch.get, function(value)
				switch.set(value)
				options.onChange()
			end, switch.tip)
		end
	end
	if types then TypeRows(board, types) end
	local polarity = options.polarity
	AddRow(ui, board, function(spellID)
		if list[spellID] then return end
		list[spellID] = true
		Changed()
	end, options.onYou and SearchOwnDebuffs or nil)
	local items = BUI.SpellListItems(list)
	for _, item in ipairs(items) do
		local sub = 'Spell ' .. item.id
		if WrongKind(item.id, polarity) then sub = sub .. ', a ' .. OTHER_KIND[polarity] .. ', never shows here' end
		local row = SpellRow(board, item.icon or DEFAULT_ICON, item.name, sub, 'Unpin ' .. item.name, function()
			list[item.id] = nil
			Changed()
		end)
		if options.onYou and not BUI.AuraBlacklist.HidesOnFriendly(item.id, polarity) then
			row.icon:SetDesaturated(true)
			row.icon:SetAlpha(LOCKED_ALPHA)
			row:EnableMouse(true)
			row:SetScript('OnEnter', function(self) Widget.ShowTip(self, SELF_PIN_TIP) end)
			row:SetScript('OnLeave', Widget.HideTip)
		end
	end
	if #items == 0 then
		local hint = options.noRules and 'Pick something first, then the switch up top works' or 'Only the rules decide what shows'
		board:AddRow('Nothing pinned', hint)
	end
	return board
end

function AuraLists.ShareCell(board, label)
	local AB = BUI.AuraBlacklist
	board:AddSwitch(label, AB.IsShared, function(value)
		AB.SetShared(value)
		AB.RefreshConsumers()
		BUILib.Defer(function() BUI.PageEngine.RebuildAllPages() end)
	end, 'Both frame modules use one combined blacklist')
end

local ruleKit, ruleKitWindow

local function RuleKit()
	local window = Window()
	if ruleKitWindow ~= window then
		ruleKit, ruleKitWindow = BUILib.Layout.TableKit(window), window
	end
	return ruleKit
end

function BUI.AuraRuleEditor(parent, options)
	local AuraRules = BUI.AuraRules
	local button
	button = RuleKit().Button(parent, 'Priority rules', 'secondary', function()
		local rules = options.getRules()
		local Push = options.onChanged
		Controls.Popover({
			anchor = button, width = 320, height = 254, title = 'PRIORITY RULES, TOP WINS',
			bg = { Window():Color('input') }, border = { Window():Color('inputEdge') },
			build = function(panel)
				local list
				local function Fill()
					list:ClearItems()
					local hidden = rules.hidden
					for _, id in ipairs(rules) do
						local item = list:AddItem(AuraRules.Icon(id), AuraRules.Label(id), id, true, not (hidden and hidden[id]))
						item.data.tip = AuraRules.Description(id)
					end
				end
				local function SetHidden(id, hide)
					rules.hidden = rules.hidden or {}
					rules.hidden[id] = hide or nil
					if next(rules.hidden) == nil then rules.hidden = nil end
				end
				list = Controls.ItemList(panel, {
					width = panel.width,
					height = 176,
					onRemove = function(row)
						for ruleIndex = 1, #rules do
							if rules[ruleIndex] == row.id then table.remove(rules, ruleIndex); break end
						end
						SetHidden(row.id, false)
						Push()
					end,
					orderable = true,
					onReorder = function(data)
						for ruleIndex = #rules, 1, -1 do rules[ruleIndex] = nil end
						for dataIndex = 1, #data do rules[dataIndex] = data[dataIndex].id end
						Push()
					end,
					hideID = true,
					showCheckbox = true,
					onCheckboxChange = function(id, shown)
						SetHidden(id, not shown)
						Push()
					end,
				})
				list:SetPoint('TOPLEFT', 0, -34)
				Fill()
				local addDropdown = Controls.Dropdown(panel, AuraRules.DropdownItems(options.polarity, options.withoutSorts), nil, function(value)
					for ruleIndex = 1, #rules do
						if rules[ruleIndex] == value then return end
					end
					rules[#rules + 1] = value
					Fill()
					Push()
				end, 'Add a rule', panel.width)
				local addFrame = Widget.Unwrap(addDropdown)
				addFrame:ClearAllPoints()
				addFrame:SetPoint('TOPLEFT', 0, 0)
			end,
		})
	end)
	button:HookScript('OnEnter', function(self) Widget.ShowTip(self, RULES_TIP) end)
	button:HookScript('OnLeave', Widget.HideTip)
	return button
end

function AuraLists.Rules(options)
	return { build = function(parent) return Widget.Unwrap(BUI.AuraRuleEditor(parent, options)) end }
end
