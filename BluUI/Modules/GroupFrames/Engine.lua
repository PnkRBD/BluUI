local _, BUI = ...

local GroupFrames = BUI.GroupFrames

local CreateFrame         = CreateFrame
local UIParent            = UIParent
local RegisterStateDriver = RegisterStateDriver
local IsSecret            = BUI.Tools.IsSecretValue

function GroupFrames.ConfigSnippet(width, height)
	return ([[
		self:SetWidth(%s)
		self:SetHeight(%s)
		UnregisterUnitWatch(self)
		self:SetAttribute("statehidden", nil)
	]]):format(BUI.Pixel.Scale(width), BUI.Pixel.Scale(height))
end

local ButtonMethods        = getmetatable(CreateFrame("Button")).__index
local RawRegisterUnitEvent = ButtonMethods.RegisterUnitEvent
local RawUnregisterEvent   = ButtonMethods.UnregisterEvent

local function SilenceEvents(child)
	local unitEvents = child.unitEvents
	if child._bluSilenced or not unitEvents then return end
	child._bluSilenced = true
	for event in pairs(unitEvents) do RawUnregisterEvent(child, event) end
end

local function WakeEvents(child)
	if not child._bluSilenced then return end
	child._bluSilenced = nil
	local unit = child.__unit
	if not unit then return end
	for event in pairs(child.unitEvents) do RawRegisterUnitEvent(child, event, unit, child.__realUnit) end
end

local function ParkChild(child)
	SilenceEvents(child)
	if child._bluAurasBuilt then GroupFrames.RebindAuraUnit(child, nil) end
end

local function WakeChild(child)
	WakeEvents(child)
	if child._bluAurasBuilt then GroupFrames.RebindAuraUnit(child, child.unit) end
end

function GroupFrames.SpawnHeader(name, ...)
	local holder = CreateFrame("Frame", name .. "Holder", UIParent, "SecureFrameTemplate")
	holder:SetAllPoints()
	holder:Hide()
	local header = BUI.oUF:SpawnHeader(name, nil, ...)
	local level = header:GetFrameLevel()
	header:SetParent(holder)
	header:SetFrameLevel(level)
	header:Show()
	header._bluHolder = holder
	holder:HookScript("OnHide", function() GroupFrames.ForEachHeaderChild(header, ParkChild) end)
	holder:HookScript("OnShow", function() GroupFrames.ForEachHeaderChild(header, WakeChild) end)
	return header
end

function GroupFrames.SetHeaderVisibility(header, condition)
	local holder = header._bluHolder
	if holder._bluVisibility == condition then return end
	holder._bluVisibility = condition
	RegisterStateDriver(holder, "visibility", condition)
end

function GroupFrames.SetHeaderAttribute(header, name, value)
	if header:GetAttribute(name) == value then return end
	header:SetAttribute(name, value)
end

local largeMerged
local AURA_KINDS = { "buffs", "debuffs", "bigDef", "crowdControl" }

function GroupFrames.InvalidateLargeRaidSettings()
	largeMerged = nil
end

local function ScaledAuraConfig(raidConfig, scale)
	return setmetatable({}, {
		__index = function(_, key)
			local value = raidConfig[key]
			if key == "size" and value then return math.max(1, math.floor(value * scale + 0.5)) end
			return value
		end,
		__newindex = raidConfig,
	})
end

function GroupFrames.LargeRaidSettings()
	if not largeMerged then
		local raidSettings = GroupFrames.GetDB().raid
		local largeSettings = raidSettings.large
		largeMerged = setmetatable({
			width        = largeSettings.width,
			height       = largeSettings.height,
			powerHeight  = largeSettings.powerHeight,
			spacing      = largeSettings.spacing,
			groupSpacing = largeSettings.groupSpacing,
			groupsPerRow = largeSettings.groupsPerRow,
		}, { __index = raidSettings })
		local widthScale = largeSettings.width / raidSettings.width
		local heightScale = largeSettings.height / raidSettings.height
		local auraScale = math.min(widthScale, heightScale)
		for _, kind in ipairs(AURA_KINDS) do
			largeMerged[kind] = ScaledAuraConfig(raidSettings[kind], auraScale)
		end
	end
	return largeMerged
end

local function SectionForFrame(frame)
	local section = frame._bluSection
	if not section then
		local parentName = frame:GetParent():GetName() or ""
		if parentName == GroupFrames.FRAME_PREFIX .. "Party" then
			section = "party"
		elseif parentName:find(GroupFrames.FRAME_PREFIX .. "RaidL", 1, true) == 1 then
			section = "raidLarge"
		else
			section = "raid"
		end
		frame._bluSection = section
	end
	return section
end

GroupFrames.SectionForFrame = SectionForFrame

function GroupFrames.SettingsForFrame(frame)
	local section = SectionForFrame(frame)
	if section == "raidLarge" then return GroupFrames.LargeRaidSettings() end
	return GroupFrames.GetDB()[section]
end

function GroupFrames.ForEachHeaderChild(header, callback)
	if not header then return end
	local children = header._bluChildren
	if not children then
		children = {}
		header._bluChildren = children
	end
	local newChild = header:GetAttribute("child" .. (#children + 1))
	while newChild do
		children[#children + 1] = newChild
		newChild = header:GetAttribute("child" .. (#children + 1))
	end
	for childIndex = 1, #children do callback(children[childIndex]) end
end

function GroupFrames.EachPartyChild(callback) GroupFrames.ForEachHeaderChild(GroupFrames.headers.party, callback) end

function GroupFrames.EachRaidChild(callback)
	local raid = GroupFrames.headers.raid
	if raid then
		for headerIndex = 1, #raid do GroupFrames.ForEachHeaderChild(raid[headerIndex], callback) end
	end
	if GroupFrames.headers.raidWide then GroupFrames.ForEachHeaderChild(GroupFrames.headers.raidWide, callback) end
	local large = GroupFrames.headers.raidLarge
	if large then
		for headerIndex = 1, #large do GroupFrames.ForEachHeaderChild(large[headerIndex], callback) end
	end
	if GroupFrames.headers.raidLargeWide then GroupFrames.ForEachHeaderChild(GroupFrames.headers.raidLargeWide, callback) end
end

function GroupFrames.EachChild(callback)
	GroupFrames.EachPartyChild(callback)
	GroupFrames.EachRaidChild(callback)
end

function GroupFrames.CanBuildChildren()
	return not InCombatLockdown()
end

function GroupFrames.PrecreateHeaderChildren(header, wantedCount)
	if not header or (header._bluPrebuilt or 0) >= wantedCount then return end
	local holder = header._bluHolder
	local wasShown = holder:IsShown()
	header:SetAttribute("startingIndex", 1 - wantedCount)
	holder:Show()
	header:SetAttribute("startingIndex", 1)
	if not wasShown then holder:Hide() end
	if header:GetAttribute("child" .. wantedCount) then
		header._bluPrebuilt = wantedCount
	end
end

function GroupFrames.ApplyChildAll(child, settings, geometry)
	GroupFrames.ApplyGeometry(child, geometry)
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
		if child:IsElementEnabled("Health") then child.Health:ForceUpdate() end
		if child:IsElementEnabled("Power") then child.Power:ForceUpdate() end
	end
	GroupFrames.RepaintPreviewChild(child)
end

function GroupFrames.RecolorChild(child, settings)
	GroupFrames.ApplyFrameColors(child, settings, child.unit)
	GroupFrames.ApplyAbsorbToChild(child, settings)
	GroupFrames.RestyleDispelHighlight(child)
	if child.unit then child.Health.PostUpdateColor(child.Health, child.unit) end
	GroupFrames.ApplyTextColors(child, settings)
	GroupFrames.ReTagHp(child, settings)
	if child.unit then child:UpdateTags() end
	GroupFrames.RefreshDispelBorder(child)
	GroupFrames.RefreshSelection(child)
	GroupFrames.ApplyAggroToChild(child, settings)
	GroupFrames.RepaintPreviewChild(child)
end

function GroupFrames.RefreshAll(section)
	if section ~= "raid"  then GroupFrames.RefreshParty() end
	if section ~= "party" then GroupFrames.RefreshRaid()  end
	GroupFrames.RefreshAuras(section)
end

local sweepInCombat = false

local function SweepChild(child)
	if not child._preview and not child:GetAttribute("unit") then
		child._bluRosterUnit, child._bluRosterGUID = nil, nil
		return
	end
	local unit = child.unit
	local guid = unit and UnitGUID(unit) or false
	if guid and IsSecret(guid) then guid = child._bluRosterGUID end
	local role = unit and UnitGroupRolesAssigned(unit) or ""
	if IsSecret(role) then role = "" end
	local roleChanged = child._bluRosterRole ~= role
	local changed = roleChanged or child._bluRosterUnit ~= unit or child._bluRosterGUID ~= guid
	child._bluRosterUnit, child._bluRosterGUID, child._bluRosterRole = unit, guid, role

	GroupFrames.FinishChildAuraSetup(child)
	local settings = GroupFrames.SettingsForFrame(child)
	if roleChanged or not child._bluRosterGeom then
		if sweepInCombat then
			child._bluRosterGeom = false
		else
			GroupFrames.ApplyGeometry(child, settings)
			child._bluRosterGeom = true
		end
	end
	if changed then
		GroupFrames.ApplyTextColors(child, settings)
		GroupFrames.RewireAuraEvents(child, unit)
		GroupFrames.MarkAurasDirty(child)
	end
	GroupFrames.ReflowAuraVisibility(child)
	GroupFrames.RepaintPreviewChild(child)
end

local function RosterSweep()
	if GroupFrames.GetDB().hideBlizzardFrames ~= false then
		GroupFrames.HideBlizzardParty()
		GroupFrames.HideBlizzardRaid()
		GroupFrames.HideBlizzardRaidManager()
	end
	GroupFrames.ApplyPartyRaidMode()
	GroupFrames.UpdateInstanceClamp()
	GroupFrames.PrecreateParty()
	GroupFrames.PrecreateRaid()
	sweepInCombat = InCombatLockdown()
	if not sweepInCombat then GroupFrames.SyncPreviewChildren() end
	GroupFrames.EachChild(SweepChild)
	GroupFrames.SyncReachabilitySweep()
	GroupFrames.Keystone.Sync()
end

local DispatchRosterSweep = BUI.Dispatcher.New(RosterSweep)

function GroupFrames.RefreshColors()
	local db = GroupFrames.GetDB()
	GroupFrames.EachPartyChild(function(child) GroupFrames.RecolorChild(child, db.party) end)
	GroupFrames.EachRaidChild(function(child) GroupFrames.RecolorChild(child, db.raid) end)
end

function GroupFrames.CloseAllPreviews()
	GroupFrames.LockMovers()
	GroupFrames.StopDispelPreview()
	GroupFrames.ClearIndicatorPreviews()
	GroupFrames.ClearAuraPreviews()
	GroupFrames.SetPartyPreview(false)
	GroupFrames.SetRaidPreview(false)
end

local rosterHooked
local ROSTER_EVENTS = {
	"GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_ROLES_ASSIGNED", "PARTY_MEMBER_ENABLE",
	"PARTY_MEMBER_DISABLE", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED",
}

function GroupFrames.Setup()
	local oUF = BUI.oUF
	oUF:RegisterStyle(GroupFrames.STYLE_NAME, GroupFrames.Style)
	oUF:Factory(function()
		oUF:SetActiveStyle(GroupFrames.STYLE_NAME)
		GroupFrames.SpawnParty()
		GroupFrames.SpawnRaid()
	end)
	GroupFrames.HookSelection()

	if not rosterHooked then
		rosterHooked = true
		local function OnRosterEvent(event)
			if event == "PLAYER_REGEN_ENABLED" then
				BUI.Events:AfterCombatSettled(DispatchRosterSweep, "GF.RosterSweep")
				return
			end
			if event == "PLAYER_ENTERING_WORLD" then GroupFrames.RebindAllAuras() end
			DispatchRosterSweep()
		end
		for _, event in ipairs(ROSTER_EVENTS) do BUI.Events:Register(event, "GF.Roster", OnRosterEvent) end
		BUI.Tools.OnAuraQueriesUnblocked(DispatchRosterSweep, "GF.RosterSweep")
	end
	GroupFrames.SyncReachabilitySweep()
end

function GroupFrames.SetFramesEnabled(enabled)
	GroupFrames.SetPartyEnabled(enabled)
	GroupFrames.SetRaidEnabled(enabled)
	GroupFrames.SyncReachabilitySweep()
end
