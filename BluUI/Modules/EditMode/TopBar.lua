local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel
local Kit = BUI.Skinning.Kit
local Layout = BUI.BUILibClient.Layout
local Widget = BUI.BUILibClient.Widget

-- under is the room between it and whatever comes below
local BAR = { height = 60, top = 0.08, under = 15, right = 14, gap = 8, fade = 160, split = 24, room = 12, logo = 64, words = 230, title = 15, text = 11 }
local ACT = { height = 34, pad = 12, text = Panel.TEXT.label }
local TOOL = { width = 50, pad = 16, idle = 0.5 }
local PROGRESS = 2
-- a button that has no icon to tell it from the words beside it
local LIT = 0.1

-- the fight has one of its own in the same spot
local bar, fightBar
local undo, redo, layouts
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

local function PaintTool(tool)
	local isLit = tool.isOn or tool:IsMouseOver()
	tool:SetAlpha(isLit and 1 or TOOL.idle)
	tool.line:SetShown(tool.isOn)
end

local function Tool(icon, name, OnClick)
	local tool = CreateFrame('Button', nil, bar)
	tool.isOn = false
	tool:SetSize(TOOL.width, BAR.height)
	Kit.SharpIcon(tool, icon, 'text'):SetPoint('CENTER')
	tool.line = Panel.OnLine(tool, TOOL.pad)
	tool:SetScript('OnClick', OnClick)
	tool:SetScript('OnEnter', function()
		PaintTool(tool)
		Widget.ShowTip(tool, name)
	end)
	tool:SetScript('OnLeave', function()
		PaintTool(tool)
		Widget.HideTip()
	end)
	return tool
end

local function SwitchTool(icon, key, name)
	switches[key] = Tool(icon, name, function()
		-- or it goes back with the layout you didn't take
		EditMode.CloseLayouts()
		Settings()[key] = not Settings()[key]
		EditMode.RefreshGrid()
		EditMode.Refresh()
	end)
	return switches[key]
end

local function Words(window, title)
	local words = CreateFrame('Frame', nil, window)
	words:SetSize(BAR.words, BAR.height)
	Kit.Text(words, title, BAR.title, 'text'):SetPoint('BOTTOMLEFT', words, 'LEFT', 0, 1)
	window.status = Kit.Text(words, '', BAR.text, 'muted')
	window.status:SetPoint('TOPLEFT', words, 'LEFT', 0, -4)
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
	window.pieces = { Widget.SharpPicture(window, BUI.C.MEDIUM_ICON_PATH, BAR.logo), BAR.gap, Words(window, title), BAR.gap }
	tAppendAll(window.pieces, pieces)
	table.insert(window.pieces, BAR.right)
	Panel.LineUp(window, window.pieces, 0)
end

-- the eye and the number are only there to read, Show all is the button
local function BuildAway()
	away = CreateFrame('Frame', nil, bar)
	away:SetHeight(BAR.height)
	away.count = Panel.WordButton(away, ACT, '', nop, 'eye')
	away.count:EnableMouse(false)
	local showAll = Panel.WordButton(away, ACT, 'Show all', EditMode.ShowHidden)
	local lit = Kit.Fill(showAll, 'text', 'BACKGROUND')
	lit:SetAllPoints()
	lit:SetAlpha(LIT)
	away.pieces = { BAR.room, Layout.BandSplit(away, BAR.split), BAR.room, away.count, showAll }
end

local function Build()
	bar = NewBar()
	undo = Panel.IconButton(bar, 'undo', ACT.height, 'Undo', EditMode.Undo)
	redo = Panel.IconButton(bar, 'redo', ACT.height, 'Redo', EditMode.Redo)
	layouts = Tool('layouts', 'Ready layouts', EditMode.ToggleLayouts)
	BuildAway()

	Fill(bar, 'Edit mode', {
		SwitchTool('magnet', 'snap', 'Snap'), SwitchTool('grid', 'grid', 'Grid'),
		SwitchTool('anchor', 'anchors', 'Show all anchors'), SwitchTool('auras', 'auras', 'Buffs and debuffs'),
		SwitchTool('sound', 'sound', 'Sounds'), SwitchTool('list', 'list', 'List of everything'), layouts, away,
		BAR.room, Layout.BandSplit(bar, BAR.split), BAR.room, undo, BAR.gap, redo,
		BAR.room, Layout.BandSplit(bar, BAR.split), BAR.room,
		Panel.WordButton(bar, ACT, 'Test fight', EditMode.StartFight, 'play'),
		BAR.room, Layout.BandSplit(bar, BAR.split), BAR.room,
		Panel.WordButton(bar, ACT, 'Cancel', EditMode.Cancel, 'cross'),
		Panel.WordButton(bar, ACT, 'Save', EditMode.ToggleSaveBoard, 'check'),
	})
	bar:SetPoint('TOP', 0, -math.round(UIParent:GetHeight() * BAR.top))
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
	return thing and ThingText(thing) or 'Point at a piece, hold Alt to look under'
end

function EditMode.RefreshStatus()
	bar.status:SetText(StatusText())
end
