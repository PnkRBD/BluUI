local _, BUI = ...

local Datatext = BUI.Datatext
local Tip = Datatext.Tip

-- a lone pipe starts a color code, so it goes in twice
local SEPARATORS = { comma = ', ', dash = ' - ', line = ' || ', slash = ' / ' }
local PVP_ZONES = {
	sanctuary = { 'Sanctuary', { 0.41, 0.8, 0.94 } },
	friendly = { 'Friendly', { 0.1, 1, 0.1 } },
	hostile = { 'Hostile', { 1, 0.1, 0.1 } },
	contested = { 'Contested', { 1, 0.7, 0 } },
	combat = { 'Combat', { 1, 0.1, 0.1 } },
	arena = { 'Arena', { 1, 0.1, 0.1 } },
}

local x, y = 0, 0

local function OneDecimal(value)
	return math.floor(value * 1000 + 0.5) / 10
end

Datatext.Register('coords', {
	name = 'Coordinates', show = 'showCoords', label = 'XY:',
	defaults = { coordsSeparator = 'comma' },
	interval = 0.5,
	Read = function()
		local map = C_Map.GetBestMapForUnit('player')
		-- no position inside dungeons, keep the last one
		local position = map and C_Map.GetPlayerMapPosition(map, 'player')
		if not position then return end
		local oldX, oldY = x, y
		x, y = OneDecimal(position.x), OneDecimal(position.y)
		return x ~= oldX or y ~= oldY
	end,
	Value = function(bar, Colored) return Colored(x) .. SEPARATORS[bar.coordsSeparator] .. Colored(y) end,
	Sample = function(bar, Colored) return Colored('50.0') .. SEPARATORS[bar.coordsSeparator] .. Colored('50.0') end,
	OnClick = function(button) return button == 'LeftButton' end,
	secure = function() return 'click', MinimapCluster.ZoneTextButton end,
	OnEnter = function(hit)
		Tip.Open(hit, GetRealZoneText())
		if GetSubZoneText() ~= '' then Tip.Row('Subzone', GetSubZoneText()) end
		Tip.Row('Coordinates', ('%.1f, %.1f'):format(x, y))
		local zone = PVP_ZONES[C_PvP.GetZonePVPInfo()]
		if zone then Tip.Row('Zone', unpack(zone)) end
		Tip.Hints('Left-Click', 'World Map')
	end,
	options = {
		{ label = 'Separator', key = 'coordsSeparator', entries = {
			{ value = 'comma', text = '50.0, 50.0' },
			{ value = 'dash', text = '50.0 - 50.0' },
			{ value = 'line', text = '50.0 || 50.0' },
			{ value = 'slash', text = '50.0 / 50.0' },
		} },
	},
})
