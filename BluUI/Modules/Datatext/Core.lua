local _, BUI = ...

local Datatext = { entries = {} }
BUI.Datatext = Datatext

local WHITE = 'ffffff'
Datatext.RED, Datatext.YELLOW, Datatext.DIM = 'ff3333', 'ffb200', '8a8a90'

-- every datatext adds its own switch in here
local BAR_DEFAULTS = {
	kind = 'TEXT',
	enabled = false,
	fontSize = 16,
	font = BUI.C.GLOBAL_OPTION,
	colorValue = { r = 0, g = 0.9019608497619629, b = 0.4313725829124451, a = 1 },
	spacing = 12,
	bgAlpha = 0,
	bgColor = { r = 0.068, g = 0.068, b = 0.08 },
	border = false,
	borderColor = { r = 0.2, g = 0.2, b = 0.24, a = 1 },
	orientation = 'HORIZONTAL',
	align = 'LEFT',
	width = 0,
	height = 0,
	title = '',
	titleAnchor = 'TOP',
	titleX = 0,
	titleY = -6,
	titleSize = 12,
	titleColor = { r = 1, g = 1, b = 1 },
	lock = false,
	mouseover = false,
	hideHoversInCombat = true,
	rosterTooltips = true,
	strata = 'MEDIUM',
	frameLevel = 2,
	mirrorChat = false,
	alignMinimap = false,
	point = 'BOTTOM',
	relPoint = 'BOTTOM',
	x = 0,
	y = 0,
}
local PANEL_DEFAULTS = { width = 260, height = 120, bgAlpha = 0.6 }

function Datatext.GetBars() return BUI.GetDB().datatextBars end
function Datatext.GetMinimapDB() return BUI.GetDB().datatextMinimap end
function Datatext.ModuleEnabled() return BUI.IsModuleEnabled('datatext') end
function Datatext.IsPanel(bar) return bar.kind == 'PANEL' end

local function FillBar(bar)
	for key, default in pairs(BAR_DEFAULTS) do
		if bar[key] == nil then bar[key] = type(default) == 'table' and CopyTable(default) or default end
	end
end

function Datatext.PrepareBars()
	local profile = BUI.GetDB()
	local bars = profile.datatextBars
	if not profile.datatextBarsInit and #bars == 0 then bars[1] = { name = 'Bar 1' } end
	profile.datatextBarsInit = true
	for _, bar in ipairs(bars) do FillBar(bar) end

	-- the default spacing never got turned into pixels, so every new profile does it once
	local minimap = profile.datatextMinimap
	if minimap.spacingPx then return end
	minimap.spacing = minimap.spacing * 3
	minimap.spacingPx = true
end

local function FreeName(kind)
	local prefix = kind == 'PANEL' and 'Panel ' or 'Bar '
	local taken = {}
	for _, bar in ipairs(Datatext.GetBars()) do taken[bar.name] = true end
	local number = 1
	while taken[prefix .. number] do number = number + 1 end
	return prefix .. number
end

function Datatext.AddBar(kind)
	local bars = Datatext.GetBars()
	local bar = { kind = kind, name = FreeName(kind), enabled = true, point = 'CENTER', relPoint = 'CENTER', y = -40 * (#bars - 1) }
	if kind == 'PANEL' then MergeTable(bar, PANEL_DEFAULTS) end
	FillBar(bar)
	bars[#bars + 1] = bar
	Datatext.Apply()
	return #bars
end

function Datatext.DeleteBar(index)
	local bars = Datatext.GetBars()
	BUI.EditMode.ForgetNumber('datatext.', index, #bars)
	table.remove(bars, index)
	Datatext.Apply()
end

-- what the reset links go back to, nobody ships a spot
function Datatext.NewBarDefaults(kind)
	local defaults = CopyTable(BAR_DEFAULTS)
	if kind == 'PANEL' then MergeTable(defaults, PANEL_DEFAULTS) end
	defaults.point, defaults.relPoint, defaults.x, defaults.y = nil, nil, nil, nil
	return defaults
end

local byID = {}

function Datatext.Get(id) return byID[id] end

local changed = {}

local RenderChanged = BUI.Dispatcher.New(function()
	Datatext.RenderChanged(changed)
	wipe(changed)
end)

-- Read says true when there's something new to show
function Datatext.Update(id)
	if not byID[id].Read() then return end
	changed[id] = true
	RenderChanged()
end

-- FPS.lua is the smallest one, copy that for a new datatext
function Datatext.Register(id, entry)
	entry.id = id
	entry.key = 'Datatext.' .. id
	entry.hideLabel = 'hideLabel_' .. id
	entry.active = false
	entry.Update = function() Datatext.Update(id) end
	byID[id] = entry
	Datatext.entries[#Datatext.entries + 1] = entry

	BAR_DEFAULTS[entry.show] = false
	if entry.defaults then MergeTable(BAR_DEFAULTS, entry.defaults) end
end

-- a saved order can miss newer datatexts, those go last
function Datatext.ResolveOrder(bar)
	local order, seen = {}, {}
	local function Add(id)
		if not byID[id] or seen[id] then return end
		seen[id] = true
		order[#order + 1] = id
	end
	for _, id in ipairs(bar.order or {}) do Add(id) end
	for _, entry in ipairs(Datatext.entries) do Add(entry.id) end
	return order
end

function Datatext.Tint(hex, text)
	return '|cff' .. hex .. text .. '|r'
end

function Datatext.ValueColor(bar)
	local color = bar.colorValue
	local hex = BUI.Hex(color.r, color.g, color.b)
	return function(text) return Datatext.Tint(hex, text) end
end

function Datatext.Label(bar, entry)
	if bar[entry.hideLabel] then return '' end
	return Datatext.Tint(WHITE, entry.label) .. ' '
end

-- source is 'Value' for the real thing and 'Sample' for the previews
function Datatext.BuildTexts(bar, source)
	local Colored = Datatext.ValueColor(bar)
	local texts, entries = {}, {}
	for _, id in ipairs(Datatext.ResolveOrder(bar)) do
		local entry = byID[id]
		local text = bar[entry.show] and entry[source](bar, Colored)
		if text then
			texts[#texts + 1] = Datatext.Label(bar, entry) .. text
			entries[#entries + 1] = entry
		end
	end
	return texts, entries
end

function Datatext.OpenCurrencies()
	if BUI.Skinning.IsSkinEnabled('currencyManager') then
		BUI.CurrencyManager.Toggle()
	elseif CharacterFrame:IsShown() then
		-- the secure click just opened it, this only picks the tab
		ToggleCharacter('TokenFrame', true)
	end
end

function Datatext.CurrencyClick()
	if BUI.Skinning.IsSkinEnabled('currencyManager') then return end
	return 'click', CharacterMicroButton
end
