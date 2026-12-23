local _, BUI = ...

local CDM = BUI.CDM
local Tools = BUI.Tools
local Pixel = BUI.Pixel
local Events = BUI.Events
local IconEngine = BUI.IconEngine
local IsSecret = Tools.IsSecretValue
local FrameData = CDM.FrameData

local GetTime = GetTime
local GetItemCount = C_Item.GetItemCount
local IsEquippedItem = C_Item.IsEquippedItem
local IsSpellKnown = C_SpellBook.IsSpellKnown
local IsSpellUsable = C_Spell.IsSpellUsable
local GetPlayerAuraBySpellID = C_UnitAuras.GetPlayerAuraBySpellID

local GLOBAL_RECOVERY = Constants.SpellCooldownConsts.GLOBAL_RECOVERY_CATEGORY
local MISSING_ICON = 134400
local WARNING_COLOR = { 1, 0.2, 0.2, 1 }

-- the same potion under two item ids, the next id up counts for each
local LINKED_POTIONS = {
	{ 241308, 245897 },
	{ 241288, 245902 },
	{ 241292, 245910 },
	{ 241294, 245904 },
	{ 241296, 245900 },
	{ 241300, 245916 },
	{ 241304, 271883 },
}

-- everything about the entry an icon shows, gone when it gets another one
local ENTRY_FIELDS = {
	'storedValue', 'customKey', 'customSpellID', 'isItemByPrefix', 'iconType', 'itemID', 'activeChoiceID', 'available',
	'potionPrio', 'carriedID', 'lastCount', 'itemCooldownKey', 'hasCharges', '_cdFingerStart', '_cdFingerDuration',
	'trackedBuff', 'manualBuff', 'manualStart', 'lastStart',
}

-- what the layout, skin and glow code left on it
local PLACED_FIELDS = {
	'customIcon', 'anchor', 'sizeW', 'sizeH', 'hidden', 'skinVer', 'auraExpiry', 'auraDuration',
}

local icons = { essential = {}, utility = {}, buffs = {} }
local iconByEntry = { essential = {}, utility = {}, buffs = {} }
local spareIcons = {}

-- id to the icons that care about it
local spellIcons, itemIcons, buffIcons = {}, {}, {}
local instanceIcons = {}
local slotIcons = {}
local castIcons = {}

local pending = {}
local changedSpells = {}
local changedBuffs, changedInstances = {}, {}
local scanAllBuffs = false
local listening = {}

local UpdateIcon, QueueBagCheck

local function Watch(map, id, icon)
	GetOrCreateTableEntry(map, id)[icon] = true
end

local function Unwatch(map, id, icon)
	local set = id and map[id]
	if not set then return end
	set[icon] = nil
	if not next(set) then map[id] = nil end
end

local warning = {}

local function UpdateWarning()
	if not warning.expiry or not warning.frame:IsShown() then return end

	local remaining = warning.expiry - GetTime()
	if remaining <= 0 then
		warning.expiry = nil
		return warning.frame:Hide()
	end

	local bucket = BUI.TimeFormat.Bucket(remaining, warning.decimalsBelow)
	if bucket == warning.bucket then return end
	warning.bucket = bucket

	local text = warning.template:gsub('%[time%]', BUI.TimeFormat.Format(remaining, warning.decimalsBelow))
	text = text:gsub('%[name%]', warning.spellName)
	warning.text:SetText(text)
end

local function CreateWarning()
	warning.frame = CreateFrame('Frame', nil, UIParent)
	warning.frame:SetSize(Pixel.Scale(500), Pixel.Scale(50))
	warning.frame:SetPoint('CENTER', UIParent, 'CENTER', 0, Pixel.Scale(200))
	warning.frame:SetFrameStrata('HIGH')
	warning.frame:SetFrameLevel(99)
	warning.frame:SetScript('OnUpdate', UpdateWarning)

	warning.text = warning.frame:CreateFontString(nil, 'OVERLAY')
	warning.text:SetPoint('CENTER')
end

local function ShowWarning(icon, glow, remaining, spellID)
	if not warning.frame then CreateWarning() end

	local settings = glow.warning
	local spellName = C_Spell.GetSpellName(spellID) or tostring(spellID)
	if spellName ~= warning.spellName then warning.expiry = nil end
	warning.owner = icon
	warning.spellName = spellName
	warning.template = settings.text or 'BUFF EXPIRING!'
	warning.expiry = warning.expiry or GetTime() + remaining
	warning.decimalsBelow = BUI.GetDB().cdm.buffs.showCooldownDecimals and (glow.threshold or 5) or 0
	warning.bucket = nil

	local color = settings.color or WARNING_COLOR
	Pixel.ApplyFont(warning.text, 28, settings.font)
	warning.text:SetTextColor(color[1], color[2], color[3], color[4] or 1)
	UpdateWarning()
	warning.frame:Show()
end

local function HideWarning(icon)
	if warning.owner ~= icon then return end
	warning.frame:Hide()
	warning.owner, warning.expiry, warning.spellName = nil, nil, nil
end

local function CancelGlowTimer(frameData)
	if not frameData.manualGlowTimer then return end
	frameData.manualGlowTimer:Cancel()
	frameData.manualGlowTimer = nil
end

local function StartManualGlow(icon, frameData, glow, remaining)
	if frameData.manualGlowActive then return end
	frameData.manualGlowActive = true
	CDM.StartProcGlow(icon, glow)

	local settings = glow.warning
	if not settings then return end
	if settings.sound and settings.sound ~= 0 then PlaySound(settings.sound, 'Master') end
	if settings.enabled then ShowWarning(icon, glow, remaining, frameData.customSpellID) end
end

local function StopManualGlow(icon, frameData)
	if not frameData.manualGlowActive then return end
	frameData.manualGlowActive = nil
	CDM.StopProcGlow(icon)
	HideWarning(icon)
end

local function RunManualGlow(icon, frameData, glow, expiry)
	CancelGlowTimer(frameData)
	if not glow or not glow.enabled then return StopManualGlow(icon, frameData) end

	local threshold = glow.threshold or 5
	local remaining = expiry - GetTime()
	local untilThreshold = remaining - threshold

	if glow.mode == 'below' and untilThreshold > 0 then
		StopManualGlow(icon, frameData)
		Tools.ReplaceTimer(frameData, 'manualGlowTimer', untilThreshold, function()
			StartManualGlow(icon, frameData, glow, threshold)
		end)
		return
	end

	StartManualGlow(icon, frameData, glow, remaining)
	if glow.mode == 'above' and untilThreshold > 0 then
		Tools.ReplaceTimer(frameData, 'manualGlowTimer', untilThreshold, function()
			StopManualGlow(icon, frameData)
		end)
	end
end

-- item counts for the viewers and the custom bars, each keeps its own list so a bar item doesn't rebuild the viewers
local viewerItems = { items = {}, spells = {}, seeded = {}, changed = false }
local barItems = { items = {}, spells = {}, seeded = {}, changed = false }

local carried = {}
local carriedValid = false
local lookupsStale = true
local itemForSpell = {}
local lastItemForSpell = {}
local families = {}
local familyKeys = {}
local familyMembers = {}
local requestedItems = {}

local linkedPartners = {}
for _, pair in ipairs(LINKED_POTIONS) do
	for index, itemID in ipairs(pair) do
		local partners = { pair[3 - index] }
		linkedPartners[itemID] = partners
		linkedPartners[itemID + 1] = partners
	end
end

local QueueBarRefresh = BUI.Dispatcher.New(function()
	BUI.CustomBars.RefreshAllBars()
end)

local function OnItemLoaded(_, itemID, success)
	if not requestedItems[itemID] then return end
	requestedItems[itemID] = nil
	if not next(requestedItems) then Events:Unregister('ITEM_DATA_LOAD_RESULT', 'CDM.Custom.ItemLoad') end
	if not success then return end

	lookupsStale = true
	carriedValid = false
	QueueBagCheck()
	QueueBarRefresh()
end

local function RequestItem(itemID)
	if requestedItems[itemID] then return end
	requestedItems[itemID] = true
	C_Item.RequestLoadItemDataByID(itemID)
	Events:Register('ITEM_DATA_LOAD_RESULT', 'CDM.Custom.ItemLoad', OnItemLoaded)
end

local function ItemSpell(itemID)
	local spellID, settled = IconEngine.GetItemSpellID(itemID)
	if not settled then RequestItem(itemID) end
	return spellID
end

local function IsPotionItem(itemID)
	local _, _, _, _, _, itemClass, itemSubclass = C_Item.GetItemInfoInstant(itemID)
	if itemClass ~= Enum.ItemClass.Consumable then return false end
	return itemSubclass == Enum.ItemConsumableSubclass.Potion or itemSubclass == Enum.ItemConsumableSubclass.Flasksphials
end

-- every quality of a potion has the same name once the quality icon is off it
local function FamilyKey(itemID)
	local key = familyKeys[itemID]
	if key ~= nil then return key or nil end
	if not IsPotionItem(itemID) then
		familyKeys[itemID] = false
		return nil
	end

	local name = C_Item.GetItemInfo(itemID)
	if not name then return RequestItem(itemID) end
	key = name:gsub('|[AT][^|]-|[at]', ''):match('^(.-)%s*$')
	familyKeys[itemID] = key
	return key
end

local function FollowItem(list, itemID)
	if list.seeded[itemID] then return end
	list.seeded[itemID] = true
	list.items[itemID] = true
	carriedValid = false

	-- the other qualities sit right next to it
	if IsPotionItem(itemID) then
		for nearbyID = itemID - 4, itemID + 4 do
			if nearbyID > 0 and IsPotionItem(nearbyID) then list.items[nearbyID] = true end
		end
	end
	for _, partner in ipairs(linkedPartners[itemID] or {}) do FollowItem(list, partner) end
end

local function ResolveItemSpell(list, spellID)
	local spellName = C_Spell.GetSpellName(spellID)
	local itemID = spellName and C_Item.GetItemInfoInstant(spellName)
	if not itemID then return end
	FollowItem(list, itemID)
	if ItemSpell(itemID) == spellID then list.spells[spellID] = true end
end

local function FollowSpell(list, spellID)
	if list.spells[spellID] ~= nil then return end
	list.spells[spellID] = false
	if C_Item.GetItemInfoInstant(spellID) then FollowItem(list, spellID) end
	ResolveItemSpell(list, spellID)
end

local function ReadCounts(list)
	for spellID, resolved in pairs(list.spells) do
		if not resolved then ResolveItemSpell(list, spellID) end
	end

	for itemID in pairs(list.items) do
		local isCarried = GetItemCount(itemID) > 0 or nil
		if isCarried ~= carried[itemID] then
			carried[itemID] = isCarried
			list.changed = true
			lookupsStale = true
		end
	end
end

local function AddToFamily(itemID)
	local key = FamilyKey(itemID)
	if not key then return end
	families[key] = families[key] or { icon = itemID, members = {} }

	local family = families[key]
	family.members[itemID] = true
	local quality, best = BUI.Lookup.CraftedQuality(itemID), BUI.Lookup.CraftedQuality(family.icon)
	if quality > best or (quality == best and itemID > family.icon) then family.icon = itemID end
end

local function ReadItems()
	ReadCounts(viewerItems)
	ReadCounts(barItems)
	carriedValid = true
	if not lookupsStale then return end

	lookupsStale = false
	wipe(itemForSpell)
	wipe(families)
	wipe(familyMembers)
	for itemID in pairs(carried) do
		local spellID = ItemSpell(itemID)
		if spellID then itemForSpell[spellID] = itemID end
		AddToFamily(itemID)
	end
end

local function CheckItems()
	if not carriedValid then ReadItems() end
end

-- a longer name with a shorter one inside is the same potion, the shortest wins
local function FamilyRoot(key)
	local root = key
	for other in pairs(families) do
		if #other < #root and root:find(other, 1, true) then root = other end
	end
	return root
end

local function RelatedMembers(key)
	if familyMembers[key] then return familyMembers[key] end

	local root = FamilyRoot(key)
	local members = {}
	for other, family in pairs(families) do
		if other:find(root, 1, true) then
			for itemID in pairs(family.members) do members[itemID] = other end
		end
	end
	familyMembers[key] = members
	return members
end

local function CountFamily(itemID)
	CheckItems()
	local key = FamilyKey(itemID)
	local family = key and families[key]
	if not family then return GetItemCount(itemID, true, true), itemID end

	local total = 0
	for memberID in pairs(family.members) do total = total + GetItemCount(memberID) end
	return total, family.icon
end

local tally = { seen = {} }

local function Tally(itemID)
	local count = GetItemCount(itemID)
	tally.total = tally.total + count
	if tally.shownID or count == 0 then return end
	tally.shownID, tally.shownCount = itemID, count
end

-- the count to show and which item's icon goes with it
local function CountOf(list, itemID, priority)
	FollowItem(list, itemID)
	local order = priority and priority.order
	if not order or #order == 0 then return CountFamily(itemID) end
	for _, versionID in ipairs(order) do FollowItem(list, versionID) end
	CheckItems()

	wipe(tally.seen)
	tally.total, tally.shownID, tally.shownCount = 0, nil, 0
	local firstOn
	for _, versionID in ipairs(order) do
		tally.seen[versionID] = true
		if not (priority.off and priority.off[versionID]) then
			firstOn = firstOn or versionID
			Tally(versionID)
		end
	end

	local key = FamilyKey(itemID)
	if key then
		for memberID in pairs(RelatedMembers(key)) do
			if not tally.seen[memberID] then Tally(memberID) end
		end
	end
	return priority.combine and tally.total or tally.shownCount, tally.shownID or firstOn or itemID
end

local function AddVersion(found, itemID, key)
	if found.keys[itemID] ~= nil then return end
	found.keys[itemID] = key or false
	table.insert(found.versions, { id = itemID, count = GetItemCount(itemID), quality = (BUI.Lookup.CraftedQuality(itemID)) })
end

local function TryVersion(found, itemID, wantedKey)
	if found.keys[itemID] ~= nil then return end
	local key = FamilyKey(itemID)
	if not key then
		table.insert(found.pending, itemID)
	elseif not wantedKey or key == wantedKey then
		AddVersion(found, itemID, key)
	end
end

local function AddLinkedVersions(found)
	-- grows while we walk it, partners can bring their own
	local index = 1
	while found.versions[index] do
		for _, partner in ipairs(linkedPartners[found.versions[index].id] or {}) do TryVersion(found, partner) end
		index = index + 1
	end
end

local function AddNearbyVersions(found)
	for index = 1, #found.versions do
		local itemID = found.versions[index].id
		local key = found.keys[itemID]
		if key then
			for nearbyID = itemID - 4, itemID + 4 do
				if nearbyID > 0 and found.keys[nearbyID] == nil and IsPotionItem(nearbyID) then TryVersion(found, nearbyID, key) end
			end
		end
	end
end

local function MarkVariants(found)
	local rootKey
	for _, version in ipairs(found.versions) do
		local key = found.keys[version.id]
		if key and (not rootKey or #key < #rootKey) then rootKey = key end
	end
	for _, version in ipairs(found.versions) do version.variant = (found.keys[version.id] or nil) ~= rootKey end
end

local function BestFirst(left, right)
	if left.variant ~= right.variant then return right.variant end
	if left.quality ~= right.quality then return left.quality > right.quality end
	return left.id < right.id
end

local function ItemForSpell(list, spellID)
	FollowSpell(list, spellID)
	CheckItems()
	-- remembered, so the icon stays when you use the last one
	lastItemForSpell[spellID] = itemForSpell[spellID] or lastItemForSpell[spellID]
	return lastItemForSpell[spellID]
end

local function ViewerItemForSpell(spellID)
	return ItemForSpell(viewerItems, spellID)
end

local function PlayerAura(spellID)
	if Tools.AuraQueriesBlocked() then return nil, true end
	local aura = GetPlayerAuraBySpellID(spellID)
	if IsSecret(aura) then return nil, true end
	return aura, false
end

local function SetInstance(icon, frameData, instanceID)
	if instanceID == frameData.auraInstanceID then return end
	if frameData.auraInstanceID then instanceIcons[frameData.auraInstanceID] = nil end
	frameData.auraInstanceID = instanceID
	if instanceID then instanceIcons[instanceID] = icon end
end

local function ShowCount(icon, text)
	icon.chargeText:SetText(text)
	icon.chargeText:Show()
end

local function IsItem(frameData)
	return frameData.isItemByPrefix or frameData.iconType == 'consumable' or frameData.iconType == 'trinket'
end

local function ResolveType(frameData)
	if frameData.iconType then return end
	frameData.iconType, frameData.itemID = IconEngine.ClassifyAsSpellOrItem(frameData.customSpellID, frameData.isItemByPrefix, ViewerItemForSpell)
end

local function UnwatchIcon(icon)
	local frameData = FrameData[icon]
	slotIcons[icon] = nil
	local id = frameData.customSpellID
	if not id then return end

	Unwatch(spellIcons, id, icon)
	Unwatch(itemIcons, frameData.itemID, icon)
	Unwatch(buffIcons, id, icon)
	Unwatch(buffIcons, frameData.trackedBuff, icon)
	Unwatch(buffIcons, frameData.auraOverrideID, icon)
	if IsItem(frameData) then Unwatch(buffIcons, IconEngine.GetItemSpellID(frameData.itemID or id), icon) end
	frameData.auraOverrideID = nil
	SetInstance(icon, frameData, nil)
end

local function IsRunning(manualBuff, start)
	local duration = start and manualBuff and manualBuff.duration
	return duration and GetTime() < start + duration
end

local function ShowBuff(icon)
	if icon:IsShown() then return end
	icon:Show()
	CDM.MarkDirty('buffs')
	IconEngine.SetColor(icon.Icon, 1, 1, 1)
	icon.Icon:SetDesaturation(0)
end

local function HideBuff(icon)
	if not icon:IsShown() then return end
	icon:Hide()
	CDM.MarkDirty('buffs')
end

local function ResetManualBuff(icon, frameData)
	CancelGlowTimer(frameData)
	frameData.manualGlowActive = nil
	icon.Cooldown:SetScript('OnCooldownDone', CDM.OnCooldownWidgetDone)
end

local function EndManualBuff(icon, frameData)
	if frameData.lastStart == 0 and not frameData.manualStart and not icon:IsShown() then return end
	ResetManualBuff(icon, frameData)
	frameData.manualStart = nil
	frameData.lastStart = 0
	icon.Cooldown:Clear()
	CDM.StopProcGlow(icon)
	HideWarning(icon)
	HideBuff(icon)
end

local function UpdateManualBuff(icon, frameData)
	local manualBuff, start = frameData.manualBuff, frameData.manualStart
	if not IsRunning(manualBuff, start) then return EndManualBuff(icon, frameData) end

	ShowBuff(icon)
	if start == frameData.lastStart then return end
	frameData.lastStart = start
	icon.Cooldown:SetCooldown(start, manualBuff.duration)
	icon.Cooldown:SetScript('OnCooldownDone', function() EndManualBuff(icon, frameData) end)
	RunManualGlow(icon, frameData, manualBuff.glow, start + manualBuff.duration)
end

local function WatchOverride(icon, frameData, overrideID)
	local previous = frameData.auraOverrideID
	if previous == overrideID then return end
	if previous ~= frameData.trackedBuff then Unwatch(buffIcons, previous, icon) end
	frameData.auraOverrideID = overrideID
	Watch(buffIcons, overrideID, icon)
end

-- second value is true when the game won't tell us
local function FindAura(icon, frameData, aura, blocked)
	if aura then return aura end

	local id, itemID = frameData.customSpellID, frameData.itemID
	local anyBlocked = blocked
	if IsItem(frameData) then
		local spellID = ItemSpell(itemID or id)
		if spellID then
			Watch(buffIcons, spellID, icon)
			aura, blocked = PlayerAura(spellID)
			anyBlocked = anyBlocked or blocked
		end
	end
	if aura or itemID then return aura, anyBlocked end

	aura, blocked = PlayerAura(id)
	anyBlocked = anyBlocked or blocked
	local overrideID = Tools.GetOverrideSpell(id)
	if aura or overrideID == id then return aura, anyBlocked end

	WatchOverride(icon, frameData, overrideID)
	aura, blocked = PlayerAura(overrideID)
	return aura, anyBlocked or blocked
end

local function ShowAura(icon, frameData, aura)
	ShowBuff(icon)

	local instanceID = Tools.SafeNum(aura.auraInstanceID)
	if instanceID then SetInstance(icon, frameData, instanceID) end

	local expiry, duration = Tools.SafeNum(aura.expirationTime), Tools.SafeNum(aura.duration)
	if not (expiry and duration) then
		frameData.auraExpiry = nil
	elseif expiry ~= frameData.auraExpiry or duration ~= frameData.auraDuration then
		frameData.auraExpiry, frameData.auraDuration = expiry, duration
		icon.Cooldown:SetCooldownFromExpirationTime(expiry, duration)
	end

	if not frameData.trackedBuff then ShowCount(icon, Tools.GetAuraStacksText('player', aura.auraInstanceID)) end
end

local function EndAura(icon, frameData)
	frameData.auraExpiry = nil
	SetInstance(icon, frameData, nil)
	CDM.StopProcGlow(icon)
	HideWarning(icon)
	if frameData.lastStart ~= 0 then
		frameData.lastStart = 0
		icon.Cooldown:Clear()
	end
	HideBuff(icon)
end

local function UpdateBuff(icon, frameData, trackedAura, trackedBlocked)
	if CDM.GetHiddenIcons(BUI.GetDB().cdm.buffs)[frameData.customKey] then return HideBuff(icon) end
	if frameData.manualBuff then return UpdateManualBuff(icon, frameData) end

	local aura, blocked = FindAura(icon, frameData, trackedAura, trackedBlocked)
	if aura then return ShowAura(icon, frameData, aura) end
	if not blocked then EndAura(icon, frameData) end
end

-- stacks of another buff on this icon
local function SyncTrackedBuff(icon, frameData)
	local aura, blocked = PlayerAura(frameData.trackedBuff)
	if frameData.viewerKey ~= 'buffs' then SetInstance(icon, frameData, aura and Tools.SafeNum(aura.auraInstanceID)) end
	if aura then
		ShowCount(icon, Tools.CountText(aura.applications))
	else
		icon.chargeText:Hide()
	end
	return aura, blocked
end

local function UpdateTrinket(icon, frameData)
	local itemID = frameData.itemID
	IconEngine.ApplyTrinketVisual(icon.Icon, icon.Cooldown, itemID, ItemSpell(itemID), frameData.refresh, icon.chargeText)
end

local function UpdateConsumable(icon, frameData)
	local count, carriedID = CountOf(viewerItems, frameData.itemID, frameData.potionPrio)
	if not frameData.trackedBuff and count ~= frameData.lastCount then
		frameData.lastCount = count
		ShowCount(icon, count)
	end
	if carriedID ~= frameData.carriedID then
		frameData.carriedID = carriedID
		local texture = C_Item.GetItemIconByID(carriedID)
		if texture then icon.Icon:SetTexture(texture) end
	end
	IconEngine.ApplyItemVisual(icon.Icon, icon.Cooldown, count, carriedID, frameData.refresh)
end

local function ShowPower(texture, notEnoughPower)
	texture._lastNotEnoughPower = notEnoughPower
	local shade = notEnoughPower and 0.5 or 1
	IconEngine.SetColor(texture, shade, shade, shade)
end

local function UsableKey(isUsable, notEnoughPower)
	return (isUsable and 1 or 0) + (notEnoughPower and 2 or 0)
end

local function UpdateSpell(icon, frameData)
	local spellID, texture = frameData.customSpellID, icon.Icon
	local cooldown = C_Spell.GetSpellCooldown(spellID)
	local charges = frameData.hasCharges ~= false and C_Spell.GetSpellCharges(spellID) or nil
	if frameData.hasCharges == nil then frameData.hasCharges = charges ~= nil and charges.maxCharges > 1 end

	local isUsable, notEnoughPower = IsSpellUsable(spellID)
	if not IconEngine.SpellCooldownChanged(frameData, spellID, frameData.hasCharges, cooldown, charges) then
		if not IsSecret(notEnoughPower) and notEnoughPower ~= texture._lastNotEnoughPower then ShowPower(texture, notEnoughPower) end
		return
	end

	if IsSecret(notEnoughPower) then notEnoughPower = false end
	if not IsSecret(isUsable) then frameData.usableKey = UsableKey(isUsable, notEnoughPower) end
	ShowPower(texture, notEnoughPower)

	local chargeText = IconEngine.ApplySpellVisual(texture, icon.Cooldown, spellID, frameData.hasCharges, frameData.refresh, nil, nil, isUsable, notEnoughPower, cooldown, charges)
	if frameData.trackedBuff then return end
	if frameData.hasCharges then
		ShowCount(icon, chargeText)
	else
		icon.chargeText:Hide()
	end
end

local UPDATE = { spell = UpdateSpell, trinket = UpdateTrinket, consumable = UpdateConsumable }

function UpdateIcon(icon)
	local frameData = FrameData[icon]
	if not frameData.customSpellID then return end
	ResolveType(frameData)

	local aura, blocked
	if frameData.trackedBuff then aura, blocked = SyncTrackedBuff(icon, frameData) end
	if frameData.viewerKey == 'buffs' then return UpdateBuff(icon, frameData, aura, blocked) end
	UPDATE[frameData.iconType](icon, frameData)
end

local function OnTooltipEnter(overlay)
	local frameData = FrameData[overlay:GetParent()]
	if frameData.hidden or not BUI.GetDB().cdm.showTooltips then return end

	GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
	if IsItem(frameData) then
		IconEngine.SetItemTooltip(GameTooltip, frameData.itemID or frameData.customSpellID)
	else
		GameTooltip:SetSpellByID(frameData.customSpellID)
	end
	GameTooltip:Show()
end

local function OnTooltipLeave()
	GameTooltip:Hide()
end

local function CreateIcon(parent)
	local icon = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	icon:SetSize(Pixel.Scale(50), Pixel.Scale(50))
	icon.Icon = icon:CreateTexture(nil, 'ARTWORK')

	icon.Cooldown = CreateFrame('Cooldown', nil, icon, 'CooldownFrameTemplate')
	icon.Cooldown:SetScript('OnCooldownDone', CDM.OnCooldownWidgetDone)

	icon._tooltipOverlay = CreateFrame('Frame', nil, icon)
	icon._tooltipOverlay:SetAllPoints()
	icon._tooltipOverlay:SetFrameLevel(icon:GetFrameLevel() + 5)
	icon._tooltipOverlay:SetScript('OnEnter', OnTooltipEnter)
	icon._tooltipOverlay:SetScript('OnLeave', OnTooltipLeave)

	local textFrame = CreateFrame('Frame', nil, icon)
	textFrame:SetAllPoints()
	textFrame:SetFrameLevel(icon:GetFrameLevel() + 20)
	icon.chargeText = textFrame:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(icon.chargeText, 14, STANDARD_TEXT_FONT, 'OUTLINE')
	icon.chargeText:SetPoint('BOTTOMRIGHT', icon, 'BOTTOMRIGHT', Pixel.Scale(-2), Pixel.Scale(2))
	icon.chargeText:SetTextColor(1, 1, 1, 1)
	-- the skin looks for it under this name
	icon.Count = icon.chargeText

	CDM.GetFrameData(icon).refresh = function() UpdateIcon(icon) end
	return icon
end

local function ClearFields(frameData, fields)
	for _, field in ipairs(fields) do frameData[field] = nil end
end

local function PutAway(icon)
	CDM.StopProcGlow(icon)
	UnwatchIcon(icon)
	icon:Hide()
	icon:ClearAllPoints()
end

local function ReleaseIcon(viewerKey, entry, icon)
	CDM.UntrackIcon(viewerKey, icon)
	iconByEntry[viewerKey][entry] = nil
	PutAway(icon)

	local frameData = FrameData[icon]
	ResetManualBuff(icon, frameData)
	ClearFields(frameData, ENTRY_FIELDS)
	ClearFields(frameData, PLACED_FIELDS)

	icon:SetParent(nil)
	icon.chargeText:SetText('')
	icon.chargeText:Hide()
	IconEngine.ResetVisual(icon.Icon, icon.Cooldown)
	table.insert(spareIcons, icon)
end

-- keeps its entry, so a running buff carries on when it comes back
local function ParkIcon(viewerKey, icon)
	CDM.UntrackIcon(viewerKey, icon)
	PutAway(icon)
	local frameData = FrameData[icon]
	frameData.parked = true
	frameData.hidden, frameData.hiddenParked = nil, nil
end

local function SwapToActiveChoice(frameData)
	local activeID = frameData.activeChoiceID
	if not activeID or activeID == frameData.customSpellID or not IsSpellKnown(activeID) then return false end
	frameData.customSpellID = activeID
	frameData.customKey = IconEngine.CustomKey(activeID)
	frameData.iconType, frameData.itemID = nil, nil
	return true
end

local function ItemIcon(itemID)
	if not C_Item.IsItemDataCachedByID(itemID) then C_Item.RequestLoadItemDataByID(itemID) end
	return C_Item.GetItemIconByID(itemID)
end

local function BuffTexture(settings, frameData)
	local entry, id = frameData.storedValue, frameData.customSpellID
	local overrides = CDM.GetIconOverrides(settings)
	if frameData.isItemByPrefix then return overrides[entry] or overrides[id] or ItemIcon(id) end

	-- saved the first time so it stays that icon
	local stable = Tools.GetStableSpellTexture(entry)
	if frameData.manualBuff and stable and not (overrides[entry] or overrides[id]) then CDM.SetIconOverride(settings, entry, stable) end
	return overrides[entry] or stable or overrides[id] or Tools.GetStableSpellTexture(id)
end

-- second value is false when it's nothing you have
local function CooldownTexture(settings, frameData)
	local overrides = CDM.GetIconOverrides(settings)
	local override = overrides[frameData.storedValue] or overrides[frameData.customSpellID]
	if override then return override, true end
	if frameData.isItemByPrefix then return ItemIcon(frameData.customSpellID), true end

	local id = frameData.customSpellID
	if not IsSpellKnown(id) and SwapToActiveChoice(frameData) then id = frameData.customSpellID end
	if IsSpellKnown(id) then return C_Spell.GetSpellTexture(id), true end
	if GetItemCount(id, true) == 0 and not IsEquippedItem(id) then return nil, false end

	local name, _, _, _, _, _, _, _, _, texture = C_Item.GetItemInfo(id)
	if not name then return C_Spell.GetSpellTexture(id), true end
	frameData.itemID = id
	return texture, true
end

local function EntryID(entry, settings)
	local id, isItem = IconEngine.ExtractSpellItemID(entry)
	if not id then return end
	if IconEngine.GetTrinketSlotNumber(entry) and CDM.IsTrinketBlacklisted(settings, id) then return end
	if IconEngine.GetRacialSlotNumber(entry) and CDM.IsRacialBlacklisted(settings, id) then return end
	return id, isItem
end

local function WatchIcon(icon, frameData, settings)
	local id = frameData.customSpellID
	if frameData.viewerKey == 'buffs' then
		Watch(buffIcons, id, icon)
	elseif frameData.itemID then
		Watch(itemIcons, frameData.itemID, icon)
	else
		Watch(spellIcons, id, icon)
	end

	local tracking = CDM.GetBuffTracking(settings)
	frameData.trackedBuff = tracking[frameData.storedValue] or tracking[id]
	if frameData.trackedBuff then Watch(buffIcons, frameData.trackedBuff, icon) end
end

local refreshing = { considered = {}, placed = {} }

local function SetupIcon(icon, entry, index)
	local settings, viewerKey = refreshing.settings, refreshing.viewerKey
	local id, isItem = EntryID(entry, settings)
	UnwatchIcon(icon)
	if IconEngine.GetTrinketSlotNumber(entry) then slotIcons[icon] = true end
	if not id then return icon:Hide() end

	local frameData = FrameData[icon]
	local start = frameData.manualStart
	ClearFields(frameData, ENTRY_FIELDS)
	frameData.customIcon = true
	frameData.viewerKey = viewerKey
	frameData.storedValue = entry
	frameData.customKey = IconEngine.EntryKey(entry)
	frameData.customSpellID = id
	frameData.isItemByPrefix = isItem
	frameData.itemID = isItem and id or nil
	frameData.activeChoiceID = CDM.GetChoiceNodes(settings)[id]
	frameData.potionPrio = CDM.GetPotionPrioFor(entry)
	icon.layoutIndex = 100000 + index

	local buffs = viewerKey == 'buffs'
	if buffs then frameData.manualBuff = refreshing.manualBuffs[entry] or refreshing.manualBuffs[id] end
	if IsRunning(frameData.manualBuff, start) then
		frameData.manualStart = start
	else
		ResetManualBuff(icon, frameData)
	end

	local texture, isMine
	if buffs then texture = BuffTexture(settings, frameData) else texture, isMine = CooldownTexture(settings, frameData) end
	if isMine == false then return icon:Hide() end
	icon.Icon:SetTexture(texture or MISSING_ICON)

	WatchIcon(icon, frameData, settings)
	UpdateIcon(icon)
	if not buffs then icon:Show() end
end

local function IsTrackedEntryUsable(entry)
	local itemID = IconEngine.GetItemEntryID(entry)
	if itemID then FollowItem(viewerItems, itemID) end
	return IconEngine.IsTrackedEntryUsable(entry, ViewerItemForSpell)
end

local function PlaceEntry(entry, index)
	local viewerKey = refreshing.viewerKey
	refreshing.considered[entry] = true
	local wanted = viewerKey == 'buffs' or refreshing.alwaysShow[IconEngine.EntryKey(entry)] or IsTrackedEntryUsable(entry)
	if not wanted then return end

	local anchor = CDM.Anchors[viewerKey]
	local viewer = CDM.Viewer(viewerKey)
	local icon = iconByEntry[viewerKey][entry] or table.remove(spareIcons) or CreateIcon(anchor)
	iconByEntry[viewerKey][entry] = icon
	refreshing.placed[entry] = true
	refreshing.count = refreshing.count + 1
	icons[viewerKey][refreshing.count] = icon

	icon:SetParent(anchor)
	icon:SetFrameStrata(viewer:GetFrameStrata())
	icon:SetFrameLevel(viewer:GetFrameLevel() + 1)
	SetupIcon(icon, entry, index)
	CDM.TrackIcon(viewerKey, icon)
	CDM.SkinIcon(icon, refreshing.settings, viewerKey)
	if not FrameData[icon].anchor then icon:SetAlpha(0) end
end

local loadingTrinkets = {}

local function WaitForTrinket(slot)
	local itemID = IconEngine.ResolveTrinketSlot(slot)
	local key = itemID or slot
	if loadingTrinkets[key] then return end

	local item = itemID and Item:CreateFromItemID(itemID) or Item:CreateFromEquipmentSlot(IconEngine.TrinketInventorySlot(slot))
	if item:IsItemEmpty() then return end
	loadingTrinkets[key] = true
	item:ContinueOnItemLoad(function()
		loadingTrinkets[key] = nil
		CDM.Custom.Refresh('essential')
	end)
end

local function PlaceTrinkets()
	for slot = 1, 2 do
		local isOnUse, settled = IconEngine.IsOnUseTrinketSlot(slot)
		if isOnUse then PlaceEntry(IconEngine.TrinketEntry(slot), 90000 + slot) end
		if not settled then WaitForTrinket(slot) end
	end
end

local function RemoveUnplaced(viewerKey)
	local manualBuffs = refreshing.manualBuffs
	for entry, icon in pairs(iconByEntry[viewerKey]) do
		if not refreshing.placed[entry] then
			local frameData = FrameData[icon]
			if refreshing.considered[entry] or IsRunning(manualBuffs[entry] or manualBuffs[frameData.customSpellID], frameData.manualStart) then
				ParkIcon(viewerKey, icon)
			else
				ReleaseIcon(viewerKey, entry, icon)
			end
		end
	end
end

local function RefreshViewer(viewerKey)
	local settings = CDM.GetSettings(viewerKey)
	if not settings.enabled then
		for entry, icon in pairs(iconByEntry[viewerKey]) do ReleaseIcon(viewerKey, entry, icon) end
		return wipe(icons[viewerKey])
	end

	wipe(refreshing.considered)
	wipe(refreshing.placed)
	refreshing.viewerKey, refreshing.settings, refreshing.count = viewerKey, settings, 0
	refreshing.alwaysShow = CDM.GetAlwaysShow(settings)
	refreshing.manualBuffs = CDM.GetManualBuffs(settings)

	-- slots get placed below, old lists can still have them
	for index, entry in ipairs(CDM.GetCustomSpells(settings)) do
		if not IconEngine.IsSlotEntry(entry) then PlaceEntry(entry, index) end
	end
	if viewerKey == 'essential' then PlaceTrinkets() end
	if viewerKey ~= 'buffs' then PlaceEntry(IconEngine.RacialEntry(1), 90010) end
	RemoveUnplaced(viewerKey)

	local list = icons[viewerKey]
	if #list > 0 then CDM.MarkDirty(viewerKey) end
	for index = #list, refreshing.count + 1, -1 do list[index] = nil end
end

local function RebuildCastIcons()
	wipe(castIcons)
	for _, icon in ipairs(icons.buffs) do
		local frameData = FrameData[icon]
		if frameData.manualBuff then
			local id = frameData.customSpellID
			tInsertUnique(GetOrCreateTableEntry(castIcons, id), icon)
			local spellID = IsItem(frameData) and ItemSpell(frameData.itemID or id)
			if spellID then tInsertUnique(GetOrCreateTableEntry(castIcons, spellID), icon) end
		end
	end
end

local flushed = {}

local function UpdateSet(set)
	for icon in pairs(set) do
		if not flushed[icon] then
			flushed[icon] = true
			if not FrameData[icon].hidden then UpdateIcon(icon) end
		end
	end
end

local function UpdateSpells()
	if pending.allSpells then
		for _, set in pairs(spellIcons) do UpdateSet(set) end
	else
		for spellID in pairs(changedSpells) do
			if spellIcons[spellID] then UpdateSet(spellIcons[spellID]) end
		end
	end
	wipe(changedSpells)
end

local function ItemCooldownChanged(frameData)
	local itemID, key, duration = frameData.itemID, nil, nil
	if frameData.iconType == 'consumable' then
		itemID = frameData.carriedID or itemID
		key = IconEngine.ItemCooldownKey(itemID)
	elseif frameData.iconType == 'trinket' then
		local start, length, enable = IconEngine.ItemCooldownState(itemID)
		if enable ~= 0 then key, duration = start, length end
	end

	local same = key ~= nil and itemID == frameData.cooldownItem and key == frameData.itemCooldownKey and duration == frameData.itemCooldownDuration
	frameData.cooldownItem, frameData.itemCooldownKey, frameData.itemCooldownDuration = itemID, key, duration
	return not same
end

local function UpdateItemCooldown(icon)
	if flushed[icon] then return end
	flushed[icon] = true
	local frameData = FrameData[icon]
	if not frameData.hidden and ItemCooldownChanged(frameData) then UpdateIcon(icon) end
end

local function UpdateItems()
	for _, set in pairs(itemIcons) do
		for icon in pairs(set) do UpdateItemCooldown(icon) end
	end
	-- a plain id that turned out to be an item is still in here
	for _, set in pairs(spellIcons) do
		for icon in pairs(set) do
			if FrameData[icon].itemID then UpdateItemCooldown(icon) end
		end
	end
end

local function CountChanged(frameData)
	local count, shownID = CountOf(viewerItems, frameData.itemID, frameData.potionPrio)
	if count == frameData.seenCount and shownID == frameData.seenItem then return false end
	frameData.seenCount, frameData.seenItem = count, shownID
	return true
end

local function UpdateConsumables(onlyChanged)
	for _, list in pairs(icons) do
		for _, icon in ipairs(list) do
			local frameData = FrameData[icon]
			if frameData.iconType == 'consumable' and (not onlyChanged or CountChanged(frameData)) then UpdateIcon(icon) end
		end
	end
end

local function UpdateUsable()
	for _, set in pairs(spellIcons) do
		for icon in pairs(set) do
			local frameData = FrameData[icon]
			if not frameData.hidden and not IsItem(frameData) then
				local isUsable, notEnoughPower = IsSpellUsable(frameData.customSpellID)
				local known = not IsSecret(isUsable) and not IsSecret(notEnoughPower)
				if known and frameData.usableKey ~= UsableKey(isUsable, notEnoughPower) then
					frameData.usableKey = UsableKey(isUsable, notEnoughPower)
					frameData._cdFingerStart = nil
					UpdateIcon(icon)
				end
			end
		end
	end
end

local function UpdateAuraIcon(icon)
	if flushed[icon] then return end
	flushed[icon] = true
	local frameData = FrameData[icon]
	if frameData.viewerKey ~= 'buffs' then
		if frameData.trackedBuff then SyncTrackedBuff(icon, frameData) end
		return
	end
	if frameData.hidden then return end
	if not frameData.manualBuff and not frameData.trackedBuff and Tools.AuraQueriesBlocked() then return end
	UpdateIcon(icon)
end

local function UpdateAuras()
	wipe(flushed)
	if scanAllBuffs then
		scanAllBuffs = false
		for _, list in pairs(icons) do
			for _, icon in ipairs(list) do UpdateAuraIcon(icon) end
		end
	else
		for instanceID in pairs(changedInstances) do
			if instanceIcons[instanceID] then UpdateAuraIcon(instanceIcons[instanceID]) end
		end
		for spellID in pairs(changedBuffs) do
			for icon in pairs(buffIcons[spellID] or {}) do UpdateAuraIcon(icon) end
		end
	end
	wipe(changedBuffs)
	wipe(changedInstances)
end

local QueueFlush = BUI.Dispatcher.New(function()
	wipe(flushed)
	if pending.allSpells or next(changedSpells) then UpdateSpells() end
	if pending.items then UpdateItems() end
	if pending.counts or pending.itemUse then UpdateConsumables(not pending.itemUse) end
	if pending.usable and not pending.allSpells then UpdateUsable() end
	if pending.auras then UpdateAuras() end
	wipe(pending)
end)

local function Queue(what)
	pending[what] = true
	QueueFlush()
end

local function OnSpellCooldown(_, spellID, baseSpellID, _, recoveryCategory)
	if IsSecret(spellID) or IsSecret(baseSpellID) or IsSecret(recoveryCategory) then return Queue('allSpells') end
	if spellID == nil or recoveryCategory == GLOBAL_RECOVERY then return Queue('allSpells') end
	changedSpells[spellID] = true
	if baseSpellID then changedSpells[baseSpellID] = true end
	QueueFlush()
end

local function OnAura(_, _, updateInfo)
	Queue('auras')
	local isFull, addedSpells, instances = Tools.ReadAuraUpdate(updateInfo)
	scanAllBuffs = scanAllBuffs or isFull
	if scanAllBuffs then return end
	for _, spellID in ipairs(addedSpells) do changedBuffs[spellID] = true end
	for _, instanceID in ipairs(instances) do changedInstances[instanceID] = true end
end

local function OnCast(_, _, _, spellID)
	if IsSecret(spellID) then return end
	for _, icon in ipairs(castIcons[spellID] or {}) do
		FrameData[icon].manualStart = GetTime()
		UpdateIcon(icon)
	end
end

local function OnItemCooldown()
	Queue('items')
end

local function OnItemUse()
	Queue('itemUse')
end

local function OnItemCharges()
	if next(itemIcons) then Queue('counts') end
end

local LISTENERS = {
	Spells = {
		SPELL_UPDATE_COOLDOWN = OnSpellCooldown,
		SPELL_UPDATE_CHARGES = function() Queue('allSpells') end,
		SPELL_UPDATE_USABLE = function() Queue('usable') end,
	},
	Items = {
		SPELL_UPDATE_COOLDOWN = OnItemCooldown,
		SPELL_UPDATE_CHARGES = OnItemCharges,
		BAG_UPDATE_COOLDOWN = OnItemCooldown,
		BAG_UPDATE_DELAYED = function() QueueBagCheck() end,
		PLAYER_REGEN_DISABLED = OnItemUse,
		PLAYER_REGEN_ENABLED = OnItemUse,
	},
	Auras = { UNIT_AURA = OnAura },
	Casts = { UNIT_SPELLCAST_SUCCEEDED = OnCast },
}
local PLAYER_ONLY = { Auras = true, Casts = true }

local function Listen(group, wanted)
	wanted = wanted and true or false
	if (listening[group] or false) == wanted then return end
	listening[group] = wanted

	local key = 'CDM.Custom.' .. group
	if not wanted then return Events:UnregisterAll(key) end
	for event, handler in pairs(LISTENERS[group]) do
		if PLAYER_ONLY[group] then
			Events:RegisterUnit(event, 'player', key, handler)
		else
			Events:Register(event, key, handler)
		end
	end
	if group == 'Auras' then scanAllBuffs = true end
end

local function UpdateListeners()
	Listen('Spells', next(spellIcons))
	Listen('Items', next(itemIcons) or next(slotIcons) or next(viewerItems.items) or next(viewerItems.spells))
	Listen('Auras', icons.buffs[1] or next(buffIcons))
	Listen('Casts', next(castIcons))
end

local function RefreshViewers()
	for _, viewerKey in ipairs(CDM.VIEWER_KEYS) do RefreshViewer(viewerKey) end
	RebuildCastIcons()
	viewerItems.changed = false
	UpdateListeners()
end

QueueBagCheck = BUI.Dispatcher.New(function()
	CheckItems()
	if not viewerItems.changed then return UpdateConsumables() end
	RefreshViewers()
	CDM.MarkAllDirty()
end)

local QueueEquipmentRefresh = BUI.Dispatcher.New(function()
	RefreshViewers()
	CDM.UpdateShowOnlyOnCDWatcher()
end)

local function IsAvailable(frameData)
	ResolveType(frameData)
	if not frameData.isItemByPrefix and frameData.iconType ~= 'trinket' and not IsSpellKnown(frameData.customSpellID) then
		if not SwapToActiveChoice(frameData) then return false end
		ResolveType(frameData)
	end
	return IconEngine.IsEquippedOrKnownOrInBags(frameData.iconType, frameData.customSpellID, frameData.itemID)
end

local Custom = {}
CDM.Custom = Custom

Custom.UpdateIcon = UpdateIcon
Custom.IsTrackedEntryUsable = IsTrackedEntryUsable
Custom.IsPotionItem = IsPotionItem
Custom.GetCraftedQualityInfo = BUI.Lookup.CraftedQuality

function Custom.RegisterEvents()
	Events:Register('PLAYER_ENTERING_WORLD', 'CDM.Custom', function()
		carriedValid = false
		lookupsStale = true
		RefreshViewers()
	end)
	Events:Register('PLAYER_EQUIPMENT_CHANGED', 'CDM.Custom', QueueEquipmentRefresh)
	Events:OnTalentBurst('CDM.Custom', RefreshViewers)
end

function Custom.Refresh(viewerKey)
	if not viewerKey then return RefreshViewers() end
	RefreshViewer(viewerKey)
	RebuildCastIcons()
	UpdateListeners()
end

function Custom.GetIcons(viewerKey)
	return icons[viewerKey], #icons[viewerKey]
end

function Custom.IsEquippedOrKnownOrInBagsIcon(icon)
	local frameData = FrameData[icon]
	if not frameData.customSpellID then return true end
	if frameData.available == nil then frameData.available = IsAvailable(frameData) end
	return frameData.available
end

-- everything below is for the custom bars and the options pages
function Custom.AggregateCountPrio(itemID, priority)
	return CountOf(barItems, itemID, priority)
end

function Custom.BarItemsChanged()
	ReadItems()
	local changed = barItems.changed
	barItems.changed = false
	return changed
end

-- second value is the ids that still have to load
function Custom.GetPotionVersions(itemID, forBars)
	FollowItem(forBars and barItems or viewerItems, itemID)
	CheckItems()

	local found = { versions = {}, keys = {}, pending = {} }
	local key = FamilyKey(itemID)
	if key then
		for memberID, memberKey in pairs(RelatedMembers(key)) do AddVersion(found, memberID, memberKey) end
	else
		found.pending[1] = itemID
	end
	AddVersion(found, itemID, key)
	AddLinkedVersions(found)
	AddNearbyVersions(found)

	MarkVariants(found)
	table.sort(found.versions, BestFirst)
	return found.versions, found.pending[1] and found.pending
end

IconEngine.SetBagResolver(function(spellID) return ItemForSpell(barItems, spellID) end)

Events:Register('BAG_UPDATE_DELAYED', 'CDM.Custom.Carried', function() carriedValid = false end)
