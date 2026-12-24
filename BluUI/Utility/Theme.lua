local _, BUI = ...

local SharedMedia = LibStub('LibSharedMedia-3.0')
local BUILib = BUI.BUILibClient

local NOTHING_SAVED = {}

-- some of these get asked before the saved settings are in
local function General()
	local settings = BUI.GetDB()
	return settings and settings.general or NOTHING_SAVED
end

local function Fetch(kind, name)
	return SharedMedia:Fetch(kind, name, true)
end

function BUI.GetAccentColor()
	local general = General()
	if general.useClassColorTheme then
		local _, class = UnitClass('player')
		local color = RAID_CLASS_COLORS[class]
		return color.r, color.g, color.b, 1
	end
	local color = general.themeColor
	return color[1], color[2], color[3], color[4] or 1
end

function BUI.GetGlobalTexture()
	return Fetch('statusbar', General().texture or BUI.C.DEFAULT_TEXTURE) or BUI.C.FALLBACK_TEXTURE
end

function BUI.GetGlobalFont()
	return Fetch('font', General().font or BUI.C.DEFAULT_FONT) or BUI.C.FONT_PATH
end

function BUI.GetAddonFont()
	return BUI.C.FONT_PATH
end

function BUI.FetchFont(name)
	return Fetch('font', name)
end

function BUI.GetFontByName(name)
	if not name or name == BUI.C.GLOBAL_OPTION then return BUI.GetGlobalFont() end
	return Fetch('font', name) or BUI.GetGlobalFont()
end

function BUI.GetModuleFont(settings)
	return BUI.GetFontByName(settings.font)
end

function BUI.GetCDMFont() return BUI.GetFontByName(General().cdmFont) end
function BUI.GetTrackingFont() return BUI.GetFontByName(General().trackingFont) end
function BUI.GetPowerFont() return BUI.GetFontByName(General().powerFont) end
function BUI.GetSecondaryPowerFont() return BUI.GetFontByName(General().secondaryPowerFont) end

-- shadows, thick and mono outlines look wrong with it
function BUI.ApplySlug(flags, skip)
	flags = (flags or ''):gsub('[|, ]*SLUG', '')
	if skip or not General().fontSlug then return flags end
	if flags:find('THICK') or flags:find('MONOCHROME') then return flags end
	return flags == '' and 'SLUG' or flags .. '|SLUG'
end

function BUI.SmoothSlug(region, flags)
	local isSlug = flags:find('SLUG') ~= nil
	local modes = Enum.FontStringScaleAnimationMode
	if region.SetSmoothScaling then region:SetSmoothScaling(isSlug) end
	if region.SetScaleAnimationMode then region:SetScaleAnimationMode(isSlug and modes.Vertex or modes.FontSize) end
end

function BUI.GetFontOutline()
	return BUI.ApplySlug('OUTLINE')
end

function BUI.WindowFont()
	local fonts = BUI.GetDB().windowTheme.fonts
	return fonts and fonts.base and BUI.FetchFont(fonts.base) or BUI.FetchFont(BUI.C.WINDOW_FONT)
end

function BUI.ThemeColor(role)
	return BUILib.Layout.ThemeColor(BUI.GetDB().windowTheme, role)
end
BUILib.themeColor = BUI.ThemeColor
BUILib.getBodyFont = BUI.GetGlobalFont

function BUI.ThemeFontPath(fontRole)
	return BUILib.Layout.ThemeFontPath(BUI.GetDB().windowTheme, fontRole, BUI.FetchFont, BUI.WindowFont())
end

function BUI.ApplyWindowFont()
	BUILib.SetFont(BUI.WindowFont())
	BUI.PageEngine.window:Repaint()
	BUI.PageEngine.MarkPagesStale()
end

-- the window font can get registered after we load
SharedMedia.RegisterCallback(BUI, 'LibSharedMedia_Registered', function(_, kind, name)
	if kind ~= 'font' or not BUI.db then return end
	local fonts = BUI.GetDB().windowTheme.fonts
	if fonts and fonts.base == name then BUILib.SetFont(BUI.WindowFont()) end
end)

-- an empty table counts as not set
local function IsEmpty(value)
	return value == nil or type(value) == 'table' and next(value) == nil
end

function BUI.SameThemeLook(first, second)
	if IsEmpty(first) or IsEmpty(second) then return IsEmpty(first) and IsEmpty(second) end
	if type(first) ~= 'table' or type(second) ~= 'table' then return first == second end
	for key, value in pairs(first) do
		if key ~= 'name' and not BUI.SameThemeLook(value, second[key]) then return false end
	end
	for key, value in pairs(second) do
		if key ~= 'name' and first[key] == nil and not IsEmpty(value) then return false end
	end
	return true
end

local function AddMedia(items, kind)
	for _, name in ipairs(SharedMedia:List(kind)) do
		if kind ~= 'sound' or name ~= 'None' then
			table.insert(items, { value = name, text = name, fontPath = kind == 'font' and Fetch(kind, name) or nil })
		end
	end
	return items
end

function BUI.BuildFontDropdownItems(globalOption)
	return AddMedia({ globalOption and { value = globalOption, text = 'Use Global Font' } }, 'font')
end

function BUI.BuildTextureDropdownItems(globalOption)
	return AddMedia({ globalOption and { value = globalOption, text = 'Use Global Texture' } }, 'statusbar')
end

function BUI.BuildSoundDropdownItems()
	return AddMedia({ { value = 'None', text = 'None' } }, 'sound')
end

function BUI.PlaySoundByName(name)
	if not name or name == '' or name == 'None' then return end
	local path = Fetch('sound', name)
	if path then PlaySoundFile(path, BUI.GetDB().general.soundChannel) end
end

function BUI.SpellListItems(list)
	local items = {}
	for spellID, isListed in pairs(list) do
		if isListed then
			local spell = C_Spell.GetSpellInfo(spellID)
			table.insert(items, {
				id = spellID,
				name = spell and spell.name or 'Spell ' .. spellID,
				icon = spell and spell.iconID,
				removable = true,
			})
		end
	end
	table.sort(items, function(first, second) return first.name < second.name end)
	return items
end
