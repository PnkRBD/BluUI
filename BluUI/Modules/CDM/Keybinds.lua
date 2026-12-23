local _, BUI = ...

local CDM = BUI.CDM
local Tools = BUI.Tools
local Pixel = BUI.Pixel
local Events = BUI.Events
local FrameData = CDM.FrameData

local HasAction = HasAction
local GetActionInfo = GetActionInfo
local GetBindingKey = GetBindingKey
local GetItemSpell = C_Item.GetItemSpell
local GetOverrideSpell = C_Spell.GetOverrideSpell

local PAGE_SIZE = 12
local SLOT_COUNT = 192

-- page 1 and the pages forms and stances flip the main bar to
local MAIN_BAR_PAGES = { 1, 7, 8, 9, 10, 11 }

local BAR_COMMANDS = {
	[3] = 'MULTIACTIONBAR3BUTTON',
	[4] = 'MULTIACTIONBAR4BUTTON',
	[5] = 'MULTIACTIONBAR2BUTTON',
	[6] = 'MULTIACTIONBAR1BUTTON',
	[13] = 'MULTIACTIONBAR5BUTTON',
	[14] = 'MULTIACTIONBAR6BUTTON',
	[15] = 'MULTIACTIONBAR7BUTTON',
	[16] = 'MULTIACTIONBAR8BUTTON',
}

local MACRO_CASTS = { cast = true, use = true, castsequence = true }

local MAPPING_EVENTS = {
	'ACTIONBAR_SLOT_CHANGED', 'ACTIONBAR_PAGE_CHANGED', 'UPDATE_BONUS_ACTIONBAR', 'UPDATE_OVERRIDE_ACTIONBAR',
	'UPDATE_VEHICLE_ACTIONBAR', 'UPDATE_BINDINGS', 'EDIT_MODE_LAYOUTS_UPDATED',
}

-- the page isn't always there yet when these fire, look again a bit later
local RETRY_EVENTS = { UPDATE_OVERRIDE_ACTIONBAR = true, UPDATE_VEHICLE_ACTIONBAR = true }

local active = false
local generation = 0
local pending = {}
local changedSlots = {}
local seenActions = {}
local seenBonusPages = {}

-- slot to button number, nil until someone asks
local mainBar

-- spell or item id to its bind, false when there is none
local binds = {}
local rawKeys = {}
local macroNames, itemSlots
local macroSpells, macroItems = {}, {}
local macroSlots, slotsWithItems = {}, {}

local function OverridePage()
	if HasOverrideActionBar() then return GetOverrideBarIndex() end
	if HasVehicleActionBar() then return GetVehicleBarIndex() end
	if HasTempShapeshiftActionBar() then return GetTempShapeshiftBarIndex() end
end

local function LivePage()
	local page = OverridePage()
	if page then return page end
	page = GetActionBarPage()
	return page > 1 and page or nil
end

local function MainBarPages()
	local settings = BUI.ActionBars.GetBarSettings(1)
	return not settings or not settings.enabled or settings.pagingEnabled == true
end

local function AddPage(slots, page)
	for button = 1, PAGE_SIZE do slots[(page - 1) * PAGE_SIZE + button] = button end
end

local function BuildMainBar()
	mainBar = { slots = {}, pages = MainBarPages() }
	if not mainBar.pages then return AddPage(mainBar.slots, 1) end

	mainBar.livePage = LivePage()
	for _, page in ipairs(MAIN_BAR_PAGES) do AddPage(mainBar.slots, page) end
	if mainBar.livePage then AddPage(mainBar.slots, mainBar.livePage) end
end

local function MainBarMoved()
	if not mainBar then return false end
	local pages = MainBarPages()
	return pages ~= mainBar.pages or (pages and LivePage() ~= mainBar.livePage)
end

local function RawKey(slot)
	if not mainBar then BuildMainBar() end
	local button = mainBar.slots[slot]
	if button then return GetBindingKey('ACTIONBUTTON' .. button) end

	local command = BAR_COMMANDS[math.ceil(slot / PAGE_SIZE)]
	if command then return GetBindingKey(command .. (slot - 1) % PAGE_SIZE + 1) end
end

local function SlotBind(slot)
	local key = RawKey(slot)
	return key and { text = BUI.Keybinds.Format(key), key = key, slot = slot }
end

local function ShortestBind(slots)
	local shortest
	for _, slot in ipairs(slots) do
		local bind = SlotBind(slot)
		if bind and (not shortest or #bind.text < #shortest.text) then shortest = bind end
	end
	return shortest
end

-- the bars can hold the spell itself, its base or what it turned into
local function SpellVariants(spellID)
	local variants = { spellID }
	tInsertUnique(variants, Tools.GetBaseSpell(spellID))
	tInsertUnique(variants, Tools.GetOverrideSpell(spellID))
	return variants
end

local function ForgetMacros()
	macroNames = nil
	wipe(macroSpells)
	wipe(macroItems)
	wipe(macroSlots)
end

local function ForgetItems()
	itemSlots = nil
	wipe(slotsWithItems)
end

local function BindsChanged()
	wipe(rawKeys)
	generation = generation + 1
end

local function ForgetBinds()
	wipe(binds)
	ForgetMacros()
	BindsChanged()
end

local function ForgetEverything()
	ForgetBinds()
	ForgetItems()
	mainBar = nil
end

local function ForgetSpell(spellID)
	for _, variant in ipairs(SpellVariants(spellID)) do binds[variant] = nil end
end

local function SlotAction(slot)
	if HasAction(slot) then return GetActionInfo(slot) end
end

local function ActionChanged(slot, kind, id)
	local seen = GetOrCreateTableEntry(seenActions, slot)
	local override = kind == 'spell' and id and GetOverrideSpell(id) or false
	kind, id = kind or false, id or false
	if seen.kind == kind and seen.id == id and seen.override == override then return false end
	seen.kind, seen.id, seen.override = kind, id, override
	return true
end

local function ForgetSlot(slot)
	for id, bind in pairs(binds) do
		if bind and bind.slot == slot then binds[id] = nil end
	end
	if macroSlots[slot] then ForgetMacros() end
end

local function ForgetAction(kind, id)
	if kind == 'spell' then return ForgetSpell(id) end
	binds[id] = nil
	local _, spellID = GetItemSpell(id)
	if spellID then ForgetSpell(spellID) end
end

-- false when it takes a full rebuild, a macro can be anything
local function ForgetChangedSlots()
	if MainBarMoved() then return false end

	local boundChanged = false
	for slot in pairs(changedSlots) do
		local kind, id = SlotAction(slot)
		if ActionChanged(slot, kind, id) then
			if slotsWithItems[slot] or kind == 'item' then ForgetItems() end
			if RawKey(slot) then
				boundChanged = true
				ForgetSlot(slot)
				if kind and not ((kind == 'spell' or kind == 'item') and id) then return false end
				if kind then ForgetAction(kind, id) end
			end
		end
	end
	if not boundChanged then return true end

	for id, bind in pairs(binds) do
		if not bind then binds[id] = nil end
	end
	BindsChanged()
	return true
end

local function RememberSpell(known, spellID, bind)
	for _, variant in ipairs(SpellVariants(spellID)) do known[variant] = known[variant] or bind end
end

local function RememberName(name, bind)
	name = name:lower()
	macroNames[name] = macroNames[name] or bind
end

local function RememberMacroSpell(spellID, bind)
	RememberSpell(macroSpells, spellID, bind)
	local name = C_Spell.GetSpellName(spellID)
	if name then RememberName(name, bind) end
end

local function MacroSpells(body)
	local names = {}
	for line in body:gmatch('[^\r\n]+') do
		local command, spells = line:match('^/(%S+)%s+(.+)$')
		if command and MACRO_CASTS[command:lower()] then
			spells = spells:gsub('^reset=%S+%s*', ''):gsub('%[.-%]', ''):gsub('!+', '')
			for part in spells:gmatch('[^;,]+') do
				local name = strtrim(part)
				if name ~= '' then names[#names + 1] = name end
			end
		end
	end
	return names
end

local function SpellFromName(name)
	local spellID = tonumber(name)
	if spellID then return C_Spell.DoesSpellExist(spellID) and spellID or nil end
	return C_Spell.GetSpellIDForSpellIdentifier(name)
end

local function MacroIndex(slot, actionID)
	local name = GetActionText(slot)
	local index = name and GetMacroIndexByName(name) or 0
	if index > 0 then return index end
	return GetMacroInfo(actionID) and actionID
end

local function ReadMacro(slot, actionID)
	local bind = SlotBind(slot)
	if not bind then return end
	macroSlots[slot] = true
	local index = MacroIndex(slot, actionID)
	if not index then return end

	local spellID = GetMacroSpell(index)
	if spellID then RememberMacroSpell(spellID, bind) end
	local _, itemLink = GetMacroItem(index)
	local itemID = itemLink and C_Item.GetItemInfoInstant(itemLink)
	if itemID then macroItems[itemID] = macroItems[itemID] or bind end

	for _, name in ipairs(MacroSpells(GetMacroBody(index) or '')) do
		RememberName(name, bind)
		local namedID = SpellFromName(name)
		if namedID and not macroSpells[namedID] then RememberMacroSpell(namedID, bind) end
	end
end

local function ReadMacros()
	if macroNames then return end
	macroNames = {}
	for slot = 1, SLOT_COUNT do
		local kind, id = SlotAction(slot)
		if kind == 'macro' and id then ReadMacro(slot, id) end
	end
end

local function SlotsWithItem(itemID)
	if itemSlots then return itemSlots[itemID] or {} end
	itemSlots = {}
	for slot = 1, SLOT_COUNT do
		local kind, id = SlotAction(slot)
		if kind == 'item' and id then
			table.insert(GetOrCreateTableEntry(itemSlots, id), slot)
			slotsWithItems[slot] = true
		end
	end
	return itemSlots[itemID] or {}
end

local function FindSpellBind(spellID)
	local variants = SpellVariants(spellID)
	for _, variant in ipairs(variants) do
		local bind = ShortestBind(C_ActionBar.FindSpellActionButtons(variant) or {})
		if bind then
			RememberSpell(binds, spellID, bind)
			return bind
		end
	end

	ReadMacros()
	if macroSpells[spellID] then return macroSpells[spellID] end
	for _, variant in ipairs(variants) do
		local name = C_Spell.GetSpellName(variant)
		local bind = name and macroNames[name:lower()]
		if bind then
			RememberSpell(binds, spellID, bind)
			return bind
		end
	end
end

local function SpellBind(spellID)
	if binds[spellID] == nil then binds[spellID] = FindSpellBind(spellID) or false end
	return binds[spellID]
end

local function FindItemBind(itemID)
	local _, spellID = GetItemSpell(itemID)
	local bind = spellID and SpellBind(spellID)
	if bind then return bind end

	ReadMacros()
	return macroItems[itemID] or ShortestBind(SlotsWithItem(itemID))
end

local function ItemBind(itemID)
	if binds[itemID] == nil then binds[itemID] = FindItemBind(itemID) or false end
	return binds[itemID]
end

local function IconIDs(icon)
	local frameData = FrameData[icon]
	local customID = frameData.customSpellID
	local itemID = frameData.isItemByPrefix and (frameData.itemID or customID) or nil
	local spellID, overrideID = CDM.CooldownSpellIDs(icon.cooldownInfo)
	return itemID, customID, overrideID, spellID
end

local function BindFor(itemID, customID, overrideID, spellID)
	if itemID then return ItemBind(itemID) end
	if customID then return SpellBind(customID) end
	return overrideID and SpellBind(overrideID) or spellID and SpellBind(spellID)
end

local function StyleText(text, icon, settings)
	local color, point = settings.keybindColor, settings.keybindAnchor
	text:ClearAllPoints()
	text:SetPoint(point, icon, point, Pixel.Scale(settings.keybindOffsetX), Pixel.Scale(settings.keybindOffsetY))
	text:SetTextColor(color[1], color[2], color[3], color[4])
	Pixel.ApplyFont(text, settings.keybindFontSize, BUI.GetFontByName(settings.keybindFont), BUI.GetFontOutline())
	text:SetShadowOffset(0, 0)
end

local function CreateText(icon, settings)
	local overlay = CreateFrame('Frame', nil, icon)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(icon:GetFrameLevel() + 20)

	local text = overlay:CreateFontString(nil, 'OVERLAY', 'NumberFontNormalSmall')
	text:SetDrawLayer('OVERLAY', 7)
	StyleText(text, icon, settings)
	return text
end

local function HideText(frameData)
	if frameData.keybindText then frameData.keybindText:Hide() end
end

local function UpdateText(icon, settings)
	local frameData = FrameData[icon]
	local itemID, customID, overrideID, spellID = IconIDs(icon)
	if frameData.keybindGeneration == generation and frameData.keybindItemID == itemID and frameData.keybindCustomID == customID
		and frameData.keybindOverrideID == overrideID and frameData.keybindSpellID == spellID then
		return
	end
	frameData.keybindGeneration = generation
	frameData.keybindItemID, frameData.keybindCustomID = itemID, customID
	frameData.keybindOverrideID, frameData.keybindSpellID = overrideID, spellID

	local bind = BindFor(itemID, customID, overrideID, spellID)
	if not bind then return HideText(frameData) end
	frameData.keybindText = frameData.keybindText or CreateText(icon, settings)
	frameData.keybindText:SetText(bind.text)
	frameData.keybindText:Show()
end

local function ShowsKeybinds(viewerKey)
	local settings = CDM.GetSettings(viewerKey)
	return CDM.IsViewerEnabled(viewerKey) and settings.showKeybinds
end

local function UpdateViewer(viewerKey)
	local shown, settings = ShowsKeybinds(viewerKey), CDM.GetSettings(viewerKey)
	local icons, count = CDM.GetTrackedIcons(viewerKey)
	for index = 1, count do
		local icon = icons[index]
		if shown then
			UpdateText(icon, settings)
		else
			HideText(FrameData[icon])
			FrameData[icon].keybindGeneration = nil
		end
	end
end

local function AnyViewerShowsKeybinds()
	for _, viewerKey in ipairs(CDM.VIEWER_KEYS) do
		if ShowsKeybinds(viewerKey) then return true end
	end
	return false
end

local Keybinds = {}
CDM.Keybinds = Keybinds

function Keybinds.Apply()
	if not active or not AnyViewerShowsKeybinds() then return end
	for _, viewerKey in ipairs(CDM.VIEWER_KEYS) do UpdateViewer(viewerKey) end
end

local function NoteChangedSlots()
	for slot in pairs(changedSlots) do ActionChanged(slot, SlotAction(slot)) end
end

local QueueRebuild = BUI.Dispatcher.New(function()
	if not pending.full and next(changedSlots) and not ForgetChangedSlots() then pending.full = true end
	if pending.full then
		NoteChangedSlots()
		ForgetEverything()
	elseif pending.bindings then
		ForgetBinds()
	end
	wipe(changedSlots)
	Keybinds.Apply()

	local retry = pending.retry
	wipe(pending)
	if retry then
		C_Timer.After(0.1, function()
			pending.full = true
			Keybinds.ScheduleRebuild()
		end)
	end
end)

function Keybinds.ScheduleRebuild()
	if active then QueueRebuild() end
end

local function BonusPageIsNew()
	if not C_ActionBar.HasBonusActionBar() then return false end
	local page = C_ActionBar.GetBonusBarIndex()
	if seenBonusPages[page] then return false end
	seenBonusPages[page] = true
	return true
end

local function OnMappingEvent(event, slot)
	if event == 'UPDATE_BONUS_ACTIONBAR' and not BonusPageIsNew() then return end

	if event == 'UPDATE_BINDINGS' then
		pending.bindings = true
	elseif event == 'ACTIONBAR_SLOT_CHANGED' and slot and slot > 0 then
		changedSlots[slot] = true
	else
		pending.full = true
	end
	pending.retry = pending.retry or RETRY_EVENTS[event]
	Keybinds.ScheduleRebuild()
end

function Keybinds.UpdateConsumerState()
	local wanted = AnyViewerShowsKeybinds() or BUI.GetDB().cdm.pressHighlight.enabled
	if wanted == active then return end
	active = wanted
	if not active then
		Events:UnregisterAll('CDM.Keybinds')
		wipe(seenActions)
		return
	end

	for _, event in ipairs(MAPPING_EVENTS) do Events:Register(event, 'CDM.Keybinds', OnMappingEvent) end
	pending.full = true
	Keybinds.ScheduleRebuild()
end

function Keybinds.RefreshViewer(viewerKey)
	UpdateViewer(viewerKey)
	Keybinds.UpdateConsumerState()
end

function Keybinds.StyleViewer(viewerKey)
	local settings = CDM.GetSettings(viewerKey)
	local icons, count = CDM.GetTrackedIcons(viewerKey)
	for index = 1, count do
		local text = FrameData[icons[index]].keybindText
		if text then StyleText(text, icons[index], settings) end
	end
end

-- goes up whenever a key could have moved
function Keybinds.GetGeneration()
	return generation
end

local function AddKeys(keys, slots)
	for _, slot in ipairs(slots) do
		local key = RawKey(slot)
		if key then tInsertUnique(keys, key) end
	end
end

-- every key that presses this icon, not just the one we print on it
function Keybinds.KeysForIcon(icon)
	local itemID, customID, overrideID, spellID = IconIDs(icon)
	local id = itemID or customID or spellID or overrideID
	if not id then return {} end
	if rawKeys[id] then return rawKeys[id] end

	local keys = {}
	rawKeys[id] = keys
	if itemID then
		AddKeys(keys, SlotsWithItem(itemID))
		return keys
	end

	for _, variant in ipairs(SpellVariants(id)) do AddKeys(keys, C_ActionBar.FindSpellActionButtons(variant) or {}) end
	local bind = not keys[1] and BindFor(nil, customID, overrideID, spellID)
	if bind then keys[1] = bind.key end
	return keys
end

Events:Register('PLAYER_ENTERING_WORLD', 'CDM.Keybinds.EnterWorld', function()
	if not CDM.state.initialized then return end
	Keybinds.UpdateConsumerState()
	if not active then return end
	pending.full = true
	pending.retry = true
	Keybinds.ScheduleRebuild()
end)
