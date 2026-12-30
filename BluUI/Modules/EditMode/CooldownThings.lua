local _, BUI = ...

local Anchor = BUI.Anchor
local CDM = BUI.CDM
local CustomBars = BUI.CustomBars
local EditMode = BUI.EditMode
local Knob = EditMode.Knob

local SPOT_KEYS = { posX = 'positionX', posY = 'positionY' }
local BAR_ICON = { min = 12, max = 64 }
local BUFF_BAR_TEXT = { min = 6, max = 24 }
local BAR_PREFIX = 'customBar.'

-- the box of a viewer is only one row high, the other rows stick out
local function ViewerRect(key)
	local anchor = CDM.Anchors[key]
	local left, bottom, width, height = EditMode.RectOf(anchor)
	if not left then return nil end
	local above, below = -anchor._topEdgeOffset, -anchor._bottomEdgeOffset
	return left, bottom - below, width, height + above + below
end

-- only its box touches the other one, so the rows that stick out would lie on top of that
local function HangViewer(thing, parent, side)
	EditMode.Anchored.HangOn(thing, parent, side)
	if not thing:IsNative() then return end

	local anchor = thing:Frame()
	local above, below = -anchor._topEdgeOffset, -anchor._bottomEdgeOffset
	local _, ownPoint = Anchor.ResolveAnchorPoint(side)
	local lift = ownPoint:find('BOTTOM') and below or ownPoint:find('TOP') and -above or (below - above) / 2
	thing:SetNumbers(0, BUI.Round(lift))
end

-- essential and utility can share their looks, then it goes to both
local function WriteViewer(key, name, value)
	if key == 'buffs' or not CDM.SyncSettingLayout(name, value) then CDM.GetSettings(key)[name] = value end
end

-- read like any other size, a new one goes to both when they share
local function ViewerSize(key, size)
	size.set = function(value) WriteViewer(key, size.key, value) end
	return size
end

local function ViewerKnobs(key)
	local function GetSettings() return CDM.GetSettings(key) end
	local function Write(name, value) WriteViewer(key, name, value) end
	return Knob.From(GetSettings, {
		{
			name = 'Look',
			Knob.Slide('Spacing', 'spacing', -20, 20),
			Knob.Slide('Per row', 'iconsPerRow', 0, 20),
			Knob.Slide('Zoom %', nil, 0, 20, {
				get = function() return math.round(GetSettings().zoom * 100) end,
				set = function(percent) Write('zoom', percent / 100) end,
			}),
			Knob.Slide('Border size', 'borderSize', 0, 5),
			Knob.Tint('Border', 'borderColor'),
		},
		{
			name = 'Text',
			Knob.Slide('Cooldown size', 'cooldownTextSize', 1, 30),
			Knob.Tint('Cooldown color', 'cooldownTextColor'),
			Knob.Slide('Stack size', 'textSize', 1, 30),
			Knob.Tint('Stack color', 'textColor'),
		},
	}, Write)
end

local function AddViewer(key, name)
	local settings = Anchor.RenamedSettings(function() return CDM.GetSettings(key) end, SPOT_KEYS)
	return EditMode.Add({
		key = 'cooldowns.' .. key,
		group = 'Cooldowns',
		name = name,
		page = 'cdm',
		row = key,
		sizes = {
			ViewerSize(key, { label = 'Icon width', key = 'iconWidth', axis = 'width', min = 20, max = 100 }),
			ViewerSize(key, { label = 'Icon height', key = 'iconHeight', axis = 'height', min = 10, max = 100 }),
		},
		knobs = ViewerKnobs(key),
		IsOn = function() return CDM.Anchors[key] ~= nil and CDM.IsViewerEnabled(key) end,
		Frame = function() return CDM.Anchors[key] end,
		Rect = function() return ViewerRect(key) end,
		Settings = function() return settings end,
		HangOn = HangViewer,
		Place = function() CDM.ApplyAnchorPosition(key) end,
		Apply = function()
			CDM.ApplyPosition(key)
			CDM.RefreshSizeSettings()
		end,
		-- puts them all in place too
		Restyle = CDM.RefreshSkinSettings,
	})
end

AddViewer('essential', 'Essential')
AddViewer('utility', 'Utility')
local buffIcons = AddViewer('buffs', 'Buff icons')

-- you hardly ever have buffs while you're setting this up
function buffIcons:Rect()
	local preview = CDM.state.buffsPreview
	if preview and preview:IsShown() then return EditMode.RectAround(preview.icons) end
	return ViewerRect('buffs')
end

function buffIcons:Place()
	CDM.ApplyAnchorPosition('buffs')
	CDM.PlaceBuffsPreview()
end

function buffIcons:Preview(isOn)
	if isOn then CDM.ShowBuffsPreview() else CDM.HideBuffsPreview() end
end

local function BuffBarSettings()
	return BUI.GetDB().cdm.buffBars
end

local buffBarSettings = Anchor.RenamedSettings(BuffBarSettings, SPOT_KEYS)

-- a bar is never lower than its icon, so that grows along. by the shape they had before you started,
-- from the last rounded one it adds up while you pull
local barShape = {}

local function SetBuffBarHeight(value)
	local settings = BuffBarSettings()
	if settings.barHeight ~= barShape.height or settings.iconSize ~= barShape.icon then barShape.ratio = settings.iconSize / settings.barHeight end
	barShape.height, barShape.icon = value, math.clamp(BUI.Round(value * barShape.ratio), BAR_ICON.min, BAR_ICON.max)
	settings.barHeight, settings.iconSize = value, barShape.icon
end

local BUFF_BAR_OPTIONS = {
	{
		name = 'Look',
		Knob.Switch('Class color', 'useClassColor'),
		Knob.OwnTint('Bar color', 'barColor', 'useClassColor', BuffBarSettings),
		Knob.Tint('Background', 'bgColor'),
		Knob.Tint('Border', 'borderColor'),
		Knob.Slide('Border size', 'borderSize', 0, 5),
		Knob.Slide('Spacing', 'spacing', 0, 30),
	},
	{
		name = 'Text',
		Knob.Switch('Name', 'showName'),
		Knob.Slide('Name size', 'nameSize', BUFF_BAR_TEXT.min, BUFF_BAR_TEXT.max),
		Knob.Switch('Duration', 'showDuration'),
		Knob.Slide('Duration size', 'durationSize', BUFF_BAR_TEXT.min, BUFF_BAR_TEXT.max),
		Knob.Switch('Stacks', 'showStacks'),
		Knob.Slide('Stack size', 'stackSize', BUFF_BAR_TEXT.min, BUFF_BAR_TEXT.max),
	},
	{ name = 'Icons', Knob.Switch('Icon', 'showIcon'), Knob.Slide('Icon size', 'iconSize', BAR_ICON.min, BAR_ICON.max) },
}

EditMode.Add({
	key = 'cooldowns.buffBars',
	group = 'Cooldowns',
	name = 'Buff bars',
	page = 'cdm',
	row = 'buffBars',
	matches = { width = true },
	sizes = {
		{ label = 'Width', key = 'barWidth', axis = 'width', min = 80, max = 400 },
		{
			label = 'Height', axis = 'height', min = 10, max = 50,
			get = function() return BuffBarSettings().barHeight end,
			set = SetBuffBarHeight,
		},
	},
	knobs = BUFF_BAR_OPTIONS,
	IsOn = function() return BuffBarSettings().skinEnabled and BUI.IsModuleEnabled('cdm') end,
	Frame = function() return BuffBarCooldownViewer end,
	Rect = function()
		if CDM.IsBuffBarPreviewShown() then return EditMode.RectAround(BUI_BuffBarRack.items) end
		return EditMode.RectOf(BuffBarCooldownViewer)
	end,
	Settings = function() return buffBarSettings end,
	-- on a frame it goes by its corner, never by its middle
	IsCentered = function(thing) return not thing:IsNative() and BuffBarSettings().centerHorizontally end,
	HangOn = EditMode.Thing.HangOn,
	Place = CDM.RepositionBuffBarRack,
	Apply = function()
		CDM.RepositionBuffBarRack()
		CDM.RefreshBuffBarSkin()
	end,
	Preview = function(_, isOn)
		if isOn then CDM.ShowBuffBarPreview() else CDM.HideBuffBarPreview() end
	end,
})

local function CustomBarKnobs(GetSettings)
	return {
		{
			name = 'Look',
			Knob.Slide('Spacing', 'spacing', -20, 20),
			Knob.Slide('Per row', 'maxPerRow', 0, 20),
			Knob.Percent('Zoom %', 'zoom', 0, 20, GetSettings),
			Knob.Slide('Border size', 'borderSize', 0, 5),
			Knob.Tint('Border', 'borderColor'),
			Knob.Slide('Opacity %', 'barOpacity', 0, 100),
			Knob.Switch('Tooltips', 'showTooltips'),
		},
		{
			name = 'Text',
			Knob.OnUnlessOff('Cooldown text', 'showCooldownText', GetSettings),
			Knob.Slide('Cooldown size', 'cooldownTextSize', 8, 24),
			Knob.OnUnlessOff('Stack text', 'showStackText', GetSettings),
			Knob.Slide('Stack size', 'stackTextSize', 8, 20),
		},
	}
end

local function CustomBar(index)
	local frameName = 'BUI_TrackingBar' .. index
	local function GetSettings() return BUI.GetDB().customBars[index] end
	return {
		key = BAR_PREFIX .. index,
		group = 'Cooldowns',
		page = 'cdm',
		row = 'customBar' .. index,
		sizes = { { label = 'Icon size', key = 'iconSize', axis = 'both', min = 20, max = 80 } },
		knobs = CustomBarKnobs(GetSettings),
		Name = function() return EditMode.BarName(GetSettings().name, 'Cooldown') end,
		IsOn = function()
			local settings = GetSettings()
			return settings ~= nil and settings.enabled and _G[frameName] ~= nil
		end,
		Frame = function() return _G[frameName] end,
		Settings = GetSettings,
		Place = function() CustomBars.PlaceBar(index) end,
		Apply = function() CustomBars.RefreshBar(index) end,
		Preview = function() CustomBars.RefreshBar(index) end,
	}
end

EditMode.AddEach(function() return #BUI.GetDB().customBars end, CustomBar)
