local _, BUI = ...

local Power = {}
BUI.Power = Power

local ClassPowers = BUI.ClassPowers

local _, playerClass = UnitClass('player')
local CLASS_KEY = 'class:' .. playerClass

local specKey, specOfKey
-- setups we already filled in this session
local filled = setmetatable({}, { __mode = 'k' })

-- this gets asked on every power event, so only build it when the spec changes
local function SpecKey()
	local specID = ClassPowers.GetSpecID()
	if specID and specID ~= specOfKey then
		specOfKey = specID
		specKey = 'spec:' .. specID
	end
	return specKey
end

-- nil means the profile's own settings
local function SetupKey(profile)
	if profile.powerScope == 'spec' then return SpecKey() end
	if profile.powerScope == 'class' then return CLASS_KEY end
end

local function FillMissing(settings, defaults)
	for key, value in pairs(defaults) do
		local current = settings[key]
		if current == nil then
			settings[key] = type(value) == 'table' and CopyTable(value) or value
		elseif type(current) == 'table' and type(value) == 'table' then
			FillMissing(current, value)
		end
	end
end

local function CopyBars(from, to)
	to.powerBar = CopyTable(from.powerBar)
	to.secondaryPower = CopyTable(from.secondaryPower)
end

-- the first time you play a spec it starts as a copy of the profile
local function SavedSetup(profile, key)
	local setup = profile.powerVariants[key]
	if not setup then
		setup = {}
		CopyBars(profile, setup)
		profile.powerVariants[key] = setup
	end
	if filled[setup] then return setup end

	-- AceDB doesn't fill these, so new settings would be missing
	filled[setup] = true
	local defaults = BUI.Defaults.profile
	FillMissing(setup, { powerBar = defaults.powerBar, secondaryPower = defaults.secondaryPower })
	return setup
end

local function Setup()
	local profile = BUI.GetDB()
	local key = SetupKey(profile)
	return key and SavedSetup(profile, key) or profile
end

function Power.GetPrimaryDB() return Setup().powerBar end
function Power.GetSecondaryDB() return Setup().secondaryPower end
function Power.GetScope() return BUI.GetDB().powerScope end

function Power.ReapplyAll()
	Power.Primary.Apply()
	Power.Secondary.Apply()
end

function Power.SetScope(scope)
	BUI.GetDB().powerScope = scope
	Power.Container.Reload()
end

-- some profiles have a spec 0 saved from a slow login, that one gets no label
local function SetupLabel(key)
	local specID = key:match('^spec:(%d+)$')
	if specID then
		local _, name, _, _, _, _, className = GetSpecializationInfoByID(tonumber(specID))
		return className and name .. ' ' .. className
	end
	return LOCALIZED_CLASS_NAMES_MALE[key:match('^class:(.+)$')] .. ' (Class)'
end

function Power.ListCopySources()
	local profile = BUI.GetDB()
	local currentKey = SetupKey(profile)
	local sources = {}
	for key in pairs(profile.powerVariants) do
		local label = key ~= currentKey and SetupLabel(key)
		if label then sources[#sources + 1] = { value = key, text = label } end
	end
	table.sort(sources, function(left, right) return left.text < right.text end)
	if currentKey then table.insert(sources, 1, { value = 'profile', text = 'Full Profile' }) end
	return sources
end

function Power.CopyFrom(sourceKey)
	local profile = BUI.GetDB()
	CopyBars(sourceKey == 'profile' and profile or SavedSetup(profile, sourceKey), Setup())
	Power.Container.Reload()
end

BUI.Events:OnLogin('PowerScope', function()
	BUI.Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'PowerScope', function()
		ClassPowers.UpdateSpecID()
		Power.Secondary.SetEditPreview(nil)
		Power.Container.Reload()
	end)
end)

BUI.RegisterModuleControl('power', Power.ReapplyAll)
