local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local Scale = BUI.Pixel.Scale
local IsSecret = BUI.Tools.IsSecretValue

local ROSTER_EVENTS = {
	'GROUP_ROSTER_UPDATE', 'PLAYER_ENTERING_WORLD', 'PLAYER_ROLES_ASSIGNED', 'PARTY_MEMBER_ENABLE',
	'PARTY_MEMBER_DISABLE', 'ZONE_CHANGED_NEW_AREA', 'PLAYER_REGEN_ENABLED',
}

-- oUF replaces these two on its frames, we want the real ones
local ButtonMethods = getmetatable(CreateFrame('Button')).__index
local RegisterUnitEvent = ButtonMethods.RegisterUnitEvent
local UnregisterEvent = ButtonMethods.UnregisterEvent

function GroupFrames.SizeSnippet(width, height)
	return ([[
		self:SetWidth(%s)
		self:SetHeight(%s)
		UnregisterUnitWatch(self)
		self:SetAttribute("statehidden", nil)
	]]):format(Scale(width), Scale(height))
end

-- a hidden header still gets every health tick, so its frames go quiet
local function ParkChild(child)
	if child.unitEvents and not child.silenced then
		child.silenced = true
		for event in pairs(child.unitEvents) do UnregisterEvent(child, event) end
	end
	if child.aurasBuilt then GroupFrames.RebindAuraUnit(child, nil) end
end

local function WakeChild(child)
	if child.silenced then
		child.silenced = nil
		if child.__unit then
			for event in pairs(child.unitEvents) do RegisterUnitEvent(child, event, child.__unit, child.__realUnit) end
		end
	end
	if child.aurasBuilt then GroupFrames.RebindAuraUnit(child, child.unit) end
end

function GroupFrames.SpawnHeader(name, ...)
	local holder = CreateFrame('Frame', name .. 'Holder', UIParent, 'SecureFrameTemplate')
	holder:SetAllPoints()
	holder:Hide()

	local header = BUI.oUF:SpawnHeader(name, nil, ...)
	local level = header:GetFrameLevel()
	header.holder = holder
	header.children = {}
	header:SetParent(holder)
	header:SetFrameLevel(level)
	header:Show()

	holder:HookScript('OnHide', function() GroupFrames.ForEachHeaderChild(header, ParkChild) end)
	holder:HookScript('OnShow', function() GroupFrames.ForEachHeaderChild(header, WakeChild) end)
	return header
end

function GroupFrames.SetHeaderVisibility(header, condition)
	local holder = header.holder
	if holder.condition == condition then return end
	holder.condition = condition
	RegisterStateDriver(holder, 'visibility', condition)
end

-- every attribute change makes Blizzard sort the whole header again
function GroupFrames.SetHeaderAttributes(header, ...)
	for index = 1, select('#', ...), 2 do
		local name, value = select(index, ...)
		if header:GetAttribute(name) ~= value then header:SetAttribute(name, value) end
	end
end

local largeSettings

function GroupFrames.InvalidateLargeRaidSettings()
	largeSettings = nil
end

local function ScaledAuraSettings(auraSettings, scale)
	return setmetatable({}, {
		__index = function(_, key)
			local value = auraSettings[key]
			if key == 'size' then return math.max(1, math.round(value * scale)) end
			return value
		end,
		__newindex = auraSettings,
	})
end

-- raid settings with the large raid sizes on top, icons shrunk to fit
function GroupFrames.LargeRaidSettings()
	if largeSettings then return largeSettings end

	local raid = GroupFrames.GetDB().raid
	local large = raid.large
	largeSettings = setmetatable({
		width = large.width,
		height = large.height,
		powerHeight = large.powerHeight,
		spacing = large.spacing,
		groupSpacing = large.groupSpacing,
		groupsPerRow = large.groupsPerRow,
	}, { __index = raid })

	local scale = math.min(large.width / raid.width, large.height / raid.height)
	for _, kind in ipairs(GroupFrames.AURA_KINDS) do
		largeSettings[kind] = ScaledAuraSettings(raid[kind], scale)
	end
	return largeSettings
end

function GroupFrames.SectionForFrame(frame)
	if frame.section then return frame.section end

	local parentName = frame:GetParent():GetName()
	if parentName == GroupFrames.FRAME_PREFIX .. 'Party' then
		frame.section = 'party'
	elseif parentName:find(GroupFrames.FRAME_PREFIX .. 'RaidL', 1, true) == 1 then
		frame.section = 'raidLarge'
	else
		frame.section = 'raid'
	end
	return frame.section
end

function GroupFrames.SettingsForFrame(frame)
	local section = GroupFrames.SectionForFrame(frame)
	if section == 'raidLarge' then return GroupFrames.LargeRaidSettings() end
	return GroupFrames.GetDB()[section]
end

function GroupFrames.ForEachHeaderChild(header, Visit)
	local children = header.children
	local child = header:GetAttribute('child' .. (#children + 1))
	while child do
		children[#children + 1] = child
		child = header:GetAttribute('child' .. (#children + 1))
	end
	for index = 1, #children do Visit(children[index]) end
end

function GroupFrames.EachPartyChild(Visit)
	local header = GroupFrames.headers.party
	if header then GroupFrames.ForEachHeaderChild(header, Visit) end
end

function GroupFrames.EachRaidChild(Visit)
	local headers = GroupFrames.headers.raid
	if not headers then return end
	for index = 1, #headers do GroupFrames.ForEachHeaderChild(headers[index], Visit) end
end

function GroupFrames.EachChild(Visit)
	GroupFrames.EachPartyChild(Visit)
	GroupFrames.EachRaidChild(Visit)
end

-- a header only makes buttons for people it can see, and can't make any in combat
function GroupFrames.PrecreateHeaderChildren(header, count)
	if (header.prebuilt or 0) >= count then return end

	local holder = header.holder
	local wasShown = holder:IsShown()
	header:SetAttribute('startingIndex', 1 - count)
	holder:Show()
	header:SetAttribute('startingIndex', 1)
	if not wasShown then holder:Hide() end
	if header:GetAttribute('child' .. count) then header.prebuilt = count end
end

-- buttons keep their old points when a header grows another way
function GroupFrames.ReflowHeader(header)
	GroupFrames.ForEachHeaderChild(header, function(child) child:ClearAllPoints() end)
	if not header:IsVisible() then return end
	header:Hide()
	header:Show()
end

function GroupFrames.ApplyChildAll(child, settings)
	GroupFrames.ApplyGeometry(child, settings)
	GroupFrames.ApplyFrameColors(child, settings, child.unit)
	GroupFrames.ApplyBarTextures(child, settings)
	GroupFrames.ApplyAbsorbToChild(child, settings)
	GroupFrames.RestyleDispelHighlight(child)
	GroupFrames.ApplyTextToChild(child, settings)
	GroupFrames.ApplyIndicatorsToChild(child, settings)
	GroupFrames.ApplyKeystoneToChild(child, settings)
	GroupFrames.RefreshSelection(child)
	GroupFrames.ApplyAggroToChild(child, settings)
	if child.unit then
		if child:IsElementEnabled('Health') then child.Health:ForceUpdate() end
		if child:IsElementEnabled('Power') then child.Power:ForceUpdate() end
	end
	GroupFrames.RepaintPreviewChild(child)
end

local function RecolorChild(child)
	local settings = GroupFrames.SettingsForFrame(child)
	GroupFrames.ApplyFrameColors(child, settings, child.unit)
	GroupFrames.ApplyAbsorbToChild(child, settings)
	GroupFrames.RestyleDispelHighlight(child)
	if child.unit then child.Health:PostUpdateColor(child.unit) end
	GroupFrames.ApplyTextColors(child, settings)
	GroupFrames.RetagHealth(child, settings)
	if child.unit then child:UpdateTags() end
	GroupFrames.RefreshDispelBorder(child)
	GroupFrames.RefreshSelection(child)
	GroupFrames.ApplyAggroToChild(child, settings)
	GroupFrames.RepaintPreviewChild(child)
end

function GroupFrames.RefreshColors()
	GroupFrames.EachChild(RecolorChild)
end

function GroupFrames.RefreshAll(section)
	if section ~= 'raid' then GroupFrames.RefreshParty() end
	if section ~= 'party' then GroupFrames.RefreshRaid() end
	GroupFrames.RefreshAuras(section)
end

function GroupFrames.CloseAllPreviews()
	GroupFrames.LockMovers()
	GroupFrames.StopDispelPreview()
	GroupFrames.ClearIndicatorPreviews()
	GroupFrames.ClearAuraPreviews()
	GroupFrames.SetPartyPreview(false)
	GroupFrames.SetRaidPreview(false)
end

local function SweepChild(child)
	if not child.decoy and not child:GetAttribute('unit') then
		child.seatUnit, child.seatGUID = nil, nil
		return
	end

	local unit = child.unit
	local guid = unit and UnitGUID(unit) or false
	if guid and IsSecret(guid) then guid = child.seatGUID end
	local role = unit and UnitGroupRolesAssigned(unit) or ''
	if IsSecret(role) then role = '' end

	local roleChanged = child.seatRole ~= role
	local changed = roleChanged or child.seatUnit ~= unit or child.seatGUID ~= guid
	child.seatUnit, child.seatGUID, child.seatRole = unit, guid, role

	GroupFrames.FinishChildAuraSetup(child)
	local settings = GroupFrames.SettingsForFrame(child)
	if roleChanged or not child.seatSized then
		-- no resizing in combat, the sweep after the fight picks it up
		child.seatSized = not InCombatLockdown()
		if child.seatSized then GroupFrames.ApplyGeometry(child, settings) end
	end
	if changed then
		GroupFrames.ApplyTextColors(child, settings)
		GroupFrames.RewireAuras(child, unit)
		GroupFrames.MarkLifeDirty(child)
	end
	GroupFrames.ReflowAuraVisibility(child)
	GroupFrames.RepaintPreviewChild(child)
end

function GroupFrames.HideBlizzardFrames()
	GroupFrames.HideBlizzardParty()
	GroupFrames.HideBlizzardRaid()
	GroupFrames.HideBlizzardRaidManager()
end

local QueueRosterSweep = BUI.Dispatcher.New(function()
	if GroupFrames.GetDB().hideBlizzardFrames then GroupFrames.HideBlizzardFrames() end
	GroupFrames.ApplyPartyRaidMode()
	GroupFrames.UpdateInstanceClamp()
	GroupFrames.PrecreateParty()
	GroupFrames.PrecreateRaid()
	if not InCombatLockdown() then GroupFrames.SyncPreviewChildren() end
	GroupFrames.EachChild(SweepChild)
	GroupFrames.SyncReachabilitySweep()
	GroupFrames.Keystone.Sync()
end)

local function OnRosterEvent(event)
	if event == 'PLAYER_REGEN_ENABLED' then
		BUI.Events:AfterCombatSettled(QueueRosterSweep, 'GF.RosterSweep')
		return
	end
	if event == 'PLAYER_ENTERING_WORLD' then GroupFrames.RebindAllAuras() end
	QueueRosterSweep()
end

function GroupFrames.Setup()
	local oUF = BUI.oUF
	oUF:RegisterStyle(GroupFrames.STYLE_NAME, GroupFrames.Style)
	oUF:Factory(function()
		oUF:SetActiveStyle(GroupFrames.STYLE_NAME)
		GroupFrames.SpawnParty()
		GroupFrames.SpawnRaid()
	end)
	GroupFrames.HookSelection()

	for _, event in ipairs(ROSTER_EVENTS) do BUI.Events:Register(event, 'GF.Roster', OnRosterEvent) end
	BUI.Tools.OnAuraQueriesUnblocked(QueueRosterSweep, 'GF.RosterSweep')
	GroupFrames.SyncReachabilitySweep()
end

function GroupFrames.SetFramesEnabled(enabled)
	GroupFrames.SetPartyEnabled(enabled)
	GroupFrames.SetRaidEnabled(enabled)
	GroupFrames.SyncReachabilitySweep()
end
