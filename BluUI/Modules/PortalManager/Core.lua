local _, BUI = ...

BUI.PortalManager = {}
local Portals = BUI.PortalManager
local Skin = BUI.Skinning

local NO_SPELL_ICON = 'Interface\\Icons\\INV_Relics_Hourglass'
-- by chests, 0 is over time
local RUN_COLORS = {
	[0] = { 0.6, 0.6, 0.6 },
	{ 1, 0.6, 0.25 },
	{ 1, 0.82, 0 },
	{ 1, 0.45, 0 },
}
local SMALL_WORDS = { of = true, the = true, ['and'] = true }

local entriesByName
local maps = {}

-- ours are English, the game's might not be
local function IndexEntries()
	entriesByName = {}
	for _, expansion in ipairs(BUI.PortalData.expansions) do
		for _, entry in ipairs(expansion.entries) do
			entriesByName[entry.name] = entry
			for _, mapID in ipairs(entry.keys or {}) do
				local localName = C_ChallengeMode.GetMapUIInfo(mapID)
				if localName then entriesByName[localName] = entry end
			end
		end
	end
end

function Portals.FindEntry(name)
	if not entriesByName then IndexEntries() end
	return entriesByName[name]
end

local function SpellFor(entry)
	if entry.spellIDs then
		for _, spellID in ipairs(entry.spellIDs) do
			if C_SpellBook.IsSpellKnown(spellID) then return spellID end
		end
		return entry.spellIDs[1]
	end
	if entry.spellIDAlliance then
		return UnitFactionGroup('player') == 'Alliance' and entry.spellIDAlliance or entry.spellIDHorde
	end
	return entry.spellID
end

function Portals.TeleportSpell(name)
	local entry = Portals.FindEntry(name)
	return entry and SpellFor(entry)
end

function Portals.ShortName(name)
	local entry = Portals.FindEntry(name)
	if entry and entry.short then return entry.short end

	local letters = ''
	for word in name:gmatch('%a+') do
		if not SMALL_WORDS[word:lower()] then letters = letters .. word:sub(1, 1):upper() end
	end
	return letters
end

function Portals.CurrentSeason()
	local seasons = BUI.PortalData.seasons
	for _, season in ipairs(seasons) do
		if not season.gateSpellID or C_Spell.DoesSpellExist(season.gateSpellID) then return season end
	end
end

function Portals.SeasonEntries(season)
	local entries = {}
	for index, name in ipairs(season.dungeons) do entries[index] = Portals.FindEntry(name) end
	return entries
end

-- this season's keys only, the game doesn't list the rest
function Portals.ReadMaps()
	wipe(maps)
	for _, mapID in ipairs(C_ChallengeMode.GetMapTable()) do
		local name, _, timeLimit = C_ChallengeMode.GetMapUIInfo(mapID)
		local entry = name and Portals.FindEntry(name)
		if entry then maps[entry] = { id = mapID, timeLimit = timeLimit } end
	end
end

function Portals.HasKey(entry)
	return maps[entry] ~= nil
end

function Portals.BestRun(entry)
	local map = maps[entry]
	if not map then return nil end

	local best
	for _, run in ipairs(C_MythicPlus.GetSeasonBestAffixScoreInfoForMap(map.id) or {}) do
		if not best or run.score > best.score then best = run end
	end
	if not best then return nil end

	local used = best.durationSec / map.timeLimit
	local chests = used <= 0.6 and 3 or used <= 0.8 and 2 or 1
	return {
		level = best.level,
		score = best.score,
		seconds = best.durationSec,
		overBy = best.durationSec - map.timeLimit,
		chests = best.overTime and 0 or chests,
	}
end

function Portals.RunColor(run)
	return unpack(RUN_COLORS[run.chests])
end

function Portals.RunTime(run)
	local sign, color = '+', 'cc4d4d'
	if run.overBy < 0 then sign, color = '-', '4dcc4d' end
	local gap = math.abs(run.overBy)
	return ('%s |cff%s(%s%d:%02d)|r'):format(SecondsToClock(run.seconds), color, sign, math.floor(gap / 60), gap % 60)
end

-- never call these in a fight, the buttons are secure
function Portals.SpellButton(parent)
	local button = CreateFrame('Button', nil, parent, 'SecureActionButtonTemplate')
	button:RegisterForClicks('LeftButtonUp')
	button:SetAttribute('type', 'spell')
	button:SetAttribute('useOnKeyDown', false)
	button:SetScript('OnLeave', GameTooltip_Hide)

	button.icon = button:CreateTexture(nil, 'ARTWORK')
	Skin.SquareIcon(button, button.icon)

	button.cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
	button.cooldown:SetAllPoints(button.icon)
	button.cooldown:SetDrawEdge(false)
	button.cooldown:SetHideCountdownNumbers(false)
	BUI.Pixel.ApplyFont(button.cooldown:GetCountdownFontString(), 11, BUI.BUILibClient.Font, 'OUTLINE')
	return button
end

function Portals.SetPortal(button, entry)
	local spellID = entry and SpellFor(entry)
	button.spellID = spellID
	button.known = spellID ~= nil and C_SpellBook.IsSpellInSpellBook(spellID)
	button:SetAttribute('spell', button.known and spellID or nil)
	button.icon:SetTexture(spellID and C_Spell.GetSpellTexture(spellID) or NO_SPELL_ICON)
	button.icon:SetDesaturated(not button.known)
	button:Show()
end

function Portals.ShowCooldowns(buttons)
	for _, button in ipairs(buttons) do
		local duration = button:IsShown() and button.known and C_Spell.GetSpellCooldownDuration(button.spellID, true)
		if duration then
			button.cooldown:SetCooldownFromDurationObject(duration)
		else
			button.cooldown:Clear()
		end
	end
end
