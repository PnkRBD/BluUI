local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local Widget = BUILib.Widget

local RAIL_GROUPS = {
	{ title = 'Damage meter', items = {
		{ id = 'look', label = 'Look', icon = 'palette' },
		{ id = 'title', label = 'Title bar', icon = 'textbar' },
		{ id = 'bars', label = 'Bars', icon = 'meter' },
		{ id = 'text', label = 'Text', icon = 'text' },
		{ id = 'windows', label = 'Windows', icon = 'layout' },
		{ id = 'behavior', label = 'Behavior', icon = 'cog' },
	} },
}
local TAB_IDS = { 'look', 'title', 'bars', 'text', 'windows', 'behavior' }
local LOOK_PANES = { look = true, title = true, bars = true, text = true }
local PAGE_WIDTH = 960
local MENU_WIDTH = 150
local SLIDER_WIDTH = 184

-- more than three get too thin to see anything, the mouse wheel shows the rest
local PREVIEW = { height = 232, inset = 16, window = 164, most = 3, mostReal = 12, apart = 24, captionY = 17 }
-- same cottage as the cursor page
local PREVIEW_ART = { atlas = 'housing-dashboard-bg-empty', top = 0.15, shade = 0.85 }

-- the slider stops here, the right-click menu doesn't
local MOST_WINDOWS = 10
-- the game does this one itself, we only flip its setting
local CLEAR_ON_ENTER = 'damageMeterResetOnNewInstance'

local SHOW = {
	{ value = 'always', text = 'Always' },
	{ value = 'combat', text = 'In combat' },
	{ value = 'group', text = 'In a group' },
	{ value = 'instance', text = 'Dungeons, raids' },
}
local FOLLOW_CHAT = {
	{ value = 'off', text = 'Off' },
	{ value = 'size', text = 'Same size' },
	{ value = 'mirror', text = 'Mirrored' },
	{ value = 'look', text = 'Only its look' },
}
local CLICKS_THROUGH = {
	{ value = 'never', text = 'Never' },
	{ value = 'combat', text = 'In a fight' },
	{ value = 'always', text = 'Always' },
}
local OUTLINES = {
	{ value = BUI.C.GLOBAL_OPTION, text = 'Same as BluUI' },
	{ value = '', text = 'None' },
	{ value = 'OUTLINE', text = 'Outline' },
	{ value = 'THICKOUTLINE', text = 'Thick outline' },
}
local KEEP, MIXED = 'keep', 'Different'

local Kit = BUI.OptionsKit
local Option, Toggle, Color = Kit.Option, Kit.Toggle, Kit.Color
local DamageMeter = BUI.DamageMeter
local Themes = DamageMeter.Themes
local rail, preview
-- the window you clicked in the preview, nil changes all of them
local picked

local function Settings()
	return BUI.GetDB().damageMeter
end

local function IsOn()
	return BUI.IsModuleEnabled('damageMeter')
end

local function OpenIndexes()
	local open = {}
	for index, choice in ipairs(Settings().windows) do
		if index == 1 or choice.shown then table.insert(open, index) end
	end
	return open
end

local function ListName(index)
	return DamageMeter.Fights.KINDS[Settings().windows[index].kind].name
end

-- a window gets its own look once you change something on it, not when you click it
local function LookToChange()
	if not picked then return Settings() end
	local choice = Settings().windows[picked]
	choice.own = choice.own or { looks = {} }
	return Themes.SettingsOf(picked)
end

local look = setmetatable({}, {
	__index = function(_, setting) return (picked and Themes.SettingsOf(picked) or Settings())[setting] end,
	__newindex = function(_, setting, value)
		LookToChange()[setting] = value
		if not picked then Themes.Forget({ setting }) end
	end,
})

local function Apply()
	DamageMeter.Refresh()
	preview:Refresh()
end

-- reset goes back to what the theme ships with
local function LookOption(label, key, extra)
	extra = extra or {}
	extra.default = function() return Themes.Shipped(look, key) end
	return Option(look, label, key, extra)
end

local function LookColor(label, key, extra)
	extra = extra or {}
	extra.default = function()
		local color = Themes.Shipped(look, key)
		return color[1], color[2], color[3], color[4] or 1
	end
	return Color(look, label, key, extra)
end

local function Range(min, max, step, extra)
	return Mixin({ min = min, max = max, step = step or 1, width = SLIDER_WIDTH }, extra or {})
end

local function Menu(entries, extra)
	return Mixin({ entries = entries, width = MENU_WIDTH }, extra or {})
end

local function HasChatLook()
	return DamageMeter.HasChatLook(picked)
end

local function FollowsNothing()
	return Settings().followChat == 'off'
end

local function Group(ui, parent, width, title, rows)
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, { compact = true, title = title }))
	for _, options in ipairs(rows) do Kit.AddRow(board, options, Apply) end
	return board
end

local function ThemeOption()
	local entries = {}
	for index, theme in ipairs(Themes.LIST) do entries[index] = { value = theme.key, text = theme.name } end
	return {
		label = 'Theme',
		tip = 'Each one keeps the changes you make to it',
		entries = entries,
		width = MENU_WIDTH,
		get = function() return look.theme end,
		set = function(value)
			if picked then Themes.Pick(LookToChange(), value) else Themes.PickForAll(value) end
		end,
		default = function() return 'thin' end,
	}
end

-- the chat's height while it matches that, moving the slider makes it your own
local function TitleHeightOption()
	local option = LookOption('Title height', 'titleHeight', Range(16, 40, 2))
	local Get, Set, Shipped = option.get, option.set, option.default
	local function ChatHeight()
		return IsOn() and DamageMeter.ChatTitleHeight(picked)
	end
	option.get = function() return ChatHeight() or Get() end
	option.default = function() return ChatHeight() or Shipped() end
	option.set = function(height)
		if ChatHeight() then Settings().chatTitle = false end
		Set(height)
	end
	return option
end

local function LookGroups(ui, parent, width)
	local pictures = DamageMeter.PictureEntries()
	return {
		Group(ui, parent, width, 'Theme', {
			{ ThemeOption() },
			{
				LookOption('Background opacity', 'opacity', Range(0, 100, 1, { disabled = HasChatLook })),
				LookColor('Background color', 'fillColor', { opacity = false, disabled = HasChatLook }),
			},
			{
				LookOption('Picture', 'picture', Menu(pictures, { tip = 'Sits behind the bars. Full bars cover it, unless the color behind them is see-through' })),
				LookOption('Picture opacity', 'pictureOpacity', Range(5, 100, 1, { disabled = function() return look.picture == 'none' end })),
			},
			{ LookColor('Border color', 'borderColor', { disabled = HasChatLook }) },
		}),
	}
end

local function TitleGroups(ui, parent, width)
	return {
		Group(ui, parent, width, 'Title bar', {
			{ TitleHeightOption(), LookColor('Title bar color', 'titleColor', { disabled = HasChatLook }) },
			{ LookOption('Title at the bottom', 'titleBottom'), LookOption('Fight time', 'showTime') },
			{ LookOption('Title text size', 'titleSize', Range(8, 16)), LookColor('Title color', 'titleTextColor') },
		}),
		Group(ui, parent, width, 'Buttons', {
			{ LookOption('Icon size', 'titleIcons', Range(8, 20, 2)) },
			{ LookOption('Pick a fight button', 'showFights'), LookOption('Clear button', 'showClear') },
			{ LookOption('Options button', 'showCog'), LookOption('Lock button', 'showLock') },
		}),
	}
end

local function BarGroups(ui, parent, width)
	local textures = BUI.BuildTextureDropdownItems(BUI.C.GLOBAL_OPTION)
	local function HasFullBars()
		return Themes.Of(look).behind == true
	end
	local function HasNoTexture()
		local theme = Themes.Of(look)
		return not theme.behind or theme.art ~= nil
	end
	local function IsOff(key)
		return function() return not look[key] end
	end
	return {
		Group(ui, parent, width, 'Size', {
			{ LookOption('Bar height', 'rowHeight', Range(18, 40)), LookOption('Space between', 'rowGap', Range(0, 10)) },
			{
				LookOption('Line thickness', 'lineHeight', Range(1, 8, 1, { tip = 'Only for thin lines', disabled = HasFullBars })),
				LookOption('Bar opacity', 'barOpacity', Range(10, 100)),
			},
			{
				LookOption('Texture', 'texture', Menu(textures, { tip = 'Only for full bars', disabled = HasNoTexture })),
				LookColor('Color behind the bar', 'trackColor'),
			},
		}),
		Group(ui, parent, width, 'Colors', {
			{
				LookOption('Class colors', 'classBars'),
				LookColor('Bar color', 'barColor', { opacity = false, disabled = function() return look.classBars end }),
			},
			{
				LookOption('Total bar', 'totalBar', { tip = 'Everyone added up, before the first bar' }),
				LookColor('Total bar color', 'totalColor', { opacity = false, disabled = IsOff('totalBar') }),
			},
			{ LookOption('Outline', 'edges', { tip = 'A thin line around every bar and icon' }), LookColor('Outline color', 'edgeColor', { disabled = IsOff('edges') }) },
		}),
		Group(ui, parent, width, 'You', {
			{ LookOption('Keep me on screen', 'alwaysMe', { tip = 'When you are too far down the list, the last row is you' }) },
			{
				LookOption('Different color for my bar', 'ownBar'),
				LookColor('My bar color', 'ownColor', { opacity = false, disabled = IsOff('ownBar') }),
			},
		}),
		Group(ui, parent, width, 'Icons', {
			{ LookOption('Icons', 'icons'), LookOption('Icon size, %', 'iconSize', Range(50, 130, 1, { disabled = IsOff('icons') })) },
		}),
		Group(ui, parent, width, 'Direction', {
			{ LookOption('Fill from the right', 'fillFromRight'), LookOption('First bar at the bottom', 'growUp') },
			{ LookOption('Slide to the new length', 'smooth') },
		}),
	}
end

local function TextGroups(ui, parent, width)
	local fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	return {
		Group(ui, parent, width, 'Font', {
			{ LookOption('Font', 'font', Menu(fonts)), LookOption('Outline', 'outline', Menu(OUTLINES)) },
			{ LookOption('Text size', 'textSize', Range(8, 18)), LookColor('Outline color', 'outlineColor', { opacity = false }) },
			{ LookOption('Shadow when there is no outline', 'shadow', { disabled = function() return look.outline ~= '' end }) },
		}),
		Group(ui, parent, width, 'Names', {
			{ LookOption('Rank number', 'ranks'), LookOption('Realm names', 'realms') },
			{ LookOption('Class colored names', 'classNames'), LookColor('Name color', 'nameColor', { disabled = function() return look.classNames end }) },
		}),
		Group(ui, parent, width, 'Numbers', {
			{ LookOption('Total', 'showAmount'), LookOption('Per second', 'showRate') },
			{
				LookOption('Percent', 'showShare', { tip = 'Shows once the fight is over' }),
				LookOption('One more digit', 'longNumbers', { tip = '81.3M instead of 81M' }),
			},
			{ LookColor('Main number color', 'numberColor'), LookColor('Other numbers color', 'smallNumberColor') },
		}),
	}
end

local function IndexesToChange()
	return picked and { picked } or OpenIndexes()
end

local function SizeOption(label, side)
	local limits = DamageMeter.LIMITS[side]
	local function IsDecided()
		local index = picked or 1
		local window = DamageMeter.windows[index]
		-- following the chat they split its size, changing all of them at once does nothing
		if not picked and window and window.fitted then return true end
		return DamageMeter.ChatDecides(index, side)
	end
	local function Current()
		local index = picked or 1
		if not IsDecided() then return math.round(Settings().windows[index][side]) end
		local width, height = DamageMeter.windows[index]:Size()
		return math.round(side == 'width' and width or height)
	end
	return Range(limits[1], limits[2], 1, {
		label = label,
		get = Current,
		set = function(value)
			if picked then DamageMeter.SetSize(picked, side, value) else DamageMeter.SetAllSizes(side, value) end
		end,
		disabled = IsDecided,
	})
end

local function CountOption()
	return Range(1, MOST_WINDOWS, 1, {
		label = 'How many',
		get = function() return #OpenIndexes() end,
		set = function(count)
			local open = DamageMeter.OpenWindows()
			while #open < count do
				DamageMeter.AddWindow(open[#open])
				open = DamageMeter.OpenWindows()
			end
			while #open > count do DamageMeter.CloseWindow(table.remove(open)) end
		end,
	})
end

local function ListOption(label, tip, Read, Write)
	local Fights = DamageMeter.Fights
	local entries = { { value = KEEP, text = 'Leave it' } }
	for _, kinds in ipairs(Fights.KIND_GROUPS) do
		for _, kind in ipairs(kinds) do table.insert(entries, { value = kind, text = Fights.KINDS[kind].name }) end
	end
	return Menu(entries, {
		label = label,
		tip = tip,
		get = function()
			local list
			for _, index in ipairs(IndexesToChange()) do
				local own = Read(Settings().windows[index]) or KEEP
				if list and list ~= own then return MIXED end
				list = own
			end
			return list
		end,
		set = function(value)
			for _, index in ipairs(IndexesToChange()) do Write(Settings().windows[index], value ~= KEEP and value or nil) end
		end,
		default = function() return KEEP end,
	})
end

local function RoleOption(label, role)
	return ListOption(label, 'What it shows when you change to this role', function(choice)
		return choice.byRole and choice.byRole[role]
	end, function(choice, kind)
		choice.byRole = choice.byRole or {}
		choice.byRole[role] = kind
		-- forget the last one, so it switches right away
		choice.role = nil
	end)
end

local function BossOption(label, key)
	return ListOption(label, 'Until the next fight', function(choice)
		return choice[key]
	end, function(choice, kind)
		choice[key] = kind
	end)
end

local function WindowGroups(ui, parent, width)
	local db = Settings()
	return {
		Group(ui, parent, width, 'When they show', {
			{
				Option(db, 'Show', 'show', Menu(SHOW)),
				Option(db, 'Stay after combat', 'stayFor', Range(0, 60, 1, { tip = 'In seconds', disabled = function() return db.show ~= 'combat' end })),
			},
			{
				Option(db, 'Lock in place', 'locked', { tip = 'Unlocked, drag a window to move it and pull any side to size it. Drop one on the side of another to link them' }),
				Option(db, 'Click through', 'clickThrough', Menu(CLICKS_THROUGH, { tip = 'Clicks go to the game behind it, only while the windows are locked' })),
			},
		}),
		Group(ui, parent, width, 'Windows', {
			{ CountOption(), Option(db, 'Extra rows', 'stretchRows', Range(1, 35, 1, { tip = 'How many more you get when you pull the title up' })) },
			{ SizeOption('Width', 'width'), SizeOption('Height', 'height') },
		}),
		Group(ui, parent, width, 'Chat', {
			{
				Option(db, 'Follow the chat', 'followChat', Menu(FOLLOW_CHAT, { tip = 'As big as the chat, mirrored also puts it on the other side of the screen. Pull an edge and the size is yours again' })),
				Option(db, 'Same background', 'chatLook', { disabled = FollowsNothing }),
			},
			{ Option(db, 'Same title height', 'chatTitle', { disabled = function() return not HasChatLook() end }) },
		}),
		Group(ui, parent, width, 'Switch the list by itself', {
			{ RoleOption('As a tank', 'TANK'), RoleOption('As a healer', 'HEALER') },
			{ RoleOption('As damage', 'DAMAGER'), BossOption('After a boss kill', 'afterKill') },
			{ BossOption('After a wipe', 'afterWipe') },
		}),
	}
end

local function BehaviorGroups(ui, parent, width)
	local db = Settings()
	local function HasNoHover()
		return not db.hover
	end
	return {
		Group(ui, parent, width, 'While you fight', {
			{
				Option(db, 'Update every', 'updateEvery', Range(0.1, 3, 0.1, { tip = 'In seconds, lower is smoother but costs more' })),
				Toggle(db, 'Back to the live fight', 'backToLive', { tip = 'A new fight closes old fights and spell lists' }),
			},
		}),
		Group(ui, parent, width, 'Hover panel', {
			{
				Toggle(db, 'Hover panel', 'hover', { tip = 'Spells and targets when you point at a player' }),
				Option(db, 'Spells in it', 'hoverSpells', Range(3, 20, 1, { disabled = HasNoHover })),
			},
			{ Option(db, 'Targets in it', 'hoverTargets', Range(0, 10, 1, { disabled = HasNoHover })) },
		}),
		Group(ui, parent, width, 'Clear by itself', {
			{
				{
					label = 'New dungeon or raid',
					get = function() return C_CVar.GetCVarBool(CLEAR_ON_ENTER) end,
					set = function(value) C_CVar.SetCVar(CLEAR_ON_ENTER, value and '1' or '0') end,
				},
				Option(db, 'A key starts', 'clearOnKey'),
			},
			{
				Option(db, 'A key or dungeon is done', 'clearOnFinish', { tip = 'The finished run is kept in the fight list, under the skull' }),
				Option(db, 'You join a new group', 'clearOnGroup'),
			},
			{ Toggle(db, 'Ask before clearing', 'confirmClear', { tip = 'So a stray click on the clear button costs nothing' }) },
		}),
	}
end

local PANES = {
	look = LookGroups,
	title = TitleGroups,
	bars = BarGroups,
	text = TextGroups,
	windows = WindowGroups,
	behavior = BehaviorGroups,
}

local Preview = {}

function Preview:Pick(index)
	if picked == index then index = nil end
	picked = index
	Kit.Repaint()
end

function Preview:Scroll(delta)
	self.first = self.first - delta
	self:Refresh()
end

local function Edge(cover)
	local edge = CreateFrame('Frame', nil, cover)
	edge:SetAllPoints()
	for _, line in ipairs(DamageMeter.BuildLines(edge, edge, 'OVERLAY')) do line:SetColorTexture(1, 1, 1) end
	return edge
end

-- a real meter window with a sheet over it, so a click picks it instead of opening a list
function Preview:BuildSlot(position)
	local window = DamageMeter.NewWindow(1, self.stage)
	window.grip:Hide()
	window:HideBars()

	local cover = CreateFrame('Button', nil, window.frame)
	cover:SetAllPoints()
	cover:SetFrameLevel(window.frame:GetFrameLevel() + 20)
	cover.edge = Edge(cover)
	cover:SetScript('OnClick', function() self:Pick(window.index) end)
	cover:SetScript('OnEnter', function() self:PaintEdges() end)
	cover:SetScript('OnLeave', function() self:PaintEdges() end)
	self.slots[position] = { window = window, cover = cover }
	return self.slots[position]
end

function Preview:PaintEdges()
	for _, slot in ipairs(self.slots) do
		local isPicked = slot.window.index == picked
		slot.cover.edge:SetShown(isPicked or slot.cover:IsMouseOver() and slot.cover:IsEnabled())
		slot.cover.edge:SetAlpha(isPicked and 1 or 0.55)
	end
end

local function Pane()
	return rail and TAB_IDS[rail.adapter.currentTab]
end

-- a meter that's off has nothing on your screen
local function IsReal()
	return Pane() == 'windows' and IsOn()
end

local function MostShown()
	return IsReal() and PREVIEW.mostReal or PREVIEW.most
end

function Preview:Caption(count)
	local pane = Pane()
	if count == 1 then return 'Your window, with test numbers' end
	if pane == 'behavior' then return 'These are the same for every window' end
	if not picked and count > MostShown() then return 'Changing all windows. Click one to change only that one, scroll for the rest' end
	if not picked then
		local click = pane == 'windows' and 'change or remove' or 'change only'
		return ('Changing %s. Click one to %s that one'):format(count == 2 and 'both windows' or 'all windows', click)
	end
	if pane == 'windows' then return 'Changing the size and list of ' .. ListName(picked) end
	return 'Changing only ' .. ListName(picked)
end

-- right to left, only the ones that do something right now
function Preview:PlaceButtons(count)
	local pane = Pane()
	local canAdd = pane == 'windows' and IsOn()
	local hasOwn = picked ~= nil and LOOK_PANES[pane] == true and Themes.HasOwn(picked)
	local shown = {
		{ self.back, picked ~= nil },
		{ self.remove, canAdd and picked ~= nil and count > 1 },
		{ self.drop, hasOwn },
		{ self.force, hasOwn },
		{ self.add, canAdd and count < DamageMeter.MOST_WINDOWS },
	}
	local right = PREVIEW.inset
	for _, entry in ipairs(shown) do
		local button, isShown = unpack(entry)
		button:SetShown(isShown)
		if isShown then
			button:SetPoint('TOPRIGHT', -right, -10)
			right = right + button:GetWidth() + 8
		end
	end
end

local function IsBefore(first, second)
	local one, other = DamageMeter.windows[first].frame, DamageMeter.windows[second].frame
	local left, otherLeft = math.round(one:GetLeft()), math.round(other:GetLeft())
	if left ~= otherLeft then return left < otherLeft end
	return one:GetTop() > other:GetTop()
end

-- left to right like on your screen, the numbers only say which one you made first
local function InScreenOrder()
	local open = OpenIndexes()
	-- a meter that's off has no windows to look at
	for _, index in ipairs(open) do
		if not DamageMeter.windows[index] then return open end
	end
	table.sort(open, IsBefore)
	return open
end

-- in a line, as big as the box allows
local function InLine(indexes, room)
	local width, boxes = math.floor(room / #indexes), {}
	for position, index in ipairs(indexes) do
		boxes[index] = { left = (position - 1) * width, bottom = 0, width = width, height = PREVIEW.window }
	end
	return boxes, width * #indexes, PREVIEW.window
end

-- their real sizes, and linked ones sit together the way they do on your screen
local function AsOnScreen(indexes)
	local boxes, right, tallest = {}, 0, 0
	for _, rows in ipairs(DamageMeter.Blocks()) do
		local edges, isShown = DamageMeter.Edges(rows), false
		for _, window in ipairs(DamageMeter.Flat(rows)) do
			if tContains(indexes, window.index) then
				local frame = window.frame
				local width, height = frame:GetSize()
				boxes[window.index] = { left = right + frame:GetLeft() - edges.left, bottom = frame:GetBottom() - edges.bottom, width = width, height = height }
				isShown = true
			end
		end
		if isShown then
			right = right + edges.right - edges.left + PREVIEW.apart
			tallest = math.max(tallest, edges.top - edges.bottom)
		end
	end
	return boxes, right - PREVIEW.apart, tallest
end

-- shrunk until they fit. the other pages fill the box, or you can't read the text
function Preview:Boxes(indexes)
	local room = self.width - PREVIEW.inset * 2
	local boxes, width, height
	if IsReal() then boxes, width, height = AsOnScreen(indexes) else boxes, width, height = InLine(indexes, room) end
	local scale = math.min(1, room / width, PREVIEW.window / height)
	return boxes, scale, PREVIEW.inset + (room - width * scale) / 2
end

function Preview:FillSlot(slot, index, size)
	local window, real = slot.window, DamageMeter.windows[index]
	window.index = index
	window.chatLook = real and real.chatLook
	window.fitted = size
	window:Style()
	window:Draw()
end

function Preview:Refresh()
	local open = InScreenOrder()
	local shown = math.min(#open, MostShown())
	self.first = math.clamp(self.first, 1, #open - shown + 1)
	self.caption:SetText(self:Caption(#open))
	self:PlaceButtons(#open)

	local indexes = { unpack(open, self.first, self.first + shown - 1) }
	local boxes, scale, left = self:Boxes(indexes)
	for position, index in ipairs(indexes) do
		local slot = self.slots[position] or self:BuildSlot(position)
		local frame = slot.window.frame
		frame:SetScale(scale)
		local box = boxes[index]
		frame:SetPoint('BOTTOMLEFT', left / scale + box.left, PREVIEW.inset / scale + box.bottom)
		self:FillSlot(slot, index, box)
		slot.cover:SetEnabled(#open > 1)
	end
	for position, slot in ipairs(self.slots) do slot.window.frame:SetShown(position <= shown) end

	-- the lines are one pixel at the old size
	if scale ~= self.scale then Widget.RefreshHairlines() end
	self.scale = scale
	self:PaintEdges()
end

function Preview:DrawBars()
	for _, slot in ipairs(self.slots) do
		if slot.window.frame:IsShown() then DamageMeter.DrawTest(slot.window) end
	end
end

local function AddWindow()
	local open = DamageMeter.OpenWindows()
	DamageMeter.AddWindow(picked and DamageMeter.windows[picked] or open[#open])
end

local function RemoveWindow()
	local window = DamageMeter.windows[picked]
	picked = nil
	DamageMeter.CloseWindow(window)
end

local function UseEverywhere()
	Themes.UseEverywhere(picked)
	picked = nil
	Apply()
	Kit.Repaint()
end

local function DropOwnLook()
	Settings().windows[picked].own = nil
	Apply()
	Kit.Repaint()
end

local function BuildPreview(card, ui)
	local stage = CreateFrame('Frame', nil, card)
	stage:SetAllPoints()
	stage:SetClipsChildren(true)
	stage:EnableMouseWheel(true)
	preview = Mixin({ stage = stage, width = card:GetWidth(), slots = {}, first = 1 }, Preview)
	stage:SetScript('OnMouseWheel', function(_, delta) preview:Scroll(delta) end)

	preview.caption = ui.Shadowed(stage, '', 12)
	preview.caption:SetPoint('TOPLEFT', PREVIEW.inset, -PREVIEW.captionY)
	preview.back = ui.Button(stage, 'Back to all', 'control', function() preview:Pick() end)
	preview.remove = ui.Button(stage, 'Remove', 'control', RemoveWindow)
	preview.drop = ui.Button(stage, 'Same as the rest', 'control', DropOwnLook)
	preview.force = ui.Button(stage, 'Use on all windows', 'control', UseEverywhere)
	preview.add = ui.Button(stage, 'Add a window', 'control', AddWindow)
	ui.Bind(stage, function() preview:Refresh() end)
end

local function PlayPreview()
	if preview.stage:IsVisible() then preview:DrawBars() end
end

-- a closed window can't be the one you're changing
local function WindowsChanged()
	if picked and not tContains(OpenIndexes(), picked) then picked = nil end
	Kit.Repaint()
end

BUI.PageEngine.RegisterPage('damagemeter', {
	title = 'Damage meter',
	buttonText = 'Damage meter',
	icon = 'meter',
	OnBuild = function(pageFrame)
		picked, rail = nil, nil
		local page = Layout.Page(pageFrame, PAGE_WIDTH)
		rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
			plain = true,
			title = 'Damage meter',
			placeholder = 'Search damage meter settings...',
			disabled = function() return not IsOn() end,
			tools = {
				{ icon = 'eye', tooltip = 'Play a test fight, in here and on your real windows', get = DamageMeter.IsTesting, set = DamageMeter.SetTesting },
				{ icon = 'enable', get = IsOn, set = function(value) BUI.SetModuleEnabled('damageMeter', value) end },
			},
			preview = { height = PREVIEW.height, art = PREVIEW_ART, build = BuildPreview },
			tabs = TAB_IDS,
			rail = { groups = RAIL_GROUPS, tall = true },
			build = function(ui, _, parent, width, item)
				return PANES[item.id](ui, parent, width)
			end,
		})
		-- the caption depends on the pane
		hooksecurefunc(rail, 'Select', Kit.Repaint)
		BUI.OnModuleChange('damageMeterLook', Kit.Repaint)
		BUI.OnModuleChange('damageMeterTest', PlayPreview)
		BUI.OnModuleChange('damageMeterWindows', WindowsChanged)
		BUI.OnModuleChange('damageMeterLists', WindowsChanged)
		pageFrame._page = rail.adapter
		page:AutoRefresh()
	end,
	OnHide = function()
		if DamageMeter.IsTesting() then DamageMeter.SetTesting(false) end
	end,
})
