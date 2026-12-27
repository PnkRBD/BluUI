local _, BUI = ...

local IsSecret = BUI.Tools.IsSecretValue
local BUILib = BUI.BUILibClient
local Skin = BUI.Skinning
local SharedMedia = LibStub('LibSharedMedia-3.0')
local GLOBAL_OPTION = BUI.C.GLOBAL_OPTION
local SELECTED, MUTED, IDLE = Skin.SELECTED_COLOR, Skin.MUTED_COLOR, Skin.GLYPH_IDLE

local BUTTON = { size = 22, icon = 12, hover = { 1, 1, 1, 0.12 } }
local TABS = { strata = 'MEDIUM', lift = 10, textPad = 4, sidePad = 20, lineHeight = 2, linePad = 3 }
local GUTTER, SIZER = 10, 16
local MAX_HISTORY = 64

local OUTLINES = {
	{ value = '', text = 'None' },
	{ value = 'OUTLINE', text = 'Outline' },
	{ value = 'THICKOUTLINE', text = 'Thick Outline' },
	{ value = 'OUTLINE, MONOCHROME', text = 'Monochrome' },
}
local EDIT_BOX_CHOICES = {
	{ value = 'BOTTOM', text = 'Below Chat' },
	{ value = 'TOP', text = 'Above Chat' },
	{ value = 'INSIDE_BOTTOM', text = 'Inside Bottom' },
	{ value = 'INSIDE_TOP', text = 'Inside Top' },
}
local BUTTON_SPOTS = {
	{ value = 'TABS', text = 'In the tab line' },
	{ value = 'RIGHT', text = 'Right side' },
	{ value = 'LEFT', text = 'Left side' },
	{ value = 'TOP', text = 'Above' },
	{ value = 'BOTTOM', text = 'Below' },
}
local TAB_STYLES = {
	{ value = 'UNDERLINE', text = 'Underline' },
	{ value = 'FILL', text = 'Filled' },
	{ value = 'TEXT', text = 'Text Only' },
}
local TIMESTAMPS = {
	{ value = '%H:%M', text = '14:30' },
	{ value = '[%H:%M]', text = '[14:30]' },
	{ value = '%H:%M:%S', text = '14:30:55' },
	{ value = '%I:%M', text = '02:30' },
	{ value = '%I:%M %p', text = '02:30 PM' },
}

-- which edge of the edit box goes on which edge of the chat
local EDIT_BOX_EDGES = {
	TOP = { 'BOTTOM', 'TOP' },
	BOTTOM = { 'TOP', 'BOTTOM' },
	INSIDE_TOP = { 'TOP', 'TOP' },
	INSIDE_BOTTOM = { 'BOTTOM', 'BOTTOM' },
}
-- same for the buttons, then which way they stand off
local BUTTON_EDGES = {
	RIGHT = { 'TOPLEFT', 'TOPRIGHT', 1, 0 },
	LEFT = { 'TOPRIGHT', 'TOPLEFT', -1, 0 },
	TOP = { 'BOTTOMRIGHT', 'TOPRIGHT', 0, 1 },
	BOTTOM = { 'TOPRIGHT', 'BOTTOMRIGHT', 0, -1 },
}
local OPPOSITE = { RIGHT = 'LEFT', LEFT = 'RIGHT', TOP = 'BOTTOM', BOTTOM = 'TOP' }
local OLD_EDIT_BOX_NAMES = { ABOVE = 'TOP', BELOW = 'BOTTOM' }

local SHORT_CHANNELS = { LookingForGroup = 'LFG', LocalDefense = 'Defense', General = 'Gen', Services = 'Svc' }
local LINKS_WITH_TIPS = {
	item = true, spell = true, enchant = true, talent = true, quest = true,
	achievement = true, currency = true, keystone = true, mount = true,
}
local URL_CHARACTERS = '[%w_%./~%%%?&=#:;,@!*$%-+()]'
local URL_PATTERNS = {
	'(%a[%w%.+-]+://' .. URL_CHARACTERS .. '+)',
	'(www%.' .. URL_CHARACTERS .. '+)',
	'([%w%-_]+%.[%w%-_]+%.?[%w%-_]+/' .. URL_CHARACTERS .. '*)',
}
local ESCAPE_CLOSERS = { T = '|t', A = '|a', K = '|k' }

local OTHER_CHAT_ADDONS = { 'Chattynator', 'Prat-3.0', 'Glass', 'ls_Glass' }
local HIDDEN_WITH_CHAT = {
	'GeneralDockManager', 'QuickJoinToastButton', 'ChatFrameMenuButton',
	'ChatFrameChannelButton', 'TextToSpeechButtonFrame', 'CombatLogQuickButtonFrame_Custom',
}
local STATE_ART = { 'GetNormalTexture', 'GetPushedTexture', 'GetDisabledTexture', 'GetHighlightTexture' }
local FRIENDS_ART = {
	FriendsButton = 'quickjoin-button-friendslist-up',
	QueueButton = 'quickjoin-button-quickjoin-up',
	FlashingLayer = 'quickjoin-button-quickjoin-up',
}

local panel, buttonBar, mover, sizer, copyWindow
local frames, tabs = {}, {}
local dressed = {}
local isPlacing, isChatHidden, isConflicted, tabsMoved = false, false, false, false
local shownBefore = {}
local fader = CreateFrame('Frame')
local fade = { alpha = 1, target = 1, lastActive = 0, waited = 0 }
local LayoutButtons
local LayoutButtonsLater = BUI.Dispatcher.New(function() LayoutButtons() end)

local context = Skin.Define('chat', {
	name = 'Chat',
	description = 'Dark panel behind the chat dock, with timestamps, copy chat, abbreviations, and fading.',
	icon = 'Interface\\Icons\\UI_Chat',
	page = 'chat',
})
local Hook, Enabled = context.Hook, context.Enabled

local function Settings()
	return BUI.GetDB().skinning.chatSettings
end

local function PanelColor()
	local settings = Settings()
	local red, green, blue = unpack(settings.bgColor)
	return red, green, blue, settings.bgAlpha
end

local function BorderColor()
	local settings = Settings()
	if not settings.showBorder then return 0, 0, 0, 0 end
	local red, green, blue = unpack(settings.borderColor)
	return red, green, blue, 1
end

local function EditBoxSpot()
	local spot = Settings().editboxPosition
	return OLD_EDIT_BOX_NAMES[spot] or spot
end

local function ChatFont()
	local name = Settings().font
	return name ~= GLOBAL_OPTION and SharedMedia:Fetch('font', name, true) or BUI.GetGlobalFont()
end

local function ApplyShadow(text)
	local shadow = Settings().fontShadow and 1 or 0
	text:SetShadowColor(0, 0, 0, shadow)
	text:SetShadowOffset(shadow, -shadow)
end

local function ApplyMessageFont(chat, size)
	BUI.SetFont(chat, ChatFont(), size, Settings().fontFlags)
	chat:SetIndentedWordWrap(true)
	SetChatWindowSize(chat:GetID(), size)
end

local function ApplyMessageFonts()
	for _, chat in ipairs(frames) do ApplyMessageFont(chat, Settings().fontSize) end
end

local function TabOf(chat)
	return _G[chat:GetName() .. 'Tab']
end

local function SocialButtons()
	return { ChatFrameMenuButton, QuickJoinToastButton }
end

local function VoiceButtons()
	return { ChatFrameChannelButton, ChatFrameToggleVoiceDeafenButton, ChatFrameToggleVoiceMuteButton }
end

local function HideTexture(texture)
	texture:SetTexture(nil)
	texture:SetAtlas(nil)
	texture:SetAlpha(0)
end

-- Blizzard shows these again whenever it feels like it
local function StayHidden(frame, flag, ShouldHide)
	if frame[flag] then return end
	frame[flag] = true
	local function HideAgain()
		if ShouldHide(frame) then frame:Hide() end
	end
	hooksecurefunc(frame, 'Show', HideAgain)
	hooksecurefunc(frame, 'SetShown', function(_, shown)
		if shown then HideAgain() end
	end)
end

local function WantsHidden(frame)
	return frame._buiWantHidden
end

local function ManageHidden(frame, hidden)
	StayHidden(frame, '_buiManageHook', WantsHidden)
	frame._buiWantHidden = hidden
	if hidden then
		frame:Hide()
	else
		frame:Show()
	end
end

local function Always() return true end

local graveyard = CreateFrame('Frame')
graveyard:Hide()

local function Bury(frame)
	frame:UnregisterAllEvents()
	frame:Hide()
	StayHidden(frame, '_buiKilled', Always)
	frame:SetParent(graveyard)
end

local function SavedGeometry()
	local geometry = BUI.GetDB().chatGeometry
	return geometry and geometry.w and geometry
end

local function RecordGeometry(geometry)
	local point, _, relativePoint, x, y = ChatFrame1:GetPoint(1)
	geometry.w, geometry.h = ChatFrame1:GetSize()
	geometry.point, geometry.relPoint, geometry.x, geometry.y = point, relativePoint, x, y
end

-- the panel sticks out around the chat. one more pixel, so a drag stops that far from the edge of the screen
local function KeepOffTheWall()
	local settings, Widget = Settings(), BUILib.Widget
	local pixel = BUI.Pixel.PixelSizeFor(ChatFrame1, 1)
	ChatFrame1:SetClampRectInsets(
		-Widget.SnapX(settings.insetX + pixel, pixel), Widget.SnapX(settings.insetX + GUTTER + pixel, pixel),
		Widget.SnapY(settings.insetTop + pixel, pixel), -Widget.SnapY(settings.insetBottom + pixel, pixel)
	)
end

local function SnapToPixels()
	local chat = ChatFrame1
	local left, bottom = chat:GetLeft(), chat:GetBottom()
	if not left or not bottom or IsSecret(left) or IsSecret(bottom) then return end
	local Widget = BUILib.Widget
	local pixel = BUI.Pixel.PixelSizeFor(chat, 1)
	local width, height = chat:GetSize()
	width, height = Widget.SnapX(width, pixel), Widget.SnapY(height, pixel)
	-- the panel sticks out around the chat, and that's the part you see
	local settings, OffTheWall = Settings(), BUI.Pixel.OffTheWall
	left = OffTheWall(left - settings.insetX, width + settings.insetX * 2 + GUTTER, UIParent:GetWidth()) + settings.insetX
	bottom = OffTheWall(bottom - settings.insetBottom, height + settings.insetBottom + settings.insetTop, UIParent:GetHeight()) + settings.insetBottom
	chat:SetSize(width, height)
	chat:ClearAllPoints()
	chat:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', Widget.SnapX(left, pixel), Widget.SnapY(bottom, pixel))
end

local function SaveGeometry()
	local chat = ChatFrame1
	if chat:GetNumPoints() > 1 then return end
	isPlacing = true
	SnapToPixels()
	isPlacing = false

	local db = BUI.GetDB()
	db.chatGeometry = db.chatGeometry or {}
	RecordGeometry(db.chatGeometry)
	FCF_SavePositionAndDimensions(chat)
	BUI.Datatext.Apply()
end

local function IsWhereSaved()
	local function IsClose(first, second)
		return math.abs(first - second) < 0.5
	end

	local chat, geometry = ChatFrame1, SavedGeometry()
	if not geometry then return true end
	if chat:GetNumPoints() ~= 1 then return false end
	local point, relativeTo, relativePoint, x, y = chat:GetPoint(1)
	if relativeTo ~= UIParent or point ~= geometry.point or relativePoint ~= (geometry.relPoint or point) then return false end
	local width, height = chat:GetSize()
	return IsClose(width, geometry.w) and IsClose(height, geometry.h) and IsClose(x, geometry.x or 0) and IsClose(y, geometry.y or 0)
end

local function RestoreGeometry()
	local chat, geometry = ChatFrame1, SavedGeometry()
	KeepOffTheWall()
	if not geometry then return end
	isPlacing = true
	chat:SetUserPlaced(true)
	chat:SetSize(geometry.w, geometry.h)
	if geometry.point then
		chat:ClearAllPoints()
		chat:SetPoint(geometry.point, UIParent, geometry.relPoint or geometry.point, geometry.x or 0, geometry.y or 0)
		SnapToPixels()
		RecordGeometry(geometry)
	end
	isPlacing = false
end

local function LiftFrame(frame, level)
	frame:SetFrameStrata(TABS.strata)
	frame:SetFrameLevel(level)
end

-- the grip has the corner while the chat is unlocked
local function HasSizer()
	local settings = Settings()
	return settings.showSizer and not settings.locked and not settings.chatHidden
end

local function TabLineInset()
	return HasSizer() and SIZER + 5 or 4
end

-- the tabs stop where the buttons start
local function PlaceDockEnd()
	local settings, room = Settings(), 0
	if settings.buttonSpot == 'TABS' and buttonBar then
		room = math.max(buttonBar:GetWidth() + TabLineInset() - settings.insetX - GUTTER + 4, 0)
	end
	GeneralDockManager:SetPoint('BOTTOMRIGHT', ChatFrame1, 'TOPRIGHT', -room, 0)
end

local function PlaceDock()
	local dock, height = GeneralDockManager, Settings().insetTop
	local scroll = dock.scrollFrame
	dock:ClearAllPoints()
	dock:SetPoint('BOTTOMLEFT', ChatFrame1, 'TOPLEFT', 0, 0)
	PlaceDockEnd()
	dock:SetHeight(height)
	scroll:SetHeight(height)
	scroll.child:SetHeight(height)

	local level = ChatFrame1:GetFrameLevel() + TABS.lift
	LiftFrame(dock, level)
	LiftFrame(scroll, level + 1)
	LiftFrame(scroll.child, level + 2)
	for _, tab in ipairs(tabs) do LiftFrame(tab, level + 3) end
end

local function CloseUrlPopup(editBox)
	editBox:GetParent():Hide()
end

StaticPopupDialogs.BUI_CHAT_URL = {
	text = 'Press Ctrl+C to copy the link:',
	button1 = CLOSE,
	hasEditBox = true,
	editBoxWidth = 350,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
	OnShow = function(popup, url)
		local editBox = popup:GetEditBox()
		editBox:SetText(url)
		editBox:SetFocus()
		editBox:HighlightText()
	end,
	EditBoxOnEscapePressed = CloseUrlPopup,
	EditBoxOnEnterPressed = CloseUrlPopup,
}

local function RegisterUrlLinks()
	if LinkUtil.IsLinkHandlerRegistered('url') then return end
	LinkUtil.RegisterLinkHandler('url', function(link)
		StaticPopup_Show('BUI_CHAT_URL', nil, nil, link:sub(5))
	end)
end

local DecorateMessage
do
	local function ColorCode(color)
		return '|cff' .. BUI.Hex(unpack(color))
	end

	local function LinkPlainText(text, link)
		for _, pattern in ipairs(URL_PATTERNS) do
			local linked, count = text:gsub(pattern, link)
			if count > 0 then return linked end
		end
		return text
	end

	-- last letter of whatever starts at this pipe: a link, a color, an icon
	local function EscapeEnd(text, pipe)
		local kind = text:sub(pipe + 1, pipe + 1)
		if kind == 'H' then return select(2, text:find('^|H.-|h.-|h', pipe)) end
		if kind == 'c' and text:sub(pipe + 2, pipe + 2) == 'n' then return (text:find(':', pipe, true)) end
		if kind == 'c' then return pipe + 9 end
		if ESCAPE_CLOSERS[kind] then return select(2, text:find(ESCAPE_CLOSERS[kind], pipe + 2, true)) end
		return pipe + 1
	end

	local function LinkUrls(text)
		if not text:find('www.', 1, true) and not text:find('/', 1, true) then return text end
		local link = ColorCode(Settings().urlColor) .. '|Hurl:%1|h[%1]|h|r'
		local parts, position = {}, 1
		while position <= #text do
			local pipe = text:find('|', position, true) or #text + 1
			if pipe > position then table.insert(parts, LinkPlainText(text:sub(position, pipe - 1), link)) end
			if pipe > #text then break end
			local stop = math.min(EscapeEnd(text, pipe) or #text, #text)
			table.insert(parts, text:sub(pipe, stop))
			position = stop + 1
		end
		return table.concat(parts)
	end

	local function ShortChannel(head, label, tail)
		local settings = Settings()
		if settings.hideChannelNumbers then label = label:gsub('^(%[)%d+%.%s*', '%1') end
		if settings.abbreviateChannels then
			label = label:gsub('^%[(%d*%.?%s*)([%a]+)%s*%-%s*[^%]]-%]$', '[%1%2]')
			local number, name = label:match('^(%[%d*%.?%s*)(%a+)%]$')
			if SHORT_CHANNELS[name] then label = number .. SHORT_CHANNELS[name] .. ']' end
		end
		return head .. label .. tail
	end

	local function ShortenChannels(text)
		local settings = Settings()
		if not settings.hideChannelNumbers and not settings.abbreviateChannels then return text end
		return (text:gsub('(|Hchannel:[^|]*|h)(%[[^%]]*%])(|h)', ShortChannel))
	end

	-- the format can come out of somebody's import, so anything can be in there
	local function IsTimeFormat(format)
		return not format:gsub('%%[aAbBcCdDeHIjMmnpRrSTtUuVWwXxYyZz%%]', ''):find('%', 1, true)
	end

	local function DecorateText(text)
		local settings = Settings()
		text = ShortenChannels(text)
		if settings.urlCopy then text = LinkUrls(text) end
		if settings.timestamps and IsTimeFormat(settings.timestampFormat) then
			text = ColorCode(settings.timestampColor) .. date(settings.timestampFormat) .. '|r ' .. text
		end
		return text
	end

	function DecorateMessage(chat, text)
		local entry = chat.historyBuffer:GetEntryAtIndex(1)
		if not entry or entry.message ~= text then return end
		local decorated = DecorateText(text)
		if decorated == text then return end
		entry.message = decorated
		chat:MarkDisplayDirty()
	end
end

local function OnMessage(chat, text)
	if chat ~= ChatFrame2 and type(text) == 'string' and not IsSecret(text) and text ~= '' then DecorateMessage(chat, text) end
	chat._buiSB.Update()
end

local function ScrollBar(parent, spec)
	local bar = CreateFrame('Frame', nil, parent)
	bar:SetWidth(4)
	local track = bar:CreateTexture(nil, 'ARTWORK')
	track:SetAllPoints()
	track:SetColorTexture(1, 1, 1, 0.05)

	local thumb = CreateFrame('Frame', nil, bar)
	thumb:SetHeight(20)
	thumb:EnableMouse(true)
	thumb:RegisterForDrag('LeftButton')
	local fill = thumb:CreateTexture(nil, 'OVERLAY')
	fill:SetAllPoints()
	local isDragging, isStale = false, false

	local function LightThumb(active)
		local red, green, blue = unpack(active and SELECTED or IDLE)
		fill:SetColorTexture(red, green, blue, 1)
		fill:SetAlpha(active and 0.9 or 0.55)
	end

	local function PlaceThumb(offset)
		thumb:ClearAllPoints()
		thumb:SetPoint('LEFT')
		thumb:SetPoint('RIGHT')
		thumb:SetPoint('TOP', bar, 'TOP', 0, -offset)
	end

	function bar.Update()
		-- chat keeps talking in tabs nobody has open
		if not bar:IsVisible() then return end
		local trackHeight = bar:GetHeight()
		local isSame = spec.IsSame and spec.IsSame(trackHeight)
		if isSame and not isStale then return end
		isStale = isDragging

		local ratio, fraction
		if trackHeight > 1 then ratio, fraction = spec.Read() end
		thumb:SetShown(ratio ~= nil)
		if not ratio then return end
		local height = math.max(spec.minThumb, math.min(trackHeight, trackHeight * ratio))
		thumb:SetHeight(height)
		if not isDragging then PlaceThumb(fraction * (trackHeight - height)) end
	end

	local function FollowCursor()
		local height = thumb:GetHeight()
		local room = bar:GetHeight() - height
		if room <= 0 then return end
		local _, cursorY = GetCursorPosition()
		local fraction = math.clamp((bar:GetTop() - cursorY / bar:GetEffectiveScale() - height / 2) / room, 0, 1)
		spec.Seek(fraction)
		PlaceThumb(fraction * room)
	end

	local function Drag(dragging)
		isDragging, isStale = dragging, true
		LightThumb(dragging)
		thumb:SetScript('OnUpdate', dragging and FollowCursor or nil)
	end

	LightThumb(false)
	PlaceThumb(0)
	bar:SetScript('OnShow', bar.Update)
	thumb:SetScript('OnEnter', function() LightThumb(true) end)
	thumb:SetScript('OnLeave', function() LightThumb(isDragging) end)
	thumb:SetScript('OnDragStart', function() Drag(true) end)
	thumb:SetScript('OnDragStop', function()
		Drag(false)
		bar.Update()
	end)
	return bar
end

local ToggleCopyWindow
do
	local function StripEscapes(text)
		text = text:gsub('|c%x%x%x%x%x%x%x%x|Hurl:(.-)|h.-|h|r', '%1')
		text = text:gsub('|Hurl:(.-)|h.-|h', '%1')
		text = text:gsub('|H.-|h(.-)|h', '%1')
		text = text:gsub(' ?|T.-|t', '')
		text = text:gsub(' ?|A.-|a', '')
		text = text:gsub('|K.-|k', '')
		return text
	end

	-- the bit of text around the cursor, up to the next break on both sides
	local function PieceAt(text, cursor, breaks)
		local function IsBreak(position)
			return text:sub(position, position):match(breaks)
		end
		if IsBreak(cursor + 1) then cursor = cursor > 0 and cursor - 1 or cursor + 1 end

		local first, last = cursor, cursor
		while first > 0 and not IsBreak(first) do first = first - 1 end
		while first >= last and last < #text do last = last + 1 end
		while last < #text and not IsBreak(last) do last = last + 1 end
		if IsBreak(last) then last = last - 1 end
		return first, last
	end

	local function LooksLikeUrl(text)
		return text:find('://', 1, true) or text:find('www%.') or text:find('/', 1, true) and text:find('%a%.%a')
	end

	local function WordAt(text, cursor)
		local first, last = PieceAt(text, cursor, '%s')
		if LooksLikeUrl(text:sub(first + 1, last)) then return first, last end
		return PieceAt(text, cursor, '[%s%p]')
	end

	-- twice for a word, three times for the whole line
	local function SelectOnClicks(editBox)
		local lastClick, clickBefore = 0, 0
		editBox:HookScript('OnMouseDown', function()
			local now = GetTime()
			if now - lastClick < 0.5 then
				local text, cursor = editBox:GetText(), editBox:GetCursorPosition()
				local first, last
				if lastClick - clickBefore < 0.5 then
					first, last = PieceAt(text, cursor, '\n')
				else
					first, last = WordAt(text, cursor)
				end
				C_Timer.After(0, function() editBox:HighlightText(first, last) end)
			end
			lastClick, clickBefore = now, lastClick
		end)
	end

	local function CopyClose(window)
		local close = CreateFrame('Button', nil, window)
		close:SetSize(22, 22)
		close:SetPoint('TOPRIGHT', -6, -6)
		local glyph = close:CreateFontString(nil, 'OVERLAY')
		BUI.SetFont(glyph, BUILib.Font, 18, '')
		glyph:SetPoint('CENTER')
		glyph:SetText('×')
		glyph:SetTextColor(0.7, 0.7, 0.7)
		close:SetScript('OnEnter', function() glyph:SetTextColor(unpack(Skin.HoverColor())) end)
		close:SetScript('OnLeave', function() glyph:SetTextColor(0.7, 0.7, 0.7) end)
		close:SetScript('OnClick', function() window:Hide() end)
	end

	local function CopyEditBox(window, scroll)
		local editBox = CreateFrame('EditBox', nil, scroll)
		editBox:SetMultiLine(true)
		editBox:SetMaxLetters(0)
		editBox:SetAutoFocus(false)
		editBox:SetFontObject(ChatFontNormal)
		editBox:SetWidth(540)
		editBox:SetScript('OnEscapePressed', function() window:Hide() end)
		editBox:SetScript('OnTextChanged', function() ScrollingEdit_OnTextChanged(editBox, scroll) end)
		editBox:SetScript('OnCursorChanged', ScrollingEdit_OnCursorChanged)
		SelectOnClicks(editBox)
		scroll:SetScrollChild(editBox)
		return editBox
	end

	local function CopyScrollBar(window, scroll)
		local bar = ScrollBar(window, {
			minThumb = 20,
			Read = function()
				local range, height = scroll:GetVerticalScrollRange(), scroll:GetHeight()
				if range <= 1 then return end
				return height / (height + range), math.clamp(scroll:GetVerticalScroll() / range, 0, 1)
			end,
			Seek = function(fraction) scroll:SetVerticalScroll(fraction * scroll:GetVerticalScrollRange()) end,
		})
		bar:SetPoint('TOPLEFT', scroll, 'TOPRIGHT', 6, 0)
		bar:SetPoint('BOTTOMLEFT', scroll, 'BOTTOMRIGHT', 6, 0)
		scroll:SetScript('OnScrollRangeChanged', bar.Update)
		scroll:SetScript('OnVerticalScroll', bar.Update)
		scroll:SetScript('OnMouseWheel', function(_, delta)
			scroll:SetVerticalScroll(math.clamp(scroll:GetVerticalScroll() - delta * 40, 0, scroll:GetVerticalScrollRange()))
		end)
		return bar
	end

	local function CopyWindow()
		local window = CreateFrame('Frame', 'BUI_ChatCopy', UIParent)
		window:SetSize(580, 420)
		window:SetPoint('CENTER')
		window:SetFrameStrata('DIALOG')
		window:EnableMouse(true)
		window:SetMovable(true)
		window:RegisterForDrag('LeftButton')
		window:SetScript('OnDragStart', window.StartMoving)
		window:SetScript('OnDragStop', window.StopMovingOrSizing)
		window:Hide()
		table.insert(UISpecialFrames, 'BUI_ChatCopy')
		BUILib.Skin.Backdrop(window, { bg = { 0.05, 0.05, 0.05, 0.96 }, border = { 0, 0, 0, 1 } })

		local title = window:CreateFontString(nil, 'OVERLAY')
		BUI.SetFont(title, BUILib.Font, 14, '')
		title:SetPoint('TOPLEFT', 14, -12)
		title:SetText('Copy Chat')
		title:SetTextColor(1, 1, 1)
		CopyClose(window)

		local scroll = CreateFrame('ScrollFrame', 'BUI_ChatCopyScroll', window)
		scroll:SetPoint('TOPLEFT', 14, -38)
		scroll:SetPoint('BOTTOMRIGHT', -18, 14)
		scroll:EnableMouseWheel(true)
		window.editBox = CopyEditBox(window, scroll)
		window.bar = CopyScrollBar(window, scroll)
		return window
	end

	local function PlainLines(chat)
		local lines = {}
		for index = 1, chat:GetNumMessages() do
			local message, red, green, blue = chat:GetMessageInfo(index)
			if type(message) == 'string' and not IsSecret(message) and message ~= '' then
				message = StripEscapes(message)
				if red and green and blue then message = '|cff' .. BUI.Hex(red, green, blue) .. message .. '|r' end
				table.insert(lines, message)
			end
		end
		return table.concat(lines, '\n')
	end

	function ToggleCopyWindow()
		copyWindow = copyWindow or CopyWindow()
		if copyWindow:IsShown() then
			copyWindow:Hide()
			return
		end

		local editBox = copyWindow.editBox
		editBox:SetText(PlainLines(GeneralDockManager.selected or ChatFrame1))
		copyWindow:Show()
		editBox:SetCursorPosition(0)
		editBox:HighlightText()
		editBox:SetFocus()
		C_Timer.After(0, copyWindow.bar.Update)
	end
end

local function History()
	local db = BUI.GetDB()
	db.chatHistory = db.chatHistory or {}
	return db.chatHistory
end

local function AddEditHistory(editBox)
	-- no place means they're on the line they were typing, that's the draft
	local place, draft

	local function RememberLine(line)
		if IsSecret(line) then return end
		line = strtrim(line)
		local command, history = line:match('^(/%S+)'), History()
		if line == '' or command and IsSecureCmd(command) or history[#history] == line then return end
		table.insert(history, line)
		while #history > MAX_HISTORY do table.remove(history, 1) end
	end

	local function Older(history)
		if not place then place, draft = #history + 1, editBox:GetText() end
		if place == 1 then return end
		place = place - 1
		editBox:SetText(history[place])
	end

	local function Newer(history)
		if not place then return end
		place = place < #history and place + 1 or nil
		editBox:SetText(place and history[place] or draft)
	end

	editBox:SetAltArrowKeyMode(false)
	editBox:HookScript('OnKeyDown', function(_, key)
		if C_ChatInfo.InChatMessagingLockdown() or BUI.Tools.IsChatHeaderSecret(editBox) then return end
		if not Enabled() or not Settings().editHistory or #History() == 0 then return end
		if key == 'UP' then Older(History()) end
		if key == 'DOWN' then Newer(History()) end
	end)
	editBox:HookScript('OnEditFocusLost', function() place = nil end)
	Hook(editBox, 'AddHistoryLine', function(_, line)
		if not Settings().editHistory then return end
		place = nil
		RememberLine(line)
	end)
end

local function IsTabSelected(tab)
	return GeneralDockManager.selected == tab._buiChat
end

local function FitTabLine(tab)
	local width = tab._buiText:GetStringWidth()
	if IsSecret(width) then width = tab:GetWidth() end
	tab._buiLine:SetWidth(math.min(width + TABS.linePad * 2, tab:GetWidth()))
end

local function PaintTabFill(tab, selected)
	local settings, fill = Settings(), tab._buiFill
	fill:SetShown(settings.tabStyle == 'FILL')
	if selected then
		local red, green, blue = unpack(settings.selectedColor)
		fill:SetColorTexture(red, green, blue, 0.14)
	else
		fill:SetColorTexture(0, 0, 0, 0.28)
	end
end

local function PaintTab(tab, selected)
	local settings, line = Settings(), tab._buiLine
	local isTextOnly = settings.tabStyle == 'TEXT'
	local red, green, blue = unpack(settings.selectedColor)
	if not selected then
		tab._buiText:SetTextColor(unpack(settings.inactiveColor))
	elseif isTextOnly then
		tab._buiText:SetTextColor(red, green, blue)
	else
		tab._buiText:SetTextColor(1, 1, 1)
	end

	line:SetColorTexture(red, green, blue, 1)
	if selected and not isTextOnly then FitTabLine(tab) end
	line:SetShown(selected and not isTextOnly)
	PaintTabFill(tab, selected)
end

local function TabAlpha(tab)
	if tab._buiCollapsed then return 0 end
	local settings, chat = Settings(), tab._buiChat
	local isBright = not chat.isDocked or chat == GeneralDockManager.selected or tab._buiPulse
	return (isBright and settings.selectedAlpha or settings.dockedAlpha) * fade.alpha
end

-- the extra true tells our own hook that it was us
local function ApplyTabAlpha(tab)
	local alpha = TabAlpha(tab)
	if tab:GetAlpha() ~= alpha then tab:SetAlpha(alpha, true) end
end

local function CollapseTab(tab, collapsed)
	if tab._buiCollapsed == collapsed then return end
	tab._buiCollapsed = collapsed
	tab:EnableMouse(not collapsed)
	if collapsed then tab:SetWidth(1) end
	ApplyTabAlpha(tab)
	FCFDock_UpdateTabs(GeneralDockManager, true)
end

local function StripTab(tab)
	for _, region in ipairs({ tab:GetRegions() }) do
		if region:IsObjectType('Texture') and not region.__buiSkin then HideTexture(region) end
	end
end

local function AddTabArt(tab)
	local fill = context.Keep(tab:CreateTexture(nil, 'BACKGROUND'))
	fill:SetAllPoints(tab)
	tab._buiFill = fill

	local line = context.Keep(tab:CreateTexture(nil, 'ARTWORK'))
	line:SetHeight(TABS.lineHeight)
	line:SetPoint('BOTTOM', tab, 'BOTTOM', 0, 0)
	tab._buiLine = line

	local hover = context.Keep(tab:CreateTexture(nil, 'HIGHLIGHT'))
	hover:SetAllPoints(tab)
	hover:SetColorTexture(1, 1, 1, 0.05)
end

local function NameTab(tab)
	local text = tab._buiText
	local shown = text:GetText()
	if not shown or IsSecret(shown) then return end
	-- ours in capitals is still the same name
	if not text._buiName or text._buiName:upper() ~= shown then text._buiName = shown end
	local isUpper = Settings().tabUppercase and not tab._buiChat.isTemporary
	local wanted = isUpper and text._buiName:upper() or text._buiName
	if wanted ~= shown then text:SetText(wanted) end
end

local function StyleTab(tab)
	local settings, text = Settings(), tab._buiText
	StripTab(tab)
	tab:SetHeight(settings.insetTop)
	ApplyShadow(text)
	BUI.SetFont(text, ChatFont(), settings.tabFontSize, settings.tabFontFlags)
	text:SetWordWrap(false)
	text:SetJustifyH('CENTER')
	NameTab(tab)
	text:ClearAllPoints()
	text:SetPoint('CENTER', tab, 'CENTER', 0, 0)
	if tab.conversationIcon then tab.conversationIcon:Hide() end
	PaintTab(tab, IsTabSelected(tab))
	ApplyTabAlpha(tab)
end

local function StyleTabs()
	for _, tab in ipairs(tabs) do StyleTab(tab) end
	FCFDock_UpdateTabs(GeneralDockManager, true)
end

local function AlignTab(tab)
	local point, relativeTo, relativePoint, x, y = tab:GetPoint(1)
	if point == 'LEFT' and y ~= 0 then tab:SetPoint(point, relativeTo, relativePoint, x, 0) end
	if tab._buiCollapsed then
		if tab:GetWidth() ~= 1 then tab:SetWidth(1) end
		return
	end

	-- Blizzard makes most of them 90 wide no matter the name, and counts on it once they scroll
	local width, nameWidth = tab:GetWidth(), tab._buiText:GetUnboundedStringWidth()
	if not IsSecret(nameWidth) and not GeneralDockManager.overflowButton:IsShown() then
		width = math.min(width, math.ceil(nameWidth) + TABS.sidePad)
		tab:SetWidth(width)
	end
	tab._buiText:SetWidth(math.max(1, width - TABS.textPad * 2))
	FitTabLine(tab)
end

local function AlignTabs(dock)
	if not tabsMoved or dock ~= GeneralDockManager or not dock:IsVisible() then return end
	tabsMoved = false
	for _, chat in ipairs(dock.DOCKED_CHAT_FRAMES) do
		local tab = TabOf(chat)
		if tab._buiChat then AlignTab(tab) end
	end
end

local function PulseText(tab)
	local text = tab:CreateFontString(nil, 'OVERLAY')
	text:SetAllPoints(tab._buiText)
	text:SetWordWrap(false)
	text:Hide()
	text.fade = text:CreateAnimationGroup()
	text.fade:SetLooping('BOUNCE')
	local alpha = text.fade:CreateAnimation('Alpha')
	alpha:SetFromAlpha(1)
	alpha:SetToAlpha(0)
	alpha:SetDuration(math.pi / 5)
	alpha:SetSmoothing('IN_OUT')
	return text
end

local function StopPulse(tab)
	if not tab._buiPulse then return end
	tab._buiPulse.fade:Stop()
	tab._buiPulse:Hide()
	tab._buiPulse = nil
	PaintTab(tab, IsTabSelected(tab))
	ApplyTabAlpha(tab)
end

local function StartPulse(tab)
	if tab._buiPulse or IsTabSelected(tab) then return end
	tab._buiPulseText = tab._buiPulseText or PulseText(tab)
	local text, pulse = tab._buiText, tab._buiPulseText
	pulse:SetShadowOffset(text:GetShadowOffset())
	pulse:SetShadowColor(text:GetShadowColor())
	BUI.SetFont(pulse, text:GetFont())
	pulse:SetText(text:GetText())
	pulse:SetTextColor(unpack(Settings().flashColor))
	tab._buiPulse = pulse
	PaintTab(tab, false)
	ApplyTabAlpha(tab)
	pulse:Show()
	pulse.fade:Play()
end

local function RefreshPulses()
	for _, tab in ipairs(tabs) do
		if tab._buiPulse then
			StopPulse(tab)
			if Settings().tabFlash then StartPulse(tab) end
		end
	end
end

local function IsHovered(frame)
	return frame:IsShown() and frame:IsMouseOver()
end

local function IsChatInUse()
	if panel:IsMouseOver() or buttonBar:IsMouseOver() then return true end
	for _, chat in ipairs(frames) do
		local editBox = chat.editBox
		if IsHovered(chat) or IsHovered(editBox) or editBox:IsShown() and editBox:HasFocus() then return true end
	end
	for _, tab in ipairs(tabs) do
		if IsHovered(tab) then return true end
	end
	return false
end

local function SetChatAlpha(alpha)
	if fade.alpha == alpha then return end
	fade.alpha = alpha
	panel:SetAlpha(alpha)
	for _, chat in ipairs(frames) do chat:SetAlpha(alpha) end
	for _, tab in ipairs(tabs) do ApplyTabAlpha(tab) end
end

local function StopFader()
	fader:SetScript('OnUpdate', nil)
	fade.target = 1
	SetChatAlpha(1)
end

local function UpdateFade(_, elapsed)
	fade.waited = fade.waited + elapsed
	if fade.waited < 0.1 and fade.alpha == fade.target then return end
	fade.waited = 0
	if not Enabled() or not Settings().mouseoverFade then return StopFader() end

	local now = GetTime()
	if IsChatInUse() then fade.lastActive = now end
	if now - fade.lastActive < Settings().fadeDelay then
		fade.target = 1
		SetChatAlpha(math.min(1, fade.alpha + elapsed * 4))
	else
		fade.target = 0
		SetChatAlpha(math.max(0, fade.alpha - elapsed * 1.5))
	end
	if fade.target == 0 and fade.alpha == 0 then fader:SetScript('OnUpdate', nil) end
end

local function StartFader()
	if Settings().mouseoverFade then fader:SetScript('OnUpdate', UpdateFade) end
end

local function WakeChat()
	fade.lastActive = GetTime()
	StartFader()
end

local function StartFaderOnHover()
	if Enabled() then StartFader() end
end

local function SkinTab(tab, chat)
	tab._buiChat, tab._buiText = chat, tab.Text
	table.insert(tabs, tab)
	tab:HookScript('OnEnter', StartFaderOnHover)
	AddTabArt(tab)
	StyleTab(tab)
	Hook(tab, 'SetAlpha', function(_, _, isOurs)
		if not isOurs then ApplyTabAlpha(tab) end
	end)
	LiftFrame(tab, GeneralDockManager:GetFrameLevel() + 3)
end

-- the other side when there's no room on the one you picked
local function ButtonSpot()
	local spot = Settings().buttonSpot
	if spot == 'TABS' or not panel:GetLeft() then return spot end
	local needed = BUTTON.size + BUI.Pixel.PixelSize(1)
	local room = {
		LEFT = panel:GetLeft(), RIGHT = UIParent:GetRight() - panel:GetRight(),
		BOTTOM = panel:GetBottom(), TOP = UIParent:GetTop() - panel:GetTop(),
	}
	local other = OPPOSITE[spot]
	return room[spot] < needed and room[other] >= needed and other or spot
end

local function PlaceEditBox(chat)
	local settings, editBox, spot = Settings(), chat.editBox, EditBoxSpot()
	local edge, chatEdge = unpack(EDIT_BOX_EDGES[spot])
	local y = 0
	if spot == 'TOP' then y = settings.insetTop end
	if spot == 'BOTTOM' then y = -settings.insetBottom end
	-- past the buttons when both are on the same side
	if spot == ButtonSpot() then y = y + (spot == 'TOP' and 1 or -1) * (BUTTON.size + BUI.Pixel.PixelSize(1)) end
	editBox:ClearAllPoints()
	editBox:SetPoint(edge .. 'LEFT', chat, chatEdge .. 'LEFT', -settings.insetX, y)
	editBox:SetPoint(edge .. 'RIGHT', chat, chatEdge .. 'RIGHT', settings.insetX, y)
	editBox:SetHeight(settings.editboxHeight)
	editBox:SetClampedToScreen(true)
end

local function StyleEditBox(editBox)
	local red, green, blue = PanelColor()
	ApplyShadow(editBox)
	BUI.SetFont(editBox, ChatFont(), Settings().editFontSize, '')
	editBox:SetTextColor(1, 1, 1)
	editBox:SetBackdropColor(red, green, blue, 1)
	editBox:SetBackdropBorderColor(BorderColor())
end

-- /t and a space means whoever we have targeted
local function FillTargetName(editBox, userInput)
	if not userInput or not Enabled() then return end
	local text = editBox:GetText()
	if IsSecret(text) or text:lower() ~= '/t ' or BUI.Tools.IsChatHeaderSecret(editBox) then return end
	if not UnitExists('target') or not UnitIsPlayer('target') then return end
	local name = GetUnitName('target', true)
	if name and name ~= '' then editBox:SetText('/w ' .. name .. ' ') end
end

local function SkinEditBox(chat)
	local editBox = chat.editBox
	local name = editBox:GetName()
	for _, side in ipairs({ 'Left', 'Mid', 'Right' }) do
		HideTexture(_G[name .. side])
		HideTexture(editBox['focus' .. side])
	end
	AddEditHistory(editBox)
	BUILib.Skin.Backdrop(editBox)
	editBox:SetTextInsets(8, 8, 2, 2)
	StyleEditBox(editBox)

	editBox:HookScript('OnShow', function() PlaceEditBox(chat) end)
	editBox:HookScript('OnTextChanged', FillTargetName)
	editBox:HookScript('OnEditFocusGained', function()
		editBox:SetBackdropBorderColor(MUTED[1], MUTED[2], MUTED[3], 1)
		if Enabled() then WakeChat() end
	end)
	editBox:HookScript('OnEditFocusLost', function() editBox:SetBackdropBorderColor(BorderColor()) end)
end

local function PlacePanel()
	local settings, edge = Settings(), Settings().borderThickness
	KeepOffTheWall()
	panel:ClearAllPoints()
	panel:SetPoint('BOTTOMLEFT', ChatFrame1, 'BOTTOMLEFT', -settings.insetX, -settings.insetBottom)
	panel:SetPoint('TOPRIGHT', ChatFrame1, 'TOPRIGHT', settings.insetX + GUTTER, settings.insetTop)
	panel.strip:ClearAllPoints()
	panel.strip:SetPoint('TOPLEFT', panel, 'TOPLEFT', edge, -edge)
	panel.strip:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', -edge, -edge)
	panel.strip:SetHeight(settings.insetTop)
end

local function PaintPanel()
	local settings, square = Settings(), panel.square
	local red, green, blue, alpha = PanelColor()
	local texture = settings.bgTexture ~= 'SOLID' and SharedMedia:Fetch('statusbar', settings.bgTexture)
	if texture then
		square.fill:SetTexture(texture)
		square.fill:SetVertexColor(red, green, blue, alpha)
	else
		square.fill:SetVertexColor(1, 1, 1, 1)
		square.fill:SetColorTexture(red, green, blue, alpha)
	end

	for _, side in ipairs({ 'top', 'bottom', 'left', 'right' }) do square[side]:SetColorTexture(BorderColor()) end
	square.top:SetHeight(settings.borderThickness)
	square.bottom:SetHeight(settings.borderThickness)
	square.left:SetWidth(settings.borderThickness)
	square.right:SetWidth(settings.borderThickness)
end

local function PlaceButtonBar()
	local spot = ButtonSpot()
	buttonBar:ClearAllPoints()
	if spot == 'TABS' then
		local top = math.floor((Settings().insetTop - BUTTON.size) / 2)
		buttonBar:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', -TabLineInset(), -top)
	else
		local gap, point, panelPoint, x, y = BUI.Pixel.PixelSize(1), unpack(BUTTON_EDGES[spot])
		buttonBar:SetPoint(point, panel, panelPoint, x * gap, y * gap)
	end
end

local function StartDrag(allowMethod, startMethod, corner)
	if InCombatLockdown() then return end
	KeepOffTheWall()
	ChatFrame1[allowMethod](ChatFrame1, true)
	ChatFrame1[startMethod](ChatFrame1, corner)
end

local function StopDrag()
	ChatFrame1:StopMovingOrSizing()
	SaveGeometry()
	PlaceButtonBar()
end

local function UpdateMover()
	local settings = Settings()
	local isMovable = settings.dragToMove and not settings.locked and not settings.chatHidden
	mover:ClearAllPoints()
	mover:SetPoint('TOPLEFT', ChatFrame1, 'TOPLEFT', -settings.insetX, settings.insetTop)
	mover:SetPoint('BOTTOMRIGHT', ChatFrame1, 'TOPRIGHT', settings.insetX, 0)
	mover:EnableMouse(isMovable)
	mover:SetShown(isMovable)
end

local function BuildMover()
	mover = CreateFrame('Frame', 'BUI_ChatMover', panel)
	mover:SetFrameStrata('BACKGROUND')
	mover:SetFrameLevel(panel:GetFrameLevel() + 2)
	mover:RegisterForDrag('LeftButton')
	local highlight = mover:CreateTexture(nil, 'ARTWORK')
	highlight:SetAllPoints()
	highlight:SetColorTexture(SELECTED[1], SELECTED[2], SELECTED[3], 1)
	highlight:SetAlpha(0)
	mover:SetScript('OnEnter', function() highlight:SetAlpha(0.08) end)
	mover:SetScript('OnLeave', function() highlight:SetAlpha(0) end)
	mover:SetScript('OnDragStart', function() StartDrag('SetMovable', 'StartMoving') end)
	mover:SetScript('OnDragStop', StopDrag)
	UpdateMover()
end

local function UpdateSizer()
	local settings = Settings()
	local inset = settings.borderThickness + 1
	sizer:ClearAllPoints()
	sizer:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', -inset, -inset)
	sizer:SetShown(HasSizer())
end

local function BuildSizer()
	sizer = CreateFrame('Frame', 'BUI_ChatSizer', UIParent)
	sizer:SetFrameStrata('MEDIUM')
	sizer:SetSize(SIZER, SIZER)
	sizer:SetFrameLevel(ChatFrame1:GetFrameLevel() + 8)
	sizer:EnableMouse(true)
	local grip = sizer:CreateTexture(nil, 'OVERLAY')
	grip:SetTexture(BUILib.GetLibMedia('grabber'))
	grip:SetTexCoord(0, 1, 1, 0)
	grip:SetAllPoints()

	local function LightGrip(hovered)
		local red, green, blue = unpack(hovered and Skin.HoverColor() or IDLE)
		grip:SetVertexColor(red, green, blue, 1)
		sizer:SetAlpha(hovered and 1 or 0.55)
	end
	LightGrip(false)

	-- pulling it bigger stops one pixel from the edge too
	local function LimitSize()
		local chat, settings, pixel = ChatFrame1, Settings(), BUI.Pixel.PixelSizeFor(ChatFrame1, 1)
		local minWidth, minHeight = chat:GetResizeBounds()
		local widest = UIParent:GetWidth() - chat:GetLeft() - settings.insetX - GUTTER - pixel
		local tallest = UIParent:GetHeight() - chat:GetBottom() - settings.insetTop - pixel
		chat:SetResizeBounds(minWidth, minHeight, math.max(widest, minWidth), math.max(tallest, minHeight))
	end

	sizer:SetScript('OnEnter', function() LightGrip(true) end)
	sizer:SetScript('OnLeave', function() LightGrip(false) end)
	sizer:SetScript('OnMouseDown', function()
		LimitSize()
		StartDrag('SetResizable', 'StartSizing', 'TOPRIGHT')
	end)
	sizer:SetScript('OnMouseUp', StopDrag)
	UpdateSizer()
end

local function LightButton(button, hovered)
	button._buiLight:SetShown(hovered)
end

local function AddLight(button)
	if button._buiLight then return end
	local light = button:CreateTexture(nil, 'BACKGROUND')
	light:SetAllPoints()
	light:SetColorTexture(unpack(BUTTON.hover))
	light:Hide()
	button._buiLight = light
end

local function PlaceGlyph(texture, name)
	texture:ClearAllPoints()
	texture:SetPoint('CENTER')
	texture:SetSize(BUTTON.icon, BUTTON.icon)
	BUILib.Widget.SetGlyph(texture, BUILib.GetLibMedia(name))
	texture:SetVertexColor(1, 1, 1, 1)
end

local function ShowButtonTip(button, text)
	GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
	GameTooltip:SetText(text)
	GameTooltip:Show()
end

local function BarButton(name, tip, onClick)
	local button = CreateFrame('Button', nil, buttonBar)
	button:SetFrameStrata('MEDIUM')
	button:SetSize(BUTTON.size, BUTTON.size)
	AddLight(button)
	button.tip = tip
	button.icon = button:CreateTexture(nil, 'ARTWORK')
	PlaceGlyph(button.icon, name)
	button:SetScript('OnEnter', function()
		LightButton(button, true)
		ShowButtonTip(button, button.tip)
		WakeChat()
	end)
	button:SetScript('OnLeave', function()
		LightButton(button, false)
		GameTooltip:Hide()
	end)
	button:SetScript('OnClick', onClick)
	return button
end

local function OpenSettings()
	if not BUI.PageEngine.EnsureLoaded() then return end
	BUI.PageEngine.Show()
	BUI.PageEngine.NavigateToID('chat')
end

local function PaintLock()
	local lock, locked = buttonBar.lock, Settings().locked
	lock.tip = locked and 'Unlock chat' or 'Lock chat'
	if locked then
		lock.icon:SetVertexColor(MUTED[1], MUTED[2], MUTED[3], 1)
	else
		lock.icon:SetVertexColor(1, 1, 1, 1)
	end
end

local function ToggleLock(lock)
	Settings().locked = not Settings().locked
	PaintLock()
	ShowButtonTip(lock, lock.tip)
	UpdateMover()
	UpdateSizer()
	LayoutButtons()
end

local function BuildButtonBar()
	buttonBar = CreateFrame('Frame', nil, panel)
	buttonBar:SetSize(BUTTON.size, BUTTON.size)
	buttonBar:SetClampedToScreen(true)
	buttonBar.cog = BarButton('cog', 'Chat settings', OpenSettings)
	buttonBar.copy = BarButton('copy', 'Copy chat', ToggleCopyWindow)
	buttonBar.lock = BarButton('lock', nil, ToggleLock)
	PaintLock()
end

local function BuildPanel()
	panel = CreateFrame('Frame', 'BUI_ChatPanel', UIParent)
	panel:SetFrameStrata('BACKGROUND')
	panel:SetFrameLevel(math.max(0, ChatFrame1:GetFrameLevel() - 1))
	panel.square = BUILib.Skin.SquarePanel(panel, { bg = { PanelColor() }, border = { BorderColor() } })
	panel.strip = panel:CreateTexture(nil, 'BORDER')
	panel.strip:SetColorTexture(0, 0, 0, 0.22)
	PlacePanel()
	C_Timer.After(0, BUI.Datatext.Apply)
	BuildButtonBar()
	BuildMover()
	BuildSizer()
	RegisterUrlLinks()
end

local function SetArtAlpha(button, alpha)
	for _, getter in ipairs(STATE_ART) do
		local texture = button[getter](button)
		if texture then texture:SetAlpha(alpha) end
	end
end

local function AddGlyph(button, name)
	button._buiGlyph = button._buiGlyph or button:CreateTexture(nil, 'OVERLAY')
	PlaceGlyph(button._buiGlyph, name)
	button._buiGlyph:Show()
end

local function SkinVoiceButton(button)
	SetArtAlpha(button, 0)
	button.Icon:SetDesaturated(true)
	button.Icon:SetSize(BUTTON.icon, BUTTON.icon)
	if button._buiVoiceHook then return end
	button._buiVoiceHook = true
	local function HideHighlight()
		local highlight = dressed[button] and button:GetHighlightTexture()
		if highlight then highlight:SetAlpha(0) end
	end
	Hook(button, 'SetHighlight', HideHighlight)
	Hook(button, 'UpdateHighlight', HideHighlight)
end

local function SkinFriendsButton(button)
	for key in pairs(FRIENDS_ART) do
		local texture = button[key]
		texture:SetTexture(nil)
		if not texture._buiBlankHook then
			texture._buiBlankHook = true
			Hook(texture, 'SetAtlas', function()
				if dressed[button] then texture:SetTexture(nil) end
			end)
		end
	end
	button.FriendCount:Hide()
	button.QueueCount:Hide()
	AddGlyph(button, 'profile')
end

local function SkinButton(button)
	if button == ChatFrameMenuButton then
		SetArtAlpha(button, 0)
		AddGlyph(button, 'more')
	elseif button == QuickJoinToastButton then
		SkinFriendsButton(button)
	else
		SkinVoiceButton(button)
	end
end

local function HookButton(button)
	if button._buiBarHook then return end
	button._buiBarHook = true
	-- the only one Blizzard gives no tooltip
	local tip = button == ChatFrameMenuButton and 'Chat menu'
	button:HookScript('OnEnter', function()
		if not dressed[button] then return end
		LightButton(button, true)
		if tip then ShowButtonTip(button, tip) end
		WakeChat()
	end)
	button:HookScript('OnLeave', function()
		if not dressed[button] then return end
		LightButton(button, false)
		if tip then GameTooltip:Hide() end
	end)
	button:HookScript('OnShow', LayoutButtonsLater)
	button:HookScript('OnHide', LayoutButtonsLater)
end

local function AdoptButton(button)
	button._buiOrigParent = button._buiOrigParent or button:GetParent()
	button:SetParent(buttonBar)
	button:SetFrameLevel(buttonBar:GetFrameLevel() + 1)
	button:SetSize(BUTTON.size, BUTTON.size)
	if button.UpdateVisibleState then button:UpdateVisibleState() end
	if dressed[button] then return end
	dressed[button] = true
	AddLight(button)
	SkinButton(button)
	HookButton(button)
end

local function ReleaseButton(button)
	if not dressed[button] then return end
	dressed[button] = nil
	LightButton(button, false)
	SetArtAlpha(button, 1)
	if button._buiGlyph then button._buiGlyph:Hide() end
	if button == QuickJoinToastButton then
		for key, atlas in pairs(FRIENDS_ART) do button[key]:SetAtlas(atlas) end
		button.FriendCount:Show()
		button.QueueCount:Show()
	elseif button ~= ChatFrameMenuButton then
		button.Icon:SetDesaturated(false)
		button.Icon:SetSize(button.fixedIconWidth, button.fixedIconHeight)
	end
	button:SetParent(button._buiOrigParent)
	button._buiOrigParent = nil
end

function LayoutButtons()
	if not Enabled() or not panel then return end
	local settings = Settings()
	buttonBar:SetShown(not settings.chatHidden)
	buttonBar.copy:SetShown(settings.showCopyButton)

	local adopted = {}
	if not settings.hideVoiceButtons then tAppendAll(adopted, VoiceButtons()) end
	if not settings.hideButtons then tAppendAll(adopted, SocialButtons()) end
	for _, button in ipairs(adopted) do AdoptButton(button) end

	local buttons = { buttonBar.cog, buttonBar.copy, buttonBar.lock }
	local gap, offset = BUI.Pixel.PixelSize(1), 0
	local isColumn = settings.buttonSpot == 'LEFT' or settings.buttonSpot == 'RIGHT'
	tAppendAll(buttons, adopted)
	for _, button in ipairs(buttons) do
		button:ClearAllPoints()
		button:SetPoint('TOPLEFT', buttonBar, 'TOPLEFT', isColumn and 0 or offset, isColumn and -offset or 0)
		if button:IsShown() then offset = offset + BUTTON.size + gap end
	end
	local length = offset - gap
	buttonBar:SetSize(isColumn and BUTTON.size or length, isColumn and length or BUTTON.size)
	PlaceButtonBar()
	PlaceDockEnd()
end

local function LineWidth(chat)
	local _, fontSize = chat:GetFont()
	return chat:GetWidth() - math.floor(fontSize / 2)
end

local function NarrowLines(chat)
	local width = LineWidth(chat)
	for _, line in ipairs(chat.visibleLines) do line:SetWidth(width) end
end

local function Ruler(chat)
	if not chat._buiMeasure then
		chat._buiMeasure = chat:CreateFontString(nil, 'BACKGROUND')
		chat._buiMeasure:Hide()
		chat._buiMeasure:SetNonSpaceWrap(true)
	end
	BUI.SetFont(chat._buiMeasure, chat:GetFont())
	chat._buiMeasure:SetWidth(LineWidth(chat))
	return chat._buiMeasure
end

-- Blizzard lets you scroll the last line all the way up, we stop when the oldest ones fill the window
local function MaxOffset(chat)
	local count, chatHeight = chat:GetNumMessages(), chat:GetHeight()
	if count <= 1 then return 0 end
	if chatHeight <= 0 then return count - 1 end

	local ruler = Ruler(chat)
	local lineHeight, spacing = math.max(1, ruler:GetLineHeight()), ruler:GetSpacing()
	local filled = 0
	for index = count, 1, -1 do
		local entry, height = chat.historyBuffer:GetEntryAtIndex(index), lineHeight
		if entry.message ~= nil then
			ruler:SetText(entry.message)
			local measured = ruler:GetStringHeight()
			if not IsSecret(measured) and measured > 0 then height = measured end
		end
		if filled + height > chatHeight then return index end
		filled = filled + height + spacing
	end
	return 0
end

local function ResizeText(delta)
	local settings = Settings()
	local size = math.clamp(settings.fontSize + (delta > 0 and 1 or -1), 8, 22)
	if size == settings.fontSize then return end
	settings.fontSize = size
	ApplyMessageFonts()
end

local function OnMouseWheel(chat, delta)
	local isUp = delta > 0
	if not Enabled() then
		chat[isUp and 'ScrollUp' or 'ScrollDown'](chat)
		return
	end
	if IsControlKeyDown() then return ResizeText(delta) end

	if IsShiftKeyDown() then
		chat[isUp and 'ScrollToTop' or 'ScrollToBottom'](chat)
	else
		chat:ScrollByAmount(isUp and Settings().scrollLines or -Settings().scrollLines)
	end
	if isUp then
		local maxOffset = MaxOffset(chat)
		if chat:GetScrollOffset() > maxOffset then chat:SetScrollOffset(maxOffset) end
	end
	WakeChat()
end

local function OnLinkEnter(chat, link)
	if not Enabled() or not Settings().hoverTooltips or IsSecret(link) then return end
	if not LINKS_WITH_TIPS[link:match('^([^:]+)')] then return end
	GameTooltip:SetOwner(chat, 'ANCHOR_CURSOR')
	-- some links throw
	if pcall(GameTooltip.SetHyperlink, GameTooltip, link) then
		GameTooltip:Show()
	else
		GameTooltip:Hide()
	end
end

local function AddMouse(chat)
	chat:SetScript('OnMouseWheel', OnMouseWheel)
	chat:EnableMouseWheel(true)
	chat:EnableMouse(true)
	chat:SetHyperlinksEnabled(true)
	chat:HookScript('OnEnter', StartFaderOnHover)
	chat:HookScript('OnHyperlinkEnter', OnLinkEnter)
	chat:HookScript('OnHyperlinkLeave', GameTooltip_Hide)
end

local function PlaceScrollBar(chat)
	local settings, bar = Settings(), chat._buiSB
	local inset = settings.borderThickness + 2
	local x = settings.insetX + GUTTER - inset - 2
	bar:ClearAllPoints()
	bar:SetPoint('TOP', chat, 'TOPRIGHT', x, -inset)
	bar:SetPoint('BOTTOM', chat, 'BOTTOMRIGHT', x, inset - settings.insetBottom)
end

local function AddScrollBar(chat)
	local lastOffset, lastCount, lastHeight
	local bar = ScrollBar(chat, {
		minThumb = 16,
		IsSame = function(height)
			local offset, count = chat:GetScrollOffset(), chat:GetNumMessages()
			if offset == lastOffset and count == lastCount and height == lastHeight then return true end
			lastOffset, lastCount, lastHeight = offset, count, height
			return false
		end,
		Read = function()
			local maxOffset = MaxOffset(chat)
			if maxOffset <= 0 then return end
			local _, fontSize = chat:GetFont()
			local visible = math.max(1, math.floor(chat:GetHeight() / math.max(1, fontSize + chat:GetSpacing())))
			return visible / chat:GetNumMessages(), math.clamp(1 - chat:GetScrollOffset() / maxOffset, 0, 1)
		end,
		Seek = function(fraction) chat:SetScrollOffset(math.round((1 - fraction) * MaxOffset(chat))) end,
	})
	bar:SetFrameLevel(chat:GetFrameLevel() + 6)
	chat._buiSB = bar
	PlaceScrollBar(chat)
	Hook(chat, 'SetScrollOffset', bar.Update)
	chat:HookScript('OnSizeChanged', bar.Update)
	bar.Update()
end

local function StripChatFrame(chat)
	BUILib.Skin.StripTextures(chat)
	chat.Background:Hide()
	StayHidden(chat.Background, '_buiKilled', Always)
	Bury(chat.ScrollBar)
	Bury(chat.ScrollToBottomButton)
	chat:SetClampRectInsets(0, 0, 0, 0)
end

local function BuildChatFrame(chat)
	table.insert(frames, chat)
	AddScrollBar(chat)
	Hook(chat, 'AddMessage', OnMessage)
	Hook(chat, 'RefreshLayout', NarrowLines)
	AddMouse(chat)
	StripChatFrame(chat)
	ApplyMessageFont(chat, Settings().fontSize)
	SkinTab(TabOf(chat), chat)
	SkinEditBox(chat)
end

local function SkinChatFrames()
	for _, name in ipairs(CHAT_FRAMES) do
		local chat = _G[name]
		if not tContains(frames, chat) then BuildChatFrame(chat) end
		ManageHidden(chat.buttonFrame, true)
		PlaceEditBox(chat)
	end
end

local function ApplyChatFrame(chat)
	local settings = Settings()
	ApplyShadow(chat)
	ApplyMessageFont(chat, settings.fontSize)
	chat:SetFading(settings.msgFade)
	chat:SetTimeVisible(settings.msgFadeTime)
	PlaceEditBox(chat)
	PlaceScrollBar(chat)
	chat._buiSB.Update()
	StyleEditBox(chat.editBox)
end

-- two timestamps look silly, so Blizzard's goes off and comes back when ours does
local function ApplyTimestampCVar()
	local settings = Settings()
	if Enabled() and settings.timestamps then
		local current = GetCVar('showTimestamps')
		if current == 'none' then return end
		settings.blizzTimestamps = current
		SetCVar('showTimestamps', 'none')
	elseif settings.blizzTimestamps then
		SetCVar('showTimestamps', settings.blizzTimestamps)
		settings.blizzTimestamps = nil
	end
end

local function ApplySettings()
	if not panel or not Enabled() then return end
	local settings = Settings()
	PlacePanel()
	PaintPanel()
	PlaceDock()
	ApplyTimestampCVar()
	for _, chat in ipairs(frames) do ApplyChatFrame(chat) end

	for _, button in ipairs(SocialButtons()) do ManageHidden(button, settings.hideButtons) end
	for _, button in ipairs(VoiceButtons()) do ManageHidden(button, settings.hideVoiceButtons) end
	CollapseTab(ChatFrame2Tab, settings.hideLogTab)
	StyleTabs()
	RefreshPulses()
	LayoutButtons()
	UpdateMover()
	UpdateSizer()
	PaintLock()
	if settings.mouseoverFade then
		StartFader()
	else
		StopFader()
	end
end

local function FramesToHide()
	local targets = {}
	for _, name in ipairs(CHAT_FRAMES) do
		local chat = _G[name]
		tAppendAll(targets, { chat, TabOf(chat), chat.buttonFrame })
	end
	-- the combat log bar comes with its own addon, may not be there yet
	for _, name in ipairs(HIDDEN_WITH_CHAT) do table.insert(targets, _G[name]) end
	return targets
end

local function IsHiddenWithChat()
	return isChatHidden and Enabled()
end

local function ApplyChatHidden()
	isChatHidden = Settings().chatHidden and Enabled()
	for _, frame in ipairs(FramesToHide()) do
		if isChatHidden then
			StayHidden(frame, '_buiChatHideHook', IsHiddenWithChat)
			if frame:IsShown() then shownBefore[frame] = true end
			frame:Hide()
		elseif shownBefore[frame] then
			frame:Show()
		end
	end
	if not isChatHidden then
		wipe(shownBefore)
		FCF_DockUpdate()
	end
	-- only the art, the datatexts still go by where the panel is
	if panel then
		for _, texture in pairs(panel.square) do texture:SetShown(not isChatHidden) end
		panel.strip:SetShown(not isChatHidden)
		UpdateMover()
		UpdateSizer()
	end
	LayoutButtons()
end

local function HookHiding()
	Hook(ChatFrameUtil, 'ActivateChat', function(editBox)
		if isChatHidden then ChatFrameUtil.DeactivateChat(editBox) end
	end)
	-- whispers in their own window
	Hook('FCF_OpenTemporaryWindow', function()
		if isChatHidden then ApplyChatHidden() end
		if not panel then return end
		SkinChatFrames()
		C_Timer.After(0, ApplySettings)
	end)
	if Settings().chatHidden then ApplyChatHidden() end
end

local function FindConflict()
	for _, name in ipairs(OTHER_CHAT_ADDONS) do
		if C_AddOns.IsAddOnLoaded(name) then return name end
	end
end

local function HookTabs()
	Hook('FCFTab_UpdateColors', function(tab, selected)
		tabsMoved = true
		if not tab._buiChat then return end
		if selected == nil then selected = IsTabSelected(tab) end
		if selected then StopPulse(tab) end
		PaintTab(tab, selected)
		ApplyTabAlpha(tab)
	end)
	hooksecurefunc('FCFDock_UpdateTabs', AlignTabs)
	Hook('FCF_SetWindowName', function(chat)
		local tab = TabOf(chat)
		if tab._buiChat then StyleTab(tab) end
	end)
	Hook('FCF_StartAlertFlash', function(chat)
		local tab = TabOf(chat)
		if Settings().tabFlash and tab._buiChat then StartPulse(tab) end
	end)
	Hook('FCF_StopAlertFlash', function(chat) StopPulse(TabOf(chat)) end)
end

-- the size comes along, or sits on the menu line that got clicked
local function OnBlizzardFontSize(line, _, size)
	Settings().fontSize = size or line.value
	ApplyMessageFonts()
end

local function PutChatBack()
	if not Enabled() or IsWhereSaved() then return end
	RestoreGeometry()
	PlaceDock()
	PlacePanel()
	PlaceButtonBar()
	PlaceEditBox(ChatFrame1)
	PlaceScrollBar(ChatFrame1)
	UpdateMover()
	UpdateSizer()
end

-- Edit Mode has its own idea of where chat goes
local function HookGeometry(chat)
	local PutChatBackLater = BUI.Dispatcher.New(PutChatBack)
	local function OnMoved()
		if not isPlacing then PutChatBackLater() end
	end
	Hook(chat, 'UpdateSystem', PutChatBack)
	for _, method in ipairs({ 'SetPoint', 'SetSize', 'SetWidth', 'SetHeight' }) do Hook(chat, method, OnMoved) end
	BUI.Events:Register('PLAYER_ENTERING_WORLD', 'Skinning.Chat', PutChatBackLater)
end

local function InstallChat(chat)
	HookHiding()
	local name = FindConflict()
	if name then
		isConflicted = true
		BUI.Print('Chat skin off, ' .. name .. ' owns chat. Disable it and /reload.')
		return
	end
	HookTabs()
	HookGeometry(chat)
	Hook('FCF_SetChatWindowFontSize', OnBlizzardFontSize)
	Hook(ChatAlertFrame, 'UpdateAnchors', LayoutButtonsLater)
end

local RestoreMessages
do
	local KEPT_LINES = 100
	-- only people talking, loot and login spam can go
	local TALK = {
		CHAT_MSG_SAY = true, CHAT_MSG_YELL = true, CHAT_MSG_EMOTE = true, CHAT_MSG_TEXT_EMOTE = true,
		CHAT_MSG_WHISPER = true, CHAT_MSG_WHISPER_INFORM = true, CHAT_MSG_BN_WHISPER = true, CHAT_MSG_BN_WHISPER_INFORM = true,
		CHAT_MSG_GUILD = true, CHAT_MSG_GUILD_DISCORD = true, CHAT_MSG_OFFICER = true,
		CHAT_MSG_PARTY = true, CHAT_MSG_PARTY_LEADER = true,
		CHAT_MSG_RAID = true, CHAT_MSG_RAID_LEADER = true, CHAT_MSG_RAID_WARNING = true,
		CHAT_MSG_INSTANCE_CHAT = true, CHAT_MSG_INSTANCE_CHAT_LEADER = true,
		CHAT_MSG_CHANNEL = true, CHAT_MSG_COMMUNITIES_CHANNEL = true,
	}
	local isRestored = false

	-- the numbers in these start over every login, an old one would open somebody else
	local function DropOldLinks(text)
		text = text:gsub('|HBNplayer.-|h(.-)|h', '%1')
		text = text:gsub('|Hdiscorduser.-|h(.-)|h', '%1')
		return (text:gsub('(|Hplayer:[^:|]+):[^|]*|h', '%1|h'))
	end

	-- same for the names of Battle.net friends, so they get their tag
	local function NameFriend(text, accountID)
		if not text:find('|K', 1, true) then return text end
		local account = accountID and C_BattleNet.GetAccountInfoByID(accountID)
		if not account or not account.battleTag then return end
		return (text:gsub('|K.-|k', (account.battleTag:gsub('#.*', ''))))
	end

	local function TextToKeep(entry)
		if entry._buiKept then return entry.message end
		if not entry.extraData then return end
		local event, arguments = entry.extraData[4], entry.extraData[5]
		if not TALK[event] or IsSecret(entry.message) or C_ChatInfo.IsChatLineCensored(arguments[11]) then return end
		return NameFriend(DropOldLinks(entry.message), arguments[13])
	end

	-- newest first
	local function LinesToKeep(chat)
		local lines = {}
		for index = 1, chat:GetNumMessages() do
			local entry = chat.historyBuffer:GetEntryAtIndex(index)
			local text = TextToKeep(entry)
			if text then table.insert(lines, { text, entry.r, entry.g, entry.b }) end
			if #lines == KEPT_LINES then break end
		end
		return lines
	end

	local function SaveMessages()
		local saved = wipe(BUI.db.char.chatMessages)
		if not Enabled() or not Settings().keepMessages then return end
		for _, chat in ipairs(frames) do
			local lines = LinesToKeep(chat)
			if #lines > 0 and not chat.isTemporary then saved[chat:GetID()] = lines end
		end
	end

	local function PutBack(chat, lines)
		for _, line in ipairs(lines) do
			if chat.historyBuffer:IsFull() then break end
			chat:BackFillMessage(unpack(line))
			chat.historyBuffer:GetEntryAtIndex(chat:GetNumMessages())._buiKept = true
		end
		chat._buiSB.Update()
	end

	function RestoreMessages()
		if isRestored then return end
		isRestored = true
		local character = BUI.db.char
		character.chatMessages = character.chatMessages or {}
		-- on PLAYER_LOGOUT the defaults are gone already
		BUI.db.RegisterCallback(context, 'OnDatabaseShutdown', SaveMessages)
		if not Settings().keepMessages then return end
		for _, chat in ipairs(frames) do
			local lines = character.chatMessages[chat:GetID()]
			if lines then PutBack(chat, lines) end
		end
	end
end

local function PlaceChat()
	RestoreGeometry()
	PlaceButtonBar()
end

local function EnableChat()
	if isConflicted then return end
	if not panel then BuildPanel() end
	panel:Show()
	SkinChatFrames()
	for _, chat in ipairs(frames) do chat._buiSB:Show() end
	ApplySettings()
	RestoreMessages()
	if Settings().chatHidden or isChatHidden then ApplyChatHidden() end
	PlaceChat()
	C_Timer.After(0.5, PlaceChat)
end

local function ReleaseTab(tab)
	StopPulse(tab)
	tab:SetAlpha(1, true)
	tab._buiLine:Hide()
	tab._buiFill:Hide()
	tab._buiText:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
end

local function DisableChat()
	panel:Hide()
	mover:Hide()
	sizer:Hide()
	StopFader()
	for _, chat in ipairs(frames) do
		chat:SetAlpha(1)
		chat._buiSB:Hide()
		ManageHidden(chat.buttonFrame, false)
	end
	for _, tab in ipairs(tabs) do ReleaseTab(tab) end

	local buttons = SocialButtons()
	tAppendAll(buttons, VoiceButtons())
	for _, button in ipairs(buttons) do
		ReleaseButton(button)
		ManageHidden(button, false)
	end
	CollapseTab(ChatFrame2Tab, false)
	ApplyTimestampCVar()
end

context.Window('ChatFrame1', { install = InstallChat, enable = EnableChat })

context.OnDisable(function()
	if panel then DisableChat() end
	if isChatHidden then ApplyChatHidden() end
end)

function context.info.reset()
	MergeTable(Settings(), CopyTable(BUI.Defaults.profile.skinning.chatSettings))
	ApplySettings()
	if isChatHidden then ApplyChatHidden() end
end

-- too many locals for one file otherwise
do
	local function Reader(key)
		return function() return Settings()[key] end
	end

	local function Writer(key)
		return function(value) Settings()[key] = value end
	end

	local function WriterAndApply(key)
		return function(value)
			Settings()[key] = value
			ApplySettings()
		end
	end

	local function Slider(label, key, low, high)
		return { label = label, min = low, max = high, step = 1, get = Reader(key), set = Writer(key) }
	end

	local function Percent(label, key, low)
		return {
			label = label, min = low, max = 100, step = 1,
			get = function() return math.round(Settings()[key] * 100) end,
			set = function(percent) Settings()[key] = percent / 100 end,
		}
	end

	local function Check(label, key)
		return { label = label, get = Reader(key), set = Writer(key) }
	end

	local function Choice(label, key, entries)
		return { label = label, entries = entries, get = Reader(key), set = Writer(key) }
	end

	local function Swatch(tooltip, key)
		return {
			kind = 'swatch', tooltip = tooltip,
			get = function()
				local red, green, blue = unpack(Settings()[key])
				return red, green, blue, 1
			end,
			set = function(red, green, blue) Settings()[key] = { red, green, blue } end,
		}
	end

	local function Cog(tooltip, title, options, icon)
		return { icon = icon, tooltip = tooltip, title = title, options = options }
	end

	-- 0 is the panel one pixel off the edge, and the text starts a bit further in
	local function ChatBox()
		local settings, pixel = Settings(), BUI.Pixel.PixelSize(1)
		local across, up = settings.insetX + pixel, settings.insetBottom + pixel
		local width, height = ChatFrame1:GetSize()
		return {
			w = math.round(width),
			h = math.round(height),
			x = math.round(ChatFrame1:GetLeft() - across),
			y = math.round(ChatFrame1:GetBottom() - up),
			across = across,
			up = up,
		}
	end

	local function BoxSlider(part, label, low, high)
		return {
			label = label, min = low, max = high, step = 1,
			get = function() return ChatBox()[part] end,
			set = function(value)
				if InCombatLockdown() then return end
				local box = ChatBox()
				box[part] = value
				ChatFrame1:SetSize(box.w, box.h)
				ChatFrame1:ClearAllPoints()
				ChatFrame1:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', box.x + box.across, box.y + box.up)
				SaveGeometry()
			end,
		}
	end

	local function TextureChoices()
		local choices = BUI.BuildTextureDropdownItems()
		table.insert(choices, 1, { value = 'SOLID', text = 'Solid Color' })
		return choices
	end

	local function AddLayoutTools(board)
		local screenWidth, screenHeight = math.floor(GetScreenWidth()), math.floor(GetScreenHeight())
		board:AddTools('Layout', 'Where the panel sits, its size and padding, and how it moves', {
			Cog('Position', 'Position', {
				BoxSlider('x', 'From the left', 0, screenWidth),
				BoxSlider('y', 'From the bottom', 0, screenHeight),
			}, 'location'),
			Cog('Size and padding', 'Size', {
				BoxSlider('w', 'Width', 200, math.max(screenWidth, 400)),
				BoxSlider('h', 'Height', 80, math.max(screenHeight, 200)),
				Slider('Side padding', 'insetX', 0, 20),
				Slider('Top bar height', 'insetTop', 12, 40),
				Slider('Bottom padding', 'insetBottom', 0, 20),
			}, 'resize'),
			Cog('Moving and resizing', 'Moving', {
				Check('Lock the frame', 'locked'),
				Check('Drag the top bar to move', 'dragToMove'),
				Check('Show the resize grip', 'showSizer'),
			}),
		}, ApplySettings)
	end

	local function PanelBoard(ui, parent, width)
		local board = ui.Board(parent, width, { title = 'Panel', description = 'The panel behind the chat dock: font, background, border, edit box and where it sits.' })
		board:AddTools('Font', 'Typeface, message and edit box size, outline and shadow', {
			Choice(nil, 'font', BUI.BuildFontDropdownItems(GLOBAL_OPTION)),
			Cog('Sizes, outline and shadow', 'Font', {
				Slider('Message size', 'fontSize', 8, 22),
				Slider('Edit box size', 'editFontSize', 8, 22),
				Choice('Outline', 'fontFlags', OUTLINES),
				Check('Shadow', 'fontShadow'),
			}),
		}, ApplySettings)
		board:AddTools('Background', 'Color, opacity and texture behind the messages', {
			{
				kind = 'swatch', tooltip = 'Background color and opacity', opacity = true, get = PanelColor,
				set = function(red, green, blue, alpha) Settings().bgColor, Settings().bgAlpha = { red, green, blue }, alpha end,
			},
			Choice(nil, 'bgTexture', TextureChoices()),
		}, ApplySettings)
		board:AddTools('Border', 'The edge around the panel', {
			Swatch('Border color', 'borderColor'),
			Cog('Thickness', 'Border', { Slider('Thickness', 'borderThickness', 1, 4) }),
			Check(nil, 'showBorder'),
		}, ApplySettings)
		board:AddTools('Edit box', 'Where you type, and how tall it is', {
			{ entries = EDIT_BOX_CHOICES, get = EditBoxSpot, set = Writer('editboxPosition') },
			Cog('Height', 'Edit box', { Slider('Height', 'editboxHeight', 16, 40) }),
		}, ApplySettings)
		AddLayoutTools(board)
		return board
	end

	local function TabsBoard(ui, parent, width)
		local board = ui.Board(parent, width, { title = 'Tabs', description = 'The chat tabs along the top of the panel.' })
		board:AddTools('Style', 'Tab look, font and names', {
			Choice(nil, 'tabStyle', TAB_STYLES),
			Cog('Font and names', 'Tabs', {
				Slider('Font size', 'tabFontSize', 8, 18),
				Choice('Outline', 'tabFontFlags', OUTLINES),
				Check('Uppercase names', 'tabUppercase'),
				Check('Hide the combat log tab', 'hideLogTab'),
			}),
		}, ApplySettings)
		board:AddTools('Colors', 'Background tabs, the active tab and how see-through they are', {
			Swatch('Background tabs', 'inactiveColor'),
			Swatch('Active tab', 'selectedColor'),
			Cog('Opacity', 'Tab opacity', {
				Percent('Active tab', 'selectedAlpha', 10),
				Percent('Background tabs', 'dockedAlpha', 0),
			}),
		}, ApplySettings)
		board:AddTools('Flash on message', 'Pulse a background tab when a message arrives', {
			Swatch('Flash color', 'flashColor'),
			Check(nil, 'tabFlash'),
		}, ApplySettings)
		return board
	end

	local function ButtonsBoard(ui, parent, width)
		local board = ui.Board(parent, width, { title = 'Chat buttons', description = 'Settings, copy, lock and the ones the game adds.' })
		board:AddTools('Button spot', 'Where the chat buttons sit', { Choice(nil, 'buttonSpot', BUTTON_SPOTS) }, ApplySettings)
		board:AddSwitch('Copy chat button', Reader('showCopyButton'), WriterAndApply('showCopyButton'))
		board:AddSwitch('Hide menu and social buttons', Reader('hideButtons'), WriterAndApply('hideButtons'))
		board:AddSwitch('Hide voice buttons', Reader('hideVoiceButtons'), WriterAndApply('hideVoiceButtons'))
		return board
	end

	local function SetHoverFade(enabled)
		Settings().mouseoverFade = enabled
		if enabled and panel then
			StartFader()
		else
			StopFader()
		end
	end

	local function SetChatHidden(hidden)
		Settings().chatHidden = hidden
		ApplyChatHidden()
	end

	local function MessagesBoard(ui, parent, width)
		local board = ui.Board(parent, width, { title = 'Messages', description = 'What each line shows, fading and history.' })
		board:AddSwitch('Timestamps', Reader('timestamps'), WriterAndApply('timestamps'), 'The time in front of each line')
		board:AddSwitch('Clickable links', Reader('urlCopy'), Writer('urlCopy'), 'Turn web addresses into links you can copy')
		board:AddSwitch('Link tooltips', Reader('hoverTooltips'), Writer('hoverTooltips'), 'Tooltips when hovering links')
		board:AddSwitch('Hide channel numbers', Reader('hideChannelNumbers'), Writer('hideChannelNumbers'))
		board:AddSwitch('Abbreviate channel names', Reader('abbreviateChannels'), Writer('abbreviateChannels'))
		board:AddSwitch('Fade old messages', Reader('msgFade'), WriterAndApply('msgFade'), 'Messages fade out after a while')
		board:AddSwitch('Fade when not hovered', Reader('mouseoverFade'), SetHoverFade, 'The chat fades until the cursor is over it')
		board:AddSwitch('Keep messages', Reader('keepMessages'), Writer('keepMessages'), 'What people said is back after a reload or login')
		board:AddSwitch('Input history', Reader('editHistory'), Writer('editHistory'), 'Up and down arrows step through what you typed')
		board:AddSwitch('Hide chat completely', Reader('chatHidden'), SetChatHidden, 'Hide every chat window and tab')
		board:AddTools('Details', 'Timestamp and link colors, timestamp format, scroll speed and fade timing', {
			Swatch('Timestamp color', 'timestampColor'),
			Swatch('Link color', 'urlColor'),
			Cog('Format, scrolling and fade timing', 'Details', {
				Choice('Timestamp format', 'timestampFormat', TIMESTAMPS),
				Slider('Lines per scroll', 'scrollLines', 1, 10),
				{ label = 'Messages visible for (sec)', min = 10, max = 300, step = 5, separator = true, get = Reader('msgFadeTime'), set = Writer('msgFadeTime') },
				Slider('Hover fade delay (sec)', 'fadeDelay', 0, 10),
			}),
			{ text = 'Clear history', onClick = function() wipe(History()) end },
		}, ApplySettings)
		return board
	end

	function context.info.buildBoards(ui, parent, width)
		return { PanelBoard(ui, parent, width), TabsBoard(ui, parent, width), ButtonsBoard(ui, parent, width), MessagesBoard(ui, parent, width) }
	end
end
