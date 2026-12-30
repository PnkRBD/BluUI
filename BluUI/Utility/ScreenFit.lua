local _, BUI = ...

-- both shipped profiles are laid out at this size and save nearly everything from the middle of it
local MADE_FOR = { width = 2560, height = 1440 }
-- how far the bars can come up before three rows of cooldowns are in the way
local FREE_HEIGHT = 82
-- the action bars are lower than this, the warnings on top have the room
local MIDDLE = { lowest = -300, highest = 0 }
-- these two are right above the class alerts, the gateway warning is at 100
local MOST = { bloodlust = 80, hunterRaptorSwipe = 50 }

local COOLDOWNS = { 'essential', 'utility', 'buffs' }
local LOW_BARS = { 'petBar', 'stanceBar', 'vehicleBar', 'microBar', 'bagBar', 'extraBar' }
local TOP_RIGHT = { 'combatLogging', 'keystoneReminder' }

-- from the bottom right corner, on top of the damage meter
local CORNER = { menu = { x = 141, y = 243 }, bags = { x = 382, y = 244 }, markers = { x = 157, y = 281 } }
local TRACKER = { top = 258, aboveMeter = 222, aboveMarkers = 296, narrow = 278 }

local function ScreenSize()
	local height = math.round(768 / BUI.AppliedUIScale())
	local pixelsWide, pixelsHigh = GetPhysicalScreenSize()
	return math.round(height * pixelsWide / pixelsHigh), height
end

-- closer is how much the edges come in, below zero on a bigger screen
local function FollowBottom(profile, closer)
	local settings = profile.actionBars
	for _, bar in ipairs(settings.bars) do bar.posY = bar.posY + closer end
	for _, key in ipairs(LOW_BARS) do settings[key].posY = settings[key].posY + closer end
	profile.markers.posY = profile.markers.posY + closer
	-- this one is saved from the top
	profile.groupFrames.raid.y = profile.groupFrames.raid.y + closer * 2
end

local function FollowTop(profile, closer)
	for _, key in ipairs(TOP_RIGHT) do profile[key].posY = profile[key].posY - closer end
end

local function FollowSides(profile, closer)
	for index = 7, 8 do
		local bar = profile.actionBars.bars[index]
		bar.posX = bar.posX + closer
	end
	for _, key in ipairs(TOP_RIGHT) do profile[key].posX = profile[key].posX - closer end
	-- the meter is saved from the left edge
	for _, window in pairs(profile.damageMeter.windows) do
		if window.left then window.left = window.left - closer * 2 end
	end
end

local function LiftMiddle(profile, lift)
	for _, key in ipairs(COOLDOWNS) do
		local viewer = profile.cdm[key]
		viewer.positionY = viewer.positionY + lift
	end
	for _, frame in pairs(profile.unitFrames) do
		local spot = type(frame) == 'table' and frame.position
		if spot and spot.y < MIDDLE.highest then spot.y = spot.y + lift end
	end
	for key, settings in pairs(profile) do
		local y = type(settings) == 'table' and settings.posY
		if MOST[key] then
			settings.posY = math.min(y + lift, MOST[key])
		elseif y and y > MIDDLE.lowest and y < MIDDLE.highest then
			settings.posY = y + lift
		end
	end
end

local function FitLowScreen(profile, height, closer)
	LiftMiddle(profile, math.max(0, closer - FREE_HEIGHT))
	local cdm, raid, boss = profile.cdm, profile.groupFrames.raid, profile.unitFrames.boss.position
	cdm.buffs.anchorOffsetY = 2
	profile.crosshair.offsetY = -6
	cdm.buffBars.anchorOffsetX, cdm.buffBars.anchorOffsetY = 0, 0
	boss.y = math.min(boss.y, height / 2 - 500)

	-- the cooldowns need its row, so it goes next to the bars and the raid on top of it
	local petBar = profile.actionBars.petBar
	petBar.centerHorizontally = false
	petBar.posX, petBar.posY = -429, 280 - height / 2
	raid.x, raid.y = 81, 651 - height
end

local function PutInCorner(settings, spot, width, height)
	settings.posX, settings.posY = width / 2 - spot.x, spot.y - height / 2
end

-- no room left between the bars and the damage meter
local function FitNarrowScreen(profile, width, height)
	PutInCorner(profile.actionBars.microBar, CORNER.menu, width, height)
	PutInCorner(profile.actionBars.bagBar, CORNER.bags, width, height)
	PutInCorner(profile.markers, CORNER.markers, width, height)
	profile.skinning.objectivetrackerSettings.listPosition.width = TRACKER.narrow
end

-- for the profiles we ship, never for one somebody made
function BUI.FitToScreen(profile)
	local width, height = ScreenSize()
	local isNarrow = width < MADE_FOR.width
	local lower = (MADE_FOR.height - height) / 2

	FollowBottom(profile, lower)
	FollowTop(profile, lower)
	FollowSides(profile, (MADE_FOR.width - width) / 2)
	if lower > 0 then FitLowScreen(profile, height, lower) end
	if isNarrow then FitNarrowScreen(profile, width, height) end
	profile.skinning.objectivetrackerSettings.maxHeight = height - TRACKER.top - (isNarrow and TRACKER.aboveMarkers or TRACKER.aboveMeter)
end
