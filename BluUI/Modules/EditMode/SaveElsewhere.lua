local _, BUI = ...

local EditMode = BUI.EditMode

-- your own profile goes back to how it was. what isn't in a profile stays, there's only one of that
local function TakeBackProfile()
	local kept = {}
	for index = 2, #EditMode.saves do kept[index] = CopyTable(EditMode.saves[index]()) end
	EditMode.UndoAll()
	for index, values in pairs(kept) do
		local live = EditMode.saves[index]()
		wipe(live)
		MergeTable(live, values)
	end
end

-- the screen as it is goes into a new profile and you're on that one from now on
function EditMode.SaveAsNew(name)
	EditMode.PutDown()
	local layout = CopyTable(BUI.GetDB())
	TakeBackProfile()
	EditMode.Save()
	BUI.db.sv.profiles[name] = layout
	BUI.SpecProfiles.SwitchTo(name)
end

-- everything that's different now, with the way to it from the top
local function Collect(now, before, path, changes)
	for key, value in pairs(now) do
		local old = before[key]
		if type(value) == 'table' and type(old) == 'table' then
			table.insert(path, key)
			Collect(value, old, path, changes)
			table.remove(path)
		elseif value ~= old then
			table.insert(changes, { path = { unpack(path) }, key = key, value = value })
		end
	end
	for key in pairs(before) do
		if now[key] == nil then table.insert(changes, { path = { unpack(path) }, key = key }) end
	end
	return changes
end

-- only where that profile has the same thing, half a bar is worse than none
local function Write(profile, change)
	local place = profile
	for _, key in ipairs(change.path) do
		place = place[key]
		if type(place) ~= 'table' then return end
	end
	local value = change.value
	place[change.key] = type(value) == 'table' and CopyTable(value) or value
end

-- the library only fills in and updates the profile you're on, so we're on the other one for a bit
local function WriteInto(name, changes)
	local own = BUI.db:GetCurrentProfile()
	BUI._suppressProfileCallback = true
	BUI.db:SetProfile(name)
	BUI.MigrateProfile(BUI.GetDB())
	for _, change in ipairs(changes) do Write(BUI.GetDB(), change) end
	BUI.db:SetProfile(own)
	BUI._suppressProfileCallback = nil
	BUI.ExportImport.RefreshAllModules()
end

-- what you changed just now goes to another profile, yours stays how it was
function EditMode.SaveInto(name)
	EditMode.PutDown()
	local layout = CopyTable(BUI.GetDB())
	TakeBackProfile()
	local changes = Collect(layout, BUI.GetDB(), {}, {})
	EditMode.Save()
	WriteInto(name, changes)
end
