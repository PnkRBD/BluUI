local _, BUI = ...

local BUILib = BUI.BUILibClient
local Layout, Widget = BUILib.Layout, BUILib.Widget
local VaultType = Enum.WeeklyRewardChestThresholdType

local TOP = { height = 46, inset = 22, gap = 20 }
local STAT_HEIGHT = 43
local PAINTING = { pad = 20, gap = 2 }
local SCREEN_SHAPE = 16 / 9
local PLAYED = 5
local RESTING = { most = 16, across = 8, height = 38, pad = 18 }
local ROSTER = { width = 332, row = 32, most = 15, cross = 10, inset = 4 }
local SLOT_WIDTH = 68
local KEY_ROWS = 8
local CURRENCY_ROWS = 12
local WEEKS_KEPT = 8
local WEEK = 7 * SECONDS_PER_DAY
local SESSION_GAP = 120

local DARK = CreateColor(0.027, 0.031, 0.047)
local WHITE = CreateColor(1, 1, 1)
local QUIET = CreateColor(1, 1, 1, 0.62)

local SHADES = {
	{ top = 0.22, bottom = 0.58, topAlpha = 0, bottomAlpha = 0.8 },
	{ top = 0.58, bottom = 0.84, topAlpha = 0.8, bottomAlpha = 1 },
	{ top = 0.84, bottom = 1, topAlpha = 1, bottomAlpha = 1 },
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
	{ label = 'Normal', short = 'N', color = CreateColor(0.35, 0.85, 0.35) },
	{ label = 'Heroic', short = 'H', color = CreateColor(0.25, 0.6, 1) },
	{ label = 'Mythic', short = 'M', color = CreateColor(0.7, 0.4, 0.95) },
}
local LOCKOUT_DIFFICULTIES = { [14] = 1, [15] = 2, [16] = 3 }

-- loading screens. top and bottom cut off the black bars baked into the file.
-- swap the raid and dungeon ones when the season changes
local VAULT_ROWS = {
	{ key = 'raid', type = VaultType.Raid, label = 'Raid', art = { file = 8039537, top = 0.165, bottom = 0.835, focus = 0.62 } },
	{ key = 'dungeons', type = VaultType.Activities, label = 'Dungeons', one = 'run', many = 'runs', art = { file = 2061464, top = 0.3, bottom = 0.84, focus = 0.52 } },
	{ key = 'world', type = VaultType.World, label = 'World', one = 'activity', many = 'activities', art = { file = 7816620, top = 0.165, bottom = 0.835, focus = 0.66 } },
}

local PVP_CURRENCIES = {
	[Constants.CurrencyConsts.CONQUEST_CURRENCY_ID] = true,
	[Constants.CurrencyConsts.HONOR_CURRENCY_ID] = true,
	[Constants.CurrencyConsts.ACCOUNT_WIDE_HONOR_CURRENCY_ID] = true,
}
local CREST_TIERS = { 'veteran', 'champion', 'hero', 'myth' }
local TRACKED_CURRENCIES = { 'manaflux' }
local HIDDEN_CURRENCIES = { 'adventurer', 'voidlight marl' }

local START_PAGES = { { value = 1, text = 'Overview' }, { value = 2, text = 'Characters' } }

local window, kit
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
	seconds = math.round(seconds)
	return ('%d:%02d'):format(math.floor(seconds / 60), seconds % 60)
end

local function Ago(moment)
	local seconds = time() - moment
	if seconds < 90 then return 'Now' end
	if seconds < 3600 then return ('%dm ago'):format(math.floor(seconds / 60)) end
	if seconds < SECONDS_PER_DAY then return ('%dh ago'):format(math.floor(seconds / 3600)) end
	return ('%dd ago'):format(math.floor(seconds / SECONDS_PER_DAY))
end

local function NextReset()
	return RoundToNearestMultiple(time() + C_DateAndTime.GetSecondsUntilWeeklyReset(), 3600)
end

local function UnlockedCount(activities)
	local count = 0
	for _, activity in ipairs(activities) do
		if activity.progress >= activity.threshold then count = count + 1 end
	end
	return count
end

local function DoneCount(activities)
	local done = 0
	for _, activity in ipairs(activities) do done = math.max(done, activity.progress) end
	return done
end

local function FindWord(name, words)
	name = name:lower()
	for index, word in ipairs(words) do
		if name:find(word, 1, true) then return index end
	end
end

-- closed headers hide their currencies, so open them all and put them back after
local function OpenHeaders()
	local opened = {}
	local index = 1
	while index <= C_CurrencyInfo.GetCurrencyListSize() do
		local currency = C_CurrencyInfo.GetCurrencyListInfo(index)
		if currency.isHeader and not currency.isHeaderExpanded then
			C_CurrencyInfo.ExpandCurrencyList(index, true)
			opened[currency.name] = true
		end
		index = index + 1
	end
	return opened
end

local function CloseHeaders(opened)
	for index = C_CurrencyInfo.GetCurrencyListSize(), 1, -1 do
		local currency = C_CurrencyInfo.GetCurrencyListInfo(index)
		if currency.isHeader and opened[currency.name] then C_CurrencyInfo.ExpandCurrencyList(index, false) end
	end
end

local function ReadCurrencyList()
	local capped, crests, extras = {}, {}, {}
	local headers, inPvP = 0, false
	for index = 1, C_CurrencyInfo.GetCurrencyListSize() do
		local currency = C_CurrencyInfo.GetCurrencyListInfo(index)
		if currency.isHeader then
			headers = headers + 1
			inPvP = currency.name == PLAYER_V_PLAYER or currency.name == PVP or currency.name == PVP_LABEL_PVP
		elseif not inPvP and not PVP_CURRENCIES[currency.currencyID] and not FindWord(currency.name, HIDDEN_CURRENCIES) then
			if headers == 1 or FindWord(currency.name, TRACKED_CURRENCIES) then
				table.insert(extras, currency.currencyID)
			elseif currency.useTotalEarnedForMaxQty and currency.maxQuantity > 0 then
				table.insert(capped, currency)
				if currency.name:lower():find('crest', 1, true) then table.insert(crests, currency) end
			end
		end
	end
	return #crests > 0 and crests or capped, extras
end

local function CrestOrder(left, right)
	local leftTier = FindWord(left.name, CREST_TIERS) or #CREST_TIERS + 1
	local rightTier = FindWord(right.name, CREST_TIERS) or #CREST_TIERS + 1
	if leftTier ~= rightTier then return leftTier < rightTier end
	if left.quality ~= right.quality then return left.quality < right.quality end
	return left.name < right.name
end

local seasonCurrencies = {}
local nextCurrencyScan = 0

local function FindSeasonCurrencies()
	if GetTime() < nextCurrencyScan then return end
	nextCurrencyScan = GetTime() + 30

	local opened = OpenHeaders()
	local crests, extras = ReadCurrencyList()
	CloseHeaders(opened)

	table.sort(crests, CrestOrder)
	for _, crest in ipairs(crests) do table.insert(seasonCurrencies, crest.currencyID) end
	tAppendAll(seasonCurrencies, extras)
end

local function SeasonCurrencies()
	if #seasonCurrencies == 0 then FindSeasonCurrencies() end

	local currencies = {}
	for index, currencyID in ipairs(seasonCurrencies) do
		local currency = C_CurrencyInfo.GetCurrencyInfo(currencyID)
		currency.earned, currency.cap, currency.weekly = BUI.Currency.Progress(currencyID, currency)
		currencies[index] = currency
	end
	return currencies
end

local bossNames = {}
local function BossNames(mapID)
	if bossNames[mapID] then return bossNames[mapID] end
	local journalID = C_EncounterJournal.GetInstanceForGameMap(mapID)
	if not journalID then return end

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

local function ScoreProfile()
	return RaiderIO and RaiderIO.GetProfile('player')
end

local function ScoredRaid()
	local profile = ScoreProfile()
	local raids = profile and profile.raidProfile
	if not raids then return end

	local current = {}
	for _, summary in ipairs(raids.raidProgress) do
		if summary.current then current[summary.raid] = true end
	end

	local raid
	for _, entry in ipairs(raids.progress) do
		local source = entry.raid
		if current[source] and (not raid or raid.mapID == source.mapId) then
			raid = raid or { name = source.name, mapID = source.mapId, bossCount = source.bossCount, bosses = BossNames(source.mapId), kills = {} }
			-- it's their table, don't write in it
			raid.kills[entry.difficulty] = CopyTable(entry.killsPerBoss)
		end
	end
	return raid
end

local function LockedRaid()
	local raids, best = {}, nil
	for instance = 1, GetNumSavedInstances() do
		local name, _, _, difficultyID, locked, extended, _, _, _, _, bossCount, killed, _, mapID = GetSavedInstanceInfo(instance)
		local difficulty = LOCKOUT_DIFFICULTIES[difficultyID]
		if difficulty and (locked or extended) then
			local raid = raids[name] or { name = name, mapID = mapID, bossCount = bossCount, bosses = {}, kills = {}, total = 0, thisWeek = true }
			raids[name] = raid
			raid.total = raid.total + killed

			local kills = {}
			for boss = 1, bossCount do
				local bossName, _, isKilled = GetSavedInstanceEncounterInfo(instance, boss)
				raid.bosses[boss] = bossName
				kills[boss] = isKilled and 1 or 0
			end
			raid.kills[difficulty] = kills
			if not best or raid.total > best.total then best = raid end
		end
	end
	return best
end

-- the lockout knows about tonight, the score addon doesn't yet
local function AddLockout(raid, lockout)
	raid.bosses = raid.bosses or lockout.bosses
	raid.bossCount = math.max(raid.bossCount, lockout.bossCount)

	local order = tInvert(raid.bosses)
	for difficulty, lockoutKills in pairs(lockout.kills) do
		local kills = raid.kills[difficulty] or {}
		raid.kills[difficulty] = kills
		for index, count in ipairs(lockoutKills) do
			local boss = order[lockout.bosses[index]] or index
			kills[boss] = math.max(kills[boss] or 0, count)
		end
	end
end

local function RaidProgress()
	local raid, lockout = ScoredRaid(), LockedRaid()
	if not raid then return lockout end

	if lockout and lockout.mapID == raid.mapID then AddLockout(raid, lockout) end
	return raid
end

local function HasKilled(raid, difficulty, boss)
	local kills = raid.kills[difficulty]
	return kills and (kills[boss] or 0) > 0
end

local function KilledCount(raid, difficulty)
	local count = 0
	for boss = 1, raid.bossCount do
		if HasKilled(raid, difficulty, boss) then count = count + 1 end
	end
	return count
end

local function SaveCharacter()
	local characters = BUI.db.global.altOverview
	local key = CharacterKey()
	local _, equipped = GetAverageItemLevel()
	local itemLevel = math.round(equipped)
	-- zero for a moment after login
	if itemLevel == 0 and characters[key] then itemLevel = characters[key].ilvl end

	local keyLevel = C_MythicPlus.GetOwnedKeystoneLevel()
	local keyMap = C_MythicPlus.GetOwnedKeystoneChallengeMapID()
	local vault = {}
	for index, row in ipairs(VAULT_ROWS) do vault[index] = UnlockedCount(C_WeeklyRewards.GetActivities(row.type)) end

	characters[key] = {
		name = UnitName('player'),
		realm = GetRealmName(),
		class = UnitClassBase('player'),
		spec = PlayerUtil.GetCurrentSpecID(),
		ilvl = itemLevel,
		score = math.round(C_ChallengeMode.GetOverallDungeonScore()),
		keyLevel = keyMap and keyLevel,
		keyMap = keyMap and C_ChallengeMode.GetMapUIInfo(keyMap),
		vault = vault,
		lastSeen = time(),
	}
end

local function WeekHistory()
	local everyone = BUI.db.global.weeklyMplusHistory
	local key = CharacterKey()
	everyone[key] = everyone[key] or {}
	return everyone[key]
end

local function NewestFirst(history)
	local resets = GetKeysArray(history)
	table.sort(resets, function(left, right) return left > right end)
	return resets
end

local function SaveWeek(runs)
	local history = WeekHistory()
	local reset = NextReset()
	history[reset] = math.max(runs, history[reset] or 0)

	local resets = NewestFirst(history)
	for index = WEEKS_KEPT + 1, #resets do history[resets[index]] = nil end
end

local function KeyUpgrades(duration, limit)
	if duration > limit then return 0 end
	if duration <= limit * 0.6 then return 3 end
	if duration <= limit * 0.8 then return 2 end
	return 1
end

local function BestRuns()
	local runs = {}
	for _, mapID in ipairs(C_ChallengeMode.GetMapTable()) do
		local best, overtime = C_MythicPlus.GetSeasonBestForMap(mapID)
		if overtime and (not best or overtime.dungeonScore > best.dungeonScore) then best = overtime end
		if best then
			local name, _, limit = C_ChallengeMode.GetMapUIInfo(mapID)
			table.insert(runs, {
				name = name,
				level = best.level,
				score = best.dungeonScore,
				duration = best.durationSec,
				spare = limit - best.durationSec,
				upgrades = KeyUpgrades(best.durationSec, limit),
			})
		end
	end
	table.sort(runs, function(left, right)
		if left.level ~= right.level then return left.level > right.level end
		return left.score > right.score
	end)
	return runs
end

local function Tint(region, color)
	window:Paint(region, function() region:SetTextColor(color:GetRGBA()) end)
end

local function AddTip(owner, Title, Rows)
	owner:EnableMouseMotion(true)
	owner:SetScript('OnEnter', function()
		Widget.ShowTipRows(owner, Title(), Rows(), { anchor = 'RIGHT', window = window })
	end)
	owner:SetScript('OnLeave', Widget.HideTip)
end

-- text on a painting stays light no matter the theme
local function PaintingText(parent, size, color)
	local label = kit.Shadowed(parent, '', size)
	label:SetWordWrap(false)
	Tint(label, color)
	return label
end

local function RightColumn(row, right, width)
	local label = PaintingText(row, 13, WHITE)
	label:SetPoint('RIGHT', -right, 0)
	label:SetWidth(width)
	label:SetJustifyH('RIGHT')
	return label
end

local function NameColumn(row, neighbour)
	local label = PaintingText(row, 13, WHITE)
	label:SetPoint('LEFT')
	label:SetPoint('RIGHT', neighbour, 'LEFT', -10, 0)
	return label
end

local function DetailRows(detail, count, height, Build)
	local rows = {}
	for index = 1, count do
		local row = CreateFrame('Frame', nil, detail)
		row:SetHeight(height)
		row:SetPoint('TOPLEFT', 0, -(index - 1) * height)
		row:SetPoint('TOPRIGHT', 0, -(index - 1) * height)
		Build(row, index)
		rows[index] = row
	end

	return function(list, Fill)
		for index, row in ipairs(rows) do
			row:SetShown(list[index] ~= nil)
			if list[index] then Fill(row, list[index], index) end
		end
		detail:SetHeight(math.max(1, math.min(#list, count) * height))
	end
end

local function BossRows(raid)
	local rows = {}
	local dim = CreateColor(window:Color('faint'))
	for boss = 1, raid.bossCount do
		local marks = {}
		for index, difficulty in ipairs(RAID_DIFFICULTIES) do
			local color = HasKilled(raid, index, boss) and difficulty.color or dim
			marks[index] = color:WrapTextInColorCode(difficulty.short)
		end
		rows[boss] = { left = raid.bosses and raid.bosses[boss] or 'Boss ' .. boss, right = table.concat(marks, ' ') }
	end
	return rows
end

local function RaidDetail(painting)
	local raid
	local ShowRows = DetailRows(painting.detail, #RAID_DIFFICULTIES, 26, function(row, index)
		local name = PaintingText(row, 13, RAID_DIFFICULTIES[index].color)
		name:SetPoint('LEFT')
		name:SetText(RAID_DIFFICULTIES[index].label)
		row.count = PaintingText(row, 13, QUIET)
		row.count:SetPoint('LEFT', 62, 0)

		AddTip(row, function() return raid.name end, function() return BossRows(raid) end)
	end)

	return function()
		raid = RaidProgress()
		if not raid then
			ShowRows({})
			painting.about:SetText('No raid data yet')
			return
		end

		painting.about:SetText(raid.thisWeek and raid.name .. ', this week' or raid.name)
		ShowRows(RAID_DIFFICULTIES, function(row, _, difficulty)
			local killed = KilledCount(raid, difficulty)
			row.count:SetText(('%d / %d'):format(killed, raid.bossCount))
			Tint(row.count, killed > 0 and WHITE or QUIET)
		end)
	end
end

local function KeysDetail(painting)
	local ShowRows = DetailRows(painting.detail, KEY_ROWS, 22, function(row)
		row.spare = RightColumn(row, 0, 60)
		row.time = RightColumn(row, 80, 60)
		row.key = RightColumn(row, 160, 60)
		row.name = NameColumn(row, row.key)
	end)

	local function FillRow(row, run)
		row.name:SetText(run.name)
		row.key:SetText(('+'):rep(run.upgrades) .. run.level)
		Tint(row.key, run.upgrades > 0 and BUI.Tools.KeystoneLevelColor(run.level) or QUIET)
		row.time:SetText(Clock(run.duration))
		row.spare:SetText(run.spare >= 0 and Clock(run.spare) or '+' .. Clock(-run.spare))
		window:Paint(row.spare, run.spare >= 0 and 'positive' or 'danger')
	end

	return function() ShowRows(BestRuns(), FillRow) end
end

local function CurrenciesDetail(painting)
	local ShowRows = DetailRows(painting.detail, CURRENCY_ROWS, 22, function(row)
		row.held = RightColumn(row, 0, 60)
		row.earned = RightColumn(row, 70, 100)
		row.name = NameColumn(row, row.earned)

		AddTip(row, function() return row.currency.name end, function()
			local currency = row.currency
			local rows = { { left = 'Held', right = BreakUpLargeNumbers(currency.quantity) } }
			if currency.cap then
				rows[2] = { left = currency.weekly and 'Earned this week' or 'Earned this season', right = row.earned:GetText() }
			end
			return rows
		end)
	end)

	local function FillRow(row, currency)
		row.currency = currency
		row.name:SetText(currency.name)
		Tint(row.name, ITEM_QUALITY_COLORS[currency.quality].color)
		row.held:SetText(BreakUpLargeNumbers(currency.quantity))
		row.earned:SetText('')
		if not currency.cap then return end

		row.earned:SetText(('%s / %s'):format(BreakUpLargeNumbers(currency.earned), BreakUpLargeNumbers(currency.cap)))
		if currency.earned >= currency.cap then
			window:Paint(row.earned, 'positive')
		else
			Tint(row.earned, WHITE)
		end
	end

	return function() ShowRows(SeasonCurrencies(), FillRow) end
end

local DETAILS = { raid = RaidDetail, dungeons = KeysDetail, world = CurrenciesDetail }

local VaultSlots = {}

-- the reward link shows up before the item does
function VaultSlots:WaitForItem(link)
	if self.waiting then return end
	local item = Item:CreateFromItemLink(link)
	if item:IsItemEmpty() then return end

	self.waiting = true
	item:ContinueOnItemLoad(function()
		self.waiting = false
		self:Refresh()
	end)
end

function VaultSlots:FillSlot(slot, activity)
	local isOpen = activity.progress >= activity.threshold
	slot.value:SetText(isOpen and '...' or '–')
	Tint(slot.value, isOpen and WHITE or QUIET)
	slot.goal:SetText(('%d / %d'):format(math.min(activity.progress, activity.threshold), activity.threshold))
	if not isOpen then return end

	if activity.type == VaultType.Activities and activity.level > 0 then slot.goal:SetText('+' .. activity.level) end
	local link = C_WeeklyRewards.GetExampleRewardItemHyperlinks(activity.id)
	local itemLevel = link and C_Item.GetDetailedItemLevelInfo(link)
	if itemLevel then
		slot.value:SetText(itemLevel)
	elseif link then
		self:WaitForItem(link)
	end
end

function VaultSlots:Refresh()
	local painting, row = self.painting, self.painting.row
	local activities = C_WeeklyRewards.GetActivities(row.type)
	table.sort(activities, function(left, right) return left.index < right.index end)
	for index, slot in ipairs(self) do
		slot:SetShown(activities[index] ~= nil)
		if activities[index] then self:FillSlot(slot, activities[index]) end
	end

	painting.note:SetText(('%d of %d unlocked'):format(UnlockedCount(activities), #self))
	if not row.one then return end
	local done = DoneCount(activities)
	painting.about:SetText(done == 0 and 'Nothing done yet' or ('%d %s this week'):format(done, done == 1 and row.one or row.many))
end

local function BuildSlots(painting)
	local slots = Mixin(CreateFrame('Frame', nil, painting.foot), VaultSlots)
	slots.painting = painting
	slots:SetHeight(40)
	slots:SetPoint('BOTTOMLEFT', 0, 74)
	slots:SetPoint('BOTTOMRIGHT', 0, 74)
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
	return slots
end

local Painting = {}

function Painting:SetArt(art)
	self.art = art
	self.picture:SetTexture(art.texture)
end

function Painting:Light()
	local light = self.open and 1 or self:IsMouseOver() and 0.85 or 0.5
	self.picture:SetVertexColor(light, light, light)
	self.picture:SetDesaturation(self.open and 0 or 0.3)
	self.foot:SetAlpha(light)
end

function Painting:SetOpen(open)
	self.open = open
	self.detail:SetShown(open)
	self:Light()
end

function Painting:Fit(width, height)
	self:SetSize(width, height)
	for index, shade in ipairs(self.shades) do
		shade:SetPoint('TOPLEFT', 0, -height * SHADES[index].top)
		shade:SetPoint('BOTTOMRIGHT', self, 'TOPRIGHT', 0, -height * SHADES[index].bottom)
	end

	-- a lot of them gets narrow, and the name needs the room
	local pad = math.min(PAINTING.pad, width / 10)
	self.foot:SetPoint('BOTTOMLEFT', pad, 24)
	self.foot:SetPoint('BOTTOMRIGHT', -pad, 24)

	local art = self.art
	local tall = height * art.share
	self.picture:SetHeight(tall)
	local across, down = width / (tall * art.shape), 1
	-- wider than the picture, so cut the bottom off instead
	if across > 1 then across, down = 1, 1 / across end
	local wide = art.right - art.left
	local left = art.left + (1 - across) * art.focus * wide
	self.picture:SetTexCoord(left, left + across * wide, art.top, art.top + (art.bottom - art.top) * down)
end

local function FootLine(foot, size, color, bottom)
	local label = PaintingText(foot, size, color)
	label:SetPoint('BOTTOMLEFT', 0, bottom)
	label:SetPoint('BOTTOMRIGHT', 0, bottom)
	return label
end

local function BuildPainting(accordion)
	local painting = Mixin(CreateFrame('Button', nil, accordion), Painting)
	local back = painting:CreateTexture(nil, 'BACKGROUND')
	back:SetAllPoints()
	back:SetColorTexture(DARK:GetRGB())
	painting.picture = painting:CreateTexture(nil, 'BACKGROUND', nil, 1)
	painting.picture:SetPoint('TOPLEFT')
	painting.picture:SetPoint('TOPRIGHT')

	-- fades down to solid so the text has something to sit on
	painting.shades = {}
	for index, step in ipairs(SHADES) do
		local shade = painting:CreateTexture(nil, 'BACKGROUND', nil, 2)
		shade:SetTexture(Widget.WHITE)
		shade:SetGradient('VERTICAL', CreateColor(DARK.r, DARK.g, DARK.b, step.bottomAlpha), CreateColor(DARK.r, DARK.g, DARK.b, step.topAlpha))
		painting.shades[index] = shade
	end

	local foot = CreateFrame('Frame', nil, painting)
	foot:SetHeight(1)
	painting.foot = foot
	painting.note = FootLine(foot, 13, QUIET, 0)
	painting.about = FootLine(foot, 13, QUIET, 18)
	painting.name = FootLine(foot, 22, WHITE, 37)
	painting.detail = CreateFrame('Frame', nil, foot)

	painting:SetScript('OnEnter', painting.Light)
	painting:SetScript('OnLeave', painting.Light)
	painting:SetScript('OnClick', function() accordion:Open(painting) end)
	table.insert(accordion.paintings, painting)
	return painting
end

local Accordion = {}

function Accordion:Fit()
	local count = 0
	for _, painting in ipairs(self.paintings) do
		if painting:IsShown() then count = count + 1 end
	end

	local width, height = self:GetSize()
	-- the window has no size yet the first time around
	if height <= 0 then return end
	local share = (width - PAINTING.gap * (count - 1)) / (count - 1 + self.openShare)
	local x = 0
	for _, painting in ipairs(self.paintings) do
		if painting:IsShown() then
			local wide = painting.open and share * self.openShare or share
			painting:SetPoint('TOPLEFT', x, 0)
			painting:Fit(wide, height)
			x = x + wide + PAINTING.gap
		end
	end
end

function Accordion:Open(chosen)
	for _, painting in ipairs(self.paintings) do painting:SetOpen(painting == chosen) end
	self:Fit()
end

local function BuildAccordion(parent, openShare)
	local accordion = Mixin(CreateFrame('Frame', nil, parent), Accordion)
	accordion.paintings = {}
	accordion.openShare = openShare
	return accordion
end

local function BuildVaultPainting(accordion, row)
	local painting = BuildPainting(accordion)
	local art = row.art
	painting.row = row
	painting.name:SetText(row.label)
	Tint(painting.note, WHITE)
	painting:SetArt({
		texture = art.file, share = 0.84, focus = art.focus, shape = SCREEN_SHAPE / (art.bottom - art.top),
		left = 0, right = 1, top = art.top, bottom = art.bottom,
	})

	painting.slots = BuildSlots(painting)
	painting.detail:SetPoint('BOTTOMLEFT', painting.slots, 'TOPLEFT', 0, 20)
	painting.detail:SetPoint('BOTTOMRIGHT', painting.slots, 'TOPRIGHT', 0, 20)
	painting.RefreshDetail = DETAILS[row.key](painting)
	return painting
end

local function BuildOverview(parent)
	local overview = BuildAccordion(parent, 2.1)
	for _, row in ipairs(VAULT_ROWS) do overview[row.key] = BuildVaultPainting(overview, row) end
	overview:SetScript('OnSizeChanged', overview.Fit)

	function overview.RefreshVault()
		for _, painting in ipairs(overview.paintings) do painting.slots:Refresh() end
	end
	return overview
end

local function SeasonRows()
	local best, timed = 0, 0
	local runs = C_MythicPlus.GetRunHistory(true, true, true)
	for _, run in ipairs(runs) do
		local _, _, limit = C_ChallengeMode.GetMapUIInfo(run.mapChallengeModeID)
		if run.completed and run.durationSec <= limit then
			timed = timed + 1
			best = math.max(best, run.level)
		end
	end

	local rows = {
		{ left = 'Best key in time', right = best > 0 and '+' .. best or 'None' },
		{ left = 'Timed', right = ('%d of %d'):format(timed, #runs) },
	}
	local profile = ScoreProfile()
	local keys = profile and profile.mythicKeystoneProfile
	local previous = keys and keys.previousScore or 0
	if previous > 0 then rows[3] = { left = 'Last season', right = previous } end
	return rows
end

local function WeeklyRows()
	local rows = {}
	local history = WeekHistory()
	local thisWeek = NextReset()
	for index, reset in ipairs(NewestFirst(history)) do
		rows[index] = { left = reset == thisWeek and 'This week' or date('Week of %b %d', reset - WEEK), right = history[reset] }
	end
	table.insert(rows, { space = true })
	table.insert(rows, { left = 'This season', right = #C_MythicPlus.GetRunHistory(true, false, true) })
	return rows
end

local function BagRows()
	return { { left = 'With your bags', right = math.round((GetAverageItemLevel())) } }
end

local STATS = {
	{ key = 'score', label = 'Mythic+ score', Rows = SeasonRows },
	{ key = 'itemLevel', label = 'Item level', Rows = BagRows },
	{ key = 'runs', label = 'Runs this week', Rows = WeeklyRows },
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
		values[stat.key] = kit.Text(cell, '', 22, 'text', nil, 'title')
		values[stat.key]:SetPoint('TOPLEFT')
		kit.Text(cell, stat.label, 12, 'muted'):SetPoint('TOPLEFT', 0, -23)
		if stat.Rows then AddTip(cell, function() return stat.label end, stat.Rows) end
	end

	function stats.RefreshSession()
		values.session:SetText(SessionText())
	end

	function stats.Refresh()
		local score = math.floor(C_ChallengeMode.GetOverallDungeonScore())
		values.score:SetText(score)
		Tint(values.score, BUI.Tools.DungeonScoreColor(score))

		local _, equipped = GetAverageItemLevel()
		values.itemLevel:SetText(math.round(equipped))

		local runs = DoneCount(C_WeeklyRewards.GetActivities(VaultType.Activities))
		SaveWeek(runs)
		values.runs:SetText(runs)
		stats.RefreshSession()
	end
	return stats
end

local function KeyOf(character)
	return character.name .. '-' .. character.realm
end

-- picked nobody yet means the last ones you played
local function SplitCharacters()
	local shown = BUI.db.global.shownCharacters
	local hasPicked = next(shown) ~= nil
	local characters = GetValuesArray(BUI.db.global.altOverview)
	table.sort(characters, function(left, right) return left.lastSeen > right.lastSeen end)

	local up, rest = {}, {}
	for index, character in ipairs(characters) do
		local isUp = index <= PLAYED
		if hasPicked then isUp = shown[KeyOf(character)] == true end
		table.insert(isUp and up or rest, character)
	end
	-- somebody has to be up there
	if #up == 0 then up[1] = table.remove(rest, 1) end
	return up, rest, characters
end

local function PutUpTop(character, isUp)
	local shown = BUI.db.global.shownCharacters
	-- from here on it's your list, so keep the ones that are up now
	for _, other in ipairs((SplitCharacters())) do shown[KeyOf(other)] = true end
	shown[KeyOf(character)] = isUp
end

local function About(character)
	local class = LOCALIZED_CLASS_NAMES_MALE[character.class]
	return character.realm ~= GetRealmName() and class .. ', ' .. character.realm or class
end

-- nobody shares a picture until the class runs out of them
local function GiveArt(characters)
	local used, given = {}, {}
	local function Give(character, name)
		if given[character] or used[name] then return end
		used[name] = true
		given[character] = name
	end

	for _, character in ipairs(characters) do
		for _, art in ipairs(CLASS_ART[character.class]) do
			if art[1] == character.spec then Give(character, art[2]) end
		end
	end
	for _, character in ipairs(characters) do
		local arts = CLASS_ART[character.class]
		for _, art in ipairs(arts) do Give(character, art[2]) end
		given[character] = given[character] or arts[1][2]
	end
	return given
end

local function TalentArt(name)
	local atlas = C_Texture.GetAtlasInfo('talents-background-' .. name)
	return {
		texture = atlas.file, share = 1, focus = 0.97, shape = atlas.width / atlas.height,
		left = atlas.leftTexCoord, right = atlas.rightTexCoord, top = atlas.topTexCoord, bottom = atlas.bottomTexCoord,
	}
end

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

local function BuildCharacterPainting(accordion)
	local painting = BuildPainting(accordion)
	local detail = painting.detail

	-- closed ones are too narrow for the realm
	function painting:SetOpen(open)
		Painting.SetOpen(self, open)
		local character = self.character
		if character then self.about:SetText(open and About(character) or LOCALIZED_CLASS_NAMES_MALE[character.class]) end
	end

	detail:SetPoint('BOTTOMLEFT', 0, 74)
	detail:SetPoint('BOTTOMRIGHT', 0, 74)
	detail:SetHeight(1)

	local score, itemLevel, keystone = Fact(detail, 26), Fact(detail, 26), Fact(detail, 26)
	local vault = { Fact(detail, 14, true), Fact(detail, 14, true), Fact(detail, 14, true) }
	local away = PaintingText(detail, 13, QUIET)
	away:SetPoint('BOTTOMLEFT')
	away:SetText('Not logged in this week')

	function painting:ShowCharacter(character, art)
		self.key = KeyOf(character)
		self:SetArt(TalentArt(art))
		self.name:SetText(character.name)
		Tint(self.name, RAID_CLASS_COLORS[character.class])
		self.character = character
		self.note:SetText(Ago(character.lastSeen))

		score:SetShown(character.score > 0)
		score:Set(character.score, 'Mythic+ score')
		Tint(score.value, BUI.Tools.DungeonScoreColor(character.score))
		itemLevel:SetShown(character.ilvl > 0)
		itemLevel:Set(character.ilvl, 'Item level')

		local thisWeek = character.lastSeen >= NextReset() - WEEK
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

local function BuildRestingSpot(resting)
	local spot = CreateFrame('Frame', nil, resting)
	spot:SetHeight(RESTING.height)
	spot.name = kit.Text(spot, '', 13, 'text')
	spot.name:SetPoint('TOPLEFT')
	spot.name:SetPoint('TOPRIGHT', -6, 0)
	spot.name:SetWordWrap(false)
	spot.seen = kit.Text(spot, '', 12, 'muted')
	spot.seen:SetPoint('TOPLEFT', 0, -16)

	AddTip(spot, function() return spot.character.name end, function()
		local character = spot.character
		local rows = { { left = About(character) } }
		if character.ilvl > 0 then table.insert(rows, { left = 'Item level', right = character.ilvl }) end
		if character.score > 0 then table.insert(rows, { left = 'Mythic+ score', right = character.score }) end
		return rows
	end)
	return spot
end

local function BuildResting(parent)
	local resting = CreateFrame('Frame', nil, parent)
	local spots = {}
	for index = 1, RESTING.most do spots[index] = BuildRestingSpot(resting) end

	resting:SetScript('OnSizeChanged', function(_, width)
		local across = width / RESTING.across
		for index, spot in ipairs(spots) do
			local column, line = (index - 1) % RESTING.across, math.floor((index - 1) / RESTING.across)
			spot:SetPoint('TOPLEFT', column * across, -line * RESTING.height)
			spot:SetWidth(across)
		end
	end)

	-- hands back how much room it needs
	function resting:ShowCharacters(characters)
		for index, spot in ipairs(spots) do
			local character = characters[index]
			spot:SetShown(character ~= nil)
			if character then
				spot.character = character
				spot.name:SetText(character.name)
				Tint(spot.name, RAID_CLASS_COLORS[character.class])
				spot.seen:SetText(Ago(character.lastSeen))
			end
		end
		local height = math.ceil(math.min(#characters, #spots) / RESTING.across) * RESTING.height
		self:SetHeight(math.max(1, height))
		return height > 0 and height + RESTING.pad * 2 or 0
	end
	return resting
end

local function BuildCharacters(parent)
	local page = CreateFrame('Frame', nil, parent)
	local accordion = BuildAccordion(page, 2.8)
	accordion:SetPoint('TOPLEFT')

	local resting = BuildResting(page)
	resting:SetPoint('BOTTOMLEFT', PAINTING.pad, RESTING.pad)
	resting:SetPoint('BOTTOMRIGHT', -PAINTING.pad, RESTING.pad)

	local function OpenKey()
		for _, painting in ipairs(accordion.paintings) do
			if painting.open then return painting.key end
		end
	end

	function page.Refresh()
		local up, rest = SplitCharacters()
		local art, openKey = GiveArt(up), OpenKey()
		for index = #accordion.paintings + 1, #up do BuildCharacterPainting(accordion) end

		local paintings = accordion.paintings
		local open = paintings[1]
		for index, painting in ipairs(paintings) do
			local character = up[index]
			painting:SetShown(character ~= nil)
			if character then
				painting:ShowCharacter(character, art[character])
				if painting.key == openKey then open = painting end
			end
		end
		accordion:SetPoint('BOTTOMRIGHT', 0, resting:ShowCharacters(rest))
		accordion:Open(open)
		-- hooked late, the paintings have no art to fit before this
		accordion:SetScript('OnSizeChanged', accordion.Fit)
	end

	page:SetScript('OnShow', function()
		-- saving stamps this one as seen now, so it always sorts first
		SaveCharacter()
		page.Refresh()
	end)
	return page
end

local function RosterRow(roster, index)
	local row = CreateFrame('Frame', nil, roster.scroll.child)
	row:SetPoint('TOPLEFT', 0, -(index - 1) * ROSTER.row)
	row:SetPoint('TOPRIGHT', 0, -(index - 1) * ROSTER.row)
	row:SetHeight(ROSTER.row)

	row.switch = kit.Switch(row, function() return row.isUp end, function(isUp)
		PutUpTop(row.character, isUp)
		roster.Changed()
	end)
	row.switch:SetPoint('RIGHT')
	row.cross = kit.IconButton(row, 'x', "Take it off the list. Log in on it and it's back", function() roster.Remove(row.character) end, 'danger', nil, 'muted')
	row.cross.glyph:SetSize(ROSTER.cross, ROSTER.cross)
	row.cross:SetPoint('RIGHT', row.switch, 'LEFT', -8, 0)
	row.name = kit.Text(row, '', 12, 'text')
	row.name:SetPoint('LEFT')
	row.about = kit.Text(row, '', 11, 'muted')
	row.about:SetPoint('LEFT', row.name, 'RIGHT', 8, 0)
	row.about:SetPoint('RIGHT', row.cross, 'LEFT', -8, 0)
	row.about:SetWordWrap(false)
	return row
end

local function BuildUndo(roster, frame, x)
	local undo = CreateFrame('Frame', nil, frame)
	undo:SetPoint('BOTTOMLEFT', x, x)
	undo:SetPoint('BOTTOMRIGHT', -x, x)
	undo:SetHeight(ROSTER.row)
	undo.text = kit.Text(undo, '', 12, 'text')
	undo.text:SetPoint('LEFT')
	undo.all = kit.Button(undo, 'Undo all', 'secondary', function() roster.UndoAll() end)
	undo.all:SetPoint('RIGHT')
	undo.one = kit.Button(undo, 'Undo', 'secondary', function() roster.Undo() end)
	return undo
end

local function ShowUndo(undo, removed)
	local count = #removed
	undo:SetShown(count > 0)
	if count == 0 then return end

	undo.text:SetText(removed[count].character.name .. ' is off the list')
	undo.all:SetShown(count > 1)
	undo.one:ClearAllPoints()
	if count > 1 then
		undo.one:SetPoint('RIGHT', undo.all, 'LEFT', -8, 0)
	else
		undo.one:SetPoint('RIGHT')
	end
end

-- everybody you have, behind the cog
local function RosterCog(top, OnChanged)
	-- removed ones wait in here until you reload
	local roster = { rows = {}, removed = {} }

	local function Fill()
		local up, _, characters = SplitCharacters()
		for index, character in ipairs(characters) do
			roster.rows[index] = roster.rows[index] or RosterRow(roster, index)
			local row = roster.rows[index]
			row.character = character
			row.isUp = tContains(up, character)
			row.switch.Refresh()
			row.name:SetText(character.name)
			Tint(row.name, RAID_CLASS_COLORS[character.class])
			row.about:SetText(About(character))
			-- the one you're on would be right back
			row.cross:SetShown(KeyOf(character) ~= CharacterKey())
			row:Show()
		end
		for index = #characters + 1, #roster.rows do roster.rows[index]:Hide() end

		ShowUndo(roster.undo, roster.removed)

		local height = #characters * ROSTER.row
		local shownHeight = math.min(height, ROSTER.most * ROSTER.row)
		roster.scroll:SetChildHeight(height)
		roster.scroll:SetHeight(shownHeight + ROSTER.inset * 2)
		roster.frame:SetHeight(roster.top + shownHeight + (#roster.removed > 0 and ROSTER.row + ROSTER.inset or 0) + roster.pad - ROSTER.inset)
	end

	function roster.Changed()
		Fill()
		OnChanged()
	end

	function roster.Remove(character)
		local key, everyone, shown = KeyOf(character), BUI.db.global.altOverview, BUI.db.global.shownCharacters
		table.insert(roster.removed, { key = key, character = character, wasShown = shown[key] })
		everyone[key], shown[key] = nil, nil
		roster.Changed()
	end

	local function PutBack()
		local last = table.remove(roster.removed)
		BUI.db.global.altOverview[last.key] = last.character
		BUI.db.global.shownCharacters[last.key] = last.wasShown
	end

	function roster.Undo()
		PutBack()
		roster.Changed()
	end

	function roster.UndoAll()
		while #roster.removed > 0 do PutBack() end
		roster.Changed()
	end

	local function Build(frame, x, y, width)
		roster.frame, roster.pad, roster.top = frame, x, y
		-- the scroll frame has its own inset, and its bar goes in the margin
		roster.scroll = Widget.Unwrap(BUILib.Controls.ScrollFrame(frame, width + ROSTER.inset + 12, ROSTER.row, width))
		roster.scroll:SetPoint('TOPLEFT', x - ROSTER.inset, ROSTER.inset - y)
		roster.undo = BuildUndo(roster, frame, x)
		Fill()
	end

	return kit.Tool(top, { kind = 'options', icon = 'cog', title = 'Characters', width = ROSTER.width, build = Build, onShow = Fill })
end

local function GetSettings() return BUI.GetDB().dashboardPage end

local function OptionsCog(top, onChange)
	local function Option(label, key, entries)
		return { label = label, entries = entries, get = function() return GetSettings()[key] end, set = function(value) GetSettings()[key] = value end }
	end

	local paintings = {}
	for _, row in ipairs(VAULT_ROWS) do table.insert(paintings, { value = row.key, text = row.label }) end
	return kit.Tool(top, { icon = 'cog', tooltip = 'Options', title = 'Dashboard', options = {
		Option('Start on', 'startPage', START_PAGES),
		Option('Open first', 'painting', paintings),
		Option('Welcome text', 'greeting'),
	} }, onChange)
end

local function BuildTop(pageFrame, characters, OnSelect, OpenPainting)
	local top = CreateFrame('Frame', nil, pageFrame)
	top:SetPoint('TOPLEFT')
	top:SetPoint('TOPRIGHT')
	top:SetHeight(TOP.height)
	local greeting = kit.Text(top, 'Welcome back, ' .. UnitName('player'), 16, 'text', nil, 'title')
	greeting:SetPoint('LEFT', TOP.inset, 0)

	local tabs = {}
	local selected
	local optionsCog, rosterCog
	local function PaintTabs()
		for index, tab in ipairs(tabs) do
			window:Paint(tab.label, (index == selected or tab:IsMouseOver()) and 'text' or 'muted')
		end
	end

	local function Select(index)
		selected = index
		PaintTabs()
		optionsCog:SetShown(index == 1)
		rosterCog:SetShown(index == 2)
		OnSelect(index)
	end

	local function NameTab(tab, text)
		tab.label:SetText(text)
		tab:SetSize(math.ceil(tab.label:GetStringWidth()), 28)
	end

	local function CountCharacters()
		NameTab(tabs[2], ('Characters (%d)'):format(CountTable(BUI.db.global.altOverview)))
	end

	for index = 1, 2 do
		local tab = CreateFrame('Button', nil, top)
		tab.label = kit.Text(tab, '', 12, 'muted', nil, 'title')
		tab.label:SetPoint('CENTER')
		tab:SetScript('OnEnter', PaintTabs)
		tab:SetScript('OnLeave', PaintTabs)
		tab:SetScript('OnClick', function() Select(index) end)
		tabs[index] = tab
	end
	NameTab(tabs[1], 'Overview')
	CountCharacters()

	local function ApplySettings()
		local settings = GetSettings()
		greeting:SetShown(settings.greeting)
		OpenPainting(settings.painting)
	end

	optionsCog = OptionsCog(top, ApplySettings)
	optionsCog:SetPoint('RIGHT', -TOP.inset, 0)
	rosterCog = RosterCog(top, function()
		CountCharacters()
		characters.Refresh()
	end)
	rosterCog:SetPoint('RIGHT', -TOP.inset, 0)
	tabs[2]:SetPoint('RIGHT', optionsCog, 'LEFT', -TOP.gap, 0)
	tabs[1]:SetPoint('RIGHT', tabs[2], 'LEFT', -TOP.gap, 0)
	ApplySettings()

	-- every time the page opens, not just the first
	return function() Select(GetSettings().startPage) end
end

local pending = {}
local RunPending = BUI.Dispatcher.New(function()
	for Refresh in pairs(pending) do Refresh() end
	wipe(pending)
end)

local function BuildDashboard(pageFrame)
	window = BUI.PageEngine.window
	kit = Layout.TableKit(window)

	local stats = BuildStats(pageFrame)
	local overview = BuildOverview(pageFrame)
	overview:SetPoint('TOPLEFT', 0, -TOP.height)
	overview:SetPoint('BOTTOMRIGHT')
	local characters = BuildCharacters(pageFrame)
	characters:Hide()
	characters:SetPoint('TOPLEFT', 0, -TOP.height)
	characters:SetPoint('BOTTOMRIGHT')
	local OpenStartPage = BuildTop(pageFrame, characters, function(index)
		overview:SetShown(index == 1)
		characters:SetShown(index == 2)
	end, function(key) overview:Open(overview[key]) end)

	local RefreshRaid, RefreshKeys = overview.raid.RefreshDetail, overview.dungeons.RefreshDetail
	local RefreshCurrencies = overview.world.RefreshDetail
	local everything = { stats.Refresh, overview.RefreshVault, RefreshRaid, RefreshKeys, RefreshCurrencies }
	local refreshes = {
		PLAYER_AVG_ITEM_LEVEL_UPDATE = { stats.Refresh },
		CHALLENGE_MODE_COMPLETED = { stats.Refresh, RefreshKeys },
		CHALLENGE_MODE_MAPS_UPDATE = { stats.Refresh, RefreshKeys },
		WEEKLY_REWARDS_UPDATE = { stats.Refresh, overview.RefreshVault },
		UPDATE_INSTANCE_INFO = { RefreshRaid },
		BOSS_KILL = { RefreshRaid },
		CURRENCY_DISPLAY_UPDATE = { RefreshCurrencies },
	}

	pageFrame:SetScript('OnEvent', function(_, event)
		for _, Refresh in ipairs(refreshes[event]) do pending[Refresh] = true end
		RunPending()
	end)

	local sessionTicker
	pageFrame:SetScript('OnShow', function(self)
		OpenStartPage()
		for event in pairs(refreshes) do self:RegisterEvent(event) end
		C_MythicPlus.RequestMapInfo()
		RequestRaidInfo()
		for _, Refresh in ipairs(everything) do Refresh() end
		sessionTicker = C_Timer.NewTicker(30, stats.RefreshSession)
	end)
	pageFrame:SetScript('OnHide', function(self)
		self:UnregisterAllEvents()
		sessionTicker:Cancel()
	end)
end

BUI.PageEngine.RegisterPage('dashboard', {
	title = 'Dashboard',
	icon = 'home',
	OnBuild = BuildDashboard,
})

local QueueSave = BUI.Dispatcher.New(SaveCharacter)
for _, event in ipairs({ 'PLAYER_AVG_ITEM_LEVEL_UPDATE', 'WEEKLY_REWARDS_UPDATE', 'CHALLENGE_MODE_COMPLETED', 'CHALLENGE_MODE_MAPS_UPDATE' }) do
	BUI.Events:Register(event, 'Dashboard.Save', QueueSave)
end

BUI.Events:Once('PLAYER_ENTERING_WORLD', 'Dashboard.Session', function()
	local session = BUI.db.global.session
	local now = time()
	if not session.start or (session.lastSeen and now - session.lastSeen > SESSION_GAP) then session.start = now end
	sessionStart = session.start
	C_MythicPlus.RequestMapInfo()
	QueueSave()
end)

BUI.Events:Register('PLAYER_LOGOUT', 'Dashboard.Logout', function()
	BUI.db.global.session.lastSeen = time()
	-- not there if everything just got reset
	local character = BUI.db.global.altOverview[CharacterKey()]
	if character then character.lastSeen = time() end
end)
