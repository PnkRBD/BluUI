local _, BUI = ...

local DamageMeter = BUI.DamageMeter

local ART = BUI.C.BASE_MEDIA_PATH .. 'DamageMeter\\'
local NO_COLOR = { 0, 0, 0, 0 }

-- the settings a theme fills in, each theme remembers what you did to them
local LOOK = {
	'opacity', 'fillColor', 'borderColor', 'titleColor', 'trackColor', 'barOpacity',
	'titleTextColor', 'timeColor', 'nameColor', 'numberColor', 'smallNumberColor',
}

-- behind: the bar sits behind the text
-- art gets squeezed into the bar instead of cut off by it, tip glows on the end
-- tipRoom keeps a full bar's tip inside the window
-- ownBackground: the chat's doesn't go over it
local THEMES = {
	{ key = 'thin', name = 'Thin lines', look = {} },
	{ key = 'full', name = 'Full bars', behind = true, look = {} },
	{
		key = 'clear',
		name = 'See-through',
		behind = true,
		ownBackground = true,
		look = { opacity = 0, borderColor = NO_COLOR, trackColor = NO_COLOR },
	},
	{
		key = 'ember',
		name = 'Ember',
		behind = true,
		art = ART .. 'ember',
		tip = ART .. 'embertip',
		tipRoom = 4,
		look = { barOpacity = 100, fillColor = { 0.03, 0.025, 0.03 }, trackColor = NO_COLOR, titleColor = NO_COLOR },
	},
}

local byKey = {}
for _, theme in ipairs(THEMES) do byKey[theme.key] = theme end

local Themes = { LIST = THEMES }
DamageMeter.Themes = Themes

local function Settings()
	return BUI.GetDB().damageMeter
end

-- a window with its own look only keeps what you changed on it, the rest it reads from here
local inherit = { __index = function(_, setting) return Settings()[setting] end }

function Themes.SettingsOf(index)
	local settings = Settings()
	local choice = settings.windows[index]
	if not choice or not choice.own then return settings end
	return setmetatable(choice.own, inherit)
end

function Themes.Of(settings)
	return byKey[settings.theme]
end

-- what the theme ships with, for the reset links
function Themes.Shipped(settings, setting)
	local own = Themes.Of(settings).look[setting]
	if own ~= nil then return own end
	return BUI.Defaults.profile.damageMeter[setting]
end

-- looks is only there to remember the other themes
function Themes.HasOwn(index)
	local own = Settings().windows[index].own
	if not own then return false end
	for setting in pairs(own) do
		if setting ~= 'looks' then return true end
	end
	return false
end

-- change it for all of them and nobody keeps an old one
function Themes.Forget(settings)
	for _, choice in ipairs(Settings().windows) do
		if choice.own then
			for _, setting in ipairs(settings) do choice.own[setting] = nil end
		end
	end
end

local function CopyLook(Read)
	local look = {}
	for _, setting in ipairs(LOOK) do
		local value = Read(setting)
		look[setting] = type(value) == 'table' and CopyTable(value) or value
	end
	return look
end

function Themes.Pick(settings, key)
	if key == settings.theme then return end
	settings.looks[settings.theme] = CopyLook(function(setting) return settings[setting] end)
	settings.theme = key
	Mixin(settings, settings.looks[key] or CopyLook(function(setting) return Themes.Shipped(settings, setting) end))
	settings.looks[key] = nil
end

function Themes.PickForAll(key)
	Themes.Pick(Settings(), key)
	Themes.Forget({ 'theme' })
	Themes.Forget(LOOK)
end

-- everybody gets what this window looks like
function Themes.UseEverywhere(index)
	local settings = Settings()
	local own = settings.windows[index].own
	Themes.Pick(settings, Themes.SettingsOf(index).theme)
	own.looks = nil
	Mixin(settings, own)
	for _, choice in ipairs(settings.windows) do choice.own = nil end
end

-- some themes got dropped, whoever had one is back on thin lines
function Themes.LeaveGone()
	local settings = Settings()
	if not byKey[settings.theme] then Themes.Pick(settings, 'thin') end
	for key in pairs(settings.looks) do
		if not byKey[key] then settings.looks[key] = nil end
	end
end
