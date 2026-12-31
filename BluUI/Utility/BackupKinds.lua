local _, BUI = ...

local ExportImport, ImportParts = BUI.ExportImport, BUI.ImportParts

local SLOTS = 180
local SLOTS_PER_PAGE = 12
local PAGE_NAMES = { [2] = 'Page 2', [7] = 'Form 1', [8] = 'Form 2', [9] = 'Form 3', [10] = 'Form 4', [11] = 'Skyriding' }
-- what the mount journal calls "any favorite"
local RANDOM_MOUNT = 268435455

local MODIFIERS = { '', 'SHIFT-', 'CTRL-', 'CTRL-SHIFT-', 'ALT-', 'ALT-SHIFT-', 'ALT-CTRL-', 'ALT-CTRL-SHIFT-' }
local KEYS = [[
	A B C D E F G H I J K L M N O P Q R S T U V W X Y Z 0 1 2 3 4 5 6 7 8 9
	F1 F2 F3 F4 F5 F6 F7 F8 F9 F10 F11 F12 F13 F14 F15 F16 F17 F18 F19 F20 F21 F22 F23 F24
	BUTTON1 BUTTON2 BUTTON3 BUTTON4 BUTTON5 BUTTON6 BUTTON7 BUTTON8 BUTTON9 BUTTON10 BUTTON11 BUTTON12
	BUTTON13 BUTTON14 BUTTON15 BUTTON16 MOUSEWHEELUP MOUSEWHEELDOWN
	NUMPAD0 NUMPAD1 NUMPAD2 NUMPAD3 NUMPAD4 NUMPAD5 NUMPAD6 NUMPAD7 NUMPAD8 NUMPAD9
	NUMPADPLUS NUMPADMINUS NUMPADMULTIPLY NUMPADDIVIDE NUMPADDECIMAL NUMPADENTER NUMLOCK
	- = [ ] \ ; ' , . / ` SPACE TAB ENTER ESCAPE BACKSPACE CAPSLOCK
	INSERT DELETE HOME END PAGEUP PAGEDOWN UP DOWN LEFT RIGHT SCROLLLOCK PAUSE PRINTSCREEN
]]

-- everything that isn't the same, by name
local function Compare(saved, now, NameOf, keepsNew)
	local changes = {}
	for key, value in pairs(saved) do
		if not ImportParts.IsSame(value, now[key]) then table.insert(changes, { key = key, name = NameOf(key, value) }) end
	end
	for key, value in pairs(now) do
		if saved[key] == nil and not keepsNew then table.insert(changes, { key = key, name = NameOf(key, value) }) end
	end
	table.sort(changes, function(first, second) return first.name < second.name end)
	return changes
end

local function SortedKeys(list)
	local keys = GetKeysArray(list)
	table.sort(keys)
	return keys
end

local function OwnName(_, saved)
	return saved.name
end

-- two macros can have the same name, so they get a number
local function EachMacro(Visit)
	local shared, mine = GetNumMacros()
	local seen = {}
	local function VisitRange(owner, first, count)
		for index = first, first + count - 1 do
			local name = GetMacroInfo(index)
			local key = owner .. name
			seen[key] = (seen[key] or 0) + 1
			Visit(owner .. seen[key] .. ':' .. name, index)
		end
	end
	VisitRange('all', 1, shared)
	VisitRange('mine', Constants.MacroConsts.MAX_ACCOUNT_MACROS + 1, mine)
end

local function MacroIndexes()
	local indexes = {}
	EachMacro(function(key, index) indexes[key] = index end)
	return indexes
end

local Macros = { key = 'macros', name = 'Macros', one = 'macro', many = 'macros' }

function Macros.Read()
	local macros = {}
	EachMacro(function(key, index)
		local name, _, body = GetMacroInfo(index)
		-- the other one gives the icon it shows right now
		macros[key] = { name = name, icon = C_Macro.GetSelectedMacroIcon(index), body = body, isMine = index > Constants.MacroConsts.MAX_ACCOUNT_MACROS }
	end)
	return macros
end

-- a macro you made later stays, nobody wants those deleted
function Macros.Compare(saved, now)
	return Compare(saved, now, OwnName, true)
end

local function HasMacroRoom(isMine)
	local limits = Constants.MacroConsts
	local shared, mine = GetNumMacros()
	if isMine then return mine < limits.MAX_CHARACTER_MACROS end
	return shared < limits.MAX_ACCOUNT_MACROS
end

function Macros.Restore(saved, changes)
	local missed = 0
	for _, change in ipairs(changes) do
		local macro = saved[change.key]
		-- looked up every time, a new one moves the rest
		local index = MacroIndexes()[change.key]
		if index then
			EditMacro(index, macro.name, macro.icon, macro.body)
		elseif HasMacroRoom(macro.isMine) then
			CreateMacro(macro.name, macro.icon, macro.body, macro.isMine)
		else
			missed = missed + 1
		end
	end
	return missed
end

function Macros.Write(saved, lines)
	for _, key in ipairs(SortedKeys(saved)) do
		local macro = saved[key]
		table.insert(lines, macro.name .. (macro.isMine and ' (this character)' or ''))
		table.insert(lines, macro.body)
		table.insert(lines, '')
	end
end

local Keybinds = { key = 'keybinds', name = 'Keybinds', one = 'keybind', many = 'keybinds' }

local function KeysOf(command)
	local keys = { GetBindingKey(command, nil, C_KeyBindings.GetBindingContextForAction(command)) }
	table.sort(keys)
	return table.concat(keys, ' ')
end

function Keybinds.Read()
	local commands = {}
	for index = 1, GetNumBindings() do commands[GetBinding(index)] = true end
	-- other addons bind clicks that aren't in the menu, asking every key is the only way to find those
	for key in KEYS:gmatch('%S+') do
		for _, modifier in ipairs(MODIFIERS) do commands[GetBindingAction(modifier .. key)] = true end
	end
	commands[''] = nil

	local binds = {}
	for command in pairs(commands) do
		local keys = KeysOf(command)
		if keys ~= '' then binds[command] = keys end
	end
	return binds
end

function Keybinds.Compare(saved, now)
	return Compare(saved, now, function(command) return GetBindingName(command) end)
end

local function Bind(command, keys, isBound)
	local context = C_KeyBindings.GetBindingContextForAction(command)
	for key in keys:gmatch('%S+') do SetBinding(key, isBound and command or nil, context) end
end

function Keybinds.Restore(saved, changes)
	-- all of them off first, two could have swapped keys
	for _, change in ipairs(changes) do Bind(change.key, KeysOf(change.key), false) end
	for _, change in ipairs(changes) do Bind(change.key, saved[change.key] or '', true) end
	SaveBindings(GetCurrentBindingSet())
	return 0
end

function Keybinds.Write(saved, lines)
	for _, command in ipairs(SortedKeys(saved)) do table.insert(lines, GetBindingName(command) .. ': ' .. saved[command]) end
end

local Bars = { key = 'bars', name = 'Action bars', one = 'bar slot', many = 'bar slots' }

local function SlotName(slot)
	local page = math.ceil(slot / SLOTS_PER_PAGE)
	local bar = tIndexOf(BUI.ActionBars.PAGE_FOR_BAR, page)
	return (bar and 'Bar ' .. bar or PAGE_NAMES[page] or 'Page ' .. page) .. ', slot ' .. (slot - 1) % SLOTS_PER_PAGE + 1
end

function Bars.Read()
	local macroKeys = {}
	EachMacro(function(key, index) macroKeys[index] = key end)

	local slots = {}
	for slot = 1, SLOTS do
		local kind, id = GetActionInfo(slot)
		if kind == 'macro' then
			id = macroKeys[BUI.Tools.MacroOnSlot(slot, id)]
		elseif kind == 'spell' then
			id = BUI.Tools.GetBaseSpell(id)
		end
		if kind then slots[slot] = kind .. ':' .. tostring(id) end
	end
	return slots
end

function Bars.Compare(saved, now)
	local changes = Compare(saved, now, SlotName)
	table.sort(changes, function(first, second) return first.key < second.key end)
	return changes
end

local function PickUpFlyout(flyoutID)
	for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
		local book = C_SpellBook.GetSpellBookSkillLineInfo(line)
		for index = book.itemIndexOffset + 1, book.itemIndexOffset + book.numSpellBookItems do
			local item = C_SpellBook.GetSpellBookItemInfo(index, Enum.SpellBookSpellBank.Player)
			if item.itemType == Enum.SpellBookItemType.Flyout and item.actionID == flyoutID then
				C_SpellBook.PickupSpellBookItem(index, Enum.SpellBookSpellBank.Player)
				return
			end
		end
	end
end

local PICK_UP = {
	spell = function(id) C_Spell.PickupSpell(tonumber(id)) end,
	flyout = function(id) PickUpFlyout(tonumber(id)) end,
	summonpet = function(id) C_PetJournal.PickupPet(id) end,
	outfit = function(id) C_TransmogOutfitInfo.PickupOutfit(tonumber(id)) end,
	item = function(id)
		C_Item.PickupItem(tonumber(id))
		-- toys aren't in your bags
		if not GetCursorInfo() then C_ToyBox.PickupToyBoxItem(tonumber(id)) end
	end,
	macro = function(key)
		local index = MacroIndexes()[key]
		if index then PickupMacro(index) end
	end,
	equipmentset = function(name)
		local setID = C_EquipmentSet.GetEquipmentSetID(name)
		if setID then C_EquipmentSet.PickupEquipmentSet(setID) end
	end,
	summonmount = function(id)
		local mountID = tonumber(id)
		if mountID == RANDOM_MOUNT then
			C_MountJournal.Pickup(0)
		else
			C_Spell.PickupSpell((select(2, C_MountJournal.GetMountInfoByID(mountID))))
		end
	end,
}

-- false when you don't have it anymore, the slot stays how it is then
local function FillSlot(slot, action)
	ClearCursor()
	if not action then
		PickupAction(slot)
		ClearCursor()
		return true
	end

	local kind, id = action:match('^(%a+):(.*)$')
	local PickUp = PICK_UP[kind]
	if PickUp then PickUp(id) end
	if not GetCursorInfo() then return false end
	PlaceAction(slot)
	-- what was on there is on the cursor now
	ClearCursor()
	return true
end

function Bars.Restore(saved, changes)
	local missed = 0
	for _, change in ipairs(changes) do
		if not FillSlot(change.key, saved[change.key]) then missed = missed + 1 end
	end
	return missed
end

local function ActionName(action)
	local kind, id = action:match('^(%a+):(.*)$')
	if kind == 'spell' then return C_Spell.GetSpellName(tonumber(id)) or action end
	if kind == 'item' then return C_Item.GetItemNameByID(tonumber(id)) or action end
	if kind == 'macro' then return 'macro ' .. id:gsub('^%a+%d+:', '') end
	return action
end

function Bars.Write(saved, lines)
	for _, slot in ipairs(SortedKeys(saved)) do table.insert(lines, SlotName(slot) .. ': ' .. ActionName(saved[slot])) end
end

local EditMode = { key = 'editMode', name = 'Edit Mode', one = 'Edit Mode layout', many = 'Edit Mode layouts', needsReload = true }

local function LayoutKey(layout)
	return layout.layoutType .. ':' .. layout.layoutName
end

function EditMode.Read()
	local layouts = {}
	for _, layout in ipairs(C_EditMode.GetLayouts().layouts) do layouts[LayoutKey(layout)] = layout end
	return layouts
end

function EditMode.Compare(saved, now)
	return Compare(saved, now, function(_, layout) return layout.layoutName end, true)
end

local function CountLayouts(layouts, layoutType)
	return #tFilter(layouts, function(layout) return layout.layoutType == layoutType end, true)
end

-- the game wants them in order, account ones before the ones of this character
local function AddLayout(info, layout)
	local index = 1
	while info.layouts[index] and info.layouts[index].layoutType <= layout.layoutType do index = index + 1 end
	table.insert(info.layouts, index, layout)
	C_EditMode.SaveLayouts(info)
	C_EditMode.OnLayoutAdded(index, false, false)
end

function EditMode.Restore(saved, changes)
	local missed = 0
	for _, change in ipairs(changes) do
		local layout = saved[change.key]
		local info = BUI.CDM.EditModeLock.ReadLayouts()
		local index = FindInTableIf(info.layouts, function(other) return LayoutKey(other) == change.key end)
		if index then
			info.layouts[index] = layout
			C_EditMode.SaveLayouts(info)
		elseif CountLayouts(info.layouts, layout.layoutType) < Constants.EditModeConsts.EditModeMaxLayoutsPerType then
			AddLayout(info, layout)
		else
			missed = missed + 1
		end
	end
	return missed
end

function EditMode.Write(saved, lines)
	for _, key in ipairs(SortedKeys(saved)) do
		table.insert(lines, saved[key].layoutName .. ', for the import in Edit Mode:')
		table.insert(lines, C_EditMode.ConvertLayoutInfoToString(saved[key]))
	end
end

local OurSettings = { key = 'settings', name = 'BluUI settings', one = 'BluUI setting', many = 'BluUI settings', needsReload = true }

function OurSettings.Read()
	return ExportImport.CollectSettings(BUI.db:GetCurrentProfile())
end

function OurSettings.Compare(saved, now)
	local changes = {}
	local name = saved._profileName
	local profile = now
	if name ~= now._profileName then
		profile = BUI.db.profiles[name] or {}
		changes[1] = { name = 'Profile ' .. name }
	end
	for _, part in ipairs(ImportParts.Compare(saved, profile)) do tAppendAll(changes, part.changed) end
	return changes
end

function OurSettings.Restore(saved, changes)
	local sections = {}
	for _, change in ipairs(changes) do table.insert(sections, change.key) end
	ExportImport.LoadProfile(saved._profileName, saved, sections)
	ExportImport.RefreshAllModules()
	return 0
end

function OurSettings.Write(saved, lines)
	table.insert(lines, 'For the import on Profiles > Export and import:')
	table.insert(lines, ExportImport.PackSettings(saved))
end

-- in the order they come back, the bars need their macros
BUI.BackupKinds = { Macros, Keybinds, Bars, EditMode, OurSettings, Bars = Bars, Keybinds = Keybinds }
