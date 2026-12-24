local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local PADDING = { x = 14, y = 9 }
local LINE_COLOR = { 1, 1, 1, 0.06 }

local function AddSwitch(row, setting, center, line)
	local switch = Widget.Unwrap(Controls.SwitchToggle(row, setting.checked, setting.callback, 48, 24))
	switch:SetPoint('CENTER', row, 'RIGHT', -center, 0)

	-- the whole row is the switch
	switch.track:EnableMouse(false)
	row:SetScript('OnClick', function() switch.track:Click() end)
	row:SetScript('OnEnter', function()
		local red, green, blue = Theme.GetAccent()
		line:SetVertexColor(red, green, blue, 0.5)
	end)
	row:SetScript('OnLeave', function() line:SetVertexColor(unpack(LINE_COLOR)) end)

	function row:SetValue(value)
		switch:SetValue(value)
	end
end

local function AddControl(row, setting, center)
	local control = Widget.Unwrap(setting.control(row))
	-- odd heights would land between two pixels
	local nudge = math.round(control:GetHeight()) % 2 / 2
	control:ClearAllPoints()
	control:SetPoint('CENTER', row, 'RIGHT', -center, nudge)
end

function Controls.SettingRow(parent, setting)
	local controlWidth = setting.controlWidth or 96
	local textWidth = setting.width - PADDING.x * 2 - controlWidth - 16
	local center = math.floor(controlWidth / 2)

	local row = CreateFrame('Button', nil, Widget.Unwrap(parent))
	row:SetWidth(setting.width)

	local line = row:CreateTexture(nil, 'BORDER')
	line:SetTexture(Widget.WHITE)
	line:SetVertexColor(unpack(LINE_COLOR))
	Widget.HairlineHeight(line)
	line:SetPoint('BOTTOMLEFT')
	line:SetPoint('BOTTOMRIGHT')

	local title = Controls.Text(row, setting.title, BUILib.FONT_SIZE + 1, Theme.text.primary)
	title:SetJustifyH('LEFT')
	title:SetWidth(textWidth)

	local description = Controls.Text(row, setting.description, BUILib.FONT_SIZE + 1, Theme.text.secondary)
	description:SetJustifyH('LEFT')
	description:SetWidth(textWidth)
	description:SetWordWrap(true)
	description:SetSpacing(3)
	description:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -6)

	local contentHeight = title:GetStringHeight() + 6 + description:GetStringHeight()
	if setting.extra then
		local extra = Widget.Unwrap(setting.extra(row))
		extra:ClearAllPoints()
		extra:SetPoint('TOPLEFT', description, 'BOTTOMLEFT', 0, -10)
		contentHeight = contentHeight + 10 + extra:GetHeight()
	end

	row.layoutHeight = math.max(40, Widget.EvenSize(math.round(contentHeight + PADDING.y * 2)))
	row:SetHeight(row.layoutHeight)
	title:SetPoint('TOPLEFT', PADDING.x, -math.floor((row.layoutHeight - contentHeight) / 2))

	if setting.control then
		AddControl(row, setting, center)
	else
		AddSwitch(row, setting, center, line)
	end

	return Widget.Wrap(row)
end
