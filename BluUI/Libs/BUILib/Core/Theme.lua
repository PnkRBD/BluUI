local BUILib = LibStub('BUILib')

local Theme = {}
BUILib.Theme = Theme
BUILib.Colors = Theme

Theme.bg = {
	dark = { 0.025, 0.03, 0.035, 0.98 },
	medium = { 0.035, 0.04, 0.045, 0.98 },
	light = { 0.05, 0.055, 0.06, 0.98 },
	panel = { 0.025, 0.03, 0.035, 0.98 },
	card = { 0.07, 0.078, 0.09, 1 },
	input = { 0.074, 0.08, 0.086, 1 },
	hover = { 0.08, 0.085, 0.09, 1 },
}

Theme.window = {
	dark = {
		background = { 0.068, 0.068, 0.08, 0.97 },
		titleBar = { 0, 0, 0, 0 },
		sidebar = { 0, 0, 0, 0 },
		divider = { 0.136, 0.136, 0.16, 1 },
		text = { 0.9, 0.9, 0.93, 1 },
		icon = { 0.72, 0.72, 0.76, 1 },
	},
	light = {
		background = { 0.985, 0.988, 0.992, 1 },
		titleBar = { 0, 0, 0, 0 },
		sidebar = { 0, 0, 0, 0 },
		divider = { 0.878, 0.894, 0.91, 1 },
		text = { 0.08, 0.09, 0.11, 1 },
		icon = { 0.4, 0.43, 0.48, 1 },
	},
}

Theme.palettes = {
	dark = {
		edge = { 0.136, 0.136, 0.16, 1 },
		bar = { 0, 0, 0, 0 },
		barText = { 0.9, 0.9, 0.93, 1 },
		barIcon = { 0.72, 0.72, 0.76, 1 },
		text = { 0.9, 0.9, 0.93, 1 },
		muted = { 0.55, 0.55, 0.6, 1 },
		faint = { 0.42, 0.42, 0.47, 1 },
		panel = { 1, 1, 1, 0.03 },
		card = { 0.063, 0.063, 0.074, 1 },
		cardEdge = { 0.145, 0.145, 0.175, 1 },
		rule = { 0.1, 0.1, 0.12, 1 },
		captionLine = { 0.2, 0.2, 0.24, 1 },
		dots = { 0.16, 0.16, 0.19, 1 },
		input = { 0.075, 0.075, 0.088, 1 },
		inputEdge = { 0.145, 0.145, 0.175, 1 },
		textbox = { 0.075, 0.075, 0.088, 1 },
		control = { 0.16, 0.16, 0.19, 1 },
		controlText = { 0.9, 0.9, 0.93, 1 },
		secondary = { 0.1, 0.1, 0.12, 1 },
		secondaryText = { 0.82, 0.82, 0.86, 1 },
		hover = { 1, 1, 1, 0.05 },
		danger = { 0.94, 0.42, 0.42, 1 },
		positive = { 0.3, 0.84, 0.52, 1 },
		skinBackground = { 0.068, 0.068, 0.08, 0.97 },
		skinBorder = { 0.145, 0.145, 0.175, 1 },
		skinLine = { 1, 1, 1, 0.1 },
		skinTitle = { 0.9, 0.9, 0.93, 1 },
		skinText = { 0.87, 0.87, 0.9, 1 },
		skinLabel = { 0.55, 0.55, 0.6, 1 },
	},
	light = {
		edge = { 0.78, 0.8, 0.83, 1 },
		bar = { 0.067, 0.078, 0.098, 1 },
		barText = { 1, 1, 1, 1 },
		barIcon = { 0.85, 0.87, 0.9, 1 },
		text = { 0.078, 0.094, 0.118, 1 },
		muted = { 0.42, 0.48, 0.56, 1 },
		faint = { 0.6, 0.64, 0.69, 1 },
		panel = { 0, 0, 0, 0.03 },
		card = { 0.975, 0.979, 0.985, 1 },
		cardEdge = { 0.9, 0.912, 0.928, 1 },
		rule = { 0.89, 0.905, 0.92, 1 },
		captionLine = { 0.78, 0.8, 0.83, 1 },
		dots = { 0.89, 0.905, 0.92, 1 },
		input = { 0.94, 0.955, 0.968, 1 },
		inputEdge = { 0.82, 0.84, 0.86, 1 },
		textbox = { 0.915, 0.93, 0.945, 1 },
		control = { 0.067, 0.078, 0.098, 1 },
		controlText = { 1, 1, 1, 1 },
		secondary = { 0.94, 0.953, 0.965, 1 },
		secondaryText = { 0.36, 0.42, 0.5, 1 },
		hover = { 0, 0, 0, 0.04 },
		danger = { 0.84, 0.24, 0.24, 1 },
		positive = { 0.13, 0.62, 0.34, 1 },
		skinBackground = { 0.068, 0.068, 0.08, 0.97 },
		skinBorder = { 0.145, 0.145, 0.175, 1 },
		skinLine = { 1, 1, 1, 0.1 },
		skinTitle = { 0.9, 0.9, 0.93, 1 },
		skinText = { 0.87, 0.87, 0.9, 1 },
		skinLabel = { 0.55, 0.55, 0.6, 1 },
	},
}

Theme.border = {
	dark = { 0.055, 0.06, 0.065, 1 },
	default = { 0.111, 0.12, 0.129, 1 },
	light = { 0.166, 0.18, 0.194, 1 },
	hover = { 0.231, 0.25, 0.269, 1 },
	input = { 0.138, 0.15, 0.162, 1 },
}

Theme.text = {
	primary = { 1, 1, 1, 1 },
	secondary = { 0.7, 0.7, 0.7, 1 },
	muted = { 0.5, 0.5, 0.5, 1 },
	disabled = { 0.35, 0.35, 0.35, 1 },
}

Theme.button = {
	normal = { 0.02, 0.022, 0.026, 1 },
	hover = { 0.08, 0.085, 0.09, 0.98 },
}

Theme.scrollbar = {
	track = { 0.06, 0.065, 0.07, 0 },
	thumb = { 0.415, 0.45, 0.485, 1 },
	thumbHover = { 0.508, 0.55, 0.592, 1 },
	border = { 0.415, 0.45, 0.485, 0 },
}

Theme.control = {
	disabled = { 0.092, 0.1, 0.108, 1 },
	track = { 0.138, 0.15, 0.162, 1 },
	trackOff = { 0.185, 0.2, 0.215, 1 },
}

-- the saved settings load after this file, until then it is this one
local DEFAULT_ACCENT = { 0.45, 0.85, 0.65, 1 }

local accentElements = setmetatable({}, { __mode = 'k' })

function Theme.ReadableOn(red, green, blue)
	if red * 0.299 + green * 0.587 + blue * 0.114 > 0.55 then return 0.07, 0.08, 0.1, 1 end
	return 1, 1, 1, 1
end

function Theme.GetAccent()
	local settings = BUILib.getDB()
	if not settings then return unpack(DEFAULT_ACCENT) end

	-- a finished theme brings its own
	local theme = settings.windowTheme
	local look = theme[theme.mode or 'dark']
	if look and look.accent then return unpack(look.accent) end

	if settings.general.useClassColorTheme then
		local color = RAID_CLASS_COLORS[UnitClassBase('player')]
		return color.r, color.g, color.b, 1
	end

	local red, green, blue, alpha = unpack(settings.general.themeColor)
	return red, green, blue, alpha or 1
end

function Theme.RegisterAccentElement(element, Paint)
	accentElements[element] = Paint
end

function Theme.RefreshAccent()
	local red, green, blue, alpha = Theme.GetAccent()
	for element, Paint in pairs(accentElements) do
		if element:GetParent() then
			Paint(element, red, green, blue, alpha)
		else
			accentElements[element] = nil
		end
	end
end
