local _, BUI = ...

local Events = BUI.Events
local SharedMedia = LibStub('LibSharedMedia-3.0')
local C_Spell, C_UnitAuras = C_Spell, C_UnitAuras
local issecretvalue = issecretvalue

local Tools = {}
BUI.Tools = Tools

Tools.STARTER_BUILD = 'Starter Build'

-- one bar per side, full from threat 2 up. 1 is only the runner-up
local AGGRO_EDGES = {
	{ 'TOPLEFT', 'TOPRIGHT', 'HORIZONTAL' },
	{ 'BOTTOMLEFT', 'BOTTOMRIGHT', 'HORIZONTAL' },
	{ 'TOPLEFT', 'BOTTOMLEFT', 'VERTICAL' },
	{ 'TOPRIGHT', 'BOTTOMRIGHT', 'VERTICAL' },
}

-- its own point, the frame's point, which way the margins push, text side
local OUTSIDE_PLACEMENTS = {
	OUTSIDE_TOPLEFT = { 'BOTTOMLEFT', 'TOPLEFT', 0, 1, 'LEFT' },
	OUTSIDE_TOP = { 'BOTTOM', 'TOP', 0, 1, 'CENTER' },
	OUTSIDE_TOPRIGHT = { 'BOTTOMRIGHT', 'TOPRIGHT', 0, 1, 'RIGHT' },
	OUTSIDE_LEFT = { 'RIGHT', 'LEFT', -1, 0, 'RIGHT' },
	OUTSIDE_RIGHT = { 'LEFT', 'RIGHT', 1, 0, 'LEFT' },
	OUTSIDE_BOTTOMLEFT = { 'TOPLEFT', 'BOTTOMLEFT', 0, -1, 'LEFT' },
	OUTSIDE_BOTTOM = { 'TOP', 'BOTTOM', 0, -1, 'CENTER' },
	OUTSIDE_BOTTOMRIGHT = { 'TOPRIGHT', 'BOTTOMRIGHT', 0, -1, 'RIGHT' },
}
local INSIDE_PLACEMENTS = {
	TOPLEFT = { 1, -1, 'LEFT' },
	TOP = { 0, -1, 'CENTER' },
	TOPRIGHT = { -1, -1, 'RIGHT' },
	LEFT = { 1, 0, 'LEFT' },
	CENTER = { 0, 0, 'CENTER' },
	RIGHT = { -1, 0, 'RIGHT' },
	BOTTOMLEFT = { 1, 1, 'LEFT' },
	BOTTOM = { 0, 1, 'CENTER' },
	BOTTOMRIGHT = { -1, 1, 'RIGHT' },
}

Tools.IsSecretValue = issecretvalue

function Tools.SafeNum(value)
	if type(value) ~= 'number' or issecretvalue(value) then return nil end
	return value
end

function Tools.SafeBool(value)
	if issecretvalue(value) then return nil end
	return value
end

function Tools.DeepCopy(original)
	if type(original) ~= 'table' then return original end
	return CopyTable(original)
end

function Tools.ReplaceTimer(holder, key, delay, callback, argument)
	if holder[key] then holder[key]:Cancel() end
	holder[key] = C_Timer.NewTimer(delay, function()
		holder[key] = nil
		callback(argument)
	end)
end

function Tools.PoolGet(pool, index, factory, parent)
	if not pool[index] then pool[index] = factory(parent) end
	return pool[index]
end

function Tools.PoolHideFrom(pool, startIndex)
	for index = startIndex, #pool do pool[index]:Hide() end
end

function Tools.PlayerCanEmpower()
	return select(2, UnitClass('player')) == 'EVOKER' or select(2, UnitRace('player')) == 'EarthenDwarf'
end

function Tools.IsInTown()
	return IsResting() and not IsInInstance()
end

function Tools.LowestDurability()
	local lowest = 100
	for slot = 1, 18 do
		local current, maximum = GetInventoryItemDurability(slot)
		if current and maximum > 0 then lowest = math.min(lowest, current / maximum * 100) end
	end
	return math.floor(lowest)
end

function Tools.ActiveLoadoutName(specID)
	if C_ClassTalents.GetStarterBuildActive() then return Tools.STARTER_BUILD end
	local configID = C_ClassTalents.GetLastSelectedSavedConfigID(specID)
	local loadout = configID and C_Traits.GetConfigInfo(configID)
	return loadout and loadout.name or 'Default Loadout'
end

function Tools.IsChatHeaderSecret(editBox)
	return editBox.header:IsAnchoringSecret()
end

function Tools.ChallengeMapForActivity(activityName)
	for _, mapID in ipairs(C_ChallengeMode.GetMapTable()) do
		local name, _, _, texture, background = C_ChallengeMode.GetMapUIInfo(mapID)
		if name and activityName:find(name, 1, true) then return name, texture, mapID, background end
	end
end

local bossNames = {}

function Tools.BossNames(mapID)
	if bossNames[mapID] then return bossNames[mapID] end
	local journalID = C_EncounterJournal.GetInstanceForGameMap(mapID)
	if not journalID then return end

	-- no names before you pick it
	EJ_SelectInstance(journalID)
	local bosses = {}
	local name = EJ_GetEncounterInfoByIndex(1, journalID)
	while name do
		table.insert(bosses, name)
		name = EJ_GetEncounterInfoByIndex(#bosses + 1, journalID)
	end
	bossNames[mapID] = bosses
	return bosses
end

function Tools.DungeonScoreColor(score)
	return C_ChallengeMode.GetDungeonScoreRarityColor(score) or HIGHLIGHT_FONT_COLOR
end

function Tools.KeystoneLevelColor(level)
	return C_ChallengeMode.GetKeystoneLevelRarityColor(level) or HIGHLIGHT_FONT_COLOR
end

-- same table every time, don't hang on to it
local groupUnits = {}

function Tools.GroupWatchUnits()
	wipe(groupUnits)
	groupUnits[1] = 'player'
	local prefix, count = 'party', GetNumSubgroupMembers()
	if IsInRaid() then prefix, count = 'raid', GetNumGroupMembers() end
	for index = 1, count do groupUnits[index + 1] = prefix .. index end
	return groupUnits
end

function Tools.IsGroupInCombat()
	local units = Tools.GroupWatchUnits()
	for index = 2, #units do
		local unit = units[index]
		if UnitExists(unit) and not UnitIsDeadOrGhost(unit) and UnitAffectingCombat(unit) then return true end
	end
	return false
end

function Tools.UnitLeadsGroup(unit)
	return unit ~= nil and UnitInParty(unit) and Tools.SafeBool(UnitIsGroupLeader(unit)) and true or false
end

function Tools.UnitAssistsGroup(unit)
	if not unit or not UnitInParty(unit) or Tools.SafeBool(UnitIsGroupLeader(unit)) then return false end
	return Tools.SafeBool(UnitIsGroupAssistant(unit)) and true or false
end

function Tools.GetUnitClassColor(unit)
	if not unit or not UnitExists(unit) then return nil end
	local _, class = UnitClass(unit)
	if issecretvalue(class) then return nil end
	local color = class and RAID_CLASS_COLORS[class]
	if color then return color.r, color.g, color.b end
end

function Tools.HookUnitTooltip(frame, AnchorFor)
	frame:HookScript('OnEnter', function(self)
		if not self.unit or not UnitExists(self.unit) or GetMouseFoci()[1] ~= self then return end
		local anchor = AnchorFor(self)
		if not anchor then return end
		GameTooltip_SetDefaultAnchor(GameTooltip, anchor)
		GameTooltip:SetUnit(self.unit)
	end)
	frame:HookScript('OnLeave', GameTooltip_Hide)
end

function Tools.IsSpellUsable(spellID)
	return spellID ~= nil and C_SpellBook.IsSpellKnown(spellID)
end

-- a bar says the spell a macro casts and not which macro it is, only the name is right
function Tools.MacroOnSlot(slot, actionID)
	local name = GetActionText(slot)
	local index = name and GetMacroIndexByName(name) or 0
	if index > 0 then return index end
	return GetMacroInfo(actionID) and actionID
end

local overrideSpells, baseSpells = {}, {}

local function CachedSpell(cache, Find, spellID)
	if not spellID then return nil end
	if not cache[spellID] then
		local found = Find(spellID)
		cache[spellID] = found ~= 0 and found or spellID
	end
	return cache[spellID]
end

function Tools.GetOverrideSpell(spellID)
	return CachedSpell(overrideSpells, C_Spell.GetOverrideSpell, spellID)
end

function Tools.GetBaseSpell(spellID)
	return CachedSpell(baseSpells, C_Spell.GetBaseSpell, spellID)
end

function Tools.InvalidateOverrideCache()
	wipe(overrideSpells)
	wipe(baseSpells)
end

Events:Register('SPELLS_CHANGED', 'Tools.OverrideCache', Tools.InvalidateOverrideCache)

local function EachItem(bank, first, last, callback)
	for slot = first, last do
		local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
		if item and callback(item) then return true end
	end
	return false
end

-- return true from the callback to stop early
function Tools.EachSpellBookItem(callback)
	for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
		local section = C_SpellBook.GetSpellBookSkillLineInfo(line)
		if section then
			local offset = section.itemIndexOffset
			if EachItem(Enum.SpellBookSpellBank.Player, offset + 1, offset + section.numSpellBookItems, callback) then return true end
		end
	end
	return EachItem(Enum.SpellBookSpellBank.Pet, 1, C_SpellBook.HasPetSpells() or 0, callback)
end

local bookIcons

local function KeepBookIcon(item)
	if item.spellID then bookIcons[item.spellID] = item.iconID end
end

function Tools.InvalidateSpellBookIconCache()
	bookIcons = nil
end

function Tools.GetStableSpellTexture(spellID)
	if not spellID then return nil end
	if not bookIcons then
		bookIcons = {}
		Tools.EachSpellBookItem(KeepBookIcon)
	end
	if bookIcons[spellID] then return bookIcons[spellID] end
	local spell = C_Spell.GetSpellInfo(spellID)
	return spell and spell.iconID
end

-- talents that share a node, by every spell on it
local choices, choicesConfig

local function ForgetChoices()
	choices = nil
end

local function AddChoiceNode(configID, node)
	local alternatives, spellIDs = {}, {}
	for _, entryID in ipairs(node.entryIDs) do
		local entry = C_Traits.GetEntryInfo(configID, entryID)
		local talent = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
		if talent and talent.spellID then
			local active = node.activeEntry ~= nil and node.activeEntry.entryID == entryID
			table.insert(alternatives, { spellID = talent.spellID, active = active })
			table.insert(spellIDs, talent.spellID)
			if talent.overriddenSpellID then table.insert(spellIDs, talent.overriddenSpellID) end
		end
	end
	for _, spellID in ipairs(spellIDs) do choices[spellID] = alternatives end
end

local function BuildChoices(configID)
	choices, choicesConfig = {}, configID
	Events:OnTalentBurst('Tools.ChoiceCache', ForgetChoices)

	local specID = PlayerUtil.GetCurrentSpecID()
	local treeID = specID and C_ClassTalents.GetTraitTreeForSpec(specID)
	if not treeID then return end
	for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
		local node = C_Traits.GetNodeInfo(configID, nodeID)
		if node and node.type == Enum.TraitNodeType.Selection then AddChoiceNode(configID, node) end
	end
end

function Tools.GetChoiceAlternatives(spellID)
	local configID = C_ClassTalents.GetActiveConfigID()
	if not spellID or not configID then return nil end
	if not choices or choicesConfig ~= configID then BuildChoices(configID) end
	return choices[spellID]
end

function Tools.GetActiveChoice(spellID)
	local alternatives = Tools.GetChoiceAlternatives(spellID)
	if not alternatives then return spellID end
	for _, alternative in ipairs(alternatives) do
		if alternative.active then return alternative.spellID end
	end
	return spellID
end

local chargeSpells = {}

function Tools.IsChargeSpell(spellID)
	if chargeSpells[spellID] == nil then
		local charges = C_Spell.GetSpellCharges(spellID)
		-- hidden in a fight, ask again later
		if charges and issecretvalue(charges.maxCharges) then return false end
		chargeSpells[spellID] = charges ~= nil and charges.maxCharges > 1
	end
	return chargeSpells[spellID]
end

Events:Register('SPELLS_CHANGED', 'Tools.ChargeSpellCache', function() wipe(chargeSpells) end)

-- nil when the game won't say
function Tools.IsSpellOnCooldown(spellID)
	if Tools.IsChargeSpell(spellID) then
		local charges = C_Spell.GetSpellCharges(spellID)
		if not charges or issecretvalue(charges.isActive) then return nil end
		if not charges.isActive then return false end
	end
	local cooldown = C_Spell.GetSpellCooldown(spellID)
	if not cooldown or issecretvalue(cooldown.isActive) or issecretvalue(cooldown.isOnGCD) then return nil end
	return cooldown.isActive and not cooldown.isOnGCD
end

local function StepCurve(x1, y1, x2, y2)
	local curve = C_CurveUtil.CreateCurve()
	curve:SetType(Enum.LuaCurveType.Step)
	curve:AddPoint(x1, y1)
	curve:AddPoint(x2, y2)
	return curve
end

Tools.OnCooldownCurve = StepCurve(0, 0, 0.001, 1)
Tools.IsReadyCurve = StepCurve(0, 1, 0.001, 0)
Tools.GCDFilterCurve = StepCurve(0, 0, 1.6, 1)

local thresholdCurves = {}

function Tools.ThresholdAlphaCurve(threshold)
	local curve = thresholdCurves[threshold]
	if curve then return curve end
	curve = C_CurveUtil.CreateColorCurve()
	curve:SetType(Enum.LuaCurveType.Step)
	curve:AddPoint(0, CreateColor(1, 1, 1, 1))
	curve:AddPoint(threshold / 100, CreateColor(1, 1, 1, 0))
	thresholdCurves[threshold] = curve
	return curve
end

Tools.ShouldAurasBeSecret = C_Secrets.ShouldAurasBeSecret

local probedAt, probeBlocked = -1, false

function Tools.AuraQueriesBlocked()
	local now = GetTime()
	if now ~= probedAt then
		probedAt = now
		probeBlocked = not pcall(C_UnitAuras.GetAuraDataByIndex, 'player', 1, 'HELPFUL')
	end
	return probeBlocked
end

-- only works on yourself, nil when the game won't say
function Tools.GetAuraStacks(spellID)
	if Tools.ShouldAurasBeSecret() and C_Secrets.GetSpellAuraSecrecy(spellID) ~= Enum.SecrecyLevel.NeverSecret then return nil end
	local aura = C_UnitAuras.GetPlayerAuraBySpellID(spellID)
	if not aura then return 0 end
	return math.max(Tools.SafeNum(aura.applications) or 1, 1)
end

function Tools.GetAuraStacksText(unit, instanceID)
	if not instanceID then return nil end
	return C_UnitAuras.GetAuraApplicationDisplayCount(unit, instanceID, 1, 1000)
end

-- the game won't tell us if it's 0, but wrapping nothing stays nothing. the whole number hides in a link, you only see the text
function Tools.BlankAtZero(number, text)
	return C_StringUtil.WrapString(C_StringUtil.TruncateWhenZero(number), '|Hnumber:', '|h' .. text .. '|h')
end

function Tools.CountText(count)
	if count == nil then return nil end
	return C_StringUtil.TruncateWhenZero(count)
end

local addedSpellIDs, changedIDs = {}, {}

local function CollectChanged(instanceIDs)
	if not instanceIDs then return true end
	for index = 1, #instanceIDs do
		local instanceID = Tools.SafeNum(instanceIDs[index])
		if not instanceID then return false end
		changedIDs[#changedIDs + 1] = instanceID
	end
	return true
end

-- true means read everything again, the lists get reused so don't keep them
function Tools.ReadAuraUpdate(updateInfo)
	wipe(addedSpellIDs)
	wipe(changedIDs)
	if not updateInfo then return true end
	local full = updateInfo.isFullUpdate
	if issecretvalue(full) or full then return true end
	local added, removed, updated = updateInfo.addedAuras, updateInfo.removedAuraInstanceIDs, updateInfo.updatedAuraInstanceIDs
	if issecretvalue(added) or issecretvalue(removed) or issecretvalue(updated) then return true end
	if added then
		for index = 1, #added do
			local aura = added[index]
			local spellID = not issecretvalue(aura) and aura.spellId
			if not spellID or issecretvalue(spellID) then return true end
			addedSpellIDs[index] = spellID
		end
	end
	if not CollectChanged(removed) or not CollectChanged(updated) then return true end
	return false, addedSpellIDs, changedIDs
end

local wakers = {}

local function CanWake()
	return not Tools.ShouldAurasBeSecret() and not Tools.AuraQueriesBlocked()
end

-- give it a key and it runs after every fight, even if auras are still hidden
function Tools.OnAuraQueriesUnblocked(callback, settleKey)
	local settled = callback
	if not settleKey then
		settleKey = 'Tools.AuraWake:' .. #wakers + 1
		settled = function()
			if CanWake() then callback() end
		end
	end
	table.insert(wakers, { callback = callback, settled = settled, key = settleKey })
end

local function Wake()
	if #wakers == 0 or not CanWake() then return end
	for _, waker in ipairs(wakers) do xpcall(waker.callback, geterrorhandler()) end
end

Events:Register('PLAYER_ENTERING_WORLD', 'Tools.AuraWake', Wake)
Events:Register('ZONE_CHANGED_NEW_AREA', 'Tools.AuraWake', Wake)
Events:Register('CVAR_UPDATE', 'Tools.AuraWake', function(_, name)
	if name:find('RestrictionsForced', 1, true) then Wake() end
end)
Events:Register('PLAYER_REGEN_ENABLED', 'Tools.AuraWake', function()
	for _, waker in ipairs(wakers) do Events:AfterCombatSettled(waker.settled, waker.key) end
end)

function Tools.OutlineFrame(parent, levelOffset)
	local outline = CreateFrame('Frame', nil, parent)
	outline:SetAllPoints()
	outline:SetFrameLevel(parent:GetFrameLevel() + levelOffset)
	return outline
end

local AggroOutline = {}

function AggroOutline:SetLook(red, green, blue, alpha, thickness)
	local size = BUI.Pixel.Scale(thickness)
	for _, edge in ipairs(self.edges) do
		edge:SetStatusBarColor(red, green, blue, alpha)
		if edge:GetOrientation() == 'VERTICAL' then edge:SetWidth(size) else edge:SetHeight(size) end
	end
end

function AggroOutline:TrackThreat(unit)
	local status = UnitThreatSituation(unit)
	if not issecretvalue(status) and status == nil then status = 0 end
	for _, edge in ipairs(self.edges) do edge:SetValue(status) end
end

function AggroOutline:Empty()
	for _, edge in ipairs(self.edges) do edge:SetValue(0) end
end

function AggroOutline:Fill()
	for _, edge in ipairs(self.edges) do edge:SetValue(2) end
end

function Tools.AggroOutline(parent, levelOffset)
	local outline = Mixin(Tools.OutlineFrame(parent, levelOffset), AggroOutline)
	outline.edges = {}
	for index, side in ipairs(AGGRO_EDGES) do
		local edge = CreateFrame('StatusBar', nil, outline)
		edge:SetPoint(side[1])
		edge:SetPoint(side[2])
		edge:SetOrientation(side[3])
		edge:SetStatusBarTexture('Interface\\Buttons\\WHITE8x8')
		edge:SetMinMaxValues(1, 2)
		edge:SetValue(0)
		outline.edges[index] = edge
	end
	return outline
end

function Tools.ResolveBarTexture(name)
	local texture = name and name ~= BUI.C.GLOBAL_OPTION and SharedMedia:Fetch('statusbar', name, true)
	return texture or BUI.GetGlobalTexture()
end

-- old saved colors can be short a number
function Tools.SetColorTex(texture, red, green, blue, alpha)
	texture:SetColorTexture(red or 0, green or 0, blue or 0, alpha or 1)
end

function Tools.AddPageWatermark(frame)
	local mark = frame:CreateTexture(nil, 'BACKGROUND', nil, 1)
	mark:SetTexture(BUI.C.LOGO_PATH)
	mark:SetSize(BUI.Pixel.Scale(520), BUI.Pixel.Scale(520))
	mark:SetPoint('CENTER')
	mark:SetVertexColor(1, 1, 1, 0.06)
end

function Tools.ResolvePlacement(placement, marginX, marginY)
	marginX, marginY = marginX or 0, marginY or 0
	local outside = OUTSIDE_PLACEMENTS[placement]
	if outside then
		return outside[1], outside[2], outside[3] * marginX, outside[4] * marginY, outside[5]
	end

	local point = INSIDE_PLACEMENTS[placement] and placement or 'CENTER'
	local inside = INSIDE_PLACEMENTS[point]
	return point, point, inside[1] * marginX, inside[2] * marginY, inside[3]
end

function Tools.CooldownFontString(cooldown)
	if cooldown._buiCountdown then return cooldown._buiCountdown end
	for _, region in ipairs({ cooldown:GetRegions() }) do
		if region:GetObjectType() == 'FontString' then
			cooldown._buiCountdown = region
			return region
		end
	end
end

-- the numbers sit a bit high in their own box
function Tools.CooldownTextCenterDrop(fontSize)
	return math.round(fontSize * 0.1)
end

function Tools.PlaceCooldownText(fontString, cooldown, position, offsetX, offsetY, fontSize)
	if position == 'CENTER' and fontSize > 0 then offsetY = offsetY - Tools.CooldownTextCenterDrop(fontSize) end
	fontString:ClearAllPoints()
	fontString:SetPoint(position, cooldown, position, offsetX, offsetY)
end

local nameFormats = {}

-- counts bytes, but it's the only cut that works on a secret name
function Tools.TruncateName(name, limit)
	nameFormats[limit] = nameFormats[limit] or '%.' .. limit .. 's'
	return nameFormats[limit]:format(name)
end
