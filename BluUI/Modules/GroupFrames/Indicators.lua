local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local Pixel = BUI.Pixel
local Scale = Pixel.Scale

local UnitIsUnit = UnitIsUnit

-- the pixel art goes mushy without this
local PIXEL_FILTER = 'NEAREST'
local LEADER_ATLAS = 'UI-HUD-UnitFrame-Player-Group-LeaderIcon'
local ASSISTANT_TEXTURE = 'Interface\\GroupFrame\\UI-Group-AssistantIcon'

local ROLE_ATLAS = {
	TANK = 'UI-LFG-RoleIcon-Tank-Micro-Raid',
	HEALER = 'UI-LFG-RoleIcon-Healer-Micro-Raid',
	DAMAGER = 'UI-LFG-RoleIcon-DPS-Micro-Raid',
}

local ROLE_FILTERS = {
	tank = { TANK = true },
	healer = { HEALER = true },
	tankhealer = { TANK = true, HEALER = true },
}

local INDICATORS = {
	{ kind = 'role', element = 'GroupRoleIndicator', setting = 'roleIcon', atlas = ROLE_ATLAS.TANK, filter = PIXEL_FILTER },
	{ kind = 'leader', element = 'LeaderIndicator', setting = 'leaderIcon', atlas = LEADER_ATLAS, filter = PIXEL_FILTER },
	{ kind = 'assistant', element = 'AssistantIndicator', setting = 'leaderIcon', texture = ASSISTANT_TEXTURE, filter = PIXEL_FILTER },
	{ kind = 'raidTarget', element = 'RaidTargetIndicator', setting = 'raidTargetIcon', raidTarget = 8 },
	{ kind = 'resurrect', element = 'ResurrectIndicator', setting = 'resurrectIcon', atlas = 'RaidFrame-Icon-Rez' },
	{ kind = 'summon', element = 'SummonIndicator', setting = 'summonIcon', atlas = 'RaidFrame-Icon-SummonPending' },
	{ kind = 'readyCheck', element = 'ReadyCheckIndicator', setting = 'readyCheckIcon', atlas = 'UI-LFG-ReadyMark-Raid' },
	{ kind = 'combat', element = 'CombatIndicator', setting = 'combatIcon', atlas = 'UI-HUD-UnitFrame-Player-CombatIcon' },
}

-- the healer cross sits a pixel off, dropping one column and one row squares it up
local TRIM = { column = 1, row = 5 }

local function Cuts(texels, skip, length)
	local cut = Scale(length * skip / (texels - 1))
	return { { 0, cut, 0, skip }, { cut, length, skip + 1, texels } }
end

local function FitTrimmed(icon)
	local art = C_Texture.GetAtlasInfo(icon.atlas)
	local holder = icon:GetParent()
	local size = holder:GetWidth()
	local piece = 0
	for _, row in ipairs(Cuts(art.height, TRIM.row, size)) do
		for _, column in ipairs(Cuts(art.width, TRIM.column, size)) do
			local slice = icon.slices[piece] or icon
			if slice ~= icon then slice:SetAtlas(icon.atlas, nil, PIXEL_FILTER) end
			slice:SetTexCoord(column[3] / art.width, column[4] / art.width, row[3] / art.height, row[4] / art.height)
			slice:ClearAllPoints()
			slice:SetPoint('TOPLEFT', holder, 'TOPLEFT', column[1], -row[1])
			slice:SetPoint('BOTTOMRIGHT', holder, 'TOPLEFT', column[2], -row[2])
			piece = piece + 1
		end
	end
end

local function FitRoleIcon(icon)
	local trimmed = icon.atlas == ROLE_ATLAS.HEALER
	if trimmed then
		FitTrimmed(icon)
	else
		icon:ClearAllPoints()
		icon:SetTexCoord(0, 1, 0, 1)
		icon:SetAllPoints()
	end
	for _, slice in ipairs(icon.slices) do slice:SetShown(trimmed and icon:IsShown()) end
end

local function HideIcon(icon)
	icon:Hide()
	if not icon.slices then return end
	for _, slice in ipairs(icon.slices) do slice:Hide() end
end

local function ShowAtlas(icon, atlas)
	if icon:IsShown() and icon.atlas == atlas then return end
	icon:SetAtlas(atlas, nil, PIXEL_FILTER)
	icon.atlas = atlas
	icon:Show()
	if icon.slices then FitRoleIcon(icon) end
end

local function PaintRole(frame)
	local icon = frame.GroupRoleIndicator
	local role = GroupFrames.FrameRole(frame)
	local allowed = ROLE_FILTERS[GroupFrames.SettingsForFrame(frame).roleIconFilter]
	if ROLE_ATLAS[role or ''] and (not allowed or allowed[role]) then
		ShowAtlas(icon, ROLE_ATLAS[role])
	else
		HideIcon(icon)
	end
end

local function UpdateRole(frame)
	if frame.GroupRoleIndicator.previewing or not frame:IsElementEnabled('GroupRoleIndicator') then return end
	PaintRole(frame)
end

local function UpdateLeader(frame)
	local icon = frame.LeaderIndicator
	if icon.previewing then return end
	local leads
	if frame.decoy then leads = frame.decoy.leader else leads = BUI.Tools.UnitLeadsGroup(frame.unit) end
	if leads then ShowAtlas(icon, LEADER_ATLAS) else icon:Hide() end
end

local function UpdateAssistant(frame)
	local icon = frame.AssistantIndicator
	if icon.previewing then return end
	local assists = not frame.decoy and BUI.Tools.UnitAssistsGroup(frame.unit)
	if assists then icon:SetTexture(ASSISTANT_TEXTURE, nil, nil, PIXEL_FILTER) end
	icon:SetShown(assists)
end

local function PlaceIcon(icon, iconSettings)
	local holder = icon:GetParent()
	local size = Scale(iconSettings.size)
	holder:SetSize(size, size)
	holder:ClearAllPoints()
	holder:SetPoint(iconSettings.anchor, holder:GetParent(), iconSettings.anchor, Scale(iconSettings.offsetX), Scale(iconSettings.offsetY))
	if icon.slices then FitRoleIcon(icon) end
end

local function AddTexture(holder)
	local texture = holder:CreateTexture(nil, 'OVERLAY')
	Pixel.KeepSnap(texture)
	return texture
end

function GroupFrames.BuildIndicators(frame, settings)
	for _, indicator in ipairs(INDICATORS) do
		local holder = CreateFrame('Frame', nil, frame)
		holder:SetFrameLevel(frame:GetFrameLevel() + GroupFrames.Layers.indicators)
		local icon = AddTexture(holder)
		icon:SetAllPoints()
		icon:SetShown(settings[indicator.setting].enabled)
		PlaceIcon(icon, settings[indicator.setting])
		frame[indicator.element] = icon
	end

	local roleIcon = frame.GroupRoleIndicator
	roleIcon.slices = {}
	for index = 1, 3 do
		roleIcon.slices[index] = AddTexture(roleIcon:GetParent())
		roleIcon.slices[index]:Hide()
	end
	roleIcon.Override = UpdateRole
	frame.LeaderIndicator.Override = UpdateLeader
	frame.AssistantIndicator.Override = UpdateAssistant
end

local function ApplyIndicator(frame, indicator, iconSettings)
	local element = indicator.element
	local icon = frame[element]
	PlaceIcon(icon, iconSettings)
	if icon.previewing then return end

	if iconSettings.enabled then
		if not frame:IsElementEnabled(element) then frame:EnableElement(element, frame:GetAttribute('oUF-guessUnit')) end
		-- a forced ready check update would bring the last answer back
		if element ~= 'ReadyCheckIndicator' and icon.ForceUpdate and frame.unit and UnitExists(frame.unit) then icon:ForceUpdate() end
		return
	end

	if frame:IsElementEnabled(element) then frame:DisableElement(element) end
	HideIcon(icon)
	icon:SetTexture(nil)
	icon:SetAtlas(nil)
	icon.atlas = nil
end

function GroupFrames.ApplyIndicatorsToChild(child, settings)
	for _, indicator in ipairs(INDICATORS) do ApplyIndicator(child, indicator, settings[indicator.setting]) end
end

local previewing = {}

local function ShowSample(icon, indicator)
	icon.previewing = true
	if indicator.atlas then
		icon:SetAtlas(indicator.atlas, nil, indicator.filter)
		icon.atlas = indicator.atlas
		if icon.slices then FitRoleIcon(icon) end
	elseif indicator.raidTarget then
		icon:SetTexture('Interface\\TargetingFrame\\UI-RaidTargetingIcons')
		SetRaidTargetIconTexture(icon, indicator.raidTarget)
	else
		icon:SetTexture(indicator.texture, nil, nil, indicator.filter)
	end
	icon:Show()
end

-- off and on again makes oUF put its own art back
local function HideSample(frame, icon, element)
	icon.previewing = nil
	HideIcon(icon)
	if frame:IsElementEnabled(element) then
		frame:DisableElement(element)
		frame:EnableElement(element, frame:GetAttribute('oUF-guessUnit'))
	end
	if icon.ForceUpdate and frame.unit and UnitExists(frame.unit) then icon:ForceUpdate() end
end

local function PreviewOnFrames(indicator, enabled)
	GroupFrames.EachChild(function(child)
		local icon = child[indicator.element]
		if enabled then
			ShowSample(icon, indicator)
		elseif icon.previewing then
			HideSample(child, icon, indicator.element)
		end
	end)
end

function GroupFrames.PreviewIndicator(kind, enabled)
	previewing[kind] = enabled or nil
	for _, indicator in ipairs(INDICATORS) do
		if indicator.kind == kind then PreviewOnFrames(indicator, enabled) end
	end
end

function GroupFrames.IsIndicatorPreviewing(kind)
	return previewing[kind] == true
end

function GroupFrames.ClearIndicatorPreviews()
	for kind in pairs(previewing) do GroupFrames.PreviewIndicator(kind, false) end
end

function GroupFrames.ReapplyIndicatorPreviews()
	for kind in pairs(previewing) do GroupFrames.PreviewIndicator(kind, true) end
end

local targeted = {}

local function ShowBorder(frame, border)
	frame.Selection:SetShown(border ~= nil)
	if not border then return end
	local red, green, blue, alpha = unpack(border.color, 1, 4)
	Pixel.SetTemplate(frame.Selection, 0, 0, 0, 0, red, green, blue, alpha, border.thickness)
end

local function PaintStageIcon(member, indicator, iconSettings)
	local icon, kind = member[indicator.element], indicator.kind
	PlaceIcon(icon, iconSettings)
	if previewing[kind] or (iconSettings.enabled and member.decoy.icons[kind]) then
		ShowSample(icon, indicator)
	elseif kind == 'role' and iconSettings.enabled then
		PaintRole(member)
	else
		HideIcon(icon)
	end
end

function GroupFrames.PaintStageIndicators(member, settings)
	for _, indicator in ipairs(INDICATORS) do PaintStageIcon(member, indicator, settings[indicator.setting]) end
	local border = settings[member.decoy.border]
	ShowBorder(member, border and border.enabled and border or nil)
end

function GroupFrames.RefreshSelection(frame)
	local unit = frame.unit
	local settings = GroupFrames.SettingsForFrame(frame)
	local border
	targeted[frame] = nil
	if unit and settings.targetBorder.enabled and UnitIsUnit('target', unit) then
		border = settings.targetBorder
		targeted[frame] = true
	elseif unit and settings.mouseoverBorder.enabled and frame.hovered then
		border = settings.mouseoverBorder
	end

	ShowBorder(frame, border)
end

local function OnEnter(frame)
	frame.hovered = true
	GroupFrames.RefreshSelection(frame)
end

local function OnLeave(frame)
	frame.hovered = false
	GroupFrames.RefreshSelection(frame)
end

function GroupFrames.BuildSelection(frame)
	frame.Selection = BUI.Tools.OutlineFrame(frame, GroupFrames.Layers.selection)
	frame.Selection:Hide()
	frame:HookScript('OnEnter', OnEnter)
	frame:HookScript('OnLeave', OnLeave)
end

local function RefreshIfTarget(child)
	if child.unit and UnitIsUnit('target', child.unit) then GroupFrames.RefreshSelection(child) end
end

local previous = {}

local function OnTargetChanged()
	-- refreshing writes to targeted, so walk a copy
	for frame in pairs(targeted) do previous[#previous + 1] = frame end
	for index = #previous, 1, -1 do
		GroupFrames.RefreshSelection(previous[index])
		previous[index] = nil
	end

	local inGroup = UnitPlayerOrPetInRaid('target') or UnitPlayerOrPetInParty('target') or UnitIsUnit('target', 'player')
	if inGroup then GroupFrames.EachChild(RefreshIfTarget) end
end

function GroupFrames.HookSelection()
	BUI.Events:Register('PLAYER_TARGET_CHANGED', 'GF.Selection', OnTargetChanged)
end

BUI.Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'GroupFrames.Role', function()
	GroupFrames.EachChild(function(child)
		if child:IsVisible() and child.unit and UnitIsUnit(child.unit, 'player') then UpdateRole(child) end
	end)
end)
