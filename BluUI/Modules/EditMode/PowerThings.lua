local _, BUI = ...

local EditMode = BUI.EditMode
local Lists = BUI.EditMode.PowerKnobs
local Power = BUI.Power
local Container = Power.Container
local Primary = Power.Primary
local Secondary = Power.Secondary

local STACK = 'power.stack'
local PRIMARY = { bar = 'power.primary', number = 'power.primaryNumber' }
local SECONDARY = { point = 'power.points', bar = 'power.resourceBar', number = 'power.resourceNumber' }
local TEXT_SIZE = { min = 10, max = 50 }

-- the stack moves the ones it has itself
local function IsFree(frame, member)
	return frame ~= nil and frame:IsShown() and not Container.HasMember(member)
end

-- which of these pieces it is right now
local function PieceOf(member, pieces, look)
	return EditMode.byKey[Container.HasMember(member) and STACK or pieces[look]]
end

local function PrimaryLook()
	return Power.GetPrimaryDB().barMode and 'bar' or 'number'
end

-- numbers have a spot and a size of their own, so those are a second one on the same frame
local function AddPrimary(look, thing)
	thing.key = PRIMARY[look]
	thing.group = 'Power'
	thing.name = 'Primary'
	thing.page = 'power'
	thing.row = 'primary'
	thing.IsOn = function() return IsFree(BUI_PowerBar, 'primary') and PrimaryLook() == look end
	thing.Current = function() return PieceOf('primary', PRIMARY, PrimaryLook()) end
	thing.Frame = function() return BUI_PowerBar end
	thing.Settings = Primary.Spot
	thing.Apply = Primary.Apply
	-- both, they can have the same color
	thing.Restyle = Power.ReapplyAll
	-- with a stack on screen that name means the stack
	thing.AnchorName = function() return not Container.IsEnabled() and 'BUI_PowerBarAny' or nil end
	EditMode.Add(thing)
end

AddPrimary('bar', {
	matches = { width = true },
	sizes = {
		{ label = 'Width', key = 'barWidth', axis = 'width', min = 50, max = 400 },
		{ label = 'Height', key = 'barHeight', axis = 'height', min = 4, max = 40 },
	},
	knobs = Lists.PrimaryBar(),
})
AddPrimary('number', {
	sizes = { { label = 'Text size', key = 'textSize', axis = 'text', min = TEXT_SIZE.min, max = TEXT_SIZE.max } },
	knobs = Lists.PrimaryNumber(),
})

-- every resource has its own sizes, this is the one you have right now
local function ResourceSize(name, size)
	local function Key() return Secondary.GetDisplayConfig().prefix .. name end
	size.get = function() return Power.GetSecondaryDB()[Key()] end
	size.set = function(value) Power.GetSecondaryDB()[Key()] = value end
	return size
end

local function SecondaryLook()
	local resource = Secondary.GetDisplayConfig()
	if not resource then return nil end
	return Secondary.IsNumber(resource) and 'number' or resource.mode
end

local function AddSecondary(look, thing)
	-- one for every resource, filled as you get to see them
	local lists = {}
	thing.key = SECONDARY[look]
	thing.group = 'Power'
	thing.name = 'Secondary'
	thing.page = 'power'
	thing.row = 'secondary'
	thing.IsOn = function(self)
		if not IsFree(BUI_SecondaryPower, 'secondary') or SecondaryLook() ~= look then return false end
		local resource = Secondary.GetDisplayConfig()
		lists[resource] = lists[resource] or Lists.Resource(resource, look == 'number')
		self.knobs = lists[resource]
		return true
	end
	thing.Current = function() return PieceOf('secondary', SECONDARY, SecondaryLook()) end
	thing.Frame = function() return BUI_SecondaryPower end
	thing.Settings = Secondary.Spot
	thing.Apply = Secondary.Apply
	thing.Restyle = Power.ReapplyAll
	EditMode.Add(thing)
end

AddSecondary('point', {
	matches = { width = true },
	sizes = {
		ResourceSize('TotalWidth', { label = 'Width', axis = 'width', min = 100, max = 400 }),
		ResourceSize('Height', { label = 'Height', axis = 'height', min = 4, max = 30 }),
	},
})
AddSecondary('bar', {
	matches = { width = true },
	sizes = {
		ResourceSize('BarWidth', { label = 'Width', axis = 'width', min = 50, max = 400 }),
		ResourceSize('BarHeight', { label = 'Height', axis = 'height', min = 4, max = 40 }),
	},
})
-- runes have a number size of their own
local function NumberKey()
	return Secondary.GetDisplayConfig().id == 'runes' and 'runeTextSize' or 'textSize'
end

AddSecondary('number', {
	sizes = { {
		label = 'Text size', axis = 'text', min = TEXT_SIZE.min, max = TEXT_SIZE.max,
		get = function() return Power.GetSecondaryDB()[NumberKey()] end,
		set = function(value) Power.GetSecondaryDB()[NumberKey()] = value end,
	} },
})

local function StackWidth()
	local settings = Container.GetDB()
	return settings.matchWidth and settings.width or BUI.Round(BUI_StackLab:GetWidth())
end

-- the stack only has a width when its bars take it
local function SetStackWidth(value)
	local settings = Container.GetDB()
	settings.width, settings.matchWidth = value, true
end

EditMode.Add({
	key = STACK,
	group = 'Power',
	name = 'Power stack',
	page = 'power',
	row = 'stacking',
	anchorName = 'BUI_PowerBarAny',
	matches = { width = true },
	sizes = { { label = 'Width', axis = 'width', min = 60, max = 600, get = StackWidth, set = SetStackWidth } },
	SetMatch = function(self, axis, isOn)
		if isOn then SetStackWidth(StackWidth()) end
		EditMode.Anchored.SetMatch(self, axis, isOn)
	end,
	IsOn = function(self)
		if not BUI_StackLab or not Container.HasBars() then return false end
		self.knobs = Lists.Stack()
		return true
	end,
	Frame = function() return BUI_StackLab end,
	Settings = Container.GetDB,
	Place = Container.PlaceStack,
	Apply = Container.ApplyAll,
	-- it's taller with the cast in it, so that's the one you see here
	Preview = function(_, isOn)
		if Container.HasMember('castbar') and EditMode.CanCast('player') then EditMode.byKey['castBar.player']:Preview(isOn) end
	end,
})
