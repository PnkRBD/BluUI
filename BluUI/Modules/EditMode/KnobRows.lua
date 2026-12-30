local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel
local Controls = BUI.BUILibClient.Controls

-- the rows are used again for every piece, its slot says which knob it has right now
local pools = { switch = {}, slide = {}, tint = {}, choice = {} }

local function Read(slot)
	return EditMode.selected:ReadKnob(slot.knob)
end

local function Write(slot, value)
	local thing = EditMode.selected
	EditMode.BeginStep({ thing })
	thing:WriteKnob(slot.knob, value)
	thing:Restyle()
	EditMode.ShowStep()
end

-- as long as you pull it's all one step
local function Try(slot, ...)
	local thing = EditMode.selected
	if not EditMode.IsStepOpen() then EditMode.BeginStep({ thing }) end
	thing:WriteKnob(slot.knob, ...)
	thing:Restyle()
end

local function NewSwitch(window, slot)
	return Panel.SwitchRow(window, function() return Read(slot) end, function(isOn) Write(slot, isOn) end)
end

local function NewSlide(window, slot)
	return Panel.SliderRow(window, function() return Read(slot) end, function(value)
		if value ~= math.round(Read(slot)) then Try(slot, value) end
	end, function()
		if EditMode.IsStepOpen() then EditMode.ShowStep() end
	end)
end

local function PickTint(row, slot)
	local thing = EditMode.selected
	local red, green, blue, alpha = Read(slot)
	Controls.OpenColorPicker({
		r = red, g = green, b = blue, a = alpha, hasOpacity = slot.knob.hasOpacity == true, anchorTo = row.control,
		callback = function(newRed, newGreen, newBlue, newAlpha, isCancelled, phase)
			if phase == 'preview' then
				Try(slot, newRed, newGreen, newBlue, newAlpha)
				return row.Refresh()
			end
			if not EditMode.IsStepOpen() then return end
			if isCancelled then
				EditMode.TakeBack()
				thing:Restyle()
			end
			EditMode.ShowStep()
		end,
	})
end

local function NewTint(window, slot)
	local row
	row = Panel.TintRow(window, function() return Read(slot) end, function() PickTint(row, slot) end)
	return row
end

local function NewChoice(window, slot)
	local function Items()
		local items, current = {}, Read(slot)
		for index, entry in ipairs(slot.knob.entries) do
			items[index] = { text = entry.text, checked = entry.value == current, callback = function() Write(slot, entry.value) end }
		end
		return items
	end
	return Panel.MenuRow(window, Items, function()
		local current = Read(slot)
		local entry = FindValueInTableIf(slot.knob.entries, function(entry) return entry.value == current end)
		return entry and entry.text or ''
	end)
end

local NEW = { switch = NewSwitch, slide = NewSlide, tint = NewTint, choice = NewChoice }

local function NewRow(window, knob)
	local slot = { knob = knob }
	local row = NEW[knob.kind](window, slot)
	row.slot = slot
	table.insert(pools[knob.kind], row)
	return row
end

function EditMode.HideKnobRows()
	for _, pool in pairs(pools) do BUI.Tools.PoolHideFrom(pool, 1) end
end

function EditMode.KnobRows(window, knobs)
	local used, rows = {}, {}
	for index, knob in ipairs(knobs) do
		local kind = knob.kind
		used[kind] = (used[kind] or 0) + 1
		local row = pools[kind][used[kind]] or NewRow(window, knob)
		row.slot.knob = knob
		row.label:SetText(knob.label)
		if kind == 'slide' then row.SetRange(knob.min, knob.max) end
		rows[index] = row
	end
	return rows
end
