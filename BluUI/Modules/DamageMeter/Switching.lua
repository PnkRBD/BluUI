local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Events = BUI.Events
local OpenWindows = DamageMeter.OpenWindows

-- only when the role is a new one, so your own pick survives a reload
function DamageMeter.SwitchForRole()
	local role = BUI.GroupFrames.PlayerRole()
	if not role then return end
	for _, window in ipairs(OpenWindows()) do
		local choice = window:Choice()
		if choice.byRole and choice.role ~= role then
			choice.role = role
			choice.kind = choice.byRole[role] or choice.kind
			window:ShowPlayers()
		end
	end
end

-- success is 1 or 0
local function BossDone(_, _, _, _, _, success)
	for _, window in ipairs(OpenWindows()) do
		local choice = window:Choice()
		local kind = choice.afterWipe
		if success == 1 then kind = choice.afterKill end
		if kind then
			window.afterBoss = kind
			window:ShowPlayers()
		end
	end
end

-- back to your own list for the next pull
function DamageMeter.LeaveAfterBoss()
	for _, window in ipairs(OpenWindows()) do
		if window.afterBoss then
			window.afterBoss = nil
			window:ShowPlayers()
		end
	end
end

function DamageMeter.WatchSwitches()
	local byRole, afterBoss = false, false
	for _, window in ipairs(OpenWindows()) do
		local choice = window:Choice()
		byRole = byRole or choice.byRole ~= nil
		afterBoss = afterBoss or choice.afterKill ~= nil or choice.afterWipe ~= nil
	end
	if byRole then Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'DamageMeter', DamageMeter.SwitchForRole) end
	if afterBoss then Events:Register('ENCOUNTER_END', 'DamageMeter', BossDone) end
end
