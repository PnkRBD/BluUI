local BUILib = LibStub('BUILib')
local Layout = BUILib.Layout
local Modals = BUILib.Modals

local TINTS = {
	{ 0.35, 0.6, 1 },
	{ 0.4, 0.9, 0.5 },
	{ 1, 0.65, 0.25 },
	{ 0.8, 0.45, 1 },
	{ 1, 0.4, 0.5 },
	{ 0.3, 0.85, 0.85 },
	{ 0.95, 0.85, 0.3 },
}

local function Tint(index)
	return CopyTable(TINTS[(index - 1) % #TINTS + 1])
end

local function GroupCount(layout)
	local count = 0
	for _, node in ipairs(layout.nodes) do
		if type(node) == 'table' then count = count + 1 end
	end
	return count
end

-- the saved list can still name things that are gone
local function Members(group, items)
	local members = {}
	for _, id in ipairs(group.members) do table.insert(members, items[id]) end
	return members
end

local function MemberText(group, items, noun)
	local count = #Members(group, items)
	if count == 0 then return 'Empty' end
	return count .. ' ' .. noun[count == 1 and 1 or 2]
end

local function DeleteMessage(group, count, noun)
	if count == 1 then
		return ('Delete "%s"? Its %s stays where it is, just out of the group.'):format(group.name, noun[1])
	end
	return ('Delete "%s"? Its %d %s stay where they are, just out of the group.'):format(group.name, count, noun[2])
end

local function GroupSwitch(group, items)
	return {
		get = function()
			local members = Members(group, items)
			for _, item in ipairs(members) do
				if not item.switch.get() then return false end
			end
			return #members > 0
		end,
		set = function(value)
			for _, item in ipairs(Members(group, items)) do
				if item.switch.get() ~= value then
					item.switch.set(value)
					item.after()
				end
			end
		end,
	}
end

-- anything the saved list doesn't know yet goes at the end
local function Arrange(layout, items, order)
	local entries, placed = {}, {}
	local function Place(id, group)
		if not items[id] or placed[id] then return end

		placed[id] = true
		table.insert(entries, { item = items[id], group = group })
	end

	for _, node in ipairs(layout.nodes) do
		if type(node) == 'table' then
			table.insert(entries, { header = node })
			for _, id in ipairs(node.members) do Place(id, node) end
		else
			Place(node)
		end
	end
	for _, item in ipairs(order) do Place(item.id) end
	return entries
end

local function Save(layout, rows, nodeOf)
	local nodes = {}
	for _, row in ipairs(rows) do
		local node = nodeOf[row]
		if row.dragHeader then node.members = {} end
		table.insert(row.dragGroup and nodeOf[row.dragGroup].members or nodes, node)
	end
	layout.nodes = nodes
end

-- the new group takes the spot of the row that got dropped on
local function Pair(layout, id, joiningID)
	local number = GroupCount(layout) + 1
	local nodes = {}
	for _, node in ipairs(layout.nodes) do
		if type(node) == 'table' then tDeleteItem(node.members, joiningID) end
		if node == id then
			table.insert(nodes, { name = 'Group ' .. number, members = { id, joiningID }, tint = Tint(number) })
		elseif node ~= joiningID then
			table.insert(nodes, node)
		end
	end
	layout.nodes = nodes
end

local function Ungroup(layout, group)
	local nodes = {}
	for _, node in ipairs(layout.nodes) do
		if node == group then
			tAppendAll(nodes, group.members)
		else
			table.insert(nodes, node)
		end
	end
	layout.nodes = nodes
end

local function RowTools(item)
	local tools = CopyTable(item.tools, true)
	table.insert(tools, item.switch)
	return tools
end

local function HeaderTools(group, groupSwitch, Delete)
	return {
		{
			kind = 'swatch', label = 'Color', tooltip = 'Group color', slot = 'position',
			get = function() return unpack(group.tint) end,
			set = function(red, green, blue) group.tint = { red, green, blue } end,
		},
		{ icon = 'pencil', tooltip = 'Rename', title = 'Group', slot = 'settings', options = {
			{
				label = 'Name', kind = 'input', placeholder = 'Group name',
				get = function() return group.name end,
				set = function(text)
					if text ~= '' then group.name = text end
				end,
			},
		} },
		{ icon = 'x', size = Layout.ERASE_SIZE, tooltip = 'Delete the group', hover = 'danger', slot = 'toggle', onClick = Delete },
		groupSwitch,
	}
end

Layout.ExtendKit(function(kit, window)
	local function Repaint() window:Repaint() end

	local function DeleteGroup(spec, items, group)
		local function Delete()
			Ungroup(spec.layout, group)
			spec.rebuild()
		end

		local count = #Members(group, items)
		if count == 0 then return Delete() end

		Modals.Confirm({
			parent = window.frame,
			title = 'Delete ' .. group.name,
			message = DeleteMessage(group, count, spec.noun),
			confirmText = 'Delete', cancelText = 'Cancel',
			onConfirm = Delete,
		})
	end

	local function AddHeader(board, spec, items, group)
		local function Fold()
			group.collapsed = not group.collapsed or nil
			spec.resize()
		end

		local tools = HeaderTools(group, GroupSwitch(group, items), function() DeleteGroup(spec, items, group) end)
		local row, title, count = board:AddDragHeader(group.name, MemberText(group, items, spec.noun), tools, Repaint,
			function() return group.collapsed == true end, Fold, function() return unpack(group.tint) end)
		kit.Bind(title, function() title:SetText(group.name) end)
		kit.Bind(count, function() count:SetText(MemberText(group, items, spec.noun)) end)
		return row
	end

	-- a list you drag into order, dropping one row on another makes a group
	function kit.GroupBoard(parent, width, spec)
		local layout = spec.layout
		local board = kit.Board(parent, width, { title = spec.title, description = spec.description })
		local items, nodeOf, headers = {}, {}, {}
		for _, item in ipairs(spec.items) do items[item.id] = item end

		local function Drop()
			Save(layout, board.drag.rows, nodeOf)
			spec.resize()
			window:Repaint()
		end

		board:DragList(spec.resize, Drop, {
			tint = function() return unpack(Tint(GroupCount(layout) + 1)) end,
			join = function(row, joining)
				Save(layout, board.drag.rows, nodeOf)
				Pair(layout, nodeOf[row], nodeOf[joining])
				spec.rebuild()
			end,
		})

		local groupCount = 0
		for _, entry in ipairs(Arrange(layout, items, spec.items)) do
			local group, item = entry.header, entry.item
			if group then
				groupCount = groupCount + 1
				group.tint = group.tint or Tint(groupCount)
				headers[group] = AddHeader(board, spec, items, group)
				nodeOf[headers[group]] = group
			else
				local row = board:AddDragTools(item.name, item.sub, item.icon, RowTools(item), item.after, headers[entry.group])
				nodeOf[row] = item.id
			end
		end
		return board
	end
end)
