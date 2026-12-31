local _, BUI = ...

local ExportImport, Kinds = BUI.ExportImport, BUI.BackupKinds

-- by hand isn't in here, those stay until you delete them
local KEEP = { daily = 7, weekly = 4, restore = 3, clear = 3 }
-- macros and bars come in late after a login
local LOGIN_WAIT = 10

local Backups = {}
BUI.Backups = Backups
Backups.KEEP = KEEP

local unpacked = {}
local now

local function Mine()
	local character = BUI.db.char
	character.backups = character.backups or { list = {}, packs = {}, lastPack = 0 }
	return character.backups
end

function Backups.List()
	return Mine().list
end

-- every spec has its own bars
local function PartKey(kind)
	return kind == Kinds.Bars and 'bars' .. (PlayerUtil.GetCurrentSpecID() or 0) or kind.key
end

-- a backup only has the numbers, most of them share the same packs
local function Store(data)
	local mine = Mine()
	mine.lastPack = mine.lastPack + 1
	mine.packs[mine.lastPack] = ExportImport.Pack(data)
	return mine.lastPack
end

local function Unpack(pack)
	unpacked[pack] = unpacked[pack] or ExportImport.Unpack(Mine().packs[pack])
	return unpacked[pack]
end

local function DropUnused()
	local used, packs = {}, Mine().packs
	for _, backup in ipairs(Backups.List()) do
		for _, pack in pairs(backup.parts) do used[pack] = true end
	end
	for pack in pairs(packs) do
		if not used[pack] then packs[pack] = nil end
	end
end

function Backups.Forget()
	wipe(unpacked)
	now = nil
end

-- bars can't change on a spec you aren't on, so the first time you're back it's still what it was
local function FillBars()
	local key = PartKey(Kinds.Bars)
	local pack
	for _, backup in ipairs(Backups.List()) do
		if not backup.parts[key] then
			pack = pack or Store(Kinds.Bars.Read())
			backup.parts[key] = pack
		end
	end
end

local function ReadNow()
	FillBars()
	now = {}
	for _, kind in ipairs(Kinds) do now[kind.key] = kind.Read() end
end

local function IsUnchanged(kind, pack)
	local saved = Unpack(pack)
	return #kind.Compare(saved, now[kind.key]) == 0 and #kind.Compare(now[kind.key], saved) == 0
end

-- what didn't change is the same pack as in the last one, so comparing two of them is easy
local function PackNow()
	local last = Backups.List()[1]
	local parts = {}
	for _, kind in ipairs(Kinds) do
		local key = PartKey(kind)
		local pack = last and last.parts[key]
		parts[key] = pack and IsUnchanged(kind, pack) and pack or Store(now[kind.key])
	end
	return parts
end

-- one comes in, so it's never more than one too many
local function RemoveOldest(type)
	local list, count = Backups.List(), 0
	for index, backup in ipairs(list) do
		if backup.type == type then count = count + 1 end
		if count > KEEP[type] then
			table.remove(list, index)
			return
		end
	end
end

local function Add(type, parts)
	table.insert(Backups.List(), 1, { type = type, time = time(), parts = parts })
	if KEEP[type] then RemoveOldest(type) end
	DropUnused()
end

function Backups.Take(type)
	ReadNow()
	Add(type, PackNow())
end

local function IsSameAs(backup, parts)
	for key, pack in pairs(parts) do
		if backup.parts[key] ~= pack then return false end
	end
	return true
end

local function AddIfChanged(type, parts, last)
	if not last or not IsSameAs(last, parts) then Add(type, parts) end
end

function Backups.Delete(backup)
	tDeleteItem(Backups.List(), backup)
	DropUnused()
end

-- by kind, what isn't the same as what you have now
function Backups.Changes(backup)
	if not now then ReadNow() end
	local changes = {}
	for _, kind in ipairs(Kinds) do changes[kind.key] = kind.Compare(Unpack(backup.parts[PartKey(kind)]), now[kind.key]) end
	return changes
end

-- how many couldn't come back, and if it takes a reload
function Backups.Restore(backup, wanted)
	local picked = tFilter(Kinds, function(kind) return wanted[kind.key] end, true)
	-- now, saving what you have can push this one off the list
	local saved = {}
	for index, kind in ipairs(picked) do saved[index] = Unpack(backup.parts[PartKey(kind)]) end
	Backups.Take('restore')

	local missed, needsReload = 0, false
	for index, kind in ipairs(picked) do
		missed = missed + kind.Restore(saved[index], wanted[kind.key])
		needsReload = needsReload or kind.needsReload
	end
	return missed, needsReload
end

function Backups.Text(backup)
	local lines = { BUI.db.keys.char .. ', ' .. date('%Y-%m-%d %H:%M', backup.time) }
	for _, kind in ipairs(Kinds) do
		table.insert(lines, '\n== ' .. kind.name .. ' ==')
		kind.Write(Unpack(backup.parts[PartKey(kind)]), lines)
	end
	return table.concat(lines, '\n')
end

local function LastWeekly()
	return FindValueInTableIf(Backups.List(), function(backup) return backup.type == 'weekly' end)
end

local function TakeDue()
	local mine, settings = Mine(), BUI.db.global.backups
	local today = date('%Y-%m-%d')
	local isNewWeek = settings.weekly and time() >= (mine.nextWeek or 0)
	local isNewDay = settings.daily and mine.day ~= today
	if not isNewWeek and not isNewDay then return end

	ReadNow()
	local parts = PackNow()
	if isNewWeek then
		mine.nextWeek = time() + C_DateAndTime.GetSecondsUntilWeeklyReset()
		AddIfChanged('weekly', parts, LastWeekly())
	end
	if isNewDay then
		mine.day = today
		AddIfChanged('daily', parts, Backups.List()[1])
	end
	Backups.Forget()
end

BUI.Events:Register('PLAYER_ENTERING_WORLD', 'Backups', function()
	-- it can stutter for a moment, not in the middle of a key
	if IsInInstance() then return end
	C_Timer.After(LOGIN_WAIT, function() BUI.Events:AfterCombat(TakeDue, 'Backups.TakeDue') end)
end)
BUI.Events:OnTalentBurst('Backups', function() BUI.Events:AfterCombat(FillBars, 'Backups.FillBars') end)
