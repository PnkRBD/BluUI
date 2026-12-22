local _, BUI = ...

local Datatext = BUI.Datatext

local online = 0

Datatext.Register('guild', {
	name = 'Guild', show = 'showGuild', label = 'Guild:',
	events = { 'GUILD_ROSTER_UPDATE', 'GROUP_ROSTER_UPDATE', 'PLAYER_ENTERING_WORLD' },
	playerEvent = 'PLAYER_GUILD_UPDATE',
	Read = function()
		local before = online
		online = IsInGuild() and select(2, GetNumGuildMembers()) or 0
		return online ~= before
	end,
	OnActivate = function()
		if not IsInGuild() then return end
		C_GuildInfo.GuildRoster()
		Datatext.RequestKeystones()
	end,
	OnEvent = function()
		Datatext.Update('guild')
		Datatext.RefreshSocial('guild')
	end,
	Value = function(_, Colored) return Colored(online) end,
	Sample = function(_, Colored) return Colored(12) end,
	OnClick = function(button)
		if button ~= 'LeftButton' then return end
		-- the secure click is gone in combat, this one still works
		if InCombatLockdown() and IsInGuild() then ToggleGuildFrame() end
		return true
	end,
	secure = function()
		if IsInGuild() then return 'click', GuildMicroButton end
	end,
	OnEnter = function(hit)
		if IsInGuild() then Datatext.OpenSocial(hit, 'guild') end
	end,
	options = {
		{ label = 'Tooltip: M+ Score', key = 'guildTooltipScore', shared = true },
		{ label = 'Tooltip: Guild Ranks', key = 'guildTooltipRanks', shared = true },
	},
})
