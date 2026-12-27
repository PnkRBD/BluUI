local _, BUI = ...

local BUILib = BUI.BUILibClient
local Widget = BUILib.Widget
local Motion = BUILib.Motion
local Skin = BUI.Skinning
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local Scale = Pixel.Scale
local IsSecret = BUI.Tools.IsSecretValue
local PALETTE = Skin.PALETTE

local KEY = 'Skinning.PremadeGroups'
local BUTTON_HEIGHT = 24
local WINDOW = { width = 960, height = 624, edge = 12, scrollPad = 8, footer = 12, toolbar = 12 }
WINDOW.listTop = WINDOW.toolbar + BUTTON_HEIGHT + 2
WINDOW.listBottom = WINDOW.footer + BUTTON_HEIGHT + 8
local TILE = { top = 54, size = 44, gap = 4 }
local TAGS_TOP = TILE.top + TILE.size + 20
local BODY_TOP = TAGS_TOP - WINDOW.toolbar
local BAR = { gap = 6, sortWidth = 130, buttonPad = 14 }
local FIELD = { inset = 10, hint = 'Search +10, 10-15 or a dungeon', raidHint = 'Search raid groups', completeGap = 2 }
local ROW = { gap = 4, inset = 6, slot = 18, slotGap = 2 }
local TAG = { pad = 8, gap = 6, cross = 9 }
local PANEL = { pad = 12, gap = 4, header = 18, headerMiddle = 6, section = 8, checkRow = 24, inset = 8, textGap = 8, flagHeight = 22, serverRow = 24, serversWidth = 290, eye = 16 }
local SHEET = { column = 160, gap = 14 }
local TABS = { height = 26, gap = 2 }
local ALPHA = { dimmed = 0.45, emptyRole = 0.3, tileOff = 0.45, lit = 0.08 }
local SHADE = { window = 1, stripe = 1.28, edge = 2, background = 1 }

local LAYOUTS = {
	regular = { height = 44, icon = 32, upper = 7, lower = -8 },
	compact = { height = 32, icon = 24, upper = 6, lower = -6 },
}
local COLUMNS = {
	{ key = 'dungeon', label = 'Dungeon picture', width = 34 },
	{ key = 'title', label = 'Group title' },
	{ key = 'name', label = 'Leader name', width = 120 },
	{ key = 'group', label = 'Group members', width = 98 },
	{ key = 'leader', label = 'Leader score', width = 44 },
	{ key = 'action', label = 'Sign up', width = 116 },
}

local DUNGEON_CATEGORY, RAID_CATEGORY = 2, 3
local FALLBACK_ICON = 'Interface/Icons/INV_Relics_Hourglass'
local ANY = 'Any'
local ROLES = { 'TANK', 'HEALER', 'DAMAGER' }
local ROLE_ATLAS = { TANK = 'groupfinder-icon-role-micro-tank', HEALER = 'groupfinder-icon-role-micro-heal', DAMAGER = 'groupfinder-icon-role-micro-dps' }
local ROLE_NAMES = { TANK = 'Tank', HEALER = 'Healer', DAMAGER = 'Damage' }
local SLOT_ROLES = { 'TANK', 'HEALER', 'DAMAGER', 'DAMAGER', 'DAMAGER' }
local SLOT_RANK = { 1, 1, 1, 2, 3 }

local DIFFICULTIES = {
	{ key = 'difficultyNormal', label = PLAYER_DIFFICULTY1 },
	{ key = 'difficultyHeroic', label = PLAYER_DIFFICULTY2 },
	{ key = 'difficultyMythic', label = PLAYER_DIFFICULTY6 },
	{ key = 'difficultyMythicPlus', label = PLAYER_DIFFICULTY_MYTHIC_PLUS },
}
local RAID_DIFFICULTIES = { DIFFICULTIES[1], DIFFICULTIES[2], DIFFICULTIES[3] }
local PLAYSTYLES = {}
for value = 1, 4 do PLAYSTYLES[value] = { key = 'generalPlaystyle' .. value, label = _G['GROUP_FINDER_GENERAL_PLAYSTYLE' .. value] } end

-- own ones are ours, the rest sit in Blizzard's filter
local HAS_TANK = { key = 'hasTank', label = LFG_LIST_HAS_TANK }
local HAS_HEALER = { key = 'hasHealer', label = LFG_LIST_HAS_HEALER }
local GROUP_FIT = { key = 'groupFit', label = 'Fits my group', own = true }
local REQUIREMENTS = {
	{ key = 'needsTank', label = LFG_LIST_NEEDS_TANK, role = 'TANK' },
	{ key = 'needsHealer', label = LFG_LIST_NEEDS_HEALER, role = 'HEALER' },
	{ key = 'needsDamage', label = LFG_LIST_NEEDS_DAMAGE, role = 'DAMAGER' },
	{ key = 'needsMyClass', label = LFG_LIST_CLASS_AVAILABLE:format(UnitClass('player')) },
	HAS_TANK,
	HAS_HEALER,
	{ key = 'hasLust', label = 'Has lust', own = true },
	GROUP_FIT,
}
local RAID_REQUIREMENTS = { HAS_TANK, HAS_HEALER, GROUP_FIT }

local SORTS = {
	{ label = 'Leader score', sort = 'score' },
	{ label = 'Newest', sort = 'newest' },
	{ label = 'Leader best run', sort = 'best' },
	{ label = 'Open slots', sort = 'slots' },
}
local RAID_SORTS = {
	{ label = 'Newest', sort = 'newest' },
	{ label = 'Open slots', sort = 'slots' },
	{ label = 'Most members', sort = 'members' },
}

local Comp = {
	lust = { 'SHAMAN', 'MAGE', 'HUNTER', 'EVOKER' },
	choices = { { key = 'any', label = ANY }, { key = 'physical', label = 'Physical' }, { key = 'magic', label = 'Caster' } },
	labels = { physical = 'Physical', magic = 'Caster', mixed = 'Mixed' },
	damage = {},
}
local REACH = {}
local REACH_LABELS = { melee = 'Melee', ranged = 'Ranged', mixed = 'Melee and ranged' }
local SPECS = {
	{ damage = 'physical', reach = 'melee', 71, 72, 103, 255, 260, 261, 269 },
	{ damage = 'physical', reach = 'ranged', 253, 254 },
	{ damage = 'magic', reach = 'melee', 70, 251, 252, 259, 263, 577 },
	{ damage = 'magic', reach = 'ranged', 62, 63, 64, 102, 258, 262, 265, 266, 267, 1467, 1473, 1480 },
}
for _, specs in ipairs(SPECS) do
	for _, specID in ipairs(specs) do Comp.damage[specID], REACH[specID] = specs.damage, specs.reach end
end

local REGIONS = {
	{ key = 'us', label = 'US', tip = 'Every other server in the Americas.' },
	{ key = 'oceanic', label = 'Oceanic', realms = { "Aman'Thul", 'Barthilas', 'Caelestrasz', "Dath'Remar", 'Dreadmaul', 'Frostmourne', 'Gundrak', "Jubei'Thos", "Khaz'goroth", 'Nagrand', 'Saurfang', 'Thaurissan' } },
	{ key = 'latam', label = 'Latin America', realms = { 'Drakkari', "Quel'Thalas", 'Ragnaros' } },
	{ key = 'brazil', label = 'Brazil', realms = { 'Azralon', 'Gallywix', 'Goldrinn', 'Nemesis', 'Tol Barad' } },
}
local HAS_REGIONS = GetCurrentRegion() == 1
local regionByRealm, regionRealms = {}, {}

local function RealmKey(realm) return (realm:lower():gsub('[%s%p]', '')) end

for _, region in ipairs(REGIONS) do
	for _, realm in ipairs(region.realms or {}) do
		regionByRealm[RealmKey(realm)] = region.key
		regionRealms[#regionRealms + 1] = realm:gsub('%s', '')
	end
	region.tip = region.tip or table.concat(region.realms, ', ')
end

local DONE_TEXT = {
	declined = 'Declined', declined_full = 'Group full', declined_delisted = 'Delisted', timedout = 'Expired',
	cancelled = 'Cancelled', failed = 'Failed', invitedeclined = 'Declined invite', inviteaccepted = 'Joined',
}
local LIVE_TEXT = { applied = 'Applied', invited = 'Invited' }

local context = Skin.Define('premadegroups', {
	name = 'Premade Groups',
	description = 'Replaces Premade Groups for dungeons and raids: filters, leader scores and one-click sign up with your saved roles.',
	icon = 'Interface/LFGFrame/UI-LFG-PORTRAIT',
	optIn = true,
})

-- shared with PremadeListing and MythicLoot
local Panel, Strip, Bar, Look = {}, {}, {}, {}

local finder
local category, isRaid = DUNGEON_CATEGORY, false
local searchFilters, preferredFilters = 0, 0
local entries, rows, rank, searchRealms = {}, {}, {}, {}
local entryByID, dirtyIDs, rowByID = {}, {}, {}
local advanced, pickedDungeons
local dungeonsCleared = false
local searchedWith = { dungeons = {} }
local resortPending = true
local searching, searchFailed, searched = false, false, false
local openPanel
local RefreshContent
local QueueRefresh = BUI.Dispatcher.New(function() RefreshContent() end)

local function Settings() return BUI.GetDB().premadeGroups end

local function Realms() return BUI.db.global.premadeRealms end

local function Difficulties() return isRaid and RAID_DIFFICULTIES or DIFFICULTIES end

local function RegionOf(realm)
	return HAS_REGIONS and realm and (regionByRealm[RealmKey(realm)] or 'us') or nil
end

-- no server in the name means it's ours
local function RealmOf(name) return name:match('%-(.+)$') or GetNormalizedRealmName() end

local function ToggleInSet(set, key)
	set[key] = not set[key] or nil
end

local function BodyFont() return BUI.ThemeFontPath('body') end

local function Text(parent, size, role, justify, font)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, font or (size <= 10 and BodyFont() or BUILib.Font), '')
	text:SetJustifyH(justify or 'LEFT')
	text:SetWordWrap(false)
	Painter.Text(text, role)
	return text
end

local function SpanText(parent, size, role, y)
	local text = Text(parent, size, role)
	text:SetPoint('LEFT', 0, Scale(y))
	text:SetPoint('RIGHT', 0, Scale(y))
	return text
end

local function Rule(parent)
	return Painter.Fill(parent:CreateTexture(nil, 'ARTWORK'), 'skinBorder')
end

local function Icon(parent, size)
	local icon = parent:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(Scale(size), Scale(size))
	return icon
end

local function Glyph(parent, size, name, role)
	local glyph = Icon(parent, size)
	Widget.SetGlyph(glyph, BUILib.GetLibMedia(name))
	Painter.Tint(glyph, role)
	return glyph
end

local function GlyphOnly(parent, size, name, onClick)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(Scale(size), Scale(size))
	button.glyph = button:CreateTexture(nil, 'ARTWORK')
	button.glyph:SetAllPoints()
	Widget.SetGlyph(button.glyph, BUILib.GetLibMedia(name))
	Painter.Tint(button.glyph, 'skinLabel')
	button:SetScript('OnClick', onClick)
	return button
end

local function Light(parent, alpha, level)
	local light = parent:CreateTexture(nil, level and 'ARTWORK' or 'BACKGROUND', nil, level)
	light:SetAllPoints()
	light:SetColorTexture(1, 1, 1, alpha)
	light:Hide()
	return light
end

local function ShowTip(owner, anchor, text)
	GameTooltip:SetOwner(owner, anchor)
	GameTooltip:SetText(text)
	GameTooltip:Show()
end

local function ColorCode(red, green, blue)
	return '|cff' .. BUI.Hex(red, green, blue)
end

function Look.Lifted()
	local red, green, blue = BUILib.Theme.GetAccent()
	return math.lerp(red, 1, 0.4), math.lerp(green, 1, 0.4), math.lerp(blue, 1, 0.4)
end

local TallyText
do
	local TALLY_KEY = KEY .. '.Tally'
	local COUNTED = { applied = 'applied', declined = 'declined', declined_full = 'declined', timedout = 'expired' }

	local function Counts()
		local saved = BUI.db.char
		saved.premadeTally = saved.premadeTally or {}
		return saved.premadeTally
	end

	local function CountStatus(_, _, newStatus, oldStatus)
		local key = COUNTED[newStatus]
		if not key or oldStatus == newStatus then return end
		if key ~= 'applied' and oldStatus ~= 'applied' then return end
		local counts = Counts()
		counts[key] = (counts[key] or 0) + 1
	end

	function TallyText()
		local counts, bright = Counts(), ColorCode(Painter.Color('skinTitle'))
		local function Number(key) return bright .. (counts[key] or 0) .. '|r' end
		return ('Applied %s  ·  Declined %s  ·  Expired %s'):format(Number('applied'), Number('declined'), Number('expired'))
	end

	Skin.OnToggle('premadegroups', function(enabled)
		if enabled then
			BUI.Events:Register('LFG_LIST_APPLICATION_STATUS_UPDATED', TALLY_KEY, CountStatus)
		else
			BUI.Events:Unregister('LFG_LIST_APPLICATION_STATUS_UPDATED', TALLY_KEY)
		end
	end)
	-- the tally is per session, a reload keeps it
	BUI.Events:Once('PLAYER_ENTERING_WORLD', TALLY_KEY, function(_, isInitialLogin)
		if isInitialLogin then BUI.db.char.premadeTally = nil end
	end)
end

local function AvailableRoles()
	local tank, healer, damage = C_LFGList.GetAvailableRoles()
	return { TANK = tank, HEALER = healer, DAMAGER = damage }
end

local function SavedRoles()
	local saved = BUI.db.char
	saved.premadeRoles = saved.premadeRoles or {}
	return saved.premadeRoles
end

local function ChosenRoles(available)
	local saved, chosen = SavedRoles(), {}
	for _, role in ipairs(ROLES) do chosen[role] = (saved[role] and available[role]) and true or false end
	if chosen.TANK or chosen.HEALER or chosen.DAMAGER then return chosen end

	local spec = C_SpecializationInfo.GetSpecialization()
	local role = spec and GetSpecializationRole(spec)
	if role and available[role] then chosen[role] = true end
	return chosen
end

local function ToggleRole(role)
	local saved, chosen = SavedRoles(), ChosenRoles(AvailableRoles())
	for _, each in ipairs(ROLES) do saved[each] = chosen[each] end
	saved[role] = not saved[role]
	resortPending = true
	RefreshContent()
end

local DungeonArt, Activity, DungeonGroups
do
	local GROUP_FILTERS = {
		[DUNGEON_CATEGORY] = bit.bor(Enum.LFGListFilter.CurrentSeason, Enum.LFGListFilter.PvE),
		[RAID_CATEGORY] = bit.bor(Enum.LFGListFilter.Recommended, Enum.LFGListFilter.PvE),
	}
	local activities, groupLists = {}, {}

	function DungeonArt(info)
		local journalID = (info.mapID or 0) > 0 and C_EncounterJournal.GetInstanceForGameMap(info.mapID)
		local journalName, loreImage, buttonImage, _
		if journalID then journalName, _, _, _, loreImage, buttonImage = EJ_GetInstanceInfo(journalID) end

		local name, texture, _, background = BUI.Tools.ChallengeMapForActivity(info.fullName)
		if name then return name, texture, background, loreImage end
		if not journalID then return info.fullName, FALLBACK_ICON end
		return journalName, buttonImage or FALLBACK_ICON, loreImage, loreImage
	end

	local function DifficultyKey(info)
		if info.isMythicPlusActivity then return 'difficultyMythicPlus' end
		if info.isMythicActivity then return 'difficultyMythic' end
		if info.isHeroicActivity then return 'difficultyHeroic' end
		if info.isNormalActivity then return 'difficultyNormal' end
	end

	local function ReadActivity(activityID)
		local info = C_LFGList.GetActivityInfoTable(activityID)
		if not info or not GROUP_FILTERS[info.categoryID] then return false end
		local name, texture, _, wide = DungeonArt(info)
		return {
			label = info.isMythicPlusActivity and name or info.fullName, texture = texture, wide = wide,
			groupID = info.groupFinderActivityGroupID, difficulty = DifficultyKey(info),
			raid = info.categoryID == RAID_CATEGORY, maxPlayers = info.maxNumPlayers or 0,
		}
	end

	function Activity(activityID)
		if activities[activityID] == nil then activities[activityID] = ReadActivity(activityID) end
		return activities[activityID]
	end

	local function ReadGroups()
		local list = {}
		for _, groupID in ipairs(C_LFGList.GetAvailableActivityGroups(category, GROUP_FILTERS[category])) do
			local name = C_LFGList.GetActivityGroupInfo(groupID)
			local activityID = C_LFGList.GetAvailableActivities(category, groupID, Enum.LFGListFilter.PvE)[1]
			local activity = activityID and Activity(activityID)
			if name then
				list[#list + 1] = { groupID = groupID, label = name, texture = activity and activity.texture or FALLBACK_ICON, wide = activity and activity.wide }
			end
		end
		table.sort(list, function(left, right) return left.label < right.label end)
		return list
	end

	function DungeonGroups()
		groupLists[category] = groupLists[category] or ReadGroups()
		return groupLists[category]
	end
end

local DropUnusableRoleFilters, LoadFilter, RememberSearch, SaveFilter, IsLoosened
do
	-- nothing ticked counts as everything ticked
	local function TickAllIfNone(choices)
		for _, choice in ipairs(choices) do
			if advanced[choice.key] then return end
		end
		for _, choice in ipairs(choices) do advanced[choice.key] = true end
	end

	function DropUnusableRoleFilters()
		local stored, available = C_LFGList.GetAdvancedFilter(), AvailableRoles()
		local dropped = false
		for _, item in ipairs(REQUIREMENTS) do
			if item.role and stored[item.key] and not available[item.role] then
				stored[item.key] = false
				dropped = true
			end
		end
		if dropped then C_LFGList.SaveAdvancedFilter(stored) end
	end

	function RememberSearch()
		for key, value in pairs(advanced) do
			if key ~= 'activities' then searchedWith[key] = value end
		end
		searchedWith.dungeons = CopyTable(pickedDungeons)
	end

	function LoadFilter()
		if isRaid then
			advanced = Settings().raidFilter
		else
			DropUnusableRoleFilters()
			advanced = C_LFGList.GetAdvancedFilter()
		end
		TickAllIfNone(Difficulties())
		TickAllIfNone(PLAYSTYLES)

		pickedDungeons = {}
		for _, groupID in ipairs(advanced.activities) do pickedDungeons[groupID] = true end
		dungeonsCleared = false
		RememberSearch()
	end

	function SaveFilter()
		advanced.activities = GetKeysArray(pickedDungeons)
		if not isRaid then C_LFGList.SaveAdvancedFilter(advanced) end
	end

	local function IsAnyAdded(items)
		for _, item in ipairs(items) do
			if advanced[item.key] and not searchedWith[item.key] then return true end
		end
		return false
	end

	-- the last results can't hold groups that search left out
	function IsLoosened()
		if isRaid then return false end
		for _, item in ipairs(REQUIREMENTS) do
			if searchedWith[item.key] and not advanced[item.key] then return true end
		end
		if IsAnyAdded(DIFFICULTIES) or IsAnyAdded(PLAYSTYLES) then return true end
		if advanced.minimumRating < searchedWith.minimumRating then return true end

		local before = searchedWith.dungeons
		if not next(before) then return false end
		if not next(pickedDungeons) then return true end
		for groupID in pairs(pickedDungeons) do
			if not before[groupID] then return true end
		end
		return false
	end
end

local function MembersByRole(entry)
	if entry.byRole then return entry.byRole end
	local byRole = { TANK = {}, HEALER = {}, DAMAGER = {} }
	for index = 1, entry.info.numMembers do
		local player = C_LFGList.GetSearchResultPlayerInfo(entry.id, index)
		local list = player and byRole[player.assignedRole]
		if list then list[#list + 1] = player end
	end
	entry.byRole = byRole
	return byRole
end

local function LeaderScore(info) return info.leaderOverallDungeonScore or 0 end

local function OpenSlots(entry)
	if entry.activity.raid then return entry.activity.maxPlayers - entry.info.numMembers end
	local counts = entry.counts
	return counts.TANK_REMAINING + counts.HEALER_REMAINING + counts.DAMAGER_REMAINING
end

local function HasSlotFor(counts, chosen)
	for _, role in ipairs(ROLES) do
		if chosen[role] and counts[role .. '_REMAINING'] > 0 then return true end
	end
	return false
end

local Viewer, Judge
do
	local specIDs

	-- search results only give the spec's name
	local function SpecIDs()
		local ids = {}
		for classID = 1, GetNumClasses() do
			local _, classFile = GetClassInfo(classID)
			for index = 1, classFile and GetNumSpecializationsForClassID(classID) or 0 do
				local specID, name = GetSpecializationInfoForClassID(classID, index)
				if name then ids[classFile .. name] = specID end
			end
		end
		return ids
	end

	local function SpecID(player)
		if not player.specName or IsSecret(player.specName) then return nil end
		specIDs = specIDs or SpecIDs()
		return specIDs[player.classFilename .. player.specName]
	end

	-- false when there are no damage dealers yet
	local function DamageKind(entry, kinds)
		local found = false
		for _, player in ipairs(MembersByRole(entry).DAMAGER) do
			local kind = kinds[SpecID(player)] or 'mixed'
			if found and found ~= kind then return 'mixed' end
			found = kind
		end
		return found
	end

	local function MatchesKind(entry, field, kinds)
		local wanted = Settings()[field]
		if wanted == 'any' then return true end
		if entry[field] == nil then entry[field] = DamageKind(entry, kinds) end
		return not entry[field] or entry[field] == wanted
	end

	local function HasLust(counts)
		for _, classFile in ipairs(Comp.lust) do
			if counts[classFile] > 0 then return true end
		end
		return false
	end

	local function GroupRoles()
		if not IsInGroup(LE_PARTY_CATEGORY_HOME) then return nil end
		local roles = { TANK = 0, HEALER = 0, DAMAGER = 0, NONE = 0, total = 0 }
		for index = 0, GetNumSubgroupMembers(LE_PARTY_CATEGORY_HOME) do
			local role = UnitGroupRolesAssigned(index == 0 and 'player' or 'party' .. index)
			if IsSecret(role) or not roles[role] then role = 'NONE' end
			roles[role] = roles[role] + 1
			roles.total = roles.total + 1
		end
		return roles
	end

	local function FitsGroup(entry, viewer)
		local group = viewer.group
		if entry.activity.raid then
			return entry.activity.maxPlayers == 0 or OpenSlots(entry) >= (group and group.total or 1)
		end
		if not group then return HasSlotFor(entry.counts, viewer.chosen) end

		for _, role in ipairs(ROLES) do
			if entry.counts[role .. '_REMAINING'] < group[role] then return false end
		end
		return OpenSlots(entry) >= group.total
	end

	local function PassesDungeon(entry, viewer)
		local counts, settings = entry.counts, Settings()
		if advanced.needsTank and counts.TANK > 0 then return false end
		if advanced.needsHealer and counts.HEALER > 0 then return false end
		if advanced.needsDamage and counts.DAMAGER >= 3 then return false end
		if advanced.needsMyClass and counts[viewer.class] > 0 then return false end
		if LeaderScore(entry.info) < advanced.minimumRating then return false end
		if settings.hasLust and not HasLust(counts) then return false end
		return MatchesKind(entry, 'comp', Comp.damage) and MatchesKind(entry, 'range', REACH)
	end

	local function Passes(entry, viewer)
		if entry.isApplication then return true end
		local info, counts, activity = entry.info, entry.counts, entry.activity
		if info.isDelisted then return false end
		if entry.realm and Realms().hidden[entry.realm] then return false end
		if entry.region and Realms().hiddenRegions[entry.region] then return false end
		if advanced.hasTank and counts.TANK == 0 then return false end
		if advanced.hasHealer and counts.HEALER == 0 then return false end
		if next(pickedDungeons) and not pickedDungeons[activity.groupID] then return false end
		if activity.difficulty and not advanced[activity.difficulty] then return false end
		local playstyle = PLAYSTYLES[info.generalPlaystyle]
		if playstyle and not advanced[playstyle.key] then return false end
		if Settings().groupFit and not FitsGroup(entry, viewer) then return false end
		return activity.raid or PassesDungeon(entry, viewer)
	end

	local function Problem(entry, chosen)
		local activity = entry.activity
		if entry.info.isDelisted then return 'Delisted' end
		if OpenSlots(entry) <= 0 and (not activity.raid or activity.maxPlayers > 0) then return 'Group full' end
		if not activity.raid and not HasSlotFor(entry.counts, chosen) then return 'No slot for you' end
		if entry.stale then return 'No longer matches' end
	end

	function Viewer(available)
		local _, class = UnitClass('player')
		return { chosen = ChosenRoles(available), class = class, group = GroupRoles() }
	end

	function Judge(entry, viewer)
		entry.stale = not Passes(entry, viewer)
		if entry.isApplication then
			local status = entry.pendingStatus == 'applied' and 'applied' or entry.appStatus
			entry.stateText = DONE_TEXT[status] or LIVE_TEXT[status]
			entry.dimmed = DONE_TEXT[entry.appStatus] ~= nil
		else
			entry.stateText = Problem(entry, viewer.chosen)
			entry.dimmed = entry.stateText ~= nil
		end
	end
end

local ReadEntry, CollectEntries
do
	local SORT_VALUES = {
		score = function(entry) return LeaderScore(entry.info) end,
		newest = function(entry) return -entry.info.age end,
		best = function(entry)
			local best = entry.info.leaderDungeonScoreInfo[1]
			return best and best.bestRunLevel or 0
		end,
		slots = OpenSlots,
		members = function(entry) return entry.info.numMembers end,
	}
	local SortValue

	local function BySort(left, right)
		if left.isApplication ~= right.isApplication then return left.isApplication end
		local leftValue, rightValue = SortValue(left), SortValue(right)
		if leftValue ~= rightValue then return leftValue > rightValue end
		if left.info.age ~= right.info.age then return left.info.age < right.info.age end
		return left.id < right.id
	end

	local function ByRank(left, right)
		if left.dimmed ~= right.dimmed then return right.dimmed end
		local leftRank, rightRank = rank[left.id] or math.huge, rank[right.id] or math.huge
		if leftRank ~= rightRank then return leftRank < rightRank end
		return BySort(left, right)
	end

	function ReadEntry(resultID)
		local entry = entryByID[resultID]
		if entry == false then return nil end
		if entry and not entry.dirty then return entry end
		-- everything about a group is secret while chat is locked
		if C_ChatInfo.InChatMessagingLockdown() or not C_LFGList.HasSearchResultInfo(resultID) then return entry end

		local info = C_LFGList.GetSearchResultInfo(resultID)
		local activity = Activity(info.activityIDs[1])
		if not activity then
			entryByID[resultID] = false
			return nil
		end

		local _, appStatus, pendingStatus = C_LFGList.GetApplicationInfo(resultID)
		local realm = info.leaderName and RealmOf(info.leaderName)
		entry = entry or { id = resultID }
		entry.info, entry.activity = info, activity
		entry.realm, entry.region = realm, RegionOf(realm)
		entry.counts = C_LFGList.GetSearchResultMemberCounts(resultID)
		entry.appStatus, entry.pendingStatus = appStatus, pendingStatus
		entry.isApplication = appStatus ~= 'none' or pendingStatus ~= nil
		entry.byRole, entry.comp, entry.range, entry.dirty = nil, nil, nil, false
		entryByID[resultID] = entry
		return entry
	end

	local function AddEntry(resultID, viewer)
		local entry = ReadEntry(resultID)
		if not entry then return end
		if entry.realm then searchRealms[entry.realm] = (searchRealms[entry.realm] or 0) + 1 end
		Judge(entry, viewer)
		-- a row you're looking at stays put until the next sort
		if not entry.stale or not resortPending and rank[resultID] then entries[#entries + 1] = entry end
	end

	function CollectEntries(viewer)
		wipe(entries)
		wipe(searchRealms)
		wipe(dirtyIDs)

		local seen = {}
		local _, results = C_LFGList.GetSearchResults()
		for _, list in ipairs({ C_LFGList.GetApplications(), results }) do
			for _, resultID in ipairs(list) do
				if not seen[resultID] then AddEntry(resultID, viewer) end
				seen[resultID] = true
			end
		end

		SortValue = SORT_VALUES[isRaid and Settings().raidSort or Settings().sort] or SORT_VALUES.newest
		if resortPending then
			table.sort(entries, BySort)
			wipe(rank)
			for index, entry in ipairs(entries) do rank[entry.id] = index end
			resortPending = false
		end
		table.sort(entries, ByRank)
	end
end

local function Search()
	RememberSearch()
	searching, searchFailed = true, false
	local languages = C_LFGList.GetLanguageSearchFilter()
	if isRaid then
		C_LFGList.Search(category, searchFilters, preferredFilters, languages)
	else
		C_LFGList.Search(category, Enum.LFGListFilter.Recommended, Enum.LFGListFilter.PvE, languages, nil, advanced)
	end
	RefreshContent()
end

-- a timer isn't allowed to search, the next key or scroll after it runs out is
local RestartCountdown, StartAutoSearch, StopAutoSearch, SearchWhenDue
do
	local dueAt = 0
	local ticker

	local function PaintCountdown()
		local text = finder.autoText
		local isOn = Settings().autoSearch
		text:SetWidth(isOn and Scale(28) or 0)
		text:SetText(isOn and math.max(0, math.ceil(dueAt - GetTime())) .. 's' or '')
	end

	function RestartCountdown()
		dueAt = GetTime() + 30
		PaintCountdown()
	end

	function StopAutoSearch()
		if ticker then ticker:Cancel() end
		ticker = nil
	end

	function StartAutoSearch()
		StopAutoSearch()
		RestartCountdown()
		if Settings().autoSearch then ticker = C_Timer.NewTicker(1, PaintCountdown) end
	end

	function SearchWhenDue()
		if Settings().autoSearch and not searching and GetTime() >= dueAt then Search() end
	end
end

local function ApplyFilters()
	resortPending = true
	RefreshContent()
	finder.scroll:SetVerticalScroll(0)
end

local function FilterChanged()
	SaveFilter()
	if not IsLoosened() then return ApplyFilters() end
	Search()
	finder.scroll:SetVerticalScroll(0)
end

local function SetRating(rating)
	advanced.minimumRating = rating
	SaveFilter()
	ApplyFilters()
	if IsLoosened() then Search() end
end

local function RealmsChanged(resort)
	if resort then resortPending = true end
	RefreshContent()
	Panel.OnRealmsChanged()
end

local function ToggleHidden(realm)
	ToggleInSet(Realms().hidden, realm)
	RealmsChanged(true)
end

local function ToggleFlagged(realm)
	ToggleInSet(Realms().flagged, realm)
	RealmsChanged(false)
end

local function RealmText(realm)
	if not Realms().flagged[realm] then return realm end
	return ColorCode(BUI.ThemeColor('danger')) .. realm .. '|r'
end

local function AddServerLines(realm)
	local labelR, labelG, labelB = Painter.Color('skinLabel')
	local valueR, valueG, valueB = Painter.Color(Realms().flagged[realm] and 'danger' or 'skinTitle')
	GameTooltip:AddLine(' ')
	GameTooltip:AddDoubleLine('Server', realm, labelR, labelG, labelB, valueR, valueG, valueB)
	GameTooltip:AddLine('Right-click to hide or flag this server', labelR, labelG, labelB)
end

-- items go above the server ones
local function ServerMenu(realm, hideText, items)
	local realms = Realms()
	tAppendAll(items, {
		{ title = realm },
		{ text = hideText, checked = realms.hidden[realm] == true, callback = function() ToggleHidden(realm) end },
		{ text = 'Flag this server', checked = realms.flagged[realm] == true, callback = function() ToggleFlagged(realm) end },
	})
	Skin.ContextMenu(items, { width = 230 })
end

local function ShowBlockerTip(button)
	local reason = button.blocker or button.caution
	if not reason then return end
	local red, green, blue = BUI.ThemeColor('danger')
	GameTooltip:SetOwner(button, 'ANCHOR_TOP')
	GameTooltip:SetText(reason, red, green, blue, 1, true)
	GameTooltip:Show()
end

local function CreateSlot(parent, role)
	local slot = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	slot:SetSize(Scale(ROW.slot), Scale(ROW.slot))
	Skin.PaintPanelBackdrop(slot)
	slot.fill = Icon(slot, ROW.slot - 2)
	slot.fill:SetPoint('CENTER')
	slot.role = slot:CreateTexture(nil, 'OVERLAY')
	slot.role:SetAllPoints(slot.fill)
	slot.role:SetAtlas(ROLE_ATLAS[role])
	return slot
end

local function PaintSlot(slot, classFile)
	local color = RAID_CLASS_COLORS[classFile]
	slot.fill:SetShown(color ~= nil)
	if color then slot.fill:SetColorTexture(color.r, color.g, color.b, 1) end
	slot.role:SetAlpha(color and 1 or ALPHA.emptyRole)
end

function Strip.Cover(parent)
	local edge = Pixel.PixelSize(1)
	local cover = CreateFrame('Frame', nil, parent)
	cover:SetPoint('TOPLEFT', edge, -edge)
	cover:SetPoint('BOTTOMRIGHT', -edge, edge)
	cover:SetFrameLevel(parent:GetFrameLevel() + 10)
	local plate = Painter.Fill(cover:CreateTexture(nil, 'BACKGROUND'), 'skinBackground')
	plate:SetAllPoints()
	plate:SetAlpha(0.8)
	cover.label = Text(cover, 14, 'skinTitle', 'CENTER')
	cover.label:SetPoint('CENTER')
	cover:Hide()
	return cover
end

local PlaceColumns
do
	local SLIDE = { easing = Motion.Ease.outCubic }

	local function PlaceColumn(row, column, side, offset, duration)
		if column.side == side then
			Motion.To(column, 'x', offset, duration, SLIDE)
			return
		end
		column.side = side
		column:ClearAllPoints()
		column:SetPoint(side, row, side, offset, 0)
	end

	-- the title takes whatever room is left, so it hangs between its neighbours
	local function PlaceTitle(row, before, after)
		local title, inset, gap = row.columns.title, Scale(ROW.inset), Scale(8)
		title:ClearAllPoints()
		if before then
			title:SetPoint('LEFT', before, 'RIGHT', gap, 0)
		else
			title:SetPoint('LEFT', row, 'LEFT', inset, 0)
		end
		if after then
			title:SetPoint('RIGHT', after, 'LEFT', -gap, 0)
		else
			title:SetPoint('RIGHT', row, 'RIGHT', -inset, 0)
		end
	end

	function PlaceColumns(row, duration)
		local order, columns = Settings().columns, row.columns
		local titleIndex = tIndexOf(order, 'title')

		local x = Scale(ROW.inset)
		for index = 1, titleIndex - 1 do
			local column = columns[order[index]]
			PlaceColumn(row, column, 'LEFT', x, duration)
			x = x + column.width + Scale(8)
		end
		x = Scale(ROW.inset)
		for index = #order, titleIndex + 1, -1 do
			local column = columns[order[index]]
			PlaceColumn(row, column, 'RIGHT', -x, duration)
			x = x + column.width + Scale(8)
		end
		PlaceTitle(row, columns[order[titleIndex - 1]], columns[order[titleIndex + 1]])
	end
end

local FillAction, AddAction
do
	local ACTION_TEXT = { cancel = 'Cancel', pending = 'Pending', apply = 'Sign up' }

	local function PaintAction(action)
		Painter.Text(action.label, action.mode == 'apply' and 'skinTitle' or 'skinLabel')
	end

	local function ActionMode(entry)
		if entry.pendingStatus == 'applied' then return 'pending' end
		if entry.isApplication then return entry.appStatus == 'applied' and 'cancel' or nil end
		if entry.signing then return 'pending' end
		return not entry.stateText and 'apply' or nil
	end

	function FillAction(row, entry, blocker)
		local action, status = row.action, row.statusText
		local mode = ActionMode(entry)
		action.entry, action.mode = entry, mode
		action.blocker = mode == 'apply' and blocker or nil
		action.label:SetText(ACTION_TEXT[mode or 'apply'])
		PaintAction(action)
		action:SetWidth(action.label:GetUnboundedStringWidth() + Scale(4))
		action:SetAlpha(action.blocker and ALPHA.dimmed or 1)
		action:SetShown(mode ~= nil)

		local isWaiting = mode == 'cancel' or mode == 'pending'
		row.mark:SetShown(isWaiting)
		if isWaiting then row.mark:SetColorTexture(BUILib.Theme.GetAccent()) end

		status:ClearAllPoints()
		if mode == 'cancel' then
			status:SetPoint('RIGHT', action.label, 'LEFT')
			status:SetText(ColorCode(Look.Lifted()) .. 'Signed up|r  ·  ')
		else
			status:SetPoint('RIGHT')
			status:SetText(not mode and not entry.dimmed and entry.stateText or '')
		end
	end

	local function SignUp(action)
		local entry = action.entry
		if action.mode == 'cancel' then return C_LFGList.CancelApplication(entry.id) end
		if action.mode ~= 'apply' or action.blocker then return end

		local chosen = ChosenRoles(AvailableRoles())
		C_LFGList.ApplyToGroup(entry.id, chosen.TANK, chosen.HEALER, chosen.DAMAGER)
		entry.signing = true
		FillAction(action.row, entry)
		C_Timer.After(3, function()
			entry.signing = nil
			RefreshContent()
		end)
	end

	local function EnterAction(action)
		if action.mode == 'apply' then
			action.label:SetTextColor(Look.Lifted())
		else
			Painter.Text(action.label, 'skinTitle')
		end
		action.row.lit:Show()
		ShowBlockerTip(action)
	end

	local function LeaveAction(action)
		PaintAction(action)
		if not action.row:IsMouseOver() then action.row.lit:Hide() end
		GameTooltip:Hide()
	end

	function AddAction(row, column)
		local action = CreateFrame('Button', nil, column)
		action:SetHeight(Scale(BUTTON_HEIGHT))
		action:SetPoint('RIGHT')
		action.label = Text(action, 11, 'skinTitle', 'RIGHT')
		action.label:SetPoint('RIGHT')
		action:SetScript('OnClick', SignUp)
		action:SetScript('OnEnter', EnterAction)
		action:SetScript('OnLeave', LeaveAction)
		action.row, row.action = row, action

		row.statusText = Text(column, 11, 'skinTitle', 'RIGHT')
		row.mark = row:CreateTexture(nil, 'OVERLAY')
		row.mark:SetPoint('TOPLEFT')
		row.mark:SetPoint('BOTTOMLEFT')
		row.mark:SetWidth(Scale(3))
		row.mark:Hide()
	end
end

local CreateRow
do
	local function EnterRow(row)
		row.lit:Show()
		local entry = row.entry
		if not entry then return end
		GameTooltip:SetOwner(row, 'ANCHOR_RIGHT')
		LFGListUtil_SetSearchEntryTooltip(GameTooltip, entry.id)
		if entry.realm then AddServerLines(entry.realm) end
		GameTooltip:Show()
	end

	local function LeaveRow(row)
		if not row:IsMouseOver() then row.lit:Hide() end
		GameTooltip:Hide()
	end

	local function ClickRow(row, mouseButton)
		local realm = row.entry and row.entry.realm
		if mouseButton == 'RightButton' and realm then ServerMenu(realm, 'Hide groups from this server', {}) end
	end

	local function AddColumns(row, height)
		row.columns = {}
		for _, info in ipairs(COLUMNS) do
			local column = CreateFrame('Frame', nil, row)
			column.width = Scale(info.width or 0)
			column:SetSize(info.width and column.width or 1, height)
			row.columns[info.key] = column
		end
	end

	local function AddSlots(row, column)
		row.slots = {}
		for index, role in ipairs(SLOT_ROLES) do
			local slot = CreateSlot(column, role)
			slot:SetPoint('LEFT', Scale((index - 1) * (ROW.slot + ROW.slotGap)), 0)
			row.slots[index] = slot
		end
		row.countText = Text(column, 11, 'skinText')
		row.countText:SetPoint('LEFT')
	end

	function CreateRow(layout)
		local height = Scale(layout.height)
		local row = CreateFrame('Button', nil, finder.child, 'BackdropTemplate')
		row:SetHeight(height)
		row:SetPoint('TOPLEFT')
		row:SetPoint('RIGHT')
		Skin.PaintBackdrop(row, PALETTE.card)
		row.lit = Light(row, 0.04, -8)

		AddColumns(row, height)
		local columns = row.columns
		row.icon = Icon(columns.dungeon, layout.icon)
		row.icon:SetPoint('CENTER')
		Skin.SquareIcon(columns.dungeon, row.icon, 1)
		row.nameText = SpanText(columns.title, 12, 'skinText', layout.upper)
		row.subText = SpanText(columns.title, 10, 'skinLabel', layout.lower)
		row.leaderText = SpanText(columns.name, 12, 'skinText', layout.upper)
		row.realmText = SpanText(columns.name, 10, 'skinLabel', layout.lower)
		row.scoreText = Text(columns.leader, 12, 'skinTitle', 'RIGHT')
		row.scoreText:SetPoint('RIGHT', 0, Scale(layout.upper))
		row.bestText = Text(columns.leader, 10, 'skinText', 'RIGHT')
		row.bestText:SetPoint('RIGHT', 0, Scale(layout.lower))
		AddSlots(row, columns.group)
		AddAction(row, columns.action)
		row.cover = Strip.Cover(row)

		row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
		row:SetScript('OnClick', ClickRow)
		row:SetScript('OnEnter', EnterRow)
		row:SetScript('OnLeave', LeaveRow)
		PlaceColumns(row, 0)
		return row
	end
end

local FillRow
do
	local ROLE_MARKS = {}
	for index, role in ipairs(ROLES) do ROLE_MARKS[index] = CreateAtlasMarkup(ROLE_ATLAS[role], 12, 12) end

	local function Age(seconds)
		if seconds < 60 then return 'just now' end
		if seconds < 3600 then return ('%d min ago'):format(math.floor(seconds / 60)) end
		return ('%d hr ago'):format(math.floor(seconds / 3600))
	end

	local function Subtitle(entry, settings)
		local info, parts = entry.info, {}
		local playstyle = settings.showPlaystyle and PLAYSTYLES[info.generalPlaystyle]
		if playstyle then parts[#parts + 1] = playstyle.label end
		if settings.showServer and entry.realm then parts[#parts + 1] = RealmText(entry.realm) end
		if settings.showAge then parts[#parts + 1] = Age(info.age) end
		if info.requiredItemLevel > 0 then parts[#parts + 1] = ('%d+ ilvl'):format(info.requiredItemLevel) end
		if (info.requiredDungeonScore or 0) > 0 then parts[#parts + 1] = ('%d+ score'):format(info.requiredDungeonScore) end
		return table.concat(parts, '  ·  ')
	end

	-- group names can be secret or censored, then the dungeon has to do
	local function Title(entry)
		local dungeon, name = entry.activity.label, entry.info.name
		if entry.info.censored or not name or IsSecret(name) then return dungeon end
		return dungeon .. '  ' .. ColorCode(Painter.Color('skinLabel')) .. name .. '|r'
	end

	local function LeaderName(leader)
		if not leader or IsSecret(leader) then return '' end
		return leader:match('^[^%-]+') or leader
	end

	local function FillRaid(row, entry)
		local counts, members, maxPlayers = entry.counts, entry.info.numMembers, entry.activity.maxPlayers
		row.countText:SetText(('%s %d  %s %d  %s %d'):format(ROLE_MARKS[1], counts.TANK, ROLE_MARKS[2], counts.HEALER, ROLE_MARKS[3], counts.DAMAGER))
		row.scoreText:SetText(maxPlayers > 0 and ('%d/%d'):format(members, maxPlayers) or members)
		row.bestText:SetText('')
	end

	local function FillDungeon(row, entry, settings)
		local byRole = MembersByRole(entry)
		for index, slot in ipairs(row.slots) do
			local player = byRole[SLOT_ROLES[index]][SLOT_RANK[index]]
			PaintSlot(slot, player and player.classFilename)
		end

		local score = LeaderScore(entry.info)
		row.scoreText:SetText(score > 0 and BUI.Tools.DungeonScoreColor(score):WrapTextInColorCode(score) or '')
		local best = entry.info.leaderDungeonScoreInfo[1]
		if settings.showBest and best and best.bestRunLevel > 0 then
			row.bestText:SetText('+' .. best.bestRunLevel)
			Painter.Text(row.bestText, best.finishedSuccess and 'skinText' or 'skinLabel')
		else
			row.bestText:SetText('')
		end
	end

	function FillRow(row, entry, blocker)
		local settings, isRaidEntry = Settings(), entry.activity.raid
		row.entry = entry
		row.icon:SetTexture(entry.activity.texture)
		row.nameText:SetText(Title(entry))
		row.subText:SetText(Subtitle(entry, settings))
		row.leaderText:SetText(LeaderName(entry.info.leaderName))
		row.realmText:SetText(entry.realm and RealmText(entry.realm) or '')

		row.countText:SetShown(isRaidEntry)
		for _, slot in ipairs(row.slots) do slot:SetShown(not isRaidEntry) end
		if isRaidEntry then
			FillRaid(row, entry)
		else
			FillDungeon(row, entry, settings)
		end
		FillAction(row, entry, blocker)

		row.cover:SetShown(entry.dimmed)
		row.cover.label:SetText(entry.dimmed and entry.stateText:upper() or '')
		for _, column in pairs(row.columns) do column:SetAlpha(entry.dimmed and ALPHA.dimmed or 1) end
		Pixel.SetBorderColor(row, 0, 0, 0, 0)
	end
end

local PaintRows, OnListScroll
do
	local isCompact, firstRow, rowBlocker
	local regularRows, compactRows = {}, {}

	local function Layout() return Settings().compact and LAYOUTS.compact or LAYOUTS.regular end

	local function HideRow(row)
		row.entry = nil
		row.lit:Hide()
		row:Hide()
	end

	-- frames never go away, so each layout keeps its own rows
	local function SwitchRowsForLayout()
		if isCompact == Settings().compact then return end
		for _, row in ipairs(rows) do HideRow(row) end
		isCompact = Settings().compact
		rows = isCompact and compactRows or regularRows
		for _, row in ipairs(rows) do PlaceColumns(row, 0) end
	end

	-- only as many rows as fit, they get refilled while it scrolls
	function PaintRows(blocker)
		SwitchRowsForLayout()
		local layout, scroll = Layout(), finder.scroll
		local step = layout.height + ROW.gap
		local maxScroll = math.max(0, Scale(#entries * step) - scroll:GetHeight())
		if scroll:GetVerticalScroll() > maxScroll then scroll:SetVerticalScroll(maxScroll) end

		firstRow = math.floor(scroll:GetVerticalScroll() / Scale(step)) + 1
		rowBlocker = blocker
		wipe(rowByID)
		local count = math.ceil((WINDOW.height - BODY_TOP - WINDOW.listTop - WINDOW.listBottom) / step) + 1
		for slot = 1, count do
			local index = firstRow + slot - 1
			local entry = entries[index]
			if entry then
				local row = rows[slot] or CreateRow(layout)
				rows[slot] = row
				row:SetPoint('TOPLEFT', 0, -Scale((index - 1) * step))
				rowByID[entry.id] = row
				FillRow(row, entry, blocker)
				row:SetBackdropColor(unpack(index % 2 == 1 and Look.stripe or Look.window))
				row:Show()
			elseif rows[slot] then
				HideRow(rows[slot])
			end
		end
		finder.child:SetHeight(math.max(1, Scale(#entries * step)))
	end

	function OnListScroll(scroll)
		local top = math.floor(scroll:GetVerticalScroll() / Scale(Layout().height + ROW.gap)) + 1
		if top ~= firstRow then PaintRows(rowBlocker) end
	end
end

local function SignUpBlocker(chosen)
	local queueMessage = LFGListUtil_GetActiveQueueMessage(true)
	if queueMessage then return queueMessage end
	if not LFGListUtil_IsAppEmpowered() then return LFG_LIST_APP_UNEMPOWERED end
	if IsInGroup(LE_PARTY_CATEGORY_HOME) and C_LFGList.IsCurrentlyApplying() then return LFG_LIST_APP_CURRENTLY_APPLYING end
	local _, active = C_LFGList.GetNumApplications()
	if active >= MAX_LFG_LIST_APPLICATIONS then return LFG_LIST_HIT_MAX_APPLICATIONS:format(MAX_LFG_LIST_APPLICATIONS) end
	if not (chosen.TANK or chosen.HEALER or chosen.DAMAGER) then return LFG_LIST_MUST_CHOOSE_SPEC end
end

local function RoleButton(parent, role)
	local button = CreateFrame('Button', nil, parent, 'BackdropTemplate')
	button:SetSize(Scale(24), Scale(24))
	Skin.PaintPanelBackdrop(button)
	button.icon = Icon(button, 18)
	button.icon:SetPoint('CENTER')
	button.icon:SetAtlas(ROLE_ATLAS[role])
	button.role = role
	button:SetScript('OnClick', function() ToggleRole(role) end)
	button:SetScript('OnEnter', function() ShowTip(button, 'ANCHOR_TOP', 'Sign up as ' .. ROLE_NAMES[role]) end)
	button:SetScript('OnLeave', GameTooltip_Hide)
	return button
end

do
	local function PaintRoles(available, chosen)
		for _, button in ipairs(finder.roleButtons) do
			local usable, picked = available[button.role] == true, chosen[button.role]
			button:SetEnabled(usable)
			button:SetAlpha(usable and 1 or ALPHA.dimmed)
			button.icon:SetDesaturated(not picked)
			button.icon:SetAlpha(picked and 1 or ALPHA.dimmed)
		end
	end

	local function PaintStart()
		local start, back = finder.startButton, finder.backButton
		local isListed = C_LFGList.HasActiveEntryInfo()
		start.blocker = not isListed and not LFGListUtil_IsAppEmpowered() and LFG_LIST_NOT_LEADER or nil
		start.label:SetText(isListed and 'View applicants' or 'Start a group')
		start:SetAlpha(start.blocker and ALPHA.dimmed or 1)
		for _, button in ipairs({ start, back }) do Strip.FitButton(button) end
	end

	local function EmptyMessage()
		if searching then return 'Searching...' end
		if searchFailed then return LFG_LIST_SEARCH_FAILED end
		if not searched then return 'Press Search to look for groups.' end
		return 'No groups match your filters.'
	end

	function Strip.FitButton(button)
		button:SetWidth(button.label:GetUnboundedStringWidth() + Scale(BAR.buttonPad * 2))
	end

	function RefreshContent()
		if not finder or not finder:IsShown() or not finder.main:IsShown() then return end
		local available = AvailableRoles()
		local viewer = Viewer(available)
		PaintRoles(available, viewer.chosen)
		CollectEntries(viewer)
		Bar.Paint()
		PaintRows(SignUpBlocker(viewer.chosen))
		PaintStart()
		finder.tallyText:SetText(TallyText())
		finder.emptyText:SetShown(#entries == 0)
		finder.emptyText:SetText(EmptyMessage())
		if openPanel then openPanel:Refresh() end
	end
end

local ListenLive
do
	local QueueDirty = BUI.Dispatcher.New(function()
		if not finder:IsShown() then return end
		local viewer = Viewer(AvailableRoles())
		local blocker = SignUpBlocker(viewer.chosen)
		for resultID in pairs(dirtyIDs) do
			local row = rowByID[resultID]
			local entry = row and ReadEntry(resultID)
			if entry then
				Judge(entry, viewer)
				FillRow(row, entry, blocker)
			end
		end
		wipe(dirtyIDs)
	end)

	local EVENTS = {
		LFG_LIST_SEARCH_RESULTS_RECEIVED = function()
			searching, searched, resortPending = false, true, true
			wipe(entryByID)
			RestartCountdown()
			QueueRefresh()
		end,
		LFG_LIST_SEARCH_FAILED = function()
			searching, searchFailed = false, true
			RestartCountdown()
			QueueRefresh()
		end,
		-- comes for every group in the list, so only that row gets redone
		LFG_LIST_SEARCH_RESULT_UPDATED = function(resultID)
			local entry = entryByID[resultID]
			if not entry then return end
			entry.dirty = true
			dirtyIDs[resultID] = true
			QueueDirty()
		end,
		LFG_LIST_APPLICATION_STATUS_UPDATED = function(resultID)
			local entry = entryByID[resultID]
			if entry then entry.dirty = true end
			QueueRefresh()
		end,
		PLAYER_ROLES_ASSIGNED = function()
			if Settings().groupFit then QueueRefresh() end
		end,
		GROUP_ROSTER_UPDATE = QueueRefresh,
		LFG_LIST_ACTIVE_ENTRY_UPDATE = QueueRefresh,
	}
	local function OnEvent(event, ...) EVENTS[event](...) end

	function ListenLive()
		for event in pairs(EVENTS) do BUI.Events:Register(event, KEY, OnEvent) end
		BUI.Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', KEY, QueueRefresh)
	end
end

local function HidePanel()
	if not openPanel then return end
	BUI.Events:Unregister('GLOBAL_MOUSE_DOWN', KEY)
	openPanel:Hide()
	openPanel = nil
end

do
	local function PressOutside()
		if not openPanel:IsMouseOver() and not openPanel.anchor:IsMouseOver() then HidePanel() end
	end

	Panel.panels, Panel.BUILDERS = {}, {}

	function Panel.Show(kind, anchor)
		local builder = Panel.BUILDERS[kind] or Panel.BuildFilters
		local panel = Panel.panels[kind] or builder(kind)
		local wasOpen = panel == openPanel
		HidePanel()
		if wasOpen then return end

		panel.anchor = anchor
		panel:ClearAllPoints()
		if panel.side == 'right' then
			panel:SetPoint('BOTTOMLEFT', anchor, 'BOTTOMRIGHT', Scale(PANEL.gap), 0)
		else
			local edge = panel.side == 'flushRight' and 'RIGHT' or 'LEFT'
			panel:SetPoint('TOP' .. edge, anchor, 'BOTTOM' .. edge, 0, -Scale(PANEL.gap))
		end
		panel:Refresh()
		panel:Show()
		openPanel = panel
		BUI.Events:Register('GLOBAL_MOUSE_DOWN', KEY, PressOutside)
	end
end

function Panel.Open(anchor)
	Panel.Show(anchor.kind, anchor)
end

function Panel.Create(kind, width, parent)
	parent = parent or finder
	local panel = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	panel:SetWidth(Scale(width))
	panel:SetFrameLevel(parent:GetFrameLevel() + 40)
	Skin.PaintBackdrop(panel, PALETTE.panel)
	panel:EnableMouse(true)
	panel:Hide()
	Panel.panels[kind] = panel
	return panel
end

function Panel.Header(parent, text, x, y)
	local label = Text(parent, 10, 'skinLabel')
	label:SetPoint('LEFT', parent, 'TOPLEFT', Scale(x), Scale(-(y + PANEL.headerMiddle)))
	label:SetText(text:upper())
	return label
end

function Panel.LinkButton(parent, label, onClick)
	local link = CreateFrame('Button', nil, parent)
	local text = Text(link, 10, 'skinLabel', 'RIGHT')
	text:SetPoint('RIGHT')
	text:SetText(label)
	link:SetSize(text:GetUnboundedStringWidth(), Scale(PANEL.header))
	link:SetScript('OnClick', onClick)
	link:SetScript('OnEnter', function() text:SetTextColor(unpack(Skin.HoverColor())) end)
	link:SetScript('OnLeave', function() Painter.Text(text, 'skinLabel') end)
	return link
end

do
	local function EnterCheck(check)
		check.lit:Show()
		Painter.Text(check.text, 'skinTitle')
	end

	local function LeaveCheck(check)
		check.lit:Hide()
		Painter.Text(check.text, check.tick:IsShown() and 'skinTitle' or 'skinLabel')
	end

	function Panel.CheckRow(parent, width, onClick, icon)
		local check = CreateFrame('Button', nil, parent)
		check:SetSize(Scale(width), Scale(PANEL.checkRow))
		check.lit = Light(check, ALPHA.lit)
		check.tick = check:CreateTexture(nil, 'OVERLAY')
		Widget.SetGlyph(check.tick, BUILib.GetLibMedia('check'))
		check.tick:SetSize(Scale(12), Scale(12))
		check.tick:SetPoint('RIGHT', Scale(-PANEL.inset), 0)
		check.tick:SetVertexColor(Look.Lifted())

		check.text = Text(check, 11, 'skinText')
		if icon then
			check.icon = Icon(check, 18)
			check.icon:SetPoint('LEFT', Scale(PANEL.inset), 0)
			check.icon:SetTexture(icon)
			Skin.SquareIcon(check, check.icon, 1)
			check.text:SetPoint('LEFT', check.icon, 'RIGHT', Scale(PANEL.textGap), 0)
		else
			check.text:SetPoint('LEFT', Scale(PANEL.inset), 0)
		end
		check.text:SetPoint('RIGHT', check.tick, 'LEFT', -Scale(PANEL.textGap), 0)
		check:SetScript('OnClick', onClick)
		check:SetScript('OnEnter', EnterCheck)
		check:SetScript('OnLeave', LeaveCheck)
		return check
	end
end

function Panel.SetChecked(check, checked)
	check.tick:SetShown(checked)
	check.tick:SetVertexColor(Look.Lifted())
	Painter.Text(check.text, checked and 'skinTitle' or 'skinLabel')
end

local function ChecksFor(parent, items, width, x, y, onClick)
	local checks = {}
	for index, item in ipairs(items) do
		local check = Panel.CheckRow(parent, width, onClick)
		check.item, check.items = item, items
		check.text:SetText(item.label)
		check:SetPoint('TOPLEFT', Scale(x), Scale(-(y + (index - 1) * PANEL.checkRow)))
		checks[index] = check
	end
	return checks
end

function Panel.IsRegionShown(button) return not Realms().hiddenRegions[button.item.key] end

function Panel.ToggleRegion(button)
	local hidden, key = Realms().hiddenRegions, button.item.key
	-- the last one stays on
	if not hidden[key] and CountTable(hidden) == #REGIONS - 1 then return end
	ToggleInSet(hidden, key)
	RealmsChanged(true)
end

do
	local servers
	local tabs = {}
	local INNER_WIDTH = PANEL.serversWidth - PANEL.pad * 2

	local function PickTab(picked)
		servers.tab = picked
		for _, tab in ipairs(tabs) do
			local isOn = tab == picked
			tab.page:SetShown(isOn)
			tab.line:SetShown(isOn)
			tab.line:SetColorTexture(BUILib.Theme.GetAccent())
			Painter.Text(tab.text, isOn and 'skinTitle' or 'skinLabel')
		end
	end

	local function AddTab(label, page)
		local tab = CreateFrame('Button', nil, servers)
		tab.page = page
		tab.text = Text(tab, 11, 'skinLabel')
		tab.text:SetPoint('CENTER')
		tab.text:SetText(label)
		tab:SetSize(tab.text:GetUnboundedStringWidth() + Scale(16), Scale(TABS.height))
		tab.line = tab:CreateTexture(nil, 'ARTWORK')
		tab.line:SetPoint('BOTTOMLEFT')
		tab.line:SetPoint('BOTTOMRIGHT')
		tab.line:SetHeight(Pixel.PixelSize(2))
		tab:SetScript('OnClick', PickTab)

		local pad = Scale(PANEL.pad)
		if #tabs > 0 then
			tab:SetPoint('LEFT', tabs[#tabs], 'RIGHT', Scale(TABS.gap), 0)
		else
			tab:SetPoint('TOPLEFT', pad, -pad)
		end
		page:SetPoint('TOPLEFT', pad, Scale(-(PANEL.pad + TABS.height + PANEL.section)))
		page:SetPoint('BOTTOMRIGHT', -pad, pad)
		tabs[#tabs + 1] = tab
		servers.tab = tab
	end

	local function ToggleLanguage(check)
		local enabled = C_LFGList.GetLanguageSearchFilter()
		enabled[check.language] = not enabled[check.language]
		C_LFGList.SaveLanguageSearchFilter(enabled)
		Search()
	end

	local function PaintLanguages()
		local enabled = C_LFGList.GetLanguageSearchFilter()
		for _, check in ipairs(servers.languages) do
			Panel.SetChecked(check, check.isLocked or enabled[check.language] == true)
			check:SetAlpha(check.isLocked and ALPHA.dimmed or 1)
		end
	end

	-- some regions only have the one language you can't turn off
	local function CanPickLanguage(available, defaults)
		for _, language in ipairs(available) do
			if not defaults[language] then return true end
		end
		return false
	end

	local function AddLanguages()
		local defaults, available = C_LFGList.GetDefaultLanguageSearchFilter(), C_LFGList.GetAvailableLanguageSearchFilter()
		servers.languages = {}
		if not CanPickLanguage(available, defaults) then return end

		local page, gap = CreateFrame('Frame', nil, servers), 12
		local width = (INNER_WIDTH - gap) / 2
		for index, language in ipairs(available) do
			local check = Panel.CheckRow(page, width, ToggleLanguage)
			local column, line = (index - 1) % 2, math.floor((index - 1) / 2)
			check:SetPoint('TOPLEFT', Scale(column * (width + gap)), Scale(-line * PANEL.checkRow))
			check.text:SetText(_G['LFG_LIST_LANGUAGE_' .. language:upper()])
			check.language, check.isLocked = language, defaults[language] == true
			check:SetEnabled(not check.isLocked)
			servers.languages[index] = check
		end
		AddTab(LANGUAGES_LABEL, page)
	end

	local function AddRegions()
		servers.regions = {}
		if not HAS_REGIONS then return end
		local page = CreateFrame('Frame', nil, servers)
		servers.regions = ChecksFor(page, REGIONS, INNER_WIDTH, 0, 0, Panel.ToggleRegion)
		AddTab('Regions', page)
	end

	local hiddenPage

	-- a server we've already seen, spelled the way the game does
	local function KnownServer(wanted)
		local realms = Realms()
		for _, known in ipairs({ searchRealms, realms.hidden, realms.flagged }) do
			for realm in pairs(known) do
				if realm:lower() == wanted then return realm end
			end
		end
		for _, realm in ipairs(regionRealms) do
			if realm:lower() == wanted then return realm end
		end
	end

	local function ServerName(typed)
		local known = KnownServer(typed:gsub('%s', ''):lower())
		if known then return known end
		return (typed:gsub("(%a)([%w']*)", function(first, rest) return first:upper() .. rest end):gsub('%s', ''))
	end

	local function Suggestions(query)
		local realms, names, seen = Realms(), {}, {}
		local function Consider(realm)
			if seen[realm] or realms.hidden[realm] or realms.flagged[realm] or not realm:lower():find(query, 1, true) then return end
			seen[realm] = true
			names[#names + 1] = realm
		end
		for realm in pairs(searchRealms) do Consider(realm) end
		for _, realm in ipairs(regionRealms) do Consider(realm) end
		table.sort(names)
		for index = #names, 6, -1 do names[index] = nil end
		return names
	end

	local function IsListed(names, query, exact)
		if Realms().hidden[exact] or Realms().flagged[exact] then return true end
		for _, realm in ipairs(names) do
			if realm:lower() == query then return true end
		end
		return false
	end

	-- what you typed goes last, even when nobody's heard of it
	local function TypedServers(typed, query)
		local names, exact = Suggestions(query), ServerName(typed)
		if not IsListed(names, query, exact) then names[math.min(#names + 1, 5)] = exact end
		return names
	end

	local function SavedServers()
		local realms = Realms()
		local names = GetKeysArray(realms.hidden)
		for realm in pairs(realms.flagged) do
			if not realms.hidden[realm] then names[#names + 1] = realm end
		end
		table.sort(names)
		return names
	end

	local function HideTyped(row)
		if not row.isSuggestion then return end
		local realms = Realms()
		realms.hidden[row.realm], realms.flagged[row.realm] = true, nil
		hiddenPage.box.editBox:SetText('')
		hiddenPage.box.hint:Show()
		RealmsChanged(true)
	end

	local function HideFirst()
		local row = hiddenPage.rows[1]
		if row and row:IsShown() then HideTyped(row) end
	end

	local function SwitchServer(button)
		local realms, realm = Realms(), button:GetParent().realm
		local wasFlagged = realms.flagged[realm]
		realms.flagged[realm] = not wasFlagged or nil
		realms.hidden[realm] = wasFlagged
		RealmsChanged(true)
	end

	local function DropServer(button)
		local realms, realm = Realms(), button:GetParent().realm
		realms.hidden[realm], realms.flagged[realm] = nil, nil
		RealmsChanged(true)
	end

	local function ServerRow()
		local row = CreateFrame('Button', nil, hiddenPage.list)
		row:SetHeight(Scale(PANEL.serverRow))
		row.drop = GlyphOnly(row, PANEL.eye, 'x', DropServer)
		row.drop:SetPoint('RIGHT', Scale(-2), 0)
		row.state = Skin.SmallButton(row, 64, PANEL.flagHeight, '')
		row.state:SetPoint('RIGHT', row.drop, 'LEFT', Scale(-PANEL.textGap), 0)
		row.state:SetScript('OnClick', SwitchServer)
		row.name = Text(row, 11, 'skinText')
		row.name:SetPoint('LEFT', Scale(4), 0)
		row.name:SetPoint('RIGHT', row.state, 'LEFT', Scale(-PANEL.textGap), 0)
		row:SetScript('OnClick', HideTyped)
		return row
	end

	local function FillServer(index, realm, isSuggestion)
		local row = hiddenPage.rows[index] or ServerRow()
		hiddenPage.rows[index] = row
		row:SetPoint('TOPLEFT', 0, -Scale((index - 1) * PANEL.serverRow))
		row:SetPoint('RIGHT')
		row.realm, row.isSuggestion = realm, isSuggestion
		row.name:SetText(isSuggestion and '+  ' .. realm or RealmText(realm))
		Painter.Text(row.name, isSuggestion and 'skinLabel' or 'skinText')
		row.state.label:SetText(Realms().flagged[realm] and 'Flagged' or 'Hidden')
		row.state:SetShown(not isSuggestion)
		row.drop:SetShown(not isSuggestion)
		row:Show()
	end

	local function RefreshHidden()
		local typed = hiddenPage.box.editBox:GetText()
		local query = typed:gsub('%s', ''):lower()
		local isTyping = query ~= ''
		local names = isTyping and TypedServers(typed, query) or SavedServers()
		for index, realm in ipairs(names) do FillServer(index, realm, isTyping) end
		for index = #names + 1, #hiddenPage.rows do hiddenPage.rows[index]:Hide() end
		hiddenPage.list:SetHeight(math.max(1, Scale(#names * PANEL.serverRow)))
	end

	local function AddHiddenServers()
		hiddenPage = CreateFrame('Frame', nil, servers)
		hiddenPage.rows = {}
		local box = Skin.CreateSearchBox(hiddenPage, INNER_WIDTH, RefreshHidden)
		box:SetPoint('TOPLEFT')
		box.hint:SetText('Add a server to hide')
		box.editBox:SetScript('OnEnterPressed', HideFirst)
		hiddenPage.box = box

		local area = CreateFrame('Frame', nil, hiddenPage)
		area:SetPoint('TOPLEFT', 0, -Scale(BUTTON_HEIGHT + PANEL.section))
		area:SetPoint('BOTTOMRIGHT')
		local _
		_, hiddenPage.list = Skin.CreateScrollArea(area, PANEL.serverRow, 0)
		AddTab('Hidden servers', hiddenPage)
	end

	local function RefreshServers()
		PickTab(servers.tab)
		PaintLanguages()
		for _, check in ipairs(servers.regions) do Panel.SetChecked(check, Panel.IsRegionShown(check)) end
		RefreshHidden()
	end

	function Panel.BUILDERS.servers()
		servers = Panel.Create('servers', PANEL.serversWidth)
		AddLanguages()
		AddRegions()
		AddHiddenServers()

		local rule, y = Rule(servers), Scale(-(PANEL.pad + TABS.height))
		rule:SetHeight(Pixel.PixelSize(1))
		rule:SetPoint('TOPLEFT', Scale(PANEL.pad), y)
		rule:SetPoint('TOPRIGHT', Scale(-PANEL.pad), y)
		servers:SetHeight(Scale(PANEL.pad * 2 + TABS.height + PANEL.section + 152))
		servers.Refresh = RefreshServers
		return servers
	end
end

local function OnColumnsMoved()
	for _, row in ipairs(rows) do PlaceColumns(row, row:IsShown() and 0.16 or 0) end
end

function Panel.BUILDERS.columns(kind)
	local width, top = 240, PANEL.pad + PANEL.header * 2
	local panel = Panel.Create(kind, width)
	local pad = Scale(PANEL.pad)
	Panel.Header(panel, 'Row layout', PANEL.pad, PANEL.pad)
	local hint = Text(panel, 10, 'skinLabel')
	hint:SetPoint('TOPLEFT', pad, Scale(-(PANEL.pad + PANEL.header)))
	hint:SetText('Drag to change the order across each row')

	local list = Skin.CreateOrderList(panel, {
		items = COLUMNS, order = Settings().columns, width = width - PANEL.pad * 2,
		rowHeight = 28, gap = PANEL.gap, onChange = OnColumnsMoved,
	})
	list:SetPoint('TOPLEFT', pad, Scale(-top))
	panel:SetHeight(Scale(top + PANEL.pad) + list:GetHeight())
	function panel:Refresh() list:SetOrder(Settings().columns) end

	local reset = Panel.LinkButton(panel, RESET, function()
		for index, column in ipairs(COLUMNS) do Settings().columns[index] = column.key end
		panel:Refresh()
		OnColumnsMoved()
	end)
	reset:SetPoint('RIGHT', panel, 'TOPRIGHT', -pad, Scale(-(PANEL.pad + PANEL.headerMiddle)))
	return panel
end

local function IsFilterOn(item) return advanced[item.key] == true end

local function IsRequired(item)
	if item.own then return Settings()[item.key] end
	return advanced[item.key] == true
end

local function ToggleRequired(item)
	local saved = item.own and Settings() or advanced
	saved[item.key] = not saved[item.key]
	if item.own then ApplyFilters() else FilterChanged() end
end

do
	local function ToggleRequirement(check) ToggleRequired(check.item) end

	local function ToggleChoice(check)
		local ticked = 0
		for _, item in ipairs(check.items) do
			if advanced[item.key] then ticked = ticked + 1 end
		end
		local key = check.item.key
		if advanced[key] and ticked == 1 then return end
		advanced[key] = not advanced[key]
		FilterChanged()
	end

	local function IsKindPicked(check) return Settings()[check.item.field] == check.item.key end

	local function PickKind(check)
		Settings()[check.item.field] = check.item.key
		ApplyFilters()
	end

	local function OpenServers() Panel.Show('servers', finder.filters) end

	local function IsChoiceOn(check) return IsFilterOn(check.item) end

	local function IsRequirementOn(check) return IsRequired(check.item) end

	local SERVERS_LINK = { label = 'Servers, regions and languages', onClick = OpenServers }
	Panel.SECTIONS = {
		filters = {
			link = SERVERS_LINK,
			{ title = LFG_LIST_DIFFICULTY, items = DIFFICULTIES, onClick = ToggleChoice, isOn = IsChoiceOn, column = 1 },
			{ title = GROUP_FINDER_FILTER_PLAYSTYLE, items = PLAYSTYLES, onClick = ToggleChoice, isOn = IsChoiceOn, column = 2 },
			{
				title = 'Damage type', column = 3, onClick = PickKind, isOn = IsKindPicked,
				items = {
					{ key = 'any', label = ANY, field = 'comp' }, { key = 'physical', label = 'Physical', field = 'comp' },
					{ key = 'magic', label = 'Caster', field = 'comp' }, { key = 'mixed', label = 'Mixed', field = 'comp' },
				},
			},
			{
				title = 'Damage dealers', column = 1, onClick = PickKind, isOn = IsKindPicked,
				items = {
					{ key = 'any', label = ANY, field = 'range' }, { key = 'melee', label = 'Melee', field = 'range' },
					{ key = 'ranged', label = 'Ranged', field = 'range' }, { key = 'mixed', label = 'Mixed', field = 'range' },
				},
			},
			{
				title = 'Leader score', column = 2,
				onClick = function(check) SetRating(check.item.key) end,
				isOn = function(check) return advanced.minimumRating == check.item.key end,
				items = {
					{ key = 0, label = 'Any score' }, { key = 2500, label = '2500 or more' }, { key = 3000, label = '3000 or more' },
					{ key = 3500, label = '3500 or more' }, { key = 4000, label = '4000 or more' },
				},
			},
			{ title = LFG_LIST_REQUIRE, items = REQUIREMENTS, onClick = ToggleRequirement, isOn = IsRequirementOn, column = 3 },
		},
		raidFilters = {
			link = SERVERS_LINK,
			{ title = LFG_LIST_DIFFICULTY, items = RAID_DIFFICULTIES, onClick = ToggleChoice, isOn = IsChoiceOn, column = 1 },
			{ title = GROUP_FINDER_FILTER_PLAYSTYLE, items = PLAYSTYLES, onClick = ToggleChoice, isOn = IsChoiceOn, column = 2 },
			{ title = LFG_LIST_REQUIRE, items = RAID_REQUIREMENTS, onClick = ToggleRequirement, isOn = IsRequirementOn, column = 3 },
		},
	}
end

do
	local function RefreshFilters(panel)
		local available = AvailableRoles()
		for _, check in ipairs(panel.checks) do
			local role = check.item.role
			if role then
				check:SetEnabled(available[role] == true)
				check:SetAlpha(available[role] and 1 or ALPHA.dimmed)
			end
			Panel.SetChecked(check, check.isOn(check))
		end
	end

	local function AddSection(panel, section, y)
		local x = PANEL.pad + (section.column - 1) * (SHEET.column + SHEET.gap)
		Panel.Header(panel, section.title, x + PANEL.inset, y)
		local rule = Rule(panel)
		rule:SetSize(Scale(SHEET.column - PANEL.inset * 2), Pixel.PixelSize(1))
		rule:SetPoint('TOPLEFT', Scale(x + PANEL.inset), Scale(-(y + 16)))

		y = y + 24
		for _, check in ipairs(ChecksFor(panel, section.items, SHEET.column, x, y, section.onClick)) do
			check.isOn = section.isOn
			panel.checks[#panel.checks + 1] = check
		end
		return y + #section.items * PANEL.checkRow
	end

	function Panel.BuildFilters(kind, parent)
		local sections = Panel.SECTIONS[kind]
		local columns, bottoms = 0, {}
		for _, section in ipairs(sections) do columns = math.max(columns, section.column) end
		local panel = Panel.Create(kind, PANEL.pad * 2 + SHEET.column * columns + SHEET.gap * (columns - 1), parent)
		panel.checks = {}
		panel.side = sections.side

		for _, section in ipairs(sections) do
			local above = bottoms[section.column]
			bottoms[section.column] = AddSection(panel, section, above and above + SHEET.gap or PANEL.pad)
		end

		local bottom = math.max(unpack(bottoms))
		local link = sections.link
		if link then
			bottom = bottom + PANEL.section
			Panel.LinkButton(panel, link.label, link.onClick):SetPoint('TOPLEFT', Scale(PANEL.pad + PANEL.inset), Scale(-bottom))
			bottom = bottom + PANEL.header
		end
		panel:SetHeight(Scale(bottom + PANEL.pad))
		panel.Refresh = RefreshFilters
		return panel
	end
end

function Strip.GlyphButton(parent, glyph, tip, onClick)
	local button = Skin.SmallButton(parent, BUTTON_HEIGHT, BUTTON_HEIGHT, '')
	button.glyph = Glyph(button, 14, glyph, 'skinTitle')
	button.glyph:SetPoint('CENTER')
	button:SetScript('OnClick', onClick)
	button:HookScript('OnEnter', function()
		button.glyph:SetVertexColor(unpack(Skin.HoverColor()))
		ShowTip(button, 'ANCHOR_TOP', tip)
	end)
	button:HookScript('OnLeave', function()
		Painter.Tint(button.glyph, 'skinTitle')
		GameTooltip:Hide()
	end)
	return button
end

function Strip.Caret(parent, text, size)
	local caret = Painter.Fill(parent:CreateTexture(nil, 'OVERLAY'), 'skinTitle')
	caret:SetSize(Scale(1), Scale(14))
	caret.text = text
	caret.measure = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(caret.measure, size, BodyFont(), '')
	caret.measure:Hide()

	caret.blink = caret:CreateAnimationGroup()
	caret.blink:SetLooping('REPEAT')
	for order, alpha in ipairs({ 0, 1 }) do
		local step = caret.blink:CreateAnimation('Alpha')
		step:SetFromAlpha(1 - alpha)
		step:SetToAlpha(alpha)
		step:SetDuration(0.01)
		step:SetStartDelay(0.5)
		step:SetOrder(order)
	end
	caret:Hide()
	return caret
end

function Strip.PlaceCaret(caret, box, focused)
	local text = box:GetText()
	local isPlaced = focused and not IsSecret(text)
	caret.blink:Stop()
	caret:SetShown(isPlaced)
	if not isPlaced then return end

	caret.measure:SetText(text:sub(1, box:GetCursorPosition()))
	caret:ClearAllPoints()
	caret:SetPoint('LEFT', caret.text, 'LEFT', math.min(caret.measure:GetUnboundedStringWidth(), caret.text:GetWidth()), 0)
	caret.blink:Play()
end

-- you type in Blizzard's own search box, ours only shows what's in it
local AddSearchField, BorrowSearchBox, ReturnSearchBox, HookSearchBox
do
	local field, borrowed

	local function SearchBox() return LFGListFrame.SearchPanel.SearchBox end

	local function MirrorText()
		if not borrowed then return end
		local box = SearchBox()
		local text, isFocused = box:GetText(), box:HasFocus()
		local isEmpty = not IsSecret(text) and text == ''
		field.text:SetText(text)
		field.hint:SetShown(isEmpty and not isFocused)
		field.clear:SetShown(not isEmpty)
		Pixel.SetBorderColor(field, unpack(isFocused and Skin.SELECTED_COLOR or Look.faint))
		Strip.PlaceCaret(field.caret, box, isFocused)
	end

	local function FieldText(size, role, glyph)
		local text = Text(field, size, role, nil, BodyFont())
		text:SetPoint('LEFT', glyph, 'RIGHT', Scale(FIELD.inset), 0)
		text:SetPoint('RIGHT', field.clear, 'LEFT', Scale(-FIELD.inset), 0)
		return text
	end

	function AddSearchField(parent, right)
		field = CreateFrame('Button', nil, parent, 'BackdropTemplate')
		field:SetSize(Scale(290), Scale(BUTTON_HEIGHT))
		field:SetPoint('RIGHT', right, 'LEFT', Scale(-BAR.gap), 0)
		Skin.PaintBackdrop(field, PALETTE.card)
		field:SetScript('OnClick', function() SearchBox():SetFocus() end)
		field:SetScript('OnEnter', function() Pixel.SetBorderColor(field, unpack(Skin.HoverColor())) end)
		field:SetScript('OnLeave', MirrorText)

		local glyph = Painter.Tint(Icon(field, 13), 'skinLabel')
		glyph:SetAtlas('common-search-magnifyingglass')
		glyph:SetPoint('LEFT', Scale(FIELD.inset), 0)
		field.clear = GlyphOnly(field, 10, 'x', function() SearchBox().clearButton:Click() end)
		field.clear:SetPoint('RIGHT', Scale(-FIELD.inset), 0)
		field.clear:Hide()
		field.text = FieldText(12, 'skinTitle', glyph)
		field.hint = FieldText(11, 'skinLabel', glyph)
		field.caret = Strip.Caret(field, field.text, 12)
		return field
	end

	function BorrowSearchBox()
		local suggestions = LFGListFrame.SearchPanel.AutoCompleteFrame
		borrowed = { strata = suggestions:GetFrameStrata() }
		for index = 1, suggestions:GetNumPoints() do borrowed[index] = { suggestions:GetPoint(index) } end
		suggestions:ClearAllPoints()
		suggestions:SetPoint('TOPLEFT', field, 'BOTTOMLEFT', 0, -Scale(FIELD.completeGap))
		suggestions:SetPoint('TOPRIGHT', field, 'BOTTOMRIGHT', 0, -Scale(FIELD.completeGap))
		suggestions:SetIgnoreParentAlpha(true)
		suggestions:SetFrameStrata('DIALOG')
		MirrorText()
	end

	function ReturnSearchBox()
		if not borrowed then return end
		local suggestions, saved = LFGListFrame.SearchPanel.AutoCompleteFrame, borrowed
		borrowed = nil
		if SearchBox():HasFocus() then SearchBox():ClearFocus() end
		suggestions:ClearAllPoints()
		for _, point in ipairs(saved) do suggestions:SetPoint(unpack(point)) end
		suggestions:SetIgnoreParentAlpha(false)
		suggestions:SetFrameStrata(saved.strata)
	end

	function HookSearchBox()
		LFGListFrame.SearchPanel.AutoCompleteFrame.__buiKeepMouse = true
		for _, script in ipairs({ 'OnTextChanged', 'OnEditFocusGained', 'OnEditFocusLost', 'OnCursorChanged' }) do
			SearchBox():HookScript(script, MirrorText)
		end
	end
end

do
	local ICON_CROP = { left = 0.08, right = 0.92, top = 0.08, bottom = 0.92, shape = 1 }
	-- lore pictures only fill 0.76 by 0.66 of their file, this takes the middle of that
	local LORE_CROP = { left = 0.7617187 * 0.12, right = 0.7617187 * 0.88, top = 0.65625 * 0.12, bottom = 0.65625 * 0.88, shape = 390 / 336 }

	local function FitArt(tile, width, height)
		local art = Settings().squareAlign == 'wide' and tile.wideArt
		local crop = art and LORE_CROP or ICON_CROP
		local across, down = crop.right - crop.left, crop.bottom - crop.top
		local shape = width / height / crop.shape
		if shape > 1 then down = down / shape else across = across * shape end

		local x, y = (crop.left + crop.right) / 2, (crop.top + crop.bottom) / 2
		tile.icon:SetTexture(art or tile.art)
		tile.icon:SetTexCoord(x - across / 2, x + across / 2, y - down / 2, y + down / 2)
	end

	local function TileName(tile, width)
		if tile.short then return tile.short end
		return tile.isFull and width >= 90 and tile.label or BUI.PortalManager.ShortName(tile.label)
	end

	function Bar.Tile(parent, group, onClick)
		local tile = CreateFrame('Button', nil, parent)
		local edge = Pixel.PixelSize(1)
		tile:SetSize(Scale(TILE.size), Scale(TILE.size))
		tile.groupID, tile.label = group.groupID, group.label
		tile.art, tile.wideArt, tile.gap = group.texture, group.wide, TILE.gap

		tile.icon = tile:CreateTexture(nil, 'ARTWORK')
		tile.icon:SetPoint('TOPLEFT', edge, -edge)
		tile.icon:SetPoint('BOTTOMRIGHT', -edge, edge)
		tile.icon:SetTexture(group.texture)
		Skin.SquareIcon(tile, tile.icon, 1)
		tile.name = tile:CreateFontString(nil, 'OVERLAY')
		Pixel.ApplyFont(tile.name, 12, BUILib.Font, 'OUTLINE')
		tile.name:SetPoint('CENTER')
		tile.name:SetWordWrap(false)
		Painter.Text(tile.name, 'skinTitle')

		tile:SetScript('OnClick', onClick)
		tile:SetScript('OnEnter', function() ShowTip(tile, 'ANCHOR_BOTTOM', tile.label) end)
		tile:SetScript('OnLeave', GameTooltip_Hide)
		return tile
	end

	function Bar.PaintTile(tile, isOn)
		local alpha = isOn and 1 or ALPHA.tileOff
		tile.icon:SetDesaturated(not isOn)
		tile.icon:SetAlpha(alpha)
		tile.name:SetAlpha(alpha)
	end

	function Bar.Lay(parent, tiles)
		local align = Settings().squareAlign
		local gaps = 0
		for index = 2, #tiles do gaps = gaps + tiles[index].gap end
		local width = TILE.size
		if align == 'wide' and #tiles > 0 then width = (WINDOW.width - WINDOW.edge * 2 - gaps) / #tiles end
		local x = align == 'center' and (WINDOW.width - #tiles * width - gaps) / 2 or WINDOW.edge

		for index, tile in ipairs(tiles) do
			if index > 1 then x = x + tile.gap end
			local left, name = Scale(x), TileName(tile, width)
			tile:ClearAllPoints()
			tile:SetPoint('TOPLEFT', parent, 'TOPLEFT', left, -Scale(TILE.top))
			tile:SetSize(Scale(x + width) - left, Scale(TILE.size))
			FitArt(tile, width, TILE.size)
			tile.name:SetWidth(tile.isFull and width >= 90 and Scale(width - 12) or 0)
			tile.name:SetText(name)
			x = x + width
		end
	end
end

local LayTiles, PaintTiles, ShowTiles
do
	local sets = {}
	local tiles = {}

	local function IsPicked(groupID)
		return pickedDungeons[groupID] or not dungeonsCleared and not next(pickedDungeons)
	end

	local function ToggleDungeon(tile)
		if not next(pickedDungeons) and not dungeonsCleared then
			for _, group in ipairs(DungeonGroups()) do pickedDungeons[group.groupID] = true end
		end
		ToggleInSet(pickedDungeons, tile.groupID)
		dungeonsCleared = not next(pickedDungeons)
		FilterChanged()
	end

	local function CreateSet()
		local set = {}
		for index, group in ipairs(DungeonGroups()) do
			set[index] = Bar.Tile(finder.bar, group, ToggleDungeon)
			set[index].isFull = isRaid
		end
		return set
	end

	function LayTiles() Bar.Lay(finder.bar, tiles) end

	function PaintTiles()
		for _, tile in ipairs(tiles) do Bar.PaintTile(tile, IsPicked(tile.groupID)) end
	end

	-- dungeons and raids each keep their own row of tiles
	function ShowTiles()
		sets[category] = sets[category] or CreateSet()
		tiles = sets[category]
		for _, set in pairs(sets) do
			for _, tile in ipairs(set) do tile:SetShown(set == tiles) end
		end
		LayTiles()
	end
end

local PaintTags
do
	local tags = {}

	local function Summary(items, plural)
		local names = {}
		for _, item in ipairs(items) do
			if IsFilterOn(item) then names[#names + 1] = item.label end
		end
		if #names == 0 then return 'No ' .. plural end
		if #names == #items then return 'All ' .. plural end
		if #names <= 2 then return table.concat(names, ', ') end
		return #names .. ' ' .. plural
	end

	local function IsAllOn(items)
		for _, item in ipairs(items) do
			if not IsFilterOn(item) then return false end
		end
		return true
	end

	-- dungeons start on Mythic+ alone, raids on everything
	local function IsUsualDifficulty(item) return isRaid or item.key == 'difficultyMythicPlus' end

	local function HasUsualDifficulties()
		for _, item in ipairs(Difficulties()) do
			if IsFilterOn(item) ~= IsUsualDifficulty(item) then return false end
		end
		return true
	end

	local function ClearDifficulty()
		for _, item in ipairs(Difficulties()) do advanced[item.key] = IsUsualDifficulty(item) end
		FilterChanged()
	end

	local function ClearPlaystyle()
		for _, item in ipairs(PLAYSTYLES) do advanced[item.key] = true end
		FilterChanged()
	end

	local function ClearKind(field)
		return function()
			Settings()[field] = 'any'
			ApplyFilters()
		end
	end
	local ClearComp, ClearRange = ClearKind('comp'), ClearKind('range')

	local function TagList()
		local settings, list = Settings(), {}
		local function Add(text, Clear) list[#list + 1] = { text = text, Clear = Clear } end

		if not HasUsualDifficulties() then Add(Summary(Difficulties(), 'difficulties'), ClearDifficulty) end
		if not IsAllOn(PLAYSTYLES) then Add(Summary(PLAYSTYLES, 'playstyles'), ClearPlaystyle) end
		if not isRaid then
			if settings.comp ~= 'any' then Add(Comp.labels[settings.comp], ClearComp) end
			if settings.range ~= 'any' then Add(REACH_LABELS[settings.range], ClearRange) end
			if advanced.minimumRating > 0 then Add(('Score %d+'):format(advanced.minimumRating), function() SetRating(0) end) end
		end
		for _, item in ipairs(isRaid and RAID_REQUIREMENTS or REQUIREMENTS) do
			if IsRequired(item) then Add(item.label, function() ToggleRequired(item) end) end
		end
		return list
	end

	local function PaintTag(tag)
		local red, green, blue = BUILib.Theme.GetAccent()
		Pixel.SetBorderColor(tag, red, green, blue, 0.55)
		tag.text:SetTextColor(Look.Lifted())
		Painter.Tint(tag.cross, 'skinLabel')
	end

	local function CreateTag()
		local tag = CreateFrame('Button', nil, finder.bar, 'BackdropTemplate')
		tag:SetHeight(Scale(BUTTON_HEIGHT))
		Skin.PaintBackdrop(tag, PALETTE.panel)
		tag.text = Text(tag, 11, 'skinTitle')
		tag.text:SetPoint('LEFT', Scale(TAG.pad), 0)
		tag.cross = Glyph(tag, TAG.cross, 'x', 'skinLabel')
		tag.cross:SetPoint('RIGHT', Scale(-TAG.pad), 0)
		tag:SetScript('OnClick', function()
			GameTooltip:Hide()
			tag.Clear()
		end)
		tag:SetScript('OnEnter', function()
			Painter.Tint(tag.cross, 'skinTitle')
			ShowTip(tag, 'ANCHOR_BOTTOM', 'Clear this filter')
		end)
		tag:SetScript('OnLeave', function()
			PaintTag(tag)
			GameTooltip:Hide()
		end)
		return tag
	end

	function PaintTags()
		local list = TagList()
		local gap, used, previous = Scale(TAG.gap), 0, finder.sortDropdown
		for index, info in ipairs(list) do
			local tag = tags[index] or CreateTag()
			tags[index] = tag
			tag.Clear = info.Clear
			tag.text:SetText(info.text)
			local width = tag.text:GetUnboundedStringWidth() + Scale(TAG.pad * 3 + TAG.cross)
			tag:SetWidth(width)
			tag:ClearAllPoints()
			tag:SetPoint('LEFT', previous, 'RIGHT', gap, 0)
			PaintTag(tag)

			-- they'd run under the search box otherwise
			used = used + width + gap
			tag:SetShown(used <= Scale(210))
			previous = tag
		end
		for index = #list + 1, #tags do tags[index]:Hide() end
	end
end

function Bar.Paint()
	if not finder.bar:IsShown() then return end
	PaintTiles()
	PaintTags()
end

Look.faint, Look.window, Look.stripe = { 0, 0, 0, 0 }, {}, {}
local windowEdge, background = {}, {}

function Look.Shade(target, factor)
	local red, green, blue, alpha = unpack(PALETTE.panel)
	target[1], target[2], target[3], target[4] = red * factor, green * factor, blue * factor, alpha
	return target
end

function Look.DefaultBackground()
	return unpack(Look.Shade(background, SHADE.background))
end

function Look.Rest(control)
	control:SetBackdropBorderColor(unpack(Look.faint))
end

local function PaintLook()
	local red, green, blue, alpha = unpack(PALETTE.edge)
	local faint = Look.faint
	faint[1], faint[2], faint[3], faint[4] = red, green, blue, alpha * 0.5
	Look.Shade(Look.stripe, SHADE.stripe)
	finder:SetBackdropColor(unpack(Look.Shade(Look.window, SHADE.window)))
	finder:SetBackdropBorderColor(unpack(Look.Shade(windowEdge, SHADE.edge)))
	for _, control in ipairs(finder.controls) do Look.Rest(control) end
	Look.Rest(finder.searchField)
end

local function ApplyLook()
	if not finder then return end
	Pixel.SetScale(finder, Settings().scale)
	LayTiles()
	for _, page in ipairs(finder.pages) do
		if page:IsShown() and page.Relayout then page.Relayout() end
	end
	PaintLook()
	for _, row in ipairs(rows) do PlaceColumns(row, 0) end
	resortPending = true
	RefreshContent()
end

do
	local SHOWN_PORTALS = {
		icons = function() return Settings().portals end,
		levels = function() return Settings().portalLevels end,
	}

	local isReleasing = false

	function Strip.Hold()
		isReleasing = false
		finder:Show()
		Skin.SuppressBlizzardFrame(PVEFrame)
		BUI.PortalManager.ShowStrip(finder, SHOWN_PORTALS)
	end

	local function FinishRelease()
		if not isReleasing then return end
		isReleasing = false
		HidePanel()
		finder:Hide()
		BUI.PortalManager.HideStrip()
		Skin.RestoreBlizzardFrame(PVEFrame)
	end

	local QueueRelease = BUI.Dispatcher.New(FinishRelease)

	-- going from one page to the next hides the old one first, so give the new one a frame to show up
	function Strip.Release(now)
		isReleasing = true
		if now then FinishRelease() else QueueRelease() end
	end
end

function Strip.ShowSearch(shown)
	for _, page in ipairs(finder.pages) do page:Hide() end
	finder.searchShown = shown
	finder.bar:SetShown(shown)
	finder.main:SetShown(shown)
end

function Strip.PlaceLootLink()
	if not finder then return end
	local shown = BUI.GetDB().mythicLoot.premadeLink ~= false
	finder.lootLink:SetShown(shown)
	finder.homeIcon:ClearAllPoints()
	if shown then
		finder.homeIcon:SetPoint('RIGHT', finder.lootLink, 'LEFT', Scale(-9), 0)
	else
		finder.homeIcon:SetPoint('RIGHT', finder.cogIcon, 'LEFT', Scale(-6), 0)
	end
end

local BuildWindow
do
	local function StartGroup(button)
		if button.blocker then return end
		if C_LFGList.HasActiveEntryInfo() then
			LFGListFrame_SetActivePanel(LFGListFrame, LFGListFrame.ApplicationViewer)
		else
			LFGListSearchPanel_CreateGroupInstead(LFGListFrame.SearchPanel)
		end
	end

	local function OpenDashboard()
		BUI.PageEngine.Show()
		BUI.PageEngine.NavigateToID('dashboard')
	end

	local function AddTitleIcons()
		local bar = finder.titleBar
		local Controls = BUILib.Controls
		local cog = Controls.Icon(bar, {
			icon = 'cog', size = 20, iconScale = 0.7, idleColor = { Painter.Color('skinLabel') },
			tooltip = 'Options', onClick = Panel.Open,
		}).frame
		cog:SetPoint('RIGHT', bar.closeBtn.frame, 'LEFT', Scale(-6), 0)
		cog.kind = 'cog'
		local loot = Controls.Icon(bar, {
			texture = BUI.C.MEDIA_PATH .. 'crown_16', size = 16, idleColor = { 1, 1, 1, 0.8 }, hoverColor = { 1, 1, 1, 1 },
			tooltip = 'Mythic+ loot', onClick = function() BUI.MythicLoot.Toggle() end,
		}).frame
		loot:SetPoint('RIGHT', cog, 'LEFT', Scale(-6), 0)
		local home = Controls.Icon(bar, {
			texture = BUI.C.ICON_PATH, size = 18, idleColor = { 1, 1, 1, 0.8 }, hoverColor = { 1, 1, 1, 1 },
			tooltip = 'BluUI dashboard', onClick = OpenDashboard,
		}).frame
		finder.lootLink, finder.homeIcon, finder.cogIcon = loot, home, cog
		Strip.PlaceLootLink()
	end

	local function AddRoles(main)
		finder.roleButtons = {}
		local previous
		for index = #ROLES, 1, -1 do
			local button = RoleButton(main, ROLES[index])
			if previous then
				button:SetPoint('RIGHT', previous, 'LEFT', Scale(-4), 0)
			else
				button:SetPoint('TOPRIGHT', Scale(-WINDOW.edge), Scale(-WINDOW.toolbar))
			end
			finder.roleButtons[index] = button
			previous = button
		end
		local label = Text(main, 11, 'skinLabel', 'RIGHT', BodyFont())
		label:SetPoint('RIGHT', previous, 'LEFT', Scale(-BAR.gap), 0)
		label:SetText('Sign up as')
		return label
	end

	local function SortDropdown(main, items, key)
		local dropdown = Skin.CreateDropdown(main, items, function(item)
			Settings()[key] = item.sort
			ApplyFilters()
		end, BAR.sortWidth)
		Pixel.ApplyFont(dropdown.label, 11, BodyFont(), '')
		for _, item in ipairs(items) do
			if item.sort == Settings()[key] then dropdown.label:SetText(item.label) end
		end
		return dropdown
	end

	local function AddToolbar(main)
		local roleLabel = AddRoles(main)
		finder.autoText = Text(main, 11, 'skinLabel', 'CENTER', BodyFont())
		finder.autoText:SetPoint('RIGHT', roleLabel, 'LEFT', Scale(-12), 0)
		finder.searchButton = Strip.GlyphButton(main, 'reload', 'Search again', Search)
		finder.searchButton:SetPoint('RIGHT', finder.autoText, 'LEFT')
		finder.searchField = AddSearchField(main, finder.searchButton)
		finder.sortDropdown = SortDropdown(main, SORTS, 'sort')
		finder.raidSort = SortDropdown(main, RAID_SORTS, 'raidSort')
		finder.raidSort:Hide()
	end

	local function AddList(main)
		local area = CreateFrame('Frame', nil, main)
		area:SetPoint('TOPLEFT', Scale(WINDOW.edge - WINDOW.scrollPad), Scale(-WINDOW.listTop))
		area:SetPoint('BOTTOMRIGHT', Scale(WINDOW.scrollPad - WINDOW.edge), Scale(WINDOW.listBottom))
		finder.scroll, finder.child = Skin.CreateScrollArea(area, LAYOUTS.regular.height, WINDOW.scrollPad)
		finder.scroll:HookScript('OnVerticalScroll', OnListScroll)
		finder.scroll:HookScript('OnMouseWheel', SearchWhenDue)
		finder.emptyText = Skin.CreateEmptyText(main, area)

		local keys = CreateFrame('Frame', nil, main)
		keys:EnableKeyboard(true)
		keys:SetPropagateKeyboardInput(true)
		keys:SetScript('OnKeyDown', SearchWhenDue)
	end

	local function FooterButton(main, text, onClick)
		local button = Skin.SmallButton(main, BAR.buttonPad * 2, BUTTON_HEIGHT, text)
		Pixel.ApplyFont(button.label, 11, BodyFont(), '')
		button:SetScript('OnClick', onClick)
		return button
	end

	local function AddFooter(main)
		finder.tallyText = Text(main, 11, 'skinLabel', nil, BodyFont())
		finder.tallyText:SetPoint('LEFT', main, 'BOTTOMLEFT', Scale(WINDOW.edge), Scale(WINDOW.footer + BUTTON_HEIGHT / 2))
		local start = FooterButton(main, '', StartGroup)
		start:SetPoint('BOTTOMRIGHT', Scale(-WINDOW.edge), Scale(WINDOW.footer))
		start:HookScript('OnEnter', ShowBlockerTip)
		start:HookScript('OnLeave', GameTooltip_Hide)
		local back = FooterButton(main, 'Back', function() LFGListFrame.SearchPanel.BackButton:OnClick() end)
		back:SetPoint('RIGHT', start, 'LEFT', -Scale(BAR.gap), 0)
		finder.startButton, finder.backButton = start, back
	end

	local function AddFilters()
		local filters = Skin.SmallButton(finder.bar, 96, BUTTON_HEIGHT, 'Filters')
		filters:SetPoint('TOPLEFT', Scale(WINDOW.edge), -Scale(TAGS_TOP))
		local label = filters.label
		Pixel.ApplyFont(label, 11, BodyFont(), '')
		label:ClearAllPoints()
		label:SetPoint('LEFT', Scale(12), 0)
		label:SetPoint('RIGHT', Scale(-24), 0)
		label:SetJustifyH('LEFT')
		label:SetWordWrap(false)
		Skin.TipArrow(filters)
		filters:SetScript('OnClick', Panel.Open)
		finder.sortDropdown:SetPoint('LEFT', filters, 'RIGHT', Scale(BAR.gap), 0)
		finder.raidSort:SetPoint('LEFT', filters, 'RIGHT', Scale(BAR.gap), 0)
		finder.filters = filters
	end

	function BuildWindow()
		if finder then return end
		finder = Skin.CreatePanelWindow('Premade Groups', function() HideUIPanel(PVEFrame) end)
		finder.pages = {}
		finder:SetSize(Scale(WINDOW.width), Scale(WINDOW.height))
		finder:SetFrameStrata('HIGH')
		Skin.MakeDraggable(finder, 'premadeGroups', 'TOPLEFT', Scale(16), Scale(-116))
		AddTitleIcons()

		local main = CreateFrame('Frame', nil, finder)
		main:SetPoint('TOPLEFT', 0, Scale(-BODY_TOP))
		main:SetPoint('BOTTOMRIGHT')
		finder.main = main
		AddToolbar(main)
		AddList(main)
		AddFooter(main)
		finder.bar = CreateFrame('Frame', nil, finder)
		finder.bar:SetAllPoints()
		AddFilters()

		finder.controls = { finder.sortDropdown, finder.raidSort, finder.searchButton, finder.startButton, finder.backButton, finder.filters }
		tAppendAll(finder.controls, finder.roleButtons)
		for _, control in ipairs(finder.controls) do control:HookScript('OnLeave', Look.Rest) end
		BUILib.Theme.RegisterAccentElement(finder, ApplyLook)
		ApplyLook()
	end
end

local function ShowMode()
	finder.filters.kind = isRaid and 'raidFilters' or 'filters'
	finder.sortDropdown:SetShown(not isRaid)
	finder.raidSort:SetShown(isRaid)
	finder.searchField.hint:SetText(isRaid and FIELD.raidHint or FIELD.hint)
	ShowTiles()
end

local function OpenWindow()
	BuildWindow()
	LoadFilter()
	ShowMode()
	Strip.ShowSearch(true)
	Pixel.SetScale(finder, Settings().scale)
	Strip.Hold()
	BorrowSearchBox()
	ListenLive()
	for _, row in ipairs(rows) do PlaceColumns(row, 0) end
	resortPending = true
	RefreshContent()
	StartAutoSearch()
end

local function CloseWindow(now)
	BUI.Events:UnregisterAll(KEY)
	StopAutoSearch()
	ReturnSearchBox()
	if not finder then return end
	HidePanel()
	Strip.Release(now)
end

local function CloseForCombat()
	HideUIPanel(PVEFrame)
	CloseWindow(true)
end

-- old raids and everything that isn't a dungeon or a raid keeps Blizzard's window
local function IsOurs(panel)
	if panel.categoryID == DUNGEON_CATEGORY then return true end
	return panel.categoryID == RAID_CATEGORY and bit.band(panel.filters or 0, Enum.LFGListFilter.Recommended) ~= 0
end

local function OnSearchShown(panel)
	if InCombatLockdown() or not IsOurs(panel) then return end
	if panel.categoryID ~= category then
		wipe(entryByID)
		wipe(rank)
	end
	category, isRaid = panel.categoryID, panel.categoryID == RAID_CATEGORY
	searchFilters, preferredFilters = panel.filters or 0, panel.preferredFilters or 0
	searching = panel.searching == true
	searchFailed, searched = false, not searching
	OpenWindow()
	BUI.Events:Register('PLAYER_REGEN_DISABLED', KEY, CloseForCombat)
end

local function OnBlizzardSearch()
	if not finder or not finder:IsShown() then return end
	RememberSearch()
	searching, searchFailed = true, false
	QueueRefresh()
end

context.Window('LFGListFrame', {
	install = function(frame)
		local panel = frame.SearchPanel
		frame:HookScript('OnShow', context.Guard(DropUnusableRoleFilters))
		panel:HookScript('OnShow', context.Guard(OnSearchShown))
		panel:HookScript('OnHide', context.Guard(function() CloseWindow() end))
		hooksecurefunc('LFGListSearchPanel_DoSearch', context.Guard(OnBlizzardSearch))
		HookSearchBox()
	end,
})

context.OnDisable(function()
	if finder and finder:IsShown() then CloseWindow(true) end
end)

local function RestartAutoSearch()
	if finder and finder:IsShown() then StartAutoSearch() end
end

local function RefreshPortals() BUI.PortalManager.RefreshStrip() end

do
	local ROW_OPTIONS = {
		{ key = 'compact', label = 'Compact rows', apply = ApplyLook },
		{ key = 'showServer', label = 'Show server', apply = ApplyLook },
		{ key = 'showPlaystyle', label = 'Show playstyle', apply = ApplyLook },
		{ key = 'showAge', label = 'Show listing age', apply = ApplyLook },
		{ key = 'showBest', label = 'Show leader best run', apply = ApplyLook },
	}
	local AUTO_SEARCH = { key = 'autoSearch', label = 'Auto search', apply = RestartAutoSearch }
	local ALIGNMENTS = { { key = 'left', label = 'Left' }, { key = 'center', label = 'Center' }, { key = 'wide', label = 'Wide' } }

	local function Option(item, option)
		option = option or {}
		option.label = item.label
		option.get = function() return Settings()[item.key] end
		option.set = function(value)
			Settings()[item.key] = value
			item.apply()
		end
		return option
	end

	local alignEntries = {}
	for index, item in ipairs(ALIGNMENTS) do alignEntries[index] = { value = item.key, text = item.label } end
	context.info.settings = {
		Option({ key = 'scale', label = 'Scale', apply = ApplyLook }, { min = 0.8, max = 1.4, step = 0.05 }),
		Option(ROW_OPTIONS[1]),
		Option({ key = 'squareAlign', label = 'Top icons', apply = ApplyLook }, { entries = alignEntries }),
		Option(ROW_OPTIONS[2], { separator = true }),
		Option(ROW_OPTIONS[3]),
		Option(ROW_OPTIONS[4]),
		Option(ROW_OPTIONS[5]),
		Option(AUTO_SEARCH, { separator = true }),
	}

	local function IsSettingOn(check) return Settings()[check.item.key] == true end

	local function ToggleSetting(check)
		local settings, item = Settings(), check.item
		settings[item.key] = not settings[item.key]
		item.apply()
		check:GetParent():Refresh()
	end

	local function IsAlignment(check) return Settings().squareAlign == check.item.key end

	local function PickAlignment(check)
		Settings().squareAlign = check.item.key
		ApplyLook()
		check:GetParent():Refresh()
	end

	local function OpenColumns() Panel.Show('columns', isRaid and finder.raidSort or finder.sortDropdown) end

	Panel.SECTIONS.cog = {
		side = 'flushRight',
		link = { label = 'Row layout', onClick = OpenColumns },
		{ title = 'Rows', column = 1, onClick = ToggleSetting, isOn = IsSettingOn, items = ROW_OPTIONS },
		{ title = 'Search', column = 1, onClick = ToggleSetting, isOn = IsSettingOn, items = { AUTO_SEARCH } },
		{
			title = 'Portals', column = 2, onClick = ToggleSetting, isOn = IsSettingOn,
			items = {
				{ key = 'portals', label = 'Show portals', apply = RefreshPortals },
				{ key = 'portalLevels', label = 'Best key on icons', apply = RefreshPortals },
			},
		},
		{ title = 'Top icons', column = 2, onClick = PickAlignment, isOn = IsAlignment, items = ALIGNMENTS },
	}
end

BUI.Premade = {
	context = context, Settings = Settings, Realms = Realms, Panel = Panel, Strip = Strip, Bar = Bar, Look = Look, Comp = Comp,
	Text = Text, Rule = Rule, Icon = Icon, GlyphOnly = GlyphOnly, ShowTip = ShowTip, ShowBlockerTip = ShowBlockerTip,
	CreateSlot = CreateSlot, PaintSlot = PaintSlot, DungeonArt = DungeonArt, HidePanel = HidePanel,
	RealmOf = RealmOf, RegionOf = RegionOf, RealmText = RealmText, AddServerLines = AddServerLines, ServerMenu = ServerMenu,
	ToggleHidden = ToggleHidden, ToggleFlagged = ToggleFlagged,
	Frame = function()
		BuildWindow()
		return finder
	end,
	BUTTON_H = BUTTON_HEIGHT, BESIDE = SHADE, WINDOW = WINDOW, TILE = TILE, BAR = BAR, ROW = ROW, PANEL = PANEL, ALPHA = ALPHA,
	ROLES = ROLES, ROLE_ATLAS = ROLE_ATLAS, ROLE_NAMES = ROLE_NAMES, SLOT_ROLES = SLOT_ROLES, SLOT_RANK = SLOT_RANK,
	PLAYSTYLES = PLAYSTYLES, REGIONS = REGIONS, HAS_REGIONS = HAS_REGIONS, ANY = ANY,
	DUNGEON_CATEGORY = DUNGEON_CATEGORY, RAID_CATEGORY = RAID_CATEGORY, FALLBACK_ICON = FALLBACK_ICON,
}
