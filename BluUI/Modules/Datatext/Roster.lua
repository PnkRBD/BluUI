local _, BUI = ...

local Datatext = BUI.Datatext
local IsSecret = BUI.Tools.IsSecretValue

local FACTIONS = {
	Horde = { letter = 'H', color = { 0.90, 0.30, 0.30 } },
	Alliance = { letter = 'A', color = { 0.36, 0.58, 0.92 } },
}
local FACTION_KEYS = { [Enum.PvPFaction.Alliance] = 'Alliance', [Enum.PvPFaction.Horde] = 'Horde' }
local STATUS_TAGS = { AFK = Datatext.Tint('ff9900', 'AFK'), DND = Datatext.Tint('ff3333', 'DND') }
Datatext.STATUS_TAGS = STATUS_TAGS

local CLIENT_NAMES = {
	WoW = 'WoW', WoWC = 'WoW Classic', App = 'App', BSAp = 'Mobile',
	D3 = 'Diablo III', OSI = 'Diablo IV', WTCG = 'Hearthstone',
	Pro = 'Overwatch', S1 = 'StarCraft', S2 = 'StarCraft II',
	Hero = 'Heroes', DST2 = 'Destiny 2', GRY = 'Warcraft III',
	[''] = 'App',
}
local APP_CLIENTS = { [''] = true, App = true, BSAp = true }
local SCORE_COLOR = { 0.62, 0.51, 0.93 }
local BNET_COLOR = { FRIENDS_BNET_NAME_COLOR:GetRGB() }
local FACTION_REFRESH_SECONDS = 10

-- the friend list only gives class names in your language
local CLASS_KEYS = {}
for _, names in ipairs({ LOCALIZED_CLASS_NAMES_MALE, LOCALIZED_CLASS_NAMES_FEMALE }) do
	for key, name in pairs(names) do CLASS_KEYS[name] = key end
end

-- text and color are what you see, sort is what the column sorts by
local function Cell(text, color, sort)
	return { text = text, color = color, sort = sort or text:lower() }
end

local function StatusOf(isAway, isBusy)
	return isAway and 'AFK' or isBusy and 'DND' or nil
end

local function FactionCell(faction)
	local look = FACTIONS[faction]
	return look and Cell(look.letter, look.color) or Cell('')
end

local function NameCell(name, class)
	local color = RAID_CLASS_COLORS[class]
	return Cell(name, color and { color.r, color.g, color.b })
end

local function LevelCell(level)
	return Cell(level and level > 0 and tostring(level) or '', nil, level or 0)
end

local function ZoneCell(zone, status, color)
	local words = {}
	if status then words[1] = STATUS_TAGS[status] end
	if zone and zone ~= '' then words[#words + 1] = zone end
	return Cell(table.concat(words, '  '), color)
end

-- guild keys, from everybody who runs an addon with LibKeystone in it
local keystones, keystoneLib = {}, nil

function Datatext.RequestKeystones()
	if not keystoneLib then
		keystoneLib = LibStub('LibKeystone')
		keystoneLib.Register(Datatext, function(level, map, score, sender)
			keystones[sender] = { level = level, map = map, score = score }
			Datatext.RefreshSocial('guild')
		end)
	end
	keystoneLib.Request('GUILD')
	if IsInGroup() then keystoneLib.Request('PARTY') end
end

local function KeyText(level, dungeon)
	if level <= 0 then return end
	return dungeon and '+' .. level .. ' ' .. dungeon or '+' .. level
end

local function ScoreColor(score)
	if not RaiderIO then return SCORE_COLOR end
	local red, green, blue = RaiderIO.GetScoreColor(score)
	return red and { red, green, blue } or SCORE_COLOR
end

local function SavedScore(name)
	if not RaiderIO then return end
	local character, realm = strsplit('-', name, 2)
	local profile = RaiderIO.GetProfile(character, realm or GetRealmName())
	local keys = profile and profile.mythicKeystoneProfile
	if not keys or not keys.currentScore then return end
	local dungeon = keys.maxDungeon and (keys.maxDungeon.shortNameLocale or keys.maxDungeon.shortName)
	return BUI.Round(keys.currentScore), KeyText(keys.maxDungeonLevel or 0, dungeon)
end

-- score, then the key they hold or their best one
local function GuildScore(name)
	local key = keystones[name]
	if key and key.score > 0 then return key.score, KeyText(key.level, (C_ChallengeMode.GetMapUIInfo(key.map))) end
	return SavedScore(name)
end

-- the guild roster doesn't say who's from the other faction, communities do
local guildFactions, factionsReadAt = {}, nil

local function FactionOf(clubMember)
	local faction = FACTION_KEYS[clubMember.faction]
	if faction or not clubMember.race then return faction end
	local info = C_CreatureInfo.GetFactionInfo(clubMember.race)
	return info and info.groupTag
end

local function ReadGuildFactions()
	if factionsReadAt and GetTime() - factionsReadAt < FACTION_REFRESH_SECONDS then return end
	factionsReadAt = GetTime()
	guildFactions = {}
	local club = C_Club.GetGuildClubId()
	local members = club and C_Club.GetClubMembers(club)
	if not members or IsSecret(members) then return end
	for _, id in ipairs(members) do
		local member = C_Club.GetMemberInfo(club, id)
		if member and member.guid and not IsSecret(member.guid) then guildFactions[member.guid] = FactionOf(member) end
	end
end

local function AddGroupFactions()
	local prefix = IsInRaid() and 'raid' or 'party'
	for index = 1, GetNumGroupMembers() do
		local guid, faction = UnitGUID(prefix .. index), UnitFactionGroup(prefix .. index)
		if not IsSecret(guid) and not IsSecret(faction) and guid and faction then guildFactions[guid] = faction end
	end
	guildFactions[UnitGUID('player')] = guildFactions[UnitGUID('player')] or UnitFactionGroup('player')
end

function Datatext.OnlineGuild()
	local list = {}
	ReadGuildFactions()
	AddGroupFactions()
	for index = 1, GetNumGuildMembers() do
		local name, rank, rankIndex, level, _, zone, _, _, isOnline, away, class, _, _, _, _, _, guid = GetGuildRosterInfo(index)
		if isOnline then
			local shortName = strsplit('-', name)
			local status = StatusOf(away == 1, away == 2)
			local faction = guildFactions[guid]
			local score, bestKey = GuildScore(name)
			local scoreColor = score and ScoreColor(score)
			list[#list + 1] = {
				name = name, class = class, faction = faction, status = status,
				score = score, scoreColor = scoreColor, bestKey = bestKey,
				cells = {
					faction = FactionCell(faction),
					name = NameCell(shortName, class),
					level = LevelCell(level),
					zone = ZoneCell(zone, status),
					rank = Cell(rank, nil, rankIndex),
					score = Cell(score and tostring(score) or '', scoreColor, score or 0),
				},
			}
		end
	end
	return list
end

local function CharacterFriend(info)
	local class, faction = CLASS_KEYS[info.className], UnitFactionGroup('player')
	local status = StatusOf(info.afk, info.dnd)
	return {
		name = info.name, class = class, faction = faction, status = status, inGame = true,
		cells = {
			faction = FactionCell(faction),
			name = NameCell(info.name, class),
			level = LevelCell(info.level),
			zone = ZoneCell(info.area, status),
			tag = Cell(''),
			game = Cell('WoW', 'skinLabel'),
		},
	}
end

local function BattleNetFriend(account)
	local game = account.gameAccountInfo
	local friend = {
		isBNet = true, bnetName = account.accountName, battleTag = account.battleTag,
		gameAccountID = game.gameAccountID, favorite = account.isFavorite,
	}
	local tag = Cell(account.battleTag or '', BNET_COLOR)
	if game.clientProgram == 'WoW' and game.characterName and game.characterName ~= '' then
		friend.name, friend.class, friend.faction = game.characterName, CLASS_KEYS[game.className], game.factionName
		friend.status, friend.inGame = StatusOf(game.isGameAFK, game.isGameBusy), true
		friend.cells = {
			faction = FactionCell(friend.faction),
			name = NameCell(friend.name, friend.class),
			level = LevelCell(game.characterLevel),
			zone = ZoneCell(game.areaName, friend.status),
			tag = tag,
			game = Cell('WoW', 'skinLabel'),
		}
		return friend
	end

	-- no character, so the tag column names them. without that column the name one does
	local showsTag = BUI.GetDB().socialShowBattleTag
	friend.status, friend.appOnly = StatusOf(account.isAFK, account.isDND), APP_CLIENTS[game.clientProgram]
	friend.sortsLast = showsTag or nil
	friend.cells = {
		faction = Cell(''),
		name = Cell(showsTag and '' or account.accountName, BNET_COLOR, (showsTag and account.battleTag or account.accountName):lower()),
		level = LevelCell(),
		zone = ZoneCell(game.richPresence, friend.status, 'skinLabel'),
		tag = tag,
		game = Cell(CLIENT_NAMES[game.clientProgram] or game.clientProgram, 'skinLabel'),
	}
	return friend
end

function Datatext.OnlineFriends()
	local list = {}
	for index = 1, C_FriendList.GetNumFriends() do
		local info = C_FriendList.GetFriendInfoByIndex(index)
		if info and info.connected then list[#list + 1] = CharacterFriend(info) end
	end
	for index = 1, BNGetNumFriends() do
		local account = C_BattleNet.GetFriendAccountInfo(index)
		if account and account.gameAccountInfo.isOnline then list[#list + 1] = BattleNetFriend(account) end
	end
	return list
end
