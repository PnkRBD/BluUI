local _, BUI = ...

local Events = BUI.Events
local Confetti = BUI.Confetti
local IsSecret = BUI.Tools.IsSecretValue

-- last boss of a key fires both events, one burst is enough
local function Celebrate()
	if not Confetti.IsOnScreen() then Confetti.BurstOnScreen() end
end

local function OnBossEnd(_, _, _, _, _, success)
	if IsSecret(success) or success ~= 1 then return end
	local settings = BUI.GetDB().celebrations
	local wanted = { raid = settings.raidBoss, party = settings.dungeonBoss }
	local _, place = GetInstanceInfo()
	if wanted[place] then Celebrate() end
end

local function OnKeyDone()
	if not BUI.GetDB().celebrations.timedKey then return end
	local run = C_ChallengeMode.GetChallengeCompletionInfo()
	if IsSecret(run.onTime) or run.practiceRun then return end
	if run.onTime then Celebrate() end
end

Events:OnLogin('Celebrations', function()
	Events:Register('ENCOUNTER_END', 'Celebrations', OnBossEnd)
	Events:Register('CHALLENGE_MODE_COMPLETED', 'Celebrations', OnKeyDone)
end)
