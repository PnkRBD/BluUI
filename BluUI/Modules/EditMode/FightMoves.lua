local _, BUI = ...

local CDM = BUI.CDM
local CombatTimer = BUI.CombatTimer
local DamageMeter = BUI.DamageMeter
local EditMode = BUI.EditMode
local GroupFrames = BUI.GroupFrames
local PrivateWarning = BUI.Auras.PrivateWarning
local UnitFrames = BUI.UnitFrames

local WARNING = 'MOVE OUT OF THE FIRE'
local TIMER, PRIVATE, PLAYER_CAST = 'alert.combatTimer', 'alert.privateWarning', 'castBar.player'
local HEALTH = { lowest = 7, most = 100 }
-- everybody gets hit at the same moment and then healed back up
local HIT = { from = 9, to = 13, by = 52 }
local TARGET = { start = 84, loses = 5.7 }
-- these go up and down like the group, the number keeps them from doing it all at once
local HEALED = { player = 5, targettarget = 6, pet = 7 }
-- which icons go on cooldown, and for how many seconds
local COOLDOWNS = {
	essential = { [1] = 5, [2] = 9, [4] = 7, [5] = 14 },
	utility = { [1] = 11, [3] = 8, [5] = 13 },
}
local SWIPE = 0.72

local cooldowns = {}
-- where the fight is, for the ones that get called once for every frame of a group
local now = { time = 0, elapsed = 0, index = 0 }

local function HealthAt(index, time)
	local wave = 80 + 16 * math.sin(time * 1.4 + index * 1.7) + 6 * math.sin(time * 3.3 + index)
	local isHit = time > HIT.from and time < HIT.to
	local hit = isHit and HIT.by * (HIT.to - time) / (HIT.to - HIT.from) or 0
	return math.clamp(wave - hit, HEALTH.lowest, HEALTH.most)
end

-- the bosses go down slower, every next one a bit faster
local function BossHealthAt(index, time)
	return HEALTH.most - time * (1 + index * 0.5)
end

local function NewCooldown()
	local cooldown = CreateFrame('Cooldown', nil, EditMode.stage, 'CooldownFrameTemplate')
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetHideCountdownNumbers(true)
	cooldown:SetSwipeColor(0, 0, 0, SWIPE)
	-- and round again
	cooldown:SetScript('OnCooldownDone', function() cooldown:SetCooldown(GetTime(), cooldown.length) end)
	return cooldown
end

local function StartCooldowns()
	local count = 0
	for key, lengths in pairs(COOLDOWNS) do
		local icons = EditMode.byKey['cooldowns.' .. key]:IsOn() and CDM.GetViewerIcons(key) or {}
		for index, length in pairs(lengths) do
			local icon = icons[index]
			-- one you hid is still in the list
			if icon and icon:IsVisible() and icon:GetAlpha() > 0 then
				count = count + 1
				local cooldown = BUI.Tools.PoolGet(cooldowns, count, NewCooldown)
				cooldown.length = length
				cooldown:SetAllPoints(icon)
				cooldown:Show()
				cooldown:SetCooldown(GetTime() - index, length)
			end
		end
	end
	BUI.Tools.PoolHideFrom(cooldowns, count + 1)
end

local function IsOn(key)
	return EditMode.byKey[key]:IsOn()
end

function EditMode.StartMoves()
	UnitFrames.ShowPreview('player')
	if IsOn(PRIVATE) then PrivateWarning.SetSample(WARNING) end
	DamageMeter.PlayTest(DamageMeter.IsTesting())
	StartCooldowns()
end

-- a frame you turned off isn't there, with the whole module off none of them are
local function MoveUnit(unit, health)
	local frame = UnitFrames[unit]
	if frame then UnitFrames.MoveSample(frame, health, now.elapsed) end
end

local function MoveBoss(frame, index)
	UnitFrames.MoveSample(frame, BossHealthAt(index, now.time), now.elapsed)
end

local function MoveGroupChild(child)
	if child.decoy then GroupFrames.MoveSample(child, HealthAt(now.index, now.time) / HEALTH.most) end
	now.index = now.index + 1
end

function EditMode.StepMoves(time, elapsed)
	now.time, now.elapsed, now.index = time, elapsed, 0
	for unit, index in pairs(HEALED) do MoveUnit(unit, HealthAt(index, time)) end
	MoveUnit('target', math.max(0, TARGET.start - TARGET.loses * time))
	MoveUnit('focus', BossHealthAt(1, time))
	UnitFrames.EachBoss(MoveBoss)
	GroupFrames.RunGroupAuras(time)
	if GroupFrames.IsPartyPreviewShown() then GroupFrames.EachPartyChild(MoveGroupChild) end
	if GroupFrames.IsRaidPreviewShown() then GroupFrames.EachRaidChild(MoveGroupChild) end
	if CDM.IsBuffBarPreviewShown() then CDM.RunBuffBarPreview(time) end
	if IsOn(TIMER) then CombatTimer.SetSampleTime(time) end
end

function EditMode.StopMoves()
	UnitFrames.HidePreview('player')
	-- that takes the cast along, the stack can be the one that has it
	local castBar = EditMode.PieceFor(PLAYER_CAST)
	if EditMode.isOpen and EditMode.IsVisible(castBar) then castBar:Preview(true) end
	UnitFrames.ResetSamples()
	GroupFrames.ResetSamples()
	if CDM.IsBuffBarPreviewShown() then CDM.RunBuffBarPreview(0) end
	if IsOn(TIMER) then CombatTimer.SetSampleTime(0) end
	if IsOn(PRIVATE) then PrivateWarning.SetSample() end
	DamageMeter.PlayTest(false)
	BUI.Tools.PoolHideFrom(cooldowns, 1)
end
