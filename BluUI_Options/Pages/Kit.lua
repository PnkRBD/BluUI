local BUI = BluUI
local BUILib = BUI.BUILibClient
local Pixel = BUI.Pixel

local Kit = {}
BUI.OptionsKit = Kit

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

function Kit.Menu(db, key, entries, width)
	return Kit.Option(db, nil, key, { entries = entries, width = width or 150 })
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

-- every pin is called the same and opens the same looking box
function Kit.Position(options, slot)
	return { icon = 'location', title = 'Position', slot = slot, options = options }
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
