local _, BUI = ...

local Datatext = BUI.Datatext
local DamageMeter = BUI.DamageMeter
local Dragging = BUI.Dragging
local EditMode = BUI.EditMode
local Map = BUI.Minimap
local Knob = EditMode.Knob
local Skin = BUI.Skinning
local Tooltip = BUI.TooltipSkin

local CHAT_MIN = { Width = 200, Height = 80 }
local CHAT_ROOM = 400
local BAR_MAX = { width = 1200, height = 600 }
local TIP = { width = 200, height = 60, pad = 10, gap = 6 }

-- nobody ships a spot for these
local function Never() return false end

local function ShownMap()
	local backdrop = BUI_MinimapBackdrop
	return backdrop and backdrop:IsShown() and backdrop or Minimap
end

local function MapSettings() return BUI.GetDB().interface end

local MAP_OPTIONS = Knob.From(MapSettings, {
	{
		name = 'Look',
		Knob.Slide('Border width', nil, 0, 10, {
			get = function() return MapSettings().minimapBorderWidth end,
			set = Map.SetBorderWidth,
		}),
		Knob.Switch('Rotate with you', 'rotateMinimap'),
	},
	{
		name = 'Text',
		Knob.Switch('Clock', 'minimapClock'),
		Knob.Slide('Clock size', 'minimapClockSize', 8, 24),
		Knob.Solid('Clock color', 'minimapClockColor'),
		Knob.Switch('Zone name', 'minimapZone'),
		Knob.Slide('Zone name size', 'minimapZoneSize', 8, 24),
		Knob.Unless('Difficulty', 'minimapHideDifficulty', MapSettings),
	},
})

EditMode.Add({
	key = 'minimap',
	group = 'Screen',
	name = 'Minimap',
	page = 'minimap',
	row = 'map',
	IsOn = Map.IsLive,
	Frame = function() return Minimap end,
	Rect = function() return EditMode.RectOf(ShownMap()) end,
	Spot = Map.GetOffset,
	SetSpot = function(_, x, y) Map.SetOffset(x, y) end,
	Place = Map.ApplyPosition,
	Apply = Map.ApplyPosition,
	Restyle = function(self)
		local rotates = MapSettings().rotateMinimap
		-- every step of a slider comes through here, the game only has to hear it when it changed
		if C_CVar.GetCVarBool('rotateMinimap') ~= rotates then Map.ToggleRotation(rotates) end
		Map.ApplySettings()
		self:Apply()
		BUI.MinimapIconBars.Refresh()
	end,
	knobs = MAP_OPTIONS,
	-- the offset only means something with the corner it counts from
	PutBack = function(_, shipped)
		Map.SetSpot(BUI.ShippedRead(Map.GetSpot))
		Map.SetOffset(shipped.x, shipped.y)
	end,
	Preview = function(_, isOn)
		if isOn then Map.ToggleUnlock(false) end
	end,
	sizes = { {
		label = 'Size', axis = 'both', min = 100, max = 600,
		get = function() return Map.SizePixelsAt(MapSettings().minimapScale) end,
		set = Map.SetSizePixels,
	} },
})

local Tracker, List = Skin.Tracker, Skin.TrackerList
local trackerParts = {}

-- in an instance it's Blizzard's with our list under it, outside only one of them is there
local function TopOfTracker()
	local card, panel = Tracker.Card(), List.panel
	if card and card:IsShown() then return card end
	if panel and panel:IsShown() then return panel end
end

local function TrackerRect()
	local top = TopOfTracker()
	-- nothing tracked and the sample not up yet
	if not top then return nil end
	if not Tracker.Docked() or not List.panel:IsShown() then return EditMode.RectOf(top) end
	trackerParts[1], trackerParts[2] = top, List.panel
	return EditMode.RectAround(trackerParts)
end

EditMode.Add({
	key = 'objectives',
	group = 'Screen',
	name = 'Objective tracker',
	page = 'objectivetracker',
	-- with nothing tracked there is no frame until edit mode asks the list to stay up
	IsOn = function() return Tracker.Enabled() and (TopOfTracker() ~= nil or EditMode.isOpen and List.enabled) end,
	Frame = TopOfTracker,
	Rect = TrackerRect,
	Spot = function()
		local spot = Tracker.Spot()
		return spot.x, spot.y
	end,
	SetSpot = function(_, x, y) Tracker.SetSpot(x, y) end,
	Place = Tracker.Place,
	Apply = Tracker.Place,
	Restyle = function(self)
		local card = Tracker.Card()
		if card then Tracker.ApplyPanelStyle(card) end
		List.Refresh()
		self:Apply()
	end,
	knobs = Knob.From(Tracker.Settings, {
		{
			name = 'Look',
			Knob.Slide('Opacity', 'cardOpacity', 0, 100),
			Knob.OnUnlessOff('Border', 'cardBorder', Tracker.Settings),
			Knob.OnUnlessOff('Quest type icons', 'showQuestIcons', Tracker.Settings),
		},
		{ name = 'Text', Knob.Slide('Text size', 'fontSize', 8, 16), Knob.Switch('Outlined text', 'fontOutline') },
	}),
	Shipped = function() return { sizes = {} } end,
	PutBack = Tracker.ForgetSpot,
	Preview = function(_, isOn) List.ShowSample(isOn) end,
})

local QuestItem = Tracker.QuestItem

EditMode.Add({
	key = 'questItem',
	group = 'Screen',
	name = 'Quest item button',
	page = 'objectivetracker',
	IsOn = QuestItem.IsWanted,
	Frame = QuestItem.Sample,
	Spot = QuestItem.Spot,
	SetSpot = function(_, x, y) QuestItem.SetSpot(x, y) end,
	Place = QuestItem.PlaceAgain,
	Apply = QuestItem.PlaceAgain,
	Shipped = function() return { sizes = {} } end,
	PutBack = QuestItem.Reset,
	Preview = function(_, isOn) QuestItem.ShowSample(isOn) end,
})

local Chat = Skin.ChatEdges

local function ChatSettings() return BUI.GetDB().skinning.chatSettings end

local CHAT_OPTIONS = Knob.From(ChatSettings, {
	{
		name = 'Look',
		Knob.Tint('Background', nil, {
			get = function()
				local settings = ChatSettings()
				local red, green, blue = unpack(settings.bgColor)
				return red, green, blue, settings.bgAlpha
			end,
			set = function(red, green, blue, alpha)
				local settings = ChatSettings()
				settings.bgColor, settings.bgAlpha = { red, green, blue }, alpha
			end,
		}),
		Knob.Switch('Border', 'showBorder'),
		Knob.Solid('Border color', 'borderColor'),
	},
	{
		name = 'Text',
		Knob.Slide('Message size', 'fontSize', 8, 22),
		Knob.Slide('Edit box size', 'editFontSize', 8, 22),
		Knob.Slide('Tab size', 'tabFontSize', 8, 18),
		Knob.Switch('Timestamps', 'timestamps'),
	},
})

-- as big as the screen, opening edit mode says how big that is
local function ChatSize(side)
	return {
		label = side, axis = side:lower(), min = CHAT_MIN[side], max = math.huge,
		get = function() return math.round(ChatFrame1['Get' .. side](ChatFrame1)) end,
		set = function(value) Chat.SetSize(side, value) end,
	}
end

local chatWidth, chatHeight = ChatSize('Width'), ChatSize('Height')

local function SetChatLimits()
	local width, height = UIParent:GetSize()
	chatWidth.max, chatHeight.max = math.max(math.floor(width), CHAT_ROOM), math.max(math.floor(height), CHAT_ROOM)
end

EditMode.Add({
	key = 'chat',
	group = 'Screen',
	name = 'Chat',
	page = 'chat',
	IsOn = function() return BUI_ChatPanel ~= nil and BUI_ChatPanel:IsShown() and Skin.IsSkinEnabled('chat') end,
	Frame = function() return BUI_ChatPanel end,
	Spot = function()
		local left, bottom = Chat.PanelRect()
		return left, bottom
	end,
	SetSpot = function(_, x, y) Chat.MovePanel(x, y) end,
	Place = Chat.Restore,
	Resize = nop,
	Apply = Chat.Apply,
	-- turning it on again is what paints all of it
	Restyle = function(self)
		Skin.SetSkinEnabled('chat', true)
		self:Apply()
	end,
	knobs = CHAT_OPTIONS,
	CanReset = Never,
	Preview = function(_, isOn)
		if not isOn then return end
		-- undo needs something to go back to
		if not BUI.GetDB().chatGeometry then Chat.Record() end
		SetChatLimits()
	end,
	sizes = { chatWidth, chatHeight },
})

local testing = {}

local function MeterSize(index, label, side)
	local limits = DamageMeter.LIMITS[side]
	return {
		label = label, axis = side, min = limits[1], max = limits[2],
		get = function() return BUI.Round(DamageMeter.windows[index]:Choice()[side]) end,
		set = function(value) DamageMeter.Grow(index, side, value) end,
	}
end

-- with the look of the chat it has that background and border
local function MeterKnobs(index, hasChatLook)
	local function GetSettings() return DamageMeter.Themes.SettingsOf(index) end
	local look = {
		name = 'Look',
		Knob.Switch('Class colors', 'classBars'),
		Knob.OwnTint('Bar color', 'barColor', 'classBars', GetSettings, { hasOpacity = false }),
		Knob.Slide('Bar opacity', 'barOpacity', 10, 100),
		Knob.Slide('Space between', 'rowGap', 0, 10),
	}
	if not hasChatLook then
		tAppendAll(look, { Knob.Solid('Background', 'fillColor'), Knob.Slide('Opacity', 'opacity', 0, 100), Knob.Tint('Border', 'borderColor') })
	end
	return Knob.From(GetSettings, {
		look,
		{
			name = 'Text',
			Knob.Slide('Text size', 'textSize', 8, 18),
			Knob.Switch('Class color names', 'classNames'),
			Knob.Slide('Title size', 'titleSize', 8, 16),
		},
		{ name = 'Icons', Knob.Switch('Icons', 'icons'), Knob.Slide('Icon size %', 'iconSize', 50, 130) },
	})
end

-- linked ones are one box. the ones that follow the chat have its size too, a mirrored one stops mirroring when you move it
EditMode.AddEach(function() return #DamageMeter.windows end, function(index)
	local ownSizes, noSizes = { MeterSize(index, 'Width', 'width'), MeterSize(index, 'Height', 'height') }, {}
	local ownLook, chatLook = MeterKnobs(index, false), MeterKnobs(index, true)
	return {
		key = 'damageMeter.' .. index,
		group = 'Screen',
		name = index == 1 and 'Damage meter' or 'Damage meter ' .. index,
		page = 'damagemeter',
		row = 'windows',
		IsOn = function(self)
			local window = DamageMeter.windows[index]
			self.sizes = window.fitted and noSizes or ownSizes
			self.knobs = DamageMeter.HasChatLook(index) and chatLook or ownLook
			return BUI.IsModuleEnabled('damageMeter') and window:IsOpen() and DamageMeter.LeadsBlock(window)
		end,
		Frame = function() return DamageMeter.windows[index].frame end,
		Rect = function() return DamageMeter.BlockRect(index) end,
		Spot = function()
			local left, bottom = DamageMeter.BlockRect(index)
			return left, bottom
		end,
		SetSpot = function(_, x, y) DamageMeter.SetSpot(index, x, y) end,
		Place = DamageMeter.Place,
		Apply = DamageMeter.Refresh,
		CanReset = Never,
		Preview = function(_, isOn)
			testing[index] = isOn or nil
			DamageMeter.SetTesting(next(testing) ~= nil)
			DamageMeter.Place()
		end,
	}
end)

local ExperienceBar = Skin.ExperienceBar

-- at an edge of the screen there's nothing to move
EditMode.Add({
	key = 'experienceBar',
	group = 'Screen',
	name = 'Experience bar',
	page = 'settings',
	row = 'skinning',
	IsOn = function()
		return BUI_ExperienceBar ~= nil and BUI_ExperienceBar:IsShown() and ExperienceBar.Settings().position == 'FREE'
	end,
	Frame = function() return BUI_ExperienceBar end,
	Spot = function()
		local settings = ExperienceBar.Settings()
		return settings.posX, settings.posY
	end,
	SetSpot = function(_, x, y)
		local settings = ExperienceBar.Settings()
		if settings.centerH and x ~= settings.posX then settings.centerH = false end
		settings.posX, settings.posY = x, y
		ExperienceBar.Place()
	end,
	Place = ExperienceBar.Place,
	Apply = ExperienceBar.Refresh,
	Preview = ExperienceBar.Refresh,
	knobs = Knob.From(ExperienceBar.Settings, {
		{
			name = 'Look',
			Knob.Solid('Bar color', 'xpColor'),
			Knob.Switch('Rested XP', 'showRestedXP'),
			Knob.Solid('Rested XP color', 'restedColor'),
			Knob.Slide('Opacity', 'bgOpacity', 0, 100),
		},
		{ name = 'Text', Knob.Slide('Text size', 'fontSize', 6, 18) },
	}),
	sizes = {
		{ label = 'Width', key = 'barWidth', axis = 'width', min = 500, max = 1500, from = ExperienceBar.Settings },
		{ label = 'Height', key = 'barHeight', axis = 'height', min = 2, max = 24, from = ExperienceBar.Settings },
	},
})

-- a saved 0 fits the text, so then it's however big it is right now
local function BarSize(index, label, side)
	return {
		label = label, axis = side, min = 1, max = BAR_MAX[side],
		get = function()
			local saved = Datatext.GetBars()[index][side]
			if saved > 0 then return saved end
			local frame = Datatext.BarFrame(index)
			return BUI.Round(frame['Get' .. label](frame))
		end,
		set = function(value) Datatext.GetBars()[index][side] = value end,
	}
end

local function BarKnobs(GetBar)
	return Knob.From(GetBar, {
		{
			name = 'Look',
			Knob.Tint('Background', nil, {
				get = function()
					local bar = GetBar()
					local color = bar.bgColor
					return color.r, color.g, color.b, bar.bgAlpha
				end,
				set = function(red, green, blue, alpha)
					local bar = GetBar()
					bar.bgColor, bar.bgAlpha = { r = red, g = green, b = blue }, alpha
				end,
			}),
			Knob.Switch('Border', 'border'),
			Knob.Tint('Border color', 'borderColor'),
			Knob.Slide('Space between', 'spacing', 0, 160),
			Knob.Switch('Only on mouseover', 'mouseover'),
		},
		{ name = 'Text', Knob.Slide('Text size', 'fontSize', 8, 24), Knob.Solid('Value color', 'colorValue') },
	})
end

local toldAt, toldOpen

-- none of them drag and the ones on mouseover show while edit mode is open. they all ask at once, one go does every bar
local function TellBars()
	local now = GetTime()
	if toldAt == now and toldOpen == EditMode.isOpen then return end
	toldAt, toldOpen = now, EditMode.isOpen
	Datatext.Apply()
end

EditMode.AddEach(function() return #Datatext.GetBars() end, function(index)
	local function Bar() return Datatext.GetBars()[index] end
	return EditMode.Loose({
		key = 'datatext.' .. index,
		group = 'Screen',
		page = 'datatext',
		Name = function() return EditMode.BarName(Bar().name, 'Datatext') end,
		-- under the minimap or mirroring the chat, those move with that
		IsOn = function()
			local bar = Bar()
			if not bar or not bar.enabled or bar.alignMinimap or not Datatext.ModuleEnabled() then return false end
			return Datatext.BarFrame(index) ~= nil and not (Datatext.IsPanel(bar) and bar.mirrorChat)
		end,
		Frame = function() return Datatext.BarFrame(index) end,
		Place = function() Datatext.PlaceBar(index) end,
		Apply = Datatext.Apply,
		Preview = TellBars,
		CanReset = Never,
		knobs = BarKnobs(Bar),
		sizes = { BarSize(index, 'Width', 'width'), BarSize(index, 'Height', 'height') },
	}, Bar, 'x', 'y')
end)

EditMode.Add({
	key = 'markers',
	group = 'Screen',
	name = 'Marker bar',
	page = 'settings',
	row = 'markers',
	matches = { width = true },
	sizes = { { label = 'Icon size', key = 'iconSize', axis = 'both', min = 16, max = 40 } },
	IsOn = function() return BUI_MarkerBar ~= nil and BUI.IsModuleEnabled('markers') end,
	Frame = function() return BUI_MarkerBar end,
	Settings = function() return BUI.GetDB().markers end,
	knobs = { {
		name = 'Look',
		Knob.Slide('Spacing', 'spacing', 0, 12),
		Knob.Slide('Opacity', 'alpha', 10, 100),
		Knob.Switch('Utility tiles', 'showControls'),
		Knob.Switch('Fade until moused over', 'fadeEnabled'),
		Knob.Switch('Tooltips', 'tooltips'),
	} },
	Apply = BUI.Markers.Refresh,
	Preview = function(_, isOn)
		Dragging.SetSample('markers', isOn)
		BUI.Markers.Refresh()
	end,
})

local Toasts = Skin.ToastAnchors

local function AddToast(key, name)
	local function Refresh() Toasts.Refresh(key) end
	EditMode.Add({
		key = 'toast.' .. key,
		group = 'Screen',
		name = name,
		page = 'settings',
		row = 'skinning',
		IsOn = function() return Toasts.IsInstalled(key) end,
		Frame = function() return Toasts.SampleFrame(key) end,
		Spot = function() return Toasts.Spot(key) end,
		SetSpot = function(_, x, y) Toasts.MoveTo(key, x, y) end,
		Place = Refresh,
		Apply = Refresh,
		PutBack = function() Toasts.Reset(key) end,
		Preview = function(_, isOn) Toasts.SetSample(key, isOn) end,
	})
end

AddToast('alerts', 'Alert toasts')
AddToast('lootrolls', 'Loot rolls')
AddToast('bonusroll', 'Bonus roll')

local MoveFrames = BUI.MoveFrames
local BNET_TOAST = 'BNToastFrame'

-- the game's own frame, the window mover keeps its spot
EditMode.Add({
	key = 'toast.bnet',
	group = 'Screen',
	name = 'Battle.net toast',
	page = 'settings',
	row = 'skinning',
	IsOn = MoveFrames.IsActive,
	Frame = function() return BNToastFrame end,
	Spot = function() return MoveFrames.Spot(BNET_TOAST) end,
	SetSpot = function(_, x, y) MoveFrames.MoveTo(BNET_TOAST, x, y) end,
	Place = function() MoveFrames.PutInPlace(BNET_TOAST) end,
	Apply = function() MoveFrames.PutInPlace(BNET_TOAST) end,
	Shipped = function() return { sizes = {} } end,
	PutBack = function() MoveFrames.Forget(BNET_TOAST) end,
	Preview = function(_, isOn) Skin.SetBNToastSample(isOn) end,
})

local tip

local function TipText(font, role, text)
	local line = tip:CreateFontString(nil, 'OVERLAY', font)
	BUI.Painter.Text(line, role)
	line:SetText(text)
	return line
end

-- has the fonts of the real ones, so the size of those comes along by itself
local function BuildTip()
	tip = CreateFrame('Frame', nil, UIParent)
	tip:SetWidth(TIP.width)
	tip:SetFrameStrata('MEDIUM')
	tip.title = TipText('GameTooltipHeaderText', 'skinTitle', 'Tooltip')
	tip.title:SetPoint('TOPLEFT', TIP.pad, -TIP.pad)
	tip.body = TipText('GameTooltipText', 'skinText', 'They open here')
	tip.body:SetPoint('TOPLEFT', tip.title, 'BOTTOMLEFT', 0, -TIP.gap)
end

local function PaintTip()
	local red, green, blue, alpha = Tooltip.FillColor()
	BUI.Pixel.SetTemplate(tip, red, green, blue, alpha, Tooltip.EdgeColor(tip))
	tip:SetHeight(math.max(TIP.height, tip.title:GetStringHeight() + TIP.gap + tip.body:GetStringHeight() + TIP.pad * 2))
end

local function PlaceTip()
	Tooltip.MoveSpot()
	-- the link of a closed one still needs the real spot moved
	if tip then Tooltip.HangTest(tip) end
end

local function SaveTip(corner, x, y)
	local saved = Tooltip.SavedSpot()
	saved.defaultSpot, saved.spotX, saved.spotY = corner, x, y
	PlaceTip()
end

EditMode.Add({
	key = 'tooltip',
	group = 'Screen',
	name = 'Tooltip',
	page = 'tooltips',
	IsOn = function() return Skin.IsSkinEnabled('tooltips') end,
	Frame = function() return tip end,
	Pinned = Tooltip.PinnedSpot,
	-- it's still where the game has it, so count from the corner it gets once you move it
	Spot = function()
		local saved = Tooltip.SavedSpot()
		if saved.defaultSpot ~= 'game' then return saved.spotX, saved.spotY end
		local _, x, y = Tooltip.SpotOf(tip)
		return x, y
	end,
	SetSpot = function(_, x, y)
		local corner = Tooltip.SavedSpot().defaultSpot
		SaveTip(corner == 'game' and Tooltip.SpotOf(tip) or corner, x, y)
	end,
	Place = PlaceTip,
	Apply = PlaceTip,
	Restyle = function(self)
		Tooltip.Repaint()
		if tip then PaintTip() end
		self:Apply()
	end,
	knobs = Knob.From(function() return BUI.GetDB().skinning.tooltipSettings end, {
		{ name = 'Look', Knob.Slide('Opacity', 'opacity', 0, 100), Knob.Switch('Border', 'border') },
		{
			name = 'Text',
			Knob.Slide('Large text', 'titleSize', 8, 24),
			Knob.Slide('Normal text', 'fontSize', 8, 24),
			Knob.Switch('Outlined text', 'fontOutline'),
		},
	}),
	PutBack = function() SaveTip('game', 0, 0) end,
	Preview = function(_, isOn)
		if not tip then BuildTip() end
		tip:SetShown(isOn)
		if not isOn then return end
		PaintTip()
		PlaceTip()
	end,
})
table.insert(EditMode.saves, function() return BUI.db.global.tooltipSpot end)
