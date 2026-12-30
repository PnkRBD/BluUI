local _, BUI = ...

local Anchor = BUI.Anchor
local EditMode = BUI.EditMode
local GroupFrames = BUI.GroupFrames
local UnitFrames = BUI.UnitFrames
local Scale = BUI.Pixel.Scale

local UNIT_SIZE = { widthMin = 50, widthMax = 1500, heightMin = 1, heightMax = 500 }
local GROUP_SIZE = { widthMin = 50, widthMax = 300, heightMin = 18, heightMax = 80 }
local PARTY_SIZE = 5
local RAID = { groups = 8, size = 40 }
local SPOT_KEYS = { posX = 'x', posY = 'y' }

local SINGLES = {
	{ unit = 'player', name = 'Player' },
	{ unit = 'target', name = 'Target' },
	{ unit = 'targettarget', name = 'Target of target' },
	{ unit = 'focus', name = 'Focus' },
	{ unit = 'pet', name = 'Pet' },
}

local function Sizes(GetSettings, limits)
	return {
		{
			label = 'Width', axis = 'width', min = limits.widthMin, max = limits.widthMax,
			get = function() return GetSettings().width end,
			set = function(value) GetSettings().width = value end,
		},
		{
			label = 'Height', axis = 'height', min = limits.heightMin, max = limits.heightMax,
			get = function() return GetSettings().height end,
			set = function(value) GetSettings().height = value end,
		},
	}
end

-- how big a row of them is, with the gaps
local function Span(count, size, gap)
	return count * (size + gap) - gap
end

-- these keep their spot in a table of its own
local function SpotSettings(GetSettings)
	return setmetatable({}, {
		__index = function(_, key)
			local settings = GetSettings()
			if SPOT_KEYS[key] then return settings.position[SPOT_KEYS[key]] end
			return settings[key]
		end,
		__newindex = function(_, key, value)
			local settings = GetSettings()
			if SPOT_KEYS[key] then
				settings.position[SPOT_KEYS[key]] = value
			else
				settings[key] = value
			end
		end,
	})
end

local function ShowSample(unit, isOn)
	-- one from the settings page has its own drag hint, so that goes first
	UnitFrames.HidePreview(unit)
	if isOn then UnitFrames.ShowPreview(unit) end
end

-- the colors are for every frame, so they all go
local function RestyleAll()
	UnitFrames.Refresh()
	UnitFrames.UpdatePreviews()
end

local function AddSingle(unit, name)
	local function GetSettings() return UnitFrames.GetUnitSettings(unit) end
	local settings = SpotSettings(GetSettings)
	EditMode.Add({
		key = 'unitFrame.' .. unit,
		group = 'Unit frames',
		name = name,
		page = 'unitframes',
		row = unit,
		matches = { width = true, height = true },
		sizes = Sizes(GetSettings, UNIT_SIZE),
		knobs = EditMode.UnitFrameKnobs(unit),
		IsOn = function() return UnitFrames[unit] ~= nil and GetSettings().enabled end,
		Frame = function() return UnitFrames[unit] end,
		Settings = function() return settings end,
		-- the module always hangs these beside what they're on
		IsSideways = function() return true end,
		Place = function() UnitFrames.ApplyPosition(UnitFrames[unit]) end,
		Apply = function()
			UnitFrames.ApplySettings(UnitFrames[unit])
			UnitFrames.UpdatePreviews()
		end,
		Restyle = RestyleAll,
		-- you're always there yourself
		Preview = unit ~= 'player' and function(_, isOn) ShowSample(unit, isOn) end or nil,
	})
end

for _, single in ipairs(SINGLES) do AddSingle(single.unit, single.name) end

local bosses = {}

local function BossSettings()
	return UnitFrames.GetUnitSettings('boss')
end

local function NoteBoss(frame, index)
	bosses[index] = frame
end

local function BossRect()
	UnitFrames.EachBoss(NoteBoss)
	return EditMode.RectAround(bosses)
end

EditMode.Add({
	key = 'unitFrame.boss',
	group = 'Unit frames',
	name = 'Boss',
	page = 'unitframes',
	row = 'boss',
	sizes = Sizes(BossSettings, UNIT_SIZE),
	knobs = EditMode.UnitFrameKnobs('boss'),
	IsOn = function() return UnitFrames.boss1 ~= nil and BossSettings().enabled end,
	Frame = function() return UnitFrames.boss1 end,
	Rect = BossRect,
	Spot = function()
		local position = BossSettings().position
		return position.x, position.y
	end,
	SetSpot = function(_, x, y)
		local position = BossSettings().position
		position.x, position.y = x, y
		UnitFrames.EachBoss(UnitFrames.ApplyPosition)
	end,
	Place = function() UnitFrames.EachBoss(UnitFrames.ApplyPosition) end,
	Apply = function()
		UnitFrames.EachBoss(UnitFrames.ApplySettings)
		UnitFrames.UpdatePreviews()
	end,
	Restyle = RestyleAll,
	Preview = function(_, isOn) ShowSample('boss', isOn) end,
})

local function PartySettings()
	return GroupFrames.GetDB().party
end

-- as if all five are there, or things hanging on it would move when somebody joins
local function PartyRect()
	local header, party = GroupFrames.headers.party, PartySettings()
	local left, bottom, width, height = EditMode.RectOf(header)
	if not left then return nil end

	local point = header:GetPoint(1)
	local x, y = EditMode.PointOn(point, left, bottom, width, height)
	local gap = Scale(party.spacing)
	width, height = Scale(GroupFrames.FrameWidth(party)), Scale(party.height)
	if party.growDirection == 'LEFT' or party.growDirection == 'RIGHT' then
		width = Span(PARTY_SIZE, width, gap)
	else
		height = Span(PARTY_SIZE, height, gap)
	end
	local offsetX, offsetY = EditMode.PointOn(point, 0, 0, width, height)
	return x - offsetX, y - offsetY, width, height
end

local partySettings = Anchor.RenamedSettings(PartySettings, SPOT_KEYS)

EditMode.Add({
	key = 'unitFrame.party',
	group = 'Unit frames',
	name = 'Party',
	page = 'unitframes',
	row = 'party',
	matches = { width = true },
	sizes = Sizes(PartySettings, GROUP_SIZE),
	knobs = EditMode.GroupFrameKnobs('party'),
	IsOn = function() return GroupFrames.headers.party ~= nil and GroupFrames.GetDB().enabled and PartySettings().enabled end,
	Frame = function() return GroupFrames.headers.party end,
	Rect = PartyRect,
	Settings = function() return partySettings end,
	Place = GroupFrames.RefreshPartyAnchor,
	Apply = GroupFrames.RefreshParty,
	Restyle = function() GroupFrames.RefreshAll('party') end,
	Preview = function(_, isOn)
		GroupFrames.SetMoverUnlocked('party', false)
		GroupFrames.SetPartyPreview(isOn)
	end,
})

local function RaidSettings()
	return GroupFrames.GetDB().raid
end

-- one group and how many of those next to and under each other
local function RaidGrid(raid)
	local width, height, gap = Scale(raid.width), Scale(raid.height), Scale(raid.spacing)
	if raid.raidWideSorting then
		local perLine = math.clamp(raid.wideUnitsPerColumn, 1, RAID.size)
		local lines = math.ceil(RAID.size / perLine)
		local groupGap = Scale(raid.groupSpacing)
		if raid.vertical then return Span(lines, width, groupGap), Span(perLine, height, gap), 1, 1 end
		return Span(perLine, width, gap), Span(lines, height, groupGap), 1, 1
	end

	local columns = math.clamp(raid.groupsPerRow, 1, RAID.groups)
	local rows = math.ceil(RAID.groups / columns)
	if raid.vertical then return width, Span(PARTY_SIZE, height, gap), columns, rows end
	return Span(PARTY_SIZE, width, gap), height, columns, rows
end

local function RaidRect()
	local raid = RaidSettings()
	local groupWidth, groupHeight, columns, rows = RaidGrid(raid)
	local gap = Scale(raid.groupSpacing)
	local width, height = Span(columns, groupWidth, gap), Span(rows, groupHeight, gap)

	-- the first group sits on the saved spot, the rest goes right and up or down
	local x, y = EditMode.PointOn(raid.relPoint, 0, 0, UIParent:GetSize())
	local offsetX, offsetY = EditMode.PointOn(raid.point, 0, 0, groupWidth, groupHeight)
	local left, bottom = x + Scale(raid.x) - offsetX, y + Scale(raid.y) - offsetY
	if not raid.growUp then bottom = bottom + groupHeight - height end
	return left, bottom, width, height
end

EditMode.Add({
	key = 'unitFrame.raid',
	group = 'Unit frames',
	name = 'Raid',
	page = 'unitframes',
	row = 'raid',
	sizes = Sizes(RaidSettings, GROUP_SIZE),
	knobs = EditMode.GroupFrameKnobs('raid'),
	IsOn = function() return GroupFrames.headers.raid ~= nil and GroupFrames.GetDB().enabled and RaidSettings().enabled end,
	Frame = function() return GroupFrames.headers.raid[1] end,
	Rect = RaidRect,
	Spot = function()
		local raid = RaidSettings()
		return raid.x, raid.y
	end,
	SetSpot = function(_, x, y)
		local raid = RaidSettings()
		raid.x, raid.y = x, y
		GroupFrames.PlaceRaidHeaders()
	end,
	Place = GroupFrames.PlaceRaidHeaders,
	Apply = GroupFrames.RefreshRaid,
	Restyle = function() GroupFrames.RefreshAll('raid') end,
	Preview = function(_, isOn)
		GroupFrames.SetMoverUnlocked('raid', false)
		GroupFrames.SetRaidPreview(isOn)
	end,
})
