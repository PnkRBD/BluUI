local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local Pixel = BUI.Pixel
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
local PREVIEW = { inset = 16, window = 164, most = 3, mostReal = 12, apart = 24, captionY = 17, menu = 122 }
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
local Option, Toggle, Range, Menu, Color = Kit.Option, Kit.Toggle, Kit.Range, Kit.Menu, Kit.Color
local Size, Letters, Cog = Kit.Size, Kit.Letters, Kit.Cog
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
	local option = Option(look, label, key, extra)
	option.default = function() return Themes.Shipped(look, key) end
	return option
end

local function LookRange(label, key, min, max, extra)
	return LookOption(label, key, Mixin({ min = min, max = max, step = 1, width = SLIDER_WIDTH }, extra or {}))
end

local function LookMenu(label, key, entries, extra)
	return LookOption(label, key, Mixin({ entries = entries, width = MENU_WIDTH }, extra or {}))
end

local function LookColor(label, key, extra)
	local swatch = Color(look, label, key, extra)
	swatch.default = function()
		local color = Themes.Shipped(look, key)
		return color[1], color[2], color[3], color[4] or 1
	end
	return swatch
end

-- the same as another setting until you change it
local function LookFollows(label, key, followed, min, max, extra)
	local option = LookRange(label, key, min, max, extra)
	option.get = function() return look[key] or look[followed] end
	option.default = function() return look[followed] end
	return option
end

local function HasChatLook()
	return DamageMeter.HasChatLook(picked)
end

local function IsOff(key)
	return function() return not look[key] end
end

local function ThemeOption()
	local entries = {}
	for index, theme in ipairs(Themes.LIST) do entries[index] = { value = theme.key, text = theme.name } end
	return {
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
	local option = LookRange('Height', 'titleHeight', 16, 40, { step = 2 })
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
	local board = Kit.Board(ui, parent, width, 'Look')
	board:AddTools('Theme', 'Each one keeps the changes you make to it', {
		LookColor('Background color', 'fillColor', { opacity = false, disabled = HasChatLook }),
		LookColor('Border color', 'borderColor', { disabled = HasChatLook }),
		ThemeOption(),
		Cog('Theme', { LookRange('Background opacity', 'opacity', 0, 100, { disabled = HasChatLook }) }),
	}, Apply)
	board:AddTools('Picture', 'Sits behind the bars. Full bars cover it, unless the color behind them is see-through', {
		LookMenu(nil, 'picture', DamageMeter.PictureEntries()),
		Cog('Picture', { LookRange('Picture opacity', 'pictureOpacity', 5, 100, { disabled = function() return look.picture == 'none' end }) }),
	}, Apply)
	return { board }
end

local function TitleGroups(ui, parent, width)
	local board = Kit.Board(ui, parent, width, 'Title bar')
	board:AddTools('Title bar', 'How high it is, where it sits and its text', {
		LookColor('Title bar color', 'titleColor', { disabled = HasChatLook }),
		Size('Title bar', { TitleHeightOption() }),
		Letters('Title bar', {
			LookRange('Text size', 'titleSize', 8, 16),
			LookColor('Text color', 'titleTextColor'),
			LookColor('Fight time color', 'timeColor'),
		}),
		Cog('Title bar', { LookOption('At the bottom', 'titleBottom'), LookOption('Fight time', 'showTime') }),
	}, Apply)
	board:AddTools('Buttons', 'They show when you point at the window', {
		Size('Buttons', { LookRange('Icon size', 'titleIcons', 8, 20, { step = 2 }) }),
		Cog('Buttons', {
			LookOption('Pick a fight', 'showFights'), LookOption('Options', 'showCog'),
			LookOption('Clear', 'showClear'), LookOption('Lock', 'showLock'),
		}),
	}, Apply)
	return { board }
end

local function BarGroups(ui, parent, width)
	local function HasFullBars()
		return Themes.Of(look).behind == true
	end
	local function HasNoTexture()
		local theme = Themes.Of(look)
		return not theme.behind or theme.art ~= nil
	end

	local board = Kit.Board(ui, parent, width, 'Bars')
	board:AddTools('Bars', 'Their size, and which way they go', {
		LookColor('Color behind the bar', 'trackColor'),
		Size('Bars', {
			LookRange('Height', 'rowHeight', 18, 40),
			LookRange('Line thickness', 'lineHeight', 1, 8, { tip = 'Only for thin lines', disabled = HasFullBars }),
		}),
		Cog('Bars', {
			LookMenu('Texture', 'texture', BUI.BuildTextureDropdownItems(BUI.C.GLOBAL_OPTION), { tip = 'Only for full bars', disabled = HasNoTexture }),
			LookRange('Space between', 'rowGap', 0, 10),
			LookOption('Fill from the right', 'fillFromRight'),
			LookOption('First bar at the bottom', 'growUp'),
		}),
	}, Apply)
	board:AddTools('Class colors', 'Off, every bar gets the same color', {
		LookColor('Bar color', 'barColor', { opacity = false, disabled = function() return look.classBars end }),
		Cog('Class colors', { LookRange('Bar opacity', 'barOpacity', 10, 100) }),
		LookOption(nil, 'classBars'),
	}, Apply)
	board:AddTools('My bar', 'Your own bar gets a different color', {
		LookColor('My bar color', 'ownColor', { opacity = false, disabled = IsOff('ownBar') }),
		Cog('My bar', {
			LookFollows('Bar opacity', 'ownOpacity', 'barOpacity', 10, 100, { disabled = IsOff('ownBar') }),
			LookOption('Keep me on screen', 'alwaysMe', { tip = 'When you are too far down the list, the last row is you' }),
		}),
		LookOption(nil, 'ownBar'),
	}, Apply)
	board:AddTools('Total bar', 'Everyone added up', {
		LookColor('Total bar color', 'totalColor', { opacity = false, disabled = IsOff('totalBar') }),
		Cog('Total bar', {
			LookFollows('Bar opacity', 'totalOpacity', 'barOpacity', 10, 100, { disabled = IsOff('totalBar') }),
			LookOption('After the last bar', 'totalLast', { disabled = IsOff('totalBar') }),
		}),
		LookOption(nil, 'totalBar'),
	}, Apply)
	board:AddTools('Outline', 'A line around every bar', {
		LookColor('Outline color', 'edgeColor', { disabled = IsOff('edges') }),
		Cog('Outline', {
			LookRange('Thickness', 'edgeSize', 1, 4, { disabled = IsOff('edges') }),
			LookOption('Around the icons too', 'edgeIcons', { disabled = IsOff('edges') }),
		}),
		LookOption(nil, 'edges'),
	}, Apply)
	board:AddTools('Icons', 'The spec or spell of every bar', {
		Size('Icons', { LookRange('Icon size, %', 'iconSize', 50, 130, { disabled = IsOff('icons') }) }),
		Cog('Icons', { LookOption('On the right side', 'iconsRight', { disabled = IsOff('icons') }) }),
		LookOption(nil, 'icons'),
	}, Apply)
	return { board }
end

local function TextGroups(ui, parent, width)
	local board = Kit.Board(ui, parent, width, 'Text')
	board:AddTools('Font', 'For the names, the numbers and the title', {
		LookMenu(nil, 'font', BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)),
		Letters('Font', { LookMenu('Outline', 'outline', OUTLINES), LookColor('Outline color', 'outlineColor', { opacity = false }) }),
		Cog('Font', { LookOption('Shadow when there is no outline', 'shadow', { disabled = function() return look.outline ~= '' end }) }),
	}, Apply)
	board:AddTools('Names', nil, {
		LookColor('Name color', 'nameColor', { disabled = function() return look.classNames end }),
		Letters('Names', { LookRange('Text size', 'textSize', 8, 18) }),
		Cog('Names', { LookOption('Class color', 'classNames'), LookOption('Rank number', 'ranks'), LookOption('Realm names', 'realms') }),
	}, Apply)
	board:AddTools('Numbers', 'The main one is what the list is sorted by', {
		LookColor('Main number color', 'numberColor', { disabled = function() return look.classNumber end }),
		LookColor('Other numbers color', 'smallNumberColor', { disabled = function() return look.classSmallNumbers end }),
		Letters('Numbers', { LookFollows('Text size', 'numberSize', 'textSize', 8, 18) }),
		Cog('Numbers', {
			LookOption('Main number in class color', 'classNumber'),
			LookOption('Other numbers in class color', 'classSmallNumbers'),
			LookOption('Total', 'showAmount'),
			LookOption('Per second', 'showRate'),
			LookOption('Percent', 'showShare', { tip = 'Shows once the fight is over' }),
			LookOption('More decimals', 'longNumbers', { tip = '81.3M instead of 81M' }),
		}),
	}, Apply)
	return { board }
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
	return {
		label = label, min = limits[1], max = limits[2], step = 1, width = SLIDER_WIDTH,
		get = Current,
		set = function(value)
			if picked then DamageMeter.SetSize(picked, side, value) else DamageMeter.SetAllSizes(side, value) end
		end,
		disabled = IsDecided,
	}
end

-- in pixels, 0 touches the edge
local function EdgeOption(label, edge)
	local function Index()
		return picked or OpenIndexes()[1]
	end
	local function IsTaken()
		local window = DamageMeter.windows[Index()]
		return not IsOn() or not window or window.mirrored or not picked and #DamageMeter.Blocks() > 1
	end
	local function Pixels(value)
		return math.round(Pixel.ToPixels(value))
	end
	return {
		label = label, step = 1, width = SLIDER_WIDTH, noReset = true, disabled = IsTaken,
		tip = 'With more than one window, click the one you want to move in the preview first. Linked ones move together',
		range = function()
			if not DamageMeter.windows[Index()] then return 0, 1 end
			local _, room = DamageMeter.EdgeDistance(Index(), edge)
			return 0, Pixels(room)
		end,
		get = function() return DamageMeter.windows[Index()] and Pixels((DamageMeter.EdgeDistance(Index(), edge))) or 0 end,
		set = function(value) DamageMeter.SetEdgeDistance(Index(), edge, Pixel.FromPixels(value)) end,
	}
end

local function CountOption()
	return {
		label = 'How many', min = 1, max = MOST_WINDOWS, step = 1, width = SLIDER_WIDTH,
		get = function() return #OpenIndexes() end,
		set = function(count)
			local open = DamageMeter.OpenWindows()
			while #open < count do
				DamageMeter.AddWindow(open[#open])
				open = DamageMeter.OpenWindows()
			end
			while #open > count do DamageMeter.CloseWindow(table.remove(open)) end
		end,
	}
end

local function ListOption(label, tip, Read, Write)
	local Fights = DamageMeter.Fights
	local entries = { { value = KEEP, text = 'Leave it' } }
	for _, kinds in ipairs(Fights.KIND_GROUPS) do
		for _, kind in ipairs(kinds) do table.insert(entries, { value = kind, text = Fights.KINDS[kind].name }) end
	end
	return {
		label = label, tip = tip, entries = entries, width = MENU_WIDTH,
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
	}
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
	local board = Kit.Board(ui, parent, width, 'Windows')
	board:AddTools('Windows', 'When they show, where they sit, how big they are and how many you have', {
		Menu(db, 'show', SHOW),
		Kit.Position({ EdgeOption('From the left', 'left'), EdgeOption('From the bottom', 'bottom') }),
		Size('Windows', { SizeOption('Width', 'width'), SizeOption('Height', 'height') }),
		Cog('Windows', {
			CountOption(),
			Range(db, 'Extra rows', 'stretchRows', 1, 35, { tip = 'How many more you get when you pull the title up' }),
			Range(db, 'Stay after combat', 'stayFor', 0, 60, { tip = 'In seconds', disabled = function() return db.show ~= 'combat' end }),
			Option(db, 'Click through', 'clickThrough', { entries = CLICKS_THROUGH, width = MENU_WIDTH, tip = 'Clicks go to the game behind it, only while the windows are locked' }),
			Toggle(db, 'Lock in place', 'locked', { tip = 'Unlocked, drag a window to move it and pull any side to size it. Drop one on the side of another to link them' }),
		}),
	}, Apply)
	board:AddTools('Follow the chat', 'As big as the chat, mirrored also puts it on the other side of the screen. Pull an edge and the size is yours again', {
		Menu(db, 'followChat', FOLLOW_CHAT),
		Cog('Follow the chat', {
			Option(db, 'Same background', 'chatLook', { disabled = function() return db.followChat == 'off' end }),
			Option(db, 'Same title height', 'chatTitle', { disabled = function() return not HasChatLook() end }),
		}),
	}, Apply)
	board:AddTools('Switch the list by itself', 'When your role changes or a boss is done', {
		Cog('Switch the list by itself', {
			RoleOption('As a tank', 'TANK'), RoleOption('As a healer', 'HEALER'), RoleOption('As damage', 'DAMAGER'),
			BossOption('After a boss kill', 'afterKill'), BossOption('After a wipe', 'afterWipe'),
		}),
	}, Apply)
	return { board }
end

local function BehaviorGroups(ui, parent, width)
	local db = Settings()
	local hover = { disabled = function() return not db.hover end }
	local live = { disabled = function() return not db.backToLive end }

	local board = Kit.Board(ui, parent, width, 'Behavior')
	board:AddTools('Update every', 'In seconds, lower is smoother but costs more', {
		Range(db, nil, 'updateEvery', 0.1, 3, { step = 0.1 }),
		-- this page is for all windows, so nobody keeps their own
		Cog('Update every', { Toggle(db, 'Slide to the new length', 'smooth', { onChange = function() Themes.Forget({ 'smooth' }) end }) }),
	}, Apply)
	board:AddTools('Hover panel', 'Spells and targets when you point at a player', {
		Cog('Hover panel', { Range(db, 'Spells in it', 'hoverSpells', 3, 20, hover), Range(db, 'Targets in it', 'hoverTargets', 0, 10, hover) }),
		Toggle(db, nil, 'hover'),
	}, Apply)
	board:AddTools('Back to the live fight', 'What a new fight closes', {
		Cog('Back to the live fight', { Toggle(db, 'Old fights', 'liveFights', live), Toggle(db, 'Spell lists', 'liveSpells', live) }),
		Toggle(db, nil, 'backToLive'),
	}, Apply)
	board:AddTools('Clear by itself', 'When the meter starts over', {
		Cog('Clear by itself', {
			{
				label = 'New dungeon or raid',
				get = function() return C_CVar.GetCVarBool(CLEAR_ON_ENTER) end,
				set = function(value) C_CVar.SetCVar(CLEAR_ON_ENTER, value and '1' or '0') end,
			},
			Toggle(db, 'A key starts', 'clearOnKey'),
			Toggle(db, 'A key or dungeon is done', 'clearOnFinish', { tip = 'The finished run is kept in the fight list, under the skull' }),
			Toggle(db, 'You join a new group', 'clearOnGroup'),
			Toggle(db, 'Ask before clearing', 'confirmClear', { tip = 'So a stray click on the clear button costs nothing' }),
		}),
	}, Apply)
	return { board }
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

-- a profile that never changed its meter has nothing saved
local function CopySources()
	return tFilter(Kit.SortedProfiles(), function(name)
		return name ~= BUI.db:GetCurrentProfile() and BUI.db.profiles[name].damageMeter ~= nil
	end, true)
end

-- right to left, only the ones that do something right now
function Preview:PlaceButtons(count)
	local pane = Pane()
	local canAdd = pane == 'windows' and IsOn()
	local hasOwn = picked ~= nil and LOOK_PANES[pane] == true and Themes.HasOwn(picked)
	local shown = {
		{ self.back, picked ~= nil },
		{ self.copy, not picked and #CopySources() > 0 },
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

local function ConfirmCopy(name)
	local isMirrored = Settings().followChat == 'mirror'
	local windows = isMirrored and 'come along too and stay mirrored to your chat' or 'and where they sit come along too'
	BUILib.Modals.Confirm({
		parent = Kit.Window().frame,
		title = 'Copy damage meter',
		message = ('Replace your damage meter with the one from "%s"? Its windows %s.'):format(name, windows),
		confirmText = 'Copy',
		cancelText = 'Cancel',
		onConfirm = function()
			DamageMeter.CopyFrom(name)
			Kit.RebuildPage()
		end,
	})
end

local function CopyItems()
	local items = {}
	for index, name in ipairs(CopySources()) do
		items[index] = { text = name, callback = function() ConfirmCopy(name) end }
	end
	return items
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
	preview.copy = ui.Dropdown(stage, PREVIEW.menu, CopyItems)
	preview.copy.label:SetText('Copy from...')
	Layout.RowTip(preview.copy, 'Another profile, all of its damage meter settings. It asks first')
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
			preview = { art = PREVIEW_ART, build = BuildPreview },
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
