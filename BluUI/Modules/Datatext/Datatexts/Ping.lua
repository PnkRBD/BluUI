local _, BUI = ...

local Datatext = BUI.Datatext
local Tip = Datatext.Tip

local SLOW = 100
local SLASH = Datatext.Tint('ffffff', '/')

local home, world = 0, 0

local function PingText(ping, Colored)
	if ping > SLOW then return Datatext.Tint(Datatext.RED, ping) end
	return Colored(ping)
end

local function BySource(source, homeText, worldText)
	if source == 'both' then return homeText .. SLASH .. worldText end
	return source == 'home' and homeText or worldText
end

Datatext.Register('ping', {
	name = 'Ping', show = 'showPing', label = 'MS:',
	interval = 1,
	defaults = { pingSource = 'world' },
	Read = function()
		local oldHome, oldWorld = home, world
		home, world = select(3, GetNetStats())
		return home ~= oldHome or world ~= oldWorld
	end,
	Value = function(bar, Colored)
		return BySource(bar.pingSource, PingText(home, Colored), PingText(world, Colored))
	end,
	Sample = function(bar, Colored) return BySource(bar.pingSource, Colored(35), Colored(42)) end,
	OnEnter = function(hit)
		local color = hit.bar.config.colorValue
		local function Row(label, ping)
			Tip.Row(label, ping .. ' ms', ping > SLOW and { 1, 0.2, 0.2 } or { color.r, color.g, color.b })
		end
		Tip.Open(hit, 'Latency')
		Row('Home', home)
		Row('World', world)
		GameTooltip:Show()
	end,
	options = {
		{ label = 'Source', key = 'pingSource', entries = {
			{ value = 'world', text = 'World' },
			{ value = 'home', text = 'Home' },
			{ value = 'both', text = 'Both' },
		} },
	},
})
