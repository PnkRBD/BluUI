local BUI = BluUI
local BUILib = BUI.BUILibClient
local Pixel = BUI.Pixel
local Widget = BUILib.Widget

local SLIDER_WIDTH = 184
local PLUS = { size = 22, icon = 10, gap = 12 }

local Kit = {}
BUI.OptionsKit = Kit

Kit.SPOTS = {
	{ value = 'TOPLEFT', text = 'Top left' },
	{ value = 'TOP', text = 'Top center' },
	{ value = 'TOPRIGHT', text = 'Top right' },
	{ value = 'LEFT', text = 'Middle left' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'RIGHT', text = 'Middle right' },
	{ value = 'BOTTOMLEFT', text = 'Bottom left' },
	{ value = 'BOTTOM', text = 'Bottom center' },
	{ value = 'BOTTOMRIGHT', text = 'Bottom right' },
}

function Kit.Window()
	return BUI.PageEngine.window
end

function Kit.Repaint()
	BUI.PageEngine.window:Repaint()
end

function Kit.RebuildPage()
	BUILib.Defer(BUI.PageEngine.RefreshCurrentPage)
end

function Kit.RebuildPane(page)
	BUILib.Defer(function() page:RebuildCurrent() end)
end

-- read turns what's saved into what the control shows
function Kit.Setting(db, label, key, read, extra)
	local function Value(settings)
		if read then return read(settings[key]) end
		return settings[key]
	end

	local option = { label = label }
	option.get = function() return Value(db) end
	option.set = function(value)
		db[key] = value
		if option.onChange then option.onChange() end
	end
	local factory = BUI.FactoryOf(db)
	if factory then option.default = function() return Value(factory) end end
	return Mixin(option, extra or {})
end

function Kit.Option(db, label, key, extra)
	return Kit.Setting(db, label, key, nil, extra)
end

function Kit.Toggle(db, label, key, extra)
	return Kit.Setting(db, label, key, function(value) return value == true end, extra)
end

function Kit.OnUnlessOff(db, label, key, extra)
	return Kit.Setting(db, label, key, function(value) return value ~= false end, extra)
end

function Kit.Range(db, label, key, min, max, extra)
	return Kit.Option(db, label, key, Mixin({ min = min, max = max, step = 1, width = SLIDER_WIDTH }, extra or {}))
end

function Kit.Menu(db, key, entries, width)
	return Kit.Option(db, nil, key, { entries = entries, width = width or 150 })
end

-- half a pixel off and the text wobbles
function Kit.SnapTo(frame, size)
	local pixel = Pixel.PixelSizeFor(frame, 1)
	return math.floor(size / pixel + 0.5) * pixel
end

local function WholePixels(value)
	return math.floor(Pixel.ToPixels(value) + 0.5)
end

-- the slider counts screen pixels, the setting stays in game units
function Kit.Pixels(option)
	local Get, Set, Default = option.get, option.set, option.default
	option.get = function() return WholePixels(Get() or 0) end
	option.set = function(value) Set(Pixel.FromPixels(value)) end
	if Default then option.default = function() return WholePixels(Default() or 0) end end
	option.min, option.max = WholePixels(option.min), WholePixels(option.max)
	return option
end

function Kit.Size(title, options)
	return { icon = 'resize', title = title, options = options }
end

function Kit.Letters(title, options)
	return { icon = 'text', title = title, options = options }
end

function Kit.Cog(title, options)
	return { title = title, options = options }
end

-- every pin is called the same and opens the same looking box
function Kit.Position(options)
	return { icon = 'location', title = 'Position', options = options }
end

function Kit.Color(db, label, key, extra)
	local function Channels(settings)
		local color = settings[key]
		if color then return color[1], color[2], color[3], color[4] or 1 end
	end

	local swatch = { kind = 'swatch', label = label, tooltip = label, opacity = true }
	swatch.get = function() return Channels(db) end
	swatch.set = function(red, green, blue, alpha)
		db[key] = { red, green, blue, alpha }
		if swatch.onChange then swatch.onChange() end
	end
	local factory = BUI.FactoryOf(db)
	if factory then swatch.default = function() return Channels(factory) end end
	return Mixin(swatch, extra or {})
end

-- same thing for the colors saved as r, g, b
function Kit.TableColor(db, label, key, opacity)
	local function Channels(settings)
		local color = settings[key]
		if color then return color.r, color.g, color.b, opacity and color.a or 1 end
	end

	return {
		kind = 'swatch', label = label, tooltip = label, opacity = opacity,
		get = function() return Channels(db) end,
		set = function(red, green, blue, alpha)
			db[key] = { r = red, g = green, b = blue, a = opacity and alpha or nil }
		end,
		default = function() return Channels(BUI.FactoryOf(db) or {}) end,
	}
end

function Kit.Eye(tooltip, get, set)
	return {
		icon = 'eye', tooltip = tooltip, get = get,
		set = function(value)
			set(value)
			Kit.Repaint()
		end,
	}
end

-- menu lines out of value and text entries, the current one gets the check
function Kit.MenuItems(entries, current, onPick)
	local items = {}
	for index, entry in ipairs(entries) do
		items[index] = {
			text = entry.text, fontPath = entry.fontPath, checked = entry.value == current,
			callback = function() onPick(entry.value) end,
		}
	end
	return items
end

-- two to a row, one on its own gets all of it
function Kit.AddRow(board, options, after)
	local first, second = unpack(options)
	local left, right
	if second then left, right = board:AddHalves() end
	board:AddTools(first.label, first.tip, { half = left, disabled = first.disabled, first }, after)
	if second then board:AddTools(second.label, second.tip, { half = right, disabled = second.disabled, second }, after) end
end

function Kit.Board(ui, parent, width, title)
	return BUI.ResetBoard(ui, ui.Board(parent, width, { compact = true, title = title }))
end

-- a heading with rows under it
function Kit.Group(ui, parent, width, title, rows, after)
	local board = Kit.Board(ui, parent, width, title)
	for _, options in ipairs(rows) do Kit.AddRow(board, options, after) end
	return board
end

-- a wide button looked bad up here, so it's just a plus by the name
function Kit.AddPlus(ui, board, tip, onClick)
	local window = Kit.Window()
	local button = CreateFrame('Button', nil, board.frame)
	button:SetSize(PLUS.size, PLUS.size)
	button:SetPoint('LEFT', board.title, 'RIGHT', PLUS.gap, 0)
	board.line:SetPoint('LEFT', button, 'RIGHT', PLUS.gap, 0)
	local fill = ui.Fill(button, 'secondary')
	fill:SetAllPoints()
	local plus = ui.Glyph(button, 'plus', PLUS.icon, 'text')
	plus:SetPoint('CENTER')

	button:SetScript('OnEnter', function()
		window:Paint(fill, 'text')
		window:Paint(plus, 'card')
		Widget.ShowTip(button, tip)
	end)
	button:SetScript('OnLeave', function()
		window:Paint(fill, 'secondary')
		window:Paint(plus, 'text')
		Widget.HideTip()
	end)
	button:SetScript('OnClick', function()
		Widget.HideTip()
		onClick(button)
	end)
end

-- how many characters are on a profile, and if you are one of them
function Kit.ProfileUsers(name)
	local count = 0
	for _, used in pairs(BUI.db.sv.profileKeys) do
		if used == name then count = count + 1 end
	end
	return count, BUI.db.sv.profileKeys[BUI.db.keys.char] == name
end

-- fills a box with text you can scroll, for the long strings
function Kit.TextBox(box, inset)
	local window = Kit.Window()
	local scroll = CreateFrame('ScrollFrame', nil, box)
	scroll:SetPoint('TOPLEFT', inset, -inset)
	scroll:SetPoint('BOTTOMRIGHT', -inset, inset)

	local edit = CreateFrame('EditBox', nil, scroll)
	edit:SetMultiLine(true)
	edit:SetMaxLetters(0)
	edit:SetAutoFocus(false)
	BUI.SetFont(edit, BUILib.Font, 11, '')
	window:Paint(edit, 'text')
	window:SetFontRole(edit, 'control')
	scroll:SetScrollChild(edit)

	scroll:SetScript('OnSizeChanged', function(_, width) edit:SetWidth(width) end)
	scroll:EnableMouseWheel(true)
	scroll:SetScript('OnMouseWheel', function(_, delta)
		local range = math.max(0, edit:GetHeight() - scroll:GetHeight())
		scroll:SetVerticalScroll(math.clamp(scroll:GetVerticalScroll() - delta * 40, 0, range))
	end)
	edit:SetScript('OnEscapePressed', edit.ClearFocus)
	box:EnableMouse(true)
	box:SetScript('OnMouseDown', function() edit:SetFocus() end)
	return edit, scroll
end
