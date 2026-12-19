local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local PADDING_X = 14
local PADDING_Y = 9
local MIN_HEIGHT = 40
local CONTROL_WIDTH = 96
local HAIRLINE = { 1, 1, 1, 0.06 }
local SWITCH = { width = 48, height = 24 }

local function AddSwitch(row, config, controlCenter, hairline)
	local switch = Widget.Unwrap(Controls.SwitchToggle(row, config.checked, config.callback, SWITCH.width, SWITCH.height))
	switch:SetPoint('CENTER', row, 'RIGHT', -controlCenter, 0)
	switch.track:EnableMouse(false)

	row:SetScript('OnClick', function() switch.track:Click() end)
	row:SetScript('OnEnter', function()
		local red, green, blue = Theme.GetAccent()
		hairline:SetVertexColor(red, green, blue, 0.5)
	end)
	row:SetScript('OnLeave', function()
		hairline:SetVertexColor(unpack(HAIRLINE))
	end)

	function row:SetValue(value)
		switch:SetValue(value)
	end
end

local function AddControl(row, config, controlCenter)
	local control = Widget.Unwrap(config.control(row))
	local halfPixel = (math.floor(control:GetHeight() + 0.5) % 2) / 2
	control:ClearAllPoints()
	control:SetPoint('CENTER', row, 'RIGHT', -controlCenter, halfPixel)
end

function Controls.SettingRow(parent, config)
	local width = config.width
	local controlWidth = config.controlWidth or CONTROL_WIDTH
	local controlCenter = math.floor(controlWidth / 2)
	local textWidth = width - PADDING_X * 2 - controlWidth - 16

	local row = CreateFrame('Button', nil, Widget.Unwrap(parent))
	row:SetWidth(width)

	local hairline = row:CreateTexture(nil, 'BORDER')
	hairline:SetTexture(Widget.WHITE)
	hairline:SetVertexColor(unpack(HAIRLINE))
	Widget.HairlineHeight(hairline)
	hairline:SetPoint('BOTTOMLEFT')
	hairline:SetPoint('BOTTOMRIGHT')

	local title = row:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(title, BUILib.GetFont(), BUILib.FONT_SIZE + 1, '')
	title:SetJustifyH('LEFT')
	title:SetWidth(textWidth)
	title:SetText(config.title)
	title:SetTextColor(unpack(Theme.text.primary))

	local description = Controls.Text(row, config.description, BUILib.FONT_SIZE + 1, Theme.text.secondary)
	description:SetJustifyH('LEFT')
	description:SetWidth(textWidth)
	description:SetWordWrap(true)
	description:SetSpacing(3)
	description:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -6)

	local contentHeight = title:GetStringHeight() + 6 + description:GetStringHeight()

	if config.extra then
		local extra = Widget.Unwrap(config.extra(row))
		extra:ClearAllPoints()
		extra:SetPoint('TOPLEFT', description, 'BOTTOMLEFT', 0, -10)
		contentHeight = contentHeight + 10 + extra:GetHeight()
	end

	local height = math.max(MIN_HEIGHT, math.floor(contentHeight + PADDING_Y * 2 + 0.5))
	if height % 2 == 1 then height = height + 1 end
	row:SetHeight(height)
	row.layoutHeight = height
	title:SetPoint('TOPLEFT', PADDING_X, -math.floor((height - contentHeight) / 2))

	if config.control then
		AddControl(row, config, controlCenter)
	else
		AddSwitch(row, config, controlCenter, hairline)
	end

	return Widget.Wrap(row)
end
