local BUI = BluUI

local RANGE = { x = 1500, y = 1000 }
local ANCHOR_MENU_WIDTH = 200
local LINK = { height = 16, gap = 8, switchRoom = 44 }

local function AnchorEntries(options)
	local frames = options.frames or options.selfTag and BUI.AnchorFramesExcept(options.selfTag) or BUI.C.ANCHOR_FRAMES
	local entries = { { value = '', text = 'None, free on the screen' } }
	for _, frame in ipairs(frames) do table.insert(entries, { value = frame.tag, text = frame.desc }) end
	return entries
end

-- fields is for settings that saved it under another name
function BUI.PositionTool(db, options)
	options = options or {}
	local fields = options.fields or {}
	local rangeX, rangeY = options.rangeX or RANGE.x, options.rangeY or RANGE.y

	local function Read(name)
		return db[fields[name] or name]
	end

	local function IsAnchored()
		local anchor = Read('anchorFrame')
		return anchor ~= nil and anchor ~= '' and not BUI.Anchor.IsMissing({ anchorFrame = anchor })
	end

	local function IsFree()
		return not IsAnchored()
	end

	local function IsCentered()
		return not options.noCenter and Read('centerHorizontally') == true
	end

	local function IsSideCentered()
		return BUI.Anchor.IsCenteredSide(Read('anchorPoint'), Read('horizontalMode'))
	end

	local rows = {}
	local function Add(label, name, extra)
		local key = fields[name] or name
		local option = Mixin({
			label = label,
			get = function() return db[key] end,
			set = function(value)
				db[key] = value
				if options.onChange then options.onChange() end
			end,
		}, extra)
		table.insert(rows, option)
		return option
	end

	local function AddOffset(label, name, range, disabled)
		BUI.OptionsKit.Pixels(Add(label, name, { min = -range, max = range, step = 1, disabled = disabled }))
	end

	AddOffset('Horizontal', 'posX', rangeX, function() return IsAnchored() or IsCentered() end)
	AddOffset('Vertical', 'posY', rangeY, IsAnchored)
	if not options.noCenter then
		local center = Add('Center horizontally', 'centerHorizontally', { disabled = function() return IsAnchored() and not IsSideCentered() end })
		local SetCentered = center.set
		center.set = function(value)
			SetCentered(value)
			if value then db[fields.posX or 'posX'] = 0 end
		end
	end
	if not options.noAnchor then
		Add('Anchor to', 'anchorFrame', { entries = AnchorEntries(options), width = ANCHOR_MENU_WIDTH, separator = true })
		Add('Anchor side', 'anchorPoint', { entries = BUI.C.ANCHOR_PLACEMENT_OPTIONS, width = ANCHOR_MENU_WIDTH, disabled = IsFree })
		AddOffset('Anchor horizontal', 'anchorOffsetX', rangeX, function() return IsFree() or IsCentered() and IsSideCentered() end)
		AddOffset('Anchor vertical', 'anchorOffsetY', rangeY, IsFree)
	end
	if options.matchWidth then Add('Match anchor width', 'matchAnchorWidth', { disabled = IsFree }) end
	if options.matchHeight then Add('Match anchor height', 'matchAnchorHeight', { disabled = IsFree }) end
	return BUI.OptionsKit.Position(rows)
end

-- which shipped table belongs to which saved one, false when there isn't any.
-- copying from another profile puts new ones inside old ones, so it always goes all the way down
local factoryOf = setmetatable({}, { __mode = 'k' })

function BUI.SetFactory(live, factory)
	factoryOf[live] = factory
	for key, value in pairs(factory) do
		local child = live[key]
		if type(value) == 'table' and type(child) == 'table' then BUI.SetFactory(child, factoryOf[child] or value) end
	end
end

function BUI.FactoryOf(db)
	if factoryOf[db] == nil then
		BUI.SetFactory(BUI.GetDB(), BUI.ExportImport.FactoryProfile())
		factoryOf[db] = factoryOf[db] or false
	end
	return factoryOf[db] or nil
end

-- runs the getter with the shipped profile in place of yours
function BUI.ShippedRead(read)
	local GetDB = BUI.GetDB
	local shipped = BUI.ExportImport.FactoryProfile()
	BUI.GetDB = function() return shipped end
	local isFine, first, second, third, fourth = pcall(read)
	BUI.GetDB = GetDB
	if isFine then return first, second, third, fourth end
end

local function Repaint()
	BUI.PageEngine.window:Repaint()
end

local RepaintSoon = BUI.Dispatcher.NewDelayed(Repaint, 0.15)

local function HasOwnReset(tools)
	for _, tool in ipairs(tools) do
		if tool.reset then return true end
	end
	return false
end

local function ResettableOptions(tools, readShipped)
	local resettable = {}
	for _, tool in ipairs(tools) do
		for _, option in ipairs(tool.options or { tool }) do
			local Get = option.get
			if readShipped and not option.default and Get and option.set then
				option.default = function() return BUI.ShippedRead(Get) end
			end
			if option.default and not option.noReset then table.insert(resettable, option) end
		end
	end
	return resettable
end

-- a color is four values, everything else only has the first
local function IsChanged(option)
	local shipped, shippedGreen, shippedBlue, shippedAlpha = option.default()
	if shipped == nil then return false end

	local value, green, blue, alpha = option.get()
	return value ~= shipped or green ~= shippedGreen or blue ~= shippedBlue or alpha ~= shippedAlpha
end

local function AnyChanged(options)
	for _, option in ipairs(options) do
		if IsChanged(option) then return true end
	end
	return false
end

local function Restore(options, after)
	for _, option in ipairs(options) do
		local shipped, green, blue, alpha = option.default()
		if shipped ~= nil then option.set(shipped, green, blue, alpha) end
	end
	if after then after() end
end

local function DefaultsRow(onClick)
	return { label = 'Defaults', text = 'Reset', onClick = onClick, separator = true }
end

-- for a box that isn't on a row, those get theirs from the board
function BUI.AddDefaults(box, after)
	local options = ResettableOptions({ box })
	table.insert(box.options, DefaultsRow(function()
		Restore(options, after)
		Repaint()
	end))
end

function BUI.ResetTool(ui, tooltip, isChanged, reset)
	return { slot = 'icon', reset = true, build = function(parent)
		local button = ui.IconButton(parent, 'reset', tooltip, reset, 'text', nil, 'accent')
		ui.Bind(button, function() button:SetShown(isChanged()) end)
		return button
	end }
end

function BUI.ResetLink(ui, parent, text, onClick, isShown, place)
	local link = CreateFrame('Button', nil, parent)
	link:SetHeight(LINK.height)
	local label = ui.Text(link, text, 11, 'reset')
	label:SetPoint('LEFT')
	function link.Refresh()
		link:SetWidth(math.ceil(label:GetStringWidth()))
		link:SetShown(isShown())
		if place then place(link) end
	end
	ui.Bind(link, link.Refresh)
	link:SetScript('OnEnter', function() BUI.PageEngine.window:Paint(label, 'text') end)
	link:SetScript('OnLeave', function() BUI.PageEngine.window:Paint(label, 'reset') end)
	link:SetScript('OnClick', onClick)
	return link
end

local ResetLinks = {}
ResetLinks.__index = ResetLinks

function ResetLinks:Refresh()
	for _, row in ipairs(self.rows) do row.link.Refresh() end
	if self.allLink then self.allLink.Refresh() end
end

function ResetLinks:AddAllLink()
	local rows = self.rows
	self.allLink = BUI.ResetLink(self.ui, self.board.frame, self.allText, function()
		for _, row in ipairs(rows) do Restore(row.options, row.after) end
		Repaint()
	end, function()
		for _, row in ipairs(rows) do
			if AnyChanged(row.options) then return true end
		end
		return false
	end)
	self.board:AddTitleLink(self.allLink)
end

function ResetLinks:Add(label, options, after, Reset)
	local link = BUI.ResetLink(self.ui, label:GetParent(), 'Reset', Reset, function() return AnyChanged(options) end, function(button)
		button:ClearAllPoints()
		button:SetPoint('LEFT', label, 'LEFT', math.ceil(label:GetUnboundedStringWidth()) + LINK.gap, 0)
	end)
	table.insert(self.rows, { options = options, after = after, link = link })
	-- one row doesn't need a link for all of them
	if #self.rows == 2 and #self.board.buttons == 0 then self:AddAllLink() end
end

function ResetLinks:AddTools(tools, after, AddRow)
	if HasOwnReset(tools) then return AddRow(after) end
	local options = ResettableOptions(tools, self.readShipped)
	if #options == 0 then return AddRow(after) end

	local function Reset()
		Restore(options, after)
		Repaint()
	end
	for _, tool in ipairs(tools) do
		if tool.options then table.insert(tool.options, DefaultsRow(Reset)) end
	end

	local row, title, subtitle = AddRow(function()
		if after then after() end
		self:Refresh()
		RepaintSoon()
	end)
	self:Add(title, options, after, Reset)
	return row, title, subtitle
end

-- readShipped is for options without a default of their own
function BUI.ResetLinkBoard(ui, board, allText, readShipped)
	local links = setmetatable({ ui = ui, board = board, allText = allText, readShipped = readShipped, rows = {} }, ResetLinks)
	local AddTools, AddDragTools, AddSwitch = board.AddTools, board.AddDragTools, board.AddSwitch

	function board:AddTools(name, sub, tools, after, icon)
		return links:AddTools(tools, after, function(change) return AddTools(self, name, sub, tools, change, icon) end)
	end

	function board:AddDragTools(label, sub, icon, tools, after, group)
		return links:AddTools(tools, after, function(change) return AddDragTools(self, label, sub, icon, tools, change, group) end)
	end

	if not readShipped then return board end

	function board:AddSwitch(label, get, set, tip, room)
		local switch, cell = AddSwitch(self, label, get, function(value)
			set(value)
			links:Refresh()
		end, tip, (room or 0) + LINK.switchRoom)
		local options = ResettableOptions({ { get = get, set = set } }, true)
		links:Add(cell.label, options, nil, function()
			Restore(options)
			Repaint()
		end)
		return switch, cell
	end
	return board
end

function BUI.ResetBoard(ui, board)
	return BUI.ResetLinkBoard(ui, board, 'Reset all')
end

function BUI.FullResetBoard(ui, board)
	return BUI.ResetLinkBoard(ui, board, 'Reset all', true)
end

-- columns are title, slot, width and align. one without a width takes what's left
function BUI.ToolGrid(ui, parent, width, title, description, columns)
	local taken = 0
	for _, column in ipairs(columns) do taken = taken + (column[3] or 0) end
	local specs = {}
	for index, column in ipairs(columns) do
		local columnTitle, slot, columnWidth, align = unpack(column, 1, 4)
		specs[index] = { title = columnTitle, slot = slot, width = columnWidth or width - taken, align = align }
	end

	local grid = ui.Grid(parent, width, { title = title, description = description, rowHeight = 40, columns = specs })
	local AddTools = grid.AddTools
	function grid:AddTools(name, sub, tools, after)
		local options = HasOwnReset(tools) and {} or ResettableOptions(tools)
		if #options > 0 then
			local reset = BUI.ResetTool(ui, 'Changed from the factory default, click to restore it', function() return AnyChanged(options) end, function()
				Restore(options, after)
				Repaint()
			end)
			reset.slot = 'reset'
			table.insert(tools, reset)
		end
		return AddTools(self, name, sub, tools, after)
	end
	return grid
end
