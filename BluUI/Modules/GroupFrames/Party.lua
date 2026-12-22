local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local Scale = BUI.Pixel.Scale
local SetHeaderAttributes = GroupFrames.SetHeaderAttributes

local PARTY_SIZE = 5

local GROWTH = {
	DOWN = { point = 'TOP', x = 0, y = -1 },
	UP = { point = 'BOTTOM', x = 0, y = 1 },
	RIGHT = { point = 'LEFT', x = 1, y = 0 },
	LEFT = { point = 'RIGHT', x = -1, y = 0 },
}

-- a centered anchor would slide the frames sideways as people join
local PIN_LEFT = { TOP = 'TOPLEFT', BOTTOM = 'BOTTOMLEFT', INSIDE_TOP = 'INSIDE_TOPLEFT', INSIDE_BOTTOM = 'INSIDE_BOTTOMLEFT' }
local PIN_RIGHT = { TOP = 'TOPRIGHT', BOTTOM = 'BOTTOMRIGHT', INSIDE_TOP = 'INSIDE_TOPRIGHT', INSIDE_BOTTOM = 'INSIDE_BOTTOMRIGHT' }

local function Settings()
	return GroupFrames.GetDB().party
end

local function AnchorTarget(party)
	return BUI.ResolveAnchorFrame(party.anchorFrame, party.anchorPoint)
end

local function AnchorWidth(party)
	local target = AnchorTarget(party)
	if not target then return nil end
	-- a cooldown bar can be wider than its first row
	local width = target._row1W or target:GetWidth()
	return width > 0 and width or nil
end

-- raid settings come through here too, they never match a width
function GroupFrames.FrameWidth(settings)
	return settings.matchAnchorWidth and AnchorWidth(settings) or settings.width
end

local function PlaceFree(header, party, growth)
	local point, x, y = party.point, Scale(party.x), Scale(party.y)
	if growth.y > 0 then
		point = point:gsub('TOP', 'BOTTOM')
		y = y - Scale(party.height)
	elseif growth.x < 0 then
		point = point:gsub('LEFT', 'RIGHT')
		x = x + Scale(party.width)
	end
	header:ClearAllPoints()
	header:SetPoint(point, UIParent, party.relPoint, x, y)
end

local function PinGap(anchorPoint)
	local point, _, isInside = BUI.Anchor.ResolveAnchorPoint(anchorPoint)
	local gap = isInside and -1 or 1
	if point:find('BOTTOM') then return -gap end
	if point:find('TOP') then return gap end
	return 0
end

local meta = {}
local place = setmetatable({ scaleOffsets = true }, meta)

local function PlaceHeader(header, party)
	local growth = GROWTH[party.growDirection]
	if not AnchorTarget(party) then
		PlaceFree(header, party, growth)
		return nil
	end

	local pinned = (growth.x < 0 and PIN_RIGHT or PIN_LEFT)[party.anchorPoint]
	meta.__index = party
	place.anchorPoint = pinned
	place.anchorOffsetY = pinned and party.anchorOffsetY + PinGap(party.anchorPoint)
	place.noGap = pinned ~= nil
	return BUI.Anchor.ApplyPosition(header, place)
end

local syncedWidth

local function SyncAnchorWidth()
	local header, party = GroupFrames.headers.party, Settings()
	if InCombatLockdown() or not party.matchAnchorWidth then return end
	local width = AnchorWidth(party)
	if not width or width == syncedWidth then return end
	syncedWidth = width

	header:SetAttribute('oUF-initialConfigFunction', GroupFrames.SizeSnippet(width, party.height))
	GroupFrames.EachPartyChild(function(child) child:SetSize(Scale(width), Scale(party.height)) end)
end

local watched
local hooked = setmetatable({}, { __mode = 'k' })

local function WatchAnchor(target)
	watched = target
	if not target or hooked[target] then return end
	hooked[target] = true
	-- can't unhook, so an old target just gets ignored
	target:HookScript('OnSizeChanged', function(self)
		if self == watched then SyncAnchorWidth() end
	end)
end

function GroupFrames.RefreshPartyAnchor()
	local header = GroupFrames.headers.party
	if not header or InCombatLockdown() then return end
	WatchAnchor(PlaceHeader(header, Settings()))
	SyncAnchorWidth()
end

local function Visibility(party)
	if not party.enabled then return 'hide' end
	if GroupFrames.IsPartyPreviewShown() then return 'show' end

	local condition = '[group:party,nogroup:raid] show;'
	if party.raidGroup ~= 'off' then condition = condition .. '[group:raid] show;' end
	if party.showSolo and party.showPlayer then condition = '[@player,exists,nogroup:party] show;' .. condition end
	return condition .. 'hide'
end

function GroupFrames.ApplyPartyVisibility()
	GroupFrames.SetHeaderVisibility(GroupFrames.headers.party, Visibility(Settings()))
end

function GroupFrames.PrecreateParty()
	local header = GroupFrames.headers.party
	if not header or InCombatLockdown() or not Settings().enabled then return end
	GroupFrames.PrecreateHeaderChildren(header, PARTY_SIZE)
end

-- in a raid the party frames can show your own group, or a fixed one
function GroupFrames.ApplyPartyRaidMode()
	local header, party = GroupFrames.headers.party, Settings()
	if not header then return end
	local showRaid = IsInRaid() and party.raidGroup ~= 'off'
	local groupFilter = showRaid and party.raidGroup or nil
	if header:GetAttribute('showRaid') == showRaid and header:GetAttribute('groupFilter') == groupFilter then return end
	if InCombatLockdown() then
		BUI.Events:AfterCombat(GroupFrames.ApplyPartyRaidMode, 'GF.PartyRaidMode')
		return
	end
	SetHeaderAttributes(header, 'showRaid', showRaid, 'groupFilter', groupFilter)
end

local function SortOrder(party)
	if party.sortBy == 'ASSIGNEDROLE' then return party.roleOrder end
	if party.sortBy == 'CLASS' then return party.classOrder end
	return '1,2,3,4,5,6,7,8'
end

local function ConfigureHeader(header, party)
	local growth, gap = GROWTH[party.growDirection], Scale(party.spacing)
	SetHeaderAttributes(header,
		'oUF-initialConfigFunction', GroupFrames.SizeSnippet(GroupFrames.FrameWidth(party), party.height),
		'point', growth.point,
		'xOffset', growth.x * gap,
		'yOffset', growth.y * gap,
		'showPlayer', party.showPlayer,
		'showSolo', party.showSolo and party.showPlayer
	)
	GroupFrames.ApplyPartyRaidMode()
	SetHeaderAttributes(header, 'groupBy', party.sortBy, 'groupingOrder', SortOrder(party))
	GroupFrames.ApplyPartyVisibility()
end

function GroupFrames.SpawnParty()
	local header = GroupFrames.SpawnHeader(GroupFrames.FRAME_PREFIX .. 'Party',
		'showParty', true,
		'sortMethod', 'INDEX',
		'maxColumns', 1,
		'unitsPerColumn', PARTY_SIZE
	)
	GroupFrames.headers.party = header
	ConfigureHeader(header, Settings())
	GroupFrames.RefreshPartyAnchor()
	GroupFrames.PrecreateParty()
end

function GroupFrames.SetPartyEnabled(enabled)
	if not GroupFrames.headers.party then return end
	if enabled then
		GroupFrames.ApplyPartyVisibility()
	else
		GroupFrames.SetHeaderVisibility(GroupFrames.headers.party, 'hide')
	end
end

function GroupFrames.RefreshParty()
	local header, party = GroupFrames.headers.party, Settings()
	if not header then return end
	if InCombatLockdown() then
		BUI.Events:AfterCombat(GroupFrames.RefreshParty, 'GF.RefreshParty')
		return
	end

	WatchAnchor(PlaceHeader(header, party))
	ConfigureHeader(header, party)
	GroupFrames.ReflowHeader(header)
	GroupFrames.PrecreateParty()
	GroupFrames.EachPartyChild(function(child) GroupFrames.ApplyChildAll(child, party) end)
	GroupFrames.SyncPreviewChildren()
	GroupFrames.Keystone.Sync()
	GroupFrames.RefitMover('party')
end
