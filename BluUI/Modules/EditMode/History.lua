local _, BUI = ...

local EditMode = BUI.EditMode

-- where the modules save, some have their own place for a character
EditMode.saves = { function() return BUI.GetDB() end }

-- what can be moving right now, everything that hangs on it too
EditMode.moving = {}

local steps, undone = {}, {}
-- everything that's saved, as it was when the last step began. before is that while a step is open
local kept = {}
local before, changing

-- count is how many values it has, that way one look at what's saved tells if something is gone
local function Remember(live)
	local copy = { live = live, values = {}, count = 0 }
	for key, value in next, live do
		copy.values[key] = type(value) == 'table' and Remember(value) or value
		copy.count = copy.count + 1
	end
	return copy
end

local function DropGone(copy)
	for key in next, copy.values do
		if rawget(copy.live, key) == nil then
			copy.values[key] = nil
			copy.count = copy.count - 1
		end
	end
end

-- the same as a new copy, only what changed since the last step gets made again
local function Catch(copy)
	local values, saved = copy.values, 0
	for key, now in next, copy.live do
		local value = values[key]
		saved = saved + 1
		if type(value) == 'table' and value.live == now then
			Catch(value)
		elseif value ~= now then
			if value == nil then copy.count = copy.count + 1 end
			values[key] = type(now) == 'table' and Remember(now) or now
		end
	end
	if saved ~= copy.count then DropGone(copy) end
	return copy
end

local CollectChanges

-- one that got thrown out can have changes too
local function CollectGone(copy, changes)
	for key, old in next, copy.values do
		if rawget(copy.live, key) == nil then
			if type(old) == 'table' then
				CollectChanges(old, changes)
				old = old.live
			end
			table.insert(changes, { live = copy.live, key = key, old = old })
		end
	end
end

function CollectChanges(copy, changes)
	local live, values, known = copy.live, copy.values, 0
	for key, new in next, live do
		local old = values[key]
		if old ~= nil then known = known + 1 end
		if type(old) == 'table' then
			CollectChanges(old, changes)
			old = old.live
		end
		if old ~= new then table.insert(changes, { live = live, key = key, old = old, new = new }) end
	end
	if known ~= copy.count then CollectGone(copy, changes) end
	return changes
end

function EditMode.ChangesSoFar()
	local changes = {}
	for _, copy in ipairs(before) do CollectChanges(copy, changes) end
	return changes
end

-- which is old or new
function EditMode.WriteChanges(changes, which)
	for _, change in ipairs(changes) do change.live[change.key] = change[which] end
end

-- closes whatever was still going on. a pile that is spread out goes back first, the next step starts from where everything belongs
function EditMode.FinishStep()
	EditMode.DropPile()
	EditMode.FinishSlide()
	if before then EditMode.EndStep() end
end

function EditMode.IsStepOpen()
	return before ~= nil
end

-- what got saved in between isn't part of what comes now, so the copy catches up first
local function Hold()
	before = kept
	for index, GetSaved in ipairs(EditMode.saves) do
		local live, copy = GetSaved(), kept[index]
		kept[index] = copy and copy.live == live and Catch(copy) or Remember(live)
	end
end

function EditMode.BeginStep(things)
	EditMode.FinishStep()
	changing = things
	EditMode.moving = EditMode.WithFollowers(things)
	Hold()
end

-- for a move that isn't yours to undo, like a pile that spreads out: from Watch on everything that gets saved is kept,
-- WhatChanged hands it over to write back later and no step comes of it
EditMode.Watch = Hold

function EditMode.WhatChanged()
	local changes = EditMode.ChangesSoFar()
	before = nil
	return changes
end

-- as it was when the step began, and it's still going
function EditMode.TakeBack()
	EditMode.WriteChanges(EditMode.ChangesSoFar(), 'old')
end

function EditMode.EndStep()
	local changes, things = EditMode.ChangesSoFar(), changing
	before, changing = nil, nil
	EditMode.moving = {}
	if #changes == 0 then return end

	table.insert(steps, { things = things, changes = changes })
	wipe(undone)
end

-- while you try out a layout or a fight runs there's nothing to undo
function EditMode.CanUndo()
	return EditMode.mode == 'edit' and #steps > 0
end

function EditMode.CanRedo()
	return EditMode.mode == 'edit' and #undone > 0
end

-- the last one goes back or comes back, and moves to the other list
local function Go(from, to, which)
	EditMode.FinishStep()
	local step = table.remove(from)
	if not step then return end
	EditMode.WriteChanges(step.changes, which)
	table.insert(to, step)
	EditMode.ShowChange(step.things)
end

function EditMode.Undo()
	Go(steps, undone, 'old')
end

function EditMode.Redo()
	Go(undone, steps, 'new')
end

function EditMode.UndoAll()
	local changed = {}
	while #steps > 0 do
		local step = table.remove(steps)
		EditMode.WriteChanges(step.changes, 'old')
		for _, thing in ipairs(step.things) do tInsertUnique(changed, thing) end
	end
	EditMode.ShowChange(changed)
end

-- the copy goes too, it's as big as your profile
function EditMode.ForgetSteps()
	wipe(steps)
	wipe(undone)
	wipe(kept)
end
