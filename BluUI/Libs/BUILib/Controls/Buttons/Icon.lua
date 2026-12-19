local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local SEPARATOR_GAP = 9
local ROW_HEIGHT = 30
local DROPDOWN_ROW_HEIGHT = 34
local DEFAULT_IDLE_COLOR = { 0.7, 0.7, 0.72, 1 }

local PRESETS = {
	close = { icon = 'x', iconScale = 0.62, idleColor = Theme.text.muted, hoverColor = { 1, 0.4, 0.4 } },
	clear = { icon = 'x', iconScale = 0.8, idleColor = Theme.text.muted, hoverColor = { 1, 1, 1 } },
}

local function OptionRowHeight(option)
	if option.kind == 'dropdown' then return DROPDOWN_ROW_HEIGHT end
	return ROW_HEIGHT
end

local function OptionsHeight(options)
	local height = 0
	for _, option in ipairs(options) do
		height = height + OptionRowHeight(option)
		if option.separator then height = height + SEPARATOR_GAP end
	end
	return height
end

local function OptionControl(panel, option)
	local function Changed(value)
		option.set(value)
	end

	if option.kind == 'dropdown' then
		return Controls.Dropdown(panel, option.items, option.get(), Changed, nil, option.controlWidth)
	end

	if option.kind == 'action' then
		return Controls.Button(panel, option.text, option.controlWidth or 70, function()
			Controls.ClosePopover()
			option.run()
		end)
	end

	return Controls.StampCheckbox(panel, nil, option.get(), Changed, nil, 'mini')
end

local function OptionRow(panel, option, top)
	local rowHeight = OptionRowHeight(option)

	local label = panel:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(label, BUILib.Font, 11, '')
	label:SetPoint('TOPLEFT', 0, -(top + math.floor(rowHeight / 2 - 5)))
	label:SetTextColor(0.85, 0.85, 0.88, 1)
	label:SetText(option.label)

	local control = OptionControl(panel, option)
	local controlFrame = Widget.Unwrap(control)
	local controlTop = math.max(2, math.floor((rowHeight - controlFrame:GetHeight()) / 2))
	controlFrame:ClearAllPoints()
	controlFrame:SetPoint('TOPRIGHT', panel, 'TOPLEFT', panel.width, -(top + controlTop))

	return rowHeight
end

local function SeparatorLine(panel, top)
	local line = panel:CreateTexture(nil, 'ARTWORK')
	line:SetColorTexture(unpack(Theme.border.light))
	line:SetPoint('TOPLEFT', panel, 'TOPLEFT', 0, -(top + math.floor(SEPARATOR_GAP / 2)))
	line:SetWidth(panel.width)
	PixelUtil.SetHeight(line, 1, 1)
end

local function OpenOptions(anchor, config)
	local options = config.options

	Controls.Popover({
		anchor = anchor,
		width = config.width,
		title = config.title,
		height = OptionsHeight(options),
		build = function(panel)
			local top = 0
			for _, option in ipairs(options) do
				if option.separator then
					if top > 0 then SeparatorLine(panel, top) end
					top = top + SEPARATOR_GAP
				end
				top = top + OptionRow(panel, option, top)
			end
		end,
	})
end

local function WithPreset(config)
	local preset = PRESETS[config.preset]
	if not preset then return config end

	local merged = CopyTable(preset, true)
	for key, value in pairs(config) do merged[key] = value end
	return merged
end

function Controls.Icon(parent, config)
	config = WithPreset(config)
	local size = config.size
	local iconScale = config.iconScale or 1
	local idleColor = config.idleColor or DEFAULT_IDLE_COLOR
	local hoverColor = config.hoverColor

	local button = CreateFrame('Button', nil, Widget.Unwrap(parent))
	button:SetSize(size, size)
	button:RegisterForClicks('AnyUp')

	local inset = math.floor(size * (1 - iconScale) / 2 + 0.5)
	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetPoint('TOPLEFT', inset, -inset)
	icon:SetPoint('BOTTOMRIGHT', -inset, inset)
	Widget.SetGlyph(icon, config.texture or BUILib.GetLibMedia(config.icon or 'cog'))
	button.icon = icon

	local function ShowIdle()
		icon:SetVertexColor(idleColor[1], idleColor[2], idleColor[3], idleColor[4] or 1)
	end

	local function ShowHover()
		if hoverColor then
			icon:SetVertexColor(hoverColor[1], hoverColor[2], hoverColor[3], hoverColor[4] or 1)
			return
		end

		local red, green, blue = Theme.GetAccent()
		icon:SetVertexColor(red, green, blue, 1)
	end

	ShowIdle()

	button:SetScript('OnEnter', function()
		ShowHover()
		if config.tooltip then Widget.ShowTip(button, config.tooltip) end
	end)
	button:SetScript('OnLeave', function()
		ShowIdle()
		if config.tooltip then Widget.HideTip() end
	end)

	local onClick = config.onClick
	if config.options then
		onClick = function(clicked) OpenOptions(clicked, config) end
	end
	if onClick then button:SetScript('OnClick', function() onClick(button) end) end

	function button:SetCallback(callback)
		button:SetScript('OnClick', function() callback(button) end)
	end

	function button:SetIdleColor(red, green, blue, alpha)
		idleColor = { red, green, blue, alpha }
		if not button:IsMouseOver() then ShowIdle() end
	end

	return Widget.Wrap(button)
end
