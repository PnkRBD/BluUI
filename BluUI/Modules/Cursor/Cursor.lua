local _, BUI = ...

local Events = BUI.Events
local Pixel = BUI.Pixel
local SafeNumber = BUI.Tools.SafeNum
local GetCursorPosition = GetCursorPosition

local MouseCursor = {}
BUI.MouseCursor = MouseCursor

local RING_PATH = BUI.C.MEDIA_PATH .. [[Cursor\]]
local SHEET = { width = 512, height = 256 }
-- every sheet has the ring at all these sizes, blowing one up makes the line fat and blurry
local DRAWN = {
	{ size = 12, x = 407, y = 137 },
	{ size = 14, x = 407, y = 121 },
	{ size = 16, x = 471, y = 195 },
	{ size = 18, x = 139, y = 185 },
	{ size = 20, x = 139, y = 163 },
	{ size = 24, x = 471, y = 169 },
	{ size = 28, x = 441, y = 169 },
	{ size = 32, x = 407, y = 169 },
	{ size = 38, x = 99, y = 163 },
	{ size = 44, x = 53, y = 163 },
	{ size = 50, x = 1, y = 163 },
	{ size = 58, x = 231, y = 141 },
	{ size = 66, x = 163, y = 141 },
	{ size = 76, x = 423, y = 91 },
	{ size = 88, x = 423, y = 1 },
	{ size = 102, x = 303, y = 121 },
	{ size = 118, x = 303, y = 1 },
	{ size = 138, x = 163, y = 1 },
	{ size = 160, x = 1, y = 1 },
}
local SMALLEST = 4
-- a dot sits in the middle of its picture, this one fits the biggest
local DOT_PICTURE = 20

local GCD_SPELL = 61304
local RING_NAMES = { 'inner', 'main', 'outer' }
local CAST_EVENTS = {
	'UNIT_SPELLCAST_START', 'UNIT_SPELLCAST_DELAYED', 'UNIT_SPELLCAST_CHANNEL_START', 'UNIT_SPELLCAST_CHANNEL_UPDATE',
	'UNIT_SPELLCAST_STOP', 'UNIT_SPELLCAST_INTERRUPTED', 'UNIT_SPELLCAST_FAILED', 'UNIT_SPELLCAST_CHANNEL_STOP',
	-- evokers get their own set, the channel ones never fire for these
	'UNIT_SPELLCAST_EMPOWER_START', 'UNIT_SPELLCAST_EMPOWER_UPDATE', 'UNIT_SPELLCAST_EMPOWER_STOP',
}

local cursorFrame
local rings = {}
local wired = false
local clicking = false
local combatDriver = false
local screenScale = 1
local lastX, lastY

local function Settings()
	return BUI.GetDB().cursor
end

local function HideWhenDone(cooldown)
	cooldown:Hide()
end

-- whole pixels and always an even number, odd ones end up half a pixel off the middle
local function EvenPixels(units)
	return math.max(SMALLEST, math.floor(Pixel.ToPixels(units) / 2 + 0.5) * 2)
end

local function ClosestDrawing(diameter)
	local closest = DRAWN[1]
	for _, drawing in ipairs(DRAWN) do
		if math.abs(drawing.size - diameter) < math.abs(closest.size - diameter) then closest = drawing end
	end
	return closest
end

local function Corners(drawing)
	local left, top = drawing.x / SHEET.width, drawing.y / SHEET.height
	return left, left + drawing.size / SHEET.width, top, top + drawing.size / SHEET.height
end

local function DotSheet(settings)
	return RING_PATH .. 'dot_' .. settings.dotSize .. '.tga'
end

local function RingSheet(settings)
	if settings.shape == 'dot' then return DotSheet(settings) end
	local line = settings.shape == 'circledot' and 'line' or settings.shape
	return RING_PATH .. line .. '_' .. settings.thickness .. '.tga'
end

function MouseCursor.DrawRing(texture, settings, diameter)
	texture:SetTexture(RingSheet(settings))
	texture:SetTexCoord(Corners(ClosestDrawing(diameter)))
end

-- the one in the middle of a ring, it has a size of its own
function MouseCursor.DrawDot(texture, settings, diameter)
	texture:SetShown(settings.shape == 'circledot')
	texture:SetTexture(DotSheet(settings))
	texture:SetTexCoord(Corners(ClosestDrawing(diameter)))
end

-- how far the line reaches in from the edge, in whole pixels
local function LineDepth(settings, diameter)
	local depth = settings.thickness
	if settings.shape == 'double' then
		-- two lines and the gap, same as they're drawn
		depth = math.ceil(depth / 2) * 2 + math.floor(depth / 2) + 1
	end
	return math.floor(depth * diameter / ClosestDrawing(diameter).size + 0.25)
end

-- nothing to touch on a dot
local function Touches(name)
	local cursor = Settings()
	local ring, main = cursor.slots[name], cursor.slots.main
	return cursor.touching and name ~= 'main' and ring.shape ~= 'dot' and main.shape ~= 'dot'
end

function MouseCursor.UsesOffset(name)
	return Settings().slots[name].shape ~= 'dot' and not Touches(name)
end

local function Diameter(name)
	local cursor = Settings()
	local ring, main = cursor.slots[name], cursor.slots.main
	if ring.shape == 'dot' then return DOT_PICTURE end
	if not Touches(name) then return EvenPixels(cursor.size + ring.offset) end

	local mainDiameter = EvenPixels(cursor.size + main.offset)
	if name == 'inner' then return math.max(SMALLEST, mainDiameter - LineDepth(main, mainDiameter) * 2) end

	-- grow it for as long as its own line still reaches the main ring
	local room = 1
	while LineDepth(ring, mainDiameter + (room + 1) * 2) > room do room = room + 1 end
	return mainDiameter + room * 2
end

local function NewPicture(parent)
	local picture = parent:CreateTexture(nil, 'OVERLAY')
	picture:SetPoint('CENTER')
	return picture
end

function MouseCursor.NewRing(parent)
	local ring = { kind = 'none' }

	ring.holder = CreateFrame('Frame', nil, parent)
	ring.holder:SetAllPoints()

	ring.still = CreateFrame('Frame', nil, ring.holder)
	ring.still:SetAllPoints()
	ring.still:Hide()
	ring.texture = NewPicture(ring.still)

	ring.cooldown = CreateFrame('Cooldown', nil, ring.holder)
	ring.cooldown:SetPoint('CENTER')
	ring.cooldown:SetReverse(true)
	ring.cooldown:SetDrawSwipe(true)
	ring.cooldown:SetDrawEdge(false)
	ring.cooldown:SetDrawBling(false)
	ring.cooldown:SetHideCountdownNumbers(true)
	ring.cooldown:SetScript('OnCooldownDone', HideWhenDone)
	ring.cooldown:Hide()

	-- only the ring swipes, its dot just shows up with it
	ring.dots = { NewPicture(ring.still), NewPicture(ring.cooldown) }
	return ring
end

function MouseCursor.StyleRing(ring, name, baseLevel)
	local ringSettings = Settings().slots[name]
	local diameter = Diameter(name)
	local size = Pixel.FromPixels(diameter)
	local left, right, top, bottom = Corners(ClosestDrawing(diameter))
	local red, green, blue, alpha = ringSettings.colorR, ringSettings.colorG, ringSettings.colorB, ringSettings.alpha

	ring.holder:SetFrameLevel(baseLevel + ringSettings.zOrder)
	MouseCursor.DrawRing(ring.texture, ringSettings, diameter)
	ring.texture:SetSize(size, size)
	ring.texture:SetVertexColor(red, green, blue, alpha)
	ring.cooldown:SetSize(size, size)
	ring.cooldown:SetSwipeTexture(RingSheet(ringSettings))
	ring.cooldown:SetTexCoordRange({ x = left, y = top }, { x = right, y = bottom })
	ring.cooldown:SetSwipeColor(red, green, blue, alpha)

	local dotSize = Pixel.FromPixels(DOT_PICTURE)
	for _, dot in ipairs(ring.dots) do
		MouseCursor.DrawDot(dot, ringSettings, DOT_PICTURE)
		dot:SetSize(dotSize, dotSize)
		dot:SetVertexColor(red, green, blue, alpha)
	end
end

local function StyleRings()
	local level = cursorFrame:GetFrameLevel()
	for _, name in ipairs(RING_NAMES) do
		MouseCursor.StyleRing(rings[name], name, level)
	end
end

local function ApplyRings()
	StyleRings()

	local ringSettings = Settings().slots
	for _, name in ipairs(RING_NAMES) do
		local ring, settings = rings[name], ringSettings[name]
		ring.kind = settings.enabled and settings.kind or 'none'
		ring.still:SetShown(ring.kind == 'static' or (ring.kind == 'click' and clicking))
		ring.cooldown:Hide()
	end
end

local function AnyRing(kind)
	for _, ring in pairs(rings) do
		if ring.kind == kind then return true end
	end
	return false
end

local function AnyRingOn()
	for _, ring in pairs(rings) do
		if ring.kind ~= 'none' then return true end
	end
	return false
end

local function Swipe(kind, start, duration, fills)
	for _, ring in pairs(rings) do
		if ring.kind == kind and start then
			ring.cooldown:SetReverse(fills)
			ring.cooldown:SetCooldown(start, duration)
			ring.cooldown:Show()
		elseif ring.kind == kind then
			ring.cooldown:Hide()
		end
	end
end

local function ShowGCD()
	local info = C_Spell.GetSpellCooldown(GCD_SPELL)
	if not info then return end

	local start, duration = SafeNumber(info.startTime), SafeNumber(info.duration)
	-- cancel a cast and the gcd goes back to 0, the ring has to go with it
	if not start or not duration or start <= 0 or duration <= 0 then return Swipe('gcd') end

	Swipe('gcd', start, duration, true)
end

local function SyncCastRings()
	local _, _, _, startMilliseconds, endMilliseconds = UnitCastingInfo('player')
	local fills = true
	if not startMilliseconds then
		local empowered
		_, _, _, startMilliseconds, endMilliseconds, _, _, _, empowered = UnitChannelInfo('player')
		-- channels drain, empowered ones charge up like a cast
		fills = empowered == true
	end
	if not startMilliseconds or endMilliseconds <= startMilliseconds then return Swipe('cast') end

	Swipe('cast', startMilliseconds / 1000, (endMilliseconds - startMilliseconds) / 1000, fills)
end

local function FollowCursor()
	local x, y = GetCursorPosition()
	if x == lastX and y == lastY then return end

	lastX, lastY = x, y
	cursorFrame:SetPoint('CENTER', UIParent, 'BOTTOMLEFT', x / screenScale, y / screenScale)
end

local function SetClicking(down)
	clicking = down
	for _, ring in pairs(rings) do
		if ring.kind == 'click' then ring.still:SetShown(down) end
	end
end

local function OnMouseDown()
	SetClicking(true)
end

local function OnMouseUp()
	SetClicking(false)
end

local QueueGCD = BUI.Dispatcher.New(ShowGCD)

local function Listen(event, key, handler, wanted)
	if wanted then return Events:Register(event, key, handler) end
	Events:Unregister(event, key)
end

local function ListenForRings()
	cursorFrame:SetScript('OnUpdate', wired and AnyRingOn() and FollowCursor or nil)
	Listen('SPELL_UPDATE_COOLDOWN', 'Cursor:GCD', QueueGCD, wired and AnyRing('gcd'))

	local clicks = wired and AnyRing('click')
	Listen('GLOBAL_MOUSE_DOWN', 'Cursor:Down', OnMouseDown, clicks)
	Listen('GLOBAL_MOUSE_UP', 'Cursor:Up', OnMouseUp, clicks)
	if not clicks then clicking = false end

	local casts = wired and AnyRing('cast')
	for _, event in ipairs(CAST_EVENTS) do
		if casts then
			Events:RegisterUnit(event, 'player', 'Cursor:Cast', SyncCastRings)
		else
			Events:Unregister(event, 'Cursor:Cast')
		end
	end
end

local function Wire()
	wired = true
	lastX, lastY = nil, nil

	ApplyRings()
	ListenForRings()
	ShowGCD()
	SyncCastRings()
end

local function Unwire()
	wired = false
	clicking = false

	for _, ring in pairs(rings) do
		ring.still:Hide()
		ring.cooldown:Hide()
	end
	ListenForRings()
end

local function Build()
	if cursorFrame then return end

	cursorFrame = CreateFrame('Frame', nil, UIParent)
	cursorFrame:SetFrameStrata('HIGH')
	cursorFrame:SetFrameLevel(100)
	cursorFrame:SetSize(1, 1)
	cursorFrame:SetPoint('CENTER', UIParent, 'BOTTOMLEFT', 0, 0)
	cursorFrame:Hide()

	for _, name in ipairs(RING_NAMES) do rings[name] = MouseCursor.NewRing(cursorFrame) end

	cursorFrame:SetScript('OnShow', Wire)
	cursorFrame:SetScript('OnHide', Unwire)
end

local function ShowCursor()
	Build()
	-- visible, not shown. alt-z hides us without asking
	if cursorFrame:IsVisible() then return Wire() end
	cursorFrame:Show()
end

local function HideCursor()
	if cursorFrame then cursorFrame:Hide() end
end

local function ModuleOn()
	return BUI.IsModuleEnabled('cursor')
end

local function SetCombatDriver()
	local wanted = ModuleOn() and Settings().combatOnly == true
	if wanted == combatDriver then return end

	combatDriver = wanted
	if not wanted then return UnregisterStateDriver(cursorFrame, 'visibility') end

	Build()
	RegisterStateDriver(cursorFrame, 'visibility', '[combat] show; hide')
end

-- state drivers can't be touched in combat, so wait it out
local function UpdateCombatDriver()
	if not InCombatLockdown() then return SetCombatDriver() end

	Events:AfterCombat(function()
		SetCombatDriver()
		MouseCursor.Refresh()
	end, 'Cursor:CombatDriver')
end

function MouseCursor.Refresh()
	UpdateCombatDriver()
	if not ModuleOn() then return HideCursor() end

	Build()
	if not Settings().combatOnly or InCombatLockdown() then return ShowCursor() end
	if cursorFrame:IsVisible() then Wire() end
end

function MouseCursor.Apply()
	if not cursorFrame then return end

	ApplyRings()
	ListenForRings()
	if not wired then return end

	ShowGCD()
	SyncCastRings()
end

function MouseCursor.Restyle()
	if cursorFrame then StyleRings() end
end

local function SyncScale()
	screenScale = UIParent:GetEffectiveScale()
	lastX, lastY = nil, nil
	MouseCursor.Restyle()
end

function MouseCursor.Initialize()
	SyncScale()
	MouseCursor.Refresh()
end

Pixel.OnScaleChange('Cursor', SyncScale)
Events:OnLogin('Cursor', MouseCursor.Initialize, 'cursor')
BUI.RegisterModuleControl('cursor', MouseCursor.Initialize)
