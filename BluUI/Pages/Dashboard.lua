local _, BUI = ...

local BUILib = BUI.BUILibClient
local Layout, Widget = BUILib.Layout, BUILib.Widget

local TOP_HEIGHT = 60
local TOP_INSET = 22
local STAT_HEIGHT = 43
local PAINTING_PAD = 20
local PAINTING_GAP = 2
local SCREEN_SHAPE = 16 / 9
-- everything under this is solid
local SHADE_END = 0.84
-- how many characters get a painting
local PLAYED = 5
local RESTING = { most = 16, across = 8, height = 38, pad = 18 }
local SLOT_WIDTH = 68
local TWO_UPGRADES, THREE_UPGRADES = 0.8, 0.6
local KEY_ROWS = 8
local CURRENCY_ROWS = 12
local SESSION_TICK = 30
local SESSION_RESET_GAP = 120
local CURRENCY_RESCAN = 30

local DARK = { 0.027, 0.031, 0.047 }
local WHITE = { 1, 1, 1 }
local QUIET = { 1, 1, 1, 0.62 }
local GOLD = { 0.94, 0.78, 0.36 }

local SHADE_STEPS = {
    { top = 0.22, bottom = 0.58, topAlpha = 0, bottomAlpha = 0.8 },
    { top = 0.58, bottom = SHADE_END, topAlpha = 0.8, bottomAlpha = 1 },
    { top = SHADE_END, bottom = 1, topAlpha = 1, bottomAlpha = 1 },
}

-- talent page art, first one is what you get when the spec isn't known yet.
-- holy paladin is missing on purpose, it's ugly
local CLASS_ART = {
    WARRIOR = { { 72, 'warrior-fury' }, { 71, 'warrior-arms' }, { 73, 'warrior-protection' } },
    PALADIN = { { 66, 'paladin-protection' }, { 70, 'paladin-retribution' } },
    HUNTER = { { 253, 'hunter-beastmastery' }, { 254, 'hunter-marksmanship' }, { 255, 'hunter-survival' } },
    ROGUE = { { 261, 'rogue-subtlety' }, { 259, 'rogue-assassination' }, { 260, 'rogue-outlaw' } },
    PRIEST = { { 258, 'priest-shadow' }, { 256, 'priest-discipline' }, { 257, 'priest-holy' } },
    DEATHKNIGHT = { { 251, 'deathknight-frost' }, { 250, 'deathknight-blood' }, { 252, 'deathknight-unholy' } },
    SHAMAN = { { 263, 'shaman-enhancement' }, { 262, 'shaman-elemental' }, { 264, 'shaman-restoration' } },
    MAGE = { { 62, 'mage-arcane' }, { 63, 'mage-fire' }, { 64, 'mage-frost' } },
    WARLOCK = { { 267, 'warlock-destruction' }, { 265, 'warlock-affliction' }, { 266, 'warlock-demonology' } },
    MONK = { { 269, 'monk-windwalker' }, { 268, 'monk-brewmaster' }, { 270, 'monk-mistweaver' } },
    DRUID = { { 104, 'druid-guardian' }, { 102, 'druid-balance' }, { 103, 'druid-feral' }, { 105, 'druid-restoration' } },
    DEMONHUNTER = { { 577, 'demonhunter-havoc' }, { 581, 'demonhunter-vengeance' }, { 1480, 'demonhunter-devourer' } },
    EVOKER = { { 1467, 'evoker-devastation' }, { 1468, 'evoker-preservation' }, { 1473, 'evoker-augmentation' } },
}

local RAID_DIFFICULTIES = {
    { label = 'Normal', short = 'N', color = { 0.35, 0.85, 0.35 } },
    { label = 'Heroic', short = 'H', color = { 0.25, 0.6, 1 } },
    { label = 'Mythic', short = 'M', color = { 0.7, 0.4, 0.95 } },
}
for _, difficulty in ipairs(RAID_DIFFICULTIES) do
    difficulty.hex = BUI.Hex(unpack(difficulty.color))
end

local VaultType = Enum.WeeklyRewardChestThresholdType
local LOCKOUT_DIFFICULTY_KEY = { [14] = 1, [15] = 2, [16] = 3 }

-- loading screens. top and bottom cut off the black bars baked into the file.
-- swap the raid and dungeon ones when the season changes
local VAULT_ROWS = {
    { key = 'raid', type = VaultType.Raid, label = 'Raid', art = { file = 8039537, top = 0.165, bottom = 0.835, focus = 0.62 } },
    { key = 'dungeons', type = VaultType.Activities, label = 'Dungeons', one = 'run', many = 'runs', art = { file = 2061464, top = 0.3, bottom = 0.84, focus = 0.52 } },
    { key = 'world', type = VaultType.World, label = 'World', one = 'activity', many = 'activities', art = { file = 7816620, top = 0.165, bottom = 0.835, focus = 0.66 } },
}

local sessionStart

local function CharacterKey()
    return UnitName('player') .. '-' .. GetRealmName()
end

local function SessionText()
    local elapsed = time() - sessionStart
    local hours, minutes = math.floor(elapsed / 3600), math.floor(elapsed % 3600 / 60)
    if hours > 0 then return ('%dh %02dm'):format(hours, minutes) end
    return ('%dm'):format(minutes)
end

local function Clock(seconds)
    seconds = math.floor(seconds + 0.5)
    return ('%d:%02d'):format(math.floor(seconds / 60), seconds % 60)
end

local function ColorOf(color)
    return color.r, color.g, color.b
end

local function OwnedKeystone()
    local level = C_MythicPlus.GetOwnedKeystoneLevel()
    local mapID = C_MythicPlus.GetOwnedKeystoneChallengeMapID()
    if not level or level == 0 or not mapID then return end
    return level, (C_ChallengeMode.GetMapUIInfo(mapID))
end

local function VaultActivities(thresholdType)
    local activities = C_WeeklyRewards.GetActivities(thresholdType)
    table.sort(activities, function(left, right) return left.index < right.index end)
    return activities
end

local function Unlocked(activity)
    return activity.progress >= activity.threshold
end

local function UnlockedCount(activities)
    local count = 0
    for _, activity in ipairs(activities) do
        if Unlocked(activity) then count = count + 1 end
    end
    return count
end

local function WeeklyMplusCount()
    local count = 0
    for _, activity in ipairs(C_WeeklyRewards.GetActivities(VaultType.Activities)) do
        count = math.max(count, activity.progress)
    end
    return count
end

local CurrencyConsts = Constants.CurrencyConsts
local PVP_CURRENCY_IDS = {
    [CurrencyConsts.CONQUEST_CURRENCY_ID] = true,
    [CurrencyConsts.HONOR_CURRENCY_ID] = true,
    [CurrencyConsts.ACCOUNT_WIDE_HONOR_CURRENCY_ID] = true,
}

local CREST_TIER_ORDER = { 'veteran', 'champion', 'hero', 'myth' }
local TRACKED_CURRENCY_PATTERNS = { 'manaflux' }
local HIDDEN_CURRENCY_PATTERNS = { 'adventurer', 'voidlight marl' }

local function IsPvPHeader(name)
    return name == PLAYER_V_PLAYER or name == PVP or name == PVP_LABEL_PVP
end

local function CrestTier(name)
    local lowered = name:lower()
    for tier, tierName in ipairs(CREST_TIER_ORDER) do
        if lowered:find(tierName, 1, true) then return tier end
    end
    return #CREST_TIER_ORDER + 1
end

local function MatchesAny(name, patterns)
    local lowered = name:lower()
    for _, pattern in ipairs(patterns) do
        if lowered:find(pattern, 1, true) then return true end
    end
    return false
end

local seasonCurrencies
local lastCurrencyScan = 0

local function DiscoverSeasonCurrencies()
    if GetTime() - lastCurrencyScan < CURRENCY_RESCAN then return end
    lastCurrencyScan = GetTime()
    local expanded = {}
    local index = 1
    while index <= C_CurrencyInfo.GetCurrencyListSize() do
        local info = C_CurrencyInfo.GetCurrencyListInfo(index)
        if info.isHeader and not info.isHeaderExpanded then
            C_CurrencyInfo.ExpandCurrencyList(index, true)
            expanded[info.name] = true
        end
        index = index + 1
    end

    local capped, extras, seen = {}, {}, {}
    local headerCount, inPvP = 0, false
    for entry = 1, C_CurrencyInfo.GetCurrencyListSize() do
        local listInfo = C_CurrencyInfo.GetCurrencyListInfo(entry)
        if listInfo.isHeader then
            headerCount = headerCount + 1
            inPvP = IsPvPHeader(listInfo.name)
        elseif not inPvP then
            local currencyID = tonumber(C_CurrencyInfo.GetCurrencyListLink(entry):match('currency:(%d+)'))
            if currencyID and not seen[currencyID] and not PVP_CURRENCY_IDS[currencyID] then
                local info = C_CurrencyInfo.GetCurrencyInfo(currencyID)
                if not MatchesAny(info.name, HIDDEN_CURRENCY_PATTERNS) then
                    if headerCount == 1 or MatchesAny(info.name, TRACKED_CURRENCY_PATTERNS) then
                        seen[currencyID] = true
                        extras[#extras + 1] = currencyID
                    elseif info.useTotalEarnedForMaxQty and info.maxQuantity > 0 then
                        seen[currencyID] = true
                        capped[#capped + 1] = { id = currencyID, quality = info.quality, tier = CrestTier(info.name), name = info.name, crest = info.name:lower():find('crest', 1, true) ~= nil }
                    end
                end
            end
        end
    end

    local crests = {}
    for _, candidate in ipairs(capped) do
        if candidate.crest then crests[#crests + 1] = candidate end
    end
    if #crests == 0 then crests = capped end
    table.sort(crests, function(left, right)
        if left.tier ~= right.tier then return left.tier < right.tier end
        if left.quality ~= right.quality then return left.quality < right.quality end
        return left.name < right.name
    end)

    index = 1
    while index <= C_CurrencyInfo.GetCurrencyListSize() do
        local info = C_CurrencyInfo.GetCurrencyListInfo(index)
        if info.isHeader and info.isHeaderExpanded and expanded[info.name] then C_CurrencyInfo.ExpandCurrencyList(index, false) end
        index = index + 1
    end

    if #crests + #extras == 0 then return end
    local crestIDs = {}
    for _, crest in ipairs(crests) do crestIDs[#crestIDs + 1] = crest.id end
    seasonCurrencies = { crests = crestIDs, extras = extras }
end

local function CurrencyRows(ids, rows)
    for _, currencyID in ipairs(ids) do
        local info = C_CurrencyInfo.GetCurrencyInfo(currencyID)
        local earned, cap, weekly = BUI.Currency.Progress(currencyID, info)
        rows[#rows + 1] = { name = info.name, quality = info.quality, quantity = info.quantity, earned = earned, cap = cap, weekly = weekly }
    end
end

local function SeasonCurrencies()
    if not seasonCurrencies then DiscoverSeasonCurrencies() end
    if not seasonCurrencies then return {} end
    local rows = {}
    CurrencyRows(seasonCurrencies.crests, rows)
    CurrencyRows(seasonCurrencies.extras, rows)
    return rows
end

local function SameRaidName(firstName, secondName)
    firstName = firstName:lower():gsub('^the%s+', '')
    secondName = secondName:lower():gsub('^the%s+', '')
    return firstName == secondName or firstName:find(secondName, 1, true) ~= nil or secondName:find(firstName, 1, true) ~= nil
end

local bossNameCache = {}
local function EncounterBossNames(raid)
    local cached = bossNameCache[raid.name]
    if cached ~= nil then return cached or nil end
    local wanted = {}
    for _, mapID in ipairs(raid.instanceMapIDs) do wanted[mapID] = true end
    local names
    for tier = EJ_GetNumTiers(), 1, -1 do
        EJ_SelectTier(tier)
        local instanceIndex = 1
        while not names do
            local journalID, instanceName, _, _, _, _, _, _, _, _, instanceMapID = EJ_GetInstanceByIndex(instanceIndex, true)
            if not journalID then break end
            if wanted[instanceMapID] or SameRaidName(instanceName, raid.name) then
                EJ_SelectInstance(journalID)
                local found, bossIndex = {}, 1
                while true do
                    local bossName = EJ_GetEncounterInfoByIndex(bossIndex, journalID)
                    if not bossName then break end
                    found[bossIndex] = bossName
                    bossIndex = bossIndex + 1
                end
                if found[1] then names = found end
            end
            instanceIndex = instanceIndex + 1
        end
        if names then break end
    end
    bossNameCache[raid.name] = names or false
    return names
end

local function RaiderIORaid(raidProfile)
    local progressList = raidProfile.progress or raidProfile.sortedProgress or raidProfile.raidProgress
    if type(progressList) ~= 'table' then return nil end
    local currentRaids = {}
    if type(raidProfile.raidProgress) == 'table' then
        for _, summary in ipairs(raidProfile.raidProgress) do
            if type(summary) == 'table' and summary.current and summary.raid ~= nil then currentRaids[summary.raid] = true end
        end
    end
    local raid
    for _, entry in ipairs(progressList) do
        if type(entry) == 'table' then
            local source = entry.raid or entry.currentRaid
            local sourceTable = type(source) == 'table' and source or nil
            local name = (sourceTable and (sourceTable.name or sourceTable.shortName)) or entry.raidName
            local difficulty = tonumber(entry.difficulty or entry.diff)
            local kills = entry.killsPerBoss or entry.kills
            if currentRaids[source] and type(name) == 'string' and difficulty and difficulty >= 1 and difficulty <= 3 and type(kills) == 'table' and (not raid or raid.name == name) then
                if not raid then
                    local mapIDs = sourceTable and sourceTable.instance_map_ids
                    if type(mapIDs) ~= 'table' then mapIDs = { tonumber(sourceTable and sourceTable.instance_map_id) } end
                    raid = { name = name, bossCount = 0, instanceMapIDs = mapIDs, diffs = {}, source = 'rio' }
                end
                local counts, killed = {}, 0
                for index, killCount in ipairs(kills) do
                    counts[index] = tonumber(killCount) or 0
                    if counts[index] > 0 then killed = killed + 1 end
                end
                local bossCount = tonumber(sourceTable and sourceTable.bossCount) or #counts
                if bossCount > raid.bossCount then raid.bossCount = bossCount end
                raid.diffs[difficulty] = { killed = killed, kills = counts }
            end
        end
    end
    return raid
end

local function ReadRaiderIO()
    local profile = RaiderIO.GetProfile('player')
    if type(profile) ~= 'table' then profile = RaiderIO.GetProfile(UnitName('player'), GetRealmName()) end
    if type(profile) ~= 'table' then return nil end
    local keystone = profile.mythicKeystoneProfile
    local raidProfile = profile.raidProfile
    return {
        previousScore = type(keystone) == 'table' and tonumber(keystone.previousScore) or 0,
        raid = type(raidProfile) == 'table' and RaiderIORaid(raidProfile),
    }
end

local function RaiderIOData()
    if type(RaiderIO) ~= 'table' or type(RaiderIO.GetProfile) ~= 'function' then return nil end
    local ok, data = pcall(ReadRaiderIO)
    if not ok then return nil end
    return data
end

local function PreviousSeasonScore()
    local rio = RaiderIOData()
    return rio and rio.previousScore or 0
end

local function LockoutRaidProgress()
    local raidsByName, orderedRaids = {}, {}
    for instanceIndex = 1, GetNumSavedInstances() do
        local name, _, _, difficultyID, locked, extended, _, isRaid, _, _, encounterCount, encounterProgress = GetSavedInstanceInfo(instanceIndex)
        local difficultyKey = LOCKOUT_DIFFICULTY_KEY[difficultyID]
        if isRaid and (locked or extended) and difficultyKey then
            local raidEntry = raidsByName[name]
            if not raidEntry then
                raidEntry = { name = name, bossCount = 0, bosses = {}, diffs = {}, source = 'lockout' }
                raidsByName[name] = raidEntry
                orderedRaids[#orderedRaids + 1] = raidEntry
            end
            if encounterCount > raidEntry.bossCount then raidEntry.bossCount = encounterCount end
            local kills = {}
            for encounterIndex = 1, encounterCount do
                local bossName, _, isKilled = GetSavedInstanceEncounterInfo(instanceIndex, encounterIndex)
                kills[encounterIndex] = isKilled and 1 or 0
                if bossName and not raidEntry.bosses[encounterIndex] then raidEntry.bosses[encounterIndex] = bossName end
            end
            raidEntry.diffs[difficultyKey] = { killed = encounterProgress, kills = kills }
        end
    end
    if #orderedRaids == 0 then return nil end
    table.sort(orderedRaids, function(left, right)
        local leftKills, rightKills = 0, 0
        for _, info in pairs(left.diffs) do leftKills = leftKills + info.killed end
        for _, info in pairs(right.diffs) do rightKills = rightKills + info.killed end
        return leftKills > rightKills
    end)
    return orderedRaids[1]
end

local function RaidProgress()
    local data = RaiderIOData()
    local rio = data and data.raid
    local lockout = LockoutRaidProgress()
    if not rio then return lockout end
    rio.bosses = EncounterBossNames(rio)
    if not (lockout and SameRaidName(lockout.name, rio.name)) then return rio end

    if not rio.bosses and lockout.bosses[1] then rio.bosses = lockout.bosses end
    if lockout.bossCount > rio.bossCount then rio.bossCount = lockout.bossCount end

    local bossIndexByName = {}
    if rio.bosses then
        for bossIndex, bossName in ipairs(rio.bosses) do bossIndexByName[bossName] = bossIndex end
    end

    for difficultyKey, lockoutInfo in pairs(lockout.diffs) do
        local rioInfo = rio.diffs[difficultyKey]
        if not rioInfo then
            rioInfo = { killed = 0, kills = {} }
            rio.diffs[difficultyKey] = rioInfo
        end
        local merged = {}
        for bossIndex = 1, rio.bossCount do merged[bossIndex] = rioInfo.kills[bossIndex] or 0 end
        for lockoutIndex, kill in ipairs(lockoutInfo.kills) do
            if kill > 0 then
                local bossName = lockout.bosses[lockoutIndex]
                local mergedIndex = (bossName and bossIndexByName[bossName]) or lockoutIndex
                if (merged[mergedIndex] or 0) < 1 then merged[mergedIndex] = 1 end
            end
        end
        rioInfo.kills = merged
        local killed = 0
        for bossIndex = 1, rio.bossCount do
            if merged[bossIndex] > 0 then killed = killed + 1 end
        end
        rioInfo.killed = killed
    end
    return rio
end

local function FormatAgo(seconds)
    seconds = math.max(0, seconds)
    if seconds < 90 then return 'Now' end
    if seconds < 3600 then return ('%dm ago'):format(math.floor(seconds / 60)) end
    if seconds < 86400 then return ('%dh ago'):format(math.floor(seconds / 3600)) end
    return ('%dd ago'):format(math.floor(seconds / 86400))
end

local function SnapshotCurrentChar()
    local store = BUI.db.global.altOverview
    local key = CharacterKey()
    local previous = store[key]
    local _, equipped = GetAverageItemLevel()
    local itemLevel = math.floor(equipped + 0.5)
    if itemLevel == 0 and previous then itemLevel = previous.ilvl end
    local keyLevel, keyMap = OwnedKeystone()
    local _, classFile = UnitClass('player')
    local specIndex = C_SpecializationInfo.GetSpecialization()
    store[key] = {
        name = UnitName('player'),
        realm = GetRealmName(),
        class = classFile,
        spec = specIndex and C_SpecializationInfo.GetSpecializationInfo(specIndex),
        ilvl = itemLevel,
        score = math.floor(C_ChallengeMode.GetOverallDungeonScore() + 0.5),
        keyLevel = keyLevel,
        keyMap = keyMap,
        vault = { UnlockedCount(VaultActivities(VaultType.Raid)), UnlockedCount(VaultActivities(VaultType.Activities)), UnlockedCount(VaultActivities(VaultType.World)) },
        lastSeen = time(),
    }
end

local QueueSnapshot = BUI.Dispatcher.New(SnapshotCurrentChar)
for _, event in ipairs({ 'PLAYER_AVG_ITEM_LEVEL_UPDATE', 'WEEKLY_REWARDS_UPDATE', 'CHALLENGE_MODE_COMPLETED', 'CHALLENGE_MODE_MAPS_UPDATE' }) do
    BUI.Events:Register(event, 'Dashboard.Snapshot', QueueSnapshot)
end

BUI.Events:Once('PLAYER_ENTERING_WORLD', 'Dashboard.SessionInit', function()
    local session = BUI.db.global.session
    local now = time()
    if not session.start or (session.lastSeen and now - session.lastSeen > SESSION_RESET_GAP) then session.start = now end
    sessionStart = session.start
    C_MythicPlus.RequestMapInfo()
    QueueSnapshot()
end)

BUI.Events:Register('PLAYER_LOGOUT', 'Dashboard.Logout', function()
    local now = time()
    BUI.db.global.session.lastSeen = now
    local entry = BUI.db.global.altOverview[CharacterKey()]
    if entry then entry.lastSeen = now end
end)

local function WeeklyResetTime()
    return math.floor((time() + C_DateAndTime.GetSecondsUntilWeeklyReset()) / 3600 + 0.5) * 3600
end

local function WeeklyHistory()
    local store = BUI.db.global.weeklyMplusHistory
    local key = CharacterKey()
    store[key] = store[key] or {}
    return store[key]
end

local function RecordWeeklyMplus(count)
    local resetTime = WeeklyResetTime()
    local history = WeeklyHistory()
    if count > (history[resetTime] or -1) then history[resetTime] = count end
    local resetTimes = {}
    for storedTime in pairs(history) do resetTimes[#resetTimes + 1] = storedTime end
    if #resetTimes > 8 then
        table.sort(resetTimes, function(left, right) return left > right end)
        for index = 9, #resetTimes do history[resetTimes[index]] = nil end
    end
end

local function WeeklyHistoryRows()
    local history = WeeklyHistory()
    local resetTimes = {}
    for storedTime in pairs(history) do resetTimes[#resetTimes + 1] = storedTime end
    table.sort(resetTimes, function(left, right) return left > right end)
    local currentReset = WeeklyResetTime()
    local rows = {}
    for index, resetTime in ipairs(resetTimes) do
        rows[index] = { left = resetTime == currentReset and 'This week' or date('Week of %b %d', resetTime - 7 * 86400), right = tostring(history[resetTime]) }
    end
    return rows
end

local function KeyUpgrades(duration, limit)
    if duration > limit then return 0 end
    if duration <= limit * THREE_UPGRADES then return 3 end
    if duration <= limit * TWO_UPGRADES then return 2 end
    return 1
end

local function SeasonBestRuns()
    local runs = {}
    for _, mapID in ipairs(C_ChallengeMode.GetMapTable()) do
        local intime, overtime = C_MythicPlus.GetSeasonBestForMap(mapID)
        local best = intime
        if overtime and (not best or overtime.dungeonScore > best.dungeonScore) then best = overtime end
        if best then
            local name, _, timeLimit = C_ChallengeMode.GetMapUIInfo(mapID)
            runs[#runs + 1] = {
                name = name, level = best.level, duration = best.durationSec, limit = timeLimit,
                score = best.dungeonScore, upgrades = KeyUpgrades(best.durationSec, timeLimit),
            }
        end
    end
    table.sort(runs, function(left, right)
        if left.level ~= right.level then return left.level > right.level end
        return left.score > right.score
    end)
    return runs
end

local function SeasonSummary()
    local best, timed, total = 0, 0, 0
    for _, run in ipairs(C_MythicPlus.GetRunHistory(true, true, true)) do
        total = total + 1
        if run.completed and run.durationSec <= (select(3, C_ChallengeMode.GetMapUIInfo(run.mapChallengeModeID))) then
            timed = timed + 1
            best = math.max(best, run.level)
        end
    end
    return best, timed, total
end

local window, kit

local pendingRefresh = {}
local FlushRefresh = BUI.Dispatcher.New(function()
    for refresh in pairs(pendingRefresh) do
        pendingRefresh[refresh] = nil
        refresh()
    end
end)

local function Tint(region, red, green, blue, alpha)
    window:Paint(region, function(target) target:SetTextColor(red, green, blue, alpha or 1) end)
end

local function Tip(owner, title, rows)
    Widget.ShowTipRows(owner, title, rows, { anchor = 'RIGHT', window = window })
end

-- text on a painting stays light no matter the theme
local function PaintingText(parent, size, color)
    local label = kit.Text(parent, '', size, 'text')
    label:SetShadowColor(0, 0, 0, 0.9)
    label:SetShadowOffset(1, -1)
    label:SetWordWrap(false)
    Tint(label, unpack(color))
    return label
end

local function RightColumn(row, right, width)
    local label = PaintingText(row, 13, WHITE)
    label:SetPoint('RIGHT', -right, 0)
    label:SetWidth(width)
    label:SetJustifyH('RIGHT')
    return label
end

local function DetailRows(detail, count, height, build)
    local rows = {}
    for index = 1, count do
        local row = CreateFrame('Frame', nil, detail)
        row:SetHeight(height)
        row:SetPoint('TOPLEFT', 0, -(index - 1) * height)
        row:SetPoint('TOPRIGHT', 0, -(index - 1) * height)
        build(row, index)
        rows[index] = row
    end

    function detail:ShowRows(shown)
        for index, row in ipairs(rows) do row:SetShown(index <= shown) end
        self:SetHeight(math.max(1, shown * height))
    end
    return rows
end

local function BossRows(raid)
    local rows = {}
    local dim = BUI.Hex(window:Color('faint'))
    for bossIndex = 1, raid.bossCount do
        local marks = {}
        for key, difficulty in ipairs(RAID_DIFFICULTIES) do
            local info = raid.diffs[key]
            local killed = info and (info.kills[bossIndex] or 0) > 0
            marks[key] = ('|cff%s%s|r'):format(killed and difficulty.hex or dim, difficulty.short)
        end
        rows[bossIndex] = { left = (raid.bosses and raid.bosses[bossIndex]) or ('Boss ' .. bossIndex), right = table.concat(marks, ' ') }
    end
    return rows
end

local function RaidDetail(painting)
    local detail = painting.detail
    local current
    local rows = DetailRows(detail, #RAID_DIFFICULTIES, 26, function(row, key)
        local difficulty = RAID_DIFFICULTIES[key]
        local name = PaintingText(row, 13, difficulty.color)
        name:SetPoint('LEFT')
        name:SetText(difficulty.label)
        row.count = PaintingText(row, 13, QUIET)
        row.count:SetPoint('LEFT', 62, 0)
        -- hover only, clicks go through to the painting
        row:EnableMouseMotion(true)
        row:SetScript('OnEnter', function(self) Tip(self, current.name, BossRows(current)) end)
        row:SetScript('OnLeave', Widget.HideTip)
    end)

    return function()
        current = RaidProgress()
        local bossCount = current and current.bossCount or 0
        detail:ShowRows(bossCount > 0 and #rows or 0)
        if bossCount == 0 then
            painting.about:SetText('No raid data yet')
            return
        end

        -- a lockout only knows about this week
        painting.about:SetText(current.source == 'lockout' and current.name .. ', this week' or current.name)
        for key, row in ipairs(rows) do
            local info = current.diffs[key]
            local killed = info and info.killed or 0
            row.count:SetText(('%d / %d'):format(killed, bossCount))
            Tint(row.count, unpack(killed > 0 and WHITE or QUIET))
        end
    end
end

local function KeysDetail(painting)
    local detail = painting.detail
    local rows = DetailRows(detail, KEY_ROWS, 22, function(row)
        row.under = RightColumn(row, 0, 60)
        row.time = RightColumn(row, 80, 60)
        row.key = RightColumn(row, 160, 60)
        row.name = PaintingText(row, 13, WHITE)
        row.name:SetPoint('LEFT')
        row.name:SetPoint('RIGHT', row.key, 'LEFT', -10, 0)
    end)

    return function()
        local runs = SeasonBestRuns()
        detail:ShowRows(math.min(#runs, #rows))
        for index, row in ipairs(rows) do
            local run = runs[index]
            if not run then break end
            row.name:SetText(run.name)
            row.key:SetText(('+'):rep(run.upgrades) .. run.level)
            if run.upgrades > 0 then
                Tint(row.key, ColorOf(BUI.Tools.KeystoneLevelColor(run.level)))
            else
                Tint(row.key, unpack(QUIET))
            end
            row.time:SetText(Clock(run.duration))
            local spare = run.limit - run.duration
            row.under:SetText(spare >= 0 and Clock(spare) or ('+' .. Clock(-spare)))
            window:Paint(row.under, spare >= 0 and 'positive' or 'danger')
        end
    end
end

local function CurrenciesDetail(painting)
    local detail = painting.detail
    local rows = DetailRows(detail, CURRENCY_ROWS, 22, function(row)
        row.held = RightColumn(row, 0, 60)
        row.earned = RightColumn(row, 70, 100)
        row.name = PaintingText(row, 13, WHITE)
        row.name:SetPoint('LEFT')
        row.name:SetPoint('RIGHT', row.earned, 'LEFT', -10, 0)
        row:EnableMouseMotion(true)
        row:SetScript('OnEnter', function(self)
            local currency = self.currency
            local tip = { { left = 'Held', right = BreakUpLargeNumbers(currency.quantity) } }
            if currency.cap then
                tip[2] = { left = currency.weekly and 'Earned this week' or 'Earned this season', right = self.earned:GetText() }
            end
            Tip(self, currency.name, tip)
        end)
        row:SetScript('OnLeave', Widget.HideTip)
    end)

    return function()
        local currencies = SeasonCurrencies()
        detail:ShowRows(math.min(#currencies, #rows))
        for index, row in ipairs(rows) do
            local currency = currencies[index]
            if not currency then break end
            row.currency = currency
            row.name:SetText(currency.name)
            Tint(row.name, ColorOf(ITEM_QUALITY_COLORS[currency.quality]))
            row.held:SetText(BreakUpLargeNumbers(currency.quantity))
            if currency.cap then
                row.earned:SetText(('%s / %s'):format(BreakUpLargeNumbers(currency.earned), BreakUpLargeNumbers(currency.cap)))
                if currency.earned >= currency.cap then
                    window:Paint(row.earned, 'positive')
                else
                    Tint(row.earned, unpack(WHITE))
                end
            else
                row.earned:SetText('')
            end
        end
    end
end

local DETAILS = { raid = RaidDetail, dungeons = KeysDetail, world = CurrenciesDetail }

local function BuildSlots(painting)
    local slots = CreateFrame('Frame', nil, painting.foot)
    slots:SetHeight(40)
    for index = 1, 3 do
        local slot = CreateFrame('Frame', nil, slots)
        slot:SetSize(SLOT_WIDTH, 40)
        slot:SetPoint('LEFT', (index - 1) * SLOT_WIDTH, 0)
        slot.value = PaintingText(slot, 22, WHITE)
        slot.value:SetPoint('TOPLEFT')
        slot.goal = PaintingText(slot, 12, QUIET)
        slot.goal:SetPoint('BOTTOMLEFT')
        slots[index] = slot
    end

    -- the reward link shows up before the item does
    local waiting = false
    local function WaitForItem(link)
        if waiting then return end
        local item = Item:CreateFromItemLink(link)
        if item:IsItemEmpty() then return end
        waiting = true
        item:ContinueOnItemLoad(function()
            waiting = false
            slots.Refresh()
        end)
    end

    function slots.Refresh()
        local activities = VaultActivities(painting.row.type)
        local unlocked, done = 0, 0
        for index, slot in ipairs(slots) do
            local activity = activities[index]
            slot:SetShown(activity ~= nil)
            if not activity then break end

            done = math.max(done, activity.progress)
            local isOpen = activity.progress >= activity.threshold
            slot.value:SetText(isOpen and '...' or '–')
            Tint(slot.value, unpack(isOpen and WHITE or QUIET))
            slot.goal:SetText(('%d / %d'):format(math.min(activity.progress, activity.threshold), activity.threshold))
            if isOpen then
                unlocked = unlocked + 1
                local link = C_WeeklyRewards.GetExampleRewardItemHyperlinks(activity.id)
                local itemLevel = link and C_Item.GetDetailedItemLevelInfo(link)
                if itemLevel then
                    slot.value:SetText(itemLevel)
                elseif link then
                    WaitForItem(link)
                end
                if activity.type == VaultType.Activities and activity.level > 0 then slot.goal:SetText('+' .. activity.level) end
            end
        end
        painting.note:SetText(('%d of %d unlocked'):format(unlocked, #slots))
        if painting.row.one then
            painting.about:SetText(done == 0 and 'Nothing done yet' or ('%d %s this week'):format(done, done == 1 and painting.row.one or painting.row.many))
        end
    end
    return slots
end

-- fades down to solid so the text has something to sit on
local function BuildShade(painting)
    local shades = {}
    for index, step in ipairs(SHADE_STEPS) do
        local shade = painting:CreateTexture(nil, 'BACKGROUND', nil, 2)
        shade:SetTexture(Widget.WHITE)
        shade:SetGradient('VERTICAL', CreateColor(DARK[1], DARK[2], DARK[3], step.bottomAlpha), CreateColor(DARK[1], DARK[2], DARK[3], step.topAlpha))
        shades[index] = shade
    end

    return function(height)
        for index, shade in ipairs(shades) do
            local step = SHADE_STEPS[index]
            shade:SetPoint('TOPLEFT', 0, -height * step.top)
            shade:SetPoint('BOTTOMRIGHT', painting, 'TOPRIGHT', 0, -height * step.bottom)
        end
    end
end

local function BuildPainting(parent, onOpen)
    local painting = CreateFrame('Button', nil, parent)
    local back = painting:CreateTexture(nil, 'BACKGROUND')
    back:SetAllPoints()
    back:SetColorTexture(DARK[1], DARK[2], DARK[3], 1)
    local picture = painting:CreateTexture(nil, 'BACKGROUND', nil, 1)
    picture:SetPoint('TOPLEFT')
    picture:SetPoint('TOPRIGHT')
    local PlaceShade = BuildShade(painting)

    local foot = CreateFrame('Frame', nil, painting)
    foot:SetPoint('BOTTOMLEFT', PAINTING_PAD, 24)
    foot:SetPoint('BOTTOMRIGHT', -PAINTING_PAD, 24)
    foot:SetHeight(1)
    painting.foot = foot

    local function Line(size, color, y)
        local label = PaintingText(foot, size, color)
        label:SetPoint('BOTTOMLEFT', 0, y)
        label:SetPoint('BOTTOMRIGHT', 0, y)
        return label
    end
    painting.note = Line(13, QUIET, 0)
    painting.about = Line(13, QUIET, 18)
    painting.name = Line(22, WHITE, 37)

    function painting:SetArt(art)
        self.art = art
        picture:SetTexture(art.texture)
    end

    function painting:Light()
        local light = self.open and 1 or (self:IsMouseOver() and 0.85 or 0.5)
        picture:SetVertexColor(light, light, light)
        picture:SetDesaturation(self.open and 0 or 0.3)
        foot:SetAlpha(light)
    end

    function painting:SetOpen(open)
        self.open = open
        self.detail:SetShown(open)
        self:Light()
    end

    function painting:Fit(width, height)
        self:SetSize(width, height)
        PlaceShade(height)

        local art = self.art
        local tall = height * art.share
        picture:SetHeight(tall)
        local across, down = width / (tall * art.shape), 1
        -- wider than the picture, so cut the bottom off instead
        if across > 1 then across, down = 1, 1 / across end
        local wide = art.right - art.left
        local left = art.left + (1 - across) * art.focus * wide
        picture:SetTexCoord(left, left + across * wide, art.top, art.top + (art.bottom - art.top) * down)
    end

    painting:SetScript('OnEnter', painting.Light)
    painting:SetScript('OnLeave', painting.Light)
    painting:SetScript('OnClick', function() onOpen(painting) end)
    return painting
end

-- paintings side by side, the open one gets the extra room
local function BuildAccordion(parent, openShare)
    local accordion = CreateFrame('Frame', nil, parent)
    local list = {}
    accordion.list = list

    function accordion.Fit()
        local count = 0
        for _, painting in ipairs(list) do
            if painting:IsShown() then count = count + 1 end
        end
        local width, height = accordion:GetSize()
        local share = (width - PAINTING_GAP * (count - 1)) / (count - 1 + openShare)
        local x = 0
        for _, painting in ipairs(list) do
            if painting:IsShown() then
                local wide = painting.open and share * openShare or share
                painting:SetPoint('TOPLEFT', x, 0)
                painting:Fit(wide, height)
                x = x + wide + PAINTING_GAP
            end
        end
    end

    function accordion.Open(chosen)
        for _, painting in ipairs(list) do painting:SetOpen(painting == chosen) end
        accordion.Fit()
    end
    return accordion
end

local function BuildVaultPainting(parent, row, onOpen)
    local painting = BuildPainting(parent, onOpen)
    painting.row = row
    painting.name:SetText(row.label)
    Tint(painting.note, unpack(GOLD))
    local art = row.art
    painting:SetArt({
        texture = art.file, share = 0.84, focus = art.focus, shape = SCREEN_SHAPE / (art.bottom - art.top),
        left = 0, right = 1, top = art.top, bottom = art.bottom,
    })

    painting.slots = BuildSlots(painting)
    painting.slots:SetPoint('BOTTOMLEFT', 0, 74)
    painting.slots:SetPoint('BOTTOMRIGHT', 0, 74)
    painting.detail = CreateFrame('Frame', nil, painting.foot)
    painting.detail:SetPoint('BOTTOMLEFT', painting.slots, 'TOPLEFT', 0, 20)
    painting.detail:SetPoint('BOTTOMRIGHT', painting.slots, 'TOPRIGHT', 0, 20)
    painting.RefreshDetail = DETAILS[row.key](painting)
    return painting
end

local function BuildPaintings(parent)
    local paintings = BuildAccordion(parent, 2.1)
    for index, row in ipairs(VAULT_ROWS) do
        local painting = BuildVaultPainting(paintings, row, paintings.Open)
        painting:SetOpen(row.key == 'dungeons')
        paintings.list[index] = painting
        paintings[row.key] = painting
    end
    paintings:SetScript('OnSizeChanged', paintings.Fit)

    function paintings.RefreshVault()
        for _, painting in ipairs(paintings.list) do painting.slots.Refresh() end
    end
    return paintings
end

local function SeasonRows()
    local best, timed, total = SeasonSummary()
    local rows = {
        { left = 'Best key in time', right = best > 0 and '+' .. best or 'None' },
        { left = 'Timed', right = ('%d of %d'):format(timed, total) },
    }
    local previous = PreviousSeasonScore()
    if previous > 0 then rows[3] = { left = 'Last season', right = tostring(previous) } end
    return rows
end

local function WeeklyRows()
    local rows = WeeklyHistoryRows()
    rows[#rows + 1] = { space = true }
    rows[#rows + 1] = { left = 'This season', right = tostring(#C_MythicPlus.GetRunHistory(true, false, true)) }
    return rows
end

local function OverallRows()
    return { { left = 'With your bags', right = tostring(math.floor(GetAverageItemLevel() + 0.5)) } }
end

local STATS = {
    { key = 'score', label = 'Mythic+ score', tip = SeasonRows },
    { key = 'itemLevel', label = 'Item level', tip = OverallRows },
    { key = 'runs', label = 'Runs this week', tip = WeeklyRows },
    { key = 'session', label = 'This session' },
}

-- these live in the empty bit of the menu, under Profiles
local function BuildStats(pageFrame)
    local stats = CreateFrame('Frame', nil, pageFrame)
    stats:SetPoint('BOTTOMLEFT', window.sidebar, 'BOTTOMLEFT', 26, 18)
    stats:SetSize(window.sidebar:GetWidth() - 52, #STATS * STAT_HEIGHT)

    local values = {}
    for index, stat in ipairs(STATS) do
        local cell = CreateFrame('Frame', nil, stats)
        cell:SetPoint('TOPLEFT', 0, -(index - 1) * STAT_HEIGHT)
        cell:SetPoint('TOPRIGHT', 0, -(index - 1) * STAT_HEIGHT)
        cell:SetHeight(STAT_HEIGHT)
        local value = kit.Text(cell, '', 22, 'text', nil, 'title')
        value:SetPoint('TOPLEFT')
        kit.Text(cell, stat.label, 12, 'muted'):SetPoint('TOPLEFT', 0, -23)
        values[stat.key] = value
        if stat.tip then
            cell:EnableMouse(true)
            cell:SetScript('OnEnter', function(self) Tip(self, stat.label, stat.tip()) end)
            cell:SetScript('OnLeave', Widget.HideTip)
        end
    end

    function stats.RefreshSession()
        values.session:SetText(SessionText())
    end

    function stats.Refresh()
        local score = math.floor(C_ChallengeMode.GetOverallDungeonScore())
        values.score:SetText(score)
        Tint(values.score, ColorOf(BUI.Tools.DungeonScoreColor(score)))
        local _, equipped = GetAverageItemLevel()
        values.itemLevel:SetText(math.floor(equipped + 0.5))
        local runs = WeeklyMplusCount()
        RecordWeeklyMplus(runs)
        values.runs:SetText(runs)
        stats.RefreshSession()
    end
    return stats
end

local function SortedCharacters(me)
    local list = {}
    for key, character in pairs(BUI.db.global.altOverview) do list[#list + 1] = { key = key, data = character } end
    table.sort(list, function(left, right)
        if (left.key == me) ~= (right.key == me) then return left.key == me end
        return left.data.lastSeen > right.data.lastSeen
    end)
    return list
end

local function About(character)
    local class = LOCALIZED_CLASS_NAMES_MALE[character.class]
    return character.realm ~= GetRealmName() and class .. ', ' .. character.realm or class
end

-- nobody shares a picture until the class runs out of them
local function GiveArt(people)
    local used, atlases = {}, {}
    for _, person in ipairs(people) do
        for _, art in ipairs(CLASS_ART[person.data.class]) do
            if art[1] == person.data.spec and not used[art[2]] then
                used[art[2]] = true
                atlases[person.key] = art[2]
            end
        end
    end
    for _, person in ipairs(people) do
        local arts = CLASS_ART[person.data.class]
        for _, art in ipairs(arts) do
            if not atlases[person.key] and not used[art[2]] then
                used[art[2]] = true
                atlases[person.key] = art[2]
            end
        end
        atlases[person.key] = atlases[person.key] or arts[1][2]
    end
    return atlases
end

local function TalentArt(name)
    local info = C_Texture.GetAtlasInfo('talents-background-' .. name)
    return {
        texture = info.file, share = 1, focus = 0.97, shape = info.width / info.height,
        left = info.leftTexCoord, right = info.rightTexCoord, top = info.topTexCoord, bottom = info.bottomTexCoord,
    }
end

-- a value with its label under it
local function Fact(parent, size, labelOnTop)
    local fact = CreateFrame('Frame', nil, parent)
    fact.value = PaintingText(fact, size, WHITE)
    fact.label = PaintingText(fact, 12, QUIET)
    fact.value:SetPoint(labelOnTop and 'BOTTOMLEFT' or 'TOPLEFT')
    fact.label:SetPoint(labelOnTop and 'TOPLEFT' or 'BOTTOMLEFT')
    fact:SetHeight(size + 16)

    function fact:Set(value, label)
        self.value:SetText(value)
        self.label:SetText(label)
        self:SetWidth(math.max(self.value:GetStringWidth(), self.label:GetStringWidth()))
    end
    return fact
end

local function PlaceFacts(facts, bottom)
    local x = 0
    for _, fact in ipairs(facts) do
        if fact:IsShown() then
            fact:SetPoint('BOTTOMLEFT', x, bottom)
            x = x + fact:GetWidth() + 26
        end
    end
end

local function BuildCharacterPainting(parent, onOpen)
    local painting = BuildPainting(parent, onOpen)
    local detail = CreateFrame('Frame', nil, painting.foot)
    detail:SetPoint('BOTTOMLEFT', 0, 74)
    detail:SetPoint('BOTTOMRIGHT', 0, 74)
    detail:SetHeight(1)
    painting.detail = detail

    local score, itemLevel, keystone = Fact(detail, 26), Fact(detail, 26), Fact(detail, 26)
    local vault = { Fact(detail, 14, true), Fact(detail, 14, true), Fact(detail, 14, true) }
    local away = PaintingText(detail, 13, QUIET)
    away:SetPoint('BOTTOMLEFT')
    away:SetText('Not logged in this week')

    function painting:ShowCharacter(character, art, seen, thisWeek)
        self:SetArt(TalentArt(art))
        self.name:SetText(character.name)
        Tint(self.name, ColorOf(RAID_CLASS_COLORS[character.class]))
        self.about:SetText(About(character))
        self.note:SetText(seen)

        score:SetShown(character.score > 0)
        score:Set(character.score, 'Mythic+ score')
        Tint(score.value, ColorOf(BUI.Tools.DungeonScoreColor(character.score)))
        itemLevel:SetShown(character.ilvl > 0)
        itemLevel:Set(character.ilvl, 'Item level')
        local hasKey = thisWeek and character.keyLevel ~= nil
        keystone:SetShown(hasKey)
        if hasKey then keystone:Set('+' .. character.keyLevel, character.keyMap) end

        away:SetShown(not thisWeek)
        for index, fact in ipairs(vault) do
            fact:SetShown(thisWeek)
            fact:Set(character.vault[index] .. ' / 3', VAULT_ROWS[index].label)
        end
        PlaceFacts(vault, 0)
        PlaceFacts({ score, itemLevel, keystone }, thisWeek and 48 or 32)
    end
    return painting
end

-- the ones you haven't touched in ages
local function BuildResting(parent)
    local resting = CreateFrame('Frame', nil, parent)
    local spots = {}
    for index = 1, RESTING.most do
        local spot = CreateFrame('Frame', nil, resting)
        spot:SetHeight(RESTING.height)
        spot.name = kit.Text(spot, '', 13, 'text')
        spot.name:SetPoint('TOPLEFT')
        spot.name:SetPoint('TOPRIGHT', -6, 0)
        spot.name:SetWordWrap(false)
        spot.seen = kit.Text(spot, '', 12, 'muted')
        spot.seen:SetPoint('TOPLEFT', 0, -16)
        spot:EnableMouse(true)
        spot:SetScript('OnEnter', function(self)
            local character = self.character
            local rows = { { left = About(character), right = '' } }
            if character.ilvl > 0 then rows[#rows + 1] = { left = 'Item level', right = tostring(character.ilvl) } end
            if character.score > 0 then rows[#rows + 1] = { left = 'Mythic+ score', right = tostring(character.score) } end
            Tip(self, character.name, rows)
        end)
        spot:SetScript('OnLeave', Widget.HideTip)
        spots[index] = spot
    end

    resting:SetScript('OnSizeChanged', function(_, width)
        local across = width / RESTING.across
        for index, spot in ipairs(spots) do
            local column = (index - 1) % RESTING.across
            spot:SetPoint('TOPLEFT', column * across, -math.floor((index - 1) / RESTING.across) * RESTING.height)
            spot:SetWidth(across)
        end
    end)

    -- hands back how much room it needs
    function resting:ShowPeople(people, now)
        for index, spot in ipairs(spots) do
            local person = people[index]
            spot:SetShown(person ~= nil)
            if person then
                spot.character = person.data
                spot.name:SetText(person.data.name)
                Tint(spot.name, ColorOf(RAID_CLASS_COLORS[person.data.class]))
                spot.seen:SetText(FormatAgo(now - person.data.lastSeen))
            end
        end
        local lines = math.ceil(math.min(#people, #spots) / RESTING.across)
        self:SetHeight(math.max(1, lines * RESTING.height))
        return lines > 0 and lines * RESTING.height + RESTING.pad * 2 or 0
    end
    return resting
end

local function BuildCharacters(parent)
    local characters = CreateFrame('Frame', nil, parent)
    local paintings = BuildAccordion(characters, 2.8)
    paintings:SetPoint('TOPLEFT')
    for index = 1, PLAYED do
        local painting = BuildCharacterPainting(paintings, paintings.Open)
        painting:SetOpen(index == 1)
        paintings.list[index] = painting
    end
    paintings:SetScript('OnSizeChanged', paintings.Fit)
    local resting = BuildResting(characters)
    resting:SetPoint('BOTTOMLEFT', PAINTING_PAD, RESTING.pad)
    resting:SetPoint('BOTTOMRIGHT', -PAINTING_PAD, RESTING.pad)

    function characters.Refresh()
        SnapshotCurrentChar()
        local me = CharacterKey()
        local now = time()
        local lastReset = now + C_DateAndTime.GetSecondsUntilWeeklyReset() - 7 * 86400
        local played, rest = {}, {}
        for index, person in ipairs(SortedCharacters(me)) do
            local list = index <= PLAYED and played or rest
            list[#list + 1] = person
        end

        local art = GiveArt(played)
        for index, painting in ipairs(paintings.list) do
            local person = played[index]
            painting:SetShown(person ~= nil)
            if person then
                local isMe = person.key == me
                local seen = isMe and 'Now' or FormatAgo(now - person.data.lastSeen)
                painting:ShowCharacter(person.data, art[person.key], seen, isMe or person.data.lastSeen >= lastReset)
            end
        end
        paintings:SetPoint('BOTTOMRIGHT', 0, resting:ShowPeople(rest, now))
        paintings.Fit()
    end
    return characters
end

local function BuildTop(pageFrame, onSelect)
    local top = CreateFrame('Frame', nil, pageFrame)
    top:SetPoint('TOPLEFT')
    top:SetPoint('TOPRIGHT')
    top:SetHeight(TOP_HEIGHT)
    kit.Text(top, 'Welcome back, ' .. UnitName('player'), 24, 'text', nil, 'title'):SetPoint('LEFT', TOP_INSET, 0)

    local tabs = {}
    local selected = 1
    local function PaintTabs()
        for index, tab in ipairs(tabs) do
            window:Paint(tab.label, (index == selected or tab:IsMouseOver()) and 'text' or 'muted')
        end
    end

    local characterCount = 0
    for _ in pairs(BUI.db.global.altOverview) do characterCount = characterCount + 1 end
    for index, text in ipairs({ 'Overview', 'Characters (' .. characterCount .. ')' }) do
        local tab = CreateFrame('Button', nil, top)
        tab.label = kit.Text(tab, text, 14, 'muted', nil, 'title')
        tab.label:SetPoint('CENTER')
        tab:SetSize(math.ceil(tab.label:GetStringWidth()), 28)
        tab:SetScript('OnEnter', PaintTabs)
        tab:SetScript('OnLeave', PaintTabs)
        tab:SetScript('OnClick', function()
            selected = index
            PaintTabs()
            onSelect(index)
        end)
        tabs[index] = tab
    end
    tabs[2]:SetPoint('RIGHT', -TOP_INSET, 0)
    tabs[1]:SetPoint('RIGHT', tabs[2], 'LEFT', -24, 0)
    PaintTabs()
end

local function BuildDashboard(pageFrame)
    window = BUI.PageEngine.window
    kit = Layout.TableKit(window)
    SnapshotCurrentChar()

    local stats = BuildStats(pageFrame)
    local paintings = BuildPaintings(pageFrame)
    paintings:SetPoint('TOPLEFT', 0, -TOP_HEIGHT)
    paintings:SetPoint('BOTTOMRIGHT')
    local characters = BuildCharacters(pageFrame)
    characters:SetPoint('TOPLEFT', 0, -TOP_HEIGHT)
    characters:SetPoint('BOTTOMRIGHT')
    characters:Hide()

    BuildTop(pageFrame, function(index)
        paintings:SetShown(index == 1)
        characters:SetShown(index == 2)
    end)

    local raid, dungeons, world = paintings.raid.RefreshDetail, paintings.dungeons.RefreshDetail, paintings.world.RefreshDetail
    local everything = { stats.Refresh, paintings.RefreshVault, raid, dungeons, world, characters.Refresh }
    local refreshes = {
        PLAYER_EQUIPMENT_CHANGED = { stats.Refresh },
        PLAYER_AVG_ITEM_LEVEL_UPDATE = { stats.Refresh },
        CHALLENGE_MODE_COMPLETED = { stats.Refresh, dungeons },
        CHALLENGE_MODE_MAPS_UPDATE = { stats.Refresh, dungeons },
        WEEKLY_REWARDS_UPDATE = { stats.Refresh, paintings.RefreshVault },
        UPDATE_INSTANCE_INFO = { raid },
        BOSS_KILL = { raid },
        CURRENCY_DISPLAY_UPDATE = { world },
    }

    pageFrame:SetScript('OnEvent', function(_, event)
        for _, refresh in ipairs(refreshes[event]) do pendingRefresh[refresh] = true end
        FlushRefresh()
    end)

    local sessionTicker
    pageFrame:SetScript('OnShow', function(self)
        for event in pairs(refreshes) do self:RegisterEvent(event) end
        C_MythicPlus.RequestMapInfo()
        RequestRaidInfo()
        for _, refresh in ipairs(everything) do refresh() end
        sessionTicker = C_Timer.NewTicker(SESSION_TICK, stats.RefreshSession)
    end)
    pageFrame:SetScript('OnHide', function(self)
        self:UnregisterAllEvents()
        if sessionTicker then sessionTicker:Cancel() end
        sessionTicker = nil
    end)
end

BUI.PageEngine.RegisterPage('dashboard', {
    title = 'Dashboard',
    buttonText = 'Dashboard',
    icon = 'dashboard',
    OnBuild = BuildDashboard,
})
