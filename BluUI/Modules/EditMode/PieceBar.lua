local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel
local Skin = BUI.Skinning
local Kit = Skin.Kit
local Layout = BUI.BUILibClient.Layout
local Widget = BUI.BUILibClient.Widget

-- off leaves room for the pin
local BAR = { height = 44, gap = 4, room = 6, split = 20, off = 42, edge = 8 }
local WORD = { height = 28, text = Panel.TEXT.label, pad = 8 }
-- tallest is the menu with everything in it
local MORE = { width = 130, lift = 12, tallest = 96 }
-- dark purple, it goes with the black boxes without being one of them. the lines are a lighter shade of it
local PLUM = { 0.188, 0.102, 0.243, 1 }
local PLUM_EDGE = { 0.8, 0.549, 0.91, 0.42 }
-- the rows of the settings have the same line around them, the number on a pile is the same purple
EditMode.PLUM, EditMode.PLUM_EDGE = PLUM, PLUM_EDGE
local PLUM_SPLIT = { 0.8, 0.549, 0.91, 0.32 }

-- the fill with the line around it: the small bars, and the words and eyes of an open pile
function EditMode.PaintPlum(frame)
	local red, green, blue, alpha = unpack(PLUM)
	BUI.Pixel.SetTemplate(frame, red, green, blue, alpha, unpack(PLUM_EDGE))
end

local bar, parentButton, sideButton, dots, undo, unlink, eye
local matches = {}

local function Change(Run)
	EditMode.Change(EditMode.selected, Run)
end

local function MatchButton(text, axis)
	local button = Panel.WordButton(bar, WORD, text, function()
		Change(function(thing) EditMode.SetMatch(thing, axis, not thing:Matches(axis)) end)
	end)
	button.line = Panel.OnLine(button, WORD.pad)
	matches[axis] = button
end

-- a free one goes by the screen
local function MoreItems()
	local parent, side = EditMode.selected:Parent()
	local items = { { text = 'Center', callback = function() Change(function(thing) thing:Center() end) end } }
	if parent then table.insert(items, { text = 'No gap', callback = function() Change(function(thing) thing:Attach(thing:Parent()) end) end }) end
	if not parent or EditMode.OTHER_SIDES[side] then
		table.insert(items, { text = 'Other side', callback = function() Change(function(thing) thing:Flip() end) end })
	end
	return items
end

-- or what opens from it lands on the top bar
local function OpensDown(tallest)
	return bar.isUnder or bar:GetTop() + MORE.lift + tallest > UIParent:GetHeight() - EditMode.UnderTopBar()
end

local function OpenMore()
	EditMode.CloseSideBoard()
	local menu = { anchor = dots, width = MORE.width, offsetY = -MORE.lift }
	if not OpensDown(MORE.tallest) then menu.point, menu.relPt, menu.offsetY = 'BOTTOMLEFT', 'TOPLEFT', MORE.lift end
	Skin.ContextMenu(MoreItems(), menu)
end

local function ParentButton()
	local button = CreateFrame('Button', nil, bar)
	button:SetHeight(WORD.height)
	button.text = Kit.Text(button, '', WORD.text, 'text')
	button.text:SetPoint('LEFT')
	button:SetScript('OnClick', function() EditMode.Select((EditMode.selected:Parent())) end)
	button:SetScript('OnEnter', function() Widget.ShowTip(button, 'Go to ' .. EditMode.selected:Parent().name) end)
	button:SetScript('OnLeave', Widget.HideTip)
	return button
end

local function SideButton()
	local button = Panel.WordButton(bar, WORD, '', function() EditMode.ToggleSideBoard(sideButton, OpensDown(EditMode.TALLEST_BOARD)) end)
	Widget.Tooltip(button, 'Which side it hangs on')
	return button
end

local function CogButton(parent)
	local button = Panel.IconButton(parent, 'cog', WORD.height, '', function() EditMode.SetTuning(not EditMode.isTuning) end)
	button:SetScript('OnEnter', function() Widget.ShowTip(button, EditMode.selected.name .. ' settings') end)
	return button
end

local function Split(window)
	local split = Layout.BandSplit(window, BAR.split)
	split:SetColorTexture(unpack(PLUM_SPLIT))
	return split
end

-- there are two, this one and the one with the settings
function EditMode.NewSmallBar()
	local window = Panel.Bare(BAR.height)
	EditMode.PaintPlum(window)
	window.split, window.cogSplit = Split(window), Split(window)
	window.cog = CogButton(window)
	return window
end

-- gone until you bring it back from the top bar
local function HidePiece()
	EditMode.SetHidden({ EditMode.selected }, true)
end

local function Build()
	bar = EditMode.NewSmallBar()
	parentButton = ParentButton()
	sideButton = SideButton()
	MatchButton('Same width', 'width')
	MatchButton('Same height', 'height')
	dots = Panel.IconButton(bar, 'dots', WORD.height, 'More', OpenMore)
	undo = Panel.IconButton(bar, 'undo', WORD.height, 'Undo', EditMode.Undo)
	unlink = Panel.WordButton(bar, WORD, 'Unlink', function() Change(function(thing) thing:Detach() end) end)
	eye = Panel.IconButton(bar, 'eye', WORD.height, 'Hide it while you edit', HidePiece)
end

local function PaintMatch(thing, axis, isAttached)
	local button = matches[axis]
	button:SetShown(isAttached and thing:CanMatch(axis))
	button.line:SetShown(thing:Matches(axis))
end

local function Paint(thing)
	local parent, side = thing:Parent()
	parentButton.text:SetText(parent and 'On ' .. parent.name or 'Free')
	parentButton:SetWidth(math.ceil(parentButton.text:GetStringWidth()) + BAR.gap)
	parentButton:SetEnabled(parent ~= nil)
	sideButton:SetShown(parent ~= nil)
	if parent then sideButton.SetWord(EditMode.FindSide(side).short) end
	PaintMatch(thing, 'width', parent ~= nil)
	PaintMatch(thing, 'height', parent ~= nil)
	Panel.SetUsable(undo, EditMode.CanUndo())
	unlink:SetShown(parent ~= nil)
	Panel.LineUp(bar, {
		parentButton, BAR.room, bar.split, sideButton, matches.width, matches.height, dots, undo, unlink,
		BAR.room, bar.cogSplit, eye, bar.cog,
	}, BAR.gap)
end

-- above the pin, or under the piece when it's high up. tallest is what still has to fit on top
function EditMode.PlaceSmallBar(window, box, tallest)
	local width, screenWidth, screenHeight = window:GetWidth(), UIParent:GetSize()
	local highest = screenHeight - EditMode.UnderTopBar() - BAR.height
	-- a piece can sit below the screen, the bar can't
	local bottom = math.max(box.bottom + box.height + BAR.off, BAR.edge)
	window.isUnder = bottom + tallest > highest
	if window.isUnder then bottom = math.clamp(box.bottom - BAR.off - BAR.height, BAR.edge + tallest, highest) end

	local x = math.clamp(box.left + (box.width - width) / 2, BAR.edge, screenWidth - width - BAR.edge)
	window:ClearAllPoints()
	window:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', math.round(x), math.round(bottom))
end

function EditMode.SelectedBox()
	if not EditMode.selected or not EditMode.ShowsBoxes() or EditMode.IsPressing() then return end
	return EditMode.BoxOf(EditMode.selected)
end

function EditMode.RefreshPieceBar()
	local box = EditMode.SelectedBox()
	local isShown = box ~= nil and not EditMode.isTuning
	if bar then bar:SetShown(isShown) end
	if not isShown then return EditMode.CloseSideBoard() end
	if not bar then Build() end

	Paint(EditMode.selected)
	EditMode.PlaceSmallBar(bar, box, 0)
	EditMode.RefreshSideBoard(sideButton, OpensDown(EditMode.TALLEST_BOARD))
end
