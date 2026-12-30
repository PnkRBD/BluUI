local _, BUI = ...

local Auras = BUI.Auras
local Crosshair = BUI.Crosshair
local Dragging = BUI.Dragging
local EditMode = BUI.EditMode
local Knob = EditMode.Knob
local Display = BUI.BuffTracking.Display

local ALIGNMENTS = {
	{ value = 'LEFT', text = 'Left' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'RIGHT', text = 'Right' },
}
local STAT_DISPLAYS = {
	{ value = 'both', text = 'Rating and percent' },
	{ value = 'percent', text = 'Percent' },
	{ value = 'rating', text = 'Rating' },
}
local CROSSHAIR_STYLES = {
	{ value = 'cross', text = 'Cross' },
	{ value = 'dot', text = 'Dot' },
}

local function TextSize(key, min, max)
	return { label = 'Text size', key = key, axis = 'text', min = min, max = max }
end

local LUST_ICON_SIZES = { { label = 'Icon size', key = 'tileSize', axis = 'both', min = 24, max = 96 } }
local LUST_TEXT_SIZES = {
	TextSize('fontSize', 8, 48),
	{ label = 'Size beside text', key = 'iconSize', axis = 'text', min = 12, max = 64 },
}
local TRACKER_SIZES = { TextSize('textSize', 10, 48) }

local function Saved(key)
	return function() return BUI.GetDB()[key] end
end

-- a lot of them are just a line of text
local function TextKnobs(...)
	return { { name = 'Text', ... } }
end

local TRACKER_OPTIONS = TextKnobs(Knob.Tint('Text color', 'textColor'))

-- the frame around it is bigger than the text. with no sample up it's empty, and links would go by a width of 0
local function RegionRect(sample, region)
	if Dragging.HasSample(sample) then return EditMode.RectOf(region) end
end

local function TextRect(thing)
	return RegionRect(thing.sample, thing:Frame().text)
end

-- most of them work the same. moduleName is only there when it has a switch of its own
local function AddAlert(thing)
	local frameName, moduleName = thing.frameName, thing.moduleName
	local enabled = thing.enabled or 'enabled'
	thing.sample = thing.key
	thing.key = 'alert.' .. thing.key
	thing.group = 'Alerts'
	thing.page = thing.page or 'auras'
	thing.Frame = function() return _G[frameName] end
	thing.IsOn = thing.IsOn or function(self)
		return _G[frameName] ~= nil and self:Settings()[enabled] == true and (not moduleName or BUI.IsModuleEnabled(moduleName))
	end
	thing.Preview = thing.Preview or function(self, isOn)
		Dragging.SetSample(self.sample, isOn)
		self:Apply()
	end
	EditMode.Add(thing)
end

-- these save their spot under other names, or have no anchor to save. they only hang on things through a link
local function AddLoose(thing)
	local GetSettings, xKey, yKey = thing.GetSettings, thing.xKey, thing.yKey
	thing.Spot = function()
		local settings = GetSettings()
		return settings.centerHorizontally and 0 or settings[xKey], settings[yKey]
	end
	thing.SetSpot = function(self, x, y)
		local settings = GetSettings()
		if settings.centerHorizontally and x ~= 0 then settings.centerHorizontally = false end
		settings[xKey], settings[yKey] = x, y
		self:Place()
	end
	AddAlert(thing)
end

AddAlert({
	key = 'combatTimer', name = 'Combat timer', frameName = 'BUI_CombatTimer', moduleName = 'auras',
	Settings = Saved('combatTimer'), Rect = TextRect, Apply = BUI.CombatTimer.Refresh,
	sizes = { TextSize('fontSize', 10, 40) },
	knobs = TextKnobs(Knob.Channels('Text color', 'color', Saved('combatTimer')), Knob.Switch('Milliseconds', 'showMilliseconds')),
})

AddAlert({
	key = 'combatRes', name = 'Combat rez', frameName = 'BUI_CombatRes', moduleName = 'auras',
	Settings = Saved('combatRes'), Apply = BUI.CombatRes.Refresh,
	sizes = { { label = 'Icon size', key = 'size', axis = 'both', min = 24, max = 96 } },
	knobs = {
		{
			name = 'Look',
			Knob.Switch('Icon', 'showIcon'),
			Knob.Solid('Border', 'borderColor'),
			Knob.Switch('Recharge swipe', 'showSwipe'),
		},
		{
			name = 'Text',
			Knob.Switch('Timer', 'showTimer'),
			Knob.Slide('Timer size', 'timerSize', 8, 40),
			Knob.Switch('Charges', 'showCharges'),
			Knob.Slide('Charges size', 'chargesSize', 8, 40),
			Knob.Solid('Text color', 'textColor'),
			Knob.Solid('No charges color', 'emptyColor'),
		},
	},
})

AddAlert({
	key = 'combatMessage', name = 'Combat messages', frameName = 'BUI_CombatMessage', moduleName = 'auras',
	Settings = Saved('combatMessage'), Rect = TextRect, Apply = BUI.CombatMessage.Refresh,
	sizes = { TextSize('fontSize', 10, 40) },
	knobs = TextKnobs(Knob.Tint('Enter combat', 'enterColor'), Knob.Tint('Leave combat', 'leaveColor')),
})

AddAlert({
	key = 'secondaryStats', name = 'Secondary stats', page = 'secondaryStats', frameName = 'BUI_SecondaryStats', moduleName = 'auras',
	Settings = Saved('secondaryStats'), Apply = Auras.SecondaryStats.Refresh,
	sizes = { TextSize('fontSize', 8, 40) },
	knobs = TextKnobs(
		Knob.Choice('Show', 'display', STAT_DISPLAYS),
		Knob.Choice('Align', 'align', ALIGNMENTS),
		Knob.Switch('Combat only', 'combatOnly')
	),
})

AddAlert({
	key = 'talentReminder', name = 'Talent reminder', frameName = 'BUI_TalentReminder', moduleName = 'auras',
	Settings = Saved('talentReminder'), Rect = TextRect, Apply = Auras.TalentReminder.Refresh,
	sizes = { TextSize('fontSize', 10, 60) },
	knobs = TextKnobs(Knob.Tint('Text color', 'textColor')),
})

AddAlert({
	key = 'privateWarning', name = 'Private raid warning', frameName = 'BUI_PrivateWarning', moduleName = 'auras',
	Settings = Saved('privateWarning'), Apply = Auras.PrivateWarning.Refresh,
	Rect = function(self) return RegionRect(self.sample, self:Frame().sample) end,
	sizes = { { label = 'Scale %', key = 'scale', axis = 'both', min = 50, max = 200 } },
})

AddAlert({
	key = 'durabilityWarning', name = 'Durability warning', frameName = 'BUI_DurabilityWarning', moduleName = 'auras',
	Settings = Saved('durabilityWarning'), Rect = TextRect, Apply = Auras.DurabilityWarning.Refresh,
	sizes = { TextSize('fontSize', 10, 60) },
	knobs = TextKnobs(Knob.Tint('Text color', 'textColor'), Knob.Switch('Show percent', 'showPercent')),
})

-- these two and the pet warnings are in one table, so their spots are lowHpPosX and markPosX in there
AddAlert({
	key = 'lowHp', name = 'Low HP warning', enabled = 'lowHpWarning', frameName = 'BUI_LowHpWarning', moduleName = 'auras',
	Settings = Auras.LowHealth.Spot, Rect = TextRect, Apply = Auras.LowHealth.Refresh,
	sizes = { TextSize('lowHpFontSize', 10, 60) },
	knobs = TextKnobs(Knob.Tint('Text color', 'lowHpColor')),
})

AddAlert({
	key = 'markWarning', name = "Hunter's Mark warning", enabled = 'markWarning', frameName = 'BUI_MarkWarning', moduleName = 'auras',
	Settings = Auras.HuntersMark.Spot, Apply = Auras.HuntersMark.Refresh,
	Rect = function(self)
		local frame = self:Frame()
		return RegionRect(self.sample, frame.icon:IsShown() and frame.icon or frame.text)
	end,
	sizes = {
		TextSize('markFontSize', 10, 48),
		{ label = 'Icon size', key = 'markIconSize', axis = 'text', min = 12, max = 56 },
	},
	knobs = {
		{ name = 'Text', Knob.Tint('Text color', 'markColor') },
		{ name = 'Icons', Knob.Switch('Icon', 'markShowIcon'), Knob.Switch('Icon only', 'markIconOnly') },
	},
})

local AuraSettings = Saved('auras')

AddAlert({
	key = 'petWarnings', name = 'Pet warnings', frameName = 'BUI_PetWarning',
	Settings = AuraSettings, Rect = TextRect, Apply = Auras.PetWarnings.Refresh,
	IsOn = function()
		return BUI_PetWarning ~= nil and BUI.IsModuleEnabled('auras') and AuraSettings().petWarningsEnabled and Auras.PetWarnings.HasPetSpec()
	end,
	sizes = { TextSize('fontSize', 14, 48) },
	knobs = TextKnobs(Knob.Tint('Warning color', 'warningColor')),
})

AddAlert({
	key = 'keystoneReminder', name = 'Keystone reminder', frameName = 'BUI_KeystoneReminder', moduleName = 'auras',
	Settings = Saved('keystoneReminder'),
	Place = Auras.KeystoneReminder.ApplyPlace,
	Apply = Auras.KeystoneReminder.ApplyPlace,
	Preview = function(self, isOn)
		Dragging.SetSample(self.sample, isOn)
		Auras.KeystoneReminder.SyncPreview()
	end,
})

AddAlert({
	key = 'Bloodlust', name = 'Bloodlust', page = 'bloodlust', frameName = 'BUI_BloodlustFrame',
	Settings = Saved('bloodlust'), Apply = BUI.Bloodlust.Refresh,
	IsOn = function(self)
		local settings = self:Settings()
		self.sizes = settings.style == 'icon' and LUST_ICON_SIZES or LUST_TEXT_SIZES
		return BUI_BloodlustFrame ~= nil and settings.enabled
	end,
	Rect = function(self)
		local frame = self:Frame()
		return RegionRect(self.sample, frame.text:IsShown() and frame.text or frame)
	end,
	knobs = {
		{
			name = 'Look',
			Knob.Choice('Shown as', 'style', BUI.C.TEXT_OR_ICON_OPTIONS),
			Knob.Switch('Icon beside text', 'showIcon'),
			Knob.Switch('Active timer', 'showWhenActive'),
			Knob.Switch('Cooldown timer', 'showWhenCD'),
			Knob.Switch('Keep on screen when ready', 'showWhenReady'),
		},
		{
			name = 'Text',
			Knob.Tint('Used', 'usedColor'),
			Knob.Tint('Active', 'activeColor'),
			Knob.Tint('On cooldown', 'cdColor'),
			Knob.Tint('Available', 'readyColor'),
		},
	},
})

AddAlert({
	key = 'CooldownFlash', name = 'Cooldown flash', page = 'cooldownFlash', frameName = 'BUI_CooldownFlash',
	Settings = Saved('cooldownFlash'), Apply = BUI.CooldownFlash.Refresh,
})

AddAlert({
	key = 'gcdHistory', name = 'GCD history', frameName = 'BUI_GCDHistory', moduleName = 'streamerTools',
	Settings = Saved('gcdHistory'), Apply = BUI.GCDHistory.UpdateAppearance,
	-- the strip itself is only the one in the middle, the rest goes off to one side
	Rect = function(self)
		local left, bottom, width, height = EditMode.RectOf(self:Frame())
		if not left then return nil end
		local toLeft, toRight, tall = BUI.GCDHistory.Reach()
		return left + width / 2 - toLeft, bottom + (height - tall) / 2, toLeft + toRight, tall
	end,
	Preview = function(self, isOn)
		Dragging.SetSample(self.sample, isOn)
		BUI.GCDHistory.SyncPreview()
	end,
	sizes = { { label = 'Icon size', key = 'iconSize', axis = 'both', min = 20, max = 80 } },
	knobs = { {
		name = 'Look',
		Knob.Slide('Max icons', 'maxIcons', 1, 20),
		Knob.Slide('Spacing', 'spacing', -10, 20),
		Knob.Percent('Zoom %', 'zoom', 0, 20, Saved('gcdHistory')),
		Knob.Slide('Border size', 'borderSize', 0, 4),
		Knob.Tint('Border', 'borderColor'),
		Knob.Switch('Fade old icons', 'fadeOldIcons'),
		Knob.Switch('Active cast', 'showActiveCast'),
	} },
})

AddLoose({
	key = 'cdAnnouncer', name = 'Cooldown announcer', page = 'cdAnnouncer', frameName = 'BUI_CDAnnouncerFrame',
	GetSettings = Saved('cdAnnouncer'), xKey = 'posX', yKey = 'posY',
	IsOn = function(self) return BUI_CDAnnouncerFrame ~= nil and self.GetSettings().enabled end,
	Place = BUI.CDAnnouncer.Rows.Place,
	Apply = BUI.CDAnnouncer.Refresh,
	knobs = Knob.From(Saved('cdAnnouncer'), TextKnobs(Knob.Tint('Countdown color', 'cdColor'), Knob.Tint('Ready color', 'readyColor'))),
})

-- its opacity isn't saved with the color
local function CrosshairTint(GetSettings)
	local color = Knob.Channels('Color', 'color', GetSettings)
	return Knob.Tint('Color', nil, {
		get = function()
			local red, green, blue = color.get()
			return red, green, blue, GetSettings().alpha
		end,
		set = function(red, green, blue, alpha)
			color.set(red, green, blue)
			GetSettings().alpha = alpha
		end,
	})
end

AddLoose({
	key = 'crosshair', name = 'Crosshair', frameName = 'BUI_Crosshair',
	GetSettings = Saved('crosshair'), xKey = 'offsetX', yKey = 'offsetY',
	IsOn = function(self) return BUI_Crosshair ~= nil and BUI.IsModuleEnabled('auras') and self.GetSettings().enabled end,
	Place = Crosshair.Refresh,
	Apply = Crosshair.Refresh,
	Preview = function(_, isOn) Crosshair.SetPreview(isOn) end,
	sizes = { {
		label = 'Size', axis = 'both', min = 5, max = 100,
		get = function() return BUI.GetDB().crosshair.size end,
		set = function(value) BUI.GetDB().crosshair.size = value end,
	} },
	knobs = Knob.From(Saved('crosshair'), { {
		name = 'Look',
		Knob.Choice('Style', 'style', CROSSHAIR_STYLES),
		CrosshairTint(Saved('crosshair')),
		Knob.Slide('Thickness', 'thickness', 1, 10),
		Knob.Slide('Center gap', 'gap', 0, 30),
		Knob.Switch('Range indicator', 'rangeIndicator'),
		Knob.Switch('Hide out of combat', 'hideOutOfCombat'),
		Knob.Switch('Hide in town', 'hideInTown'),
	} }),
})

AddLoose({
	key = 'combatLogging', name = 'Combat logging', page = 'settings', row = 'combat', frameName = 'BUI_CombatLogIndicator',
	GetSettings = Saved('combatLogging'), xKey = 'posX', yKey = 'posY',
	IsOn = function(self) return self.GetSettings().showIndicator end,
	Place = BUI.CombatLogging.Place,
	Apply = BUI.CombatLogging.Refresh,
})

-- the ones that can be a bar have a list for both
local function PickShape(thing, settings)
	local isBars = settings.displayMode == 'BARS'
	thing.sizes = isBars and thing.barSizes or TRACKER_SIZES
	thing.knobs = isBars and thing.barKnobs or thing.numberKnobs
end

-- everything the buff tracking display draws. IsActive is false for the other classes and specs
function EditMode.AddTracker(settingsKey, thing)
	local function Tracker() return Display.GetTracker(settingsKey) end
	local moduleName = thing.moduleName or 'buffTracking'

	thing.key = 'alert.' .. settingsKey
	thing.group = 'Alerts'
	thing.page = 'auras'
	thing.sizes = thing.sizes or TRACKER_SIZES
	thing.knobs = thing.knobs or TRACKER_OPTIONS
	thing.Settings = Saved(settingsKey)
	thing.IsOn = function(self)
		local tracker, settings = Tracker(), self:Settings()
		if not tracker or not settings.enabled or not BUI.IsModuleEnabled(moduleName) then return false end
		if self.barSizes then PickShape(self, settings) end
		return tracker.IsActive()
	end
	thing.Frame = function() return Tracker().frame end
	thing.Rect = function()
		local tracker = Tracker()
		local text = tracker.text
		if text and text:IsShown() then return RegionRect(settingsKey, text) end
		return EditMode.RectOf(tracker.frame)
	end
	thing.Apply = function() Tracker().Refresh() end
	thing.Preview = function(self, isOn)
		Dragging.SetSample(settingsKey, isOn)
		self:Apply()
	end
	EditMode.Add(thing)
end

EditMode.AddTracker('gatewayAlert', { name = 'Gateway alert', moduleName = 'auras' })
EditMode.AddTracker('keyReroll', { name = 'Key re-roll', moduleName = 'auras' })
