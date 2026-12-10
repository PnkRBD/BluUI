local _, BUI = ...
local IsSecret = BUI.Tools.IsSecretValue

local _G = _G
local wipe = wipe
local ipairs, pairs = ipairs, pairs
local next = next
local GetTime = GetTime

local CreateFrame = CreateFrame
local C_Spell = C_Spell
local C_Item = C_Item
local IsSpellKnown = C_SpellBook.IsSpellKnown
local IsEquippedItem = C_Item.IsEquippedItem

local STANDARD_TEXT_FONT = STANDARD_TEXT_FONT

local GetPlayerAuraBySpellID = C_UnitAuras.GetPlayerAuraBySpellID
local CDM = BUI.CDM
local Pixel = BUI.Pixel
local Tools = BUI.Tools
local GlowManager = BUI.GlowManager
local SetColor = BUI.IconEngine.SetColor
local GetItemSpellID = BUI.IconEngine.GetItemSpellID

local function SafeGetPlayerAura(spellID)
    if not spellID then return nil, false end
    if Tools.AuraQueriesBlocked() then return nil, true end
    local aura = GetPlayerAuraBySpellID(spellID)
    if IsSecret(aura) then return nil, true end
    return aura, false
end

local FrameData = CDM.FrameData
local GetFrameData = CDM.GetFrameData

local GetStableSpellTexture = Tools.GetStableSpellTexture

local warningFrame, warningText, warningOwner
local warningTemplate, warningExpiry, warningSpellName, warningThreshold
local warningShowDecimals, warningLastBucket, warningFont, warningColor

local function UpdateWarningText()
    if not warningFrame or not warningFrame:IsShown() then return end
    if not warningExpiry then return end
    local remaining = warningExpiry - GetTime()
    if remaining <= 0 then
        warningFrame:Hide()
        warningExpiry = nil
        warningLastBucket = nil
        return
    end
    local threshold = warningShowDecimals and warningThreshold or 0
    local bucket = BUI.TimeFormat.Bucket(remaining, threshold)
    if bucket == warningLastBucket then return end
    warningLastBucket = bucket
    local display = warningTemplate:gsub("%[time%]", BUI.TimeFormat.Format(remaining, threshold))
    if warningSpellName then
        display = display:gsub("%[name%]", warningSpellName)
    end
    warningText:SetText(display)
end

local warningLastSound

local function ShowBuffWarning(icon, text, color, remaining, spellName, font, decimalThreshold)
    if not warningFrame then
        warningFrame = CreateFrame("Frame", nil, UIParent)
        warningFrame._buiPerfName = "BUI_CDMBuffWarning"
        warningFrame:SetSize(Pixel.Scale(500), Pixel.Scale(50))
        warningFrame:SetPoint("CENTER", UIParent, "CENTER", 0, Pixel.Scale(200))
        warningFrame:SetFrameStrata("HIGH")
        warningFrame:SetFrameLevel(99)
        warningText = warningFrame:CreateFontString(nil, "OVERLAY")
        Pixel.ApplyFont(warningText, 28)
        warningText:SetPoint("CENTER")
        warningFrame:SetScript("OnUpdate", UpdateWarningText)
    end
    text = text or "BUFF EXPIRING!"
    if warningOwner == icon and warningTemplate == text and warningSpellName == spellName
        and warningFont == font and warningColor == color and warningFrame:IsShown() then
        return
    end
    warningOwner = icon
    warningTemplate = text
    if spellName ~= warningSpellName then warningExpiry = nil end
    warningSpellName = spellName
    warningLastBucket = nil

    if not warningExpiry and remaining then
        warningExpiry = GetTime() + remaining
    end
    warningThreshold = decimalThreshold
    warningShowDecimals = BUI.GetDB().cdm.buffs.showCooldownDecimals
    warningFont, warningColor = font, color
    Pixel.ApplyFont(warningText, 28, font)
    if color then
        warningText:SetTextColor(color[1], color[2], color[3], color[4] or 1)
    else
        warningText:SetTextColor(1, 0.2, 0.2, 1)
    end
    UpdateWarningText()
    warningFrame:Show()
end

local function HideBuffWarning(icon)
    if warningOwner ~= icon then return end
    warningFrame:Hide()
    warningOwner = nil
    warningTemplate = nil
    warningExpiry = nil
    warningSpellName = nil
    warningLastSound = nil
    warningThreshold = nil
    warningShowDecimals = nil
    warningLastBucket = nil
    warningFont = nil
    warningColor = nil
end

local function AnnounceGlow(icon, glowConfig, remaining, spellID, repeatSound)
    CDM.StartProcGlow(icon, glowConfig)
    local warning = glowConfig.warning
    if not warning then return end
    local sound = warning.sound
    if sound and sound ~= 0 and (repeatSound or sound ~= warningLastSound) then
        warningLastSound = sound
        PlaySound(sound, 'Master')
    end
    if warning.enabled then
        ShowBuffWarning(icon, warning.text, warning.color, remaining, C_Spell.GetSpellName(spellID) or tostring(spellID), warning.font, glowConfig.threshold or 5)
    end
end

local function DeferredGlowActivate(icon, frameData)
    local glowConfig = frameData._deferredGlowCfg
    if not glowConfig then return end
    AnnounceGlow(icon, glowConfig, glowConfig.threshold or 5, frameData._deferredGlowSpellID, true)
    frameData._deferredGlowCfg = nil
    frameData._deferredGlowSpellID = nil
end

local function ShowStacks(chargeText, text, applications)
    if not text then
        local stacks = Tools.SafeNum(applications) or 0
        if stacks > 0 then text = stacks end
    end
    if text then
        chargeText:SetText(text)
        chargeText:Show()
    else
        chargeText:Hide()
    end
end

local icons = {
    essential = {},
    utility = {},
    buffs = {},
}
local iconCounts = {
    essential = 0,
    utility = 0,
    buffs = 0,
}
local iconRegistry = {
    essential = {},
    utility = {},
    buffs = {},
}
local consideredKeys = {}
local placedKeys = {}

local pool = {}
local poolCount = 0

local spellMap = {}
local itemMap = {}

local trinketSlotIcons = {}
local spellCooldownPending = false
local changedCooldownSpells = {}
local itemCooldownPending = false
local itemCountPending = false
local itemUsablePending = false
local auraPending = false
local usablePending = false

local buffSpellToIcons = {}
local buffInstanceToIcon = {}
local needsFullBuffScan = false
local changedBuffSpellIDs = {}
local changedBuffInstanceIDs = {}

local function WatchSpell(spellID, icon)
    local set = spellMap[spellID]
    if not set then set = {}; spellMap[spellID] = set end
    set[icon] = true
end

local function WatchItem(itemID, icon)
    local set = itemMap[itemID]
    if not set then set = {}; itemMap[itemID] = set end
    set[icon] = true
end

local function MapBuffSpell(spellID, icon)
    local set = buffSpellToIcons[spellID]
    if not set then set = {}; buffSpellToIcons[spellID] = set end
    set[icon] = true
end

local function UnmapBuffSpell(spellID, icon)
    local set = buffSpellToIcons[spellID]
    if not set then return end
    set[icon] = nil
    if not next(set) then buffSpellToIcons[spellID] = nil end
end

local function UnwatchIcon(icon)
    local frameData = FrameData[icon]
    if not frameData then return end
    trinketSlotIcons[icon] = nil
    local id = frameData.customSpellID
    if not id then return end
    local set = spellMap[id]
    if set then
        set[icon] = nil
        if not next(set) then spellMap[id] = nil end
    end
    if frameData.itemID then
        set = itemMap[frameData.itemID]
        if set then
            set[icon] = nil
            if not next(set) then itemMap[frameData.itemID] = nil end
        end
    end
    UnmapBuffSpell(id, icon)
    UnmapBuffSpell(frameData.trackedBuff, icon)
    if frameData.isItemByPrefix or frameData.iconType == "consumable" or frameData.iconType == "trinket" then
        UnmapBuffSpell(GetItemSpellID(frameData.itemID or id), icon)
    end
    UnmapBuffSpell(frameData._auraOverrideID, icon)
    frameData._auraOverrideID = nil
    if frameData._auraInstanceID then
        buffInstanceToIcon[frameData._auraInstanceID] = nil
        frameData._auraInstanceID = nil
    end
end

local function WatchBuffOverride(icon, frameData, overrideID)
    local previous = frameData._auraOverrideID
    if previous == overrideID then return end
    if previous and previous ~= frameData.trackedBuff then
        UnmapBuffSpell(previous, icon)
    end
    frameData._auraOverrideID = overrideID
    MapBuffSpell(overrideID, icon)
end

local function AcquireIcon(parent)
    if poolCount == 0 then return nil end
    local icon = pool[poolCount]
    pool[poolCount] = nil
    poolCount = poolCount - 1
    icon:SetParent(parent)
    return icon
end

local function CancelManualBuffGlowTimer(frameData)
    if frameData._manualGlowTimer then
        frameData._manualGlowTimer:Cancel()
        frameData._manualGlowTimer = nil
    end
end

local function ResetManualBuffOverlay(icon, frameData)
    CancelManualBuffGlowTimer(frameData)
    frameData._manualGlowActive = nil
    icon.Cooldown:SetScript("OnCooldownDone", CDM.OnCooldownWidgetDone)
end

local function ReleaseIcon(icon)
    CDM.StopProcGlow(icon)
    UnwatchIcon(icon)
    local frameData = FrameData[icon]
    ResetManualBuffOverlay(icon, frameData)
    icon:Hide()
    icon:ClearAllPoints()
    icon:SetParent(nil)

    GlowManager.ResetIconState(frameData)

    frameData.skinVer = nil
    frameData.customIcon = nil
    frameData.customSpellID = nil
    frameData.customKey = nil
    frameData.storedValue = nil
    frameData.isItemByPrefix = nil
    frameData.iconType = nil
    frameData.itemID = nil
    frameData.trackedBuff = nil
    frameData.anchor = nil
    frameData.sizeW = nil
    frameData.sizeH = nil
    frameData.hidden = nil
    frameData.glowActive = nil
    frameData.glowType = nil
    frameData.lastCDStart = nil
    frameData._cdFingerStart = nil
    frameData._cdFingerDuration = nil
    frameData._auraExpiry = nil
    frameData._auraDuration = nil
    frameData.lastCount = nil
    frameData.lastBestTier = nil
    frameData.carriedID = nil
    frameData._manualBuff = nil
    frameData._manualStart = nil
    frameData._origTexture = nil
    frameData.hasCharges = nil
    frameData.countFont = nil
    frameData.countFontNil = nil
    BUI.IconEngine.ResetVisual(icon.Icon, icon.Cooldown)
    icon.Count = nil
    if icon._chargeText then
        icon._chargeText:SetText("")
        icon._chargeText:Hide()
    end
    poolCount = poolCount + 1
    pool[poolCount] = icon
end

local function ParkIcon(icon)
    CDM.StopProcGlow(icon)
    UnwatchIcon(icon)
    icon:Hide()
    icon:ClearAllPoints()
    local frameData = FrameData[icon]
    frameData.parked = true
    frameData.hidden = nil
    frameData.hiddenParked = nil
end

local spellToItemID = {}
local cacheValid = false
local carriedItems = {}
local watched = { items = {}, spells = {}, seeded = {}, changed = false, derive = true }

local familyData = {}
local familyKeyMemo = {}
local familyMembersCache = {}
local pendingItems = {}
local itemLoadRegistered = false
local ScheduleBagRescan

local RefreshBarsAfterItemLoad = BUI.Dispatcher.New(function()
    BUI.CustomBars.RefreshAllBars()
end)

local function OnItemDataLoaded(_, itemID, success)
    if not pendingItems[itemID] then return end
    pendingItems[itemID] = nil
    if not success then return end
    watched.derive = true
    cacheValid = false
    ScheduleBagRescan()
    RefreshBarsAfterItemLoad()
end

local function RequestItemData(id)
    if pendingItems[id] then return end
    pendingItems[id] = true
    C_Item.RequestLoadItemDataByID(id)
    if itemLoadRegistered then return end
    itemLoadRegistered = true
    BUI.Events:Register('ITEM_DATA_LOAD_RESULT', 'CDM.Custom.ItemLoad', OnItemDataLoaded)
end

local function IsPotionItem(itemID)
    if not itemID then return false end
    local _, _, _, _, _, itemClass, itemSubclass = C_Item.GetItemInfoInstant(itemID)
    return itemClass == Enum.ItemClass.Consumable
        and (itemSubclass == Enum.ItemConsumableSubclass.Potion
          or itemSubclass == Enum.ItemConsumableSubclass.Flasksphials)
end

local function GetFamilyKey(id)
    local memo = familyKeyMemo[id]
    if memo ~= nil then return memo or nil end
    if not IsPotionItem(id) then
        familyKeyMemo[id] = false
        return nil
    end
    local itemName = C_Item.GetItemInfo(id)
    if itemName then
        local key = itemName:gsub("|[AT][^|]-|[at]", ""):match("^(.-)%s*$") or itemName
        familyKeyMemo[id] = key
        return key
    end
    RequestItemData(id)
end

local function ItemUseSpell(id)
    local spellID, settled = GetItemSpellID(id)
    if not settled then RequestItemData(id) end
    return spellID
end

local LINKED_ANCHORS = {
    { 241308, 245897 },
    { 241288, 245902 },
    { 241292, 245910 },
    { 241294, 245904 },
    { 241296, 245900 },
    { 241300, 245916 },
    { 241304, 271883 },
}

local linkedPartners = {}
for _, group in ipairs(LINKED_ANCHORS) do
    for _, anchor in ipairs(group) do
        local partners = {}
        for _, other in ipairs(group) do
            if other ~= anchor then partners[#partners + 1] = other end
        end
        linkedPartners[anchor] = partners
        linkedPartners[anchor + 1] = partners
    end
end

local function TrackCarried(itemID)
    if watched.seeded[itemID] then return end
    watched.seeded[itemID] = true
    watched.items[itemID] = true
    cacheValid = false
    if IsPotionItem(itemID) then
        for nearbyID = itemID - 4, itemID + 4 do
            if nearbyID > 0 and IsPotionItem(nearbyID) then watched.items[nearbyID] = true end
        end
    end
    local partners = linkedPartners[itemID]
    if partners then
        for index = 1, #partners do TrackCarried(partners[index]) end
    end
end

local function ResolveItemSpell(spellID)
    local spellName = C_Spell.GetSpellName(spellID)
    local itemID = spellName and C_Item.GetItemInfoInstant(spellName)
    if not itemID then return end
    TrackCarried(itemID)
    if ItemUseSpell(itemID) == spellID then watched.spells[spellID] = true end
end

local function TrackItemSpell(spellID)
    if watched.spells[spellID] ~= nil then return end
    watched.spells[spellID] = false
    if C_Item.GetItemInfoInstant(spellID) then TrackCarried(spellID) end
    ResolveItemSpell(spellID)
end

local function ReadCarried()
    for spellID, resolved in pairs(watched.spells) do
        if not resolved then ResolveItemSpell(spellID) end
    end
    for itemID in pairs(watched.items) do
        local carried = C_Item.GetItemCount(itemID) > 0 or nil
        if carried ~= carriedItems[itemID] then
            carriedItems[itemID] = carried
            watched.changed = true
            watched.derive = true
        end
    end
end

local function DeriveItemLookups()
    wipe(spellToItemID)
    wipe(familyData)
    wipe(familyMembersCache)

    for id in pairs(carriedItems) do
        local itemSpellID = ItemUseSpell(id)
        if itemSpellID then spellToItemID[itemSpellID] = id end

        local familyKey = GetFamilyKey(id)
        if familyKey then
            local family = familyData[familyKey]
            if not family then
                family = { icon = id, breakdown = {} }
                familyData[familyKey] = family
            end
            family.breakdown[id] = true

            local newQuality = BUI.Lookup.CraftedQuality(id)
            local currentQuality = BUI.Lookup.CraftedQuality(family.icon)
            if newQuality > currentQuality or (newQuality == currentQuality and id > family.icon) then
                family.icon = id
            end
        end
    end
end

local function RebuildItemCache()
    ReadCarried()
    if watched.derive then
        watched.derive = false
        DeriveItemLookups()
    end
    cacheValid = true
end

local function OnItemsChanged()
    cacheValid = false
end

BUI.Events:Register('BAG_UPDATE_DELAYED', 'CDM.Custom.ItemsChanged', OnItemsChanged)

local function AggregateCount(id)
    if not cacheValid then RebuildItemCache() end
    local familyKey = GetFamilyKey(id)
    if familyKey then
        local family = familyData[familyKey]
        if family then
            local sum = 0
            for memberID in pairs(family.breakdown) do sum = sum + C_Item.GetItemCount(memberID) end
            return sum, family.icon
        end
    end
    return C_Item.GetItemCount(id, true, true), id
end

local function FamilyRoot(baseKey)
    local root = baseKey
    for key in pairs(familyData) do
        if key ~= root and #key < #root and root:find(key, 1, true) then root = key end
    end
    return root
end

local function FamilyMembersFor(baseKey)
    local members = familyMembersCache[baseKey]
    if members ~= nil then
        return members or nil
    end
    local root = FamilyRoot(baseKey)
    members = false
    for key, family in pairs(familyData) do
        if key == root or key:find(root, 1, true) then
            if not members then members = {} end
            for memberID in pairs(family.breakdown) do
                members[memberID] = true
            end
        end
    end
    familyMembersCache[baseKey] = members
    return members or nil
end

local prioSeen = {}
local function AggregateCountPrio(id, prio)
    TrackCarried(id)
    local order = prio and prio.order
    if not order or #order == 0 then return AggregateCount(id) end
    if not cacheValid then RebuildItemCache() end
    local off = prio.off
    local shownID, shownCount, total, firstOn = nil, 0, 0, nil
    wipe(prioSeen)
    for versionIndex = 1, #order do
        local memberID = order[versionIndex]
        prioSeen[memberID] = true
        if not (off and off[memberID]) then
            firstOn = firstOn or memberID
            local count = C_Item.GetItemCount(memberID)
            total = total + count
            if not shownID and count > 0 then
                shownID = memberID
                shownCount = count
            end
        end
    end

    local baseKey = GetFamilyKey(id)
    local members = baseKey and FamilyMembersFor(baseKey)
    if members then
        for memberID in pairs(members) do
            if not prioSeen[memberID] then
                local memberCount = C_Item.GetItemCount(memberID)
                total = total + memberCount
                if not shownID and memberCount > 0 then
                    shownID = memberID
                    shownCount = memberCount
                end
            end
        end
    end

    if prio.combine then shownCount = total end
    return shownCount, shownID or firstOn or id
end

local function GetPotionVersions(itemID)
    TrackCarried(itemID)
    if not cacheValid then RebuildItemCache() end
    local versions, seen, keyByID, pending = {}, {}, {}, nil

    local function AddVersion(id, key)
        if seen[id] then return end
        seen[id] = true
        keyByID[id] = key
        versions[#versions + 1] = { id = id, count = C_Item.GetItemCount(id), quality = BUI.Lookup.CraftedQuality(id) }
    end

    local baseKey = GetFamilyKey(itemID)
    if not baseKey then
        pending = { itemID }
    else
        local root = FamilyRoot(baseKey)
        for key, family in pairs(familyData) do
            if key == root or key:find(root, 1, true) then
                for memberID in pairs(family.breakdown) do
                    AddVersion(memberID, key)
                end
            end
        end
    end
    AddVersion(itemID, baseKey)

    local versionIndex = 1
    while versionIndex <= #versions do
        local partners = linkedPartners[versions[versionIndex].id]
        if partners then
            for _, partner in ipairs(partners) do
                if not seen[partner] then
                    local pkey = GetFamilyKey(partner)
                    if not pkey then
                        pending = pending or {}
                        pending[#pending + 1] = partner
                    else
                        AddVersion(partner, pkey)
                    end
                end
            end
        end
        versionIndex = versionIndex + 1
    end

    local anchorCount = #versions
    for a = 1, anchorCount do
        local anchor = versions[a].id
        local anchorKey = keyByID[anchor]
        if anchorKey then
            for probeID = anchor - 4, anchor + 4 do
                if probeID > 0 and not seen[probeID] then
                    if IsPotionItem(probeID) then
                        local probeKey = GetFamilyKey(probeID)
                        if not probeKey then
                            pending = pending or {}
                            pending[#pending + 1] = probeID
                        elseif probeKey == anchorKey then
                            AddVersion(probeID, probeKey)
                        end
                    end
                end
            end
        end
    end

    local rootKey
    for _, v in ipairs(versions) do
        local key = keyByID[v.id]
        if key and (not rootKey or #key < #rootKey) then rootKey = key end
    end
    for _, v in ipairs(versions) do
        v.variant = keyByID[v.id] ~= rootKey
    end

    table.sort(versions, function(a, b)
        if a.variant ~= b.variant then return b.variant end
        if a.quality ~= b.quality then return a.quality > b.quality end
        return a.id < b.id
    end)
    return versions, pending
end

local function InvalidateCache()
    cacheValid = false
    watched.derive = true
end

local spellToItemPersist = {}

local function GetItemForSpell(spellID)
    TrackItemSpell(spellID)
    if not cacheValid then RebuildItemCache() end
    local itemID = spellToItemID[spellID]
    if itemID then
        spellToItemPersist[spellID] = itemID
        return itemID
    end
    return spellToItemPersist[spellID]
end

local IconEngine = BUI.IconEngine
local ExtractSpellItemID     = IconEngine.ExtractSpellItemID
local IsEquippedOrKnownOrInBags = IconEngine.IsEquippedOrKnownOrInBags

local function ClassifyAsSpellOrItem(id, isItemByPrefix)
    return IconEngine.ClassifyAsSpellOrItem(id, isItemByPrefix, GetItemForSpell)
end

local function IsTrackedEntryUsable(storedValue)
    local itemID = IconEngine.GetItemEntryID(storedValue)
    if itemID then TrackCarried(itemID) end
    return IconEngine.IsTrackedEntryUsable(storedValue, GetItemForSpell)
end

local function CreateChargeText(icon)
    if icon._chargeText then
        icon.Count = icon._chargeText
        return icon._chargeText
    end

    local overlay = CreateFrame("Frame", nil, icon)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(icon:GetFrameLevel() + 20)

    local text = overlay:CreateFontString(nil, "OVERLAY")
    Pixel.ApplyFont(text, 14, STANDARD_TEXT_FONT, "OUTLINE")
    text:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", Pixel.Scale(-2), Pixel.Scale(2))
    text:SetTextColor(1, 1, 1, 1)
    icon._chargeText = text
    icon.Count = text
    return text
end

local function CreateIconFrame(parent)
    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    frame:SetSize(Pixel.Scale(50), Pixel.Scale(50))
    frame.Icon = frame:CreateTexture(nil, "ARTWORK")

    local cooldown = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
    cooldown:SetScript("OnCooldownDone", CDM.OnCooldownWidgetDone)
    frame.Cooldown = cooldown

    local tooltipOverlay = CreateFrame("Frame", nil, frame)
    tooltipOverlay:SetAllPoints()
    tooltipOverlay:SetFrameLevel(frame:GetFrameLevel() + 5)
    tooltipOverlay:EnableMouse(true)
    frame._tooltipOverlay = tooltipOverlay
    tooltipOverlay:SetScript("OnEnter", function()
        local frameData = FrameData[frame]
        if not frameData or frameData.hidden then return end
        if not BUI.GetDB().cdm.showTooltips then return end
        GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
        local spellID = frameData.customSpellID
        if frameData.isItemByPrefix then
            IconEngine.SetItemTooltip(GameTooltip, spellID)
        elseif frameData.itemID and (frameData.iconType == "consumable" or frameData.iconType == "trinket") then
            IconEngine.SetItemTooltip(GameTooltip, frameData.itemID)
        else
            GameTooltip:SetSpellByID(spellID)
        end
        GameTooltip:Show()
    end)
    tooltipOverlay:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local frameData = GetFrameData(frame)
    frameData.customIcon = true
    return frame
end

local function ManualBuffActivateGlow(icon, frameData, glowConfig, remaining)
    if frameData._manualGlowActive then return end
    frameData._manualGlowActive = true
    AnnounceGlow(icon, glowConfig, remaining, frameData.customSpellID, true)
end

local function ManualBuffDeactivateGlow(icon, frameData)
    if not frameData._manualGlowActive then return end
    frameData._manualGlowActive = false
    CDM.StopProcGlow(icon)
    HideBuffWarning(icon)
end

local function ScheduleManualBuffGlow(icon, frameData, glowConfig, expiry)
    CancelManualBuffGlowTimer(frameData)
    if not glowConfig or not glowConfig.enabled then
        ManualBuffDeactivateGlow(icon, frameData)
        return
    end
    local thresh = glowConfig.threshold or 5
    local remaining = expiry - GetTime()
    local timeUntilThreshold = remaining - thresh
    local mode = glowConfig.mode or 'always'

    if mode == 'always' then
        ManualBuffActivateGlow(icon, frameData, glowConfig, remaining)
    elseif mode == 'below' then
        if timeUntilThreshold <= 0 then
            ManualBuffActivateGlow(icon, frameData, glowConfig, remaining)
        else
            ManualBuffDeactivateGlow(icon, frameData)
            Tools.ReplaceTimer(frameData, '_manualGlowTimer', timeUntilThreshold, function()
                ManualBuffActivateGlow(icon, frameData, glowConfig, thresh)
            end)
        end
    elseif mode == 'above' then
        ManualBuffActivateGlow(icon, frameData, glowConfig, remaining)
        if timeUntilThreshold > 0 then
            Tools.ReplaceTimer(frameData, '_manualGlowTimer', timeUntilThreshold, function()
                ManualBuffDeactivateGlow(icon, frameData)
            end)
        end
    end
end

local function CleanupManualBuff(icon, frameData)
    local wasShown = icon:IsShown()
    if not wasShown and frameData.lastCDStart == 0 and not frameData._manualStart and not frameData._manualGlowActive
        and not frameData._manualGlowTimer and not frameData._glowTimer and not frameData.glowActive and warningOwner ~= icon then
        return
    end
    CancelManualBuffGlowTimer(frameData)
    frameData._manualStart = nil
    frameData._manualGlowActive = nil
    local cooldown = icon.Cooldown
    cooldown:SetScript("OnCooldownDone", CDM.OnCooldownWidgetDone)
    cooldown:Clear()
    GlowManager.CancelDeferred(frameData)
    CDM.StopProcGlow(icon)
    HideBuffWarning(icon)
    frameData.lastCDStart = 0
    icon:Hide()
    if wasShown and frameData.viewerKey then CDM.MarkDirty(frameData.viewerKey) end
end

local function SyncTrackedBuff(icon, frameData)
    local trackedAura, trackedBlocked = SafeGetPlayerAura(frameData.trackedBuff)
    if frameData.viewerKey ~= "buffs" then
        local newInstanceID = trackedAura and Tools.SafeNum(trackedAura.auraInstanceID)
        if newInstanceID ~= frameData._auraInstanceID then
            if frameData._auraInstanceID then
                buffInstanceToIcon[frameData._auraInstanceID] = nil
            end
            frameData._auraInstanceID = newInstanceID
            if newInstanceID then buffInstanceToIcon[newInstanceID] = icon end
        end
    end
    local applications = trackedAura and trackedAura.applications
    ShowStacks(icon._chargeText, trackedAura and Tools.CountText(applications), applications)
    return trackedAura, trackedBlocked
end

local function UpdateIcon(icon)
    local frameData = FrameData[icon]
    if not frameData.customSpellID then return end
    local refresh = frameData._refreshClosure
    if not refresh then
        refresh = function() UpdateIcon(icon) end
        frameData._refreshClosure = refresh
    end
    local id = frameData.customSpellID
    local cooldown = icon.Cooldown
    local texture = icon.Icon
    local db = BUI.GetDB()

    if not frameData.iconType then
        local iconType, itemID = ClassifyAsSpellOrItem(id, frameData.isItemByPrefix)
        frameData.iconType = iconType
        frameData.itemID = itemID
    end

    local iconType = frameData.iconType
    local itemID = frameData.itemID

    if frameData.trackedBuff == nil then
        local tracking = CDM.GetBuffTracking(db.cdm[frameData.viewerKey])
        local resolved = tracking[frameData.storedValue] or tracking[id] or false
        frameData.trackedBuff = resolved
        if resolved and (resolved ~= id or frameData.viewerKey ~= "buffs") then
            MapBuffSpell(resolved, icon)
        end
    end

    local trackedAura, trackedBlocked
    if frameData.trackedBuff then trackedAura, trackedBlocked = SyncTrackedBuff(icon, frameData) end

    if frameData.viewerKey == "buffs" then
        local config = db.cdm.buffs
        local hiddenIcons = CDM.GetHiddenIcons(config)
        local isHidden
        if frameData.customIcon then
            isHidden = frameData.customKey and hiddenIcons[frameData.customKey]
        else
            isHidden = hiddenIcons[id] or hiddenIcons[frameData.storedValue]
        end
        if isHidden then
            if icon:IsShown() then icon:Hide() end
            return
        end

        if frameData.customIcon and not frameData.isItemByPrefix then
            local origTex = frameData._origTexture
            if not origTex then
                origTex = CDM.GetIconOverrides(config)[frameData.storedValue]
                    or GetStableSpellTexture(frameData.storedValue)
                frameData._origTexture = origTex
            end
            if origTex and texture:GetTexture() ~= origTex then
                texture:SetTexture(origTex)
            end
        end
        if frameData._manualBuff == nil then
            local manualBuffs = CDM.GetManualBuffs(config)
            frameData._manualBuff = manualBuffs[frameData.storedValue] or manualBuffs[id] or false
        end

        if frameData._manualBuff then
            local manualBuff = frameData._manualBuff
            local duration = manualBuff.duration
            if not duration or duration <= 0 then
                CleanupManualBuff(icon, frameData)
                return
            end
            local now = GetTime()
            if frameData._manualStart then
                local expiry = frameData._manualStart + duration
                if expiry > now then
                    local wasHidden = not icon:IsShown()
                    icon:Show()
                    if wasHidden then CDM.MarkDirty(frameData.viewerKey) end
                    SetColor(texture, 1, 1, 1)
                    texture:SetDesaturation(0)

                    if frameData._manualStart ~= frameData.lastCDStart then
                        frameData.lastCDStart = frameData._manualStart
                        cooldown:SetCooldown(frameData._manualStart, duration)
                        cooldown:SetScript("OnCooldownDone", function()
                            CleanupManualBuff(icon, frameData)
                        end)
                        ScheduleManualBuffGlow(icon, frameData, manualBuff.glow, expiry)
                    end
                    return
                end
                CleanupManualBuff(icon, frameData)
                return
            end

            CleanupManualBuff(icon, frameData)
            return
        end

        local aura, auraBlocked = trackedAura, trackedBlocked

        if not aura and (frameData.isItemByPrefix or iconType == "consumable" or iconType == "trinket") then
            local itemSpellID = ItemUseSpell(itemID or id)
            if itemSpellID then
                MapBuffSpell(itemSpellID, icon)
                local a, blocked = SafeGetPlayerAura(itemSpellID)
                aura = a
                auraBlocked = auraBlocked or blocked
            end
        end

        if not aura and not itemID then
            local a, blocked = SafeGetPlayerAura(id)
            aura = a
            auraBlocked = auraBlocked or blocked
            if not aura then
                local overrideID = Tools.GetOverrideSpell(id)
                if overrideID ~= id then
                    WatchBuffOverride(icon, frameData, overrideID)
                    a, blocked = SafeGetPlayerAura(overrideID)
                    aura = a
                    auraBlocked = auraBlocked or blocked
                end
            end
        end

        if not aura and auraBlocked then return end

        if aura then
            frameData._cdFingerStart = nil
            frameData._cdFingerDuration = nil
            if not icon:IsShown() then
                icon:Show()
                CDM.MarkDirty(frameData.viewerKey)
                SetColor(texture, 1, 1, 1)
                texture:SetDesaturation(0)
            end
            local newInstanceID = Tools.SafeNum(aura.auraInstanceID)
            if newInstanceID and newInstanceID ~= frameData._auraInstanceID then
                if frameData._auraInstanceID then
                    buffInstanceToIcon[frameData._auraInstanceID] = nil
                end
                frameData._auraInstanceID = newInstanceID
                buffInstanceToIcon[newInstanceID] = icon
            end

            local expiry = Tools.SafeNum(aura.expirationTime)
            local auraDuration = Tools.SafeNum(aura.duration)
            if expiry and auraDuration then
                if expiry ~= frameData._auraExpiry or auraDuration ~= frameData._auraDuration then
                    frameData._auraExpiry = expiry
                    frameData._auraDuration = auraDuration
                    cooldown:SetCooldownFromExpirationTime(expiry, auraDuration)
                end
            elseif frameData._auraExpiry ~= 'secret' then
                frameData._auraExpiry = 'secret'
                frameData._auraDuration = nil
            end
            local manualBuff = frameData._manualBuff
            local glowConfig = manualBuff and manualBuff.glow
            local remaining = expiry and (expiry - GetTime()) or nil
            if glowConfig and glowConfig.enabled and remaining == nil then
                if glowConfig.mode == 'always' then
                    CDM.StartProcGlow(icon, glowConfig)
                else
                    CDM.StopProcGlow(icon)
                    HideBuffWarning(icon)
                end
            elseif glowConfig and glowConfig.enabled then
                local thresh = glowConfig.threshold or 5
                local shouldGlow = glowConfig.mode == 'always'
                    or (glowConfig.mode == 'below' and remaining <= thresh)
                    or (glowConfig.mode == 'above' and remaining >= thresh)

                if shouldGlow then
                    AnnounceGlow(icon, glowConfig, remaining, id, false)
                else
                    CDM.StopProcGlow(icon)
                    HideBuffWarning(icon)
                    if glowConfig.mode == 'below' and remaining > thresh and (not frameData._glowTimer or frameData._deferredGlowExpiry ~= expiry) then
                        frameData._deferredGlowCfg = glowConfig
                        frameData._deferredGlowSpellID = id
                        frameData._deferredGlowExpiry = expiry
                        GlowManager.ScheduleDeferred(frameData, remaining - thresh, function()
                            DeferredGlowActivate(icon, frameData)
                        end)
                    end
                end
            end
            if not frameData.trackedBuff then
                ShowStacks(icon._chargeText, Tools.GetAuraStacksText('player', aura.auraInstanceID), aura.applications)
            end
            return
        end

        frameData._auraExpiry = nil
        frameData._auraDuration = nil
        if frameData._auraInstanceID then
            buffInstanceToIcon[frameData._auraInstanceID] = nil
            frameData._auraInstanceID = nil
        end
        GlowManager.ResetIconState(frameData)
        local wasShown = icon:IsShown()
        CDM.StopProcGlow(icon)
        HideBuffWarning(icon)
        if wasShown then icon:Hide() end
        if frameData.lastCDStart ~= 0 then frameData.lastCDStart = 0; cooldown:Clear() end
        if wasShown then CDM.MarkDirty(frameData.viewerKey) end
        return
    end

    if iconType == "trinket" then
        local checkID = itemID or id
        IconEngine.ApplyTrinketVisual(texture, cooldown, checkID, ItemUseSpell(checkID), refresh, icon._chargeText)
        return
    end

    if iconType == "consumable" then
        local checkID = itemID or id
        local count, bestID = AggregateCountPrio(checkID, frameData.potionPrio)
        if not frameData.trackedBuff then
            if count ~= frameData.lastCount then
                frameData.lastCount = count
                icon._chargeText:SetText(count)
            end
            icon._chargeText:Show()
        end
        if bestID ~= frameData.lastBestTier then
            frameData.lastBestTier = bestID
            local iconTexture = C_Item.GetItemIconByID(bestID)
            if iconTexture then texture:SetTexture(iconTexture) end
        end
        frameData.carriedID = bestID

        IconEngine.ApplyItemVisual(texture, cooldown, count, bestID, refresh)
        return
    end

    local cdInfo = C_Spell.GetSpellCooldown(id)
    if frameData.hasCharges == nil then
        frameData.hasCharges = C_Spell.GetSpellCharges(id) ~= nil
    end
    if not IconEngine.SpellCooldownChanged(frameData, id, frameData.hasCharges, cdInfo) then
        local _, notEnoughPower = C_Spell.IsSpellUsable(id)
        if not IsSecret(notEnoughPower) and notEnoughPower ~= texture._lastNotEnoughPower then
            texture._lastNotEnoughPower = notEnoughPower
            local tint = notEnoughPower and 0.5 or 1
            SetColor(texture, tint, tint, tint)
        end
        return
    end

    local isUsable, notEnoughPower = C_Spell.IsSpellUsable(id)
    if IsSecret(notEnoughPower) then notEnoughPower = false end
    texture._lastNotEnoughPower = notEnoughPower
    if not IsSecret(isUsable) then
        frameData._usableKey = (isUsable and 1 or 0) + (notEnoughPower and 2 or 0)
    end
    local tint = notEnoughPower and 0.5 or 1
    SetColor(texture, tint, tint, tint)

    local charges = IconEngine.ApplySpellVisual(texture, cooldown, id, frameData.hasCharges, refresh, nil, nil, isUsable, notEnoughPower, cdInfo)
    if not frameData.trackedBuff then
        if frameData.hasCharges then
            icon._chargeText:SetText(charges ~= nil and C_StringUtil.TruncateWhenZero(charges) or "")
            icon._chargeText:Show()
        else
            icon._chargeText:Hide()
        end
    end
end

local function SetupIcon(icon, storedValue, viewerKey, index)
    local trinketSlot = IconEngine.GetTrinketSlotNumber(storedValue)
    local racialSlot = IconEngine.GetRacialSlotNumber(storedValue)
    local spellID, isItemByPrefix = ExtractSpellItemID(storedValue)

    if trinketSlot then
        if spellID and CDM.IsTrinketBlacklisted(BUI.GetDB().cdm[viewerKey], spellID) then
            spellID = nil
        end
        if not spellID then
            UnwatchIcon(icon)
            icon:Hide()
            trinketSlotIcons[icon] = true
            return
        end
    end

    if racialSlot and spellID and CDM.IsRacialBlacklisted(BUI.GetDB().cdm[viewerKey], spellID) then
        spellID = nil
    end
    if racialSlot and not spellID then
        UnwatchIcon(icon)
        icon:Hide()
        return
    end

    if not spellID then return end

    local frameData = GetFrameData(icon)

    local priorManualStart = frameData._manualStart
    UnwatchIcon(icon)
    if trinketSlot then trinketSlotIcons[icon] = true end
    frameData.customIcon = true
    frameData.customSpellID = spellID

    frameData.customKey = IconEngine.EntryKey(storedValue)
    frameData.storedValue = storedValue
    frameData.viewerKey = viewerKey
    frameData.isItemByPrefix = isItemByPrefix
    frameData.iconType = nil
    frameData._availChecked = nil
    local config = BUI.GetDB().cdm[viewerKey]
    frameData._activeChoiceID = CDM.GetChoiceNodes(config)[spellID]
    frameData.potionPrio = CDM.GetPotionPrioFor(storedValue)
    frameData.lastBestTier = nil
    frameData.carriedID = nil
    frameData.itemID = nil
    frameData.trackedBuff = nil
    frameData.hasCharges = nil
    frameData.lastCDStart = nil
    frameData.lastCount = nil
    frameData._cdFingerStart = nil
    frameData._cdFingerDuration = nil
    frameData._itemCooldownKey = nil
    frameData._manualBuff = nil

    local preservedStart = priorManualStart
    if preservedStart then
        local manualBuffs = CDM.GetManualBuffs(config)
        local entry = manualBuffs[storedValue] or manualBuffs[spellID]
        local duration = entry and entry.duration
        if not (duration and duration > 0 and GetTime() < preservedStart + duration) then
            preservedStart = nil
        end
    end
    frameData._manualStart = preservedStart

    if not preservedStart then
        frameData._manualGlowActive = nil
        ResetManualBuffOverlay(icon, frameData)
    end
    frameData._origTexture = nil
    icon.layoutIndex = 100000 + index

    local overrides = CDM.GetIconOverrides(config)
    local overrideTexture = overrides[storedValue] or overrides[spellID]

    if not overrideTexture and viewerKey == "buffs" and not isItemByPrefix then
        local manualBuffs = CDM.GetManualBuffs(config)
        local isManualBuff = manualBuffs[storedValue] or manualBuffs[spellID]
        if isManualBuff then
            local pinned = GetStableSpellTexture(storedValue)
            if pinned then
                CDM.SetIconOverride(config, storedValue, pinned)
                overrideTexture = pinned
            end
        end
    end

    if not isItemByPrefix and not overrideTexture then
        local spellKnown = IsSpellKnown(spellID)

        if viewerKey ~= "buffs" and not spellKnown and frameData._activeChoiceID then
            local activeID = frameData._activeChoiceID
            if activeID ~= spellID and IsSpellKnown(activeID) then
                spellID = activeID
                frameData.customSpellID = spellID
                frameData.customKey = IconEngine.CustomKey(spellID)
                spellKnown = true
            end
        end
        if not spellKnown and viewerKey ~= "buffs" then
            local itemCount = C_Item.GetItemCount(spellID, true)
            local equipped = IsEquippedItem(spellID)
            if not (itemCount and itemCount > 0) and not equipped then
                icon:Hide()
                return
            end
        end
    end

    local iconTexture
    if overrideTexture then
        iconTexture = overrideTexture
    elseif viewerKey == "buffs" and not isItemByPrefix then
        iconTexture = GetStableSpellTexture(storedValue) or GetStableSpellTexture(spellID)
    elseif isItemByPrefix then
        if not C_Item.IsItemDataCachedByID(spellID) then C_Item.RequestLoadItemDataByID(spellID) end
        iconTexture = C_Item.GetItemIconByID(spellID)
        frameData.itemID = spellID
    elseif IsSpellKnown(spellID) then
        iconTexture = C_Spell.GetSpellTexture(spellID)
    else
        local itemName, _, _, _, _, _, _, _, _, itemIcon = C_Item.GetItemInfo(spellID)
        local itemCount = C_Item.GetItemCount(spellID, true)
        if itemName and (itemCount > 0 or IsEquippedItem(spellID)) then
            iconTexture = itemIcon
            frameData.itemID = spellID
        else
            iconTexture = C_Spell.GetSpellTexture(spellID)
        end
    end

    icon.Icon:SetTexture(iconTexture or 134400)
    CreateChargeText(icon)

    if viewerKey ~= "buffs" then
        if frameData.itemID then
            WatchItem(frameData.itemID, icon)
        else
            WatchSpell(spellID, icon)
        end
    else
        MapBuffSpell(spellID, icon)
    end

    UpdateIcon(icon)

    if viewerKey ~= "buffs" then
        icon:Show()
    end
end

local trinketLoadPending = {}

local function ArmTrinketDataLoad(slot)
    local itemID = IconEngine.ResolveTrinketSlot(slot)
    local key = itemID or slot
    if trinketLoadPending[key] then return end
    local item
    if itemID then
        item = Item:CreateFromItemID(itemID)
    else
        if not IconEngine.TrinketSlotHasItem(slot) then return end
        item = Item:CreateFromEquipmentSlot(IconEngine.TrinketInventorySlot(slot))
    end
    if item:IsItemEmpty() then return end
    trinketLoadPending[key] = true
    item:ContinueOnItemLoad(function()
        trinketLoadPending[key] = nil
        CDM.Custom.Refresh("essential")
    end)
end

local function RefreshViewer(viewerKey)
    local db = BUI.GetDB()
    local config = db.cdm[viewerKey]
    if not config or not config.enabled then
        local registry = iconRegistry[viewerKey]
        for key, icon in pairs(registry) do
            CDM.UntrackIcon(viewerKey, icon)
            ReleaseIcon(icon)
            registry[key] = nil
        end
        wipe(icons[viewerKey])
        iconCounts[viewerKey] = 0
        return
    end

    local spells = CDM.GetCustomSpells(config)
    local viewerName = CDM.VIEWERS[viewerKey]
    local viewer = viewerName and _G[viewerName]
    if not viewer then return end

    local anchor = CDM.Anchors[viewerKey]

    local viewerIcons = icons[viewerKey]
    local oldCount = iconCounts[viewerKey]
    local registry = iconRegistry[viewerKey]
    wipe(consideredKeys)
    wipe(placedKeys)

    local alwaysShow = CDM.GetAlwaysShow(config)
    local visibleCount = 0

    local function Place(v, versionIndex)
        consideredKeys[v] = true
        local forceShow = alwaysShow[IconEngine.EntryKey(v)]
        if viewerKey == "buffs" or forceShow or IsTrackedEntryUsable(v) then
            visibleCount = visibleCount + 1
            local icon = registry[v]
            if icon then
                icon:SetParent(anchor)
            else
                icon = AcquireIcon(anchor) or CreateIconFrame(anchor)
                registry[v] = icon
            end
            viewerIcons[visibleCount] = icon
            placedKeys[v] = true
            icon:SetFrameStrata(viewer:GetFrameStrata())
            icon:SetFrameLevel(viewer:GetFrameLevel() + 1)
            SetupIcon(icon, v, viewerKey, versionIndex)
            local frameData = FrameData[icon]
            if not frameData.tracked then
                CDM.TrackIcon(viewerKey, icon)
            end
            CDM.SkinIcon(icon, config, viewerKey)

            if not frameData.anchor then
                frameData.locking = true
                icon:SetAlpha(0)
                frameData.locking = false
            end
        end
    end

    for versionIndex, v in ipairs(spells) do
        local isSlotEntry = IconEngine.GetTrinketSlotNumber(v) or IconEngine.GetRacialSlotNumber(v)
        if not isSlotEntry then
            Place(v, versionIndex)
        end
    end

    if viewerKey == "essential" then
        for slot = 1, 2 do
            local onUse, conclusive = IconEngine.IsOnUseTrinketSlot(slot)
            if onUse then Place(IconEngine.TrinketEntry(slot), 90000 + slot) end
            if not conclusive then ArmTrinketDataLoad(slot) end
        end
    end

    if viewerKey == "essential" or viewerKey == "utility" then
        Place(IconEngine.RacialEntry(1), 90010)
    end

    local manualBuffs = CDM.GetManualBuffs(config)
    local now = GetTime()
    for key, icon in pairs(registry) do
        if not placedKeys[key] then
            CDM.UntrackIcon(viewerKey, icon)
            local frameData = FrameData[icon]
            local manualStart = frameData._manualStart
            local entry = manualStart and (manualBuffs[key] or manualBuffs[frameData.customSpellID])
            local duration = entry and entry.duration
            if consideredKeys[key] or (duration and duration > 0 and now < manualStart + duration) then
                ParkIcon(icon)
            else
                ReleaseIcon(icon)
                registry[key] = nil
            end
        end
    end

    for versionIndex = visibleCount + 1, #viewerIcons do
        viewerIcons[versionIndex] = nil
    end

    iconCounts[viewerKey] = visibleCount
    if visibleCount > 0 or oldCount > 0 then
        CDM.MarkDirty(viewerKey)
    end
end

local function ConsumableCountUnchanged(frameData)
    local count, shownID = AggregateCountPrio(frameData.itemID or frameData.customSpellID, frameData.potionPrio)
    if count == frameData._countSeen and shownID == frameData._shownIDSeen then return true end
    frameData._countSeen, frameData._shownIDSeen = count, shownID
    return false
end

local function UpdateConsumableIcons(countsOnly)
    for viewerKey, viewerIcons in pairs(icons) do
        for versionIndex = 1, iconCounts[viewerKey] do
            local icon = viewerIcons[versionIndex]
            local frameData = FrameData[icon]
            if frameData.iconType == "consumable" and not (countsOnly and ConsumableCountUnchanged(frameData)) then
                UpdateIcon(icon)
            end
        end
    end
end

local function UpdateTrackedBuffIcon(icon, auraBlocked)
    local frameData = FrameData[icon]
    if frameData.viewerKey ~= "buffs" then
        if frameData.trackedBuff and frameData.customSpellID then SyncTrackedBuff(icon, frameData) end
        return
    end
    if frameData.hidden then return end
    if auraBlocked and frameData._manualBuff == false and frameData.trackedBuff == false then return end
    UpdateIcon(icon)
end

local function UpdateBufViewerIconsFull()
    local auraBlocked = Tools.AuraQueriesBlocked()
    local buffsIcons = icons.buffs
    local buffsCount = iconCounts.buffs
    for versionIndex = 1, buffsCount do
        UpdateTrackedBuffIcon(buffsIcons[versionIndex], auraBlocked)
    end
end

local function UpdateTrackedBuffOtherViewers()
    for viewerKey, viewerIcons in pairs(icons) do
        if viewerKey ~= "buffs" then
            for versionIndex = 1, iconCounts[viewerKey] do
                UpdateTrackedBuffIcon(viewerIcons[versionIndex])
            end
        end
    end
end

local function UpdateTrackedBuffIcons()
    UpdateBufViewerIconsFull()
    UpdateTrackedBuffOtherViewers()
end

local RebuildManualSpellMap, UpdateHotEventState

local function DoRefresh()
    RefreshViewer("essential")
    RefreshViewer("utility")
    RefreshViewer("buffs")
    RebuildManualSpellMap()
    watched.changed = false
    UpdateHotEventState()
end

local function UpdateIconUsable(icon)
    local frameData = FrameData[icon]
    if frameData.hidden then return end
    if frameData.iconType and frameData.iconType ~= "spell" then return end
    local isUsable, notEnoughPower = C_Spell.IsSpellUsable(frameData.customSpellID)
    if IsSecret(isUsable) or IsSecret(notEnoughPower) then return end
    local key = (isUsable and 1 or 0) + (notEnoughPower and 2 or 0)
    if frameData._usableKey == key then return end
    frameData._usableKey = key
    frameData._cdFingerStart = nil
    frameData._cdFingerDuration = nil
    UpdateIcon(icon)
end

local flushSeen = {}
local relevantIcons = {}

local function CollectRelevantIcon(icon)
    if flushSeen[icon] then return end
    flushSeen[icon] = true
    relevantIcons[#relevantIcons + 1] = icon
end

local function UpdateRelevantBuffIcons()
    wipe(flushSeen)
    wipe(relevantIcons)
    for instanceID in pairs(changedBuffInstanceIDs) do
        local icon = buffInstanceToIcon[instanceID]
        if icon then CollectRelevantIcon(icon) end
    end
    for spellID in pairs(changedBuffSpellIDs) do
        local iconSet = buffSpellToIcons[spellID]
        if iconSet then
            for icon in pairs(iconSet) do CollectRelevantIcon(icon) end
        end
    end
    wipe(changedBuffSpellIDs)
    wipe(changedBuffInstanceIDs)
    local relevantCount = #relevantIcons
    if relevantCount == 0 then return end
    local auraBlocked = Tools.AuraQueriesBlocked()
    for iconIndex = 1, relevantCount do
        UpdateTrackedBuffIcon(relevantIcons[iconIndex], auraBlocked)
    end
end

local function WalkIconSet(iconSet)
    for icon in pairs(iconSet) do
        if not flushSeen[icon] then
            flushSeen[icon] = true
            if not FrameData[icon].hidden then
                UpdateIcon(icon)
            end
        end
    end
end

local RunSpellWalk = function()
    for _, iconSet in pairs(spellMap) do WalkIconSet(iconSet) end
end

local RunChangedSpellWalk = function()
    for spellID in pairs(changedCooldownSpells) do
        local iconSet = spellMap[spellID]
        if iconSet then WalkIconSet(iconSet) end
    end
end

local function ItemCooldownUnchanged(frameData)
    local itemID = frameData.itemID or frameData.customSpellID
    local iconType = frameData.iconType
    local key, span
    if iconType == "consumable" then
        itemID = frameData.carriedID or itemID
        key = IconEngine.ItemCooldownKey(itemID)
    elseif iconType == "trinket" then
        local start, duration, enable = IconEngine.ItemCooldownState(itemID)
        if enable ~= 0 then key, span = start, duration end
    end
    if key ~= nil and itemID == frameData._itemWalkID and key == frameData._itemCooldownKey and span == frameData._itemCooldownSpan then
        return true
    end
    frameData._itemWalkID, frameData._itemCooldownKey, frameData._itemCooldownSpan = itemID, key, span
    return false
end

local function WalkItemIcon(icon)
    if flushSeen[icon] then return end
    flushSeen[icon] = true
    local frameData = FrameData[icon]
    if not frameData.hidden and not ItemCooldownUnchanged(frameData) then UpdateIcon(icon) end
end

local RunItemWalk = function()
    for _, iconSet in pairs(itemMap) do
        for icon in pairs(iconSet) do WalkItemIcon(icon) end
    end
    for _, iconSet in pairs(spellMap) do
        for icon in pairs(iconSet) do
            if FrameData[icon].itemID then WalkItemIcon(icon) end
        end
    end
end

local RunUsableWalk = function()
    for _, iconSet in pairs(spellMap) do
        for icon in pairs(iconSet) do
            UpdateIconUsable(icon)
        end
    end
end

local function FlushDispatch()
    if spellCooldownPending or itemCooldownPending or next(changedCooldownSpells) then
        wipe(flushSeen)
        if spellCooldownPending then
            spellCooldownPending = false
            RunSpellWalk()
            usablePending = false
        elseif next(changedCooldownSpells) then
            RunChangedSpellWalk()
        end
        wipe(changedCooldownSpells)
        if itemCooldownPending then
            itemCooldownPending = false
            RunItemWalk()
        end
    end
    if itemCountPending or itemUsablePending then
        local countsOnly = not itemUsablePending
        itemCountPending, itemUsablePending = false, false
        UpdateConsumableIcons(countsOnly)
    end
    if usablePending then
        usablePending = false
        RunUsableWalk()
    end
    if auraPending then
        auraPending = false
        if needsFullBuffScan then
            needsFullBuffScan = false
            wipe(changedBuffSpellIDs)
            wipe(changedBuffInstanceIDs)
            UpdateTrackedBuffIcons()
        else
            UpdateRelevantBuffIcons()
        end
    end
end

local QueueDispatch = BUI.Dispatcher.New(FlushDispatch)

local function FlushBagUpdate()
    if not cacheValid then RebuildItemCache() end

    if watched.changed then
        DoRefresh()
        CDM.MarkAllDirty()
    else
        UpdateConsumableIcons()
    end
end

ScheduleBagRescan = BUI.Dispatcher.New(FlushBagUpdate)

local manualSpellMap = {}

local function AddToManualSpellMap(spellID, icon)
    if not spellID then return end
    if not manualSpellMap[spellID] then manualSpellMap[spellID] = {} end
    local list = manualSpellMap[spellID]
    for _, existing in ipairs(list) do if existing == icon then return end end
    list[#list + 1] = icon
end

RebuildManualSpellMap = function()
    wipe(manualSpellMap)
    local buffsIcons = icons.buffs
    local buffsCount = iconCounts.buffs
    for versionIndex = 1, buffsCount do
        local icon = buffsIcons[versionIndex]
        if icon then
            local frameData = FrameData[icon]
            if frameData and frameData._manualBuff then
                local rawID = frameData.customSpellID
                AddToManualSpellMap(rawID, icon)

                if frameData.isItemByPrefix or frameData.iconType == "consumable" or frameData.iconType == "trinket" then
                    AddToManualSpellMap(ItemUseSpell(frameData.itemID or rawID), icon)
                end
            end
        end
    end
end

local function OnSpellCastSucceeded(spellID)
    if not spellID then return end
    if IsSecret(spellID) then return end
    local matched = manualSpellMap[spellID]
    if not matched then return end
    local now = GetTime()
    for _, icon in ipairs(matched) do
        FrameData[icon]._manualStart = now
        UpdateIcon(icon)
    end
end

local GLOBAL_RECOVERY_CATEGORY = Constants.SpellCooldownConsts.GLOBAL_RECOVERY_CATEGORY

local function IsAllCooldownsUpdate(spellID, baseSpellID, startRecoveryCategory)
    if IsSecret(spellID) or IsSecret(baseSpellID) or IsSecret(startRecoveryCategory) then return true end
    return spellID == nil or startRecoveryCategory == GLOBAL_RECOVERY_CATEGORY
end

local hotEventsRegistered = false
local itemEventsRegistered = false

local function RegisterHotEvents()
    if hotEventsRegistered then return end
    hotEventsRegistered = true
    needsFullBuffScan = true
    BUI.Events:Register("SPELL_UPDATE_COOLDOWN", "CDM.Custom.Hot", function(_, spellID, baseSpellID, _, startRecoveryCategory)
        if not next(spellMap) then return end
        if IsAllCooldownsUpdate(spellID, baseSpellID, startRecoveryCategory) then
            spellCooldownPending = true
        else
            changedCooldownSpells[spellID] = true
            if baseSpellID then changedCooldownSpells[baseSpellID] = true end
        end
        QueueDispatch()
    end)
    BUI.Events:Register("SPELL_UPDATE_CHARGES", "CDM.Custom.Charges", function()
        if next(spellMap) then spellCooldownPending = true end
        if next(itemMap) then itemCountPending = true end
        if spellCooldownPending or itemCountPending then QueueDispatch() end
    end)
    BUI.Events:Register("SPELL_UPDATE_USABLE", "CDM.Custom.Usable", function()
        if not next(spellMap) then return end
        usablePending = true
        QueueDispatch()
    end)
    BUI.Events:RegisterUnit("UNIT_AURA", "player", "CDM.Custom.Aura", function(_, _, updateInfo)
        if iconCounts.buffs == 0 and not next(buffSpellToIcons) then return end
        auraPending = true
        local fullUpdate, addedSpellIDs, changedInstanceIDs = Tools.ReadAuraUpdate(updateInfo)
        if fullUpdate then
            needsFullBuffScan = true
        elseif not needsFullBuffScan then
            for index = 1, #addedSpellIDs do changedBuffSpellIDs[addedSpellIDs[index]] = true end
            for index = 1, #changedInstanceIDs do changedBuffInstanceIDs[changedInstanceIDs[index]] = true end
        end
        QueueDispatch()
    end)
    BUI.Events:RegisterUnit("UNIT_SPELLCAST_SUCCEEDED", "player", "CDM.Custom.Cast", function(event, unit, castGUID, spellID)
        OnSpellCastSucceeded(spellID)
    end)
end

local function UnregisterHotEvents()
    if not hotEventsRegistered then return end
    hotEventsRegistered = false
    BUI.Events:Unregister("SPELL_UPDATE_COOLDOWN", "CDM.Custom.Hot")
    BUI.Events:Unregister("SPELL_UPDATE_CHARGES", "CDM.Custom.Charges")
    BUI.Events:Unregister("SPELL_UPDATE_USABLE", "CDM.Custom.Usable")
    BUI.Events:Unregister("UNIT_AURA", "CDM.Custom.Aura")
    BUI.Events:Unregister("UNIT_SPELLCAST_SUCCEEDED", "CDM.Custom.Cast")
end

local function OnItemUsableChanged()
    itemUsablePending = true
    QueueDispatch()
end

local function RegisterItemEvents()
    if itemEventsRegistered then return end
    itemEventsRegistered = true
    local function OnItemCooldown()
        itemCooldownPending = true
        QueueDispatch()
    end
    BUI.Events:Register("BAG_UPDATE_COOLDOWN", "CDM.Custom.BagCD", OnItemCooldown)
    BUI.Events:Register("SPELL_UPDATE_COOLDOWN", "CDM.Custom.ItemCD", OnItemCooldown)
    BUI.Events:Register("BAG_UPDATE_DELAYED", "CDM.Custom.BagDelayed", ScheduleBagRescan)
    BUI.Events:Register("PLAYER_REGEN_DISABLED", "CDM.Custom.ItemUsable", OnItemUsableChanged)
    BUI.Events:Register("PLAYER_REGEN_ENABLED", "CDM.Custom.ItemUsable", OnItemUsableChanged)
end

local function UnregisterItemEvents()
    if not itemEventsRegistered then return end
    itemEventsRegistered = false
    BUI.Events:Unregister("BAG_UPDATE_COOLDOWN", "CDM.Custom.BagCD")
    BUI.Events:Unregister("SPELL_UPDATE_COOLDOWN", "CDM.Custom.ItemCD")
    BUI.Events:Unregister("BAG_UPDATE_DELAYED", "CDM.Custom.BagDelayed")
    BUI.Events:Unregister("PLAYER_REGEN_DISABLED", "CDM.Custom.ItemUsable")
    BUI.Events:Unregister("PLAYER_REGEN_ENABLED", "CDM.Custom.ItemUsable")
end

UpdateHotEventState = function()
    if iconCounts.essential > 0 or iconCounts.utility > 0 or iconCounts.buffs > 0 then
        RegisterHotEvents()
    else
        UnregisterHotEvents()
    end

    if next(itemMap) or next(trinketSlotIcons) or next(watched.items) or next(watched.spells) then
        RegisterItemEvents()
    else
        UnregisterItemEvents()
    end
end

local function OnEnteringWorld()
    InvalidateCache()
    DoRefresh()
end

local RefreshAfterEquip = BUI.Dispatcher.New(function()
    DoRefresh()
    CDM.UpdateShowOnlyOnCDWatcher()
end)

CDM.Custom = {}

function CDM.Custom.RegisterEvents()
    BUI.Events:Register("PLAYER_ENTERING_WORLD", "CDM.Custom.PEW", OnEnteringWorld)
    BUI.Events:Register("PLAYER_EQUIPMENT_CHANGED", "CDM.Custom.Equip", RefreshAfterEquip)
    BUI.Events:OnTalentBurst("CDM.Custom", DoRefresh)
end

CDM.Custom.IsPotionItem = IsPotionItem

CDM.Custom.GetPotionVersions = GetPotionVersions
CDM.Custom.GetCraftedQualityInfo = BUI.Lookup.CraftedQuality
CDM.Custom.AggregateCountPrio = AggregateCountPrio

IconEngine.SetBagResolver(GetItemForSpell)

function CDM.Custom.Refresh(viewerKey)
    if viewerKey then
        RefreshViewer(viewerKey)
        if viewerKey == "buffs" then RebuildManualSpellMap() end
        UpdateHotEventState()
    else
        DoRefresh()
    end
end

function CDM.Custom.IsEquippedOrKnownOrInBagsIcon(icon)
    local frameData = FrameData[icon]
    if not frameData.customSpellID then return true end
    if frameData._availChecked then return frameData._availResult end
    frameData._availChecked = true

    if not frameData.iconType then
        local iconType, itemID = ClassifyAsSpellOrItem(frameData.customSpellID, frameData.isItemByPrefix)
        frameData.iconType = iconType
        frameData.itemID = itemID
    end
    if frameData.isItemByPrefix then
        frameData._availResult = IsEquippedOrKnownOrInBags(frameData.iconType, frameData.customSpellID, frameData.itemID)
        return frameData._availResult
    end
    if not Tools.IsSpellUsable(frameData.customSpellID) and frameData.iconType ~= "trinket" then
        local activeID = frameData._activeChoiceID
        if activeID and activeID ~= frameData.customSpellID and Tools.IsSpellUsable(activeID) then
            frameData.customSpellID = activeID
            frameData.customKey = IconEngine.CustomKey(activeID)
            frameData.iconType = nil
            frameData.itemID = nil
        else
            frameData._availResult = false
            return false
        end
    end
    frameData._availResult = IsEquippedOrKnownOrInBags(frameData.iconType, frameData.customSpellID, frameData.itemID)
    return frameData._availResult
end

function CDM.Custom.GetIcons(viewerKey)
    return icons[viewerKey], iconCounts[viewerKey]
end

CDM.Custom.IsTrackedEntryUsable = IsTrackedEntryUsable
CDM.Custom.UpdateIcon = UpdateIcon

BUI.Perf.Track('CDM.Custom.Flush', FlushDispatch)
BUI.Perf.Track('CDM.Custom.SpellWalk', RunSpellWalk)
BUI.Perf.Track('CDM.Custom.ChangedSpellWalk', RunChangedSpellWalk)
BUI.Perf.Track('CDM.Custom.ItemWalk', RunItemWalk)
BUI.Perf.Track('CDM.Custom.UsableWalk', RunUsableWalk)
BUI.Perf.Track('CDM.Custom.UpdateTrackedBuffIcons', UpdateTrackedBuffIcons)
BUI.Perf.Track('CDM.Custom.UpdateRelevantBuffIcons', UpdateRelevantBuffIcons)
BUI.Perf.Track('CDM.Custom.UpdateConsumableIcons', UpdateConsumableIcons)
BUI.Perf.Track('CDM.Custom.RebuildItemCache', RebuildItemCache)
BUI.Perf.Track('CDM.Custom.FlushBagUpdate', FlushBagUpdate)
BUI.Perf.Track('CDM.Custom.AggregateCountPrio', AggregateCountPrio)
BUI.Perf.Track('CDM.Custom.GetPotionVersions', GetPotionVersions)
BUI.Perf.Track('CDM.Custom.DoRefresh', DoRefresh)
BUI.Perf.Track('CDM.Custom.RefreshViewer', RefreshViewer)
BUI.Perf.Track('CDM.Custom.SetupIcon', SetupIcon)
BUI.Perf.Track('CDM.Custom.UpdateIcon', UpdateIcon)
