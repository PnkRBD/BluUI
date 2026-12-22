local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local IsSecret = BUI.Tools.IsSecretValue

local BAR_KEYS = { 'healthBar', 'powerBar', 'healthbar', 'manabar' }

local PARTY_UNITS = {}
for index = 1, MAX_PARTY_MEMBERS do
	PARTY_UNITS['party' .. index] = true
	PARTY_UNITS['partypet' .. index] = true
end

local RAID_UNITS = {}
for index = 1, MAX_RAID_MEMBERS do
	RAID_UNITS['raid' .. index] = true
	RAID_UNITS['raidpet' .. index] = true
end

local blocked = setmetatable({}, { __mode = 'k' })
local compactFrames = setmetatable({}, { __mode = 'k' })
local partyHidden, raidHidden, managerHidden, compactHooked = false, false, false, false

-- Hide and Show are locked in combat, so these get blocked instead
local function Block(frame)
	if not frame or blocked[frame] then return end
	blocked[frame] = true
	frame:UnregisterAllEvents()
	frame:SetRolesets('alwaysBlocked')
	for _, key in ipairs(BAR_KEYS) do
		if frame[key] then frame[key]:UnregisterAllEvents() end
	end
end

local function StripEvents(frame)
	local unit = frame and frame.unit
	if not unit or frame:IsForbidden() then return end
	if (partyHidden and PARTY_UNITS[unit])
		or (raidHidden and RAID_UNITS[unit])
		or (partyHidden and raidHidden and (unit == 'player' or unit == 'pet')) then
		frame:UnregisterAllEvents()
	end
end

local function RememberCompact(frame, setup)
	if setup ~= DefaultCompactUnitFrameSetup or not frame or frame:IsForbidden() then return end
	local name = frame:GetDebugName()
	if not name or IsSecret(name) then return end
	if (partyHidden and name:find('^CompactPartyFrameMember%d+$'))
		or (raidHidden and name:find('^CompactRaidGroup%d+Member%d+$')) then
		compactFrames[frame] = true
	end
end

local function SilenceCompact(frame, unit)
	if unit == nil or not compactFrames[frame] then return end
	frame:SetScript('OnEvent', nil)
	frame:SetScript('OnUpdate', nil)
end

local function HookCompactFrames()
	if compactHooked then return end
	compactHooked = true
	hooksecurefunc('CompactUnitFrame_UpdateUnitEvents', StripEvents)
	hooksecurefunc('CompactUnitFrame_SetUpFrame', RememberCompact)
	hooksecurefunc('CompactUnitFrame_SetUnit', SilenceCompact)
end

function GroupFrames.HideBlizzardParty()
	if partyHidden or InCombatLockdown() then return end
	partyHidden = true
	HookCompactFrames()

	Block(PartyFrame)
	for member in PartyFrame.PartyMemberFramePool:EnumerateActive() do Block(member) end
	for index = 1, MEMBERS_PER_RAID_GROUP do Block(_G['CompactPartyFrameMember' .. index]) end
	Block(CompactPartyFrame)
end

function GroupFrames.HideBlizzardRaid()
	if raidHidden or InCombatLockdown() then return end
	raidHidden = true
	HookCompactFrames()
	Block(CompactRaidFrameContainer)
end

function GroupFrames.HideBlizzardRaidManager()
	if managerHidden then return end
	BUI.Events:AfterCombat(function()
		managerHidden = true
		Block(CompactRaidFrameManager)
	end, 'GF.HideRaidManager')
end
