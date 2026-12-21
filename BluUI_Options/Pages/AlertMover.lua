local BUI = BluUI

local POSITION_RANGE_X = 1500
local POSITION_RANGE_Y = 1000
local ANCHOR_MENU_WIDTH = 200

local function PositionTool(db, options)
	options = options or {}
	local fieldMap = options.fields or {}
	local function Field(standardKey)
		local key = fieldMap[standardKey] or standardKey
		return function() return db[key] end, function(value) db[key] = value end
	end
	local function Option(label, standardKey, extra)
		local option = { label = label }
		option.get, option.set = Field(standardKey)
		for name, value in pairs(extra or {}) do option[name] = value end
		return option
	end
	local Pixels = BUI.OptionsKit.Pixels
	local getAnchor = Field('anchorFrame')
	local function Anchored()
		local anchor = getAnchor()
		return anchor ~= nil and anchor ~= '' and not BUI.Anchor.IsMissing({ anchorFrame = anchor })
	end
	local function Free() return not Anchored() end
	local getCentered, getSide, getMode = Field('centerHorizontally'), Field('anchorPoint'), Field('horizontalMode')
	local function SideCentered() return BUI.Anchor.IsCenteredSide(getSide(), getMode()) end
	local function CenterLocked() return Anchored() and not SideCentered() end
	local function OffsetXLocked() return Free() or (not options.noCenter and getCentered() == true and SideCentered()) end
	local function FreeXLocked() return Anchored() or (not options.noCenter and getCentered() == true) end
	local frames = { { value = '', text = 'None, free on the screen' } }
	for _, frame in ipairs(options.frames or (options.selfTag and BUI.AnchorFramesExcept(options.selfTag)) or BUI.C.ANCHOR_FRAMES) do
		frames[#frames + 1] = { value = frame.tag, text = frame.desc }
	end
	local rangeX, rangeY = options.rangeX or POSITION_RANGE_X, options.rangeY or POSITION_RANGE_Y
	local rows = {
		Pixels(Option('Horizontal', 'posX', { min = -rangeX, max = rangeX, step = 1, disabled = FreeXLocked })),
		Pixels(Option('Vertical', 'posY', { min = -rangeY, max = rangeY, step = 1, disabled = Anchored })),
	}
	if not options.noCenter then
		local centered = Option('Center horizontally', 'centerHorizontally', { disabled = CenterLocked })
		local setCentered = centered.set
		local _, setX = Field('posX')
		centered.set = function(value)
			setCentered(value)
			if value then setX(0) end
		end
		rows[#rows + 1] = centered
	end
	if not options.noAnchor then
		rows[#rows + 1] = Option('Anchor to', 'anchorFrame', { entries = frames, width = ANCHOR_MENU_WIDTH, separator = true })
		rows[#rows + 1] = Option('Anchor side', 'anchorPoint', { entries = BUI.C.ANCHOR_PLACEMENT_OPTIONS, width = ANCHOR_MENU_WIDTH, disabled = Free })
		rows[#rows + 1] = Pixels(Option('Anchor offset X', 'anchorOffsetX', { min = -rangeX, max = rangeX, step = 1, disabled = OffsetXLocked }))
		rows[#rows + 1] = Pixels(Option('Anchor offset Y', 'anchorOffsetY', { min = -rangeY, max = rangeY, step = 1, disabled = Free }))
	end
	if options.matchWidth then rows[#rows + 1] = Option('Match anchor width', 'matchAnchorWidth', { disabled = Free }) end
	if options.matchHeight then rows[#rows + 1] = Option('Match anchor height', 'matchAnchorHeight', { disabled = Free }) end
	return { icon = 'location', tooltip = options.noAnchor and 'Position' or 'Position and anchor', title = 'Position', options = rows }
end

BUI.PositionTool = PositionTool

local GRID_ROW_HEIGHT = 40
local RESET_SLOT = 'reset'
local RESET_LABEL = 'Defaults'
local LINK_HEIGHT = 16
local LINK_GAP = 8
local SWITCH_LINK_ROOM = 44
local REPAINT_DELAY = 0.15

local RepaintSoon = BUI.Dispatcher.NewDelayed(function() BUI.PageEngine.window:Repaint() end, REPAINT_DELAY)

local factoryOf = setmetatable({}, { __mode = 'k' })

local function SetFactory(live, factory)
	factoryOf[live] = factory
	for key, value in pairs(factory) do
		local child = live[key]
		if type(value) == 'table' and type(child) == 'table' and not factoryOf[child] then SetFactory(child, value) end
	end
end

local function FactoryOf(db)
	if factoryOf[db] == nil then
		SetFactory(BUI.GetDB(), BUI.ExportImport.FactoryProfile())
		if factoryOf[db] == nil then factoryOf[db] = false end
	end
	return factoryOf[db] or nil
end

local function ResetTool(ui, tooltip, isChanged, reset)
	return { slot = 'icon', reset = true, build = function(parent)
		local button = ui.IconButton(parent, 'reset', tooltip, reset, 'text', nil, 'accent')
		ui.Bind(button, function() button:SetShown(isChanged()) end)
		return button
	end }
end

local function ShippedRead(read)
	local shipped = BUI.ExportImport.FactoryProfile()
	local liveGetDB = BUI.GetDB
	BUI.GetDB = function() return shipped end
	local ok, first, second, third, fourth = pcall(read)
	BUI.GetDB = liveGetDB
	if ok then return first, second, third, fourth end
end

local function ReadsShipped(option)
	if option.default or option.noReset or not option.get or not option.set then return end
	local get = option.get
	option.default = function() return ShippedRead(get) end
end

local function ResetEntries(tools, readShipped)
	local entries = {}
	for _, tool in ipairs(tools) do
		for _, option in ipairs(tool.options or { tool }) do
			if readShipped then ReadsShipped(option) end
			if option.default and not option.noReset then entries[#entries + 1] = option end
		end
	end
	return entries
end

local function EntriesChanged(entries)
	for _, option in ipairs(entries) do
		local d1, d2, d3, d4 = option.default()
		if d1 ~= nil then
			local a1, a2, a3, a4 = option.get()
			if a1 ~= d1 or a2 ~= d2 or a3 ~= d3 or a4 ~= d4 then return true end
		end
	end
	return false
end

local function RestoreEntries(entries, after)
	for _, option in ipairs(entries) do
		local d1, d2, d3, d4 = option.default()
		if d1 ~= nil then option.set(d1, d2, d3, d4) end
	end
	if after then after() end
end

local function RowReset(ui, tools, after, slot)
	for _, tool in ipairs(tools) do
		if tool.reset then return tools end
	end
	local entries = ResetEntries(tools)
	if #entries == 0 then return tools end
	local reset = ResetTool(ui, 'Changed from the factory default, click to restore it', function() return EntriesChanged(entries) end, function()
		RestoreEntries(entries, after)
		BUI.PageEngine.window:Repaint()
	end)
	reset.slot = slot
	tools[#tools + 1] = reset
	return tools
end

local function ResetRows(ui, section, slot)
	local AddTools, AddDragTools = section.AddTools, section.AddDragTools
	function section:AddTools(name, sub, tools, after, icon)
		return AddTools(self, name, sub, RowReset(ui, tools, after, slot), after, icon)
	end
	if AddDragTools then
		function section:AddDragTools(label, sub, icon, tools, after, group)
			return AddDragTools(self, label, sub, icon, RowReset(ui, tools, after, slot), after, group)
		end
	end
	return section
end


local function ResetLink(ui, parent, text, onClick, isShown, place)
	local link = CreateFrame('Button', nil, parent)
	link:SetHeight(LINK_HEIGHT)
	local label = ui.Text(link, text, 11, 'accent')
	label:SetPoint('LEFT')
	function link.Refresh()
		link:SetWidth(math.ceil(label:GetStringWidth()))
		link:SetShown(isShown())
		if place then place(link) end
	end
	ui.Bind(link, link.Refresh)
	link:SetScript('OnEnter', function() BUI.PageEngine.window:Paint(label, 'text') end)
	link:SetScript('OnLeave', function() BUI.PageEngine.window:Paint(label, 'accent') end)
	link:SetScript('OnClick', onClick)
	return link
end

local function ResetLinkBoard(ui, board, allText, readShipped)
	if board.resetLinks then return board end
	board.resetLinks = true
	local rows = {}
	local allLink

	local function RefreshLinks()
		for _, row in ipairs(rows) do row.link.Refresh() end
		if allLink then allLink.Refresh() end
	end
	local function AnyChanged()
		for _, row in ipairs(rows) do
			if EntriesChanged(row.entries) then return true end
		end
		return false
	end
	local function ResetAll()
		for _, row in ipairs(rows) do RestoreEntries(row.entries, row.after) end
		BUI.PageEngine.window:Repaint()
	end

	local function CanResetAll()
		return allText ~= nil and board.stacked and #board.buttons == 0
	end

	local function TrackRow(entries, after, Reset, IsChanged, label)
		local function BesideLabel(link)
			link:ClearAllPoints()
			link:SetPoint('LEFT', label, 'LEFT', math.ceil(label:GetUnboundedStringWidth()) + LINK_GAP, 0)
		end
		rows[#rows + 1] = { entries = entries, after = after, link = ResetLink(ui, label:GetParent(), 'Reset', Reset, IsChanged, BesideLabel) }
		if #rows == 2 and CanResetAll() then
			allLink = ResetLink(ui, board.frame, allText, ResetAll, AnyChanged)
			allLink:SetPoint('TOPRIGHT', board.frame, 'TOPRIGHT', 0, -ui.STACK_TITLE_TOP)
		end
	end

	local function WithLinks(build, tools, after)
		for _, tool in ipairs(tools) do
			if tool.reset then return build(after) end
		end
		local entries = ResetEntries(tools, readShipped)
		if #entries == 0 then return build(after) end

		local function IsChanged()
			return EntriesChanged(entries)
		end
		local function Reset()
			RestoreEntries(entries, after)
			BUI.PageEngine.window:Repaint()
		end
		local function AfterChange()
			if after then after() end
			RefreshLinks()
			RepaintSoon()
		end
		for _, tool in ipairs(tools) do
			if tool.options then
				tool.options[#tool.options + 1] = { label = RESET_LABEL, text = 'Reset', onClick = Reset, separator = true, disabled = function() return not IsChanged() end }
			end
		end

		local row, title, subtitle = build(AfterChange)
		TrackRow(entries, after, Reset, IsChanged, title)
		return row, title, subtitle
	end

	local AddSwitch = board.AddSwitch
	if readShipped and AddSwitch then
		function board:AddSwitch(label, get, set, tip, room)
			local entries = ResetEntries({ { get = get, set = set } }, true)
			if #entries == 0 then return AddSwitch(self, label, get, set, tip, room) end
			local function IsChanged()
				return EntriesChanged(entries)
			end
			local function Reset()
				RestoreEntries(entries)
				BUI.PageEngine.window:Repaint()
			end
			local function SetAndRefresh(value)
				set(value)
				RefreshLinks()
			end
			local switch, cell = AddSwitch(self, label, get, SetAndRefresh, tip, (room or 0) + SWITCH_LINK_ROOM)
			TrackRow(entries, nil, Reset, IsChanged, cell.label)
			return switch, cell
		end
	end

	local AddTools, AddDragTools = board.AddTools, board.AddDragTools
	function board:AddTools(name, sub, tools, after, icon)
		return WithLinks(function(change) return AddTools(self, name, sub, tools, change, icon) end, tools, after)
	end
	if AddDragTools then
		function board:AddDragTools(label, sub, icon, tools, after, group)
			return WithLinks(function(change) return AddDragTools(self, label, sub, icon, tools, change, group) end, tools, after)
		end
	end
	return board
end

local function ResetBoard(ui, board)
	return ResetLinkBoard(ui, board, 'Reset all')
end

local function FullResetBoard(ui, board)
	return ResetLinkBoard(ui, board, 'Reset all', true)
end

local function ToolGrid(ui, parent, width, title, description, columns)
	local fixed = 0
	for _, column in ipairs(columns) do fixed = fixed + (column[3] or 0) end
	local specs = {}
	for index, column in ipairs(columns) do
		specs[index] = { title = column[1], slot = column[2], width = column[3] or (width - fixed), align = column[4] }
	end
	local grid = ui.Grid(parent, width, { title = title, description = description, rowHeight = GRID_ROW_HEIGHT, columns = specs })
	return ResetRows(ui, grid, RESET_SLOT)
end

BUI.FactoryOf = FactoryOf
BUI.SetFactory = SetFactory
BUI.ResetTool = ResetTool
BUI.ResetBoard = ResetBoard
BUI.ResetLink = ResetLink
BUI.ResetLinkBoard = ResetLinkBoard
BUI.FullResetBoard = FullResetBoard
BUI.ShippedRead = ShippedRead
BUI.ToolGrid = ToolGrid
