local _, BUI = ...

local Celebrations = {}
BUI.Celebrations = Celebrations

local EVENT_KEY = 'Celebrations'
local KILLED = 1

local function Settings()
	return BUI.GetDB().celebrations
end

local function Celebrate()
	if not BUI.Confetti.IsOnScreen() then BUI.Confetti.BurstOnScreen() end
end

local function OnEncounterEnd(_, _, _, _, _, success)
	if BUI.Tools.IsSecretValue(success) or success ~= KILLED then return end
	local settings = Settings()
	local _, instanceType = GetInstanceInfo()
	if (instanceType == 'raid' and settings.raidBoss) or (instanceType == 'party' and settings.dungeonBoss) then
		Celebrate()
	end
end

local function OnKeyCompleted()
	if not Settings().timedKey then return end
	local info = C_ChallengeMode.GetChallengeCompletionInfo()
	if BUI.Tools.IsSecretValue(info.onTime) or info.practiceRun then return end
	if info.onTime then Celebrate() end
end

function Celebrations.Test()
	BUI.Confetti.BurstOnScreen()
end

BUI.Events:OnLogin('Celebrations', function()
	BUI.Events:Register('ENCOUNTER_END', EVENT_KEY, OnEncounterEnd)
	BUI.Events:Register('CHALLENGE_MODE_COMPLETED', EVENT_KEY, OnKeyCompleted)
end)
