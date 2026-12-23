local _, BUI = ...

local IconEngine = {}
BUI.IconEngine = IconEngine

local Events = BUI.Events
local Tools = BUI.Tools
local IsSecret = Tools.IsSecretValue
local GetTime = GetTime
local IsEquippedItem = C_Item.IsEquippedItem
local GetSpellCooldownDuration = C_Spell.GetSpellCooldownDuration

local TRINKET_SLOTS = { INVSLOT_TRINKET1, INVSLOT_TRINKET2 }
IconEngine.TRINKET_SLOTS = TRINKET_SLOTS

-- anything shorter is the global cooldown
local SHORTEST_COOLDOWN = 1.5
local SHORTEST_TRINKET_COOLDOWN = 1.6

-- healthstones, no icon when you don't have one
local HIDE_WHEN_EMPTY = { [5512] = true, [224464] = true }

local ITEM_EVENTS = {
	'SPELL_UPDATE_COOLDOWN', 'BAG_UPDATE_COOLDOWN', 'BAG_UPDATE_DELAYED', 'PLAYER_REGEN_DISABLED',
	'PLAYER_REGEN_ENABLED', 'ENCOUNTER_END', 'CHALLENGE_MODE_START',
}

-- the CDM code fills these in, it loads after us
local ItemForSpell

function IconEngine.SetBagResolver(resolver)
	ItemForSpell = resolver
end

function IconEngine.SetRacialSlotResolver(resolver)
	IconEngine.ResolveRacialSlot = resolver
end

-- the saved lists hold plain ids and strings like these
function IconEngine.TrinketEntry(slot) return 'trinket:' .. slot end
function IconEngine.RacialEntry(slot) return 'racial:' .. slot end
function IconEngine.ItemEntry(itemID) return 'item:' .. itemID end
function IconEngine.SpellEntry(spellID) return 'spell:' .. spellID end
function IconEngine.CustomKey(id) return 'custom:' .. id end

local function NumberIn(value, pattern)
	return type(value) == 'string' and tonumber(value:match(pattern)) or nil
end

function IconEngine.GetTrinketSlotNumber(value) return NumberIn(value, '^trinket:(%d)$') end
function IconEngine.GetRacialSlotNumber(value) return NumberIn(value, '^racial:(%d)$') end
function IconEngine.GetItemEntryID(value) return NumberIn(value, '^item:(%d+)') end
function IconEngine.GetSpellEntryID(value) return NumberIn(value, '^spell:(%d+)') end
function IconEngine.GetCustomKeyID(value) return NumberIn(value, '^custom:(%d+)') end

function IconEngine.IsSlotEntry(value)
	return (IconEngine.GetTrinketSlotNumber(value) or IconEngine.GetRacialSlotNumber(value)) ~= nil
end

function IconEngine.EntryNumber(value)
	if type(value) == 'number' then return value end
	return tonumber(tostring(value):match('%d+'))
end

function IconEngine.EntryKey(value)
	if IconEngine.IsSlotEntry(value) then return value end
	local id = IconEngine.EntryNumber(value)
	return id and IconEngine.CustomKey(id) or value
end

function IconEngine.TrinketInventorySlot(slot)
	return TRINKET_SLOTS[slot]
end

function IconEngine.ResolveTrinketSlot(slot)
	local inventorySlot = TRINKET_SLOTS[slot]
	return inventorySlot and GetInventoryItemID('player', inventorySlot)
end

function IconEngine.TrinketSlotHasItem(slot)
	local inventorySlot = TRINKET_SLOTS[slot]
	return inventorySlot ~= nil and GetInventoryItemTexture('player', inventorySlot) ~= nil
end

local itemSpells = {}

-- second value is false while the game still has to look the item up
function IconEngine.GetItemSpellID(itemID)
	local known = itemSpells[itemID]
	if known ~= nil then return known or nil, true end

	local _, spellID = C_Item.GetItemSpell(itemID)
	if not spellID and not C_Item.IsItemDataCachedByID(itemID) then return nil, false end
	itemSpells[itemID] = spellID or false
	return spellID, true
end

-- saved for the login where the item data isn't there yet
function IconEngine.IsOnUseTrinketSlot(slot)
	local itemID = IconEngine.ResolveTrinketSlot(slot)
	if not itemID then return false, not IconEngine.TrinketSlotHasItem(slot) end

	local saved = BUI.db.global
	saved.onUseTrinketCache = saved.onUseTrinketCache or {}
	local spellID, settled = IconEngine.GetItemSpellID(itemID)
	if not settled then return saved.onUseTrinketCache[itemID] == true, false end
	saved.onUseTrinketCache[itemID] = spellID ~= nil
	return spellID ~= nil, true
end

-- the id, is it an item, was it saved as a spell on purpose
function IconEngine.ExtractSpellItemID(value)
	local slot = IconEngine.GetTrinketSlotNumber(value)
	if slot then return IconEngine.ResolveTrinketSlot(slot), true end
	slot = IconEngine.GetRacialSlotNumber(value)
	if slot then return IconEngine.ResolveRacialSlot(slot), false end
	local itemID = IconEngine.GetItemEntryID(value)
	if itemID then return itemID, true end
	local spellID = IconEngine.GetSpellEntryID(value)
	if spellID then return spellID, false, true end
	return tonumber(value), false
end

function IconEngine.IsKnownSpell(spellID)
	if not spellID then return false end
	if C_SpellBook.IsSpellKnown(spellID) or C_SpellBook.IsSpellKnownOrInSpellBook(spellID) then return true end
	return C_SpellBook.HasPetSpells() and C_SpellBook.IsSpellKnownOrInSpellBook(spellID, Enum.SpellBookSpellBank.Pet) or false
end

local function ItemKind(itemID)
	local _, _, _, equipLocation = C_Item.GetItemInfoInstant(itemID)
	return equipLocation == 'INVTYPE_TRINKET' and 'trinket' or 'consumable'
end

-- a plain id can be a spell or an item, spells get asked first
function IconEngine.ClassifyAsSpellOrItem(id, isItem, FindItem, isExplicitSpell)
	if isExplicitSpell then return 'spell', nil end
	if isItem then return ItemKind(id), id end
	if IconEngine.IsKnownSpell(id) or IconEngine.IsRacialSpell(id) then return 'spell', nil end

	local itemID = (FindItem or ItemForSpell)(id)
	if itemID then return ItemKind(itemID), itemID end

	local _, _, _, _, _, itemClass = C_Item.GetItemInfoInstant(id)
	if not itemClass then return 'spell', nil end
	local kind = ItemKind(id)
	if kind == 'trinket' or itemClass == Enum.ItemClass.Consumable or C_Item.GetItemCount(id, true) > 0 then return kind, id end
	return 'spell', nil
end

function IconEngine.IsEquippedOrKnownOrInBags(iconType, id, itemID)
	if iconType == 'spell' then return C_SpellBook.IsSpellKnown(id) end

	itemID = itemID or id
	if iconType == 'trinket' then return IsEquippedItem(itemID) end
	return IsEquippedItem(itemID) or C_Item.GetItemCount(itemID, true, true, true) > 0 or not HIDE_WHEN_EMPTY[itemID]
end

function IconEngine.IsTrackedEntryUsable(value, FindItem)
	local id, isItem, isExplicitSpell = IconEngine.ExtractSpellItemID(value)
	if not id then return false end
	local iconType, itemID = IconEngine.ClassifyAsSpellOrItem(id, isItem, FindItem, isExplicitSpell)
	return IconEngine.IsEquippedOrKnownOrInBags(iconType, id, itemID)
end

-- the one you carry has your item level on it, the bare id doesn't
function IconEngine.SetItemTooltip(tooltip, itemID)
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			if C_Container.GetContainerItemID(bag, slot) == itemID then return tooltip:SetBagItem(bag, slot) end
		end
	end
	for slot = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
		if GetInventoryItemID('player', slot) == itemID then return tooltip:SetInventoryItem('player', slot) end
	end
	tooltip:SetItemByID(itemID)
end

local isDead = false

local function UpdateDead()
	isDead = UnitIsDeadOrGhost('player')
end

function IconEngine.SetColor(texture, red, green, blue, alpha)
	if isDead then red, green, blue = 0.4, 0.4, 0.4 end
	texture:SetVertexColor(red, green, blue, alpha)
end

local SetColor = IconEngine.SetColor

-- one read per item until something changes, a pile of icons asks for the same ones
local cooldowns = {}
local version = 0
local equippedTrinkets = {}

local function ForgetItemCooldowns()
	version = version + 1
end

local function UpdateTrinkets()
	wipe(equippedTrinkets)
	for _, inventorySlot in ipairs(TRINKET_SLOTS) do
		local itemID = GetInventoryItemID('player', inventorySlot)
		if itemID then equippedTrinkets[itemID] = inventorySlot end
	end
	ForgetItemCooldowns()
end

local function ReadItemCooldown(itemID)
	local inventorySlot = equippedTrinkets[itemID]
	if inventorySlot then
		local start, duration = GetInventoryItemCooldown('player', inventorySlot)
		return start, duration, 1
	end
	local start, duration, enable = C_Container.GetItemCooldown(itemID)
	if not start then return 0, 0, 1 end
	return start, duration, enable
end

-- enable is 0 while the item is used up but its cooldown hasn't started, like a potion in combat
function IconEngine.ItemCooldownState(itemID)
	local cooldown = GetOrCreateTableEntry(cooldowns, itemID)
	if cooldown.version ~= version or GetTime() >= cooldown.ends then
		cooldown.version = version
		cooldown.start, cooldown.duration, cooldown.enable = ReadItemCooldown(itemID)
		cooldown.ends = cooldown.start > 0 and cooldown.start + cooldown.duration or math.huge
	end
	return cooldown.start, cooldown.duration, cooldown.enable
end

local ItemCooldownState = IconEngine.ItemCooldownState

-- how long an item really takes, picked up as you use them
local fullCooldowns = { [5512] = 60, [224464] = 60 }

local function IsRunning(itemID, start, duration)
	return start > 0 and (duration > SHORTEST_COOLDOWN or fullCooldowns[itemID] ~= nil)
end

function IconEngine.ItemCooldownKey(itemID)
	local start, duration, enable = ItemCooldownState(itemID)
	if enable == 0 then return nil end
	return IsRunning(itemID, start, duration) and start or 0
end

-- what we last drew, so nothing gets drawn twice
local function Drawn(cooldown, kind)
	cooldown[kind] = cooldown[kind] or { swipe = C_DurationUtil.CreateDuration() }
	return cooldown[kind]
end

function IconEngine.ResetVisual(texture, cooldown)
	cooldown:Clear()
	cooldown.drawnItem, cooldown.drawnTrinket = nil, nil
	texture.unusable, texture._lastNotEnoughPower = nil, nil
	texture:SetDesaturation(0)
	SetColor(texture, 1, 1, 1)
end

local function StartSwipe(cooldown, drawn, start, duration)
	drawn.swipeStart = start
	drawn.swipe:SetTimeFromStart(start, duration)
	cooldown:SetCooldownFromDurationObject(drawn.swipe)
end

local function CallWhenDone(cooldown, start, duration, onExpire)
	if not onExpire then return end
	local remaining = start + duration - GetTime()
	if remaining > 0 then Tools.ReplaceTimer(cooldown, 'expiryTimer', remaining + 0.1, onExpire) end
end

local function GrayWhileRunning(duration)
	return duration:EvaluateRemainingDuration(Tools.OnCooldownCurve, 0)
end

local function TintItem(texture, usable, desaturation)
	local shade = usable and 1 or 0.4
	texture:SetDesaturation(desaturation)
	SetColor(texture, shade, shade, shade)
end

local function ShowOutOfItem(texture, cooldown, drawn)
	if drawn.look ~= 'empty' then cooldown:Clear() end
	drawn.look, drawn.count, drawn.swipeStart = 'empty', 0, nil
	texture:SetDesaturation(1)
	SetColor(texture, 0.3, 0.3, 1)
end

local function ShowNoSwipe(cooldown, drawn, look)
	if drawn.look == look then return end
	drawn.look, drawn.swipeStart = look, nil
	cooldown:Clear()
end

-- not on cooldown itself, but its spell can still be on the global one
local function ShowItemSpell(cooldown, drawn, itemID)
	local spellID = IconEngine.GetItemSpellID(itemID)
	local duration = spellID and GetSpellCooldownDuration(spellID)
	if not duration then return ShowNoSwipe(cooldown, drawn, 'ready') end
	drawn.look, drawn.swipeStart = 'spell', nil
	cooldown:SetCooldownFromDurationObject(duration)
end

function IconEngine.ApplyItemVisual(texture, cooldown, count, itemID, onExpire)
	local drawn = Drawn(cooldown, 'drawnItem')
	if count == 0 then return ShowOutOfItem(texture, cooldown, drawn) end

	local start, duration, enable = ItemCooldownState(itemID)
	local usable = C_Item.IsUsableItem(itemID)
	usable = IsSecret(usable) or usable ~= false
	local full = fullCooldowns[itemID]
	local running = IsRunning(itemID, start, duration)
	local locked = enable == 0

	if drawn.start == start and drawn.duration == duration and drawn.enable == enable and drawn.count == count and drawn.usable == usable then
		local gray = running
		if locked then gray = full ~= nil end
		TintItem(texture, usable, gray and 1 or 0)
		return
	end
	drawn.start, drawn.duration, drawn.enable, drawn.count, drawn.usable = start, duration, enable, count, usable

	if locked then
		if full then ShowNoSwipe(cooldown, drawn, 'locked') else ShowItemSpell(cooldown, drawn, itemID) end
		TintItem(texture, usable, full and 1 or 0)
		return
	end

	if duration > SHORTEST_COOLDOWN then fullCooldowns[itemID] = duration end
	if not running then
		ShowNoSwipe(cooldown, drawn, 'ready')
		TintItem(texture, usable, 0)
		return
	end

	if duration <= SHORTEST_COOLDOWN then duration = full end
	if drawn.swipeStart ~= start then
		drawn.look = 'running'
		StartSwipe(cooldown, drawn, start, duration)
	end
	TintItem(texture, usable, GrayWhileRunning(drawn.swipe))
	CallWhenDone(cooldown, start, duration, onExpire)
end

function IconEngine.ApplyTrinketVisual(texture, cooldown, itemID, itemSpellID, onExpire, countText)
	countText:Hide()

	local drawn = Drawn(cooldown, 'drawnTrinket')
	local start, duration = ItemCooldownState(itemID)
	local idle = start == 0 and not drawn.swipeStart
	if idle and drawn.idle then
		texture:SetDesaturation(0)
		SetColor(texture, 1, 1, 1)
		return
	end
	drawn.idle = idle

	if start > 0 and duration >= SHORTEST_TRINKET_COOLDOWN then
		if start ~= drawn.swipeStart then
			StartSwipe(cooldown, drawn, start, duration)
			CallWhenDone(cooldown, start, duration, onExpire)
		end
		texture:SetDesaturation(GrayWhileRunning(drawn.swipe))
	else
		local spellDuration = itemSpellID and GetSpellCooldownDuration(itemSpellID)
		if spellDuration then
			cooldown:SetCooldownFromDurationObject(spellDuration)
		elseif drawn.swipeStart then
			cooldown:Clear()
		end
		drawn.swipeStart = nil
		texture:SetDesaturation(0)
	end

	local ready = drawn.swipeStart and Tools.SafeNum(drawn.swipe:EvaluateRemainingDuration(Tools.IsReadyCurve, 0))
	if ready and ready > 0.5 then
		drawn.swipeStart = nil
		cooldown:Clear()
		texture:SetDesaturation(0)
	end
	SetColor(texture, 1, 1, 1)
end

-- true means draw it again, when it's secret we can't compare so that's every time
function IconEngine.SpellCooldownChanged(state, spellID, hasCharges, cooldownInfo, chargeInfo)
	local start = cooldownInfo and cooldownInfo.startTime
	local duration = cooldownInfo and cooldownInfo.duration
	if start == nil or IsSecret(start) or IsSecret(duration) then
		state._cdFingerStart = nil
		return true
	end

	local charges, chargeStart, chargeDuration
	if hasCharges then
		chargeInfo = chargeInfo or C_Spell.GetSpellCharges(spellID)
		charges = chargeInfo and Tools.SafeNum(chargeInfo.currentCharges)
		chargeStart = chargeInfo and Tools.SafeNum(chargeInfo.cooldownStartTime)
		chargeDuration = chargeInfo and Tools.SafeNum(chargeInfo.cooldownDuration)
		if not (charges and chargeStart and chargeDuration) then
			state._cdFingerStart = nil
			return true
		end
	end

	if start == state._cdFingerStart and duration == state._cdFingerDuration
		and charges == state._cdFingerCharges and chargeStart == state._cdFingerChargeStart and chargeDuration == state._cdFingerChargeDuration then
		return false
	end
	state._cdFingerStart, state._cdFingerDuration = start, duration
	state._cdFingerCharges, state._cdFingerChargeStart, state._cdFingerChargeDuration = charges, chargeStart, chargeDuration
	return true
end

function IconEngine.SpellUsableChanged(texture, isUsable, notEnoughPower)
	if not IsSecret(isUsable) and isUsable == false then return not texture.unusable end
	if texture.unusable then return true end
	return not IsSecret(notEnoughPower) and notEnoughPower ~= texture._lastNotEnoughPower
end

local function ShowUnusable(texture, cooldown)
	cooldown:Clear()
	if texture.unusable then return end
	texture.unusable = true
	texture._lastNotEnoughPower = nil
	SetColor(texture, 0.4, 0.4, 0.4)
	texture:SetDesaturation(1)
end

local function ShowPower(texture, notEnoughPower)
	if IsSecret(notEnoughPower) or notEnoughPower == texture._lastNotEnoughPower then return end
	texture._lastNotEnoughPower = notEnoughPower
	local shade = notEnoughPower and 0.5 or 1
	SetColor(texture, shade, shade, shade)
end

-- gives back the text for the charges
function IconEngine.ApplySpellVisual(texture, cooldown, spellID, hasCharges, onExpire, ignoreGCD, hideGCD, isUsable, notEnoughPower, cooldownInfo, chargeInfo)
	if isUsable == nil then isUsable, notEnoughPower = C_Spell.IsSpellUsable(spellID) end
	if not IsSecret(isUsable) and isUsable == false then return ShowUnusable(texture, cooldown) end
	texture.unusable = nil
	ShowPower(texture, notEnoughPower)

	cooldownInfo = cooldownInfo or C_Spell.GetSpellCooldown(spellID)
	local duration = GetSpellCooldownDuration(spellID, hideGCD == true)
	local swipe, chargesLeft = duration, nil
	if hasCharges then
		chargeInfo = chargeInfo or C_Spell.GetSpellCharges(spellID)
		swipe = C_Spell.GetSpellChargeDuration(spellID) or duration
		chargesLeft = chargeInfo and Tools.SafeNum(chargeInfo.currentCharges)
	end

	if swipe then
		cooldown:SetCooldownFromDurationObject(swipe)
	else
		cooldown:Clear()
	end
	local onlyGCD = ignoreGCD and cooldownInfo and cooldownInfo.isOnGCD
	local bright = onlyGCD or not duration or chargesLeft and chargesLeft > 0
	texture:SetDesaturation(bright and 0 or GrayWhileRunning(duration))

	local start = cooldownInfo and Tools.SafeNum(cooldownInfo.startTime)
	local seconds = cooldownInfo and Tools.SafeNum(cooldownInfo.duration)
	if start and seconds and start > 0 and seconds > SHORTEST_COOLDOWN then CallWhenDone(cooldown, start, seconds, onExpire) end
	if hasCharges and chargeInfo then return C_StringUtil.TruncateWhenZero(chargeInfo.currentCharges) end
end

for _, event in ipairs({ 'PLAYER_DEAD', 'PLAYER_ALIVE', 'PLAYER_UNGHOST', 'PLAYER_ENTERING_WORLD' }) do Events:Register(event, 'IconEngineDead', UpdateDead) end
for _, event in ipairs(ITEM_EVENTS) do Events:Register(event, 'IconEngineItemCooldown', ForgetItemCooldowns) end
Events:Register('PLAYER_EQUIPMENT_CHANGED', 'IconEngineItemCooldown', UpdateTrinkets)
Events:Register('PLAYER_ENTERING_WORLD', 'IconEngineItemCooldown', UpdateTrinkets)
