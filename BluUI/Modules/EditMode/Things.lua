local _, BUI = ...

local Anchor = BUI.Anchor

local EditMode = { things = {}, byKey = {} }
BUI.EditMode = EditMode

local sources = {}
-- which piece is on which frame, as far as we looked this frame
local onFrames, lookedAt = {}, nil
-- how a linked one and its parent sat when it was last put in place, and the parents we watch
local settled, watched = {}, {}

local FIT = { rounds = 4, closeEnough = 1 }
-- how much of a pixel a hung piece may be off
local CLOSE = 0.51
local NATIVE_MATCH = { width = 'matchAnchorWidth', height = 'matchAnchorHeight' }
local LINK_MATCH = { width = 'matchWidth', height = 'matchHeight' }
local LINK_OWN = { width = 'ownWidth', height = 'ownHeight' }
EditMode.OTHER_SIDES = {
	TOP = 'BOTTOM', TOPLEFT = 'BOTTOMLEFT', TOPRIGHT = 'BOTTOMRIGHT', LEFT = 'RIGHT',
	BOTTOM = 'TOP', BOTTOMLEFT = 'TOPLEFT', BOTTOMRIGHT = 'TOPRIGHT', RIGHT = 'LEFT',
}
-- unit frames and the buffs go next to a corner, not above or below it. here that's next to it
local BESIDE = { TOPLEFT = 'LEFT', BOTTOMLEFT = 'LEFT', TOPRIGHT = 'RIGHT', BOTTOMRIGHT = 'RIGHT' }
-- from a corner to the side between the two, there its middle is on the middle of the other one
local MIDDLE_OF = {
	TOPLEFT = 'TOP', TOPRIGHT = 'TOP', BOTTOMLEFT = 'BOTTOM', BOTTOMRIGHT = 'BOTTOM',
	INSIDE_TOPLEFT = 'INSIDE_TOP', INSIDE_TOPRIGHT = 'INSIDE_TOP', INSIDE_BOTTOMLEFT = 'INSIDE_BOTTOM', INSIDE_BOTTOMRIGHT = 'INSIDE_BOTTOM',
	INSIDE_LEFT = 'CENTER', INSIDE_RIGHT = 'CENTER',
}

-- everything here is in UIParent units, no matter what scale a frame has
local function ScaleOn(frame)
	return frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
end
EditMode.ScaleOn = ScaleOn

function EditMode.RectOf(frame)
	local left, bottom, width, height = frame:GetRect()
	if issecretvalue(left) or issecretvalue(width) or not left then return nil end
	local scale = ScaleOn(frame)
	return left * scale, bottom * scale, width * scale, height * scale
end

-- for groups, the frame around those is a different size than what you see
function EditMode.RectAround(frames)
	local left, bottom, right, top
	for _, frame in ipairs(frames) do
		local x, y, width, height = EditMode.RectOf(frame)
		if x then
			left, bottom = math.min(left or x, x), math.min(bottom or y, y)
			right, top = math.max(right or x, x + width), math.max(top or y, y + height)
		end
	end
	if left then return left, bottom, right - left, top - bottom end
end

local function PointOn(point, left, bottom, width, height)
	local x = point:find('LEFT') and left or point:find('RIGHT') and left + width or left + width / 2
	local y = point:find('BOTTOM') and bottom or point:find('TOP') and bottom + height or bottom + height / 2
	return x, y
end
EditMode.PointOn = PointOn

function EditMode.FitOnScreen(start, size, screen)
	return math.max(0, math.min(start, screen - size))
end

-- one box on the screen. the ones below work for anything, a module only brings what's different
local Thing = {}
Thing.__index = Thing
EditMode.Thing = Thing

function Thing:Rect()
	local frame = self:Frame()
	if frame then return EditMode.RectOf(frame) end
end

-- where its anchor puts it. the game keeps some frames on the screen, and draws those somewhere else than that when they're saved outside it
function Thing:SavedRect()
	local left, bottom, width, height = self:Rect()
	local frame = self:Frame()
	-- one that measures more than its frame is never one of those
	if not left or rawget(self, 'Rect') or not frame:IsClampedToScreen() or frame:GetNumPoints() ~= 1 then return left, bottom, width, height end

	local point, on, onPoint, x, y = frame:GetPoint(1)
	local onLeft, onBottom, onWidth, onHeight = EditMode.RectOf(on or UIParent)
	if not onLeft then return left, bottom, width, height end
	local scale = ScaleOn(frame)
	local anchorX, anchorY = PointOn(onPoint, onLeft, onBottom, onWidth, onHeight)
	local ownX, ownY = PointOn(point, 0, 0, width, height)
	return anchorX + x * scale - ownX, anchorY + y * scale - ownY, width, height
end

function Thing:Links()
	return BUI.GetDB().editMode.links
end

function Thing:Link()
	return self:Links()[self.key]
end

function Thing:ClaimLink()
	local links = self:Links()
	links[self.key] = links[self.key] or {}
	return links[self.key]
end

function Thing:IsLinked()
	local link = self:Link()
	return link ~= nil and link.to ~= nil
end

function Thing:Parent()
	if not self:IsLinked() then return nil end
	local link = self:Link()
	return EditMode.PieceFor(link.to), link.side
end

function Thing:HangsOn(other)
	local current = self
	for _ = 1, Anchor.MOST_LINKS do
		if current == other then return true end
		current = current:Parent()
		if not current then return false end
	end
	return true
end

-- only what the settings pages know too, a secure bar on just any frame locks that one in combat
function Thing:AnchorName()
	if self.anchorName ~= nil then return self.anchorName end
	local frame = self:Frame()
	local name = frame and frame:GetName()
	return ContainsIf(BUI.C.ANCHOR_FRAMES, function(entry) return entry.tag == name end) and name or nil
end

function Thing:IsCentered()
	return false
end

-- where its module saves that it keeps it in the middle, most have no such thing
function Thing:CenterSetting() end

-- the switch on its Place tab. one on a link saves it there
function Thing:StaysCentered()
	if self:IsLinked() then return self:Link().centered == true end
	return self:IsCentered()
end

-- next to something there's no middle to go to, and a free one needs a module that holds it there
function Thing:CanCenter()
	local parent, side = self:Parent()
	if parent then return side ~= 'LEFT' and side ~= 'RIGHT' end
	return self:CenterSetting() ~= nil
end

-- on is the middle of what it hangs on, or of the screen. off leaves it there, you can move it again
function Thing:SetCentered(isOn)
	if isOn then
		local parent, side = self:Parent()
		local _, y = self:Numbers()
		if parent and MIDDLE_OF[side] then self:Attach(parent, MIDDLE_OF[side]) end
		self:SetNumbers(0, y)
	end
	-- after that, it can hang another way now
	local saved, key = self:Link(), 'centered'
	if not self:IsLinked() then saved, key = self:CenterSetting() end
	saved[key] = isOn
end

function Thing:SpotScale()
	return 1
end

-- the numbers you see, a distance when it hangs on something
function Thing:Numbers()
	if not self:IsLinked() then return self:Spot() end
	local link = self:Link()
	return link.x, link.y
end

function Thing:SetNumbers(x, y)
	if not self:IsLinked() then return self:SetSpot(x, y) end
	local link = self:Link()
	-- sideways is out of the middle
	if x ~= 0 and link.centered then link.centered = false end
	link.x, link.y = x, y
	self:FollowLink()
end

function Thing:NumberScale()
	return self:IsLinked() and 1 or self:SpotScale()
end

function Thing:Shift(x, y)
	local spotX, spotY = self:Spot()
	local scale = self:SpotScale()
	self:SetSpot(spotX + x / scale, spotY + y / scale)
end

-- by how far on the screen, whatever its numbers count from
function Thing:MoveBy(x, y)
	local numberX, numberY = self:Numbers()
	local scale = self:NumberScale()
	self:SetNumbers(math.round((numberX + x / scale) * 10) / 10, math.round((numberY + y / scale) * 10) / 10)
end

-- by where it's saved, one that's held on the edge can still be far out
function Thing:KeepOnScreen()
	local left, bottom, width, height = self:SavedRect()
	local x = EditMode.FitOnScreen(left, width, UIParent:GetWidth()) - left
	local y = EditMode.FitOnScreen(bottom, height, UIParent:GetHeight()) - bottom
	if x ~= 0 or y ~= 0 then self:MoveBy(x, y) end
end

-- before you move one that's held on the edge: its saved spot comes to where you see it, so it goes along from the first pixel
function Thing:StartWhereShown()
	local left, bottom = self:Rect()
	local savedLeft, savedBottom = self:SavedRect()
	local x, y = left - savedLeft, bottom - savedBottom
	if math.abs(x) > 1 or math.abs(y) > 1 then self:MoveBy(x, y) end
end

-- where it goes on a parent that sits there, one pixel off it like everything else we anchor
function Thing:LinkSpot(left, bottom, width, height)
	local link = self:Link()
	local point, ownPoint, isInside = Anchor.ResolveAnchorPoint(link.side)
	local x, y = PointOn(point, left, bottom, width, height)
	x, y = Anchor.AddGap(point, isInside, x + link.x, y + link.y)
	return ownPoint, x, y
end

-- it lands on a whole pixel, so after one try it can still be off. left like that it hops over the next time anything changes
function Thing:FollowLink()
	local parent = self:Parent()
	if not parent or not parent:IsOn() then return end
	local onLeft, onBottom, onWidth, onHeight = parent:Rect()
	if not self:Rect() or not onLeft then return end

	local ownPoint, wantedX, wantedY = self:LinkSpot(onLeft, onBottom, onWidth, onHeight)
	local pixel = BUI.Pixel.PixelSize(1)
	for _ = 1, FIT.rounds do
		-- by its anchor: one the game holds on the edge would never get there, and its saved spot would run further out every time
		local x, y = PointOn(ownPoint, self:SavedRect())
		local offX, offY = wantedX - x, wantedY - y
		-- half a pixel off is as close as it gets: an even one on the middle of an odd one. shifting that only flips it to the other side,
		-- so going up leaves sideways alone and the other way around
		if math.abs(offX) <= pixel * CLOSE then offX = 0 end
		if math.abs(offY) <= pixel * CLOSE then offY = 0 end
		if offX == 0 and offY == 0 then return end
		self:Shift(offX, offY)

		-- again only when it went where it was sent, one that isn't there yet would get thrown past
		local nowX, nowY = PointOn(ownPoint, self:SavedRect())
		if math.abs(nowX - x - offX) > pixel or math.abs(nowY - y - offY) > pixel then return end
	end
end

-- changes how it's saved without it moving on the screen
function Thing:HoldStill(Change)
	local left, bottom, width, height = self:Rect()
	Change()
	self:Place()
	if not left then return end
	local newLeft, newBottom, newWidth, newHeight = self:Rect()
	self:Shift(left + width / 2 - newLeft - newWidth / 2, bottom + height / 2 - newBottom - newHeight / 2)
end

function Thing:Detach()
	self:Links()[self.key] = nil
end

function Thing:HangOn(parent, side)
	local link = self:ClaimLink()
	link.to, link.side, link.x, link.y = parent.key, side, 0, 0
	self:FollowLink()
end

function Thing:Attach(parent, side)
	local hadWidth, hadHeight = self:Matches('width'), self:Matches('height')
	-- its own size first, that's the one to remember
	if hadWidth then self:SetMatch('width', false) end
	if hadHeight then self:SetMatch('height', false) end
	self:Detach()
	self:HangOn(parent, side)
	if hadWidth then self:SetMatch('width', true) end
	if hadHeight then self:SetMatch('height', true) end
end

-- on the middle of what it hangs on, or of the screen
function Thing:Center()
	local left, bottom, width, height = self:Rect()
	local parent, side = self:Parent()
	local onLeft, onBottom, onWidth, onHeight = 0, 0, UIParent:GetSize()
	if parent then onLeft, onBottom, onWidth, onHeight = parent:Rect() end
	if side == 'LEFT' or side == 'RIGHT' then
		self:MoveBy(0, onBottom + onHeight / 2 - bottom - height / 2)
	else
		self:MoveBy(onLeft + onWidth / 2 - left - width / 2, 0)
	end
end

-- from above to below it at the same distance, a free one goes to the other half of the screen
function Thing:Flip()
	local left, bottom, width = self:Rect()
	local parent, side = self:Parent()
	if not parent then return self:MoveBy(UIParent:GetWidth() - left * 2 - width, 0) end

	self:Attach(parent, side)
	local closeLeft, closeBottom = self:Rect()
	local x, y = left - closeLeft, bottom - closeBottom
	self:Attach(parent, EditMode.OTHER_SIDES[side])
	if side == 'LEFT' or side == 'RIGHT' then self:MoveBy(-x, y) else self:MoveBy(x, -y) end
	self:KeepOnScreen()
end

function Thing:Matches(axis)
	local link = self:Link()
	return link ~= nil and link[LINK_MATCH[axis]] == true and self:CanMatch(axis)
end

-- turn it off and it gets the size back that it had
function Thing:SetMatch(axis, isOn)
	local link, size = self:ClaimLink(), self:SizeFor(axis)
	local match, own = LINK_MATCH[axis], LINK_OWN[axis]
	if isOn then
		if not link[match] then link[own] = self:ReadSize(size) end
		link[match] = true
		return self:FitParent()
	end
	if link[own] then self:WriteSize(size, link[own]) end
	link[match], link[own] = nil, nil
	-- an empty one would stay in your profile for good
	if not next(link) then self:Links()[self.key] = nil end
end

-- keeps the size it has right now, just not because of the other one
function Thing:FreeSize(axis)
	if not self:Matches(axis) then return end
	local _, _, width, height = self:Rect()
	self:SetMatch(axis, false)
	self:FitAxis(axis, axis == 'width' and width or height)
end

-- text has no width of its own, icons only have the one size for both
function Thing:SizeFor(axis)
	for _, size in ipairs(self.sizes) do
		if size.axis == axis or size.axis == 'both' then return size end
	end
end

function Thing:CanMatch(axis)
	return self:SizeFor(axis) ~= nil
end

function Thing:IsFree()
	return self:SizeFor('width') ~= self:SizeFor('height')
end

function Thing:ReadSize(size)
	if size.get then return size.get() end
	return (size.from or self.Settings)(self)[size.key]
end

function Thing:WriteSize(size, value)
	value = math.clamp(BUI.Round(value), size.min, size.max)
	if value == self:ReadSize(size) then return false end
	if size.set then
		size.set(value)
	else
		(size.from or self.Settings)(self)[size.key] = value
	end
	self:Resize()
	return true
end

function Thing:Resize()
	self:Apply()
end

-- a size that pulls another one along, by the shape the two had before you started. from the last rounded one it adds up while you pull
function EditMode.GrowAlong(shape, settings, value)
	local key, other = shape.key, shape.other
	if settings[key] ~= shape.size or settings[other] ~= shape.otherSize then shape.ratio = settings[other] / settings[key] end
	shape.size, shape.otherSize = value, math.clamp(BUI.Round(value * shape.ratio), shape.least, shape.most)
	settings[key], settings[other] = value, shape.otherSize
end

-- gaps between icons don't grow along, so it takes a few tries to get there
function Thing:FitAxis(axis, wanted)
	local size, hasChanged = self:SizeFor(axis), false
	for _ = 1, FIT.rounds do
		local _, _, width, height = self:Rect()
		local current = axis == 'width' and width or height
		if not current or current == 0 or math.abs(current - wanted) < FIT.closeEnough then break end
		if not self:WriteSize(size, self:ReadSize(size) * wanted / current) then break end
		hasChanged = true
	end
	return hasChanged
end

function Thing:FitParent()
	local link, parent = self:Link(), self:Parent()
	if not link or not parent or not parent:IsOn() then return end
	local _, _, width, height = parent:Rect()
	if not width then return end
	-- text has no width, and some switch between the two
	if link.matchWidth and self:CanMatch('width') then self:FitAxis('width', width) end
	if link.matchHeight and self:CanMatch('height') then self:FitAxis('height', height) end
end

-- the ones you can change right on the piece, the rest is on its page. a color is four numbers
function Thing:ReadKnob(knob)
	if knob.get then return knob.get() end
	local value = (knob.from or self.Settings)(self)[knob.key]
	if knob.kind ~= 'tint' then return value end
	if value.r then return value.r, value.g, value.b, value.a or 1 end
	return value[1], value[2], value[3], value[4] or 1
end

function Thing:WriteKnob(knob, value, green, blue, alpha)
	if knob.set then return knob.set(value, green, blue, alpha) end
	local settings = (knob.from or self.Settings)(self)
	if knob.kind ~= 'tint' then
		settings[knob.key] = value
	elseif settings[knob.key].r then
		settings[knob.key] = { r = value, g = green, b = blue, a = alpha }
	else
		settings[knob.key] = { value, green, blue, alpha }
	end
end

-- some need more than Apply to show a new look
function Thing:Restyle()
	self:Apply()
end

-- reads what we ship through the same getters
function Thing:Shipped()
	return BUI.ShippedRead(function()
		local shipped = { sizes = {} }
		shipped.x, shipped.y = self:Spot()
		for index, size in ipairs(self.sizes) do shipped.sizes[index] = self:ReadSize(size) end
		return shipped
	end)
end

-- a bar you made yourself never had any
function Thing:CanReset()
	return self:Shipped() ~= nil
end

function Thing:PutBack(shipped)
	self:SetSpot(shipped.x, shipped.y)
end

function Thing:Reset()
	local shipped = self:Shipped()
	self:Detach()
	for index, size in ipairs(self.sizes) do self:WriteSize(size, shipped.sizes[index]) end
	self:PutBack(shipped)
end

-- a bar can be in the power stack now, or be a number. then that's the piece you want
local function Current(thing)
	return thing.Current and thing:Current() or thing
end

function EditMode.PieceFor(key)
	local thing = EditMode.byKey[key]
	return thing and Current(thing)
end

local function FindOnFrame(name)
	local frame = Anchor.Find(name)
	if not frame then return false end
	for _, thing in ipairs(EditMode.things) do
		local current = Current(thing)
		if current:IsOn() and (thing.anchorName == name or thing:Frame() == frame) then return current end
	end
	return false
end

-- finding one goes through every piece, so once a frame. lookedAt goes when things got placed
local function ByFrame(name)
	if lookedAt ~= GetTime() then
		lookedAt = GetTime()
		wipe(onFrames)
	end
	if onFrames[name] == nil then onFrames[name] = FindOnFrame(name) end
	return onFrames[name] or nil
end

-- the ones that save a spot and an anchor the way Utility/Anchors.lua does
local Anchored = setmetatable({}, Thing)
Anchored.__index = Anchored
EditMode.Anchored = Anchored

function Anchored:IsNative()
	local settings = self:Settings()
	local name = settings.anchorFrame
	return name ~= nil and name ~= '' and not Anchor.IsMissing(settings)
end

function Anchored:IsOnMouse()
	return self:Settings().anchorFrame == 'Mouse'
end

-- it would run away from the mouse forever
function Anchored:Rect()
	if not self:IsOnMouse() then return Thing.Rect(self) end
end

function Anchored:IsSideways()
	return self:Settings().horizontalMode == true
end

function Anchored:Parent()
	if self:IsLinked() then return Thing.Parent(self) end
	if not self:IsNative() then return nil end
	local settings = self:Settings()
	local side = settings.anchorPoint or 'BOTTOM'
	return ByFrame(settings.anchorFrame), self:IsSideways() and BESIDE[side] or side
end

function Anchored:IsCentered()
	local settings = self:Settings()
	if self:IsNative() then return Anchor.CentersOnAnchor(settings) end
	return Anchor.HoldsCenter(settings)
end

-- on a frame the side does it, so that has to be a piece. free it takes a module that knows the setting
function Anchored:CenterSetting()
	local settings = self:Settings()
	if self:IsNative() then return self:Parent() and settings, 'centerHorizontally' end
	-- one whose frame is gone sits on its own spot, whatever this says
	if settings.centerHorizontally ~= nil and not Anchor.IsMissing(settings) then return settings, 'centerHorizontally' end
end

-- for the ones their module hangs on a frame by a corner, whichever side you pick
function EditMode.CentersOffFrames(thing)
	return not thing:IsNative() and Anchored.CanCenter(thing)
end

function Anchored:SpotScale()
	return self:IsNative() and ScaleOn(self:Frame()) or 1
end

function Anchored:Spot()
	local settings = self:Settings()
	local x, y = settings.posX, settings.posY
	if self:IsNative() then x, y = settings.anchorOffsetX, settings.anchorOffsetY end
	return self:IsCentered() and 0 or x or 0, y or 0
end

function Anchored:SetSpot(x, y)
	local settings = self:Settings()
	if x ~= 0 and self:IsCentered() then settings.centerHorizontally = false end
	if self:IsNative() then
		settings.anchorOffsetX, settings.anchorOffsetY = x, y
	else
		settings.posX, settings.posY = x, y
	end
	self:Place()
end

function Anchored:Place()
	Anchor.ApplyPosition(self:Frame(), self:Settings())
end

function Anchored:LetGo()
	local settings = self:Settings()
	settings.anchorFrame = ''
	for _, key in pairs(NATIVE_MATCH) do
		if settings[key] then settings[key] = false end
	end
end

function Anchored:Shipped()
	local shipped = Thing.Shipped(self)
	if not shipped then return nil end
	shipped.place = BUI.ShippedRead(function()
		local place, settings = {}, self:Settings()
		for _, key in ipairs(Anchor.PLACE_KEYS) do place[key] = settings[key] end
		return place
	end)
	return shipped
end

function Anchored:PutBack(shipped)
	local settings = self:Settings()
	for _, key in ipairs(Anchor.PLACE_KEYS) do settings[key] = shipped.place[key] end
	self:Place()
end

function Anchored:Detach()
	Thing.Detach(self)
	if not self:IsNative() then return end
	self:FreeSize('width')
	self:FreeSize('height')
	self:HoldStill(function() self:LetGo() end)
end

function Anchored:HangOn(parent, side)
	local name = parent:AnchorName()
	-- a sideways one would land next to the corner you picked, a link puts it right on it
	if not name or self:IsSideways() and BESIDE[side] then return Thing.HangOn(self, parent, side) end

	local settings = self:Settings()
	settings.anchorFrame, settings.anchorPoint = name, side
	settings.anchorOffsetX, settings.anchorOffsetY = 0, 0
	self:Place()
end

function Anchored:MatchKey(axis)
	return self:IsNative() and not self:IsLinked() and self.matches and self.matches[axis] and NATIVE_MATCH[axis]
end

function Anchored:Matches(axis)
	local key = self:MatchKey(axis)
	if key then return self:Settings()[key] == true end
	return Thing.Matches(self, axis)
end

function Anchored:SetMatch(axis, isOn)
	local key = self:MatchKey(axis)
	if not key then return Thing.SetMatch(self, axis, isOn) end
	self:Settings()[key] = isOn
	self:Apply()
end

-- the ones that save a spot under names of their own. with a centerKey, across is 0 for as long as that's on
function EditMode.Loose(thing, GetSettings, xKey, yKey, centerKey)
	function thing.Spot()
		local settings = GetSettings()
		return centerKey and settings[centerKey] and 0 or settings[xKey], settings[yKey]
	end
	function thing:SetSpot(x, y)
		local settings = GetSettings()
		if centerKey and settings[centerKey] and x ~= 0 then settings[centerKey] = false end
		settings[xKey], settings[yKey] = x, y
		self:Place()
	end
	if not centerKey then return thing end

	function thing.IsCentered() return GetSettings()[centerKey] == true end
	function thing.CenterSetting() return GetSettings(), centerKey end
	return thing
end

local function Prepare(thing)
	setmetatable(thing, thing.Settings and Anchored or Thing)
	thing.sizes = thing.sizes or {}
	EditMode.byKey[thing.key] = thing
	return thing
end

function EditMode.Add(thing)
	table.insert(sources, Prepare(thing))
	return thing
end

-- cooldown bars, datatexts and action bars all start out as "Bar 1"
function EditMode.BarName(name, kind)
	return (name:gsub('^Bar (%d+)$', kind .. ' bar %1'))
end

-- for the ones you make yourself, there can be more of those every time it opens
function EditMode.AddEach(Count, NewThing)
	table.insert(sources, { Count = Count, NewThing = NewThing, made = {} })
end

local function AddMade(source)
	source.count = source.Count()
	for index = 1, source.count do
		source.made[index] = source.made[index] or Prepare(source.NewThing(index))
		local thing = source.made[index]
		if thing.Name then thing.name = thing:Name() end
		table.insert(EditMode.things, thing)
	end
end

function EditMode.Collect()
	wipe(EditMode.things)
	lookedAt = nil
	for _, source in ipairs(sources) do
		if source.made then AddMade(source) else table.insert(EditMode.things, source) end
	end
end

-- nobody tells us when you make a bar or throw one out while edit mode is closed
local function IsListOld()
	for _, source in ipairs(sources) do
		if source.made and source.count ~= source.Count() then return true end
	end
	return EditMode.things[1] == nil
end

-- bars you made are numbered, so when one goes the ones after it move up
function EditMode.ForgetNumber(prefix, index, last)
	local links = BUI.GetDB().editMode.links
	for number = index, last do links[prefix .. number] = links[prefix .. number + 1] end
	for key, link in pairs(links) do
		local number = link.to and link.to:find(prefix, 1, true) and tonumber(link.to:sub(#prefix + 1))
		if number == index then
			links[key] = nil
		elseif number and number > index then
			link.to = prefix .. number - 1
		end
	end
end

local SettleSoon = BUI.Dispatcher.NewDelayed(function() EditMode.SettleLinks() end, 0)

-- most frames don't tell when they grow. while edit mode is open every step settles anyway
local function Watch(frame)
	if not frame or watched[frame] then return end
	watched[frame] = true
	frame:HookScript('OnSizeChanged', function()
		if not EditMode.isOpen then SettleSoon() end
	end)
end

local function IsAsSettled(thing, parent)
	local last = settled[thing]
	if not last or last.link ~= thing:Link() then return false end
	local left, bottom, width, height = thing:Rect()
	if left ~= last.left or bottom ~= last.bottom or width ~= last.width or height ~= last.height then return false end
	local onLeft, onBottom, onWidth, onHeight = parent:Rect()
	return onLeft == last.onLeft and onBottom == last.onBottom and onWidth == last.onWidth and onHeight == last.onHeight
end

local function NoteSettled(thing, parent)
	local last = settled[thing] or {}
	settled[thing] = last
	last.link = thing:Link()
	last.left, last.bottom, last.width, last.height = thing:Rect()
	last.onLeft, last.onBottom, last.onWidth, last.onHeight = parent:Rect()
end

-- parents first, or the last one in a row is always a step behind
local function Settle(thing, isSettled)
	if isSettled[thing] then return end
	isSettled[thing] = true
	local parent = thing:Parent()
	if parent then Settle(parent, isSettled) end
	if not thing:Link() or not thing:IsOn() then return end
	if not parent or not parent:IsOn() then return thing:Place() end

	if thing:IsLinked() then Watch(parent:Frame()) end
	-- with edit mode closed the modules place their own, so nothing moved means nothing to do
	if not EditMode.isOpen and IsAsSettled(thing, parent) then return end
	-- an undo only puts the numbers back
	thing:Place()
	thing:FitParent()
	if thing:IsLinked() then thing:FollowLink() end
	NoteSettled(thing, parent)
end

function EditMode.SettleLinks()
	-- what changed just now can have put another piece on a frame
	lookedAt = nil
	local links = BUI.GetDB().editMode.links
	if not next(links) then return end
	if InCombatLockdown() then return BUI.Events:AfterCombat(EditMode.SettleLinks, 'EditMode.Links') end
	if not EditMode.isOpen and IsListOld() then EditMode.Collect() end
	local isSettled = {}
	for key in pairs(links) do
		-- a deleted bar can still have one
		local thing = EditMode.byKey[key]
		if thing then Settle(thing, isSettled) end
	end
end
Anchor.RegisterCallback('EditMode.Links', EditMode.SettleLinks)
