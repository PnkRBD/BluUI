local _, BUI = ...

local ipairs, pairs, wipe = ipairs, pairs, wipe
local UnitIsDeadOrGhost = UnitIsDeadOrGhost

local Events = BUI.Events
local IconEngine = BUI.IconEngine
local IsSecret, SafeNum = BUI.Tools.IsSecretValue, BUI.Tools.SafeNum

local CDM = {}
BUI.CDM = CDM

CDM.VIEWERS = {
	essential = 'EssentialCooldownViewer',
	utility = 'UtilityCooldownViewer',
	buffs = 'BuffIconCooldownViewer',
}
CDM.VIEWER_KEYS = { 'essential', 'utility', 'buffs' }
-- the two with cooldowns on them, only those have key texts
CDM.COOLDOWN_KEYS = { 'essential', 'utility' }
CDM.ViewerNameToKey = tInvert(CDM.VIEWERS)

CDM.PreviewIcons = { 136048, 135994, 136018, 135936, 136085, 136074, 135932 }
CDM.SIZE_SETTINGS = { iconWidth = true, iconHeight = true, zoom = true, keepAspectRatio = true }

CDM.state = { initialized = false, skinVersion = 1 }

local DARK_SHADE = 0.4
local GAME_BUILD = select(2, GetBuildInfo())

local CATEGORIES = {
	essential = Enum.CooldownViewerCategory.Essential,
	utility = Enum.CooldownViewerCategory.Utility,
	buffs = Enum.CooldownViewerCategory.TrackedBuff,
}

-- these go to essential and utility together when the two are synced
local SYNCED_SETTINGS = {
	iconWidth = true, iconHeight = true, spacing = true, zoom = true,
	rowGrowth = true, vertical = true, borderSize = true, borderColor = true,
	textSize = true, textPosition = true, textOffsetX = true, textOffsetY = true, textColor = true,
	cooldownTextSize = true, cooldownTextPosition = true,
	cooldownTextOffsetX = true, cooldownTextOffsetY = true, cooldownTextColor = true,
	showCooldownDecimals = true, cooldownDecimalThreshold = true,
	cooldownWarnSeconds = true, cooldownWarnColor = true,
	centerHorizontally = true, iconsPerRow = true,
	row2Count = true, row3Count = true, capRows = true,
	showFlash = true, showEdge = true,
	reverseSwipe = true, swipeColor = true, keepAspectRatio = true,
}

local RACIALS = tInvert({
	7744, 20549, 20572, 20577, 20589, 20594, 25046, 26297, 28730, 28880, 33697, 33702, 50613,
	58984, 59542, 59543, 59544, 59545, 59547, 59548, 59752, 68992, 69041, 69070, 69179, 80483,
	87840, 107079, 121093, 129597, 155145, 202719, 232633, 255647, 255654, 256948, 260364, 265221,
	274738, 280870, 287712, 291944, 292380, 312411, 312924, 357214, 358267, 368970, 369536,
	436344, 1237885, 1238686,
})

-- everything we know about a frame, nothing gets written on Blizzard's own
local FrameData = setmetatable({}, { __mode = 'k' })
CDM.FrameData = FrameData

local function GetFrameData(frame)
	local data = FrameData[frame]
	if not data then
		data = {}
		FrameData[frame] = data
	end
	return data
end
CDM.GetFrameData = GetFrameData

function CDM.GetSettings(key)
	return BUI.GetDB().cdm[key]
end

-- going off takes a reload, so one we already hooked stays on until then
function CDM.IsViewerEnabled(key)
	return CDM.GetSettings(key).enabled or FrameData[CDM.Viewer(key)] ~= nil
end

function CDM.GetContextualOpacity()
	return BUI.Visibility.GetContextualOpacity('CDM')
end

local buildKey, buildKeySpec

function CDM.GetBuildKey()
	local spec = C_SpecializationInfo.GetSpecialization()
	if buildKey and spec == buildKeySpec then return buildKey end
	local specID = spec and C_SpecializationInfo.GetSpecializationInfo(spec)
	if not specID then return '0' end
	buildKey, buildKeySpec = tostring(specID), spec
	return buildKey
end

local tracked = { essential = {}, utility = {}, buffs = {} }
local trackedCount = { essential = 0, utility = 0, buffs = 0 }
local churn = { essential = 0, utility = 0, buffs = 0 }
local trackedListeners = {}
local lastTrackSeq = 0

function CDM.OnTrackedIconsChanged(callback)
	table.insert(trackedListeners, callback)
end

local function TrackedChanged(key)
	churn[key] = churn[key] + 1
	CDM.InvalidateIconCache(key)
	for _, callback in ipairs(trackedListeners) do callback(key) end
end

function CDM.GetIconChurn(key)
	return churn[key]
end

function CDM.GetTrackedIcons(key)
	return tracked[key], trackedCount[key]
end

function CDM.UntrackIcon(key, icon)
	local frameData = FrameData[icon]
	if not frameData or frameData.tracked ~= key then return end

	-- the last one takes its place
	local list, count = tracked[key], trackedCount[key]
	local last = list[count]
	list[frameData.trackIndex] = last
	FrameData[last].trackIndex = frameData.trackIndex
	list[count] = nil
	trackedCount[key] = count - 1

	frameData.trackIndex, frameData.tracked = nil, nil
	TrackedChanged(key)
end

function CDM.TrackIcon(key, icon)
	local frameData = GetFrameData(icon)
	if frameData.tracked == key then return end
	if frameData.tracked then CDM.UntrackIcon(frameData.tracked, icon) end

	if not frameData.trackSeq then
		lastTrackSeq = lastTrackSeq + 1
		frameData.trackSeq = lastTrackSeq
	end

	local count = trackedCount[key] + 1
	tracked[key][count] = icon
	trackedCount[key] = count
	frameData.trackIndex, frameData.tracked = count, key
	TrackedChanged(key)
end

function CDM.ForAllIcons(callback)
	for _, key in ipairs(CDM.VIEWER_KEYS) do
		if CDM.IsViewerEnabled(key) then
			local list = tracked[key]
			for index = 1, trackedCount[key] do callback(list[index], key) end
		end
	end
end

function CDM.CooldownSpellIDs(cooldownInfo)
	if not cooldownInfo then return nil, nil end
	return SafeNum(cooldownInfo.spellID), SafeNum(cooldownInfo.overrideSpellID)
end

function CDM.IconMatchesSpell(icon, spellID)
	local cooldownInfo = icon.cooldownInfo
	if not cooldownInfo then return false end
	local baseID, overrideID = CDM.CooldownSpellIDs(cooldownInfo)
	if overrideID == spellID or baseID == spellID then return true end

	local linked = cooldownInfo.linkedSpellIDs
	if not linked or IsSecret(linked) then return false end
	for index = 1, #linked do
		if not IsSecret(linked[index]) and linked[index] == spellID then return true end
	end
	return false
end

function CDM.FindIconForSpell(spellID, skipBuffs)
	for _, key in ipairs(CDM.VIEWER_KEYS) do
		if CDM.IsViewerEnabled(key) and not (skipBuffs and key == 'buffs') then
			local list = tracked[key]
			for index = 1, trackedCount[key] do
				if CDM.IconMatchesSpell(list[index], spellID) then return list[index] end
			end
		end
	end
	return nil
end

function CDM.GetStableSpellID(icon)
	local frameData = FrameData[icon]
	local ownID = frameData and (frameData.storedValue or frameData.customSpellID)
	if ownID then return ownID end
	local baseID, overrideID = CDM.CooldownSpellIDs(icon.cooldownInfo)
	return baseID or overrideID
end

function CDM.GetSortKey(icon)
	local frameData = FrameData[icon]
	if frameData and frameData.customIcon and frameData.customKey then return frameData.customKey end
	return CDM.GetStableSpellID(icon)
end

function CDM.IsRacialSpell(spellID)
	return RACIALS[spellID] ~= nil
end

local knownRacials

function CDM.KnownRacials()
	if knownRacials then return knownRacials end
	knownRacials = {}
	for spellID in pairs(RACIALS) do
		if C_SpellBook.IsSpellKnown(spellID) then table.insert(knownRacials, spellID) end
	end
	table.sort(knownRacials)
	return knownRacials
end

local function ForgetKnownRacials()
	knownRacials = nil
end

function CDM.ResolveRacialSlot(slot)
	return CDM.KnownRacials()[slot]
end

IconEngine.IsRacialSpell = CDM.IsRacialSpell
IconEngine.SetRacialSlotResolver(CDM.ResolveRacialSlot)

-- spells per spec, saved because walking them all is slow. a new game build starts over
local spellStore

local function SpellStore()
	if spellStore then return spellStore end
	local saved = BUI.db.global
	saved.cdmSpecCache = saved.cdmSpecCache or {}
	spellStore = saved.cdmSpecCache
	for key, spells in pairs(spellStore) do
		if spells.build ~= GAME_BUILD then spellStore[key] = nil end
	end
	return spellStore
end

local function SpecSpells()
	local store, key = SpellStore(), CDM.GetBuildKey()
	store[key] = store[key] or { viewers = {}, build = GAME_BUILD }
	return store[key]
end

local function ReadViewerSpells(viewerKey)
	local spells = {}
	for _, cooldownID in ipairs(C_CooldownViewer.GetCooldownViewerCategorySet(CATEGORIES[viewerKey], true)) do
		local cooldownInfo = C_CooldownViewer.GetCooldownViewerCooldownInfo(cooldownID)
		if cooldownInfo and cooldownInfo.spellID then spells[cooldownInfo.spellID] = true end
	end
	return spells
end

function CDM.IsBlizzardCDMSpell(spellID, viewerKey)
	local viewers = SpecSpells().viewers
	viewers[viewerKey] = viewers[viewerKey] or ReadViewerSpells(viewerKey)
	return viewers[viewerKey][spellID] == true
end

-- there's no list to ask for, so count up until nothing answers for a while
local function ReadClassSpells()
	local spells, misses = {}, 0
	for cooldownID = 1, 1500 do
		local cooldownInfo = C_CooldownViewer.GetCooldownViewerCooldownInfo(cooldownID)
		misses = cooldownInfo and 0 or misses + 1
		if misses > 200 then break end
		if cooldownInfo then
			if cooldownInfo.spellID then spells[cooldownInfo.spellID] = true end
			for _, linkedID in ipairs(cooldownInfo.linkedSpellIDs) do spells[linkedID] = true end
		end
	end
	return spells
end

local function IsClassSpell(spellID)
	local spells = SpecSpells()
	spells.class = spells.class or ReadClassSpells()
	return spells.class[spellID] == true
end

function CDM.InvalidateClassSpellCache()
	SpellStore()[CDM.GetBuildKey()] = nil
end

local function ItemTag(storedValue)
	local slot = IconEngine.GetTrinketSlotNumber(storedValue)
	if slot then return not IconEngine.ResolveTrinketSlot(slot) and 'Empty Slot' or nil end

	local itemID = IconEngine.GetItemEntryID(storedValue) or tonumber(storedValue)
	local equipLocation = itemID and select(4, C_Item.GetItemInfoInstant(itemID))
	return equipLocation == 'INVTYPE_TRINKET' and 'Not Equipped' or 'Not In Bags'
end

local function SpellTag(spellID)
	if not spellID then return 'Unknown' end
	if not C_Spell.GetSpellName(spellID) then return 'Unknown Spell' end
	if C_SpellBook.IsSpellKnown(spellID) then return nil end
	if RACIALS[spellID] then return 'Other Race' end
	return IsClassSpell(spellID) and 'Other Spec' or 'Unavailable'
end

function CDM.GetUnavailableTag(storedValue, isItemID)
	if CDM.Custom.IsTrackedEntryUsable(storedValue) then return nil end
	local racialSlot = IconEngine.GetRacialSlotNumber(storedValue)
	if racialSlot then return not CDM.ResolveRacialSlot(racialSlot) and 'No Racial' or nil end
	if isItemID then return ItemTag(storedValue) end
	return SpellTag(tonumber(storedValue))
end

function CDM.NextRowSize(rowIndex, remaining, perRow, row2Count, row3Count)
	if rowIndex == 1 then return math.min(perRow, remaining) end

	local size = perRow
	if rowIndex == 2 and row2Count > 0 then
		size = row2Count
	elseif rowIndex == 3 and row3Count > 0 then
		size = row3Count
	end
	return math.min(size, remaining)
end

function CDM.RowMetrics(count, perRow, row2Count, row3Count)
	local rows, widest = 0, 0
	while count > 0 do
		rows = rows + 1
		local size = CDM.NextRowSize(rows, count, perRow, row2Count, row3Count)
		widest = math.max(widest, size)
		count = count - size
	end
	return rows, widest
end

function CDM.RowCapacity(settings)
	if not settings.capRows or settings.iconsPerRow <= 0 then return nil end
	local total = settings.iconsPerRow
	if settings.row2Count <= 0 then return total end
	return total + settings.row2Count + math.max(settings.row3Count, 0)
end

local lastAlpha = {}
local lastDead

local function FadeIcon(icon, alpha)
	local frameData = FrameData[icon]
	if frameData.hidden or frameData.parked then return end
	icon:SetAlpha(alpha)
	if not frameData.customIcon then return end
	local shade = (lastDead or icon.Icon.unusable) and DARK_SHADE or 1
	icon.Icon:SetVertexColor(shade, shade, shade)
end

local function FadeViewer(key, alpha)
	if lastAlpha[key] == alpha then return end
	lastAlpha[key] = alpha

	local anchor = CDM.Anchors[key]
	if alpha < 0.01 then
		anchor:Hide()
		anchor._opacityHidden = true
	elseif anchor._opacityHidden then
		anchor._opacityHidden = nil
		anchor:Show()
		-- no buffs up means it has to go away again
		if key == 'buffs' then CDM.MarkBuffCenterDirty() end
	end
	for index = 1, trackedCount[key] do FadeIcon(tracked[key][index], alpha) end
end

local function ClearHighlights()
	CDM.RefreshAssistHighlight()
	CDM.PressHighlight.ForceClear()
	CDM.ForAllIcons(CDM.StopProcGlow)
end

function CDM.UpdateOpacity()
	local dead = UnitIsDeadOrGhost('player')
	if dead ~= lastDead then
		lastDead = dead
		wipe(lastAlpha)
		if dead then ClearHighlights() end
	end

	local alpha = CDM.GetContextualOpacity() / 100
	for _, key in ipairs(CDM.VIEWER_KEYS) do FadeViewer(key, alpha) end
end

function CDM.HighlightsSuppressed()
	if UnitIsDeadOrGhost('player') then return true end
	if InCombatLockdown() then return false end
	return (UnitCastingInfo('player') or UnitChannelInfo('player')) ~= nil
end

function CDM.InvalidateSkinCache()
	CDM.state.skinVersion = CDM.state.skinVersion + 1
end

function CDM.NotifyAnchoredFrames()
	BUI.UnitFrames.RefreshAnchoredFrames()
	BUI.GroupFrames.RefreshPartyAnchor()
end

function CDM.RefreshAll(immediate)
	if not CDM.state.initialized then return end

	CDM.RefreshBuffOverrideCache()
	CDM.HookViewers()

	CDM.InvalidateSkinCache()
	wipe(lastAlpha)
	CDM.UpdateOpacity()

	CDM.Custom.Refresh()
	CDM.UpdateShowOnlyOnCDWatcher()
	CDM.UpdateHideWhenZeroWatcher()
	CDM.RefreshBuffBarSkin()
	CDM.ApplyAllPositions()

	if immediate then
		CDM.InvalidateIconCache()
		CDM.LayoutAllViewers()
		CDM.NotifyDependents()
		CDM.ClearDirty()
	else
		CDM.MarkAllDirty()
	end

	CDM.RefreshBuffsPreview()
	CDM.CenterBuffsNow()
end

function CDM.RefreshSkinSettings()
	CDM.RefreshAll(true)
	BUI.Anchor.OnAnchorSizeChanged()
end

function CDM.RefreshSizeSettings()
	CDM.ForAllIcons(function(icon, key)
		local settings = CDM.GetSettings(key)
		icon.Icon:SetTexCoord(CDM.GetAspectTexCoords(settings.zoom, settings.iconWidth, settings.iconHeight, settings.keepAspectRatio))
		CDM.ApplyFlashGeometry(icon, settings)
	end)
	CDM.RefreshLayoutOnly()
end

local function WriteSynced(setting, value)
	local cdm = BUI.GetDB().cdm
	if not cdm.syncViewers or not SYNCED_SETTINGS[setting] then return false end
	for _, settings in ipairs({ cdm.essential, cdm.utility }) do
		settings[setting] = value
		if setting == 'centerHorizontally' and value then settings.positionX = 0 end
	end
	return true
end

-- true when it was written to both, the options page writes its own otherwise
function CDM.SyncSetting(setting, value)
	if not WriteSynced(setting, value) then return false end
	if CDM.SIZE_SETTINGS[setting] then CDM.RefreshSizeSettings() else CDM.RefreshSkinSettings() end
	return true
end

function CDM.SyncSettingLayout(setting, value)
	if not WriteSynced(setting, value) then return false end
	CDM.RefreshLayoutOnly()
	return true
end

Events:Register('SPELLS_CHANGED', 'CDM.KnownRacials', ForgetKnownRacials)
Events:Register('PLAYER_TALENT_UPDATE', 'CDM.KnownRacials', ForgetKnownRacials)
Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'CDM.KnownRacials', ForgetKnownRacials)
Events:Register('COOLDOWN_VIEWER_TABLE_HOTFIXED', 'CDM.SpecCache', function() wipe(SpellStore()) end)
