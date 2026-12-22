local _, BUI = ...

local Anchor = BUI.Anchor
local Auras = BUI.Auras
local Card = Auras.KeystoneCard
local Events = BUI.Events
local PartyKeys = BUI.PartyKeys
local IsSecret = BUI.Tools.IsSecretValue

local KeystoneReminder = {}
Auras.KeystoneReminder = KeystoneReminder

local EVENT_KEY = 'KeystoneReminder'
local COOLDOWN_KEY = 'KeystoneReminder.Cooldown'
local PLACE_KEY = 'KeystoneReminder.Place'
local FULL_PARTY = 5
local PREVIEW_LEVEL = 12
local KEYS_SETTLE = 3
local KEYS_RETRIES = 3
-- the activity when the card is about the party and not a listing
local PARTY = 'party'
local PREVIEW_PARTY = {
	{ name = 'Party member 1', class = 'WARRIOR', role = 'TANK', level = 11, score = 3280, best = 13, stars = 1 },
	{ name = 'Party member 2', class = 'PRIEST', role = 'HEALER', level = 10, score = 3160, best = 12, stars = 1 },
	{ name = 'Party member 3', class = 'MAGE', role = 'DAMAGER', level = 9, score = 3040, best = 11, stars = 1 },
}
local TEST_PARTY = {
	{ name = 'Brickwall', class = 'WARRIOR', role = 'TANK', level = 15 },
	{ name = 'Lightmender', class = 'PRIEST', role = 'HEALER', level = 14 },
	{ name = 'Pyrobelle', class = 'MAGE', role = 'DAMAGER', level = 12 },
	{ name = 'Shadowfang', class = 'ROGUE', role = 'DAMAGER' },
}

local card
-- what's on the card, and the listing you joined or made
local current, group
-- the activity you closed it for, the party card stays away too
local dismissed
local keyDone = false
local ownMap, ownLevel
local ShowParty

local function GetDB() return BUI.GetDB().keystoneReminder end

local function Plain(value)
	if not IsSecret(value) then return value end
end

local function UnitKey(unit)
	local key = PartyKeys.ForUnit(unit)
	if key and key.level > 0 then return key.mapID, key.level end
end

-- the leader's key, then yours, then the highest one
local function GroupKey()
	local bestMap, bestLevel, bestUnit
	for _, unit in ipairs(PartyKeys.UNITS) do
		local mapID, level
		if UnitExists(unit) then mapID, level = UnitKey(unit) end
		if level then
			if UnitIsGroupLeader(unit) then return mapID, level, unit end
			if not bestLevel or level > bestLevel then bestMap, bestLevel, bestUnit = mapID, level, unit end
		end
	end
	local mapID, level = UnitKey('player')
	if mapID then return mapID, level, 'player' end
	return bestMap, bestLevel, bestUnit
end

local function UnitLabel(unit)
	local name = UnitName(unit)
	if IsSecret(name) then return name end
	return Card.RoleLabel(Plain(UnitGroupRolesAssigned(unit)), name)
end

local function OwnerLabel(unit)
	if not unit or not UnitExists(unit) or IsSecret(UnitName(unit)) then return end
	local color = RAID_CLASS_COLORS[Plain(UnitClassBase(unit))]
	local label = UnitLabel(unit)
	return color and color:WrapTextInColorCode(label) or label
end

local function Stars(run)
	if not run.finishedSuccess then return 0 end
	local _, _, limit = C_ChallengeMode.GetMapUIInfo(run.challengeModeID)
	if not limit or limit <= 0 then return 1 end
	local share = run.bestRunDurationMS / 1000 / limit
	return share <= 0.6 and 3 or share <= 0.8 and 2 or 1
end

-- score, then level and stars of their best run in this dungeon
local function Rating(unit)
	local summary = C_PlayerInfo.GetPlayerMythicPlusRatingSummary(unit)
	if not summary or IsSecret(summary.currentSeasonScore) then return end
	for _, run in ipairs(summary.runs or {}) do
		if run.challengeModeID == current.mapID then return summary.currentSeasonScore, run.bestRunLevel, Stars(run) end
	end
	return summary.currentSeasonScore
end

local function PartyMembers()
	local members = {}
	for _, unit in ipairs(PartyKeys.UNITS) do
		if UnitExists(unit) then
			local member = { name = UnitLabel(unit), class = Plain(UnitClassBase(unit)), role = Plain(UnitGroupRolesAssigned(unit)) }
			member.mapID, member.level = UnitKey(unit)
			member.score, member.best, member.stars = Rating(unit)
			members[#members + 1] = member
		end
	end
	return members
end

local function SampleMembers(sample, maps, firstMap)
	local members = {}
	for index, person in ipairs(sample) do
		local member = CopyTable(person)
		member.name = Card.RoleLabel(person.role, person.name)
		member.mapID = person.level and maps[firstMap + index - 1]
		members[index] = member
	end
	return members
end

local function KeyActivity(activityID)
	local activity = activityID and C_LFGList.GetActivityInfoTable(activityID)
	if activity and activity.isMythicPlusActivity then return activity end
end

local function OwnListing()
	local entry = C_LFGList.GetActiveEntryInfo()
	return entry and KeyActivity(entry.activityIDs[1])
end

local function PaintStatus()
	if keyDone and current.activity == PARTY then return Card.PaintStatus('KEY COMPLETE', 'positive') end
	local size = current.size or math.clamp(GetNumGroupMembers(), 1, FULL_PARTY)
	if size >= FULL_PARTY then return Card.PaintStatus('GROUP FULL', 'positive') end
	local isFilling = current.size or OwnListing()
	Card.PaintStatus(('%s %d/%d'):format(isFilling and 'FILLING' or 'PARTY', size, FULL_PARTY), 'skinLabel')
end

local function Paint()
	if current.activity ~= PARTY and current.mapID and not current.party then
		local unit
		current.level, unit = PartyKeys.LevelFor(current.mapID)
		current.owner = OwnerLabel(unit)
	end
	ownMap, ownLevel = UnitKey('player')
	Card.PaintKey(current)
	PaintStatus()
	Card.PaintMembers(current.party or PartyMembers(), current.party ~= nil or BUI.PortalManager.ShowsPartyKeys())
end

local function WantsKeys()
	if current.party then return false end
	return current.activity == PARTY or current.mapID ~= nil or BUI.PortalManager.ShowsPartyKeys()
end

local function RequestKeys()
	if WantsKeys() then PartyKeys.Request() end
end

-- the party card moves on to another key when the best one changes
local function Repaint()
	if not current then return end
	if current.activity == PARTY then
		local mapID, level, unit = GroupKey()
		if mapID ~= current.mapID or level ~= current.level or unit ~= current.unit then return ShowParty() end
	end
	Paint()
end

local function OnBags()
	local mapID, level = UnitKey('player')
	if mapID ~= ownMap or level ~= ownLevel then Repaint() end
end

local function Dismiss()
	dismissed = current and current.activity
	KeystoneReminder.SetLocked(true)
end

local function PreviewHeight()
	return Card.HeightFor(BUI.PortalManager.ShowsPartyKeys() and #PREVIEW_PARTY or 0)
end

-- posY is the middle of the preview, the card hangs from its top so it only grows down
local function ApplyPlace()
	local db = GetDB()
	Anchor.ApplyPosition(card, db)
	if card._isAnchored then return end

	card:ClearAllPoints()
	Anchor.PlaceOnPixels(card, 'TOP', UIParent, 'CENTER', Anchor.HoldsCenter(db) and 0 or db.posX, db.posY + PreviewHeight() / 2)
end

local function SaveDrop()
	local db = GetDB()
	Anchor.SaveDrop(card, db)
	if not card._isAnchored then db.posY = math.round(db.posY + (card:GetHeight() - PreviewHeight()) / 2) end
	ApplyPlace()
end

local function Build()
	if card then return end
	card = Card.Build(Dismiss)
	BUI.Dragging.MakeDraggable(card, {
		skipClickThrough = true,
		onRightClick = Dismiss,
		onPositionChanged = SaveDrop,
	})
end

local function Place()
	Build()
	Events:AfterCombat(ApplyPlace, PLACE_KEY)
end

local function Show(info)
	Build()
	current = info
	Paint()
	Card.SetShown(true)
	Events:Register('SPELL_UPDATE_COOLDOWN', COOLDOWN_KEY, Card.PaintCooldowns)
	if not WantsKeys() then return end
	PartyKeys.Listen(EVENT_KEY, Repaint)
	PartyKeys.Request()
end

local function Hide()
	current = nil
	Events:Unregister('SPELL_UPDATE_COOLDOWN', COOLDOWN_KEY)
	PartyKeys.Listen(EVENT_KEY, nil)
	Card.SetShown(false)
end

local function ShowListing(activity)
	local dungeon, texture, mapID = BUI.Tools.ChallengeMapForActivity(activity)
	Show({ activity = activity, name = dungeon or activity, dungeon = dungeon, texture = texture, mapID = mapID })
end

ShowParty = function()
	local mapID, level, unit = GroupKey()
	local dungeon, texture = Card.MapInfo(mapID)
	Show({
		activity = PARTY,
		name = dungeon or 'No key yet',
		dungeon = dungeon,
		texture = texture,
		mapID = mapID,
		level = level,
		unit = unit,
		owner = OwnerLabel(unit),
	})
end

local function ShowPreview()
	local name = BUI.PortalData.seasons[1].dungeons[1]
	local _, texture, mapID = BUI.Tools.ChallengeMapForActivity(name)
	local showsParty = BUI.PortalManager.ShowsPartyKeys()
	Show({
		name = name,
		dungeon = name,
		texture = texture,
		mapID = mapID,
		level = PREVIEW_LEVEL,
		size = #PREVIEW_PARTY,
		party = showsParty and SampleMembers(PREVIEW_PARTY, C_ChallengeMode.GetMapTable(), 2) or {},
	})
end

local function InDungeon()
	local _, instanceType = IsInInstance()
	return instanceType == 'party'
end

local function IsKeyDone()
	local info = C_ChallengeMode.GetChallengeCompletionInfo()
	return info ~= nil and (info.mapChallengeModeID or 0) > 0
end

local function WantedActivity()
	if IsInInstance() and not (keyDone and InDungeon()) then return end
	if group and group ~= dismissed then return group end
	if dismissed or IsInRaid() then return end
	if keyDone or IsInGroup() and GroupKey() then return PARTY end
end

local function Sync()
	if not GetDB().locked or current and current.isTest then return end
	local wanted = WantedActivity()
	if not wanted then
		if current then Hide() end
	elseif not current or current.activity ~= wanted then
		if wanted == PARTY then ShowParty() else ShowListing(wanted) end
	else
		Repaint()
		RequestKeys()
	end
end

local function SyncShown()
	if current then Sync() end
end

-- roles, names and keys come in late after somebody joins
local SyncSoon = BUI.Dispatcher.NewDelayed(SyncShown, 2)
local SyncLater = BUI.Dispatcher.NewDelayed(SyncShown, 8)

local function Remember(activity)
	if not activity then return end
	group = activity.fullName
	Sync()
end

local function Forget()
	group, dismissed = nil, nil
	Sync()
end

local function OnJoined(_, resultID)
	local result = C_LFGList.GetSearchResultInfo(resultID)
	Remember(result and KeyActivity(result.activityIDs[1]))
end

local function OnListing(_, created)
	if C_LFGList.HasActiveEntryInfo() then
		if created then dismissed = nil end
		Remember(OwnListing())
	elseif not IsInGroup() then
		Forget()
	else
		group = nil
		Sync()
	end
end

local function OnRoster()
	local listing = not group and OwnListing()
	if listing then group = listing.fullName end
	Sync()
	SyncSoon()
	SyncLater()
end

local function OnWorld()
	if not InDungeon() then return Sync() end
	keyDone = IsKeyDone()
	Forget()
end

local function OnKeyStart()
	keyDone = false
	Sync()
end

local function SettleKeys(retries)
	if not current then return end
	RequestKeys()
	Repaint()
	if retries > 0 and current.activity == PARTY and not current.mapID then
		C_Timer.After(KEYS_SETTLE, function() SettleKeys(retries - 1) end)
	end
end

local function OnKeyDone()
	keyDone, dismissed = true, nil
	Sync()
	C_Timer.After(KEYS_SETTLE, function() SettleKeys(KEYS_RETRIES) end)
end

local function OnGroupLeft()
	C_Timer.After(1, function()
		if not IsInGroup() and not C_LFGList.HasActiveEntryInfo() then Forget() end
	end)
end

local EVENTS = {
	LFG_LIST_JOINED_GROUP = OnJoined,
	LFG_LIST_ACTIVE_ENTRY_UPDATE = OnListing,
	GROUP_ROSTER_UPDATE = OnRoster,
	PARTY_LEADER_CHANGED = OnRoster,
	PLAYER_ROLES_ASSIGNED = OnRoster,
	GROUP_LEFT = OnGroupLeft,
	PLAYER_ENTERING_WORLD = OnWorld,
	CHALLENGE_MODE_START = OnKeyStart,
	CHALLENGE_MODE_COMPLETED = OnKeyDone,
	BAG_UPDATE_DELAYED = OnBags,
}

function KeystoneReminder.Disable()
	Events:UnregisterAll(EVENT_KEY)
	group, dismissed, keyDone = nil, nil, false
	Hide()
end

function KeystoneReminder.Refresh()
	local db = GetDB()
	if not db.enabled then return KeystoneReminder.Disable() end

	Place()
	C_MythicPlus.RequestMapInfo()
	for event, handler in pairs(EVENTS) do Events:Register(event, EVENT_KEY, handler) end
	if InDungeon() then keyDone = IsKeyDone() end
	OnListing()
	Sync()
	if not db.locked then ShowPreview() end
end

-- not a plain Refresh, that would forget the group you joined
function KeystoneReminder.SetLocked(locked)
	local db = GetDB()
	db.locked = locked
	BUI.NotifyModuleChange('keystoneReminder')
	if not db.enabled then return end
	Place()
	if not locked then return ShowPreview() end
	Hide()
	Sync()
end

function KeystoneReminder.ToggleTest()
	if current and current.isTest then
		Hide()
		Sync()
		BUI.Print('Keystone reminder test hidden.')
		return
	end
	Place()
	local maps = C_ChallengeMode.GetMapTable()
	local mapID = maps[#maps]
	local dungeon, texture = Card.MapInfo(mapID)
	Show({
		name = dungeon or 'No key yet',
		dungeon = dungeon,
		texture = texture,
		mapID = mapID,
		level = 15,
		size = FULL_PARTY,
		party = SampleMembers(TEST_PARTY, maps, 1),
		isTest = true,
	})
	BUI.Print('Keystone reminder test shown. Run /bui party again to hide it.')
end

Auras.Add('keystoneReminder', KeystoneReminder, { settings = 'keystoneReminder' })
