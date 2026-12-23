local _, BUI = ...

local Reputation = {}
BUI.ReputationManager = Reputation

local REWARD_READY = ' |TInterface\\RaidFrame\\ReadyCheck-Ready:10|t |cffffd200(reward!)|r'

Reputation.EXALTED = 8
Reputation.COLORS = {
	renown = { 0.4, 0.7, 1 },
	paragon = { 1, 0.82, 0 },
	friendship = { 0.2, 0.85, 0.55 },
	warband = { 0.55, 0.85, 1 },
}
local COLORS = Reputation.COLORS

function Reputation.StandingName(reaction)
	return GetText('FACTION_STANDING_LABEL' .. reaction, UnitSex('player'))
end

function Reputation.StandingColor(reaction)
	return { FACTION_BAR_COLORS[reaction]:GetRGB() }
end

function Reputation.ProgressText(current, max)
	return BreakUpLargeNumbers(current) .. ' / ' .. BreakUpLargeNumbers(max)
end

function Reputation.Renown(factionID)
	return C_Reputation.IsMajorFaction(factionID) and C_MajorFactions.GetMajorFactionData(factionID)
end

-- everybody gets an answer here, only real friends have an ID in it
function Reputation.Friendship(factionID)
	local friend = C_GossipInfo.GetFriendshipReputation(factionID)
	return friend and friend.friendshipFactionID > 0 and friend
end

-- no next threshold means best friends already
function Reputation.FriendshipProgress(friend)
	local start = friend.reactionThreshold
	return friend.standing - start, friend.nextThreshold and friend.nextThreshold - start or 0
end

function Reputation.Paragon(factionID)
	if not C_Reputation.IsFactionParagonForCurrentPlayer(factionID) then return end
	local earned, threshold, questID, hasReward = C_Reputation.GetFactionParagonInfo(factionID)
	if not earned then return end
	return {
		current = earned % threshold,
		max = threshold,
		label = 'Paragon ' .. math.floor(earned / threshold) .. (hasReward and REWARD_READY or ''),
		color = COLORS.paragon,
		questID = questID,
		hasReward = hasReward,
	}
end

local function RenownStanding(factionID, renown)
	local label, threshold = RENOWN_LEVEL_LABEL:format(renown.renownLevel), renown.renownLevelThreshold
	if not C_MajorFactions.HasMaximumRenown(factionID) then
		return { current = renown.renownReputationEarned, max = threshold, label = label, color = COLORS.renown }
	end
	local paragon = Reputation.Paragon(factionID)
	if not paragon then return { current = threshold, max = threshold, label = label .. ' (Max)', color = COLORS.renown } end
	paragon.label = label .. '  ' .. paragon.label
	return paragon
end

local function FriendshipStanding(factionID, friend)
	local label = friend.reaction
	local ranks = C_GossipInfo.GetFriendshipReputationRanks(factionID)
	if ranks.maxLevel > 0 then label = ('%s (%d/%d)'):format(label, ranks.currentLevel, ranks.maxLevel) end
	local current, max = Reputation.FriendshipProgress(friend)
	if max <= 0 then return { current = 1, max = 1, label = label .. ' (Max)', color = COLORS.friendship } end
	return { current = current, max = max, label = label, color = COLORS.friendship }
end

-- what the row shows: how far along, what it's called and the color for it
function Reputation.Standing(faction)
	local factionID, reaction = faction.factionID, faction.reaction
	local renown = Reputation.Renown(factionID)
	if renown then return RenownStanding(factionID, renown) end
	local paragon = Reputation.Paragon(factionID)
	if paragon then return paragon end
	local friend = Reputation.Friendship(factionID)
	if friend then return FriendshipStanding(factionID, friend) end

	local start = faction.currentReactionThreshold
	local current, max = faction.currentStanding - start, faction.nextReactionThreshold - start
	-- exalted has nothing left to fill
	if reaction == Reputation.EXALTED and max == 0 then current, max = 1, 1 end
	return { current = current, max = max, label = Reputation.StandingName(reaction), color = Reputation.StandingColor(reaction) }
end
