local BUILib = LibStub('BUILib')
local Layout = BUILib.Layout
local Widget = BUILib.Widget

local GROUP = { gap = 14, caption = 20 }
local ITEM = { height = 28, gap = 2, inset = 14, icon = 13, labelX = 38, countWidth = 56, bar = 2, restAlpha = 0.7 }
-- the pencil and the x on a line, and the box you type a new name in
local TOOLS = { size = 20, inset = 4 }
local FIELD = { height = 24, overlap = 10 }
local UNDER = { x = 52, icon = 9, iconRoom = 17 }
local STEP = { height = 50, disc = 24, labelX = 42 }

local function Value(setting)
	if type(setting) == 'function' then return setting() end
	return setting
end

local function AddItemIcon(kit, button, item)
	if item.texture then
		button.texture = button:CreateTexture(nil, 'ARTWORK')
		button.texture:SetTexture(item.texture)
		button.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		button.texture:SetSize(ITEM.icon, ITEM.icon)
		button.texture:SetPoint('LEFT', ITEM.inset, 0)
	elseif item.icon then
		button.icon = kit.Glyph(button, item.icon, item.under and UNDER.icon or ITEM.icon, 'muted')
		button.icon:SetPoint('LEFT', item.under and UNDER.x or ITEM.inset, 0)
	end
end

local function LabelX(item, hasIcons)
	if item.under then return item.icon and UNDER.x + UNDER.iconRoom or UNDER.x end
	return hasIcons and ITEM.labelX or ITEM.inset
end

local function NameField(rail, kit, button, item, x)
	local left = x - FIELD.overlap
	local field = kit.Input(button, rail.width - left - TOOLS.inset, {
		square = true, get = function() return Value(item.label) end, set = item.onRename,
	})
	field:SetPoint('LEFT', left, 0)
	field:SetHeight(FIELD.height)
	field:Hide()

	-- the game keeps you typing until something else wants the keyboard
	field:SetScript('OnShow', function() field:RegisterEvent('GLOBAL_MOUSE_DOWN') end)
	field:SetScript('OnHide', function() field:UnregisterEvent('GLOBAL_MOUSE_DOWN') end)
	field:SetScript('OnEvent', function()
		if not field:IsMouseOver() then field.edit:ClearFocus() end
	end)
	return field
end

-- on the line you have open, and on the one you point at
local function AddLineTools(rail, kit, button, item, label, x)
	local field = NameField(rail, kit, button, item, x)
	local rename, erase

	local function ShowTools()
		local isNaming = field:IsShown()
		local hasTools = not isNaming and (rail:IsSelected(item) or button:IsMouseOver())
		rename:SetShown(hasTools)
		erase:SetShown(hasTools)
		label:SetShown(not isNaming)
		label:SetWidth(rail.width - x - (hasTools and TOOLS.size * 2 + TOOLS.inset or ITEM.inset))
	end

	rename = kit.IconButton(button, 'pencil', 'Rename', function()
		field.edit:SetText(Value(item.label))
		field:Show()
		field.edit:SetFocus()
		field.edit:HighlightText()
		ShowTools()
	end)
	erase = kit.IconButton(button, 'x', 'Delete', item.onDelete, 'danger')
	erase:SetPoint('RIGHT', -TOOLS.inset, 0)
	rename:SetPoint('RIGHT', erase, 'LEFT')
	field.edit:HookScript('OnEditFocusLost', function()
		field:Hide()
		ShowTools()
	end)

	button:HookScript('OnEnter', ShowTools)
	button:HookScript('OnLeave', ShowTools)
	-- the line thinks you left when you're on one of its icons
	for _, tool in ipairs({ rename, erase }) do
		tool:SetWidth(TOOLS.size)
		tool:HookScript('OnEnter', function() button:GetScript('OnEnter')(button) end)
		tool:HookScript('OnLeave', function() button:GetScript('OnLeave')(button) end)
	end
	return ShowTools
end

local function ItemButton(rail, kit, item, hasIcons)
	local window = rail.window
	local button = CreateFrame('Button', nil, rail.frame)
	button:SetSize(rail.width, ITEM.height)
	local fill = window:Fill(button, 'panel')
	fill:SetAllPoints()
	local bar = window:Fill(button, 'accent', 'BACKGROUND', 2)
	bar:SetPoint('TOPLEFT')
	bar:SetPoint('BOTTOMLEFT')
	bar:SetWidth(ITEM.bar)
	kit.Hover(button)
	AddItemIcon(kit, button, item)

	local x = LabelX(item, hasIcons)
	local label = kit.Text(button, '', 12, 'muted', nil, 'title')
	label:SetPoint('LEFT', x, 0)
	label:SetWidth(rail.width - x - (item.count and ITEM.countWidth or ITEM.inset))
	label:SetWordWrap(false)
	local count = kit.Text(button, '', 11, 'faint')
	count:SetPoint('RIGHT', -ITEM.inset, 0)
	local ShowTools = item.onRename and AddLineTools(rail, kit, button, item, label, x)

	function button.Refresh()
		local isSelected = rail:IsSelected(item)
		-- a header's own lines get the highlight instead
		fill:SetShown(isSelected and not item.header)
		bar:SetShown(isSelected and not item.header and not item.under)

		local role = isSelected and 'text' or Value(item.faint) and 'faint' or 'muted'
		label:SetText(Value(item.label))
		window:Paint(label, role)
		if button.icon then window:Paint(button.icon, role) end
		if button.texture then
			button.texture:SetDesaturated(not isSelected)
			button.texture:SetAlpha(isSelected and 1 or ITEM.restAlpha)
		end
		count:SetText(Value(item.count) or '')
		if ShowTools then ShowTools() end
	end

	return button
end

local function StepButton(rail, kit, item, number)
	local window = rail.window
	local button = CreateFrame('Button', nil, rail.frame)
	button:SetSize(rail.width, STEP.height)
	kit.Hover(button)

	button.disc = kit.Disc(button, STEP.disc, 'secondary', 'ARTWORK', 1)
	button.disc:SetPoint('LEFT', ITEM.inset, 0)
	local digit = kit.Text(button, number, 11, 'secondaryText')
	digit:SetPoint('CENTER', button.disc)
	local check = kit.Glyph(button, 'check', 11, 'onAccent', 'OVERLAY')
	check:SetPoint('CENTER', button.disc)

	local label = kit.Text(button, item.label, 12, 'muted', nil, 'title')
	label:SetPoint('TOPLEFT', STEP.labelX, -9)
	kit.Text(button, item.sub, 11, 'faint'):SetPoint('TOPLEFT', STEP.labelX, -26)

	function button.Refresh()
		local isCurrent = item == rail.current
		local isDone = not isCurrent and rail.spec.isDone(item)
		window:Paint(button.disc, (isCurrent or isDone) and 'accent' or 'secondary')
		window:Paint(digit, isCurrent and 'onAccent' or 'secondaryText')
		digit:SetShown(not isDone)
		check:SetShown(isDone)
		window:Paint(label, isCurrent and 'text' or isDone and 'muted' or 'faint')
	end

	return button
end

local Rail = {}
Rail.__index = Rail

function Rail:IsSelected(item)
	if not item.under then return item == self.current end
	return self.current ~= nil and self.current.id == item.under and item.isOn ~= nil and item.isOn()
end

function Rail:Click(item)
	-- no skipping ahead in the setup
	if self.steps and item ~= self.current and not self.spec.isDone(item) then return end

	if item.onClick then
		item.onClick()
	else
		self.spec.onSelect(item)
	end
end

function Rail:Place()
	local y = 0
	for _, group in ipairs(self.groups) do
		if group.line then
			group.line:SetPoint('TOPLEFT', 0, -y)
			y = y + GROUP.gap
		end
		if group.caption then
			group.caption:SetPoint('TOPLEFT', ITEM.inset, -(y + 4))
			y = y + GROUP.caption
		end
		for _, entry in ipairs(group) do
			local isShown = not entry.item.shown or entry.item.shown()
			entry.button:SetShown(isShown)
			if isShown then
				entry.button:SetPoint('TOPLEFT', 0, -y)
				y = y + entry.button:GetHeight() + ITEM.gap
			end
		end
		y = y - ITEM.gap + GROUP.gap
	end
	self.height = math.max(1, y - GROUP.gap)
	self.frame:SetHeight(self.height)
end

function Rail:Select(id)
	self.current = self.byID[id].item
	self:Refresh()
end

function Rail:Refresh()
	self:Place()
	for _, entry in ipairs(self.entries) do
		if entry.button:IsShown() then entry.button.Refresh() end
	end
	if self.steps and self.current then self.progress:SetPoint('BOTTOM', self.byID[self.current.id].button.disc, 'CENTER') end
end

local function VerticalLine(rail, role, subLayer)
	local line = rail.window:Fill(rail.frame, role, 'ARTWORK', subLayer)
	Widget.HairlineWidth(line)
	return line
end

-- a group with no name still has to look like its own group
local function GroupLine(rail)
	local line = rail.window:Fill(rail.frame, 'rule', 'ARTWORK')
	line:SetWidth(rail.width)
	Widget.HairlineHeight(line)
	return line
end

local function AnyIcon(groups)
	for _, group in ipairs(groups) do
		for _, item in ipairs(group.items) do
			if item.icon or item.texture then return true end
		end
	end
	return false
end

function Layout.Rail(window, parent, width, spec)
	local kit = Layout.TableKit(window)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetWidth(width)
	local rail = setmetatable({ window = window, frame = frame, width = width, spec = spec, groups = {}, entries = {}, byID = {}, steps = spec.style == 'steps' }, Rail)

	local line
	if rail.steps then
		line = VerticalLine(rail, 'rule', 0)
		rail.progress = VerticalLine(rail, 'accent', 1)
	end

	local hasIcons = AnyIcon(spec.groups)
	for position, group in ipairs(spec.groups) do
		local placed = { caption = group.title and kit.Text(frame, group.title:upper(), 9, 'faint') }
		if not group.title and position > 1 then placed.line = GroupLine(rail) end
		rail.groups[position] = placed
		for _, item in ipairs(group.items) do
			local number = #rail.entries + 1
			local button = rail.steps and StepButton(rail, kit, item, number) or ItemButton(rail, kit, item, hasIcons)
			button:SetScript('OnClick', function() rail:Click(item) end)

			local entry = { item = item, button = button }
			rail.entries[number] = entry
			rail.byID[item.id] = entry
			table.insert(placed, entry)
		end
	end

	if rail.steps then
		local first, last = rail.entries[1].button.disc, rail.entries[#rail.entries].button.disc
		line:SetPoint('TOP', first, 'CENTER')
		line:SetPoint('BOTTOM', last, 'CENTER')
		rail.progress:SetPoint('TOP', first, 'CENTER')
	end
	rail:Refresh()
	return rail
end
