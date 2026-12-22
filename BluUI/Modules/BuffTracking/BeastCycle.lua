local _, BUI = ...

-- the pack leader hero talent: boar, bear, wyvern and round again
local BeastCycle = {}
BUI.BuffTracking.BeastCycle = BeastCycle

local TALENT = 471876
local COUNTDOWN = 471877
local BEASTS = {
	{ spell = 472324, name = 'Boar', id = 'boar', short = 'Bo', after = 'bear' },
	{ spell = 472325, name = 'Bear', id = 'bear', short = 'Be', after = 'wyvern' },
	{ spell = 471878, name = 'Wyvern', id = 'wyvern', short = 'Wy', after = 'boar' },
}
BeastCycle.COUNTDOWN = COUNTDOWN
BeastCycle.BEASTS = BEASTS
BeastCycle.SPELLS = { [TALENT] = true, [COUNTDOWN] = true }

local beastByID = {}
for _, beast in ipairs(BEASTS) do
	beastByID[beast.id] = beast
	BeastCycle.SPELLS[beast.spell] = true
end

local IsBuffUp
local talented = false
-- off, ticking or ready
local phase = 'off'
local readyBeast
local nextID = 'boar'
local changed = true
local lastPoll

function BeastCycle.IsTalented() return talented end
function BeastCycle.Phase() return phase end
function BeastCycle.ReadyBeast() return readyBeast end
function BeastCycle.NextBeast() return beastByID[nextID] end
function BeastCycle.BeastAfter(beast) return beastByID[beast.after] end
function BeastCycle.Color(beast) return BUI.GetDB().packLeader.beastColors[beast.id] end

-- saved, the game won't tell us which beast is next after a reload
local function SetNext(id)
	nextID = id
	BUI.db.char.plNextBeastId = id
end

function BeastCycle.Start(ReadBuff)
	IsBuffUp = ReadBuff
	local saved = BUI.db.char.plNextBeastId
	if beastByID[saved] then nextID = saved end
end

function BeastCycle.Clear()
	phase, readyBeast = 'off', nil
	changed = true
end

function BeastCycle.Restart()
	BeastCycle.Clear()
	SetNext('boar')
end

function BeastCycle.ReadTalent(isRightSpec)
	local known = isRightSpec and C_SpellBook.IsSpellKnown(TALENT)
	if known == talented then return end
	talented = known
	BeastCycle.Clear()
end

local function FindReadyBeast()
	for _, beast in ipairs(BEASTS) do
		if IsBuffUp(beast.spell) then return beast end
	end
end

-- the icon and the overlay both ask, once per frame is plenty
function BeastCycle.Poll()
	local now = GetTime()
	if not talented or now == lastPoll then return end
	lastPoll = now

	local ready = FindReadyBeast()
	local newPhase = 'off'
	if ready then
		newPhase = 'ready'
	elseif IsBuffUp(TALENT) or IsBuffUp(COUNTDOWN) then
		newPhase = 'ticking'
	end
	if newPhase == phase and ready == readyBeast then return end

	if ready then
		SetNext(ready.id)
	elseif readyBeast then
		SetNext(readyBeast.after)
	end
	phase, readyBeast = newPhase, ready
	changed = true
end

function BeastCycle.MarkChanged()
	changed = true
end

function BeastCycle.TakeChange()
	local was = changed
	changed = false
	return was
end
