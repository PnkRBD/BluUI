local _, BUI = ...

local EditMode = BUI.EditMode

local LENGTH = 18
-- a few times a second is enough to see what's up
local LOOK_EVERY = 0.2

local fight

function EditMode.IsUp(thing)
	return EditMode.IsUpAt(thing, fight.time)
end

-- two that are always there you put there yourself, and one that hangs on the other too
local function IsClash(first, second)
	if not EditMode.ComesAndGoes(first) and not EditMode.ComesAndGoes(second) then return false end
	if not EditMode.DoOverlap(EditMode.BoxOf(first), EditMode.BoxOf(second)) then return false end
	return not first:HangsOn(second) and not second:HangsOn(first)
end

-- the small one is the one to move
local function Note(first, second)
	local firstBox, secondBox = EditMode.BoxOf(first), EditMode.BoxOf(second)
	local small, big = first, second
	if firstBox.width * firstBox.height > secondBox.width * secondBox.height then small, big = second, first end
	fight.seen[small] = fight.seen[small] or {}
	if fight.seen[small][big] then return end
	fight.seen[small][big] = true
	table.insert(fight.clashes, { small = small, big = big })
end

local function LookForClashes()
	EditMode.FollowBoxes(EditMode.things)
	local up = {}
	for _, thing in ipairs(EditMode.things) do
		local isThere = EditMode.IsVisible(thing) and EditMode.IsUp(thing) and EditMode.BoxOf(thing)
		-- the raid shows without being in the list
		if isThere and EditMode.IsInFight(thing) then table.insert(up, thing) end
	end
	for index, first in ipairs(up) do
		for otherIndex = index + 1, #up do
			if IsClash(first, up[otherIndex]) then Note(first, up[otherIndex]) end
		end
	end
end

function EditMode.StartFight()
	EditMode.DropPress()
	EditMode.CloseLayouts()
	EditMode.CloseReport()
	EditMode.FinishStep()
	EditMode.selected = nil
	EditMode.GiveTurns()
	fight = { time = 0, wait = 0, clashes = {}, seen = {} }
	EditMode.ShowFightBar(true)
	EditMode.SetMode('fight')
	EditMode.StartMoves()
end

function EditMode.StopFight()
	if not fight then return end
	EditMode.StopMoves()
	EditMode.ShowFightBar(false)
	EditMode.Report('clashes', fight.clashes)
	fight = nil
	EditMode.SetMode('edit')
end

function EditMode.StepFight(elapsed)
	if not fight then return end
	fight.time = fight.time + elapsed
	if fight.time >= LENGTH then return EditMode.StopFight() end
	EditMode.ShowFightProgress(fight.time / LENGTH)
	EditMode.StepMoves(fight.time, elapsed)

	fight.wait = fight.wait - elapsed
	if fight.wait > 0 then return end
	fight.wait = LOOK_EVERY
	EditMode.RefreshPreviews()
	LookForClashes()
end
