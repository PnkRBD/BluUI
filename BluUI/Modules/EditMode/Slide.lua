local _, BUI = ...

local EditMode = BUI.EditMode
local Motion = BUI.BUILibClient.Motion

local LENGTH = 0.38

local slide = { moves = {}, followers = {} }

-- the last one is exact, that's what gets saved
local function MoveTo(_, part)
	for _, move in ipairs(slide.moves) do
		local x, y = move.x, move.y
		if part < 1 then x, y = move.fromX + (x - move.fromX) * part, move.fromY + (y - move.fromY) * part end
		move.thing:SetNumbers(x, y)
	end
	EditMode.BringAlong(slide.followers, false)
end
Motion.RegisterProperty('editSlide', nop, MoveTo)

-- Run already puts everything where it goes, after that you see it slide there
function EditMode.Slide(things, Run, OnDone)
	local starts, moves, moved = {}, {}, {}
	for index, thing in ipairs(things) do
		local x, y = thing:Numbers()
		starts[index] = { thing = thing, fromX = x, fromY = y }
	end
	Run()
	for _, move in ipairs(starts) do
		move.x, move.y = move.thing:Numbers()
		if move.x ~= move.fromX or move.y ~= move.fromY then
			table.insert(moves, move)
			table.insert(moved, move.thing)
		end
	end
	-- their boxes have to keep up with them
	EditMode.moving = EditMode.WithFollowers(moved)
	slide.moves, slide.followers = moves, { unpack(EditMode.moving, #moved + 1) }
	Motion.To(slide, 'editSlide', 1, LENGTH, { from = 0, easing = Motion.Ease.outCubic, onComplete = function()
		EditMode.moving = {}
		OnDone()
	end })
end

function EditMode.FinishSlide()
	Motion.Finish(slide, 'editSlide')
end
