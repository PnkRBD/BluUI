local _, BUI = ...

local EditMode = BUI.EditMode

local LENGTH = 18
-- what comes up and goes is looked at a few times a second
local LOOK_EVERY = 0.2

local fight

function EditMode.IsUp(thing)
	return EditMode.IsUpAt(thing, fight.time)
end

function EditMode.StartFight()
	EditMode.DropPress()
	EditMode.CloseLayouts()
	EditMode.CloseReport()
	EditMode.FinishStep()
	EditMode.selected = nil
	EditMode.GiveTurns()
	fight = { time = 0, wait = 0 }
	EditMode.ShowFightBar(true)
	EditMode.SetMode('fight')
	EditMode.StartMoves()
end

function EditMode.StopFight()
	if not fight then return end
	EditMode.StopMoves()
	EditMode.ShowFightBar(false)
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
end
