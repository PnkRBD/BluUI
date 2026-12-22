local BUILib = LibStub("BUILib")
if not BUILib.__loadChildren then return end
local Layout = BUILib.Layout

local GROUP_GAP = 14
local CAPTION_HEIGHT = 20
local ITEM_HEIGHT = 28
local ITEM_GAP = 2
local ITEM_INSET = 14
local ICON_SIZE = 13
local ICON_CROP = 0.08
local REST_ICON_ALPHA = 0.7
local LABEL_X = 38
local UNDER_X = 52
local UNDER_ICON = 9
local UNDER_ICON_ROOM = 17
local COUNT_WIDTH = 56
local ACCENT_BAR = 2
local STEP_HEIGHT = 50
local STEP_DISC = 24
local STEP_LABEL_X = 42

local Rail = {}
Rail.__index = Rail

local function Value(setting)
	if type(setting) == 'function' then return setting() end
	return setting
end

local function ListButton(window, kit, parent, item, width, iconColumn)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(width, ITEM_HEIGHT)
	local fill = window:Fill(button, 'panel')
	fill:SetAllPoints()
	local bar = window:Fill(button, 'accent', 'BACKGROUND', 2)
	bar:SetPoint('TOPLEFT')
	bar:SetPoint('BOTTOMLEFT')
	bar:SetWidth(ACCENT_BAR)
	kit.Hover(button)

	local textX = iconColumn and LABEL_X or ITEM_INSET
	local iconX, iconSize = ITEM_INSET, ICON_SIZE
	if item.under then
		iconX, iconSize = UNDER_X, UNDER_ICON
		textX = item.icon and UNDER_X + UNDER_ICON_ROOM or UNDER_X
	end
	if item.texture then
		button.texture = button:CreateTexture(nil, 'ARTWORK')
		button.texture:SetTexture(item.texture)
		button.texture:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
		button.texture:SetSize(ICON_SIZE, ICON_SIZE)
		button.texture:SetPoint('LEFT', ITEM_INSET, 0)
	elseif item.icon then
		button.icon = kit.Glyph(button, item.icon, iconSize, 'muted')
		button.icon:SetPoint('LEFT', iconX, 0)
	end
	button.label = kit.Text(button, '', 12, 'muted', nil, 'title')
	button.label:SetPoint('LEFT', textX, 0)
	button.label:SetWidth(width - textX - (item.count and COUNT_WIDTH or ITEM_INSET))
	button.label:SetWordWrap(false)
	button.count = kit.Text(button, '', 11, 'faint')
	button.count:SetPoint('RIGHT', -ITEM_INSET, 0)

	function button:SetState(selected, count)
		-- a header's own lines get the highlight instead
		fill:SetShown(selected and not item.header)
		bar:SetShown(selected and not item.header and not item.under)
		local role = selected and 'text' or Value(item.faint) and 'faint' or 'muted'
		self.label:SetText(Value(item.label))
		window:Paint(self.label, role)
		if self.icon then window:Paint(self.icon, role) end
		if self.texture then
			self.texture:SetDesaturated(not selected)
			self.texture:SetAlpha(selected and 1 or REST_ICON_ALPHA)
		end
		self.count:SetText(count and tostring(count) or '')
	end
	return button
end

local function StepButton(window, kit, parent, item, index, width)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(width, STEP_HEIGHT)
	kit.Hover(button)
	button.disc = kit.Disc(button, STEP_DISC, 'secondary', 'ARTWORK', 1)
	button.disc:SetPoint('LEFT', ITEM_INSET, 0)
	button.number = kit.Text(button, tostring(index), 11, 'secondaryText')
	button.number:SetPoint('CENTER', button.disc)
	button.check = kit.Glyph(button, 'check', 11, 'onAccent', 'OVERLAY')
	button.check:SetPoint('CENTER', button.disc)
	button.label = kit.Text(button, item.label, 12, 'muted', nil, 'title')
	button.label:SetPoint('TOPLEFT', STEP_LABEL_X, -(item.sub and 9 or 18))
	if item.sub then
		button.sub = kit.Text(button, item.sub, 11, 'faint')
		button.sub:SetPoint('TOPLEFT', STEP_LABEL_X, -26)
	end

	function button:SetState(state)
		window:Paint(self.disc, state == 'todo' and 'secondary' or 'accent')
		window:Paint(self.number, state == 'current' and 'onAccent' or 'secondaryText')
		self.number:SetShown(state ~= 'done')
		self.check:SetShown(state == 'done')
		window:Paint(self.label, state == 'current' and 'text' or (state == 'done' and 'muted' or 'faint'))
	end
	return button
end

function Rail:Click(item)
	if self.steps and not (self.spec.isDone(item) or item == self.current) then return end
	if item.onClick then
		item.onClick()
	else
		self.spec.onSelect(item)
	end
end

function Rail:Place()
	local y = 0
	for _, group in ipairs(self.groups) do
		if group.caption then
			group.caption:SetPoint('TOPLEFT', ITEM_INSET, -(y + 4))
			y = y + CAPTION_HEIGHT
		end
		for _, entry in ipairs(group) do
			local shown = entry.item.shown == nil or entry.item.shown()
			entry.button:SetShown(shown)
			if shown then
				entry.button:SetPoint('TOPLEFT', 0, -y)
				y = y + entry.button:GetHeight() + ITEM_GAP
			end
		end
		y = y - ITEM_GAP + GROUP_GAP
	end
	self.height = math.max(1, y - GROUP_GAP)
	self.frame:SetHeight(self.height)
end

function Rail:IsSelected(item)
	if item.under then return self.current ~= nil and self.current.id == item.under and item.isOn ~= nil and item.isOn() end
	return item == self.current
end

function Rail:Select(id)
	local entry = self.byID[id]
	self.current = entry and entry.item
	self:Refresh()
end

function Rail:Refresh()
	self:Place()
	for _, entry in ipairs(self.entries) do
		local item = entry.item
		if self.steps then
			entry.button:SetState(item == self.current and 'current' or (self.spec.isDone(item) and 'done' or 'todo'))
		elseif entry.button:IsShown() then
			entry.button:SetState(self:IsSelected(item), Value(item.count))
		end
	end
	if self.steps and self.current then self.progress:SetPoint('BOTTOM', self.byID[self.current.id].button.disc, 'CENTER') end
end

function Layout.Rail(window, parent, width, spec)
	local kit = Layout.TableKit(window)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetWidth(width)
	local rail = setmetatable({ window = window, frame = frame, spec = spec, groups = {}, entries = {}, byID = {}, steps = spec.style == 'steps' }, Rail)

	if rail.steps then
		rail.line = window:Fill(frame, 'rule', 'ARTWORK', 0)
		BUILib.Widget.HairlineWidth(rail.line)
		rail.progress = window:Fill(frame, 'accent', 'ARTWORK', 1)
		BUILib.Widget.HairlineWidth(rail.progress)
	end

	local iconColumn = false
	for _, group in ipairs(spec.groups) do
		for _, item in ipairs(group.items) do
			if item.icon or item.texture then iconColumn = true end
		end
	end

	for position, group in ipairs(spec.groups) do
		local placed = { caption = group.title and kit.Text(frame, group.title:upper(), 9, 'faint') }
		rail.groups[position] = placed
		for _, item in ipairs(group.items) do
			local index = #rail.entries + 1
			local button = rail.steps and StepButton(window, kit, frame, item, index, width) or ListButton(window, kit, frame, item, width, iconColumn)
			button:SetScript('OnClick', function() rail:Click(item) end)
			local entry = { item = item, button = button }
			rail.entries[index] = entry
			rail.byID[item.id] = entry
			placed[#placed + 1] = entry
		end
	end

	if rail.steps and rail.entries[1] then
		rail.line:SetPoint('TOP', rail.entries[1].button.disc, 'CENTER')
		rail.line:SetPoint('BOTTOM', rail.entries[#rail.entries].button.disc, 'CENTER')
		rail.progress:SetPoint('TOP', rail.entries[1].button.disc, 'CENTER')
	end
	rail:Refresh()
	return rail
end
