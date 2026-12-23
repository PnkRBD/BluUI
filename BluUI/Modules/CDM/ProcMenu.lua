local _, BUI = ...

local CDM = BUI.CDM
local Pixel = BUI.Pixel
local Tools = BUI.Tools
local Events = BUI.Events

local IsSecret = Tools.IsSecretValue
local GetPlayerAuraBySpellID = C_UnitAuras.GetPlayerAuraBySpellID

local NOTHING = {}

CDM.PROC_MSG_POSITIONS = {
	{ value = 'above', text = 'Above Icon' },
	{ value = 'top', text = 'Top' },
	{ value = 'center', text = 'Center' },
	{ value = 'bottom', text = 'Bottom' },
	{ value = 'below', text = 'Below Icon' },
}

local MESSAGE_POINTS = {
	above = { 'BOTTOM', 'TOP', 2 },
	top = { 'TOP', 'TOP', -1 },
	center = { 'CENTER', 'CENTER', 0 },
	bottom = { 'BOTTOM', 'BOTTOM', 1 },
	below = { 'TOP', 'BOTTOM', -2 },
}

local GLOW_FIELDS = {
	'glowTarget', 'glowTargetSpell', 'glowMode', 'glowThreshold', 'duration', 'style', 'color', 'speed', 'lines', 'thickness',
}

local ALERT_FIELDS = {
	'trigger', 'msg', 'msgText', 'msgColor', 'msgAnchor', 'msgSize', 'msgOffsetX', 'msgOffsetY', 'tts', 'sound',
}

-- these do nothing alone, not worth saving an entry for
local DETAIL_FIELDS = { glowThreshold = true, msgAnchor = true, msgSize = true, msgOffsetX = true, msgOffsetY = true }

local BUFF_SOURCES = {
	{ label = 'Buff Icons', category = Enum.CooldownViewerCategory.TrackedBuff },
	{ label = 'Buff Bars', category = Enum.CooldownViewerCategory.TrackedBar },
}

local hooked = false
local watchesBuffs = false

-- spells the game is lighting up right now
local procs = {}

-- spell to its alert, live while its buff is on you
local alerts = {}

-- buff to the spells that wait for it
local watchers = {}

local messageIcons = {}
local messages = setmetatable({}, { __mode = 'k' })
local glowTimers = {}
local glowSettings = { enabled = true }
local mergedEntries = setmetatable({}, { __mode = 'k' })

-- filled again on every scan
local iconSpells = setmetatable({}, { __mode = 'k' })
local candidates, buffStamps, iconCarrying, hasOwnIcon, riders = {}, {}, {}, {}, {}

local function GlowSettings()
	return BUI.GetDB().cdm.glow
end

local function SpellEntries()
	return GlowSettings().perSpell or NOTHING
end

local function IsLive(key)
	return alerts[key] and alerts[key].live
end

local function MessageText(spellID, entry)
	local text = entry and entry.msgText
	if text and text ~= '' then return text end
	return (C_Spell.GetSpellName(spellID) or 'Spell ' .. spellID) .. ' Proc!'
end

local function CreateMessage(icon)
	local message = CreateFrame('Frame', nil, icon)
	message:SetAllPoints(icon.Bar and icon or icon.Icon)
	message:SetFrameLevel(icon:GetFrameLevel() * 2 + 40)
	message.text = message:CreateFontString(nil, 'OVERLAY', nil, 7)
	message.text:SetJustifyH('CENTER')
	return message
end

local function StyleMessage(message, key, entry, font, color)
	local point, relativePoint, offset = CDM.GetProcMsgAnchor(entry.msgAnchor or 'center')
	local text = message.text
	Pixel.ApplyFont(text, entry.msgSize or 14, font, 'OUTLINE')
	text:ClearAllPoints()
	text:SetPoint(point, message, relativePoint, Pixel.Scale(entry.msgOffsetX or 0), Pixel.Scale(offset + (entry.msgOffsetY or 0)))
	text:SetTextColor(color[1], color[2], color[3], 1)
	text:SetText(MessageText(key, entry))
end

local function HideMessage(key)
	local icon = messageIcons[key]
	if not icon then return end
	messageIcons[key] = nil
	messages[icon]:Hide()
end

local function ShowMessage(key, icon, entry)
	local current = messageIcons[key]
	if current and current ~= icon then messages[current]:Hide() end
	messageIcons[key] = icon
	messages[icon] = messages[icon] or CreateMessage(icon)

	local message, font = messages[icon], BUI.GetGlobalFont()
	local color = entry.msgColor or entry.color or GlowSettings().color
	if message:IsShown() and message.entry == entry and message.font == font and message.color == color then return end
	message.entry, message.font, message.color = entry, font, color
	StyleMessage(message, key, entry, font, color)
	message:Show()
end

local function ShowProcMessage(key, entry)
	local icon = entry.msg and CDM.FindIconForSpell(key)
	if icon then ShowMessage(key, icon, entry) end
end

local function RefreshMessages()
	for key, icon in pairs(messageIcons) do
		local entry = SpellEntries()[key]
		if not entry or not entry.msg then
			HideMessage(key)
		elseif not IsLive(key) then
			ShowMessage(key, CDM.FindIconForSpell(key) or icon, entry)
		end
	end
end

local function Announce(key, entry)
	if entry.tts then BUI.TTS.Speak(MessageText(key, entry)) end
	if entry.sound then PlaySound(entry.sound, 'Master') end
end

-- the entry can be saved under the spell or its base
local function EntryKey(spellID)
	local entries = SpellEntries()
	if entries[spellID] then return spellID end
	local baseID = Tools.GetBaseSpell(spellID)
	return entries[baseID] and baseID
end

local function EndProc(key)
	procs[key] = nil
	if not IsLive(key) then HideMessage(key) end
end

local function OnProcHide(_, spellID)
	if IsSecret(spellID) then return end
	EndProc(spellID)
	EndProc(Tools.GetBaseSpell(spellID))
end

local function OnProcShow(_, spellID)
	if IsSecret(spellID) then return end
	local key = EntryKey(spellID)
	local entry = SpellEntries()[key]
	if not entry or procs[key] or entry.trigger == 'appear' then return end
	procs[key] = true
	if not IsLive(key) then ShowProcMessage(key, entry) end
	Announce(key, entry)
end

local function WatchesBuff(entry)
	return entry.trigger == 'appear' or entry.trigger == 'both'
end

local function WatchesOwnBuff(entry)
	return WatchesBuff(entry) and not entry.watchSpell
end

local function CancelGlowTimer(icon)
	if not glowTimers[icon] then return end
	glowTimers[icon]:Cancel()
	glowTimers[icon] = nil
end

local function StopGlow(icon)
	CancelGlowTimer(icon)
	CDM.StopProcGlow(icon)
end

local function StartGlow(icon, entry)
	glowSettings.style = entry.style
	glowSettings.color = entry.color
	glowSettings.speed = entry.speed
	glowSettings.lines = entry.lines
	glowSettings.thickness = entry.thickness
	CDM.StartProcGlow(icon, glowSettings)
end

local function GlowsAllTheTime(entry)
	return (entry.glowMode or 'always') == 'always' or not entry.duration
end

local function RestartGlow(icon, entry)
	CancelGlowTimer(icon)
	if GlowsAllTheTime(entry) then return StartGlow(icon, entry) end

	local wait = entry.duration - (entry.glowThreshold or 5)
	if entry.glowMode == 'above' then
		StartGlow(icon, entry)
		if wait > 0 then Tools.ReplaceTimer(glowTimers, icon, wait, CDM.StopProcGlow, icon) end
		return
	end

	if wait <= 0 then return StartGlow(icon, entry) end
	CDM.StopProcGlow(icon)
	Tools.ReplaceTimer(glowTimers, icon, wait, function()
		if icon:IsShown() then StartGlow(icon, entry) end
	end)
end

local function UpdateGlow(icon, entry, isNew)
	if isNew then return RestartGlow(icon, entry) end
	if GlowsAllTheTime(entry) then StartGlow(icon, entry) end
end

local function ReadIconSpells(icon)
	iconSpells[icon] = iconSpells[icon] or {}
	local spells, cooldownInfo = iconSpells[icon], icon.cooldownInfo
	local spellID, overrideID = CDM.CooldownSpellIDs(cooldownInfo)
	wipe(spells)
	table.insert(spells, overrideID)
	table.insert(spells, spellID)

	local linked = cooldownInfo and cooldownInfo.linkedSpellIDs
	if not linked or IsSecret(linked) then return end
	for _, linkedID in ipairs(linked) do
		if not IsSecret(linkedID) then table.insert(spells, linkedID) end
	end
end

-- changes when the buff is refreshed, just true when the game won't tell
local function AuraStamp(spellID)
	local aura = GetPlayerAuraBySpellID(spellID)
	if not aura then return nil end
	if aura.expirationTime ~= nil and not IsSecret(aura.expirationTime) then return aura.expirationTime end
	if aura.auraInstanceID ~= nil and not IsSecret(aura.auraInstanceID) then return aura.auraInstanceID end
	return true
end

local function FindBuffStamp(icon)
	if Tools.ShouldAurasBeSecret() or Tools.AuraQueriesBlocked() then
		return IsSecret(icon.auraInstanceID) or icon.auraInstanceID
	end
	for _, spellID in ipairs(iconSpells[icon]) do
		local stamp = AuraStamp(spellID)
		if stamp then return stamp end
	end
end

local function BuffStamp(icon)
	if buffStamps[icon] == nil then buffStamps[icon] = FindBuffStamp(icon) or false end
	return buffStamps[icon]
end

local function MarkLive(key, icon, entry)
	if not BuffStamp(icon) then return end
	alerts[key] = alerts[key] or { found = {}, stamps = {} }
	alerts[key].found[icon] = entry
end

-- one entry says how it glows, the other what sets it off
local function MergeEntries(glowEntry, alertEntry)
	mergedEntries[glowEntry] = mergedEntries[glowEntry] or setmetatable({}, { __mode = 'k' })
	local merged = mergedEntries[glowEntry][alertEntry]
	if merged then return merged end

	merged = {}
	for _, field in ipairs(ALERT_FIELDS) do merged[field] = alertEntry[field] end
	for _, field in ipairs(GLOW_FIELDS) do merged[field] = glowEntry[field] or alertEntry[field] end
	mergedEntries[glowEntry][alertEntry] = merged
	return merged
end

-- lower wins, a spell you can't cast is more likely the buff itself
local function CandidateRank(key, texture)
	local rank = C_SpellBook.IsSpellKnown(key) and 3 or 1
	if IsSecret(texture) or C_Spell.GetSpellTexture(key) ~= texture then rank = rank + 1 end
	return rank
end

local function FindOwnEntry(icon)
	wipe(candidates)
	for _, spellID in ipairs(iconSpells[icon]) do
		local key = EntryKey(spellID)
		if key then tInsertUnique(candidates, key) end
	end
	if not candidates[1] then return end

	local entries = SpellEntries()
	if not candidates[2] then
		local key = candidates[1]
		return WatchesOwnBuff(entries[key]) and key, entries[key]
	end

	local best, bestRank, own, ownRank
	local texture = icon:GetIconTexture():GetTexture()
	for _, key in ipairs(candidates) do
		local rank = CandidateRank(key, texture)
		if not best or rank < bestRank then best, bestRank = key, rank end
		if WatchesOwnBuff(entries[key]) and (not own or rank < ownRank) then own, ownRank = key, rank end
	end
	if not own then return end
	return own, own == best and entries[own] or MergeEntries(entries[best], entries[own])
end

local function ScanIcon(icon)
	ReadIconSpells(icon)
	local ownKey, ownEntry = FindOwnEntry(icon)
	if ownKey then
		hasOwnIcon[ownKey] = true
		MarkLive(ownKey, icon, ownEntry)
	end
	for _, spellID in ipairs(iconSpells[icon]) do
		iconCarrying[spellID] = iconCarrying[spellID] or icon
		for _, key in ipairs(watchers[spellID] or NOTHING) do MarkLive(key, icon, SpellEntries()[key]) end
	end
end

-- no icon of its own, so it goes off with the spell it points at
local function ScanRiders()
	for key, entry in pairs(SpellEntries()) do
		local icon = entry.glowTargetSpell and iconCarrying[entry.glowTargetSpell]
		if icon and not entry.watchSpell and not hasOwnIcon[key] then
			riders[key] = true
			MarkLive(key, icon, entry)
		end
	end
end

local function Uses(alert, icon)
	return alert.live and (alert.glowsOnBuff and alert.stamps[icon] or alert.cooldownIcon == icon)
end

-- two alerts can light up the same icon, it goes dark with the last one
local function ReleaseGlow(owner, icon)
	for _, alert in pairs(alerts) do
		if alert ~= owner and Uses(alert, icon) then return end
	end
	StopGlow(icon)
end

local function UpdateBuffGlows(alert, glows)
	alert.glowsOnBuff = glows
	for icon, entry in pairs(alert.found) do
		local stamp = BuffStamp(icon)
		if glows then UpdateGlow(icon, entry, stamp ~= alert.stamps[icon]) end
		alert.stamps[icon] = stamp
	end
	for icon in pairs(alert.stamps) do
		if not alert.found[icon] then
			alert.stamps[icon] = nil
			ReleaseGlow(alert, icon)
		end
	end
end

local function UpdateCooldownGlow(alert, icon, entry, stamp)
	local isNew = icon ~= alert.cooldownIcon or stamp ~= alert.cooldownStamp
	if alert.cooldownIcon and icon ~= alert.cooldownIcon then ReleaseGlow(alert, alert.cooldownIcon) end
	alert.cooldownIcon, alert.cooldownStamp = icon, stamp
	if icon then UpdateGlow(icon, entry, isNew) end
end

local function UpdateAlert(key, alert)
	local buffIcon, entry = next(alert.found)
	local target = entry.glowTarget
	local targetSpell = riders[key] and key or entry.glowTargetSpell or key
	local cooldownIcon = (target == 'cooldown' or target == 'both') and CDM.FindIconForSpell(targetSpell, true) or nil
	local onlyCooldown = target == 'cooldown' and cooldownIcon

	UpdateBuffGlows(alert, not onlyCooldown or riders[key])
	UpdateCooldownGlow(alert, cooldownIcon, entry, BuffStamp(buffIcon))

	local saved, current = SpellEntries()[key], messageIcons[key]
	if saved.msg then ShowMessage(key, onlyCooldown or alert.found[current] and current or buffIcon, saved) end
	if not alert.live then Announce(key, saved) end
	alert.live = true
end

local function EndAlert(key, alert)
	alert.live = false
	for icon in pairs(alert.stamps) do ReleaseGlow(alert, icon) end
	wipe(alert.stamps)
	if alert.cooldownIcon then ReleaseGlow(alert, alert.cooldownIcon) end
	alert.cooldownIcon = nil
	HideMessage(key)

	if not procs[key] then return end
	if not C_SpellActivationOverlay.IsSpellOverlayed(key) then
		procs[key] = nil
		return
	end
	local entry = SpellEntries()[key]
	if entry then ShowProcMessage(key, entry) end
end

local function EndAllAlerts()
	for key, alert in pairs(alerts) do
		if alert.live then EndAlert(key, alert) end
	end
end

local function StartScan()
	wipe(buffStamps)
	wipe(iconCarrying)
	wipe(hasOwnIcon)
	wipe(riders)
	for _, alert in pairs(alerts) do wipe(alert.found) end
end

local QueueScan = BUI.Dispatcher.New(function()
	if not watchesBuffs then return end
	StartScan()
	local icons, count = CDM.GetTrackedIcons('buffs')
	for index = 1, count do
		if not CDM.FrameData[icons[index]].customIcon then ScanIcon(icons[index]) end
	end
	for bar in CDM.BarItems() do ScanIcon(bar) end
	ScanRiders()

	-- the ones that ended first, their icon can already belong to the next
	for key, alert in pairs(alerts) do
		if alert.live and not next(alert.found) then EndAlert(key, alert) end
	end
	for key, alert in pairs(alerts) do
		if next(alert.found) then UpdateAlert(key, alert) end
	end
end)

local function WakeScan()
	if watchesBuffs then QueueScan() end
end

local function HookIcons()
	if hooked then return end
	hooked = true
	CDM.HookBarViewer(WakeScan, WakeScan)
	CDM.OnTrackedIconsChanged(function()
		RefreshMessages()
		WakeScan()
	end)
end

local function UpdateProcEvents(wanted)
	if wanted then
		Events:Register('SPELL_ACTIVATION_OVERLAY_GLOW_SHOW', 'CDM.ProcMenu.Glow', OnProcShow)
		Events:Register('SPELL_ACTIVATION_OVERLAY_GLOW_HIDE', 'CDM.ProcMenu.Glow', OnProcHide)
		return
	end
	Events:UnregisterAll('CDM.ProcMenu.Glow')
	for key in pairs(procs) do EndProc(key) end
end

local function UpdateBuffEvents(wanted)
	watchesBuffs = wanted
	if wanted then
		Events:RegisterUnit('UNIT_AURA', 'player', 'CDM.ProcMenu.Appear', WakeScan)
		Events:RegisterUnit('UNIT_SPELLCAST_SUCCEEDED', 'player', 'CDM.ProcMenu.Appear', WakeScan)
		QueueScan()
		return
	end
	Events:UnregisterAll('CDM.ProcMenu.Appear')
	EndAllAlerts()
end

function CDM.RefreshProcMsgWatcher()
	local wantsProcs, wantsBuffs = false, false
	wipe(watchers)
	for key, entry in pairs(SpellEntries()) do
		if WatchesBuff(entry) or entry.glowTargetSpell then wantsBuffs = true end
		if entry.trigger ~= 'appear' and (entry.msg or entry.tts or entry.sound) then wantsProcs = true end
		if entry.watchSpell and WatchesBuff(entry) then
			watchers[entry.watchSpell] = watchers[entry.watchSpell] or {}
			table.insert(watchers[entry.watchSpell], key)
		end
	end

	if wantsProcs or wantsBuffs then HookIcons() end
	UpdateProcEvents(wantsProcs)
	UpdateBuffEvents(wantsBuffs)
end

local function MatchesSpell(value, spellID)
	return not IsSecret(value) and value == spellID
end

local function LinksTo(info, spellID)
	local linked = info.linkedSpellIDs
	if not linked or IsSecret(linked) then return false end
	for _, linkedID in ipairs(linked) do
		if MatchesSpell(linkedID, spellID) then return true end
	end
	return false
end

-- one you can see wins over one that's switched off
function CDM.FindTrackedBuffSource(spellID)
	local hidden
	for _, source in ipairs(BUFF_SOURCES) do
		local shown = tInvert(C_CooldownViewer.GetCooldownViewerCategorySet(source.category, false))
		for _, cooldownID in ipairs(C_CooldownViewer.GetCooldownViewerCategorySet(source.category, true)) do
			local info = C_CooldownViewer.GetCooldownViewerCooldownInfo(cooldownID)
			local isOwn = info and (MatchesSpell(info.spellID, spellID) or MatchesSpell(info.overrideSpellID, spellID))
			if isOwn or info and LinksTo(info, spellID) then
				local found = { label = source.label, displayed = shown[cooldownID] ~= nil }
				if not isOwn then found.viaSpellID = Tools.SafeNum(info.spellID) end
				if found.displayed then return found end
				hidden = hidden or found
			end
		end
	end
	return hidden
end

function CDM.GetProcMsgAnchor(position)
	return unpack(MESSAGE_POINTS[position])
end

function CDM.GetProcConfig(spellID)
	return SpellEntries()[spellID]
end

function CDM.GetProcMessageText(spellID)
	return MessageText(spellID, SpellEntries()[spellID])
end

local function CopyConfig(config)
	local entry, isWorthSaving = { watchSpell = config.watchSpell }, config.watchSpell
	for _, fields in ipairs({ GLOW_FIELDS, ALERT_FIELDS }) do
		for _, field in ipairs(fields) do
			entry[field] = config[field]
			if entry[field] and not DETAIL_FIELDS[field] then isWorthSaving = true end
		end
	end
	return isWorthSaving and entry or nil
end

function CDM.SetProcConfig(spellID, config)
	local glow = GlowSettings()
	local entry = config and CopyConfig(config)
	if entry then
		glow.perSpell = glow.perSpell or {}
		glow.perSpell[spellID] = entry
	elseif glow.perSpell then
		glow.perSpell[spellID] = nil
		if not next(glow.perSpell) then glow.perSpell = nil end
	end
	CDM.RefreshActiveGlows()
	CDM.RefreshProcMsgWatcher()
	RefreshMessages()
end
