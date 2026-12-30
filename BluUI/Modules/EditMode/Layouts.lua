local _, BUI = ...

local EditMode = BUI.EditMode

local ESSENTIAL, PLAYER, TARGET = 'cooldowns.essential', 'unitFrame.player', 'unitFrame.target'
local PARTY, BOSS, STATS, ROLLS = 'unitFrame.party', 'unitFrame.boss', 'alert.secondaryStats', 'toast.lootrolls'

-- the numbers below are for a screen this high, on another one everything shrinks or grows
local HEIGHT = 1440
-- one that's off still has a place, or the others have nothing to stand next to
local STAND_INS = {
	[ESSENTIAL] = { width = 270, height = 90 },
	[PLAYER] = { width = 209, height = 44 },
	[TARGET] = { width = 209, height = 44 },
}
-- this close to it counts as next to it
local NEAR = 150
local ROUNDS = 2

-- on is what it goes next to, at the spot on that or on the screen. sizes are yours, we only move
local LAYOUTS = {
	{ name = 'Healer', spots = {
		{ key = ESSENTIAL, point = 'TOP', at = 'CENTER', x = 0, y = -290 },
		{ key = PLAYER, point = 'TOPRIGHT', on = ESSENTIAL, at = 'TOPLEFT', x = -1, y = 0 },
		{ key = TARGET, point = 'TOPLEFT', on = ESSENTIAL, at = 'TOPRIGHT', x = 1, y = 0 },
		{ key = PARTY, point = 'BOTTOMLEFT', on = PLAYER, at = 'TOPLEFT', x = 0, y = 27 },
		{ key = BOSS, point = 'BOTTOMLEFT', on = TARGET, at = 'TOPRIGHT', x = 240, y = 27 },
		{ key = STATS, point = 'TOPRIGHT', on = PLAYER, at = 'BOTTOMLEFT', x = -27, y = -16 },
		{ key = ROLLS, point = 'TOP', at = 'CENTER', x = 0, y = 530 },
	} },
	{ name = 'Damage', spots = {
		{ key = ESSENTIAL, point = 'TOP', at = 'CENTER', x = 0, y = -240 },
		{ key = PLAYER, point = 'TOPRIGHT', on = ESSENTIAL, at = 'TOPLEFT', x = -1, y = 0 },
		{ key = TARGET, point = 'TOPLEFT', on = ESSENTIAL, at = 'TOPRIGHT', x = 1, y = 0 },
		{ key = PARTY, point = 'LEFT', at = 'LEFT', x = 60, y = 141 },
		{ key = BOSS, point = 'BOTTOMLEFT', on = TARGET, at = 'TOPRIGHT', x = 240, y = 27 },
		{ key = STATS, point = 'TOPRIGHT', on = PLAYER, at = 'BOTTOMLEFT', x = -27, y = -16 },
		{ key = ROLLS, point = 'TOP', at = 'CENTER', x = 0, y = 530 },
	} },
	-- everything high up, the group and the bosses right above you and what you hold
	{ name = 'Tank', spots = {
		{ key = ESSENTIAL, point = 'TOP', at = 'CENTER', x = 0, y = -200 },
		{ key = PLAYER, point = 'TOPRIGHT', on = ESSENTIAL, at = 'TOPLEFT', x = -1, y = 0 },
		{ key = TARGET, point = 'TOPLEFT', on = ESSENTIAL, at = 'TOPRIGHT', x = 1, y = 0 },
		{ key = PARTY, point = 'BOTTOMLEFT', on = PLAYER, at = 'TOPLEFT', x = 0, y = 27 },
		{ key = BOSS, point = 'BOTTOMRIGHT', on = TARGET, at = 'TOPRIGHT', x = 0, y = 170 },
		{ key = STATS, point = 'TOPRIGHT', on = PLAYER, at = 'BOTTOMLEFT', x = -27, y = -16 },
		{ key = ROLLS, point = 'TOP', at = 'CENTER', x = 0, y = 530 },
	} },
}

-- a free one goes along with the closest of these that wants it. a key or a whole group
local COMPANY = {
	[ESSENTIAL] = { Cooldowns = true, Power = true, ['castBar.player'] = true },
	[PLAYER] = { Cooldowns = true, Power = true, ['castBar.player'] = true, ['unitFrame.pet'] = true },
	[TARGET] = { ['unitFrame.focus'] = true, ['unitFrame.targettarget'] = true, ['castBar.target'] = true, ['castBar.focus'] = true },
}

-- the first plan is how you have it, the others are worked out for your screen when it opens
local plans, current
-- own is where everything was, leaders who goes along with whom
local own, touched, leaders

local function Scale()
	return UIParent:GetHeight() / HEIGHT
end

local function RectOf(thing)
	local left, bottom, width, height = thing:Rect()
	return left and { left = left, bottom = bottom, width = width, height = height }
end

local function Rects()
	local rects = {}
	for _, thing in ipairs(EditMode.things) do
		if EditMode.IsVisible(thing) and EditMode.IsPartOfLayout(thing) then rects[thing] = RectOf(thing) end
	end
	return rects
end

local function Touch(thing)
	if not tContains(touched, thing) then table.insert(touched, thing) end
end

-- it moved, so everything that hangs on it did too
local function TouchWithFollowers(things)
	local followers = EditMode.Followers(things)
	EditMode.BringAlong(followers, false)
	for _, thing in ipairs(things) do Touch(thing) end
	for _, thing in ipairs(followers) do Touch(thing) end
end

local function Distance(first, second)
	local x = math.max(first.left - second.left - second.width, second.left - first.left - first.width, 0)
	local y = math.max(first.bottom - second.bottom - second.height, second.bottom - first.bottom - first.height, 0)
	return math.sqrt(x * x + y * y)
end

-- one that leader takes along, that nobody has yet and that hangs on nothing
local function IsLoose(thing, wanted)
	return own[thing] and not leaders[thing] and (wanted[thing.key] or wanted[thing.group]) and not thing:Parent()
end

local function FindClosest()
	local closest, itsLeader
	local distance = NEAR
	for _, member in ipairs(EditMode.things) do
		local leader = leaders[member]
		local wanted = leader and COMPANY[leader.key]
		if wanted then
			for _, thing in ipairs(EditMode.things) do
				local away = IsLoose(thing, wanted) and Distance(own[member], own[thing])
				if away and away < distance then closest, itsLeader, distance = thing, leader, away end
			end
		end
	end
	return closest, itsLeader
end

-- closest first, one that's next to something that goes along goes along too
local function FindLeaders()
	leaders = {}
	for key in pairs(COMPANY) do
		local thing = EditMode.byKey[key]
		if own[thing] then leaders[thing] = thing end
	end
	local thing, leader = FindClosest()
	while thing do
		leaders[thing] = leader
		thing, leader = FindClosest()
	end
end

local Goal

local function RectOn(layout, key)
	local thing = EditMode.byKey[key]
	if own[thing] then return thing:Rect() end
	local spot = FindValueInTableIf(layout.spots, function(spot) return spot.key == key end)
	local width, height = STAND_INS[key].width * Scale(), STAND_INS[key].height * Scale()
	local x, y = Goal(layout, spot)
	local offsetX, offsetY = EditMode.PointOn(spot.point, 0, 0, width, height)
	return x - offsetX, y - offsetY, width, height
end

function Goal(layout, spot)
	local x, y
	if spot.on then
		x, y = EditMode.PointOn(spot.at, RectOn(layout, spot.on))
	else
		x, y = EditMode.PointOn(spot.at, 0, 0, UIParent:GetSize())
	end
	return x + spot.x * Scale(), y + spot.y * Scale()
end

-- next to it goes with that edge, lined up with it stays lined up
local function Shift(old, new, rect, start, size)
	local toStart = new[start] - old[start]
	local toEnd = toStart + new[size] - old[size]
	local fromStart = rect[start] - old[start]
	local fromEnd = fromStart + rect[size] - old[size]
	if fromEnd + old[size] < 1 then return toStart end
	if fromStart - old[size] > -1 then return toEnd end

	local fromMiddle = math.abs(fromStart + fromEnd) / 2
	fromStart, fromEnd = math.abs(fromStart), math.abs(fromEnd)
	if fromMiddle <= math.min(fromStart, fromEnd) then return (toStart + toEnd) / 2 end
	return fromStart < fromEnd and toStart or toEnd
end

local function MoveAlong(thing, leader)
	local old, new, rect = own[leader], RectOf(leader), own[thing]
	thing:MoveBy(Shift(old, new, rect, 'left', 'width'), Shift(old, new, rect, 'bottom', 'height'))
end

local function Put(layout, spot, thing)
	local x, y = EditMode.PointOn(spot.point, thing:Rect())
	local goalX, goalY = Goal(layout, spot)
	thing:MoveBy(goalX - x, goalY - y)
	thing:KeepOnScreen()
	TouchWithFollowers({ thing })
end

local function IsNewOverlap(first, second)
	if not own[second] or not EditMode.IsInFight(second) then return false end
	if not EditMode.DoOverlap(EditMode.BoxOf(first), EditMode.BoxOf(second)) then return false end
	if EditMode.DoOverlap(own[first], own[second]) then return false end
	return not first:HangsOn(second) and not second:HangsOn(first)
end

-- what the layout put somewhere stays there, the other one goes. otherwise the smallest
local function WhoMoves(first, second, isPlaced)
	if isPlaced[first] ~= isPlaced[second] then return isPlaced[first] and second or first end
	local firstBox, secondBox = EditMode.BoxOf(first), EditMode.BoxOf(second)
	return firstBox.width * firstBox.height < secondBox.width * secondBox.height and first or second
end

local function MakeRoom(isPlaced)
	EditMode.FollowBoxes(EditMode.things)
	for index, first in ipairs(EditMode.things) do
		if own[first] and EditMode.IsInFight(first) then
			for otherIndex = index + 1, #EditMode.things do
				local second = EditMode.things[otherIndex]
				if IsNewOverlap(first, second) then
					local thing = WhoMoves(first, second, isPlaced)
					EditMode.GetOutOfTheWay(thing)
					TouchWithFollowers({ thing })
				end
			end
		end
	end
end

-- a party in a row needs the whole width, that one stays where you have it
local function IsInRow(thing)
	return thing.key == PARTY and own[thing].width > own[thing].height
end

local function Lay(layout)
	local isPlaced, spots = {}, {}
	for _, spot in ipairs(layout.spots) do
		local thing = EditMode.byKey[spot.key]
		if own[thing] and not IsInRow(thing) then
			isPlaced[thing] = true
			table.insert(spots, spot)
		end
	end
	-- twice, the first one can hang on the second
	for _ = 1, ROUNDS do
		for _, spot in ipairs(spots) do Put(layout, spot, EditMode.byKey[spot.key]) end
	end
	for thing, leader in pairs(leaders) do
		if thing ~= leader then
			MoveAlong(thing, leader)
			TouchWithFollowers({ thing })
		end
	end
	-- one that moved can land on the next one
	for _ = 1, ROUNDS do MakeRoom(isPlaced) end
end

-- puts everything where the settings say
local function Reapply()
	for _, thing in ipairs(touched) do thing:Place() end
	EditMode.SettleLinks()
	EditMode.FollowBoxes(EditMode.things)
end

local function Show(plan)
	EditMode.TakeBack()
	EditMode.WriteChanges(plan.changes, 'new')
	Reapply()
end

-- really puts everything there for a moment, nothing gets drawn in between
local function MakePlans()
	own, touched = Rects(), {}
	FindLeaders()
	plans = { { name = 'Yours', rects = own, changes = {} } }
	EditMode.BeginStep(touched)
	for _, layout in ipairs(LAYOUTS) do
		Lay(layout)
		table.insert(plans, { name = layout.name, rects = Rects(), changes = EditMode.ChangesSoFar() })
		Show(plans[1])
	end
end

local function Open()
	EditMode.DropPress()
	EditMode.CloseReport()
	EditMode.FinishStep()
	EditMode.FollowBoxes(EditMode.things)
	MakePlans()
	current = plans[1]
	EditMode.SetMode('layouts')
	EditMode.ShowLayoutStrip(plans)
end

function EditMode.TryLayout(plan)
	if plan == current then return end
	current = plan
	EditMode.Slide(touched, function() Show(plan) end, function() Show(plan) end)
end

function EditMode.TryYours()
	EditMode.TryLayout(plans[1])
end

-- one step, so one undo and it's all back
function EditMode.KeepLayout(plan)
	EditMode.TryLayout(plan)
	EditMode.FinishSlide()
	EditMode.HideLayoutStrip()
	EditMode.mode = 'edit'
	EditMode.ShowStep()
end

function EditMode.CloseLayouts()
	if EditMode.mode == 'layouts' then EditMode.KeepLayout(plans[1]) end
end

function EditMode.ToggleLayouts()
	if EditMode.mode == 'layouts' then EditMode.CloseLayouts() else Open() end
end
