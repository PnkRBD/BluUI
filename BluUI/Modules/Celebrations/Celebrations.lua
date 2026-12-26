local _, BUI = ...

local Events = BUI.Events
local Confetti, WeaponDrop = BUI.Confetti, BUI.WeaponDrop
local Fights = BUI.DamageMeter.Fights
local IsSecret = BUI.Tools.IsSecretValue

local Celebrations = {}
BUI.Celebrations = Celebrations

-- in a key the last boss has to wait and see if the timer was it
local BOSS_WAIT = 1

local SAMPLE = {
	title = 'KEY TIMED +17',
	facts = { { label = 'Time left', text = '2:41' }, { label = 'Deaths', text = 3 }, { label = 'Rating', from = 3114, to = 3138 } },
}

local fightStart

local function Settings()
	return BUI.GetDB().celebrations
end

-- last boss of a key fires both events, one burst is enough
local function Burst()
	if not Confetti.IsOnScreen() then Confetti.BurstOnScreen() end
end

local function KeyWin(run)
	local place, _, limit = C_ChallengeMode.GetMapUIInfo(run.mapChallengeModeID)
	local facts = {
		{ label = 'Time left', text = Fights.Clock(limit - run.time / 1000) },
		{ label = 'Deaths', text = C_ChallengeMode.GetDeathCount() or 0 },
	}
	-- no rating without a season
	local rating = run.newOverallDungeonScore
	if rating then table.insert(facts, { label = 'Rating', from = run.oldOverallDungeonScore or rating, to = rating }) end
	return { title = 'KEY TIMED +' .. run.level, place = place, keyMap = run.mapChallengeModeID, facts = facts }
end

local function BossWin(name)
	local isHealer = GetSpecializationRole(C_SpecializationInfo.GetSpecialization()) == 'HEALER'
	local kind = isHealer and 'hps' or 'dps'
	local facts = {
		{ label = 'Deaths', text = #Fights.Players('deaths', 'current') },
		{ label = 'Your ' .. Fights.KINDS[kind].name, text = Fights.Own(kind, 'current') },
	}
	-- reloading mid-fight loses the start
	if fightStart then table.insert(facts, 1, { label = 'Fight', text = Fights.Clock(GetTime() - fightStart) }) end
	local instance = select(8, GetInstanceInfo())
	return { title = 'BOSS SLAIN', place = name, keyMap = C_ChallengeMode.GetActiveChallengeMapID(), instance = instance, facts = facts }
end

local function OnBossStart()
	fightStart = GetTime()
end

local function OnBossEnd(_, _, name, _, _, success)
	if IsSecret(success) or success ~= 1 then return end
	local settings = Settings()
	local wanted = { raid = settings.raidBoss, party = settings.dungeonBoss }
	local _, place = GetInstanceInfo()
	if not wanted[place] then return end
	if settings.style == 'confetti' then return Burst() end

	local win = BossWin(name)
	C_Timer.After(C_ChallengeMode.IsChallengeModeActive() and BOSS_WAIT or 0, function()
		if not WeaponDrop.IsPlaying() then WeaponDrop.Play(win) end
	end)
end

local function OnKeyDone()
	local settings = Settings()
	if not settings.timedKey then return end
	local run = C_ChallengeMode.GetChallengeCompletionInfo()
	if IsSecret(run.onTime) or run.practiceRun or not run.onTime then return end
	if settings.style == 'confetti' then return Burst() end
	WeaponDrop.Play(KeyWin(run))
end

function Celebrations.Try()
	if Settings().style == 'confetti' then return Confetti.BurstOnScreen() end
	SAMPLE.keyMap = C_ChallengeMode.GetMapTable()[1]
	SAMPLE.place = BUI.Auras.KeystoneCard.DungeonName(SAMPLE.keyMap)
	WeaponDrop.Play(SAMPLE)
end

Events:OnLogin('Celebrations', function()
	Events:Register('ENCOUNTER_START', 'Celebrations', OnBossStart)
	Events:Register('ENCOUNTER_END', 'Celebrations', OnBossEnd)
	Events:Register('CHALLENGE_MODE_COMPLETED', 'Celebrations', OnKeyDone)
end)
