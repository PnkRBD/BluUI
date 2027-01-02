local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel
local Skin = BUI.Skinning
local Kit = Skin.Kit
local Layout = BUI.BUILibClient.Layout
local Widget = BUI.BUILibClient.Widget

-- under is the room between it and whatever comes below
local BAR = { height = 60, top = 0.08, under = 15, right = 14, gap = 8, fade = 160, split = 24, room = 12, logo = 64, words = 230, title = 15, text = 11, drop = 4 }
local ACT = { height = 34, pad = 12, text = Panel.TEXT.label }
-- off is how faint one is that's off, the ring is what you get around the one you point at
local TOOL = { width = 50, off = 0.42, ring = 36, round = 6, edge = 0.28 }
local PROGRESS = 2
-- what the grid's tooltip says, and how wide the list of its sizes is
local GRID = { tip = 'Grid %d px\nRight-click: sizes', list = 100 }
-- the names of what you hid. it opens under the bar like the grid's sizes, the count itself ends higher up
local HIDDEN = { list = 180, under = BAR.gap + (BAR.height - ACT.height) / 2, icon = BUI.BUILibClient.GetLibMedia('eye') }
-- a button that has no icon to tell it from the words beside it
local LIT = 0.1

-- from the middle of the logo. the icons that are on have it, and the arrow that points at the B
local PINK = { 0.976, 0.004, 0.671 }
-- what the grey line says when you point at nothing, with that arrow in front of it
local IDLE_LINE = 'Hover for hints and keybinds'
-- room is where the words start then, back is from there to the middle of the arrow
local ARROW = { room = 18, back = 12 }
-- what the B tells you when edit mode opens
local HINTS = {
	'Right-click any frame for its settings',
	'Frames stacked on each other get a number, click it to spread them out',
	'Teal frames are anchored to something',
	"Pink button = it's on, grey = off",
	'Click the logo to open BluUI',
}
-- what you do, and what that does
local KEYBINDS = {
	{ 'Drag', 'Move (Shift: no snap)' },
	{ 'Drag an edge', 'Resize (Shift: both sides)' },
	{ 'Right-click', 'Settings' },
	{ 'Arrow keys', 'Nudge 1 px (Shift: 10)' },
	{ 'Hold Alt', 'Hide panels' },
	{ 'Ctrl+Z / Ctrl+Y', 'Undo / Redo' },
	{ 'Esc', 'Back out, then exit' },
}
-- under is the room between the bar and it, its tip stands in there. indent is from the dot of a hint to its words, key is how wide the names of the keys get
local BUBBLE = { width = 330, under = 12, round = 10, fill = 0.97, tip = 12, pad = 16, top = 12, dot = 4, indent = 12, between = 6, split = 8, row = 26, key = 118, bottom = 8, close = 24, edge = 6 }

-- the fight has one of its own in the same spot
local bar, fightBar
local undo, redo, layouts
local bubble
-- its x puts it away until edit mode opens again
local isBubbleShut = false
-- how many you hid and a way to get them back, only there while there are any
local away
local switches = {}

-- nothing else goes higher than this
function EditMode.UnderTopBar()
	return math.round(UIParent:GetHeight() * BAR.top) + BAR.height + BAR.under
end

local function Settings()
	return BUI.GetDB().editMode
end

-- on is the pink of the logo, off is grey. pointing at one only draws the ring, so it never looks on when it's off
local function PaintTool(tool)
	local red, green, blue = 1, 1, 1
	if tool.isOn then red, green, blue = unpack(PINK) end
	tool.icon:SetVertexColor(red, green, blue, tool.isOn and 1 or TOOL.off)
	tool.ring:SetShown(tool:IsMouseOver())
end

local function Tool(icon, name, OnClick)
	local tool = CreateFrame('Button', nil, bar)
	tool.isOn = false
	tool.name = name
	tool:SetSize(TOOL.width, BAR.height)
	tool.icon = Widget.SharpIcon(tool, icon)
	tool.icon:SetPoint('CENTER')
	tool.ring = Widget.DrawOutline(tool, TOOL.round, { 1, 1, 1, TOOL.edge }, 'BACKGROUND', 0)
	tool.ring:ClearAllPoints()
	tool.ring:SetPoint('CENTER')
	tool.ring:SetSize(TOOL.ring, TOOL.ring)
	tool:SetScript('OnClick', OnClick)
	tool:SetScript('OnEnter', function()
		PaintTool(tool)
		Widget.ShowTip(tool, tool.name)
	end)
	tool:SetScript('OnLeave', function()
		PaintTool(tool)
		Widget.HideTip()
	end)
	return tool
end

local function Switch(key)
	-- or it goes back with the layout you didn't take
	EditMode.CloseLayouts()
	Settings()[key] = not Settings()[key]
	EditMode.RefreshGrid()
	EditMode.Refresh()
end

local function SwitchTool(icon, key, name)
	switches[key] = Tool(icon, name, function() Switch(key) end)
	return switches[key]
end

-- a new size is one you want to see, so the grid comes up with it
local function PickGridSize(size)
	EditMode.CloseLayouts()
	local settings = Settings()
	settings.gridSize, settings.grid = size, true
	EditMode.RefreshGrid()
	EditMode.Refresh()
end

local function GridSizes()
	local items = {}
	for index, size in ipairs(EditMode.GRID_SIZES) do
		items[index] = { text = size .. ' px', checked = size == Settings().gridSize, callback = function() PickGridSize(size) end }
	end
	return items
end

-- a click is on and off like the rest, a right-click opens its sizes under it. its name has the size in it, so that comes with every refresh
local function GridTool()
	local tool
	tool = Tool('grid', nil, function(_, button)
		if button ~= 'RightButton' then return Switch('grid') end
		Widget.HideTip()
		Skin.ContextMenu(GridSizes(), { anchor = tool, width = GRID.list, offsetY = -BAR.gap })
	end)
	tool:RegisterForClicks('AnyUp')
	switches.grid = tool
	return tool
end

local function Words(window, title)
	local words = CreateFrame('Frame', nil, window)
	words:SetSize(BAR.words, BAR.height)
	Kit.Text(words, title, BAR.title, 'text'):SetPoint('BOTTOMLEFT', words, 'LEFT', 0, 1)
	window.status = Kit.Text(words, '', BAR.text, 'muted')
	window.status:SetPoint('TOPLEFT', words, 'LEFT', 0, -BAR.drop)
	window.status:SetWidth(BAR.words)
	window.status:SetWordWrap(false)
	return words
end

local function NewBar()
	local window = Panel.Bare(BAR.height)
	Layout.FadedBand(window, BAR.fade)
	return window
end

-- kept, the bar gets lined up again when the part for the hidden ones comes or goes
local function Fill(window, title, pieces)
	window.logo = Widget.SharpPicture(window, BUI.C.MEDIUM_ICON_PATH, BAR.logo)
	window.pieces = { window.logo, BAR.gap, Words(window, title), BAR.gap }
	tAppendAll(window.pieces, pieces)
	table.insert(window.pieces, BAR.right)
	Panel.LineUp(window, window.pieces, 0)
end

local OpenHidden

-- the list stays up for the next one, as long as there is one
local function ShowAgain(thing)
	EditMode.SetHidden({ thing }, false)
	if EditMode.CountHidden(EditMode.things) == 0 then return end
	OpenHidden()
	return true
end

local function HiddenNames()
	local items = {}
	for _, thing in ipairs(EditMode.things) do
		if EditMode.hidden[thing.key] and thing:IsOn() then
			table.insert(items, { text = thing.name, icon = HIDDEN.icon, callback = function() return ShowAgain(thing) end })
		end
	end
	return items
end

function OpenHidden()
	Skin.ContextMenu(HiddenNames(), { anchor = away.count, width = HIDDEN.list, offsetY = -HIDDEN.under })
end

-- the count opens their names and a click on one brings that one back, Show all is for the lot
local function BuildAway()
	away = CreateFrame('Frame', nil, bar)
	away:SetHeight(BAR.height)
	away.count = Panel.WordButton(away, ACT, '', OpenHidden, 'eye')
	local showAll = Panel.WordButton(away, ACT, 'Show all', EditMode.ShowHidden)
	local lit = Kit.Fill(showAll, 'text', 'BACKGROUND')
	lit:SetAllPoints()
	lit:SetAlpha(LIT)
	away.pieces = { BAR.room, Layout.BandSplit(away, BAR.split), BAR.room, away.count, showAll }
end

-- a dot, then the words. tells where the next one starts
local function HintLine(text, top)
	local words = Kit.Text(bubble, text, Panel.TEXT.label, 'text', BUBBLE.width - BUBBLE.pad * 2 - BUBBLE.indent - BUBBLE.close)
	words:SetPoint('TOPLEFT', BUBBLE.pad + BUBBLE.indent, -top)
	local dot = bubble:CreateTexture(nil, 'ARTWORK')
	local red, green, blue = unpack(EditMode.PLUM_EDGE)
	dot:SetColorTexture(red, green, blue)
	dot:SetSize(BUBBLE.dot, BUBBLE.dot)
	-- beside the middle of the first line
	dot:SetPoint('CENTER', bubble, 'TOPLEFT', BUBBLE.pad + BUBBLE.dot / 2, -top - Panel.TEXT.label / 2)
	return top + Kit.Height(words) + BUBBLE.between
end

local function KeybindLine(keybind, top)
	local key = Kit.Text(bubble, keybind[1], Panel.TEXT.label, 'text')
	key:SetPoint('LEFT', bubble, 'TOPLEFT', BUBBLE.pad, -top - BUBBLE.row / 2)
	Kit.Text(bubble, keybind[2], Panel.TEXT.label, 'muted'):SetPoint('LEFT', key, 'LEFT', BUBBLE.key, 0)
	return top + BUBBLE.row
end

local function SplitLine(top)
	local line = bubble:CreateTexture(nil, 'ARTWORK')
	line:SetColorTexture(1, 1, 1, Layout.BAND.line)
	line:SetPoint('TOPLEFT', 0, -top)
	line:SetPoint('TOPRIGHT', 0, -top)
	Widget.HairlineHeight(line)
end

-- dark like the bar. the tip is a square on its corner, half of it under the top edge
local function PaintBubble()
	local band = Layout.BAND
	Widget.DrawCardShape(bubble, BUBBLE.round, { band.shade, band.shade, band.shade, BUBBLE.fill }, { 1, 1, 1, band.line }, 'BACKGROUND', 0, 0)
	local tip = bubble:CreateTexture(nil, 'BORDER')
	tip:SetTexture(Widget.WHITE)
	tip:SetVertexColor(band.shade, band.shade, band.shade)
	tip:SetSize(BUBBLE.tip, BUBBLE.tip)
	tip:SetRotation(math.rad(45))
	tip:SetPoint('CENTER', bubble, 'TOPLEFT', BAR.logo / 2, 0)
end

local function ShutBubble()
	isBubbleShut = true
	bubble:Hide()
end

-- hangs under the B: the hints, a line, the keybinds
local function BuildBubble()
	bubble = CreateFrame('Frame', nil, bar)
	bubble:SetPoint('TOPLEFT', bar, 'BOTTOMLEFT', Panel.INSET, -BUBBLE.under)
	bubble:SetWidth(BUBBLE.width)
	-- the bar can be dragged to the bottom of the screen
	bubble:SetClampedToScreen(true)
	-- or a click on it picks what's under it
	bubble:EnableMouse(true)
	PaintBubble()
	Panel.IconButton(bubble, 'cross', BUBBLE.close, 'Close', ShutBubble):SetPoint('TOPRIGHT', -BUBBLE.edge, -BUBBLE.edge)

	local top = BUBBLE.top
	for _, hint in ipairs(HINTS) do top = HintLine(hint, top) end
	top = top - BUBBLE.between + BUBBLE.split
	SplitLine(top)
	top = top + BUBBLE.between
	for _, keybind in ipairs(KEYBINDS) do top = KeybindLine(keybind, top) end
	bubble:SetHeight(top + BUBBLE.bottom)
end

-- a button on the logo. the bubble comes out while you're on it, a click opens BluUI the way the logo in that window brings you here,
-- and a drag moves the bar like anywhere else on it
local function WatchLogo()
	local spot = CreateFrame('Button', nil, bar)
	spot:SetAllPoints(bar.logo)
	spot:RegisterForClicks('AnyUp')
	spot:RegisterForDrag('LeftButton')
	spot:SetScript('OnEnter', function() bubble:Show() end)
	spot:SetScript('OnLeave', function() bubble:SetShown(not isBubbleShut) end)
	spot:SetScript('OnClick', function() BUI.PageEngine.Show() end)
	spot:SetScript('OnDragStart', function() bar:GetScript('OnDragStart')(bar) end)
	spot:SetScript('OnDragStop', function() bar:GetScript('OnDragStop')(bar) end)
end

-- the play picture the other way around. it stands in front of the grey line and points at the B
local function BuildArrow()
	bar.arrow = Widget.SharpIcon(bar.status:GetParent(), 'play')
	bar.arrow:SetTexCoord(1, 0, 0, 1)
	bar.arrow:SetVertexColor(unpack(PINK))
	bar.arrow:SetPoint('CENTER', bar.status, 'LEFT', -ARROW.back, 0)
end

-- up every time edit mode opens. after its x the B still brings it out for as long as you hover it
function EditMode.ShowBubble()
	isBubbleShut = false
	bubble:Show()
end

local function Build()
	bar = NewBar()
	undo = Panel.IconButton(bar, 'undo', ACT.height, 'Undo', EditMode.Undo)
	redo = Panel.IconButton(bar, 'redo', ACT.height, 'Redo', EditMode.Redo)
	layouts = Tool('layouts', 'Ready layouts', EditMode.ToggleLayouts)
	BuildAway()

	Fill(bar, 'Edit mode', {
		SwitchTool('magnet', 'snap', 'Snap'), GridTool(),
		SwitchTool('anchor', 'anchors', 'Show all anchors'), SwitchTool('auras', 'auras', 'Buffs and debuffs'),
		SwitchTool('sound', 'sound', 'Sounds'), layouts, away,
		BAR.room, Layout.BandSplit(bar, BAR.split), BAR.room, undo, BAR.gap, redo,
		BAR.room, Layout.BandSplit(bar, BAR.split), BAR.room,
		Panel.WordButton(bar, ACT, 'Test fight', EditMode.StartFight, 'play'),
		BAR.room, Layout.BandSplit(bar, BAR.split), BAR.room,
		Panel.WordButton(bar, ACT, 'Cancel', EditMode.Cancel, 'cross'),
		Panel.WordButton(bar, ACT, 'Save', EditMode.ToggleSaveBoard, 'check'),
	})
	bar:SetPoint('TOP', 0, -math.round(UIParent:GetHeight() * BAR.top))
	BuildBubble()
	WatchLogo()
	BuildArrow()
end

local function BuildFightBar()
	fightBar = NewBar()
	local stop = Panel.WordButton(fightBar, ACT, 'Stop', EditMode.StopFight, 'stop')
	Fill(fightBar, 'Test fight', { Layout.BandSplit(fightBar, BAR.split), BAR.room, stop })
	fightBar.status:SetText('Watch what comes up and where')
	fightBar.progress = Kit.Fill(fightBar, 'text', 'OVERLAY')
	fightBar.progress:SetPoint('BOTTOMLEFT')
	fightBar.progress:SetHeight(PROGRESS)
end

-- part goes from 0 to 1
function EditMode.ShowFightProgress(part)
	fightBar.progress:SetWidth(math.max(1, fightBar:GetWidth() * part))
end

function EditMode.ShowFightBar(isShown)
	if isShown and not fightBar then BuildFightBar() end
	if fightBar then fightBar:SetShown(isShown) end
	bar:SetShown(not isShown)
	if not isShown then return end
	-- you can drag the other one
	fightBar:ClearAllPoints()
	fightBar:SetPoint('TOP', bar)
end

-- the number changes how wide it is, so everything after it moves
local function ShowAway()
	local count = EditMode.CountHidden(EditMode.things)
	if count == away.shown then return end
	away.shown = count
	away:SetShown(count > 0)
	away.count.SetWord(count .. ' hidden')
	Panel.LineUp(away, away.pieces, 0, 0)
	Panel.LineUp(bar, bar.pieces, 0)
end

local function PaintSwitch(tool, isOn)
	tool.isOn = isOn
	PaintTool(tool)
end

function EditMode.RefreshTopBar()
	if not bar then Build() end
	Panel.SetUsable(undo, EditMode.CanUndo())
	Panel.SetUsable(redo, EditMode.CanRedo())
	for key, tool in pairs(switches) do PaintSwitch(tool, Settings()[key]) end
	switches.grid.name = GRID.tip:format(Settings().gridSize)
	PaintSwitch(layouts, EditMode.mode == 'layouts')
	ShowAway()
end

local function PullText()
	local place = EditMode.SideText(EditMode.pullSide, EditMode.pullOver.name)
	return ('%s goes %s'):format(Panel.White(EditMode.selected.name), (place:gsub('^%u', string.lower)))
end

local function ThingText(thing)
	local text = Panel.White(thing.name)
	local _, _, width, height = thing:Rect()
	if width then text = ('%s  %d x %d'):format(text, math.round(width), math.round(height)) end
	if EditMode.IsStretching() then return text .. '  Shift for both sides' end
	local parent = thing:Parent()
	return parent and text .. '  on ' .. parent.name or text
end

-- what you're doing, or else what you point at, or else the one you picked
local function StatusText()
	if EditMode.pullOver then return PullText() end
	if EditMode.IsAiming() then return 'Click where it should go, Esc to stop' end
	local thing = EditMode.pointed or EditMode.selected
	return thing and ThingText(thing)
end

-- with nothing to tell, the line says what the B is for and the arrow comes in front of it
function EditMode.RefreshStatus()
	local text = StatusText()
	bar.arrow:SetShown(not text)
	bar.status:SetPoint('TOPLEFT', bar.status:GetParent(), 'LEFT', text and 0 or ARROW.room, -BAR.drop)
	bar.status:SetText(text or IDLE_LINE)
end
