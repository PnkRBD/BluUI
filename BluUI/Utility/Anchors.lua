local _, BUI = ...

local Widget = BUI.BUILibClient.Widget
local Pixel = BUI.Pixel

local Anchor = {}
BUI.Anchor = Anchor

BUI.C.ANCHOR_FRAMES = {
	{ tag = 'BUI_PlayerFrame', desc = 'Player frame' },
	{ tag = 'BUI_TargetFrame', desc = 'Target frame' },
	{ tag = 'BUI_FocusFrame', desc = 'Focus frame' },
	{ tag = 'BUI_PetFrame', desc = 'Pet frame' },
	{ tag = 'BUI_GroupParty', desc = 'Party frames' },
	{ tag = 'BUI_Castbar_player', desc = 'Player cast bar' },
	{ tag = 'BUI_Castbar_target', desc = 'Target cast bar' },
	{ tag = 'BUI_Castbar_focus', desc = 'Focus cast bar' },
	{ tag = 'BUI_PowerBarAny', desc = 'Power bar' },
	{ tag = 'BUI_ClassBars', desc = 'Class bars' },
	{ tag = 'BUI_EssentialCooldownViewer', desc = 'Essential cooldowns' },
	{ tag = 'BUI_UtilityCooldownViewer', desc = 'Utility cooldowns' },
	{ tag = 'BUI_BuffCooldownViewer', desc = 'Buff icons' },
	{ tag = 'BUI_ActionBar1', desc = 'Action bar 1' },
	{ tag = 'BUI_ActionBar2', desc = 'Action bar 2' },
	{ tag = 'BUI_ActionBar3', desc = 'Action bar 3' },
	{ tag = 'BUI_PetBar', desc = 'Pet bar' },
	{ tag = 'BUI_StanceBar', desc = 'Stance bar' },
	{ tag = 'BUI_MarkerBar', desc = 'Marker bar' },
	{ tag = 'BUI_BuffFrame', desc = 'Buffs' },
	{ tag = 'BUI_DebuffFrame', desc = 'Debuffs' },
	{ tag = 'Minimap', desc = 'Minimap' },
}

local COOLDOWN_FRAMES = { BUI_EssentialCooldownViewer = true, BUI_UtilityCooldownViewer = true, BUI_BuffCooldownViewer = true }
local POWER_FRAMES = { BUI_PowerBar = true, BUI_SecondaryPower = true, BUI_PowerBarAny = true, BUI_ClassBars = true }
local CENTERED_SIDES = { TOP = true, BOTTOM = true, CENTER = true }
local OFFSET_TOLERANCE = 0.01
-- the longest row of things hanging on each other, edit mode counts with it too
Anchor.MOST_LINKS = 16

local OPPOSITES = {
	TOP = 'BOTTOM', BOTTOM = 'TOP', LEFT = 'RIGHT', RIGHT = 'LEFT', CENTER = 'CENTER',
	TOPLEFT = 'BOTTOMLEFT', TOPRIGHT = 'BOTTOMRIGHT', BOTTOMLEFT = 'TOPLEFT', BOTTOMRIGHT = 'TOPRIGHT',
}
local SIDEWAYS_CORNERS = { TOPLEFT = 'TOPRIGHT', TOPRIGHT = 'TOPLEFT', BOTTOMLEFT = 'BOTTOMRIGHT', BOTTOMRIGHT = 'BOTTOMLEFT' }

Anchor.PLACE_KEYS = {
	'posX', 'posY', 'centerHorizontally', 'anchorFrame', 'anchorPoint', 'anchorOffsetX', 'anchorOffsetY', 'matchAnchorWidth', 'matchAnchorHeight',
}

local followedNames = {}
local bottomWidthReaders = {}
local callbacks = {}
local sizeChangedAt

function BUI.AnchorFramesExcept(selfTag)
	local others = {}
	for _, entry in ipairs(BUI.C.ANCHOR_FRAMES) do
		if entry.tag ~= selfTag then table.insert(others, entry) end
	end
	return others
end

local function HasName(name)
	return name ~= nil and name ~= ''
end

function Anchor.Find(name)
	if not HasName(name) then return nil end
	if name == 'BUI_PowerBarAny' then return BUI.Power.Container.AnchorFrame() end
	-- a character without a class bar gets the power bar
	if name == 'BUI_ClassBars' then return BUI.BuffTracking.Display.BarFrame() or BUI.Power.Container.AnchorFrame() end
	return _G[name]
end

function BUI.ResolveAnchorFrame(name)
	if not HasName(name) then return nil end
	followedNames[name] = true
	return Anchor.Find(name)
end

function Anchor.IsMissing(settings)
	local name = settings.anchorFrame
	return HasName(name) and name ~= 'Mouse' and Anchor.Find(name) == nil
end

function Anchor.HoldsCenter(settings)
	return settings.centerHorizontally == true and not Anchor.IsMissing(settings)
end

function Anchor.IsFollowed(name)
	return followedNames[name] == true
end

function Anchor.NoteBottomWidthRead(target)
	local name = target:GetName()
	if name and COOLDOWN_FRAMES[name] then bottomWidthReaders[name] = true end
end

function Anchor.ReadsBottomWidth(name)
	return bottomWidthReaders[name] == true
end

-- the point on the other frame, the one on ours, and whether we sit inside it
function Anchor.ResolveAnchorPoint(anchorPoint, isSideways)
	anchorPoint = anchorPoint or 'BOTTOM'
	local inside = anchorPoint:match('^INSIDE_(.+)$')
	if inside then return inside, inside, true end
	return anchorPoint, isSideways and SIDEWAYS_CORNERS[anchorPoint] or OPPOSITES[anchorPoint], false
end

function Anchor.IsCenteredSide(anchorPoint, isSideways)
	return not isSideways and CENTERED_SIDES[(Anchor.ResolveAnchorPoint(anchorPoint))] == true
end

function Anchor.CentersOnAnchor(settings)
	return settings.centerHorizontally == true and Anchor.IsCenteredSide(settings.anchorPoint, settings.horizontalMode)
end

function Anchor.RegisterCallback(key, callback)
	callbacks[key] = callback
end

-- waits for a whole frame without changes
local RunCallbacks
RunCallbacks = BUI.Dispatcher.New(function()
	if sizeChangedAt == GetTime() then return RunCallbacks() end
	for _, callback in pairs(callbacks) do callback() end
end)

function Anchor.OnAnchorSizeChanged()
	sizeChangedAt = GetTime()
	RunCallbacks()
end

function Anchor.WouldCycle(frame, candidate)
	for _ = 1, Anchor.MOST_LINKS do
		if not candidate then return false end
		if candidate == frame then return true end
		candidate = candidate._anchorTarget
	end
	return false
end

local function PrefixedKey(prefix, key)
	return prefix .. key:sub(1, 1):upper() .. key:sub(2)
end

local function PrefixedKeys(prefix)
	local keys = {}
	for _, key in ipairs(Anchor.PLACE_KEYS) do keys[key] = PrefixedKey(prefix, key) end
	return keys
end

-- sliders can put things closer to the edge of the screen than a drag. those gaps are saved per side, in pixels
local NO_GAPS = {}

function Anchor.EdgeGaps(left, bottom, width, height)
	local gaps = {}
	gaps.LEFT, gaps.RIGHT = Pixel.WallGaps(left, width, UIParent:GetWidth())
	gaps.BOTTOM, gaps.TOP = Pixel.WallGaps(bottom, height, UIParent:GetHeight())
	return gaps
end

-- once it's away from an edge, that gap is history
function Anchor.DropGaps(gaps, left, bottom, width, height)
	local near = Anchor.EdgeGaps(left, bottom, width, height)
	for side in pairs(gaps) do
		if not near[side] then gaps[side] = nil end
	end
end

function Anchor.OffTheWalls(gaps, left, bottom, width, height)
	gaps = gaps or NO_GAPS
	return Pixel.OffTheWall(left, width, UIParent:GetWidth(), gaps.LEFT, gaps.RIGHT),
		Pixel.OffTheWall(bottom, height, UIParent:GetHeight(), gaps.BOTTOM, gaps.TOP)
end

-- a drag stops one pixel from the edge, unless it's touching it already
function Anchor.DragStop(gaps, side)
	return math.min((gaps or NO_GAPS)[side] or 1, 1)
end

-- for modules that save their spot under other names
function Anchor.RenamedSettings(GetSettings, keys)
	return setmetatable({}, {
		__index = function(_, key) return GetSettings()[keys[key] or key] end,
		__newindex = function(_, key, value) GetSettings()[keys[key] or key] = value end,
	})
end

-- reads and writes markPosX when you ask for posX
function Anchor.PrefixedSettings(GetSettings, prefix)
	return Anchor.RenamedSettings(GetSettings, PrefixedKeys(prefix))
end

local TEXT_KEYS = PrefixedKeys('text')
local textPlaces = setmetatable({}, { __mode = 'kv' })

-- numbers have their own spot, until you move them they use the one of the bar
function Anchor.ModePos(settings, isText)
	if not isText then return settings end
	if textPlaces[settings] then return textPlaces[settings] end

	local place = setmetatable({}, {
		__index = function(_, key)
			local value = TEXT_KEYS[key] and settings[TEXT_KEYS[key]]
			if value ~= nil then return value end
			return settings[key]
		end,
		__newindex = function(_, key, value) settings[TEXT_KEYS[key] or key] = value end,
	})
	textPlaces[settings] = place
	return place
end

local function PlaceIntent(frame)
	local intent = frame._pixelIntent
	frame:SetPoint(intent.point, intent.relativeTo, intent.relativePoint, intent.x, intent.y)
	intent.placedX, intent.placedY = intent.x, intent.y
	local left, top = frame:GetLeft(), frame:GetTop()
	if not left or not top or issecretvalue(left) or issecretvalue(top) then return end

	local pixel = Pixel.PixelSizeFor(frame, 1)
	local shiftX, shiftY = Widget.SnapX(left, pixel) - left, Widget.SnapY(top, pixel) - top
	if shiftX == 0 and shiftY == 0 then return end
	intent.placedX, intent.placedY = intent.x + shiftX, intent.y + shiftY
	frame:SetPoint(intent.point, intent.relativeTo, intent.relativePoint, intent.placedX, intent.placedY)
end

local function IsWherePlaced(frame, intent)
	local point, relativeTo, _, x, y = frame:GetPoint(1)
	return point == intent.point and relativeTo == intent.relativeTo
		and math.abs(x - intent.placedX) <= OFFSET_TOLERANCE and math.abs(y - intent.placedY) <= OFFSET_TOLERANCE
end

local function OnPlacedSizeChanged(frame)
	local intent = frame._pixelIntent
	if not intent or frame:GetNumPoints() ~= 1 then return end
	if InCombatLockdown() and frame:IsProtected() then return end
	if IsWherePlaced(frame, intent) then
		PlaceIntent(frame)
	else
		frame._pixelIntent = nil
	end
end

function Anchor.PlaceOnPixels(frame, point, relativeTo, relativePoint, x, y)
	local intent = frame.pixelSlot
	if not intent then
		intent = {}
		frame.pixelSlot = intent
		frame:HookScript('OnSizeChanged', OnPlacedSizeChanged)
	end
	intent.point, intent.relativeTo, intent.relativePoint = point, relativeTo, relativePoint
	intent.x, intent.y = x, y
	frame._pixelIntent = intent
	PlaceIntent(frame)
end

function Anchor.SetCentered(frame, x, y)
	local scale = frame:GetScale()
	frame:ClearAllPoints()
	Anchor.PlaceOnPixels(frame, 'CENTER', UIParent, 'CENTER', x / scale, y / scale)
end

local function FollowMouse(follower)
	local x, y = GetCursorPosition()
	if x == follower.lastX and y == follower.lastY then return end
	follower.lastX, follower.lastY = x, y
	local scale = UIParent:GetEffectiveScale()
	follower.frame:SetPoint(follower.point, UIParent, 'BOTTOMLEFT', x / scale + follower.offsetX, y / scale + follower.offsetY)
end

local function NewFollower(frame)
	local follower = CreateFrame('Frame', nil, frame)
	follower.frame = frame
	follower:SetScript('OnShow', FollowMouse)
	follower:SetScript('OnUpdate', FollowMouse)
	return follower
end

local function PlaceOnMouse(frame, settings)
	frame.mouseFollower = frame.mouseFollower or NewFollower(frame)
	local follower = frame.mouseFollower
	local _, framePoint = Anchor.ResolveAnchorPoint(settings.anchorPoint, settings.horizontalMode)
	follower.point = framePoint
	follower.offsetX, follower.offsetY = settings.anchorOffsetX or 0, settings.anchorOffsetY or 0
	follower.lastX, follower.lastY = nil, nil

	frame._anchorTarget = nil
	frame._isAnchored = true
	follower:Show()
	FollowMouse(follower)
end

-- one pixel further out, or further in when it sits inside
function Anchor.AddGap(point, isInside, x, y)
	local gap = Pixel.PixelSize(1)
	if isInside then gap = -gap end
	if point:find('BOTTOM') then
		y = y - gap
	elseif point:find('TOP') then
		y = y + gap
	end
	if point:find('LEFT') then
		x = x - gap
	elseif point:find('RIGHT') then
		x = x + gap
	end
	return x, y
end

-- the icons don't always fill the cooldown frame up to its edge
local function EdgeOffset(target, point)
	if point:find('TOP') then return -(target._topEdgeOffset or 0) end
	if point:find('BOTTOM') then return target._bottomEdgeOffset or 0 end
	return 0
end

local function IconShift(target, point)
	local width = target._castbarIconWidth or 0
	if point:find('LEFT') then return width end
	return point:find('RIGHT') and 0 or width / 2
end

local function Offsets(target, settings, point, isInside)
	local x = Anchor.CentersOnAnchor(settings) and 0 or settings.anchorOffsetX or 0
	local y = settings.anchorOffsetY or 0
	if COOLDOWN_FRAMES[settings.anchorFrame] then y = y + EdgeOffset(target, point) end
	if not settings.noGap then x, y = Anchor.AddGap(point, isInside, x, y) end
	if settings.scaleOffsets then x, y = Pixel.Scale(x), Pixel.Scale(y) end
	return x - IconShift(target, point), y
end

local function PointOn(frame, point)
	local left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
	if not left or not right or not top or not bottom then return nil end
	local x = point:find('LEFT') and left or point:find('RIGHT') and right or (left + right) / 2
	local y = point:find('TOP') and top or point:find('BOTTOM') and bottom or (top + bottom) / 2
	return x, y
end

-- rows can be shorter than the cooldown frame, so aim for the row and not the frame
local function RowShift(target, point)
	if point == 'TOP' then return target._topRowCenterOffsetX or target._row1CenterOffsetX or 0 end
	if point == 'BOTTOM' then return target._bottomRowCenterOffsetX or target._row1CenterOffsetX or 0 end
	if point == 'CENTER' then return target._row1CenterOffsetX or 0 end
	if not target._row1W or point ~= 'LEFT' and point ~= 'RIGHT' then return 0 end
	local inset = math.max(((target._layoutW or target:GetWidth()) - target._row1W) / 2, 0)
	return point == 'LEFT' and inset or -inset
end

local function PlaceOnTarget(frame, target, settings)
	local point, framePoint, isInside = Anchor.ResolveAnchorPoint(settings.anchorPoint, settings.horizontalMode)
	local x, y = Offsets(target, settings, point, isInside)
	local onScreenX, onScreenY
	if COOLDOWN_FRAMES[settings.anchorFrame] then onScreenX, onScreenY = PointOn(target, point) end
	if onScreenX then
		Anchor.PlaceOnPixels(frame, framePoint, UIParent, 'BOTTOMLEFT', onScreenX + RowShift(target, point) + x, onScreenY + y)
	else
		Anchor.PlaceOnPixels(frame, framePoint, target, point, x, y)
	end
	frame._anchorTarget = target
	frame._isAnchored = true
end

-- returns the frame it ended up on, nil when it's free
function Anchor.ApplyPosition(frame, settings)
	if BUI.Power.Container.PlaceMember(frame) then return frame._anchorTarget end

	frame:ClearAllPoints()
	frame._pixelIntent = nil
	if settings.anchorFrame == 'Mouse' then return PlaceOnMouse(frame, settings) end
	if frame.mouseFollower then frame.mouseFollower:Hide() end

	local target = BUI.ResolveAnchorFrame(settings.anchorFrame)
	if target and not Anchor.WouldCycle(frame, target) then
		PlaceOnTarget(frame, target, settings)
		return target
	end
	frame._anchorTarget = nil
	frame._isAnchored = false
	Anchor.SetCentered(frame, Anchor.HoldsCenter(settings) and 0 or settings.posX or 0, settings.posY or 0)
end

-- puts it back without offsets first, what's left over is how far it got dragged
function Anchor.SaveDragOffsets(frame, settings)
	local name = settings.anchorFrame
	if not HasName(name) or name == 'Mouse' then return nil end
	local droppedX, droppedY = frame:GetLeft(), frame:GetBottom()
	if not droppedX or not droppedY then return nil end

	local savedX, savedY = settings.anchorOffsetX, settings.anchorOffsetY
	settings.anchorOffsetX, settings.anchorOffsetY = 0, 0
	local target = Anchor.ApplyPosition(frame, settings)
	settings.anchorOffsetX, settings.anchorOffsetY = savedX, savedY
	if not target then return nil end

	local x, y = frame:GetLeft(), frame:GetBottom()
	if not x or not y then return nil end
	return droppedX - x, droppedY - y
end

function Anchor.SaveDrop(frame, settings)
	local x, y = BUI.Dragging.GetCenterOffset(frame)
	local offsetX, offsetY = Anchor.SaveDragOffsets(frame, settings)
	if offsetX then
		settings.anchorOffsetX, settings.anchorOffsetY = BUI.Round(offsetX), BUI.Round(offsetY)
	else
		settings.posX = Anchor.HoldsCenter(settings) and 0 or BUI.Round(x)
		settings.posY = BUI.Round(y)
	end
	Anchor.ApplyPosition(frame, settings)
end

function Anchor.GetAnchorWidth(frame, settings)
	local memberWidth = BUI.Power.Container.GetMemberWidth(frame)
	if memberWidth == false then return nil end
	if memberWidth then return memberWidth end
	local target = frame._anchorTarget
	if not settings.matchAnchorWidth or not target then return nil end

	local width = target._topRowW or target._row1W or target:GetWidth()
	local point = settings.anchorPoint or 'BOTTOM'
	if point:find('^BOTTOM') then
		Anchor.NoteBottomWidthRead(target)
		width = target._bottomRowW or width
	end
	if width > 0 then return width + (target._castbarIconWidth or 0) end
end

function Anchor.GetAnchorHeight(settings)
	if not settings.matchAnchorHeight then return nil end
	local target = BUI.ResolveAnchorFrame(settings.anchorFrame)
	if not target then return nil end
	local height = target._cachedScaledH or target:GetHeight()
	if height > 0 then return height end
end

function Anchor.ShouldRefreshOnAnchorChange(settings)
	local name = settings.anchorFrame
	if not HasName(name) then return false end
	return COOLDOWN_FRAMES[name] or POWER_FRAMES[name] or settings.matchAnchorWidth or settings.matchAnchorHeight
end

-- the frame it wants may not have been there last time
local function NeedsPlacing(frame, settings)
	return Anchor.ShouldRefreshOnAnchorChange(settings) or HasName(settings.anchorFrame) and not frame._isAnchored
end

function Anchor.Follow(key, GetFrame, GetSettings, OnPlaced)
	Anchor.RegisterCallback(key, function()
		local frame = GetFrame()
		if not frame then return end
		local settings = GetSettings()
		if not NeedsPlacing(frame, settings) then return end
		Anchor.ApplyPosition(frame, settings)
		if OnPlaced then OnPlaced() end
	end)
end
