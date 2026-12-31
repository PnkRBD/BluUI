local _, BUI = ...

local ipairs = ipairs

local CDM = BUI.CDM
local LONGEST_NAME = 40

local Profiles = {}
CDM.Profiles = Profiles

local function LayoutManager()
	return CooldownViewerSettings:GetLayoutManager()
end

-- nil when the game has nothing to give yet
local function ReadLayouts()
	local layouts = C_CooldownViewer.GetLayoutData()
	return layouts ~= '' and layouts or nil
end

function Profiles.GetBlizzardLayouts()
	local layouts = {}
	for layoutID, layout in LayoutManager():EnumerateLayouts() do
		table.insert(layouts, {
			id = layoutID,
			name = CooldownManagerLayout_GetName(layout),
			isDefault = CooldownManagerLayout_IsDefaultLayout(layout),
		})
	end
	table.sort(layouts, function(left, right) return left.id < right.id end)
	return layouts
end

function Profiles.GetSnapshots()
	local saved = BUI.db.global
	saved.cdmLayouts = saved.cdmLayouts or {}
	saved.cdmLayouts.snapshots = saved.cdmLayouts.snapshots or {}
	return saved.cdmLayouts.snapshots
end

function Profiles.FindSnapshot(name)
	for index, snapshot in ipairs(Profiles.GetSnapshots()) do
		if snapshot.name == name then return index, snapshot end
	end
end

local function NewSnapshot(name)
	local snapshot = { name = name, created = time() }
	table.insert(Profiles.GetSnapshots(), snapshot)
	return snapshot
end

function Profiles.SaveSnapshot(name)
	name = strtrim(name)
	if name == '' then return false, 'Enter a name for the snapshot first.' end
	if #name > LONGEST_NAME then return false, 'Snapshot name is too long (max 40).' end
	local layouts = ReadLayouts()
	if not layouts then return false, 'No layout data to save. Set up the Cooldown Manager first.' end

	local _, snapshot = Profiles.FindSnapshot(name)
	snapshot = snapshot or NewSnapshot(name)
	snapshot.data = layouts
	snapshot.class, snapshot.classFile = UnitClass('player')
	snapshot.character = UnitName('player')
	snapshot.modified = time()
	return true, name
end

local function FreeName(base)
	local name, number = base, 2
	while Profiles.FindSnapshot(name) do
		name = base .. ' (' .. number .. ')'
		number = number + 1
	end
	return name
end

function Profiles.AutoBackupSnapshot()
	local layouts = ReadLayouts()
	if not layouts then return false end
	for _, snapshot in ipairs(Profiles.GetSnapshots()) do
		if snapshot.data == layouts then return false end
	end
	return Profiles.SaveSnapshot(FreeName('Backup ' .. date('%Y-%m-%d %H:%M')))
end

-- every one you made, the way the game's own delete does it
function Profiles.DeleteLayouts()
	local manager = LayoutManager()
	for _, layout in ipairs(Profiles.GetBlizzardLayouts()) do
		if not layout.isDefault then manager:RemoveLayout(layout.id) end
	end
	CooldownViewerSettings:GetDataProvider():SwitchToBestLayoutForSpec()
	CooldownViewerSettings:SaveCurrentLayout()
end

function Profiles.DeleteSnapshot(name)
	local index = Profiles.FindSnapshot(name)
	if not index then return false, 'Snapshot not found.' end
	table.remove(Profiles.GetSnapshots(), index)
	return true
end

function Profiles.ExportCurrent()
	local layouts = ReadLayouts()
	if not layouts then return nil, 'No layout data to export.' end
	return layouts
end

function Profiles.ExportLayout(layoutID)
	local serializer = LayoutManager():GetSerializer()
	local worked, layouts = xpcall(serializer.SerializeLayouts, geterrorhandler(), serializer, layoutID)
	if not worked or not layouts or layouts == '' then return nil, 'Could not serialize that layout.' end
	return layouts
end

local function SetLayouts(layouts)
	return xpcall(C_CooldownViewer.SetLayoutData, geterrorhandler(), layouts)
end

-- when the new ones don't go in, the old ones go back
function Profiles.ApplyLayoutData(layouts)
	if InCombatLockdown() then return false, 'Cannot change Cooldown Manager layouts during combat.' end
	local previous = ReadLayouts()
	if SetLayouts(layouts) then return true end
	if previous then SetLayouts(previous) end
	return false, 'Blizzard rejected that layout data.'
end

function Profiles.ApplySnapshot(name)
	local _, snapshot = Profiles.FindSnapshot(name)
	local layouts = snapshot and snapshot.data
	if not layouts or layouts == '' then return false, "Snapshot '" .. tostring(name) .. "' has no data." end
	return Profiles.ApplyLayoutData(layouts)
end

function Profiles.IsLayoutString(text)
	text = strtrim(text)
	return text:match('^%d+|') ~= nil, text
end

function Profiles.ImportLayoutString(text)
	local isValid, layouts = Profiles.IsLayoutString(text)
	if not isValid then return false, 'That is not a Cooldown Manager layout string.' end
	if InCombatLockdown() then return false, 'Cannot import layouts during combat.' end

	local manager = LayoutManager()
	local worked, addedIDs = xpcall(manager.CreateLayoutsFromSerializedData, geterrorhandler(), manager, layouts)
	if not worked then return false, 'Import failed. The string may be damaged or from a newer game version.' end
	if not addedIDs or #addedIDs == 0 then return false, 'No layouts were added. All layout slots may be in use (max 5).' end
	manager:SaveLayouts()
	return true, #addedIDs
end
