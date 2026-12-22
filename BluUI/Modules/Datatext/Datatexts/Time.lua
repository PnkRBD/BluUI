local _, BUI = ...

local Datatext = BUI.Datatext
local Tip = Datatext.Tip

local GREY, GREEN = { 0.8, 0.8, 0.8 }, { 0.3, 1, 0.3 }

local lastMinute
local localTime, realmTime = {}, {}
local lockouts = {}

local function ClockText(clock, is24Hour)
	if is24Hour then return ('%02d:%02d'):format(clock.hour, clock.minute) end
	local hour = clock.hour % 12
	return ('%d:%02d %s'):format(hour == 0 and 12 or hour, clock.minute, clock.hour >= 12 and 'PM' or 'AM')
end

local function ByName(first, second) return first.name < second.name end

local function ReadLockouts()
	lockouts = { raids = {}, dungeons = {}, worldBosses = {} }
	for index = 1, GetNumSavedInstances() do
		local name, _, reset, _, locked, extended, _, isRaid, _, difficulty, bosses, killed = GetSavedInstanceInfo(index)
		if locked or extended then
			table.insert(isRaid and lockouts.raids or lockouts.dungeons, {
				name = name, reset = reset, extended = extended, difficulty = difficulty, bosses = bosses, killed = killed,
			})
		end
	end
	for index = 1, GetNumSavedWorldBosses() do
		local name, _, reset = GetSavedWorldBossInfo(index)
		table.insert(lockouts.worldBosses, { name = name, reset = reset })
	end
	for _, list in pairs(lockouts) do table.sort(list, ByName) end
end

local function ResetText(seconds)
	if seconds <= 0 then return '--' end
	return SecondsToTime(seconds, true, nil, 2)
end

local function AddLockouts(title, list)
	if not list or #list == 0 then return end
	Tip.Heading(title)
	for _, lockout in ipairs(list) do
		local name = lockout.name
		-- world bosses have neither of these
		if lockout.difficulty then name = name .. ' ' .. Datatext.Tint(Datatext.DIM, '(' .. lockout.difficulty .. ')') end
		if lockout.bosses and lockout.bosses > 0 then name = name .. ' ' .. Datatext.Tint(Datatext.DIM, lockout.killed .. '/' .. lockout.bosses) end
		local red, green, blue = unpack(lockout.extended and GREEN or GREY)
		GameTooltip:AddDoubleLine(name, ResetText(lockout.reset), 1, 1, 1, red, green, blue)
	end
end

Datatext.Register('time', {
	name = 'Time', show = 'showTime', label = 'Time:',
	events = { 'UPDATE_INSTANCE_INFO', 'BOSS_KILL', 'PLAYER_ENTERING_WORLD' },
	interval = 1,
	defaults = { time24 = false, timeLocal = true },
	OnActivate = RequestRaidInfo,
	OnEvent = function(event)
		-- you ask the server, it answers later with UPDATE_INSTANCE_INFO
		if event == 'UPDATE_INSTANCE_INFO' then ReadLockouts() else RequestRaidInfo() end
	end,
	Read = function()
		local minute = math.floor(time() / 60)
		if minute == lastMinute then return end
		lastMinute = minute
		local now = date('*t')
		localTime = { hour = now.hour, minute = now.min }
		realmTime = C_DateAndTime.GetCurrentCalendarTime()
		return true
	end,
	Value = function(bar, Colored) return Colored(ClockText(bar.timeLocal and localTime or realmTime, bar.time24)) end,
	Sample = function(bar, Colored) return Colored(ClockText({ hour = 14, minute = 30 }, bar.time24)) end,
	OnClick = function(button) return button == 'LeftButton' end,
	secure = function() return 'click', GameTimeFrame end,
	OnEnter = function(hit)
		local is24Hour = hit.bar.config.time24
		Tip.Open(hit, 'Time')
		Tip.Row('Local', ClockText(localTime, is24Hour))
		Tip.Row('Realm', ClockText(realmTime, is24Hour))
		GameTooltip:AddLine(' ')
		Tip.Row('Daily Reset', ResetText(C_DateAndTime.GetSecondsUntilDailyReset()), GREY)
		Tip.Row('Weekly Reset', ResetText(C_DateAndTime.GetSecondsUntilWeeklyReset()), GREY)
		AddLockouts('Saved Raids', lockouts.raids)
		AddLockouts('Saved Dungeons', lockouts.dungeons)
		AddLockouts('World Bosses', lockouts.worldBosses)
		Tip.Hints('Left-Click', 'Calendar')
	end,
	options = {
		{ label = '24-Hour Clock', key = 'time24' },
		{ label = 'Local Time', key = 'timeLocal' },
	},
})
