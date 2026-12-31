local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local Scale = BUI.Pixel.Scale
local SetHeaderAttributes = GroupFrames.SetHeaderAttributes
local SetHeaderVisibility = GroupFrames.SetHeaderVisibility

local GROUPS = 8
local GROUP_SIZE = 5
local RAID_SIZE = GROUPS * GROUP_SIZE
local GROUP_ORDER = '1,2,3,4,5,6,7,8'
local MYTHIC_RAID = 16

-- two sets of headers, sizes can't change in combat but a visibility macro can swap them
-- each one has 8 groups plus a wide header for sorting the whole raid together
local normal = { suffix = 'Raid', groups = {} }
local large = { suffix = 'RaidL', groups = {}, isLarge = true }

local allowedGroups = GROUPS

local function Settings()
	return GroupFrames.GetDB().raid
end

local function BankSettings(bank)
	return bank.isLarge and GroupFrames.LargeRaidSettings() or Settings()
end

-- groupIndex is nil for the wide header
local function Visibility(bank, groupIndex)
	local raid = Settings()
	local isWide = groupIndex == nil
	if not raid.enabled or isWide ~= raid.raidWideSorting then return 'hide' end
	if groupIndex and groupIndex > allowedGroups then return 'hide' end
	if GroupFrames.IsRaidPreviewShown() then return bank.isLarge and 'hide' or 'show' end

	local threshold = raid.large.threshold
	if not raid.large.enabled then return bank.isLarge and 'hide' or '[group:raid] show;hide' end
	if bank.isLarge then return ('[group:raid,@raid%d,exists] show; hide'):format(threshold) end
	return ('[@raid%d,exists] hide; [group:raid] show; hide'):format(threshold)
end

local function EachHeader(Visit)
	for _, bank in ipairs({ normal, large }) do
		for groupIndex, header in ipairs(bank.groups) do Visit(header, bank, groupIndex) end
		if bank.wide then Visit(bank.wide, bank) end
	end
end

function GroupFrames.ApplyRaidVisibility()
	EachHeader(function(header, bank, groupIndex) SetHeaderVisibility(header, Visibility(bank, groupIndex)) end)
end

local function ApplyGroupFilter()
	local shown = GROUP_ORDER:sub(1, allowedGroups * 2 - 1)
	for _, bank in ipairs({ normal, large }) do
		if bank.wide then SetHeaderAttributes(bank.wide, 'groupFilter', shown) end
	end
	GroupFrames.ApplyRaidVisibility()
end

-- the block is shorter or taller now, what it hangs on in edit mode has to hear
local function ApplyGroupCount()
	ApplyGroupFilter()
	BUI.Anchor.OnAnchorSizeChanged()
end

-- 8, or fewer inside a raid when the benched groups are left out
function GroupFrames.RaidGroupsShown()
	return allowedGroups
end

-- people benched in group 7 and 8 don't need frames
function GroupFrames.UpdateInstanceClamp()
	local groups = GROUPS
	if Settings().clampGroups then
		local _, instanceType, difficultyID = GetInstanceInfo()
		if difficultyID == MYTHIC_RAID then
			groups = 4
		elseif instanceType == 'raid' then
			groups = 6
		end
	end
	if groups == allowedGroups then return end
	allowedGroups = groups
	if normal.wide then BUI.Events:AfterCombat(ApplyGroupCount, 'GF.GroupCount') end
end

local function PlaceHeader(header, raid, groupIndex)
	local x, y = Scale(raid.x), Scale(raid.y)
	if groupIndex then
		local perRow = math.max(1, raid.groupsPerRow)
		local column, row = (groupIndex - 1) % perRow, math.floor((groupIndex - 1) / perRow)
		local width, height, gap = Scale(raid.width), Scale(raid.height), Scale(raid.spacing)
		if raid.vertical then
			height = height * GROUP_SIZE + gap * (GROUP_SIZE - 1)
		else
			width = width * GROUP_SIZE + gap * (GROUP_SIZE - 1)
		end

		local groupGap = Scale(raid.groupSpacing)
		x = x + column * (width + groupGap)
		y = y + row * (height + groupGap) * (raid.growUp and 1 or -1)
	end
	header:ClearAllPoints()
	header:SetPoint(raid.point, UIParent, raid.relPoint, x, y)
end

function GroupFrames.PlaceRaidHeaders()
	EachHeader(function(header, bank, groupIndex) PlaceHeader(header, BankSettings(bank), groupIndex) end)
end

local function SetGrowth(header, raid)
	local gap = Scale(raid.spacing)
	local point, x, y = 'TOP', 0, -gap
	if not raid.vertical then
		point, x, y = 'LEFT', gap, 0
	elseif raid.growUp then
		point, y = 'BOTTOM', gap
	end
	SetHeaderAttributes(header,
		'oUF-initialConfigFunction', GroupFrames.SizeSnippet(raid.width, raid.height),
		'point', point,
		'xOffset', x,
		'yOffset', y
	)
end

-- groupBy, order, sort method
local function WideSort(raid)
	if raid.wideSortBy == 'CLASS' then return 'CLASS', raid.classOrder, 'INDEX' end
	if raid.wideSortBy == 'NAME' then return nil, GROUP_ORDER, 'NAME' end
	if raid.wideSortBy == 'INDEX' then return nil, GROUP_ORDER, 'INDEX' end
	return 'ASSIGNEDROLE', raid.roleOrder, 'INDEX'
end

local function SetColumns(header, raid)
	local perColumn = math.clamp(raid.wideUnitsPerColumn, 1, RAID_SIZE)
	local groupBy, order, sortMethod = WideSort(raid)
	local side = 'LEFT'
	if not raid.vertical then side = raid.growUp and 'BOTTOM' or 'TOP' end
	SetHeaderAttributes(header,
		'unitsPerColumn', perColumn,
		'maxColumns', math.ceil(RAID_SIZE / perColumn),
		'columnSpacing', Scale(raid.groupSpacing),
		'columnAnchorPoint', side,
		'groupBy', groupBy,
		'groupingOrder', order,
		'sortMethod', sortMethod
	)
end

local function ConfigureHeader(header, bank, groupIndex)
	local raid = BankSettings(bank)
	SetGrowth(header, raid)
	if not groupIndex then SetColumns(header, raid) end
	PlaceHeader(header, raid, groupIndex)
	SetHeaderVisibility(header, Visibility(bank, groupIndex))
end

local function SpawnHeader(bank, name, ...)
	local header = GroupFrames.SpawnHeader(GroupFrames.FRAME_PREFIX .. bank.suffix .. name, 'showRaid', true, 'showPlayer', true, 'showSolo', false, ...)
	table.insert(GroupFrames.headers.raid, header)
	return header
end

local function SpawnBank(bank)
	for groupIndex = 1, GROUPS do
		bank.groups[groupIndex] = SpawnHeader(bank, groupIndex,
			'groupFilter', tostring(groupIndex),
			'groupingOrder', GROUP_ORDER,
			'groupBy', 'GROUP',
			'maxColumns', 1,
			'unitsPerColumn', GROUP_SIZE
		)
		ConfigureHeader(bank.groups[groupIndex], bank, groupIndex)
	end
	bank.wide = SpawnHeader(bank, 'Wide', 'groupFilter', GROUP_ORDER)
	ConfigureHeader(bank.wide, bank)
end

local function EnsureLargeBank()
	if large.wide or not Settings().large.enabled or InCombatLockdown() then return end
	SpawnBank(large)
end

function GroupFrames.PrecreateRaid()
	local raid = Settings()
	if not normal.wide or InCombatLockdown() or not raid.enabled then return end
	EachHeader(function(header, bank, groupIndex)
		if bank.isLarge and not raid.large.enabled then return end
		if not groupIndex and raid.raidWideSorting then
			GroupFrames.PrecreateHeaderChildren(header, RAID_SIZE)
		elseif groupIndex and Visibility(bank, groupIndex) ~= 'hide' then
			GroupFrames.PrecreateHeaderChildren(header, GROUP_SIZE)
		end
	end)
end

function GroupFrames.SpawnRaid()
	GroupFrames.InvalidateLargeRaidSettings()
	GroupFrames.headers.raid = {}
	SpawnBank(normal)
	EnsureLargeBank()
	GroupFrames.UpdateInstanceClamp()
	BUI.Events:AfterCombat(ApplyGroupFilter, 'GF.RoleFilter')
	GroupFrames.PrecreateRaid()
end

function GroupFrames.PreviewRaidHeaders()
	return Settings().raidWideSorting and { normal.wide } or normal.groups
end

function GroupFrames.SetRaidEnabled(enabled)
	if enabled then
		GroupFrames.ApplyRaidVisibility()
	else
		EachHeader(function(header) SetHeaderVisibility(header, 'hide') end)
	end
end

function GroupFrames.RefreshRaid()
	if not normal.wide then return end
	if InCombatLockdown() then
		BUI.Events:AfterCombat(GroupFrames.RefreshRaid, 'GF.RefreshRaid')
		return
	end

	GroupFrames.InvalidateLargeRaidSettings()
	EnsureLargeBank()
	GroupFrames.UpdateInstanceClamp()
	EachHeader(function(header, bank, groupIndex)
		local raid = BankSettings(bank)
		ConfigureHeader(header, bank, groupIndex)
		GroupFrames.ReflowHeader(header)
		GroupFrames.ForEachHeaderChild(header, function(child) GroupFrames.ApplyChildAll(child, raid) end)
	end)
	ApplyGroupFilter()
	GroupFrames.PrecreateRaid()
	GroupFrames.SyncPreviewChildren()
	GroupFrames.RefitMover('raid')
end
