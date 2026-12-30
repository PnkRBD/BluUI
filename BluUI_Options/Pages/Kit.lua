local BUI = BluUI
local BUILib = BUI.BUILibClient
local Pixel = BUI.Pixel
local Controls, Toast, Widget = BUILib.Controls, BUILib.Toast, BUILib.Widget

local SLIDER_WIDTH = 184
local TITLE_BUTTON = { size = 22, gap = 12 }
local NOTE = { gap = 8, alpha = 0.8 }
local COPY_WIDTH = 122
local FINDER = { width = 360, row = 30, icon = 20, shown = 8, gap = 8, blockedAlpha = 0.35 }

local Kit = {}
BUI.OptionsKit = Kit

-- menus that fit on half a line
Kit.MENU = { wide = 200, normal = 160, text = 140, small = 120 }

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

Kit.WALL_LABELS = { LEFT = 'From the left', RIGHT = 'From the right', TOP = 'From the top', BOTTOM = 'From the bottom' }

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

function Kit.Notify(title, message)
	Toast.Success(title, message, { style = 'bar', parent = Kit.Window().frame })
end

function Kit.Warn(title, message)
	Toast.Error(title, message, { style = 'bar', parent = Kit.Window().frame })
end

function Kit.Plural(count, noun)
	return count .. ' ' .. noun .. (count == 1 and '' or 's')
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

-- the button only has half a line, the list it opens can be wider
function Kit.HalfMenu(db, key, entries, width)
	return Kit.Option(db, nil, key, { entries = entries, width = width, listWidth = Kit.MENU.wide })
end

-- the parts that can have their own font, nothing saved means they use the main one
function Kit.OwnFont(key, fonts, extra)
	local general, GLOBAL = BUI.GetDB().general, BUI.C.GLOBAL_OPTION
	return Mixin({
		entries = fonts,
		width = 150,
		get = function() return general[key] or GLOBAL end,
		set = function(font) general[key] = font ~= GLOBAL and font or nil end,
		default = function() return BUI.FactoryOf(general)[key] or GLOBAL end,
	}, extra or {})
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

-- the settings would be in the way. in combat it doesn't open, so they stay
function Kit.OpenEditMode(key)
	if not InCombatLockdown() then BUI.PageEngine.window:Hide() end
	BUI.EditMode.OpenAt(key)
end

function Kit.MoveTool(key)
	return { icon = 'mover', tooltip = 'Move it in the edit mode', onClick = function() Kit.OpenEditMode(key) end }
end

local function AddOption(board, half, option, after)
	board:AddTools(option.label, option.tip, { half = half, disabled = option.disabled, option, option.beside }, after)
end

-- two to a row, one on its own gets all of it. beside is a color or a cog that goes with the switch
function Kit.AddRow(board, options, after)
	local first, second = unpack(options)
	local left, right
	if second then left, right = board:AddHalves() end
	AddOption(board, left, first, after)
	if second then AddOption(board, right, second, after) end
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

-- two to a line, an odd last one gets all of it
function Kit.AddPairs(board, rows)
	local function Add(row)
		board:AddTools(row.name, row.tip, row.tools, row.Refresh, row.icon)
	end

	for index = 1, #rows, 2 do
		local first, second = rows[index], rows[index + 1]
		if second then first.tools.half, second.tools.half = board:AddHalves() end
		Add(first)
		if second then Add(second) end
	end
end

function Kit.PairedBoard(ui, parent, width, title, rows, description)
	local board = ui.Board(parent, width, { compact = true, title = title, description = description })
	BUI.DefaultsLink(ui, board, rows)
	Kit.AddPairs(board, rows)
	return board
end

-- small print right behind the name
function Kit.AddNote(ui, row, title, control)
	title:SetWidth(0)
	local note = ui.Text(row, '', 11, 'text')
	note:SetPoint('LEFT', title, 'RIGHT', NOTE.gap, 0)
	note:SetPoint('RIGHT', control, 'LEFT', -NOTE.gap, 0)
	note:SetWordWrap(false)
	note:SetAlpha(NOTE.alpha)
	return note
end

function Kit.AddInPairs(board, count, Add)
	for index = 1, count, 2 do
		local left, right, line = board:AddHalves()
		Add(left, index)
		if index < count then Add(right, index + 1) else line:Hide() end
	end
end

-- a wide button looked bad up here, so it's just an icon by the name
function Kit.AddTitleButton(ui, board, icon, iconSize, tip, onClick)
	local window = Kit.Window()
	local button = CreateFrame('Button', nil, board.frame)
	button:SetSize(TITLE_BUTTON.size, TITLE_BUTTON.size)
	button:SetPoint('LEFT', board.title, 'RIGHT', TITLE_BUTTON.gap, 0)
	board.line:SetPoint('LEFT', button, 'RIGHT', TITLE_BUTTON.gap, 0)
	local fill = ui.Fill(button, 'secondary')
	fill:SetAllPoints()
	local glyph = ui.Glyph(button, icon, iconSize, 'text')
	glyph:SetPoint('CENTER')

	button:SetScript('OnEnter', function()
		window:Paint(fill, 'text')
		window:Paint(glyph, 'card')
		Widget.ShowTip(button, tip)
	end)
	button:SetScript('OnLeave', function()
		window:Paint(fill, 'secondary')
		window:Paint(glyph, 'text')
		Widget.HideTip()
	end)
	button:SetScript('OnClick', function()
		Widget.HideTip()
		onClick(button)
	end)
end

function Kit.AddPlus(ui, board, tip, onClick)
	Kit.AddTitleButton(ui, board, 'plus', 10, tip, onClick)
end

local Sample = {}

local function InsideEdge(region)
	Widget.PixelPoint(region, 'TOPLEFT', nil, nil, 1, -1)
	Widget.PixelPoint(region, 'BOTTOMRIGHT', nil, nil, -1, 1)
end

function Sample:AddBox()
	local box = CreateFrame('Frame', nil, self, 'BackdropTemplate')
	Widget.HairlineBackdrop(box)
	box:SetBackdropColor(0.07, 0.07, 0.09)
	box:SetBackdropBorderColor(0, 0, 0)
	table.insert(self.boxes, box)
	return box
end

function Sample:AddBar(filled)
	local box = self:AddBox()
	box.bar = CreateFrame('StatusBar', nil, box)
	InsideEdge(box.bar)
	box.bar:SetMinMaxValues(0, 1)
	box.bar:SetValue(filled)
	return box
end

function Sample:AddIcon(texture, size)
	local box = self:AddBox()
	box:SetSize(size, size)
	local icon = box:CreateTexture(nil, 'ARTWORK')
	icon:SetTexture(texture)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	InsideEdge(icon)
	return box
end

function Sample:AddText(parent, words, size, point, x)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	text.size = size
	Pixel.ApplyFont(text, size, self.GetFont())
	text:SetPoint(point, x, 0)
	text:SetText(words)
	table.insert(self.texts, text)
end

function Sample:PaintEdges(shade)
	for _, box in ipairs(self.boxes) do box:SetBackdropBorderColor(shade, shade, shade) end
end

-- the texture and the font can change while the page is open
function Sample:Paint(red, green, blue, alpha)
	local texture = BUI.GetGlobalTexture()
	for _, box in ipairs(self.boxes) do
		if box.bar then
			box.bar:SetStatusBarTexture(texture)
			box.bar:SetStatusBarColor(red, green, blue, alpha)
		end
	end
	for _, text in ipairs(self.texts) do Pixel.ApplyFont(text, text.size, self.GetFont()) end
end

-- bars, icons and words that look like the ones on your screen, all one button
function Kit.Sample(parent, GetFont)
	local sample = Mixin(CreateFrame('Button', nil, parent), Sample)
	sample.boxes, sample.texts, sample.GetFont = {}, {}, GetFont
	sample:SetScript('OnEnter', function() sample:PaintEdges(1) end)
	sample:SetScript('OnLeave', function() sample:PaintEdges(0) end)
	return sample
end

function Kit.ShowItemTip(row, itemID)
	GameTooltip:SetOwner(row, 'ANCHOR_RIGHT')
	GameTooltip:SetItemByID(itemID)
	GameTooltip:Show()
end

local function FinderRow(ui, parent, index)
	local row = CreateFrame('Button', nil, parent)
	row:SetSize(parent:GetWidth(), FINDER.row)
	row:SetPoint('TOPLEFT', 0, -(index - 1) * FINDER.row)
	ui.Hover(row)

	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(FINDER.icon, FINDER.icon)
	row.icon:SetPoint('LEFT', 8, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.status = ui.Text(row, '', 11, 'muted')
	row.status:SetPoint('RIGHT', -30, 0)
	row.cross = ui.Glyph(row, 'x', 10, 'text')
	row.cross:SetPoint('RIGHT', -10, 0)
	row.name = ui.Text(row, '', 12, 'text')
	row.name:SetPoint('LEFT', row.icon, 'RIGHT', FINDER.gap, 0)
	row.name:SetPoint('RIGHT', row.status, 'LEFT', -FINDER.gap, 0)
	row.name:SetWordWrap(false)
	row.heading = ui.Text(row, '', 11, 'muted')
	row.heading:SetPoint('LEFT', 8, 0)

	row:HookScript('OnEnter', function()
		if row.entry.itemID then
			Kit.ShowItemTip(row, row.entry.itemID)
		elseif row.listed then
			Widget.ShowTip(row, 'Take it off the list')
		end
	end)
	row:HookScript('OnLeave', function()
		Widget.HideTip()
		GameTooltip:Hide()
	end)
	return row
end

local function ShowFound(row, entry, note)
	local blocked = entry.blocked == true
	row.entry = entry
	row.listed = not blocked and note ~= ''
	row.heading:SetText(entry.heading or '')
	row.icon:SetShown(not entry.heading)
	row.icon:SetTexture(entry.icon)
	row.icon:SetDesaturated(blocked)
	row.name:SetText(entry.name or '')
	row.status:SetText(note)
	row.cross:SetShown(row.listed)
	row:SetEnabled(not blocked and not entry.heading)
	row:SetAlpha(blocked and FINDER.blockedAlpha or 1)
	row:Show()
end

-- the box behind a plus. Find gives the rows, Note is what a row already is, Pick is the click
function Kit.Finder(ui, finder)
	local rows = {}
	local query = ''
	local scroll, empty
	local Fill

	local function Row(index)
		if rows[index] then return rows[index] end
		local row = FinderRow(ui, scroll.child, index)
		row:SetScript('OnClick', function()
			Widget.HideTip()
			finder.Pick(row.entry, row.listed)
			Fill()
		end)
		rows[index] = row
		return row
	end

	function Fill()
		-- names can come in before anybody opens it
		if not scroll then return end
		local entries = finder.Find(query)
		for index, entry in ipairs(entries) do ShowFound(Row(index), entry, entry.heading and '' or finder.Note(entry)) end
		for index = #entries + 1, #rows do rows[index]:Hide() end
		empty:SetText(query == '' and finder.start or 'Nothing matches.')
		empty:SetShown(#entries == 0)
		scroll:SetChildHeight(math.max(1, #entries * FINDER.row))
	end

	local function Build(frame, x, y, width)
		local search = ui.Search(frame, finder.hint, function(text)
			query = strtrim(text)
			Fill()
		end)
		search:SetPoint('TOPLEFT', x, -y)
		search:SetWidth(width)

		y = y + search:GetHeight() + FINDER.gap
		scroll = Widget.Unwrap(Controls.ScrollFrame(frame, width, FINDER.row * FINDER.shown, width - 16))
		scroll:SetPoint('TOPLEFT', x, -y)
		empty = ui.Text(scroll.child, '', 12, 'muted')
		empty:SetPoint('TOPLEFT', 8, -8)
		frame:SetHeight(y + scroll:GetHeight() + x)
	end

	return { width = FINDER.width, fromLeft = true, build = Build, onShow = Fill, Refresh = Fill }
end

-- rebuilding the whole page would close the box you're picking from
function Kit.ClearRows(board)
	for _, row in ipairs(board.rows) do
		row.frame:Hide()
		row.frame:SetParent(nil)
	end
	wipe(board.rows)
end

function Kit.SortedProfiles()
	local names = BUI.db:GetProfiles()
	table.sort(names, function(first, second) return first:lower() < second:lower() end)
	return names
end

function Kit.OtherProfiles()
	return tFilter(Kit.SortedProfiles(), function(name) return name ~= BUI.db:GetCurrentProfile() end, true)
end

-- the menu that takes a page's settings out of another profile
function Kit.CopyMenu(ui, parent, copy)
	local function Confirm(name)
		BUILib.Modals.Confirm({
			parent = Kit.Window().frame,
			title = copy.title,
			message = copy.Question(name),
			confirmText = 'Copy',
			cancelText = 'Cancel',
			onConfirm = function()
				copy.Copy(name)
				Kit.RebuildPage()
			end,
		})
	end

	local menu = ui.Dropdown(parent, COPY_WIDTH, function()
		local items = {}
		for index, name in ipairs(copy.Profiles()) do
			items[index] = { text = name, callback = function() Confirm(name) end }
		end
		return items
	end)
	menu.label:SetText('Copy from...')
	BUILib.Layout.RowTip(menu, copy.tip)
	return menu
end

-- how many characters are on a profile, and if you are one of them
function Kit.ProfileUsers(name)
	local count = 0
	for character in pairs(BUI.db.sv.profileKeys) do
		if BUI.SpecProfiles.Uses(character, name) then count = count + 1 end
	end
	return count, BUI.SpecProfiles.Uses(BUI.db.keys.char, name)
end

-- a whole profile is way too long for a row, so only its first line shows
function Kit.LineEdit(window, box, width, inset)
	local scroll = CreateFrame('ScrollFrame', nil, box)
	scroll:SetPoint('TOPLEFT', inset, -inset)
	scroll:SetPoint('BOTTOMRIGHT', -inset, inset)

	local edit = CreateFrame('EditBox', nil, scroll)
	edit:SetMultiLine(true)
	edit:SetMaxLetters(0)
	edit:SetAutoFocus(false)
	BUI.SetFont(edit, BUILib.Font, 11, '')
	edit:SetSpacing(inset)
	-- hidden rows don't know how wide they are
	edit:SetWidth(width - inset * 2)
	window:Paint(edit, 'text')
	window:SetFontRole(edit, 'control')
	scroll:SetScrollChild(edit)

	edit:SetScript('OnEscapePressed', edit.ClearFocus)
	box:EnableMouse(true)
	-- not on the way down, the game takes it away again for a click next to the text
	box:SetScript('OnMouseUp', function() edit:SetFocus() end)
	return edit
end
