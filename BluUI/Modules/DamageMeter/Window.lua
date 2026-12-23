local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Fights, Themes = DamageMeter.Fights, DamageMeter.Themes
local ApplyFont, Write, ShowText = DamageMeter.ApplyFont, DamageMeter.Write, DamageMeter.ShowText
local BUILib = BUI.BUILibClient
local Widget = BUILib.Widget

local WHITE = { 1, 1, 1 }
local GREY = { 0.65, 0.65, 0.69 }
DamageMeter.WHITE, DamageMeter.GREY = WHITE, GREY

local BUTTON = { width = 22, height = 20, icon = 16, color = { 0.79, 0.79, 0.82 } }
-- right to left
local BUTTONS = {
	{ name = 'lock', setting = 'showLock' },
	{ name = 'cog', setting = 'showCog' },
	{ name = 'clear', setting = 'showClear' },
	{ name = 'fights', setting = 'showFights' },
}
local ART = BUI.C.BASE_MEDIA_PATH .. 'DamageMeter\\'
local UNLOCKED = { 0.98, 0.55, 0.25 }
local MONSTER = CreateColor(0.78, 0.25, 0.25)
local BACK_ARROW = 9
local EDGES = {
	{ from = 'TOPLEFT', to = 'TOPRIGHT', Thin = Widget.HairlineHeight },
	{ from = 'BOTTOMLEFT', to = 'BOTTOMRIGHT', Thin = Widget.HairlineHeight },
	{ from = 'TOPLEFT', to = 'BOTTOMLEFT', Thin = Widget.HairlineWidth },
	{ from = 'TOPRIGHT', to = 'BOTTOMRIGHT', Thin = Widget.HairlineWidth },
}

local Window = {}
Window.__index = Window
DamageMeter.Window = Window

local function ClassColor(class)
	return RAID_CLASS_COLORS[class] or MONSTER
end
DamageMeter.ClassColor = ClassColor

-- the shared skin border re-checks every skinned window each time this one moves, way too slow to drag
function DamageMeter.BuildLines(frame, around, layer)
	local lines = {}
	for index, edge in ipairs(EDGES) do
		local line = frame:CreateTexture(nil, layer)
		line:SetPoint(edge.from, around)
		line:SetPoint(edge.to, around)
		edge.Thin(line)
		lines[index] = line
	end
	return lines
end

function DamageMeter.BuildBox(frame)
	local box = { fill = frame:CreateTexture(nil, 'BACKGROUND'), lines = DamageMeter.BuildLines(frame, frame, 'BORDER') }
	box.fill:SetAllPoints()
	return box
end

local function Paint(texture, color)
	texture:SetColorTexture(unpack(color))
end

local function PaintLines(box, color)
	for _, line in ipairs(box.lines) do Paint(line, color) end
end

function DamageMeter.PaintBox(box, fill, border)
	Paint(box.fill, fill)
	PaintLines(box, border)
end

local function ShowTip(button, text)
	GameTooltip:SetOwner(button, 'ANCHOR_TOP')
	GameTooltip:SetText(text, 1, 1, 1)
	GameTooltip:Show()
end
DamageMeter.ShowTip = ShowTip

-- the buttons only show while the mouse is somewhere on the window
function Window:WatchMouse(frame)
	local function Update() self:ShowButtons() end
	frame:HookScript('OnEnter', Update)
	frame:HookScript('OnLeave', Update)
end

local function AddHover(button)
	local hover = button:CreateTexture(nil, 'HIGHLIGHT')
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.08)
end
DamageMeter.AddHover = AddHover

-- the first one is always there, and a profile can have fewer than the last one did
function Window:IsOpen()
	local choice = self:Choice()
	return self.index == 1 or (choice ~= nil and choice.shown)
end

function Window:Choice()
	return BUI.GetDB().damageMeter.windows[self.index]
end

function Window:Settings()
	return Themes.SettingsOf(self.index)
end

-- afterBoss is the one it switched to by itself, till the next pull
function Window:Kind()
	return self.afterBoss or self:Choice().kind
end

-- past is an old fight picked from the menu, gone after a reload
function Window:Span()
	return self.past and self.past.id or self:Choice().span
end

-- everything on top of the window drags it too
function Window:LetDrag(button)
	button:RegisterForDrag('LeftButton')
	button:SetScript('OnDragStart', function() DamageMeter.StartDrag(self) end)
	button:SetScript('OnDragStop', function() DamageMeter.StopDrag(self) end)
end

-- click for the list, pull it up for more rows
function Window:BuildTitle()
	local title = CreateFrame('Button', nil, self.header)
	title:SetPoint('LEFT', 4, 0)
	title:SetHeight(BUTTON.height)
	AddHover(title)
	title:RegisterForDrag('LeftButton')
	title:SetScript('OnDragStart', function() self:StartStretch() end)
	title:SetScript('OnDragStop', function() self:StopStretch() end)
	title:SetScript('OnClick', function() self:PickKind() end)
	self:WatchMouse(title)

	title.back = title:CreateTexture(nil, 'ARTWORK')
	title.back:SetSize(BACK_ARROW, BACK_ARROW)
	title.back:SetPoint('LEFT', 5, 0)
	Widget.SetGlyph(title.back, BUILib.GetLibMedia('dropdown'))
	title.back:SetRotation(-math.pi / 2)
	title.back:SetVertexColor(unpack(GREY))
	title.text = title:CreateFontString(nil, 'OVERLAY')
	title.text:SetWordWrap(false)
	title.text:SetJustifyH('LEFT')
	self.title = title
end

function Window:IconButton(art, tip, onClick)
	local button = CreateFrame('Button', nil, self.header)
	button:SetSize(BUTTON.width, BUTTON.height)
	AddHover(button)
	self:LetDrag(button)
	button:SetScript('OnClick', onClick)
	button:SetScript('OnEnter', function() ShowTip(button, tip) end)
	button:SetScript('OnLeave', GameTooltip_Hide)
	self:WatchMouse(button)

	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(BUTTON.icon, BUTTON.icon)
	icon:SetPoint('CENTER')
	icon:SetVertexColor(unpack(BUTTON.color))
	icon:SetTexture(ART .. art)
	button.glyph = icon
	return button
end

function Window:BuildLock()
	self.lock = self:IconButton('lock', nil, function()
		DamageMeter.ToggleLock()
		self:ShowLockTip()
	end)
	self.lock:SetScript('OnEnter', function() self:ShowLockTip() end)
	self:WatchMouse(self.lock)
end

function Window:ShowLockTip()
	ShowTip(self.lock, self:Settings().locked and 'Unlock to move and resize' or 'Lock in place')
end

function Window:BuildHeader()
	local header = CreateFrame('Frame', nil, self.frame)
	self.header = header
	-- what's left of the window, the rows go in here
	self.body = CreateFrame('Frame', nil, self.frame)

	self.shade = header:CreateTexture(nil, 'BACKGROUND', nil, 2)
	self.shade:SetAllPoints()

	self:BuildTitle()
	self:BuildLock()
	self.cog = self:IconButton('gear', 'Options', function() DamageMeter.OpenMenu(self) end)
	self.clear = self:IconButton('trash', 'Clear all fights', DamageMeter.Clear)
	self.fights = self:IconButton('skull', 'Pick a fight', function() self:PickFight() end)

	self.time = header:CreateFontString(nil, 'OVERLAY')
	self.time:SetTextColor(unpack(GREY))
end

function Window:PlaceHeader(settings)
	local header, body, frame = self.header, self.body, self.frame
	header:ClearAllPoints()
	body:ClearAllPoints()
	if settings.titleBottom then
		header:SetPoint('BOTTOMLEFT', 1, 1)
		header:SetPoint('BOTTOMRIGHT', -1, 1)
		body:SetPoint('TOPLEFT', 1, -1)
		body:SetPoint('BOTTOMRIGHT', header, 'TOPRIGHT')
	else
		header:SetPoint('TOPLEFT', 1, -1)
		header:SetPoint('TOPRIGHT', -1, -1)
		body:SetPoint('TOPLEFT', header, 'BOTTOMLEFT')
		body:SetPoint('BOTTOMRIGHT', frame, -1, 1)
	end
end

function Window:PlaceButtons(settings)
	local right = 4
	for _, button in ipairs(BUTTONS) do
		if settings[button.setting] then
			self[button.name]:SetPoint('RIGHT', -right, 0)
			right = right + BUTTON.width
		end
	end
	self.buttonRoom = right
end

function Window:ShowSpan(span, past)
	if span then self:Choice().span = span end
	self.past = past
	self:ShowPlayers()
end

function Window:ShowPlayers()
	self:HideBreakdown()
	self.player = nil
	self.scroll = 0
	self:Draw()
end

function Window:ClickRow(row, button)
	if button == 'RightButton' then
		if self.player then self:ShowPlayers() end
		return
	end
	-- the total bar has nobody on it
	if self.player or not row.source or Fights.KINDS[self:Kind()].times then return end

	local player = Fights.PlayerFrom(row.source)
	if not player then
		ShowTip(row, 'Their spells open after the fight')
		return
	end
	self.player = player
	self.scroll = 0
	self:HideBreakdown()
	self:Draw()
end

function DamageMeter.RowStep(settings)
	return settings.rowHeight + settings.rowGap
end

-- your own colors and title height, or the chat's while it follows that
function Window:Look()
	return self.chatLook or self:Settings()
end

function Window:TakeLook(chatLook)
	if not chatLook and not self.chatLook then return end
	local titleHeight = self:Look().titleHeight
	self.chatLook = chatLook
	self:StyleBackground()
	if self:Look().titleHeight ~= titleHeight then self:Draw() end
end

-- fitted is while it follows the chat, your own size stays saved
function Window:Size()
	local size = self.fitted or self:Choice()
	return size.width, size.height
end

-- stretch is how far it's pulled up right now
function Window:Resize()
	local width, height = self:Size()
	self.frame:SnapSize(width, height + self.stretch)
	self:FitPicture()
end

-- a hair extra, or 6 rows comes out as 5.9999
function Window:VisibleRows()
	local _, height = self:Size()
	local room = height + self.stretch - self:Look().titleHeight - 4
	return math.max(math.floor(room / DamageMeter.RowStep(self:Settings()) + 0.001), 1)
end

function Window:StyleBackground()
	local look = self:Look()
	local opacity = look.opacity / 100
	local fill, title = look.fillColor, look.titleColor
	self.header:SetHeight(look.titleHeight)
	self.box.fill:SetTexture(look.fillTexture or Widget.WHITE)
	self.box.fill:SetVertexColor(fill[1], fill[2], fill[3], opacity)
	self.shade:SetColorTexture(title[1], title[2], title[3], look.titleAlpha or title[4] * opacity)
	PaintLines(self.box, look.borderColor)
end

function Window:Style()
	local settings = self:Settings()
	self:StyleBackground()
	self:Resize()
	self:StylePicture()
	self:PlaceHeader(settings)
	self:PlaceButtons(settings)
	for _, text in ipairs({ self.title.text, self.time, self.empty }) do ApplyFont(text, settings.titleSize, settings) end
	self:ShowButtons()

	self.placedKind = nil
	for position, row in ipairs(self.rows) do self:StyleRow(row, position) end
end

-- unlocked is the odd one out, so that lock never hides
function Window:ShowButtons()
	local settings = self:Settings()
	local over, locked = self.frame:IsMouseOver() and not self.clickThrough, settings.locked
	for _, button in ipairs(BUTTONS) do self[button.name]:SetShown(over and settings[button.setting]) end
	local isWarning = settings.showLock and not locked
	if isWarning then self.lock:Show() end
	self.lock.glyph:SetTexture(ART .. (locked and 'lock' or 'unlock'))
	self.lock.glyph:SetVertexColor(unpack(locked and WHITE or UNLOCKED))
	self.time:SetPoint('RIGHT', isWarning and -BUTTON.width - 7 or -9, 0)
	ShowText(self.time, settings.showTime and not over)
end

-- every click goes to the game behind it, there's no hover either
function Window:LetClicksThrough(clickThrough)
	if self.clickThrough == clickThrough then return end
	self.clickThrough = clickThrough
	local hasMouse = not clickThrough
	self.frame:EnableMouse(hasMouse)
	self.frame:EnableMouseWheel(hasMouse)
	self.title:EnableMouse(hasMouse)
	for _, button in ipairs(BUTTONS) do self[button.name]:EnableMouse(hasMouse) end
	for _, row in ipairs(self.rows) do row:EnableMouse(hasMouse) end
	self:HideBreakdown()
	self:ShowButtons()
end

-- the time and the buttons need their room too
function Window:SizeTitle(words)
	local title = self.title
	local left = self.player and BACK_ARROW + 10 or 5
	title.back:SetShown(self.player ~= nil)
	title.text:SetPoint('LEFT', left, 0)
	title.text:SetWidth(0)
	Write(title.text, words)
	-- boss names get long
	local room = math.max(self:Size() - self.buttonRoom - 36, 1)
	local width = math.min(title.text:GetStringWidth() + 1, room)
	title.text:SetWidth(width)
	title:SetWidth(left + width + 6)
end

function Window:DrawTitle()
	local text = self.title.text
	if self.player then
		text:SetTextColor(ClassColor(self.player.class):GetRGB())
		self:SizeTitle(self.player.name)
		return
	end

	text:SetTextColor(unpack(self:Settings().titleTextColor))
	local words = Fights.KINDS[self:Kind()].name
	if self.past then
		words = words .. ', ' .. self.past.name
	elseif self:Choice().span == 'overall' then
		words = words .. ' overall'
	end
	self:SizeTitle(words)
end

function Window:DrawTime()
	Write(self.time, self.past and self.past.length or Fights.Length(self:Choice().span))
end

function Window:Entries()
	local kind, span = self:Kind(), self:Span()
	if self.player then return Fights.Spells(kind, span, self.player) end
	return Fights.Players(kind, span)
end

-- too far down the list to see yourself, so the last row is you
local function OwnEntry(entries, lastShown)
	for position = lastShown + 1, #entries do
		if entries[position].isLocalPlayer then return position end
	end
end

function Window:Draw()
	local settings = self:Settings()
	local entries, most, gameTotal = self:Entries()
	-- the total bar takes the first row
	local above = settings.totalBar and #entries > 0 and 1 or 0
	local count = self:VisibleRows() - above
	self.scroll = math.clamp(self.scroll, 0, math.max(#entries - count, 0))
	self:DrawTitle()
	self:DrawTime()
	ShowText(self.empty, #entries == 0)

	local kind = self:Kind()
	if self.placedKind ~= kind then self:PlaceColumns(kind) end
	local total = settings.showShare and Fights.Total(kind, entries) or 0
	local own = settings.alwaysMe and not self.player and OwnEntry(entries, self.scroll + count)
	if above == 1 then self:FillTotal(self.rows[1] or self:BuildRow(1), Fights.Sum(kind, entries, gameTotal)) end
	for position = 1, math.max(count, #self.rows - above) do
		local slot, rank = position + above, self.scroll + position
		if own and position == count then rank = own end
		local entry = position <= count and entries[rank]
		if entry then
			self:FillRow(self.rows[slot] or self:BuildRow(slot), entry, rank, most, total)
		elseif self.rows[slot] then
			self.rows[slot]:Hide()
		end
	end
	self:RefreshBreakdown()
end

function Window:Scroll(delta)
	self.scroll = self.scroll - delta
	self:Draw()
end

function DamageMeter.NewWindow(index)
	local frame = CreateFrame('Frame', 'BUI_DamageMeter' .. index, UIParent)
	frame:SetFrameStrata('LOW')
	frame:EnableMouse(true)
	local window = setmetatable({ index = index, frame = frame, rows = {}, scroll = 0, stretch = 0, clickThrough = false }, Window)
	window.box = DamageMeter.BuildBox(frame)
	window.picture = frame:CreateTexture(nil, 'BACKGROUND', nil, 1)
	window.picture:SetAllPoints()
	window:BuildHeader()
	window:BuildGrip()
	window:BuildBars()

	window.empty = frame:CreateFontString(nil, 'OVERLAY')
	window.empty:SetPoint('TOP', window.body, 0, -16)
	window.empty:SetTextColor(unpack(GREY))
	window:Style()
	Write(window.empty, 'No fights yet')

	window:WatchMouse(frame)
	frame:EnableMouseWheel(true)
	frame:SetScript('OnMouseWheel', function(_, delta) window:Scroll(delta) end)
	return window
end
