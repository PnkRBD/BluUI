local _, BUI = ...
local IsSecret = BUI.Tools.IsSecretValue

local BUILib = BluUI.BUILibClient
local FONT = BUILib.Font
local Motion = BUILib.Motion
local Skin = BUI.Skinning
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local PALETTE = Skin.PALETTE

local BUTTON_H = 24
local FRAME = {
	width = 960, height = 624, slotX = 16, slotY = -116, edge = 12, footerY = 12, scrollPad = 8,
	sideW = 240, toolbarY = 12,
}
FRAME.listBottom = FRAME.footerY + BUTTON_H + 8
FRAME.listTop = FRAME.toolbarY + BUTTON_H + 2
local STRIP = { top = 44, header = 18, tileH = 46, tileGap = 6, perRow = 8, tileIcon = 30, tileInset = 7, tileTextGap = 6, divider = 10 }
local SIDE = { pad = 12, header = 18, section = 16, ratingW = 70, toggleH = 24, playstyleH = 26, toggleGap = 4, serversH = 28 }
local BAR = { gap = 6, sortW = 130, searchW = 72, refreshGlyph = 14, editW = 70, blizzardW = 150, mythicW = 120, startW = 120, searchBoxGap = 12, autoComplete = 'DIALOG',
	hint = 'Search +10, 10-15 or a dungeon', completeGap = 2, searchGlyph = 13, searchInset = 10, clearSize = 10, caretH = 14, blink = 0.5,
}
local ROW = { pad = 4, inset = 6, columnGap = 8, signUp = 64, cancel = 56, signWait = 3, noteLift = 0.4, statusGap = 6, slot = 18, slotGap = 2, role = 24, roleIcon = 18, roleGap = 4, coverLevel = 10, coverSize = 14 }
local LEVEL = { popover = 40 }
local BESIDE = {
	barTop = 44, barGap = 10, chipGap = 6, square = 34, squareGap = 4, groupGap = 10, rowGap = 10, nameSize = 10,
	window = 0.72, stripe = 0.92, edge = 2, faint = 0.5,
}
BESIDE.chipsTop = BESIDE.barTop + BESIDE.square + BESIDE.rowGap
local POP = {
	pad = 12, gap = 4, header = 18, headerMid = 6, linkGap = 10, section = 8, checkRow = 24, rowInset = 8, checkIcon = 18,
	textGap = 8, tickSize = 12, dungeonW = 210, dungeonGap = 12, serversW = 290, serversListH = 240, serverRow = 24, eye = 16,
	flagW = 52, flagH = 22, languageGap = 12, ratingDigits = 4, columnsW = 240, columnRow = 28, columnGap = 4,
	tabH = 26, tabPad = 8, tabGap = 2, stateW = 64, suggestions = 5, pageH = 152,
}
local ALPHA = { dimmed = 0.45, emptyRole = 0.3, tileOff = 0.45, lit = 0.08, plate = 0.8 }
local FILTER = {
	search = Enum.LFGListFilter.Recommended,
	preferred = Enum.LFGListFilter.PvE,
	season = bit.bor(Enum.LFGListFilter.CurrentSeason, Enum.LFGListFilter.PvE),
	other = bit.bor(Enum.LFGListFilter.CurrentExpansion, Enum.LFGListFilter.NotCurrentSeason, Enum.LFGListFilter.PvE),
}
local SLIDE_TIME = 0.16
local SLIDE = { easing = Motion.Ease.outCubic }
local LAYOUTS = {
	regular = { height = 44, icon = 32, nameY = 7, subY = -8, scoreY = 7, bestY = -8 },
	compact = { height = 32, icon = 24, nameY = 6, subY = -6, scoreY = 6, bestY = -6 },
}
local COLUMNS = {
	{ key = 'dungeon', label = 'Dungeon picture', width = 34 },
	{ key = 'title', label = 'Group title' },
	{ key = 'name', label = 'Leader name', width = 120 },
	{ key = 'group', label = 'Group members', width = 98 },
	{ key = 'leader', label = 'Leader score', width = 44 },
	{ key = 'action', label = 'Sign up button', width = 104 },
}
local MENU_W = 230
local MAX_APPLICATIONS = 5
local DUNGEON_CATEGORY = 2
local FALLBACK_ICON = 'Interface/Icons/INV_Relics_Hourglass'
local CENSORED_TITLE = 'Title hidden'
local ALL, ANY = 'All', 'Any'
local ROLES = { 'TANK', 'HEALER', 'DAMAGER' }
local SLOT_ROLES = { 'TANK', 'HEALER', 'DAMAGER', 'DAMAGER', 'DAMAGER' }
local SLOT_RANK = { 1, 1, 1, 2, 3 }
local ROLE_ATLAS = { TANK = 'groupfinder-icon-role-micro-tank', HEALER = 'groupfinder-icon-role-micro-heal', DAMAGER = 'groupfinder-icon-role-micro-dps' }
local ROLE_NAMES = { TANK = 'Tank', HEALER = 'Healer', DAMAGER = 'Damage' }
local REQUIRE = {
	{ key = 'needsTank', label = LFG_LIST_NEEDS_TANK, role = 'TANK' },
	{ key = 'needsHealer', label = LFG_LIST_NEEDS_HEALER, role = 'HEALER' },
	{ key = 'needsDamage', label = LFG_LIST_NEEDS_DAMAGE, role = 'DAMAGER' },
	{ key = 'needsMyClass', label = LFG_LIST_CLASS_AVAILABLE:format(UnitClass('player')) },
	{ key = 'hasTank', label = LFG_LIST_HAS_TANK },
	{ key = 'hasHealer', label = LFG_LIST_HAS_HEALER },
	{ key = 'hasLust', label = 'Has lust', own = true },
	{ key = 'groupFit', label = 'Fits my group', own = true },
}
local Comp = {
	lust = { 'SHAMAN', 'MAGE', 'HUNTER', 'EVOKER' },
	choices = { { key = 'any', label = 'Any' }, { key = 'physical', label = 'Physical' }, { key = 'magic', label = 'Caster' } },
	damageChoices = {
		{ key = 'any', label = 'Any', field = 'comp' }, { key = 'physical', label = 'Physical', field = 'comp' },
		{ key = 'magic', label = 'Caster', field = 'comp' }, { key = 'mixed', label = 'Mixed', field = 'comp' },
	},
	reachChoices = {
		{ key = 'any', label = 'Any', field = 'range' }, { key = 'melee', label = 'Melee', field = 'range' },
		{ key = 'ranged', label = 'Ranged', field = 'range' }, { key = 'mixed', label = 'Mixed', field = 'range' },
	},
	labels = { physical = 'Physical', magic = 'Caster', mixed = 'Mixed' },
	reachLabels = { melee = 'Melee', ranged = 'Ranged', mixed = 'Melee and ranged' },
	reach = {
		[70] = 'melee', [71] = 'melee', [72] = 'melee', [103] = 'melee', [251] = 'melee', [252] = 'melee', [255] = 'melee',
		[259] = 'melee', [260] = 'melee', [261] = 'melee', [263] = 'melee', [269] = 'melee', [577] = 'melee',
		[62] = 'ranged', [63] = 'ranged', [64] = 'ranged', [102] = 'ranged', [253] = 'ranged', [254] = 'ranged', [258] = 'ranged',
		[262] = 'ranged', [265] = 'ranged', [266] = 'ranged', [267] = 'ranged', [1467] = 'ranged', [1473] = 'ranged', [1480] = 'ranged',
	},
	damage = {
		[71] = 'physical', [72] = 'physical', [103] = 'physical', [253] = 'physical', [254] = 'physical',
		[255] = 'physical', [260] = 'physical', [261] = 'physical', [269] = 'physical',
		[62] = 'magic', [63] = 'magic', [64] = 'magic', [70] = 'magic', [102] = 'magic', [251] = 'magic',
		[252] = 'magic', [258] = 'magic', [259] = 'magic', [262] = 'magic', [263] = 'magic', [265] = 'magic',
		[266] = 'magic', [267] = 'magic', [577] = 'magic', [1467] = 'magic', [1473] = 'magic', [1480] = 'magic',
	},
}
local DIFFICULTIES = {
	{ key = 'difficultyNormal', label = PLAYER_DIFFICULTY1 },
	{ key = 'difficultyHeroic', label = PLAYER_DIFFICULTY2 },
	{ key = 'difficultyMythic', label = PLAYER_DIFFICULTY6 },
	{ key = 'difficultyMythicPlus', label = PLAYER_DIFFICULTY_MYTHIC_PLUS },
}
local PLAYSTYLES = {}
for value = 1, 4 do PLAYSTYLES[value] = { key = 'generalPlaystyle' .. value, label = _G['GROUP_FINDER_GENERAL_PLAYSTYLE' .. value] } end
local REGIONS = {
	{ key = 'us', label = 'US', tip = 'Every other server in the Americas.' },
	{ key = 'oceanic', label = 'Oceanic', realms = { "Aman'Thul", 'Barthilas', 'Caelestrasz', "Dath'Remar", 'Dreadmaul', 'Frostmourne', 'Gundrak', "Jubei'Thos", "Khaz'goroth", 'Nagrand', 'Saurfang', 'Thaurissan' } },
	{ key = 'latam', label = 'Latin America', realms = { 'Drakkari', "Quel'Thalas", 'Ragnaros' } },
	{ key = 'brazil', label = 'Brazil', realms = { 'Azralon', 'Gallywix', 'Goldrinn', 'Nemesis', 'Tol Barad' } },
	byRealm = {},
	split = GetCurrentRegion() == 1,
}
function REGIONS.Key(realm) return (realm:lower():gsub('[%s%p]', '')) end
for _, region in ipairs(REGIONS) do
	for _, realm in ipairs(region.realms or {}) do REGIONS.byRealm[REGIONS.Key(realm)] = region.key end
	region.tip = region.tip or table.concat(region.realms, ', ')
end
local SORT_ITEMS = {
	{ label = 'Leader score', sort = 'score' },
	{ label = 'Newest', sort = 'newest' },
	{ label = 'Leader best run', sort = 'best' },
	{ label = 'Open slots', sort = 'slots' },
}
local LIVE_EVENTS = {
	'LFG_LIST_SEARCH_RESULTS_RECEIVED', 'LFG_LIST_SEARCH_RESULT_UPDATED', 'LFG_LIST_SEARCH_FAILED',
	'LFG_LIST_APPLICATION_STATUS_UPDATED', 'GROUP_ROSTER_UPDATE',
	'LFG_LIST_ACTIVE_ENTRY_UPDATE', 'PLAYER_ROLES_ASSIGNED',
}
local STATUS_TEXT = {
	applied = 'Applied', invited = 'Invited', declined = 'Declined', declined_full = 'Group full',
	declined_delisted = 'Delisted', timedout = 'Expired', cancelled = 'Cancelled', failed = 'Failed',
	invitedeclined = 'Declined invite', inviteaccepted = 'Joined',
}
local STATUS_DONE = {
	declined = true, declined_full = true, declined_delisted = true, timedout = true,
	cancelled = true, failed = true, invitedeclined = true, inviteaccepted = true,
}

local context = Skin.Define('premadegroups', {
	name = 'Premade Groups',
	description = 'Replaces Premade Groups with a Mythic+ list: filters, leader scores and one-click sign up with your saved roles.',
	icon = 'Interface/LFGFrame/UI-LFG-PORTRAIT',
	newLook = true,
	optIn = true,
})

local finder
local entries, rows, activities, rank, searchRealms = {}, {}, {}, {}, {}
local entryByID, dirtyIDs, rowByID, seen = {}, {}, {}, {}
local panels, searchedWith = {}, { dungeons = {} }
local inSearch, notInSearch = {}, {}
local rowsCompact, dungeonGroups, columnWidths
local advanced, pickedDungeons
local dungeonsCleared = false
local openPanel, searchBorrow
local resortPending = true
local searching, searchFailed, searched = false, false, false
local skipTakeover = false
local RefreshContent, ApplyLayout
local Panel, Strip, Bar, Look = {}, {}, {}, {}

local function Settings() return BUI.GetDB().premadeGroups end

local function Beside() return not Settings().classicLayout end

local function Realms() return BUI.db.global.premadeRealms end

local function LeaderRealm(info)
	local leader = info.leaderName
	if not leader then return nil end
	return leader:match('%-(.+)$') or GetNormalizedRealmName()
end

local function LeaderScore(info)
	return info.leaderOverallDungeonScore or 0
end

local function ToggleInSet(set, key)
	set[key] = not set[key] or nil
end

local function CountKeys(set)
	local count = 0
	for _ in pairs(set) do count = count + 1 end
	return count
end

local function Text(parent, size, role, justify)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, FONT, '')
	text:SetJustifyH(justify or 'LEFT')
	text:SetWordWrap(false)
	Painter.Text(text, role)
	return text
end

local function Rule(parent)
	local line = parent:CreateTexture(nil, 'ARTWORK')
	Painter.Fill(line, 'skinBorder')
	return line
end

local function SavedRoles()
	local char = BUI.db.char
	if not char.premadeRoles then char.premadeRoles = {} end
	return char.premadeRoles
end

local function AvailableRoles()
	local tank, healer, damage = C_LFGList.GetAvailableRoles()
	return { TANK = tank, HEALER = healer, DAMAGER = damage }
end

local function SpecRole()
	local spec = C_SpecializationInfo.GetSpecialization()
	return spec and GetSpecializationRole(spec)
end

local function ChosenRoles(available)
	local saved, chosen, any = SavedRoles(), {}, false
	for _, role in ipairs(ROLES) do
		chosen[role] = (saved[role] and available[role]) and true or false
		any = any or chosen[role]
	end
	if not any then
		local role = SpecRole()
		if role and available[role] then chosen[role] = true end
	end
	return chosen
end

local function ToggleRole(role)
	local saved, chosen = SavedRoles(), ChosenRoles(AvailableRoles())
	for _, each in ipairs(ROLES) do saved[each] = chosen[each] end
	saved[role] = not saved[role]
	resortPending = true
	RefreshContent()
end

local function DungeonArt(info)
	local name, texture, _, background = BUI.Tools.ChallengeMapForActivity(info.fullName)
	if name then return name, texture, background end
	local journalID = (info.mapID or 0) > 0 and C_EncounterJournal.GetInstanceForGameMap(info.mapID)
	if not journalID then return info.fullName, FALLBACK_ICON end
	local journalName, _, _, _, loreImage, buttonImage = EJ_GetInstanceInfo(journalID)
	return journalName, buttonImage or FALLBACK_ICON, loreImage
end

local function DifficultyKey(info)
	if info.isMythicPlusActivity then return 'difficultyMythicPlus' end
	if info.isMythicActivity then return 'difficultyMythic' end
	if info.isHeroicActivity then return 'difficultyHeroic' end
	if info.isNormalActivity then return 'difficultyNormal' end
end

local function Activity(activityID)
	local cached = activities[activityID]
	if cached ~= nil then return cached end
	local info = C_LFGList.GetActivityInfoTable(activityID)
	cached = false
	if info and info.categoryID == DUNGEON_CATEGORY then
		local name, texture, background = DungeonArt(info)
		cached = {
			name = name, label = info.isMythicPlusActivity and name or info.fullName, fullName = info.fullName,
			texture = texture, background = background,
			groupID = info.groupFinderActivityGroupID, difficulty = DifficultyKey(info),
		}
	end
	activities[activityID] = cached
	return cached
end

local function GroupList(filters)
	local list = {}
	for _, groupID in ipairs(C_LFGList.GetAvailableActivityGroups(DUNGEON_CATEGORY, filters)) do
		local name = C_LFGList.GetActivityGroupInfo(groupID)
		local activityID = C_LFGList.GetAvailableActivities(DUNGEON_CATEGORY, groupID, Enum.LFGListFilter.PvE)[1]
		local activity = activityID and Activity(activityID)
		if name then list[#list + 1] = { groupID = groupID, label = name, texture = activity and activity.texture or FALLBACK_ICON } end
	end
	table.sort(list, function(left, right) return left.label < right.label end)
	return list
end

local function DungeonGroups()
	if not dungeonGroups then dungeonGroups = { GroupList(FILTER.season), GroupList(FILTER.other) } end
	return dungeonGroups
end

local function DungeonTotal()
	local groups = DungeonGroups()
	return #groups[1] + #groups[2]
end

local function CheckedDungeons()
	if next(pickedDungeons) then return CountKeys(pickedDungeons) end
	return dungeonsCleared and 0 or DungeonTotal()
end

local function NormaliseChoices(choices)
	for _, choice in ipairs(choices) do
		if advanced[choice.key] then return end
	end
	for _, choice in ipairs(choices) do advanced[choice.key] = true end
end

local function Snapshot()
	for key, value in pairs(advanced) do
		if key ~= 'activities' then searchedWith[key] = value end
	end
	wipe(searchedWith.dungeons)
	for groupID in pairs(pickedDungeons) do searchedWith.dungeons[groupID] = true end
end

local function DropUnusableRoleFilters()
	local stored = C_LFGList.GetAdvancedFilter()
	local available = AvailableRoles()
	local dropped = false
	for _, item in ipairs(REQUIRE) do
		if item.role and stored[item.key] and not available[item.role] then
			stored[item.key] = false
			dropped = true
		end
	end
	if dropped then C_LFGList.SaveAdvancedFilter(stored) end
end

local function LoadAdvanced()
	DropUnusableRoleFilters()
	advanced = C_LFGList.GetAdvancedFilter()
	NormaliseChoices(DIFFICULTIES)
	NormaliseChoices(PLAYSTYLES)
	pickedDungeons = {}
	for _, groupID in ipairs(advanced.activities) do pickedDungeons[groupID] = true end
	dungeonsCleared = false
	Snapshot()
end

local function SaveFilter()
	local list = {}
	for groupID in pairs(pickedDungeons) do list[#list + 1] = groupID end
	advanced.activities = list
	C_LFGList.SaveAdvancedFilter(advanced)
end

local function AddedChoice(items)
	for _, item in ipairs(items) do
		if advanced[item.key] and not searchedWith[item.key] then return true end
	end
	return false
end

local function Loosened()
	for _, item in ipairs(REQUIRE) do
		if searchedWith[item.key] and not advanced[item.key] then return true end
	end
	if AddedChoice(DIFFICULTIES) or AddedChoice(PLAYSTYLES) then return true end
	if advanced.minimumRating < searchedWith.minimumRating then return true end
	local before = searchedWith.dungeons
	if not next(before) then return false end
	if not next(pickedDungeons) then return true end
	for groupID in pairs(pickedDungeons) do
		if not before[groupID] then return true end
	end
	return false
end

local function CountOn(items)
	local count = 0
	for _, item in ipairs(items) do
		if advanced[item.key] then count = count + 1 end
	end
	return count
end

local function OpenSlotFor(counts, chosen)
	for _, role in ipairs(ROLES) do
		if chosen[role] and counts[role .. '_REMAINING'] > 0 then return true end
	end
	return false
end

local function GroupRoles()
	if not IsInGroup(LE_PARTY_CATEGORY_HOME) then return nil end
	local roles = { TANK = 0, HEALER = 0, DAMAGER = 0, NONE = 0 }
	for index = 0, GetNumSubgroupMembers(LE_PARTY_CATEGORY_HOME) do
		local role = UnitGroupRolesAssigned(index == 0 and 'player' or 'party' .. index)
		if IsSecret(role) or not roles[role] then role = 'NONE' end
		roles[role] = roles[role] + 1
	end
	return roles
end

local function GroupFits(counts, roles, chosen)
	if not roles then return OpenSlotFor(counts, chosen) end
	local free = 0
	for _, role in ipairs(ROLES) do
		local left = counts[role .. '_REMAINING'] - roles[role]
		if left < 0 then return false end
		free = free + left
	end
	return free >= roles.NONE
end

local function MembersByRole(entry)
	if entry.byRole then return entry.byRole end
	local byRole = { TANK = {}, HEALER = {}, DAMAGER = {} }
	for memberIndex = 1, entry.info.numMembers do
		local player = C_LFGList.GetSearchResultPlayerInfo(entry.id, memberIndex)
		local list = player and byRole[player.assignedRole]
		if list then list[#list + 1] = player end
	end
	entry.byRole = byRole
	return byRole
end

local function SlotMember(byRole, slotIndex)
	return byRole[SLOT_ROLES[slotIndex]][SLOT_RANK[slotIndex]]
end

function Comp.Spec(player)
	local specName = player.specName
	if not specName or IsSecret(specName) then return nil end
	local ids = Comp.specIDs
	if not ids then
		ids = {}
		for classID = 1, GetNumClasses() do
			local _, classFile = GetClassInfo(classID)
			if classFile then
				for index = 1, GetNumSpecializationsForClassID(classID) do
					local specID, name = GetSpecializationInfoForClassID(classID, index)
					if name then ids[classFile .. name] = specID end
				end
			end
		end
		Comp.specIDs = ids
	end
	return ids[player.classFilename .. specName]
end

function Comp.Sort(entry, field, kinds)
	if entry[field] == nil then
		local found = false
		for _, player in ipairs(MembersByRole(entry).DAMAGER) do
			local spec = Comp.Spec(player)
			local kind = spec and kinds[spec] or 'mixed'
			if not found then
				found = kind
			elseif found ~= kind then
				found = 'mixed'
			end
		end
		entry[field] = found
	end
	return entry[field] or nil
end

function Comp.Of(entry)
	return Comp.Sort(entry, 'comp', Comp.damage)
end

function Comp.ReachOf(entry)
	return Comp.Sort(entry, 'reach', Comp.reach)
end

function Comp.HasLust(counts)
	for _, classFile in ipairs(Comp.lust) do
		if counts[classFile] > 0 then return true end
	end
	return false
end

local function Passes(entry, classFile, chosen, roles)
	if entry.isApplication then return true end
	local info, counts, activity = entry.info, entry.counts, entry.activity
	if info.isDelisted then return false end
	if entry.realm and Realms().hidden[entry.realm] then return false end
	if entry.region and Realms().hiddenRegions[entry.region] then return false end
	if advanced.needsTank and counts.TANK > 0 then return false end
	if advanced.needsHealer and counts.HEALER > 0 then return false end
	if advanced.needsDamage and counts.DAMAGER >= 3 then return false end
	if advanced.needsMyClass and counts[classFile] > 0 then return false end
	if advanced.hasTank and counts.TANK == 0 then return false end
	if advanced.hasHealer and counts.HEALER == 0 then return false end
	if LeaderScore(info) < advanced.minimumRating then return false end
	if next(pickedDungeons) and not pickedDungeons[activity.groupID] then return false end
	if activity.difficulty and not advanced[activity.difficulty] then return false end
	local playstyle = PLAYSTYLES[info.generalPlaystyle]
	if playstyle and not advanced[playstyle.key] then return false end
	local settings = Settings()
	if settings.hasLust and not Comp.HasLust(counts) then return false end
	if settings.groupFit and not GroupFits(counts, roles, chosen) then return false end
	if settings.comp ~= 'any' then
		local comp = Comp.Of(entry)
		if comp and comp ~= settings.comp then return false end
	end
	if settings.range ~= 'any' then
		local reach = Comp.ReachOf(entry)
		if reach and reach ~= settings.range then return false end
	end
	return true
end

local function CanCancel(entry)
	return entry.appStatus == 'applied' and entry.pendingStatus ~= 'applied'
end

local function EntryState(entry, chosen)
	if entry.isApplication then
		local status = entry.pendingStatus == 'applied' and 'applied' or entry.appStatus
		return STATUS_TEXT[status], STATUS_DONE[entry.appStatus] == true
	end
	local counts = entry.counts
	if entry.info.isDelisted then return 'Delisted', true end
	if counts.TANK_REMAINING + counts.HEALER_REMAINING + counts.DAMAGER_REMAINING == 0 then return 'Group full', true end
	if not OpenSlotFor(counts, chosen) then return 'No slot for you', true end
	if entry.stale then return 'No longer matches', true end
	return nil, false
end

local function LeaderBest(entry)
	local best = entry.info.leaderDungeonScoreInfo[1]
	return best and best.bestRunLevel or 0
end

local SORT_KEYS = {
	score = function(entry) return LeaderScore(entry.info) end,
	newest = function(entry) return -entry.info.age end,
	best = LeaderBest,
	slots = function(entry) return entry.counts.TANK_REMAINING + entry.counts.HEALER_REMAINING + entry.counts.DAMAGER_REMAINING end,
}
local sortKey = SORT_KEYS.score

local function SortEntries(left, right)
	if left.isApplication ~= right.isApplication then return left.isApplication end
	local leftValue, rightValue = sortKey(left), sortKey(right)
	if leftValue ~= rightValue then return leftValue > rightValue end
	if left.info.age ~= right.info.age then return left.info.age < right.info.age end
	return left.id < right.id
end

local function SortByRank(left, right)
	local leftRank, rightRank = rank[left.id] or math.huge, rank[right.id] or math.huge
	if leftRank ~= rightRank then return leftRank < rightRank end
	return SortEntries(left, right)
end

local function ReadEntry(resultID)
	local entry = entryByID[resultID]
	if entry == false then return nil end
	if entry and not entry.dirty then return entry end
	if not C_LFGList.HasSearchResultInfo(resultID) then return entry end
	local info = C_LFGList.GetSearchResultInfo(resultID)
	local activity = Activity(info.activityIDs[1])
	if not activity then
		entryByID[resultID] = false
		return nil
	end
	entry = entry or { id = resultID }
	local _, appStatus, pendingStatus = C_LFGList.GetApplicationInfo(resultID)
	entry.info, entry.activity, entry.realm = info, activity, LeaderRealm(info)
	entry.counts = C_LFGList.GetSearchResultMemberCounts(resultID)
	entry.appStatus, entry.pendingStatus = appStatus, pendingStatus
	entry.isApplication = appStatus ~= 'none' or pendingStatus ~= nil
	entry.region = REGIONS.split and entry.realm and (REGIONS.byRealm[REGIONS.Key(entry.realm)] or 'us') or nil
	entry.byRole, entry.comp, entry.reach, entry.dirty = nil, nil, nil, false
	entryByID[resultID] = entry
	return entry
end

local function JudgeEntry(entry, chosen, classFile, roles)
	entry.stale = not Passes(entry, classFile, chosen, roles)
	entry.stateText, entry.dimmed = EntryState(entry, chosen)
end

local function CollectEntries(chosen, resort)
	wipe(entries)
	wipe(searchRealms)
	wipe(seen)
	wipe(dirtyIDs)
	local _, classFile = UnitClass('player')
	local roles = GroupRoles()
	local function Consider(resultID)
		if seen[resultID] then return end
		seen[resultID] = true
		local entry = ReadEntry(resultID)
		if not entry then return end
		if entry.realm then searchRealms[entry.realm] = (searchRealms[entry.realm] or 0) + 1 end
		JudgeEntry(entry, chosen, classFile, roles)
		if not entry.stale or (not resort and rank[resultID]) then entries[#entries + 1] = entry end
	end
	for _, resultID in ipairs(C_LFGList.GetApplications()) do Consider(resultID) end
	local _, results = C_LFGList.GetSearchResults()
	for _, resultID in ipairs(results) do Consider(resultID) end
	sortKey = SORT_KEYS[Settings().sort]
	if resort then
		table.sort(entries, SortEntries)
		wipe(rank)
		for index, entry in ipairs(entries) do rank[entry.id] = index end
	else
		table.sort(entries, SortByRank)
	end
	if Beside() then
		local open, closed = {}, {}
		for _, entry in ipairs(entries) do
			local list = entry.dimmed and closed or open
			list[#list + 1] = entry
		end
		for index, entry in ipairs(open) do entries[index] = entry end
		for index, entry in ipairs(closed) do entries[#open + index] = entry end
	end
end

local function SignUpBlocker(chosen)
	local queueMessage = LFGListUtil_GetActiveQueueMessage(true)
	if queueMessage then return queueMessage end
	if not LFGListUtil_IsAppEmpowered() then return LFG_LIST_APP_UNEMPOWERED end
	if IsInGroup(LE_PARTY_CATEGORY_HOME) and C_LFGList.IsCurrentlyApplying() then return LFG_LIST_APP_CURRENTLY_APPLYING end
	local _, active = C_LFGList.GetNumApplications()
	if active >= MAX_APPLICATIONS then return LFG_LIST_HIT_MAX_APPLICATIONS:format(MAX_APPLICATIONS) end
	if not (chosen.TANK or chosen.HEALER or chosen.DAMAGER) then return LFG_LIST_MUST_CHOOSE_SPEC end
end

local function Search()
	Snapshot()
	searching, searchFailed = true, false
	C_LFGList.Search(DUNGEON_CATEGORY, FILTER.search, FILTER.preferred, C_LFGList.GetLanguageSearchFilter(), nil, advanced)
	RefreshContent()
end

local function Age(seconds)
	if seconds < 3600 then return ('%dm'):format(math.floor(seconds / 60)) end
	return ('%dh'):format(math.floor(seconds / 3600))
end

local function RealmText(realm)
	if not Realms().flagged[realm] then return realm end
	return '|cff' .. BUI.Hex(BUI.ThemeColor('danger')) .. realm .. '|r'
end

local function Subtitle(entry, settings)
	local info = entry.info
	local text = entry.activity.label
	if settings.showServer and entry.realm then text = text .. '  ·  ' .. RealmText(entry.realm) end
	local playstyle = settings.showPlaystyle and PLAYSTYLES[info.generalPlaystyle]
	if playstyle then text = text .. '  ·  ' .. playstyle.label end
	if settings.showAge then text = text .. '  ·  ' .. Age(info.age) end
	if info.requiredItemLevel > 0 then text = text .. ('  ·  %d+ ilvl'):format(info.requiredItemLevel) end
	if (info.requiredDungeonScore or 0) > 0 then text = text .. ('  ·  %d+ score'):format(info.requiredDungeonScore) end
	local comp = settings.showComp and Comp.Of(entry)
	if comp then text = text .. '  ·  ' .. Comp.labels[comp] end
	return text
end

local function CreateSlot(parent, role)
	local slot = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	slot:SetSize(Pixel.Scale(ROW.slot), Pixel.Scale(ROW.slot))
	Skin.PaintPanelBackdrop(slot)
	slot.fill = slot:CreateTexture(nil, 'ARTWORK')
	slot.fill:SetSize(Pixel.Scale(ROW.slot - 2), Pixel.Scale(ROW.slot - 2))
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

local function PaintLeader(row, info, settings)
	local score = LeaderScore(info)
	row.scoreText:SetText(score > 0 and BUI.Tools.DungeonScoreColor(score):WrapTextInColorCode(score) or '')
	local best = info.leaderDungeonScoreInfo[1]
	if settings.showBest and best and best.bestRunLevel > 0 then
		row.bestText:SetText(('+%d'):format(best.bestRunLevel))
		Painter.Text(row.bestText, best.finishedSuccess and 'skinText' or 'skinLabel')
	else
		row.bestText:SetText('')
	end
end

local function ShowRowTooltip(row)
	local entry = row.entry
	if not entry then return end
	GameTooltip:SetOwner(row, 'ANCHOR_RIGHT')
	LFGListUtil_SetSearchEntryTooltip(GameTooltip, entry.id)
	if entry.realm then
		local labelR, labelG, labelB = Painter.Color('skinLabel')
		local valueR, valueG, valueB = Painter.Color('skinTitle')
		if Realms().flagged[entry.realm] then valueR, valueG, valueB = BUI.ThemeColor('danger') end
		GameTooltip:AddLine(' ')
		GameTooltip:AddDoubleLine('Server', entry.realm, labelR, labelG, labelB, valueR, valueG, valueB)
		GameTooltip:AddLine('Right-click to hide or flag this server', labelR, labelG, labelB)
	end
	GameTooltip:Show()
end

local function RealmsChanged(resort)
	if resort then resortPending = true end
	RefreshContent()
	Panel.Notify()
end

local function ToggleHidden(realm)
	ToggleInSet(Realms().hidden, realm)
	RealmsChanged(true)
end

local function ToggleFlagged(realm)
	ToggleInSet(Realms().flagged, realm)
	RealmsChanged(false)
end

local function RealmMenu(realm)
	local realms = Realms()
	Skin.ContextMenu({
		{ title = realm },
		{ text = 'Hide groups from this server', checked = realms.hidden[realm] == true, callback = function() ToggleHidden(realm) end },
		{ text = 'Flag this server', checked = realms.flagged[realm] == true, callback = function() ToggleFlagged(realm) end },
	}, { atCursor = true, width = MENU_W })
end

local function ShowActionTooltip(button)
	local reason = button.blocker or button.caution
	if not reason then return end
	local dangerR, dangerG, dangerB = BUI.ThemeColor('danger')
	GameTooltip:SetOwner(button, 'ANCHOR_TOP')
	GameTooltip:SetText(reason, dangerR, dangerG, dangerB, 1, true)
	GameTooltip:Show()
end

local function RowLayout()
	return Settings().compact and LAYOUTS.compact or LAYOUTS.regular
end

local function PlaceColumn(row, column, side, offset, duration)
	if column.side == side then
		Motion.To(column, 'x', offset, duration, SLIDE)
		return
	end
	column.side = side
	column:ClearAllPoints()
	column:SetPoint(side, row, side, offset, 0)
end

local function PlaceColumns(row, duration)
	local beside = Beside()
	local order = {}
	for _, key in ipairs(Settings().columns) do
		if beside or key ~= 'name' then order[#order + 1] = key end
	end
	local columns = row.columns
	columns.name:SetShown(beside)
	local inset, gap = Pixel.Scale(ROW.inset), Pixel.Scale(ROW.columnGap)
	local titleIndex = 1
	for index, key in ipairs(order) do
		if key == 'title' then titleIndex = index end
	end
	local left = inset
	for index = 1, titleIndex - 1 do
		local key = order[index]
		PlaceColumn(row, columns[key], 'LEFT', left, duration)
		left = left + columnWidths[key] + gap
	end
	local right = inset
	for index = #order, titleIndex + 1, -1 do
		local key = order[index]
		PlaceColumn(row, columns[key], 'RIGHT', -right, duration)
		right = right + columnWidths[key] + gap
	end
	local title, before, after = columns.title, columns[order[titleIndex - 1]], columns[order[titleIndex + 1]]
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

local function OnColumnsMoved()
	for _, row in ipairs(rows) do PlaceColumns(row, row:IsShown() and SLIDE_TIME or 0) end
end

local function RowEnter(row)
	Pixel.SetBorderColor(row, unpack(Skin.HoverColor()))
	ShowRowTooltip(row)
end

local function PaintRowEdge(row)
	local edge = Look.RestEdge()
	Pixel.SetBorderColor(row, edge[1], edge[2], edge[3], edge[4])
end

local function RowLeave(row)
	PaintRowEdge(row)
	GameTooltip:Hide()
end

local function OnRowClick(row, mouseButton)
	local entry = row.entry
	if not entry then return end
	if mouseButton == 'RightButton' and entry.realm then RealmMenu(entry.realm) end
end

local function Column(row, key, height)
	local column = CreateFrame('Frame', nil, row)
	column:SetSize(columnWidths[key] or 1, height)
	row.columns[key] = column
	return column
end

local function CreateRow(parent, layout)
	local height = Pixel.Scale(layout.height)
	local row = CreateFrame('Button', nil, parent, 'BackdropTemplate')
	row:SetHeight(height)
	row:SetPoint('TOPLEFT')
	row:SetPoint('RIGHT')
	Skin.PaintBackdrop(row, PALETTE.card)
	row.columns = {}

	local dungeon = Column(row, 'dungeon', height)
	row.icon = dungeon:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(Pixel.Scale(layout.icon), Pixel.Scale(layout.icon))
	row.icon:SetPoint('CENTER')
	Skin.SquareIcon(dungeon, row.icon, 1)

	local title = Column(row, 'title', height)
	row.nameText = Text(title, 12, 'skinText')
	row.nameText:SetPoint('LEFT', 0, Pixel.Scale(layout.nameY))
	row.nameText:SetPoint('RIGHT', 0, Pixel.Scale(layout.nameY))
	row.subText = Text(title, 10, 'skinLabel')
	row.subText:SetPoint('LEFT', 0, Pixel.Scale(layout.subY))
	row.subText:SetPoint('RIGHT', 0, Pixel.Scale(layout.subY))

	local name = Column(row, 'name', height)
	row.leaderText = Text(name, 12, 'skinText')
	row.leaderText:SetPoint('LEFT', 0, Pixel.Scale(layout.nameY))
	row.leaderText:SetPoint('RIGHT', 0, Pixel.Scale(layout.nameY))
	row.realmText = Text(name, 10, 'skinLabel')
	row.realmText:SetPoint('LEFT', 0, Pixel.Scale(layout.subY))
	row.realmText:SetPoint('RIGHT', 0, Pixel.Scale(layout.subY))

	local group = Column(row, 'group', height)
	row.slots = {}
	for slotIndex, role in ipairs(SLOT_ROLES) do
		local slot = CreateSlot(group, role)
		slot:SetPoint('LEFT', Pixel.Scale((slotIndex - 1) * (ROW.slot + ROW.slotGap)), 0)
		row.slots[slotIndex] = slot
	end

	local leader = Column(row, 'leader', height)
	row.scoreText = Text(leader, 12, 'skinTitle', 'RIGHT')
	row.scoreText:SetPoint('RIGHT', 0, Pixel.Scale(layout.scoreY))
	row.bestText = Text(leader, 10, 'skinText', 'RIGHT')
	row.bestText:SetPoint('RIGHT', 0, Pixel.Scale(layout.bestY))

	local action = Column(row, 'action', height)
	row.action = Skin.SmallButton(action, ROW.signUp, BUTTON_H, 'Sign up')
	row.action:SetPoint('RIGHT')
	row.action.row = row
	row.action:SetScript('OnClick', Strip.SignUp)
	row.action:HookScript('OnEnter', ShowActionTooltip)
	row.action:HookScript('OnLeave', GameTooltip_Hide)
	row.statusText = Text(action, 11, 'skinTitle', 'RIGHT')

	row.cover = Strip.Cover(row)

	row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	row:SetScript('OnClick', OnRowClick)
	row:SetScript('OnEnter', RowEnter)
	row:SetScript('OnLeave', RowLeave)
	PlaceColumns(row, 0)
	return row
end

local function FillAction(row, entry, blocker)
	local action, status = row.action, row.statusText
	local cancel = entry.isApplication and CanCancel(entry)
	local pending = entry.pendingStatus == 'applied' or (entry.signing and not entry.isApplication)
	local apply = not entry.isApplication and not entry.stateText and not pending
	action.entry = entry
	action.mode = cancel and 'cancel' or apply and 'apply' or nil
	action.blocker = apply and blocker or nil
	action.label:SetText(cancel and 'Cancel' or pending and 'Pending' or 'Sign up')
	action:SetWidth(Pixel.Scale(cancel and ROW.cancel or ROW.signUp))
	action:SetAlpha((action.blocker or pending) and ALPHA.dimmed or 1)
	action:SetShown(cancel or apply or pending)
	status:SetText(not pending and not entry.dimmed and entry.stateText or '')
	status:ClearAllPoints()
	if action:IsShown() then
		status:SetPoint('RIGHT', action, 'LEFT', Pixel.Scale(-ROW.statusGap), 0)
	else
		status:SetPoint('RIGHT')
	end
end

function Strip.SignUp(button)
	local entry = button.entry
	if button.mode == 'cancel' then return C_LFGList.CancelApplication(entry.id) end
	if button.mode ~= 'apply' or button.blocker then return end

	local chosen = ChosenRoles(AvailableRoles())
	C_LFGList.ApplyToGroup(entry.id, chosen.TANK, chosen.HEALER, chosen.DAMAGER)
	entry.signing = true
	FillAction(button.row, entry)
	C_Timer.After(ROW.signWait, function()
		entry.signing = nil
		RefreshContent()
	end)
end

function Strip.Ago(seconds)
	if seconds < 60 then return 'just now' end
	if seconds < 3600 then return ('%d min ago'):format(math.floor(seconds / 60)) end
	return ('%d hr ago'):format(math.floor(seconds / 3600))
end

function Strip.Subtitle(entry, settings)
	local info, parts = entry.info, {}
	local playstyle = settings.showPlaystyle and PLAYSTYLES[info.generalPlaystyle]
	if playstyle then parts[#parts + 1] = playstyle.label end
	if settings.showServer and entry.realm then parts[#parts + 1] = RealmText(entry.realm) end
	if settings.showAge then parts[#parts + 1] = Strip.Ago(info.age) end
	if info.requiredItemLevel > 0 then parts[#parts + 1] = ('%d+ ilvl'):format(info.requiredItemLevel) end
	if (info.requiredDungeonScore or 0) > 0 then parts[#parts + 1] = ('%d+ score'):format(info.requiredDungeonScore) end
	return table.concat(parts, '  ·  ')
end

function Look.Lifted()
	local red, green, blue = BUILib.Theme.GetAccent()
	local lift = ROW.noteLift
	return red + (1 - red) * lift, green + (1 - green) * lift, blue + (1 - blue) * lift
end

function Strip.NoteColour()
	return '|cff' .. BUI.Hex(Look.Lifted())
end

function Strip.FillTitle(row, entry, settings)
	local info = entry.info
	if not Beside() then
		row.nameText:SetText(info.censored and CENSORED_TITLE or info.name)
		row.subText:SetText(Subtitle(entry, settings))
		return
	end

	local dungeon, title = entry.activity.label, info.name
	local bare = info.censored or not title or IsSecret(title)
	row.nameText:SetText(bare and dungeon or (dungeon .. '  ' .. Strip.NoteColour() .. title .. '|r'))
	row.subText:SetText(Strip.Subtitle(entry, settings))
end

local function FillRow(row, entry, blocker, settings)
	local info = entry.info
	row.entry = entry
	row.icon:SetTexture(entry.activity.texture)
	Strip.FillTitle(row, entry, settings)
	local leaderName = info.leaderName
	local plainName = leaderName and not IsSecret(leaderName) and leaderName or nil
	row.leaderText:SetText(plainName and (plainName:match('^[^%-]+') or plainName) or '')
	row.realmText:SetText(entry.realm and RealmText(entry.realm) or '')
	local byRole = MembersByRole(entry)
	for slotIndex, slot in ipairs(row.slots) do
		local player = SlotMember(byRole, slotIndex)
		PaintSlot(slot, player and player.classFilename)
	end
	PaintLeader(row, info, settings)
	FillAction(row, entry, blocker)
	local covered = entry.dimmed
	row.cover:SetShown(covered)
	row.cover.label:SetText(covered and (entry.stateText or ''):upper() or '')
	for _, column in pairs(row.columns) do column:SetAlpha(entry.dimmed and ALPHA.dimmed or 1) end
	PaintRowEdge(row)
end

local function DropRowsForLayout(settings)
	if rowsCompact == settings.compact then return end
	for _, row in ipairs(rows) do
		row.entry = nil
		row:Hide()
	end
	wipe(rows)
	rowsCompact = settings.compact
end

local function PopulateRows(parent, blocker, settings)
	DropRowsForLayout(settings)
	local layout = RowLayout()
	local step = layout.height + ROW.pad
	local scroll = finder.scroll
	local maxScroll = math.max(0, Pixel.Scale(#entries * step) - scroll:GetHeight())
	if scroll:GetVerticalScroll() > maxScroll then scroll:SetVerticalScroll(maxScroll) end
	local first = math.floor(scroll:GetVerticalScroll() / Pixel.Scale(step)) + 1
	local count = math.ceil((FRAME.height - finder.bodyTop - FRAME.listTop - FRAME.listBottom) / step) + 1
	finder.firstRow, finder.rowBlocker = first, blocker
	wipe(rowByID)
	for slot = 1, count do
		local index = first + slot - 1
		local entry, row = entries[index], rows[slot]
		if entry then
			if not row then
				row = CreateRow(parent, layout)
				rows[slot] = row
			end
			row:SetPoint('TOPLEFT', 0, -Pixel.Scale((index - 1) * step))
			rowByID[entry.id] = row
			FillRow(row, entry, blocker, settings)
			Look.Row(row, index)
			row:Show()
		elseif row then
			row.entry = nil
			row:Hide()
		end
	end
	parent:SetHeight(math.max(1, Pixel.Scale(#entries * step)))
end

local function OnListScroll()
	local step = Pixel.Scale(RowLayout().height + ROW.pad)
	if math.floor(finder.scroll:GetVerticalScroll() / step) + 1 == finder.firstRow then return end
	PopulateRows(finder.child, finder.rowBlocker, Settings())
end

local function RoleEnter(button)
	GameTooltip:SetOwner(button, 'ANCHOR_TOP')
	GameTooltip:SetText('Sign up as ' .. ROLE_NAMES[button.role])
	GameTooltip:Show()
end

local function RoleClick(button)
	ToggleRole(button.role)
end

local function RoleButton(parent, role)
	local button = CreateFrame('Button', nil, parent, 'BackdropTemplate')
	button:SetSize(Pixel.Scale(ROW.role), Pixel.Scale(ROW.role))
	Skin.PaintPanelBackdrop(button)
	button.icon = button:CreateTexture(nil, 'ARTWORK')
	button.icon:SetSize(Pixel.Scale(ROW.roleIcon), Pixel.Scale(ROW.roleIcon))
	button.icon:SetPoint('CENTER')
	button.icon:SetAtlas(ROLE_ATLAS[role])
	button.role = role
	button:SetScript('OnClick', RoleClick)
	button:SetScript('OnEnter', RoleEnter)
	button:SetScript('OnLeave', GameTooltip_Hide)
	return button
end

local function PaintRoles(available, chosen)
	for _, button in ipairs(finder.roleButtons) do
		local role = button.role
		local usable = available[role] == true
		button:SetEnabled(usable)
		button:SetAlpha(usable and 1 or ALPHA.dimmed)
		button.icon:SetDesaturated(not chosen[role])
		button.icon:SetAlpha(chosen[role] and 1 or ALPHA.dimmed)
	end
end

local function EmptyMessage()
	if searching then return 'Searching...' end
	if searchFailed then return LFG_LIST_SEARCH_FAILED end
	if not searched then return 'Press Search to look for groups.' end
	return 'No groups match your filters.'
end

RefreshContent = function()
	if not finder or not finder:IsShown() or not finder.main:IsShown() then return end
	local settings = Settings()
	local available = AvailableRoles()
	local chosen = ChosenRoles(available)
	PaintRoles(available, chosen)
	CollectEntries(chosen, resortPending)
	resortPending = false
	Strip.Paint(available)
	Bar.Paint()
	local blocker = SignUpBlocker(chosen)
	PopulateRows(finder.child, blocker, settings)
	Strip.PaintStart()
	local _, active = C_LFGList.GetNumApplications()
	finder.appText:SetText(('Apps: %d/%d'):format(active, MAX_APPLICATIONS))
	finder.emptyText:SetShown(#entries == 0)
	finder.emptyText:SetText(EmptyMessage())
	if openPanel then openPanel:Refresh() end
end

local QueueRefresh = BUI.Dispatcher.New(function() RefreshContent() end)

local function UpdateDirty()
	if not finder:IsShown() then return end
	local settings = Settings()
	local chosen = ChosenRoles(AvailableRoles())
	local blocker = SignUpBlocker(chosen)
	local _, classFile = UnitClass('player')
	local roles = GroupRoles()
	for resultID in pairs(dirtyIDs) do
		local row = rowByID[resultID]
		local entry = row and ReadEntry(resultID)
		if entry then
			JudgeEntry(entry, chosen, classFile, roles)
			FillRow(row, entry, blocker, settings)
		end
	end
	wipe(dirtyIDs)
end

local QueueDirty = BUI.Dispatcher.New(UpdateDirty)

local function OnLiveEvent(event, resultID)
	local entry = resultID and entryByID[resultID]
	if event == 'LFG_LIST_SEARCH_RESULT_UPDATED' then
		if not entry then return end
		entry.dirty = true
		dirtyIDs[resultID] = true
		QueueDirty()
		return
	end
	if event == 'LFG_LIST_SEARCH_RESULTS_RECEIVED' then
		searching, searched, resortPending = false, true, true
		wipe(entryByID)
	elseif event == 'LFG_LIST_SEARCH_FAILED' then
		searching, searchFailed = false, true
	elseif event == 'LFG_LIST_APPLICATION_STATUS_UPDATED' and entry then
		entry.dirty = true
	elseif event == 'PLAYER_ROLES_ASSIGNED' and not Settings().groupFit then
		return
	end
	QueueRefresh()
end

local function ApplyFilters()
	resortPending = true
	RefreshContent()
	finder.scroll:SetVerticalScroll(0)
end

local function FilterChanged()
	SaveFilter()
	if Loosened() then
		Search()
		finder.scroll:SetVerticalScroll(0)
		return
	end
	ApplyFilters()
end

local function ServersSummary()
	local realms = Realms()
	local parts = {}
	if REGIONS.split and next(realms.hiddenRegions) then
		local shown, hidden = {}, {}
		for _, region in ipairs(REGIONS) do
			local list = realms.hiddenRegions[region.key] and hidden or shown
			list[#list + 1] = region.label
		end
		parts[1] = #hidden < #shown and (table.concat(hidden, ', ') .. ' off') or (table.concat(shown, ', ') .. ' only')
	end
	local hidden, flagged = CountKeys(realms.hidden), CountKeys(realms.flagged)
	if hidden > 0 then parts[#parts + 1] = hidden .. ' hidden' end
	if flagged > 0 then parts[#parts + 1] = flagged .. ' flagged' end
	return #parts > 0 and table.concat(parts, ' · ') or 'All shown'
end

function Panel.LinkEnter(link)
	link.text:SetTextColor(unpack(Skin.HoverColor()))
end

function Panel.LinkLeave(link)
	Painter.Text(link.text, 'skinLabel')
end

function Panel.LinkButton(parent, label, onClick)
	local link = CreateFrame('Button', nil, parent)
	link.text = Text(link, 10, 'skinLabel', 'RIGHT')
	link.text:SetPoint('RIGHT')
	link.text:SetText(label)
	link:SetSize(link.text:GetUnboundedStringWidth(), Pixel.Scale(POP.header))
	link:SetScript('OnClick', onClick)
	link:SetScript('OnEnter', Panel.LinkEnter)
	link:SetScript('OnLeave', Panel.LinkLeave)
	return link
end

function Panel.Header(parent, text, x, y)
	local label = Text(parent, 10, 'skinLabel')
	label:SetPoint('LEFT', parent, 'TOPLEFT', Pixel.Scale(x), Pixel.Scale(-(y + POP.headerMid)))
	label:SetText(text:upper())
	return label
end

function Panel.Title(parent, text, x, y)
	local label = Text(parent, 11, 'skinLabel')
	label:SetPoint('LEFT', parent, 'TOPLEFT', Pixel.Scale(x), Pixel.Scale(-(y + POP.headerMid)))
	label:SetText(text)
	return label
end

function Panel.CheckEnter(check)
	check.lit:Show()
end

function Panel.CheckLeave(check)
	check.lit:Hide()
end

function Panel.CheckRow(parent, width, onClick, icon)
	local check = CreateFrame('Button', nil, parent)
	check:SetSize(Pixel.Scale(width), Pixel.Scale(POP.checkRow))
	check.lit = check:CreateTexture(nil, 'BACKGROUND')
	check.lit:SetAllPoints()
	check.lit:SetColorTexture(1, 1, 1, ALPHA.lit)
	check.lit:Hide()

	check.tick = check:CreateTexture(nil, 'OVERLAY')
	BUILib.Widget.SetGlyph(check.tick, BUILib.GetLibMedia('check'))
	check.tick:SetSize(Pixel.Scale(POP.tickSize), Pixel.Scale(POP.tickSize))
	check.tick:SetPoint('RIGHT', Pixel.Scale(-POP.rowInset), 0)
	check.tick:SetVertexColor(Look.Lifted())

	check.text = Text(check, 11, 'skinText')
	if icon then
		check.icon = check:CreateTexture(nil, 'ARTWORK')
		check.icon:SetSize(Pixel.Scale(POP.checkIcon), Pixel.Scale(POP.checkIcon))
		check.icon:SetPoint('LEFT', Pixel.Scale(POP.rowInset), 0)
		check.icon:SetTexture(icon)
		Skin.SquareIcon(check, check.icon, 1)
		check.text:SetPoint('LEFT', check.icon, 'RIGHT', Pixel.Scale(POP.textGap), 0)
	else
		check.text:SetPoint('LEFT', Pixel.Scale(POP.rowInset), 0)
	end
	check.text:SetPoint('RIGHT', check.tick, 'LEFT', -Pixel.Scale(POP.textGap), 0)
	check:SetScript('OnClick', onClick)
	check:SetScript('OnEnter', Panel.CheckEnter)
	check:SetScript('OnLeave', Panel.CheckLeave)
	return check
end

function Panel.SetChecked(check, checked)
	check.tick:SetShown(checked)
	Painter.Text(check.text, checked and 'skinTitle' or 'skinText')
end

function Panel.RequireOn(item)
	if item.own then return Settings()[item.key] == true end
	return advanced[item.key] == true
end

function Panel.RequireSummary()
	local names = {}
	for _, item in ipairs(REQUIRE) do
		if Panel.RequireOn(item) then names[#names + 1] = item.label end
	end
	if #names == 0 then return ANY end
	if #names == 1 then return names[1] end
	return ('%d selected'):format(#names)
end

function Panel.ToggleRequire(check)
	local item = check.item
	if item.own then
		local settings = Settings()
		settings[item.key] = not settings[item.key]
		ApplyFilters()
		return
	end
	advanced[item.key] = not advanced[item.key]
	FilterChanged()
end

function Panel.CompOn(button)
	return Settings()[button.item.field] == button.item.key
end

function Panel.ToggleComp(button)
	Settings()[button.item.field] = button.item.key
	ApplyFilters()
end

function Panel.BuildComp(kind)
	local width = 180
	local inner = width - POP.pad * 2
	local pop = Panel.Popover(kind, width, 'TOPLEFT', 'BOTTOMLEFT', 0, -POP.gap)
	Panel.Title(pop, 'Damage type', POP.pad + POP.rowInset, POP.pad)
	local damage, y = Panel.ChecksFor(pop, Comp.damageChoices, inner, POP.pad, POP.pad + POP.header, Panel.ToggleComp)
	y = y + POP.section
	Panel.Title(pop, 'Damage dealers', POP.pad + POP.rowInset, y)
	local reach
	reach, y = Panel.ChecksFor(pop, Comp.reachChoices, inner, POP.pad, y + POP.header, Panel.ToggleComp)
	for _, check in ipairs(reach) do damage[#damage + 1] = check end
	pop.checks, pop.isOn = damage, Panel.CompOn
	pop:SetHeight(Pixel.Scale(y + POP.pad))
	pop.Refresh = Panel.RefreshChecks
	return pop
end

function Panel.ToggleChoice(control)
	local key = control.item.key
	if advanced[key] and CountOn(control.items) == 1 then return end
	advanced[key] = not advanced[key]
	FilterChanged()
end

function Panel.DungeonChecked(groupID)
	return pickedDungeons[groupID] == true or (not dungeonsCleared and next(pickedDungeons) == nil)
end

function Panel.ToggleDungeon(control)
	if next(pickedDungeons) == nil and not dungeonsCleared then
		for _, list in ipairs(DungeonGroups()) do
			for _, group in ipairs(list) do pickedDungeons[group.groupID] = true end
		end
	end
	ToggleInSet(pickedDungeons, control.groupID)
	dungeonsCleared = next(pickedDungeons) == nil
	FilterChanged()
end

function Panel.ResetDungeons(cleared)
	wipe(pickedDungeons)
	dungeonsCleared = cleared
	FilterChanged()
end

function Panel.AllDungeons()
	Panel.ResetDungeons(false)
end

function Panel.NoDungeons()
	Panel.ResetDungeons(true)
end

function Panel.ChecksFor(parent, items, width, x, y, onClick)
	local checks = {}
	for index, item in ipairs(items) do
		local check = Panel.CheckRow(parent, width, onClick, item.texture)
		check.item, check.items, check.groupID = item, items, item.groupID
		check.text:SetText(item.label)
		check:SetPoint('TOPLEFT', Pixel.Scale(x), Pixel.Scale(-(y + (index - 1) * POP.checkRow)))
		checks[index] = check
	end
	return checks, y + #items * POP.checkRow
end

function Panel.PaintRequire(checks, available)
	for _, check in ipairs(checks) do
		local role = check.item.role
		local usable = not role or available[role] == true
		check:SetEnabled(usable)
		check:SetAlpha(usable and 1 or ALPHA.dimmed)
		Panel.SetChecked(check, Panel.RequireOn(check.item))
	end
end

function Panel.PaintDungeons(checks)
	for _, check in ipairs(checks) do Panel.SetChecked(check, Panel.DungeonChecked(check.groupID)) end
end

function Panel.FilterOn(button)
	return advanced[button.item.key] == true
end

function Panel.RegionOn(button)
	return not Realms().hiddenRegions[button.item.key]
end

function Panel.ToggleRegion(control)
	local hidden, key = Realms().hiddenRegions, control.item.key
	if not hidden[key] then
		local shown = 0
		for _, region in ipairs(REGIONS) do
			if not hidden[region.key] then shown = shown + 1 end
		end
		if shown == 1 then return end
	end
	ToggleInSet(hidden, key)
	RealmsChanged(true)
end

function Panel.ToggleTip(button)
	local item = button.item
	GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
	GameTooltip:SetText(item.label .. ' servers')
	GameTooltip:AddLine(item.tip, Painter.Color('skinLabel'))
	GameTooltip:Show()
end

function Panel.PaintToggle(button)
	local on = button.isOn(button)
	button.lit:SetShown(on)
	local edge = button:IsMouseOver() and Skin.HoverColor() or PALETTE.edge
	Pixel.SetBorderColor(button, edge[1], edge[2], edge[3], edge[4])
	Painter.Text(button.label, on and 'skinTitle' or 'skinLabel')
end

function Panel.Toggle(parent, width, height, item, items, isOn, onClick)
	local button = Skin.SmallButton(parent, width, height, item.label)
	button.item, button.items, button.isOn = item, items, isOn
	button.lit = button:CreateTexture(nil, 'BACKGROUND', nil, 1)
	button.lit:SetPoint('TOPLEFT', Pixel.PixelSize(1), -Pixel.PixelSize(1))
	button.lit:SetPoint('BOTTOMRIGHT', -Pixel.PixelSize(1), Pixel.PixelSize(1))
	Skin.SelectedTexture(button.lit, ALPHA.lit)
	button:SetScript('OnClick', onClick)
	button:HookScript('OnEnter', Panel.PaintToggle)
	button:HookScript('OnLeave', Panel.PaintToggle)
	if item.tip then
		button:HookScript('OnEnter', Panel.ToggleTip)
		button:HookScript('OnLeave', GameTooltip_Hide)
	end
	return button
end

function Panel.MinimumRating()
	return advanced.minimumRating
end

function Panel.RatingTyped(rating)
	advanced.minimumRating = rating
	SaveFilter()
	ApplyFilters()
end

function Panel.RatingEntered()
	if Loosened() then Search() end
end

function Panel.NumberTyped(box, userInput)
	if userInput then box.onChange(tonumber(box:GetText()) or 0) end
end

function Panel.NumberEntered(box)
	box:ClearFocus()
	if box.onEnter then box.onEnter() end
end

function Panel.NumberBox(parent, width, getValue, onChange, onEnter)
	local box = CreateFrame('EditBox', nil, parent, 'BackdropTemplate')
	box:SetSize(Pixel.Scale(width), Pixel.Scale(BUTTON_H))
	Skin.PaintBackdrop(box, PALETTE.card)
	Pixel.ApplyFont(box, 12, FONT, '')
	Painter.Text(box, 'skinTitle')
	box:SetJustifyH('CENTER')
	box:SetNumeric(true)
	box:SetMaxLetters(POP.ratingDigits)
	box:SetAutoFocus(false)
	box.getValue, box.onChange, box.onEnter = getValue, onChange, onEnter
	box:SetScript('OnTextChanged', Panel.NumberTyped)
	box:SetScript('OnEnterPressed', Panel.NumberEntered)
	box:SetScript('OnEscapePressed', box.ClearFocus)
	box:SetScript('OnEditFocusGained', Panel.NumberFocused)
	box:SetScript('OnEditFocusLost', Panel.PaintNumber)
	box.hint = Text(box, 11, 'skinLabel', 'CENTER')
	box.hint:SetPoint('CENTER')
	box.hint:SetText(ANY)
	return box
end

function Panel.NumberFocused(box)
	box.hint:Hide()
end

function Panel.PaintNumber(box)
	if box:HasFocus() then return end
	local value = box.getValue()
	box:SetText(value > 0 and tostring(value) or '')
	box.hint:SetShown(value == 0)
end

function Panel.HideServer(button)
	ToggleHidden(button.realm)
end

function Panel.FlagServer(button)
	ToggleFlagged(button.realm)
end

function Panel.ServerRow(holder)
	local row = CreateFrame('Frame', nil, holder.list)
	row:SetHeight(Pixel.Scale(POP.serverRow))
	row.flag = Skin.SmallButton(row, POP.flagW, POP.flagH, 'Flag')
	row.flag:SetPoint('RIGHT', Pixel.Scale(-2), 0)
	row.flag:SetScript('OnClick', Panel.FlagServer)
	row.eye = CreateFrame('Button', nil, row)
	row.eye:SetSize(Pixel.Scale(POP.eye), Pixel.Scale(POP.eye))
	row.eye:SetPoint('RIGHT', row.flag, 'LEFT', Pixel.Scale(-POP.textGap), 0)
	row.eye:SetScript('OnClick', Panel.HideServer)
	row.eye.icon = row.eye:CreateTexture(nil, 'ARTWORK')
	row.eye.icon:SetAllPoints()
	row.count = Text(row, 10, 'skinLabel', 'RIGHT')
	row.count:SetPoint('RIGHT', row.eye, 'LEFT', Pixel.Scale(-POP.textGap), 0)
	row.name = Text(row, 11, 'skinText')
	row.name:SetPoint('LEFT', Pixel.Scale(4), 0)
	row.name:SetPoint('RIGHT', row.count, 'LEFT', Pixel.Scale(-POP.textGap), 0)
	return row
end

function Panel.FillServerRow(holder, index, realm, count)
	local row = holder.rows[index] or Panel.ServerRow(holder)
	holder.rows[index] = row
	row:SetPoint('TOPLEFT', 0, -Pixel.Scale(holder.rowTop + (index - 1) * POP.serverRow))
	row:SetPoint('RIGHT')
	local realms = Realms()
	local hidden = realms.hidden[realm] == true
	row.eye.realm, row.flag.realm = realm, realm
	row.name:SetText(RealmText(realm))
	Painter.Text(row.name, hidden and 'skinLabel' or 'skinText')
	local noun = count == 1 and holder.noun or holder.noun .. 's'
	row.count:SetText(count and (count .. ' ' .. noun) or holder.absent)
	BUILib.Widget.SetGlyph(row.eye.icon, BUILib.GetLibMedia(hidden and 'hide' or 'eye'))
	Painter.Tint(row.eye.icon, hidden and 'skinLabel' or 'skinText')
	row.flag.label:SetText(realms.flagged[realm] and 'Unflag' or 'Flag')
	row:Show()
end

function Panel.MatchesQuery(query, realm)
	return not query or query == '' or realm:lower():find(query, 1, true) ~= nil
end

function Panel.FillServers(holder)
	wipe(inSearch)
	wipe(notInSearch)
	local counts = holder.counts
	for realm in pairs(counts) do
		if Panel.MatchesQuery(holder.query, realm) then inSearch[#inSearch + 1] = realm end
	end
	for realm in pairs(Realms().hidden) do
		if not counts[realm] and Panel.MatchesQuery(holder.query, realm) then notInSearch[#notInSearch + 1] = realm end
	end
	table.sort(inSearch)
	table.sort(notInSearch)
	for index, realm in ipairs(inSearch) do Panel.FillServerRow(holder, index, realm, counts[realm]) end
	for index, realm in ipairs(notInSearch) do Panel.FillServerRow(holder, #inSearch + index, realm, nil) end
	local shown = #inSearch + #notInSearch
	for index = shown + 1, #holder.rows do holder.rows[index]:Hide() end
	holder.emptyText:SetShown(shown == 0)
	holder.emptyText:SetText(next(counts) and 'No servers match.' or holder.empty)
	return shown
end

function Panel.ToggleLanguage(check)
	local enabled = C_LFGList.GetLanguageSearchFilter()
	enabled[check.language] = not enabled[check.language]
	C_LFGList.SaveLanguageSearchFilter(enabled)
	Search()
end

function Panel.Languages(holder, parent, width)
	local defaults = C_LFGList.GetDefaultLanguageSearchFilter()
	local available = C_LFGList.GetAvailableLanguageSearchFilter()
	local changeable = false
	for _, language in ipairs(available) do changeable = changeable or not defaults[language] end
	if not changeable then return end
	holder.languages = {}
	holder.languageWidth = (width - POP.languageGap) / 2
	for index, language in ipairs(available) do
		local check = Panel.CheckRow(parent, holder.languageWidth, Panel.ToggleLanguage)
		check.language, check.locked = language, defaults[language] == true
		check.text:SetText(_G['LFG_LIST_LANGUAGE_' .. language:upper()])
		check:SetEnabled(not check.locked)
		holder.languages[index] = check
	end
end

function Panel.PlaceLanguages(holder)
	for index, check in ipairs(holder.languages) do
		local column, line = (index - 1) % 2, math.floor((index - 1) / 2)
		check:SetPoint('TOPLEFT', Pixel.Scale(column * (holder.languageWidth + POP.languageGap)), Pixel.Scale(-line * POP.checkRow))
	end
end

function Panel.PaintLanguages(holder)
	if not holder.languages then return end
	local enabled = C_LFGList.GetLanguageSearchFilter()
	for _, check in ipairs(holder.languages) do
		Panel.SetChecked(check, check.locked or enabled[check.language] == true)
		check:SetAlpha(check.locked and ALPHA.dimmed or 1)
	end
end

function Panel.Popover(kind, width, point, relativePoint, offsetX, offsetY)
	local pop = CreateFrame('Frame', nil, finder, 'BackdropTemplate')
	pop:SetWidth(Pixel.Scale(width))
	pop:SetFrameLevel(finder:GetFrameLevel() + LEVEL.popover)
	Skin.PaintBackdrop(pop, PALETTE.panel)
	pop:EnableMouse(true)
	pop:Hide()
	pop.point, pop.relativePoint, pop.offsetX, pop.offsetY = point, relativePoint, offsetX, offsetY
	panels[kind] = pop
	return pop
end

function Panel.RefreshOther(pop)
	Panel.PaintDungeons(pop.checks)
end

function Panel.BuildOther()
	local others = DungeonGroups()[2]
	local width = POP.pad * 2 + POP.dungeonW * 2 + POP.dungeonGap
	local pop = Panel.Popover('other', width, 'TOPRIGHT', 'BOTTOMRIGHT', 0, -POP.gap)
	Panel.Title(pop, 'Other dungeons', POP.pad + POP.rowInset, POP.pad)
	local y = POP.pad + POP.header
	pop.checks = {}
	for index, group in ipairs(others) do
		local check = Panel.CheckRow(pop, POP.dungeonW, Panel.ToggleDungeon, group.texture)
		check.groupID = group.groupID
		check.text:SetText(group.label)
		local column, line = (index - 1) % 2, math.floor((index - 1) / 2)
		check:SetPoint('TOPLEFT', Pixel.Scale(POP.pad + column * (POP.dungeonW + POP.dungeonGap)), Pixel.Scale(-(y + line * POP.checkRow)))
		pop.checks[index] = check
	end
	pop:SetHeight(Pixel.Scale(y + math.ceil(#others / 2) * POP.checkRow + POP.pad))
	pop.Refresh = Panel.RefreshOther
	return pop
end

Panel.SERVER_LISTS = {}

function Panel.Notify()
	if Panel.onRealmsChanged then Panel.onRealmsChanged() end
end

function Panel.RefreshServersPopover(pop)
	local shown = Panel.FillServers(pop)
	pop.list:SetHeight(math.max(1, Pixel.Scale(shown * POP.serverRow)))
end

function Panel.BuildServers(kind)
	local list = Panel.SERVER_LISTS[kind]
	local pop = Panel.Popover(kind, POP.serversW, 'BOTTOMLEFT', 'BOTTOMRIGHT', POP.gap, 0)
	pop.counts, pop.noun, pop.absent, pop.empty = list.counts, list.noun, list.absent, list.empty
	local inner = POP.serversW - POP.pad * 2
	pop.search = Skin.CreateSearchBox(pop, inner, function(text)
		pop.query = text
		Panel.RefreshServersPopover(pop)
	end)
	pop.search:SetPoint('TOPLEFT', Pixel.Scale(POP.pad), Pixel.Scale(-POP.pad))
	local y = POP.pad + BUTTON_H + POP.section
	Panel.Header(pop, list.header, POP.pad, y)
	y = y + POP.header
	local area = CreateFrame('Frame', nil, pop)
	area:SetPoint('TOPLEFT', Pixel.Scale(POP.pad), Pixel.Scale(-y))
	area:SetSize(Pixel.Scale(inner), Pixel.Scale(POP.serversListH))
	pop.scroll, pop.list = Skin.CreateScrollArea(area, POP.serverRow, 0)
	pop.emptyText = Skin.CreateEmptyText(pop, area)
	pop.rows, pop.rowTop = {}, 0
	y = y + POP.serversListH + POP.section
	pop:SetHeight(Pixel.Scale(y + POP.pad))
	pop.Refresh = Panel.RefreshServersPopover
	return pop
end

function Panel.PaintServerTab(tab)
	local on = tab.pop.current == tab
	tab.page:SetShown(on)
	tab.line:SetShown(on)
	Painter.Text(tab.text, on and 'skinTitle' or 'skinLabel')
end

function Panel.PickServerTab(tab)
	tab.pop.current = tab
	for _, other in ipairs(tab.pop.tabs) do Panel.PaintServerTab(other) end
end

function Panel.ServerTab(pop, label, page)
	local tab = CreateFrame('Button', nil, pop)
	tab.text = Text(tab, 11, 'skinLabel')
	tab.text:SetPoint('CENTER')
	tab.text:SetText(label)
	tab:SetSize(tab.text:GetUnboundedStringWidth() + Pixel.Scale(POP.tabPad * 2), Pixel.Scale(POP.tabH))
	tab.line = tab:CreateTexture(nil, 'ARTWORK')
	tab.line:SetPoint('BOTTOMLEFT')
	tab.line:SetPoint('BOTTOMRIGHT')
	tab.line:SetHeight(Pixel.PixelSize(2))
	tab.line:SetColorTexture(BUILib.Theme.GetAccent())
	tab.pop, tab.page = pop, page
	tab:SetScript('OnClick', Panel.PickServerTab)

	local previous = pop.tabs[#pop.tabs]
	if previous then
		tab:SetPoint('LEFT', previous, 'RIGHT', Pixel.Scale(POP.tabGap), 0)
	else
		tab:SetPoint('TOPLEFT', Pixel.Scale(POP.pad), Pixel.Scale(-POP.pad))
	end
	page:SetPoint('TOPLEFT', Pixel.Scale(POP.pad), Pixel.Scale(-(POP.pad + POP.tabH + POP.section)))
	page:SetPoint('BOTTOMRIGHT', Pixel.Scale(-POP.pad), Pixel.Scale(POP.pad))
	pop.tabs[#pop.tabs + 1] = tab
	pop.current = tab
end

function Panel.ServerName(text)
	local wanted = text:gsub('%s', ''):lower()
	local realms = Realms()
	for _, known in ipairs({ searchRealms, realms.hidden, realms.flagged }) do
		for realm in pairs(known) do
			if realm:lower() == wanted then return realm end
		end
	end
	for _, region in ipairs(REGIONS) do
		for _, realm in ipairs(region.realms or {}) do
			local name = realm:gsub('%s', '')
			if name:lower() == wanted then return name end
		end
	end
	return (text:gsub('(%a)([%w\']*)', function(first, rest) return first:upper() .. rest end):gsub('%s', ''))
end

function Panel.Suggestions(query)
	local realms, found, seen = Realms(), {}, {}
	local function Consider(realm)
		if seen[realm] or realms.hidden[realm] or realms.flagged[realm] or not realm:lower():find(query, 1, true) then return end
		seen[realm] = true
		found[#found + 1] = realm
	end
	for realm in pairs(searchRealms) do Consider(realm) end
	for _, region in ipairs(REGIONS) do
		for _, realm in ipairs(region.realms or {}) do Consider((realm:gsub('%s', ''))) end
	end
	table.sort(found)
	for index = #found, POP.suggestions + 1, -1 do found[index] = nil end
	return found
end

function Panel.HiddenRow(page)
	local row = CreateFrame('Button', nil, page.list)
	row:SetHeight(Pixel.Scale(POP.serverRow))
	row.drop = CreateFrame('Button', nil, row)
	row.drop:SetSize(Pixel.Scale(POP.eye), Pixel.Scale(POP.eye))
	row.drop:SetPoint('RIGHT', Pixel.Scale(-2), 0)
	row.drop.icon = row.drop:CreateTexture(nil, 'ARTWORK')
	row.drop.icon:SetAllPoints()
	BUILib.Widget.SetGlyph(row.drop.icon, BUILib.GetLibMedia('x'))
	Painter.Tint(row.drop.icon, 'skinLabel')
	row.drop:SetScript('OnClick', Panel.DropServer)
	row.state = Skin.SmallButton(row, POP.stateW, POP.flagH, '')
	row.state:SetPoint('RIGHT', row.drop, 'LEFT', Pixel.Scale(-POP.textGap), 0)
	row.state:SetScript('OnClick', Panel.SwitchServer)
	row.name = Text(row, 11, 'skinText')
	row.name:SetPoint('LEFT', Pixel.Scale(4), 0)
	row.name:SetPoint('RIGHT', row.state, 'LEFT', Pixel.Scale(-POP.textGap), 0)
	row:SetScript('OnClick', Panel.AddSuggested)
	return row
end

function Panel.FillHiddenRow(page, index, realm, suggestion)
	local row = page.rows[index] or Panel.HiddenRow(page)
	page.rows[index] = row
	row:SetPoint('TOPLEFT', 0, -Pixel.Scale((index - 1) * POP.serverRow))
	row:SetPoint('RIGHT')
	row.realm, row.page, row.suggestion = realm, page, suggestion
	row.drop.realm, row.state.realm = realm, realm
	row.name:SetText(suggestion and ('+  ' .. realm) or RealmText(realm))
	Painter.Text(row.name, suggestion and 'skinLabel' or 'skinText')
	row.state.label:SetText(Realms().flagged[realm] and 'Flagged' or 'Hidden')
	row.state:SetShown(not suggestion)
	row.drop:SetShown(not suggestion)
	row:Show()
end

function Panel.RefreshHidden(page)
	local typed = page.box.editBox:GetText()
	local query = typed:gsub('%s', ''):lower()
	local names = {}
	if query ~= '' then
		names = Panel.Suggestions(query)
		local exact, realms = Panel.ServerName(typed), Realms()
		local listed = realms.hidden[exact] or realms.flagged[exact]
		for _, realm in ipairs(names) do listed = listed or realm:lower() == query end
		if not listed then
			if #names >= POP.suggestions then names[#names] = nil end
			names[#names + 1] = exact
		end
	else
		local realms = Realms()
		for realm in pairs(realms.hidden) do names[#names + 1] = realm end
		for realm in pairs(realms.flagged) do
			if not realms.hidden[realm] then names[#names + 1] = realm end
		end
		table.sort(names)
	end
	page.suggesting = query ~= ''
	for index, realm in ipairs(names) do Panel.FillHiddenRow(page, index, realm, page.suggesting) end
	for index = #names + 1, #page.rows do page.rows[index]:Hide() end
	page.list:SetHeight(math.max(1, Pixel.Scale(#names * POP.serverRow)))
end

function Panel.HideTyped(realm, page)
	local realms = Realms()
	realms.hidden[realm], realms.flagged[realm] = true, nil
	page.box.editBox:SetText('')
	page.box.hint:Show()
	RealmsChanged(true)
end

function Panel.AddSuggested(row)
	if row.suggestion then Panel.HideTyped(row.realm, row.page) end
end

function Panel.AddFirst(editBox)
	local row = editBox.page.rows[1]
	if editBox.page.suggesting and row and row:IsShown() then Panel.HideTyped(row.realm, editBox.page) end
end

function Panel.SwitchServer(button)
	local realms, realm = Realms(), button.realm
	if realms.flagged[realm] then
		realms.flagged[realm], realms.hidden[realm] = nil, true
	else
		realms.hidden[realm], realms.flagged[realm] = nil, true
	end
	RealmsChanged(true)
end

function Panel.DropServer(button)
	local realms = Realms()
	realms.hidden[button.realm], realms.flagged[button.realm] = nil, nil
	RealmsChanged(true)
end

function Panel.HiddenPage(pop, width)
	local page = CreateFrame('Frame', nil, pop)
	page.box = Skin.CreateSearchBox(page, width, function() Panel.RefreshHidden(page) end)
	page.box:SetPoint('TOPLEFT')
	page.box.hint:SetText('Add a server to hide')
	page.box.editBox.page = page
	page.box.editBox:SetScript('OnEnterPressed', Panel.AddFirst)
	local area = CreateFrame('Frame', nil, page)
	area:SetPoint('TOPLEFT', 0, -Pixel.Scale(BUTTON_H + POP.section))
	area:SetPoint('BOTTOMRIGHT')
	page.scroll, page.list = Skin.CreateScrollArea(area, POP.serverRow, 0)
	page.rows = {}
	pop.hidden = page
	return page
end

function Panel.RefreshServerTabs(pop)
	for _, tab in ipairs(pop.tabs) do Panel.PaintServerTab(tab) end
	if pop.languagePage then Panel.PaintLanguages(pop.languagePage) end
	if pop.regionChecks then
		for _, check in ipairs(pop.regionChecks) do Panel.SetChecked(check, Panel.RegionOn(check)) end
	end
	Panel.RefreshHidden(pop.hidden)
end

function Panel.BuildServerTabs(kind)
	local inner = POP.serversW - POP.pad * 2
	local pop = Panel.Popover(kind, POP.serversW, 'BOTTOMLEFT', 'BOTTOMRIGHT', POP.gap, 0)
	pop.tabs = {}

	local languages = CreateFrame('Frame', nil, pop)
	Panel.Languages(languages, languages, inner)
	if languages.languages then
		Panel.PlaceLanguages(languages)
		Panel.ServerTab(pop, LANGUAGES_LABEL, languages)
		pop.languagePage = languages
	end
	if REGIONS.split then
		local regions = CreateFrame('Frame', nil, pop)
		pop.regionChecks = Panel.ChecksFor(regions, REGIONS, inner, 0, 0, Panel.ToggleRegion)
		Panel.ServerTab(pop, 'Regions', regions)
	end
	Panel.ServerTab(pop, 'Hidden servers', Panel.HiddenPage(pop, inner))

	local rule = Rule(pop)
	rule:SetHeight(Pixel.PixelSize(1))
	rule:SetPoint('TOPLEFT', Pixel.Scale(POP.pad), Pixel.Scale(-(POP.pad + POP.tabH)))
	rule:SetPoint('TOPRIGHT', Pixel.Scale(-POP.pad), Pixel.Scale(-(POP.pad + POP.tabH)))
	pop:SetHeight(Pixel.Scale(POP.pad * 2 + POP.tabH + POP.section + POP.pageH))
	pop.Refresh = Panel.RefreshServerTabs
	return pop
end

function Panel.RefreshColumns(pop)
	pop.list:SetOrder(Settings().columns)
end

function Panel.ResetColumns()
	local columns = Settings().columns
	for index, column in ipairs(COLUMNS) do columns[index] = column.key end
	panels.columns.list:SetOrder(columns)
	OnColumnsMoved()
end

function Panel.BuildColumns()
	local pop = Panel.Popover('columns', POP.columnsW, 'TOPLEFT', 'BOTTOMLEFT', 0, -POP.gap)
	Panel.Header(pop, 'Row layout', POP.pad, POP.pad)
	local reset = Panel.LinkButton(pop, RESET, Panel.ResetColumns)
	reset:SetPoint('RIGHT', pop, 'TOPRIGHT', Pixel.Scale(-POP.pad), Pixel.Scale(-(POP.pad + POP.headerMid)))
	local hint = Text(pop, 10, 'skinLabel')
	hint:SetPoint('TOPLEFT', Pixel.Scale(POP.pad), Pixel.Scale(-(POP.pad + POP.header)))
	hint:SetText('Drag to change the order across each row')
	local top = POP.pad + POP.header * 2
	pop.list = Skin.CreateOrderList(pop, {
		items = COLUMNS, order = Settings().columns, width = POP.columnsW - POP.pad * 2,
		rowHeight = POP.columnRow, gap = POP.columnGap, onChange = OnColumnsMoved,
	})
	pop.list:SetPoint('TOPLEFT', Pixel.Scale(POP.pad), Pixel.Scale(-top))
	pop:SetHeight(Pixel.Scale(top + POP.pad) + pop.list:GetHeight())
	pop.Refresh = Panel.RefreshColumns
	return pop
end

function Panel.RefreshRequire(pop)
	Panel.PaintRequire(pop.checks, AvailableRoles())
end

function Panel.BuildRequire()
	local width = FRAME.sideW - SIDE.pad * 2
	local pop = Panel.Popover('require', width, 'TOPLEFT', 'BOTTOMLEFT', 0, -POP.gap)
	Panel.Title(pop, LFG_LIST_REQUIRE, POP.pad + POP.rowInset, POP.pad)
	local top = POP.pad + POP.header
	pop.checks = Panel.ChecksFor(pop, REQUIRE, width - POP.pad * 2, POP.pad, top, Panel.ToggleRequire)
	pop:SetHeight(Pixel.Scale(top + #REQUIRE * POP.checkRow + POP.pad))
	pop.Refresh = Panel.RefreshRequire
	return pop
end

function Panel.RefreshChecks(pop)
	for _, check in ipairs(pop.checks) do Panel.SetChecked(check, pop.isOn(check)) end
end

function Panel.BuildChecks(kind, items, onClick, isOn, width, title)
	local pop = Panel.Popover(kind, width, 'TOPLEFT', 'BOTTOMLEFT', 0, -POP.gap)
	Panel.Title(pop, title, POP.pad + POP.rowInset, POP.pad)
	local top = POP.pad + POP.header
	pop.checks = Panel.ChecksFor(pop, items, width - POP.pad * 2, POP.pad, top, onClick)
	pop.isOn = isOn
	pop:SetHeight(Pixel.Scale(top + #items * POP.checkRow + POP.pad))
	pop.Refresh = Panel.RefreshChecks
	return pop
end

Panel.RATINGS = {
	{ key = 0, label = 'Any score' }, { key = 2500, label = '2500 or more' }, { key = 3000, label = '3000 or more' },
	{ key = 3500, label = '3500 or more' }, { key = 4000, label = '4000 or more' },
}

function Panel.RatingOn(check)
	return (advanced.minimumRating or 0) == check.item.key
end

function Panel.PickRating(check)
	Panel.RatingTyped(check.item.key)
	Panel.RatingEntered()
end

Panel.BUILDERS = {
	other = Panel.BuildOther, servers = Panel.BuildServerTabs, columns = Panel.BuildColumns, require = Panel.BuildRequire,
	comp = Panel.BuildComp,
	rating = function(kind) return Panel.BuildChecks(kind, Panel.RATINGS, Panel.PickRating, Panel.RatingOn, 180, 'Leader score') end,
	difficulty = function(kind) return Panel.BuildChecks(kind, DIFFICULTIES, Panel.ToggleChoice, Panel.FilterOn, 200, LFG_LIST_DIFFICULTY) end,
	playstyle = function(kind) return Panel.BuildChecks(kind, PLAYSTYLES, Panel.ToggleChoice, Panel.FilterOn, 200, GROUP_FINDER_FILTER_PLAYSTYLE) end,
}

local function HidePanel()
	if not openPanel then return end
	BUI.Events:Unregister('GLOBAL_MOUSE_DOWN', 'Skinning.PremadeGroups')
	openPanel:Hide()
	openPanel = nil
end

function Panel.OutsidePress()
	if openPanel:IsMouseOver() or openPanel.anchor:IsMouseOver() then return end
	HidePanel()
end

function Panel.OpenPanel(anchor)
	local pop = panels[anchor.kind] or Panel.BUILDERS[anchor.kind](anchor.kind)
	if pop == openPanel then
		HidePanel()
		return
	end
	HidePanel()
	pop.anchor = anchor
	pop:ClearAllPoints()
	if anchor.below then
		pop:SetPoint('TOPLEFT', anchor, 'BOTTOMLEFT', 0, -Pixel.Scale(POP.gap))
	else
		pop:SetPoint(pop.point, anchor, pop.relativePoint, Pixel.Scale(pop.offsetX), Pixel.Scale(pop.offsetY))
	end
	pop:Refresh()
	pop:Show()
	openPanel = pop
	BUI.Events:Register('GLOBAL_MOUSE_DOWN', 'Skinning.PremadeGroups', Panel.OutsidePress)
end

function Strip.DungeonOn(tile)
	return Panel.DungeonChecked(tile.groupID)
end

function Strip.PaintTile(tile)
	local on = tile.isOn(tile)
	tile.icon:SetDesaturated(not on)
	tile.icon:SetAlpha(on and 1 or ALPHA.tileOff)
	Painter.Text(tile.text, on and 'skinTitle' or 'skinLabel')
	local edge = PALETTE.edge
	if on then
		edge = Skin.SELECTED_COLOR
	elseif tile:IsMouseOver() then
		edge = Skin.HoverColor()
	end
	Pixel.SetBorderColor(tile, edge[1], edge[2], edge[3], edge[4])
end

function Strip.Tile(parent, group, width, isOn, onClick)
	local tile = CreateFrame('Button', nil, parent, 'BackdropTemplate')
	tile:SetSize(Pixel.Scale(width), Pixel.Scale(STRIP.tileH))
	Skin.PaintBackdrop(tile, PALETTE.card)
	tile.groupID, tile.isOn = group.groupID, isOn
	tile.icon = tile:CreateTexture(nil, 'ARTWORK')
	tile.icon:SetSize(Pixel.Scale(STRIP.tileIcon), Pixel.Scale(STRIP.tileIcon))
	tile.icon:SetPoint('LEFT', Pixel.Scale(STRIP.tileInset), 0)
	tile.icon:SetTexture(group.texture)
	Skin.SquareIcon(tile, tile.icon, 1)
	tile.text = Text(tile, 10, 'skinTitle')
	tile.text:SetPoint('LEFT', tile.icon, 'RIGHT', Pixel.Scale(STRIP.tileTextGap), 0)
	tile.text:SetPoint('RIGHT', Pixel.Scale(-STRIP.tileTextGap), 0)
	tile.text:SetWordWrap(true)
	tile.text:SetMaxLines(2)
	tile.text:SetText(group.label)
	tile.label = group.label
	tile:SetScript('OnClick', onClick)
	tile:SetScript('OnEnter', Strip.TileEnter)
	tile:SetScript('OnLeave', Strip.TileLeave)
	return tile
end

function Strip.TileEnter(tile)
	Strip.PaintTile(tile)
	GameTooltip:SetOwner(tile, 'ANCHOR_BOTTOM')
	GameTooltip:SetText(tile.label)
	GameTooltip:Show()
end

function Strip.TileLeave(tile)
	Strip.PaintTile(tile)
	GameTooltip:Hide()
end

function Strip.Links(view, y)
	local others = DungeonGroups()[2]
	local right = Pixel.Scale(-FRAME.edge)
	local function Place(link)
		link:SetPoint('RIGHT', view, 'TOPRIGHT', right, Pixel.Scale(-(y + POP.headerMid)))
		right = right - link:GetWidth() - Pixel.Scale(POP.linkGap)
	end
	if #others > 0 then
		local other = Panel.LinkButton(view, ('+%d other dungeons'):format(#others), Panel.OpenPanel)
		other.kind = 'other'
		Place(other)
	end
	Place(Panel.LinkButton(view, NONE, Panel.NoDungeons))
	Place(Panel.LinkButton(view, ALL, Panel.AllDungeons))
end

function Strip.Tiles(view, y)
	local season = DungeonGroups()[1]
	local width = (FRAME.width - FRAME.edge * 2 - STRIP.tileGap * (STRIP.perRow - 1)) / STRIP.perRow
	view.tiles = {}
	for index, group in ipairs(season) do
		local tile = Strip.Tile(view, group, width, Strip.DungeonOn, Panel.ToggleDungeon)
		local column, line = (index - 1) % STRIP.perRow, math.floor((index - 1) / STRIP.perRow)
		tile:SetPoint('TOPLEFT', Pixel.Scale(FRAME.edge + column * (width + STRIP.tileGap)), Pixel.Scale(-(y + line * (STRIP.tileH + STRIP.tileGap))))
		view.tiles[index] = tile
	end
	local lines = math.max(1, math.ceil(#season / STRIP.perRow))
	return y + lines * STRIP.tileH + (lines - 1) * STRIP.tileGap
end

function Strip.DropdownButton(parent, width, kind)
	local button = Skin.SmallButton(parent, width, BUTTON_H, '')
	button.label:ClearAllPoints()
	button.label:SetPoint('LEFT', Pixel.Scale(SIDE.pad), 0)
	button.label:SetPoint('RIGHT', Pixel.Scale(-SIDE.pad * 2), 0)
	button.label:SetJustifyH('LEFT')
	button.label:SetWordWrap(false)
	Skin.TipArrow(button)
	button.kind = kind
	button:SetScript('OnClick', Panel.OpenPanel)
	return button
end

function Strip.PlaceToggles(view, pool, items, perRow, height, y, isOn, onClick)
	local width = FRAME.sideW - SIDE.pad * 2
	local buttonW = (width - SIDE.toggleGap * (perRow - 1)) / perRow
	for index, item in ipairs(items) do
		local column, line = (index - 1) % perRow, math.floor((index - 1) / perRow)
		local button = pool[index]
		if not button then
			button = Panel.Toggle(view, buttonW, height, item, items, isOn, onClick)
			pool[index] = button
		end
		button.item, button.items = item, items
		button.label:SetText(item.label)
		button:SetSize(Pixel.Scale(buttonW), Pixel.Scale(height))
		button:ClearAllPoints()
		button:SetPoint('TOPLEFT', Pixel.Scale(SIDE.pad + column * (buttonW + SIDE.toggleGap)), Pixel.Scale(-(y + line * (height + SIDE.toggleGap))))
		button:Show()
	end
	for index = #items + 1, #pool do pool[index]:Hide() end
	local lines = math.ceil(#items / perRow)
	return y + lines * height + math.max(0, lines - 1) * SIDE.toggleGap
end

function Strip.ToggleGrid(view, items, perRow, height, y, isOn, onClick)
	local pool = {}
	y = Strip.PlaceToggles(view, pool, items, perRow, height, y, isOn, onClick)
	for _, button in ipairs(pool) do view.toggles[#view.toggles + 1] = button end
	return y
end

function Strip.Sidebar(view, top)
	local width = FRAME.sideW - SIDE.pad * 2
	local y = top + SIDE.pad
	Panel.Header(view, LFG_LIST_REQUIRE, SIDE.pad, y)
	view.requireButton = Strip.DropdownButton(view, width, 'require')
	view.requireButton:SetPoint('TOPLEFT', Pixel.Scale(SIDE.pad), Pixel.Scale(-(y + SIDE.header)))
	y = y + SIDE.header + BUTTON_H + SIDE.section
	Panel.Header(view, 'Comp', SIDE.pad, y)
	view.toggles = {}
	y = Strip.ToggleGrid(view, Comp.damageChoices, #Comp.damageChoices, SIDE.toggleH, y + SIDE.header, Panel.CompOn, Panel.ToggleComp) + SIDE.toggleGap
	y = Strip.ToggleGrid(view, Comp.reachChoices, #Comp.reachChoices, SIDE.toggleH, y, Panel.CompOn, Panel.ToggleComp) + SIDE.section
	Panel.Header(view, 'Min rating', SIDE.pad, y + BUTTON_H / 2 - POP.headerMid)
	view.ratingBox = Panel.NumberBox(view, SIDE.ratingW, Panel.MinimumRating, Panel.RatingTyped, Panel.RatingEntered)
	view.ratingBox:SetPoint('TOPRIGHT', view, 'TOPLEFT', Pixel.Scale(FRAME.sideW - SIDE.pad), Pixel.Scale(-y))
	y = y + BUTTON_H + SIDE.section
	Panel.Header(view, LFG_LIST_DIFFICULTY, SIDE.pad, y)
	y = Strip.ToggleGrid(view, DIFFICULTIES, #DIFFICULTIES, SIDE.toggleH, y + SIDE.header, Panel.FilterOn, Panel.ToggleChoice) + SIDE.section
	Panel.Header(view, GROUP_FINDER_FILTER_PLAYSTYLE, SIDE.pad, y)
	y = Strip.ToggleGrid(view, PLAYSTYLES, 2, SIDE.playstyleH, y + SIDE.header, Panel.FilterOn, Panel.ToggleChoice) + SIDE.section
	if REGIONS.split then
		Panel.Header(view, 'Region', SIDE.pad, y)
		Strip.ToggleGrid(view, REGIONS, 2, SIDE.toggleH, y + SIDE.header, Panel.RegionOn, Panel.ToggleRegion)
	end

	view.servers = Strip.ServersButton(view, 'servers')
	view.servers:SetPoint('BOTTOMLEFT', Pixel.Scale(SIDE.pad), Pixel.Scale(SIDE.pad))
end

function Strip.ServersButton(view, kind)
	local servers = Skin.SmallButton(view, FRAME.sideW - SIDE.pad * 2, SIDE.serversH, 'Servers')
	servers.label:ClearAllPoints()
	servers.label:SetPoint('LEFT', Pixel.Scale(SIDE.pad), 0)
	servers.kind = kind
	servers:SetScript('OnClick', Panel.OpenPanel)
	servers.value = Text(servers, 11, 'skinLabel', 'RIGHT')
	servers.value:SetPoint('LEFT', servers.label, 'RIGHT', Pixel.Scale(SIDE.pad), 0)
	servers.value:SetPoint('RIGHT', Pixel.Scale(-SIDE.pad), 0)
	return servers
end

function Strip.Paint(available)
	local view = finder.stripView
	view.count:SetText(('DUNGEONS · %d OF %d'):format(CheckedDungeons(), DungeonTotal()))
	for _, tile in ipairs(view.tiles) do Strip.PaintTile(tile) end
	view.requireButton.label:SetText(Panel.RequireSummary())
	for _, button in ipairs(view.toggles) do Panel.PaintToggle(button) end
	Panel.PaintNumber(view.ratingBox)
	view.servers.value:SetText(ServersSummary())
end

function Strip.Build(frame)
	local view = CreateFrame('Frame', nil, frame)
	view:SetAllPoints()
	frame.stripView = view
	local y = STRIP.top
	view.count = Panel.Header(view, '', FRAME.edge, y)
	Strip.Links(view, y)
	y = Strip.Tiles(view, y + STRIP.header) + STRIP.divider
	local divider = Rule(view)
	divider:SetHeight(Pixel.PixelSize(1))
	divider:SetPoint('TOPLEFT', Pixel.Scale(1), Pixel.Scale(-y))
	divider:SetPoint('TOPRIGHT', Pixel.Scale(-1), Pixel.Scale(-y))
	view.bodyTop = y + 1
	Strip.Sidebar(view, view.bodyTop)
	return view
end

local function SortLabel(sort)
	for _, item in ipairs(SORT_ITEMS) do
		if item.sort == sort then return item.label end
	end
end

local function OnSort(item)
	Settings().sort = item.sort
	ApplyFilters()
end

local function SearchBox()
	return LFGListFrame.SearchPanel.SearchBox
end

local function MirrorSearchText()
	if not searchBorrow then return end
	local box = SearchBox()
	local text = box:GetText()
	local focused = box:HasFocus()
	local known = not IsSecret(text)
	local empty = known and text == ''
	finder.searchText:SetText(text)
	finder.searchHint:SetShown(empty and not focused)
	finder.searchClear:SetShown(not empty)
	local edge = focused and Skin.SELECTED_COLOR or Look.ControlEdge()
	Pixel.SetBorderColor(finder.searchSlot, edge[1], edge[2], edge[3], edge[4])
	Strip.PlaceCaret(finder.searchCaret, box, focused)
end

local function FocusSearchBox()
	SearchBox():SetFocus()
end

local function ClearSearchBox()
	SearchBox().clearButton:Click()
end

local function BorrowSearchBox()
	local autoComplete = LFGListFrame.SearchPanel.AutoCompleteFrame
	searchBorrow = { strata = autoComplete:GetFrameStrata() }
	for index = 1, autoComplete:GetNumPoints() do searchBorrow[index] = { autoComplete:GetPoint(index) } end
	autoComplete:ClearAllPoints()
	autoComplete:SetPoint('TOPLEFT', finder.searchSlot, 'BOTTOMLEFT', 0, -Pixel.Scale(BAR.completeGap))
	autoComplete:SetPoint('TOPRIGHT', finder.searchSlot, 'BOTTOMRIGHT', 0, -Pixel.Scale(BAR.completeGap))
	autoComplete:SetIgnoreParentAlpha(true)
	autoComplete:SetFrameStrata(BAR.autoComplete)
	MirrorSearchText()
end

local function ReturnSearchBox()
	if not searchBorrow then return end
	local box, autoComplete = SearchBox(), LFGListFrame.SearchPanel.AutoCompleteFrame
	local saved = searchBorrow
	searchBorrow = nil
	if box:HasFocus() then box:ClearFocus() end
	autoComplete:ClearAllPoints()
	for _, point in ipairs(saved) do autoComplete:SetPoint(unpack(point)) end
	autoComplete:SetIgnoreParentAlpha(false)
	autoComplete:SetFrameStrata(saved.strata)
end

local function ApplyLook()
	if not finder then return end
	Pixel.SetScale(finder, Settings().scale)
	ApplyLayout()
end

local function OnBlizzardSearch()
	if not finder or not finder:IsShown() then return end
	Snapshot()
	searching, searchFailed = true, false
	QueueRefresh()
end

function Strip.GlyphEnter(button)
	button.glyph:SetVertexColor(unpack(Skin.HoverColor()))
	GameTooltip:SetOwner(button, 'ANCHOR_TOP')
	GameTooltip:SetText(button.tip)
	GameTooltip:Show()
end

function Strip.GlyphLeave(button)
	Painter.Tint(button.glyph, 'skinTitle')
	GameTooltip:Hide()
end

function Strip.GlyphButton(parent, glyph, tip, onClick)
	local button = Skin.SmallButton(parent, BUTTON_H, BUTTON_H, '')
	button.tip = tip
	button:SetScript('OnClick', onClick)
	button:HookScript('OnEnter', Strip.GlyphEnter)
	button:HookScript('OnLeave', Strip.GlyphLeave)
	button.glyph = button:CreateTexture(nil, 'ARTWORK')
	button.glyph:SetSize(Pixel.Scale(BAR.refreshGlyph), Pixel.Scale(BAR.refreshGlyph))
	button.glyph:SetPoint('CENTER')
	BUILib.Widget.SetGlyph(button.glyph, BUILib.GetLibMedia(glyph))
	Painter.Tint(button.glyph, 'skinTitle')
	return button
end

function Strip.Caret(parent, text, size)
	local caret = parent:CreateTexture(nil, 'OVERLAY')
	caret:SetSize(Pixel.Scale(1), Pixel.Scale(BAR.caretH))
	Painter.Fill(caret, 'skinTitle')
	caret.text = text
	caret.measure = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(caret.measure, size, FONT, '')
	caret.measure:Hide()
	caret.blink = caret:CreateAnimationGroup()
	caret.blink:SetLooping('REPEAT')
	for order, alpha in ipairs({ 0, 1 }) do
		local step = caret.blink:CreateAnimation('Alpha')
		step:SetFromAlpha(1 - alpha)
		step:SetToAlpha(alpha)
		step:SetDuration(0.01)
		step:SetStartDelay(BAR.blink)
		step:SetOrder(order)
	end
	caret:Hide()
	return caret
end

function Strip.PlaceCaret(caret, box, focused)
	local text = box:GetText()
	local plain = not IsSecret(text) and text or nil
	caret.blink:Stop()
	caret:SetShown(focused and plain ~= nil)
	if not caret:IsShown() then return end
	caret.measure:SetText(plain:sub(1, box:GetCursorPosition()))
	local offset = math.min(caret.measure:GetUnboundedStringWidth(), caret.text:GetWidth())
	caret:ClearAllPoints()
	caret:SetPoint('LEFT', caret.text, 'LEFT', offset, 0)
	caret.blink:Play()
end

function Strip.Cover(parent)
	local cover = CreateFrame('Frame', nil, parent)
	cover:SetPoint('TOPLEFT', Pixel.PixelSize(1), -Pixel.PixelSize(1))
	cover:SetPoint('BOTTOMRIGHT', -Pixel.PixelSize(1), Pixel.PixelSize(1))
	cover:SetFrameLevel(parent:GetFrameLevel() + ROW.coverLevel)
	local plate = cover:CreateTexture(nil, 'BACKGROUND')
	plate:SetAllPoints()
	Painter.Fill(plate, 'skinBackground')
	plate:SetAlpha(ALPHA.plate)
	cover.label = Text(cover, ROW.coverSize, 'skinTitle', 'CENTER')
	cover.label:SetPoint('CENTER')
	cover:Hide()
	return cover
end

local PortalOptions = {
	icons = function() return Settings().portals end,
	levels = function() return Settings().portalLevels end,
	settings = {
		{
			label = 'Show portals',
			get = function() return Settings().portals end,
			set = function(value)
				Settings().portals = value
				BUI.PortalManager.RefreshStrip()
			end,
		},
		{
			label = 'Best key on icons',
			get = function() return Settings().portalLevels end,
			set = function(value)
				Settings().portalLevels = value
				BUI.PortalManager.RefreshStrip()
			end,
		},
	},
}

local function SyncPortals()
	BUI.PortalManager.ShowStrip(finder, PortalOptions)
end

function Strip.Hold()
	finder.releasing = false
	finder:Show()
	Skin.SuppressBlizzardFrame(PVEFrame)
	SyncPortals()
end

function Strip.FinishRelease()
	if not finder.releasing then return end
	finder.releasing = false
	HidePanel()
	finder:Hide()
	BUI.PortalManager.HideStrip()
	Skin.RestoreBlizzardFrame(PVEFrame)
end

Strip.QueueRelease = BUI.Dispatcher.New(Strip.FinishRelease)

function Strip.Release(now)
	finder.releasing = true
	if now then
		Strip.FinishRelease()
	else
		Strip.QueueRelease()
	end
end

function Strip.ShowSearch(shown)
	for _, page in pairs(finder.pages) do page:Hide() end
	local beside = Beside()
	finder.searchShown = shown
	finder.stripView:SetShown(shown and not beside)
	finder.barView:SetShown(shown and beside)
	finder.main:SetShown(shown)
	finder.sideRule:SetShown(shown and not beside)
end

function Strip.PaintStart()
	local button = finder.startButton
	local listed = C_LFGList.HasActiveEntryInfo()
	button.blocker = not listed and not LFGListUtil_IsAppEmpowered() and LFG_LIST_NOT_LEADER or nil
	button.label:SetText(listed and 'View applicants' or 'Start a group')
	button:SetAlpha(button.blocker and ALPHA.dimmed or 1)
end

function Strip.StartGroup(button)
	if button.blocker then return end
	if C_LFGList.HasActiveEntryInfo() then
		LFGListFrame_SetActivePanel(LFGListFrame, LFGListFrame.ApplicationViewer)
	else
		LFGListSearchPanel_CreateGroupInstead(LFGListFrame.SearchPanel)
	end
end

local function ShowBlizzard()
	skipTakeover = true
	ReturnSearchBox()
	BUI.Events:UnregisterAll('Skinning.PremadeGroups')
	Strip.Release(true)
end

local function ShowMythicPlus()
	PVEFrame_ShowFrame('ChallengesFrame')
end

local function CloseFinder()
	HideUIPanel(PVEFrame)
end

function Strip.OpenDashboard()
	BUI.PageEngine.Show()
	BUI.PageEngine.NavigateToID('dashboard')
end

local function SearchFieldEnter(slot)
	Pixel.SetBorderColor(slot, unpack(Skin.HoverColor()))
end

local function SearchGoEnter(button)
	button.lit:Show()
	Painter.Text(button.label, 'skinTitle')
end

local function SearchGoLeave(button)
	button.lit:Hide()
	Painter.Text(button.label, 'skinText')
end

local function BuildSearchField(frame, parent, left, right)
	local pixel = Pixel.PixelSize(1)
	local slot = CreateFrame('Button', nil, parent, 'BackdropTemplate')
	slot:SetHeight(Pixel.Scale(BUTTON_H))
	slot:SetPoint('LEFT', left, 'RIGHT', Pixel.Scale(BAR.searchBoxGap), 0)
	slot:SetPoint('RIGHT', right, 'LEFT', Pixel.Scale(-BAR.gap), 0)
	Skin.PaintBackdrop(slot, PALETTE.card)
	slot:SetScript('OnClick', FocusSearchBox)
	slot:SetScript('OnEnter', SearchFieldEnter)
	slot:SetScript('OnLeave', MirrorSearchText)
	frame.searchSlot = slot

	local go = CreateFrame('Button', nil, slot)
	go:SetPoint('TOPRIGHT', -pixel, -pixel)
	go:SetPoint('BOTTOMRIGHT', -pixel, pixel)
	go:SetWidth(Pixel.Scale(BAR.searchW))
	go.lit = go:CreateTexture(nil, 'BACKGROUND')
	go.lit:SetAllPoints()
	Skin.SelectedTexture(go.lit, ALPHA.lit)
	go.lit:Hide()
	local divider = Rule(go)
	divider:SetWidth(pixel)
	divider:SetPoint('TOPLEFT')
	divider:SetPoint('BOTTOMLEFT')
	go.label = Text(go, 11, 'skinText', 'CENTER')
	go.label:SetPoint('CENTER')
	go.label:SetText(SEARCH)
	go:SetScript('OnClick', Search)
	go:SetScript('OnEnter', SearchGoEnter)
	go:SetScript('OnLeave', SearchGoLeave)

	local glyph = slot:CreateTexture(nil, 'ARTWORK')
	glyph:SetAtlas('common-search-magnifyingglass')
	glyph:SetSize(Pixel.Scale(BAR.searchGlyph), Pixel.Scale(BAR.searchGlyph))
	glyph:SetPoint('LEFT', Pixel.Scale(BAR.searchInset), 0)
	Painter.Tint(glyph, 'skinLabel')

	local clear = CreateFrame('Button', nil, slot)
	clear:SetSize(Pixel.Scale(BAR.clearSize), Pixel.Scale(BAR.clearSize))
	clear:SetPoint('RIGHT', go, 'LEFT', Pixel.Scale(-BAR.searchInset), 0)
	clear.glyph = clear:CreateTexture(nil, 'ARTWORK')
	clear.glyph:SetAllPoints()
	BUILib.Widget.SetGlyph(clear.glyph, BUILib.GetLibMedia('x'))
	Painter.Tint(clear.glyph, 'skinLabel')
	clear:SetScript('OnClick', ClearSearchBox)
	clear:Hide()
	frame.searchClear = clear

	frame.searchText = Text(slot, 12, 'skinTitle')
	frame.searchText:SetPoint('LEFT', glyph, 'RIGHT', Pixel.Scale(BAR.searchInset), 0)
	frame.searchText:SetPoint('RIGHT', clear, 'LEFT', Pixel.Scale(-BAR.searchInset), 0)
	frame.searchHint = Text(slot, 11, 'skinLabel')
	frame.searchHint:SetPoint('LEFT', glyph, 'RIGHT', Pixel.Scale(BAR.searchInset), 0)
	frame.searchHint:SetPoint('RIGHT', clear, 'LEFT', Pixel.Scale(-BAR.searchInset), 0)
	frame.searchHint:SetText(BAR.hint)
	frame.searchCaret = Strip.Caret(slot, frame.searchText, 12)
end

local function BuildToolbar(main)
	local sortDropdown = Skin.CreateDropdown(main, SORT_ITEMS, OnSort, BAR.sortW)
	sortDropdown:SetPoint('TOPLEFT', Pixel.Scale(FRAME.edge), Pixel.Scale(-FRAME.toolbarY))
	sortDropdown.label:SetText(SortLabel(Settings().sort))
	finder.sortDropdown = sortDropdown
	finder.editButton = Skin.SmallButton(main, BAR.editW, BUTTON_H, 'Edit row')
	finder.editButton:SetPoint('LEFT', sortDropdown, 'RIGHT', Pixel.Scale(BAR.gap), 0)
	finder.editButton.kind = 'columns'
	finder.editButton:SetScript('OnClick', Panel.OpenPanel)

	finder.roleButtons = {}
	local previous
	for index = #ROLES, 1, -1 do
		local button = RoleButton(main, ROLES[index])
		if previous then
			button:SetPoint('RIGHT', previous, 'LEFT', Pixel.Scale(-ROW.roleGap), 0)
		else
			button:SetPoint('TOPRIGHT', Pixel.Scale(-FRAME.edge), Pixel.Scale(-FRAME.toolbarY))
		end
		finder.roleButtons[index] = button
		previous = button
	end
	local roleLabel = Text(main, 11, 'skinLabel', 'RIGHT')
	roleLabel:SetPoint('RIGHT', previous, 'LEFT', Pixel.Scale(-BAR.gap), 0)
	roleLabel:SetText('Sign up as')
	finder.roleLabel = roleLabel
	local searchButton = Strip.GlyphButton(main, 'reload', 'Search again', Search)
	searchButton:SetPoint('RIGHT', roleLabel, 'LEFT', Pixel.Scale(-BAR.searchBoxGap), 0)
	finder.searchButton = searchButton
	BuildSearchField(finder, main, finder.editButton, searchButton)
end

local function BuildMain(frame)
	local main = CreateFrame('Frame', nil, frame)
	main:SetPoint('BOTTOMRIGHT')
	frame.main = main
	BuildToolbar(main)

	frame.listArea = CreateFrame('Frame', nil, main)
	frame.listArea:SetPoint('TOPLEFT', Pixel.Scale(FRAME.edge - FRAME.scrollPad), Pixel.Scale(-FRAME.listTop))
	frame.listArea:SetPoint('BOTTOMRIGHT', Pixel.Scale(FRAME.scrollPad - FRAME.edge), Pixel.Scale(FRAME.listBottom))
	frame.scroll, frame.child = Skin.CreateScrollArea(frame.listArea, LAYOUTS.regular.height, FRAME.scrollPad)
	frame.scroll:HookScript('OnVerticalScroll', OnListScroll)
	frame.emptyText = Skin.CreateEmptyText(main, frame.listArea)

	frame.appText = Text(main, 11, 'skinLabel')
	frame.appText:SetPoint('LEFT', main, 'BOTTOMLEFT', Pixel.Scale(FRAME.edge), Pixel.Scale(FRAME.footerY + BUTTON_H / 2))
	local blizzardButton = Skin.SmallButton(main, BAR.blizzardW, BUTTON_H, 'Blizzard group finder')
	blizzardButton:SetPoint('BOTTOMRIGHT', Pixel.Scale(-FRAME.edge), Pixel.Scale(FRAME.footerY))
	blizzardButton:SetScript('OnClick', ShowBlizzard)
	local mythicButton = Skin.SmallButton(main, BAR.mythicW, BUTTON_H, 'Mythic+ Dungeons')
	mythicButton:SetPoint('RIGHT', blizzardButton, 'LEFT', Pixel.Scale(-BAR.gap), 0)
	mythicButton:SetScript('OnClick', ShowMythicPlus)
	frame.startButton = Skin.SmallButton(main, BAR.startW, BUTTON_H, '')
	frame.startButton:SetPoint('RIGHT', mythicButton, 'LEFT', Pixel.Scale(-BAR.gap), 0)
	frame.startButton:SetScript('OnClick', Strip.StartGroup)
	frame.startButton:HookScript('OnEnter', ShowActionTooltip)
	frame.startButton:HookScript('OnLeave', GameTooltip_Hide)
	frame.footButtons = { blizzardButton, mythicButton }

	frame.sideRule = Rule(frame)
	frame.sideRule:SetWidth(Pixel.PixelSize(1))
	frame.sideRule:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', Pixel.Scale(FRAME.sideW), Pixel.Scale(1))
end

Bar.CHIPS = { 'difficulty', 'playstyle', 'comp', 'rating', 'require', 'servers' }

function Bar.Square(parent, group)
	local square = CreateFrame('Button', nil, parent)
	square:SetSize(Pixel.Scale(BESIDE.square), Pixel.Scale(BESIDE.square))
	square.groupID, square.label = group.groupID, group.label

	local inset = Pixel.PixelSize(1)
	square.icon = square:CreateTexture(nil, 'ARTWORK')
	square.icon:SetPoint('TOPLEFT', inset, -inset)
	square.icon:SetPoint('BOTTOMRIGHT', -inset, inset)
	square.icon:SetTexture(group.texture)
	Skin.SquareIcon(square, square.icon, 1)

	square.name = square:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(square.name, BESIDE.nameSize, FONT, 'OUTLINE')
	square.name:SetPoint('CENTER')
	square.name:SetText(BUI.PortalManager.ShortName(group.label))
	Painter.Text(square.name, 'skinTitle')

	square:SetScript('OnClick', Panel.ToggleDungeon)
	square:SetScript('OnEnter', Bar.SquareEnter)
	square:SetScript('OnLeave', GameTooltip_Hide)
	return square
end

function Bar.SquareEnter(square)
	GameTooltip:SetOwner(square, 'ANCHOR_BOTTOM')
	GameTooltip:SetText(square.label)
	GameTooltip:Show()
end

function Bar.PaintSquare(square)
	local on = Panel.DungeonChecked(square.groupID)
	local alpha = on and 1 or ALPHA.tileOff
	square.icon:SetDesaturated(not on)
	square.icon:SetAlpha(alpha)
	square.name:SetAlpha(alpha)
end

function Bar.Squares(view)
	view.squares = {}
	local previous
	for index, list in ipairs(DungeonGroups()) do
		for place, group in ipairs(list) do
			local square = Bar.Square(view, group)
			if previous then
				local gap = BESIDE.squareGap + (index > 1 and place == 1 and BESIDE.groupGap or 0)
				square:SetPoint('LEFT', previous, 'RIGHT', Pixel.Scale(gap), 0)
			else
				square:SetPoint('TOPLEFT', Pixel.Scale(FRAME.edge), -Pixel.Scale(BESIDE.barTop))
			end
			view.squares[#view.squares + 1] = square
			previous = square
		end
	end
end

function Bar.Build(frame)
	local view = CreateFrame('Frame', nil, frame)
	view:SetAllPoints()
	frame.barView = view
	Bar.Squares(view)
	view.chips = {}
	for _, kind in ipairs(Bar.CHIPS) do
		local chip = Strip.DropdownButton(view, 120, kind)
		chip.below = true
		view.chips[#view.chips + 1] = chip
	end
	view.bodyTop = BESIDE.chipsTop + BUTTON_H + BESIDE.barGap + 1
	return view
end

function Bar.Summary(items, isOn, plural)
	local names = {}
	for _, item in ipairs(items) do
		if isOn(item) then names[#names + 1] = item.label end
	end
	if #names == 0 then return 'No ' .. plural end
	if #names == #items then return 'All ' .. plural end
	if #names <= 2 then return table.concat(names, ', ') end
	return ('%d %s'):format(#names, plural)
end

function Bar.Label(kind)
	if kind == 'difficulty' then return Bar.Summary(DIFFICULTIES, function(item) return advanced[item.key] == true end, 'difficulties') end
	if kind == 'playstyle' then return Bar.Summary(PLAYSTYLES, function(item) return advanced[item.key] == true end, 'playstyles') end
	if kind == 'comp' then
		local settings, parts = Settings(), {}
		if settings.comp ~= 'any' then parts[1] = Comp.labels[settings.comp] end
		if settings.range ~= 'any' then parts[#parts + 1] = Comp.reachLabels[settings.range] end
		return #parts > 0 and table.concat(parts, ', ') or 'Any comp'
	end
	if kind == 'rating' then
		local rating = advanced.minimumRating or 0
		return rating > 0 and ('Score %d+'):format(rating) or 'Any score'
	end
	if kind == 'require' then return 'Require: ' .. Panel.RequireSummary() end
	return 'Servers'
end

function Bar.Paint()
	local view = finder.barView
	if not view or not view:IsShown() then return end
	for _, square in ipairs(view.squares) do Bar.PaintSquare(square) end

	local x = Pixel.Scale(FRAME.edge)
	for _, chip in ipairs(view.chips) do
		chip.label:SetText(Bar.Label(chip.kind))
		chip:SetWidth(chip.label:GetUnboundedStringWidth() + Pixel.Scale(SIDE.pad * 3))
		chip:ClearAllPoints()
		chip:SetPoint('TOPLEFT', view, 'TOPLEFT', x, -Pixel.Scale(BESIDE.chipsTop))
		x = x + chip:GetWidth() + Pixel.Scale(BESIDE.chipGap)
	end
end

Look.CLEAR = { 0, 0, 0, 0 }
Look.window, Look.stripe, Look.frame, Look.accent, Look.faint = {}, {}, {}, {}, { 0, 0, 0, 0 }

function Look.RestEdge()
	return Beside() and Look.CLEAR or PALETTE.edge
end

function Look.ControlEdge(control)
	if not Beside() then return PALETTE.edge end
	return control and control.ghost and Look.CLEAR or Look.faint
end

function Look.Shade(target, factor)
	local panel = PALETTE.panel
	target[1], target[2], target[3], target[4] = panel[1] * factor, panel[2] * factor, panel[3] * factor, panel[4]
	return target
end

function Look.Rest(control)
	local edge = Look.ControlEdge(control)
	control:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4])
end

function Look.Row(row, index)
	local fill = not Beside() and PALETTE.card or (index % 2 == 1 and Look.stripe or Look.window)
	row:SetBackdropColor(fill[1], fill[2], fill[3], fill[4])
end

function Look.Hook(frame)
	local controls = { frame.sortDropdown, frame.editButton, frame.searchButton, frame.startButton }
	for _, list in ipairs({ frame.roleButtons, frame.footButtons, frame.barView.chips }) do
		for _, control in ipairs(list) do controls[#controls + 1] = control end
	end
	for _, control in ipairs(controls) do control:HookScript('OnLeave', Look.Rest) end
	for _, button in ipairs(frame.footButtons) do button.ghost = true end
	frame.lookControls = controls
end

function Look.Paint()
	local flat = Beside()
	local panel, edge = PALETTE.panel, PALETTE.edge
	Look.faint[1], Look.faint[2], Look.faint[3], Look.faint[4] = edge[1], edge[2], edge[3], edge[4] * BESIDE.faint
	local fill = flat and Look.Shade(Look.window, BESIDE.window) or panel
	local frameEdge = flat and Look.Shade(Look.frame, BESIDE.edge) or edge
	Look.Shade(Look.stripe, BESIDE.stripe)
	finder:SetBackdropColor(fill[1], fill[2], fill[3], fill[4])
	finder:SetBackdropBorderColor(frameEdge[1], frameEdge[2], frameEdge[3], frameEdge[4])
	for _, control in ipairs(finder.lookControls) do Look.Rest(control) end
	Look.Rest(finder.searchSlot)
	for _, button in ipairs(finder.footButtons) do
		button:SetBackdropColor(panel[1], panel[2], panel[3], flat and 0 or panel[4])
	end
	local start = panel
	if flat then
		Look.accent[1], Look.accent[2], Look.accent[3] = BUILib.Theme.GetAccent()
		Look.accent[4] = 1
		start = Look.accent
	end
	finder.startButton:SetBackdropColor(start[1], start[2], start[3], start[4])
end

ApplyLayout = function()
	if not finder then return end
	local beside = Beside()
	finder.bodyTop = (beside and finder.barView or finder.stripView).bodyTop
	local main = finder.main
	main:ClearAllPoints()
	main:SetPoint('TOPLEFT', Pixel.Scale(beside and 0 or FRAME.sideW), Pixel.Scale(-finder.bodyTop))
	main:SetPoint('BOTTOMRIGHT')
	finder.sideRule:ClearAllPoints()
	finder.sideRule:SetPoint('TOPLEFT', Pixel.Scale(FRAME.sideW), Pixel.Scale(-finder.bodyTop))
	finder.sideRule:SetPoint('BOTTOMLEFT', finder, 'BOTTOMLEFT', Pixel.Scale(FRAME.sideW), Pixel.Scale(1))
	Look.Paint()
	for _, row in ipairs(rows) do PlaceColumns(row, 0) end
	HidePanel()
	if finder.searchShown ~= false then Strip.ShowSearch(true) end
	resortPending = true
	RefreshContent()
end

local function BuildFrame()
	if finder then return end
	local frame = Skin.CreatePanelWindow('Premade Groups', CloseFinder)
	frame:SetSize(Pixel.Scale(FRAME.width), Pixel.Scale(FRAME.height))
	frame:SetFrameStrata('HIGH')
	finder = frame
	frame.pages = {}
	Skin.MakeDraggable(frame, 'premadeGroups', 'TOPLEFT', Pixel.Scale(FRAME.slotX), Pixel.Scale(FRAME.slotY))
	columnWidths = {}
	for _, column in ipairs(COLUMNS) do columnWidths[column.key] = column.width and Pixel.Scale(column.width) end

	local cog = BUILib.Controls.Icon(frame.titleBar, {
		icon = 'cog', size = 20, iconScale = 0.7, idleColor = { Painter.Color('skinLabel') },
		tooltip = 'Options', title = 'Premade Groups', width = 230, options = Strip.COG,
	}).frame
	cog:SetPoint('RIGHT', frame.titleBar.closeBtn.frame, 'LEFT', Pixel.Scale(-6), 0)
	local home = BUILib.Controls.Icon(frame.titleBar, {
		texture = BUI.C.ICON_PATH, size = 18, idleColor = { 1, 1, 1, 0.8 }, hoverColor = { 1, 1, 1, 1 },
		tooltip = 'BluUI dashboard', onClick = Strip.OpenDashboard,
	}).frame
	home:SetPoint('RIGHT', cog, 'LEFT', Pixel.Scale(-6), 0)

	BuildMain(frame)
	Strip.Build(frame)
	Bar.Build(frame)
	Look.Hook(frame)
	ApplyLayout()
end

local function Open()
	BuildFrame()
	LoadAdvanced()
	Strip.ShowSearch(true)
	Pixel.SetScale(finder, Settings().scale)
	Strip.Hold()
	BorrowSearchBox()
	for _, event in ipairs(LIVE_EVENTS) do BUI.Events:Register(event, 'Skinning.PremadeGroups', OnLiveEvent) end
	BUI.Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'Skinning.PremadeGroups', OnLiveEvent)
	for _, row in ipairs(rows) do PlaceColumns(row, 0) end
	resortPending = true
	RefreshContent()
end

local function CloseWindow(now)
	BUI.Events:UnregisterAll('Skinning.PremadeGroups')
	ReturnSearchBox()
	if not finder then return end
	HidePanel()
	Strip.Release(now)
end

function Strip.CloseForCombat()
	HideUIPanel(PVEFrame)
	CloseWindow(true)
end

local function OnSearchShown(panel)
	if skipTakeover or panel.categoryID ~= DUNGEON_CATEGORY or InCombatLockdown() then return end
	searching = panel.searching == true
	searchFailed = false
	searched = not searching
	Open()
	BUI.Events:Register('PLAYER_REGEN_DISABLED', 'Skinning.PremadeGroups', Strip.CloseForCombat)
end

local function OnSearchHidden()
	skipTakeover = false
	CloseWindow()
end

context.Window('LFGListFrame', {
	install = function(frame)
		local panel = frame.SearchPanel
		frame:HookScript('OnShow', context.Guard(DropUnusableRoleFilters))
		panel:HookScript('OnShow', context.Guard(OnSearchShown))
		panel:HookScript('OnHide', context.Guard(OnSearchHidden))
		hooksecurefunc('LFGListSearchPanel_DoSearch', context.Guard(OnBlizzardSearch))
		local box = panel.SearchBox
		box:HookScript('OnTextChanged', MirrorSearchText)
		box:HookScript('OnEditFocusGained', MirrorSearchText)
		box:HookScript('OnEditFocusLost', MirrorSearchText)
		box:HookScript('OnCursorChanged', MirrorSearchText)
	end,
})

context.OnDisable(function()
	skipTakeover = false
	if finder and finder:IsShown() then CloseWindow(true) end
end)

local function LookOption(label, key, extra)
	local option = {
		label = label,
		get = function() return Settings()[key] end,
		set = function(value)
			Settings()[key] = value
			ApplyLook()
		end,
	}
	for name, value in pairs(extra or {}) do option[name] = value end
	return option
end

context.info.settings = {
	LookOption('Scale', 'scale', { min = 0.8, max = 1.4, step = 0.05 }),
	LookOption('Classic layout', 'classicLayout'),
	LookOption('Compact rows', 'compact'),
	LookOption('Show server', 'showServer', { separator = true }),
	LookOption('Show playstyle', 'showPlaystyle'),
	LookOption('Show listing age', 'showAge'),
	LookOption('Show leader best run', 'showBest'),
	LookOption('Show group comp', 'showComp'),
}

Strip.COG = {
	PortalOptions.settings[1], PortalOptions.settings[2],
	LookOption('Compact rows', 'compact', { separator = true }),
	LookOption('Show server', 'showServer'),
	LookOption('Show playstyle', 'showPlaystyle'),
	LookOption('Show listing age', 'showAge'),
	LookOption('Show leader best run', 'showBest'),
}

BUI.Premade = {
	context = context, Settings = Settings, Text = Text, Rule = Rule, Panel = Panel, Strip = Strip, Comp = Comp,
	CreateSlot = CreateSlot, PaintSlot = PaintSlot, DungeonArt = DungeonArt, HidePanel = HidePanel,
	Frame = function()
		BuildFrame()
		return finder
	end,
	BUTTON_H = BUTTON_H, FRAME = FRAME, STRIP = STRIP, SIDE = SIDE, BAR = BAR, ROW = ROW, POP = POP, ALPHA = ALPHA,
	ROLES = ROLES, ROLE_ATLAS = ROLE_ATLAS, ROLE_NAMES = ROLE_NAMES, SLOT_ROLES = SLOT_ROLES, SLOT_RANK = SLOT_RANK,
	PLAYSTYLES = PLAYSTYLES, DUNGEON_CATEGORY = DUNGEON_CATEGORY, FALLBACK_ICON = FALLBACK_ICON,
	CENSORED_TITLE = CENSORED_TITLE, MENU_W = MENU_W, ALL = ALL, ANY = ANY, BlockerTip = ShowActionTooltip,
	REGIONS = REGIONS, Realms = Realms, RealmText = RealmText, ServersSummary = ServersSummary,
	ToggleHidden = ToggleHidden, ToggleFlagged = ToggleFlagged,
}
