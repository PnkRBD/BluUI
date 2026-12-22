local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local PartyKeys = BUI.PartyKeys

local Keystone = {}
GroupFrames.Keystone = Keystone

local FILLER = { the = true, of = true, ['and'] = true, ['in'] = true, a = true }

local abbreviations = {}
local runActive = false
local listening = false

-- Theater of Pain -> TP
local function Abbreviate(mapID)
	if abbreviations[mapID] then return abbreviations[mapID] end
	local name = C_ChallengeMode.GetMapUIInfo(mapID)
	if not name then return nil end

	local letters = ''
	for word in name:gmatch("[%a']+") do
		if not FILLER[word:lower()] then letters = letters .. word:sub(1, 1):upper() end
	end
	-- no latin letters in some languages, then it's just the level
	if letters == '' then return nil end
	abbreviations[mapID] = letters
	return letters
end

local function LabelFor(frame)
	if runActive or not GroupFrames.SettingsForFrame(frame).showKeystone then return nil end
	if frame.decoy then return '+12 TR' end
	if not frame.unit or not UnitExists(frame.unit) then return nil end

	local key = PartyKeys.ForUnit(frame.unit)
	if not key or key.level <= 0 then return nil end
	local short = key.mapID > 0 and Abbreviate(key.mapID)
	return '+' .. key.level .. (short and ' ' .. short or '')
end

local function Update(frame)
	local label = LabelFor(frame)
	frame.KeystoneText:SetText(label or '')
	frame.KeystoneText:SetShown(label ~= nil)
end

local QueueRefresh = BUI.Dispatcher.New(function() GroupFrames.EachPartyChild(Update) end)

local function StyleText(frame, settings)
	GroupFrames.ApplyTextSettings(frame.KeystoneText, frame.Health, settings.keystone, BUI.GetFontByName(settings.font))
	frame.KeystoneText:SetTextColor(unpack(settings.keystone.color, 1, 4))
end

function GroupFrames.BuildKeystone(frame, settings)
	local layer = CreateFrame('Frame', nil, frame.Health)
	layer:SetAllPoints()
	layer:SetFrameLevel(frame.Health:GetFrameLevel() + 6)
	frame.KeystoneText = layer:CreateFontString(nil, 'OVERLAY')
	StyleText(frame, settings)
	frame.KeystoneText:Hide()
end

function GroupFrames.ApplyKeystoneToChild(child, settings)
	if not child.KeystoneText then return end
	StyleText(child, settings)
	Update(child)
end

local function SetRunActive(running)
	if running == runActive then return end
	runActive = running
	QueueRefresh()
end

local function ReadRun()
	SetRunActive(C_ChallengeMode.IsChallengeModeActive() or C_ChallengeMode.GetActiveKeystoneInfo() > 0)
end

local function Wanted()
	local db = GroupFrames.GetDB()
	if not GroupFrames.IsActive() or not db.enabled or not db.party.enabled or not db.party.showKeystone then return false end
	return not IsInRaid() or db.party.raidGroup ~= 'off'
end

-- most people never turn keys on, so nothing listens until they do
local function Listen()
	if listening then return end
	listening = true
	PartyKeys.Listen('GroupFrames.Keystone', QueueRefresh)
	local function On(event, callback) BUI.Events:Register(event, 'GroupFramesKeystone', callback) end
	On('CHALLENGE_MODE_START', function() SetRunActive(true) end)
	On('CHALLENGE_MODE_COMPLETED', function() SetRunActive(false) end)
	On('CHALLENGE_MODE_RESET', ReadRun)
	On('ZONE_CHANGED_NEW_AREA', ReadRun)
	On('CHALLENGE_MODE_MAPS_UPDATE', QueueRefresh)
	On('PLAYER_ENTERING_WORLD', function()
		ReadRun()
		C_MythicPlus.RequestMapInfo()
	end)
	ReadRun()
	C_MythicPlus.RequestMapInfo()
end

function Keystone.Sync()
	if not Wanted() then return end
	Listen()
	PartyKeys.Request()
	QueueRefresh()
end
