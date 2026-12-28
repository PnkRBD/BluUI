local _, BUI = ...

local KeySummary = BUI.KeySummary
local Card = BUI.Auras.KeystoneCard
local Fights = BUI.DamageMeter.Fights
local Widget = BUI.BUILibClient.Widget
local PoolGet, PoolHideFrom = BUI.Tools.PoolGet, BUI.Tools.PoolHideFrom
local Color = BUI.ThemeColor
local Pixel = BUI.Pixel
local Scale = Pixel.Scale

local WIDTH = KeySummary.WIDTH - KeySummary.PAD * 2
local TRACK = { top = 28, height = 18, color = { 0.106, 0.106, 0.133 }, trash = { 0.235, 0.239, 0.29 } }
local NAMES = { top = 50, gap = 10 }
-- in the empty corner over everybody's names
local TAB = { top = 69, height = 20 }
local TICK = { width = 3, over = 3, skull = 14, skullGap = 12 }
-- how much of the timer each upgrade gives you
local LIMITS = { { share = 0.6, label = '+3' }, { share = 0.8, label = '+2' }, { share = 1, label = '+1' } }

-- the whole key from left to right. click a piece and the table only counts that one
local Line = {}

local function OnClick(button)
	KeySummary.Pick(button.fight)
end

local function OnEnter(button)
	button.light:Show()
	Widget.ShowTip(button, button.tip)
end

local function OnLeave(button)
	button.light:Hide()
	Widget.HideTip()
end

local function NewBlock(track)
	local block = CreateFrame('Button', nil, track)
	block.fill = block:CreateTexture(nil, 'ARTWORK')
	block.fill:SetAllPoints()
	block.light = block:CreateTexture(nil, 'OVERLAY')
	block.light:SetAllPoints()
	block.light:SetColorTexture(1, 1, 1, 0.2)
	block.light:Hide()
	block:SetScript('OnClick', OnClick)
	block:SetScript('OnEnter', OnEnter)
	block:SetScript('OnLeave', OnLeave)
	KeySummary.PassMouse(block)
	return block
end

local function NewPiece(track)
	local piece = NewBlock(track)
	piece:SetHeight(Scale(TRACK.height))
	-- white around the one you picked
	piece.edge = piece:CreateTexture(nil, 'BACKGROUND')
	piece.edge:SetPoint('TOPLEFT', -Pixel.PixelSize(1), Pixel.PixelSize(1))
	piece.edge:SetPoint('BOTTOMRIGHT', Pixel.PixelSize(1), -Pixel.PixelSize(1))
	piece.edge:SetColorTexture(1, 1, 1)
	return piece
end

local function NewTick(track)
	local tick = NewBlock(track)
	tick:SetSize(Scale(TICK.width), Scale(TRACK.height + TICK.over * 2))
	tick:SetFrameLevel(track:GetFrameLevel() + 5)
	tick.fill:SetColorTexture(unpack(KeySummary.BAD))
	tick.skull = tick:CreateTexture(nil, 'OVERLAY')
	tick.skull:SetTexture('Interface\\TargetingFrame\\UI-RaidTargetingIcon_8')
	tick.skull:SetSize(Scale(TICK.skull), Scale(TICK.skull))
	tick.skull:SetPoint('BOTTOM', tick, 'TOP')
	-- three pixels is hard to hit
	local side = -Scale((TICK.skull - TICK.width) / 2)
	tick:SetHitRectInsets(side, side, -Scale(TICK.skull), 0)
	return tick
end

local function NewLimit(track)
	local limit = CreateFrame('Frame', nil, track)
	limit:SetSize(Pixel.PixelSize(1), Scale(TRACK.top + TRACK.height))
	local mark = limit:CreateTexture(nil, 'ARTWORK')
	mark:SetAllPoints()
	mark:SetColorTexture(1, 1, 1, 0.55)
	limit.text = Card.NewText(limit, 11, 'RIGHT')
	limit.text:SetPoint('TOPRIGHT', limit, 'TOPLEFT', -Scale(5), -Scale(1))
	return limit
end

local function NewTab(line)
	local tab = CreateFrame('Button', nil, line)
	tab.text = Card.NewText(tab, 14)
	tab.text:SetPoint('LEFT')
	tab.text:SetText('Whole key')
	tab:SetSize(tab.text:GetStringWidth(), Scale(TAB.height))
	tab:SetPoint('TOPLEFT', 0, -Scale(TAB.top))
	tab.line = tab:CreateTexture(nil, 'ARTWORK')
	tab.line:SetPoint('BOTTOMLEFT')
	tab.line:SetPoint('BOTTOMRIGHT')
	tab.line:SetHeight(Scale(2))
	tab.line:SetColorTexture(1, 1, 1)
	tab:SetScript('OnClick', OnClick)
	KeySummary.PassMouse(tab)
	return tab
end

function KeySummary.NewLine(window)
	local line = Mixin(CreateFrame('Frame', nil, window), Line)
	line:SetSize(Scale(WIDTH), Scale(TAB.top + TAB.height))
	local track = CreateFrame('Frame', nil, line)
	track:SetSize(Scale(WIDTH), Scale(TRACK.height))
	track:SetPoint('TOPLEFT', 0, -Scale(TRACK.top))
	local fill = track:CreateTexture(nil, 'BACKGROUND')
	fill:SetAllPoints()
	fill:SetColorTexture(unpack(TRACK.color))
	line.track = track
	line.pieces, line.ticks, line.limits, line.names = {}, {}, {}, {}
	line.whole = NewTab(line)
	return line
end

-- the next one after it with a name
local function NextBoss(fights, index)
	for later = index + 1, #fights do
		if fights[later].name then return fights[later].name end
	end
end

local function NameOf(fights, fight)
	if fight.name then return fight.name end
	local index = tIndexOf(fights, fight)
	local boss = NextBoss(fights, index)
	if not boss then return 'Last pulls' end
	return index == 1 and 'First pulls' or 'Pulls before ' .. boss
end

function KeySummary.FightText(fights, fight)
	return ('%s, %s'):format(NameOf(fights, fight), Fights.Clock(fight.till - fight.from))
end

local function ShortName(run, guid)
	for _, person in ipairs(run.people) do
		if person.guid == guid then return Ambiguate(person.name, 'short') end
	end
	return 'Somebody'
end

function Line:Left(seconds)
	return Pixel.Snap(math.min(seconds / self.length, 1) * Scale(WIDTH))
end

function Line:PaintLimits(timer)
	for index, limit in ipairs(LIMITS) do
		local mark = PoolGet(self.limits, index, NewLimit, self.track)
		local seconds = timer * limit.share
		mark:SetPoint('BOTTOMRIGHT', self.track, 'BOTTOMLEFT', self:Left(seconds), 0)
		mark.text:SetText(('%s |cffc9c9d2%s|r'):format(limit.label, Fights.Clock(seconds)))
	end
end

function Line:PaintPieces(run, picked)
	for index, fight in ipairs(run.fights) do
		local piece = PoolGet(self.pieces, index, NewPiece, self.track)
		local left = self:Left(fight.from)
		piece:SetPoint('LEFT', left, 0)
		piece:SetWidth(math.max(self:Left(fight.till) - left, Scale(TICK.width)))
		piece:SetFrameLevel(self.track:GetFrameLevel() + (fight == picked and 3 or 2))
		piece.edge:SetShown(fight == picked)
		if fight.name then
			piece.fill:SetColorTexture(Color('accent'))
		else
			piece.fill:SetColorTexture(unpack(TRACK.trash))
		end
		piece.fight = fight
		piece.tip = KeySummary.FightText(run.fights, fight)
		piece:Show()
	end
	PoolHideFrom(self.pieces, #run.fights + 1)
end

function Line:PaintDeaths(run)
	local free = 0
	for index, death in ipairs(run.deaths) do
		local tick = PoolGet(self.ticks, index, NewTick, self.track)
		local left = self:Left(death.at)
		tick:SetPoint('CENTER', self.track, 'LEFT', left, 0)
		-- a wipe is one skull, not five in a pile
		tick.skull:SetShown(left >= free)
		if left >= free then free = left + Scale(TICK.skullGap) end
		tick.fight = run.fights[death.fight]
		local cause = death.by and death.by ~= '' and ' to ' .. death.by or ''
		tick.tip = ('%s died%s at %s'):format(ShortName(run, death.who), cause, Fights.Clock(death.at))
		tick:Show()
	end
	PoolHideFrom(self.ticks, #run.deaths + 1)
end

local function NewName(line)
	return Card.NewText(line, 11)
end

-- under the middle of its boss, pushed over when the one before is in the way
function Line:PaintNames(run)
	local count, taken = 0, 0
	for index, fight in ipairs(run.fights) do
		-- a wipe has the same boss in there twice
		if fight.name and NextBoss(run.fights, index) ~= fight.name then
			count = count + 1
			local name = PoolGet(self.names, count, NewName, self)
			name:SetText(fight.name)
			name:SetTextColor(Color('skinTitle'))
			local width = name:GetStringWidth()
			local middle = (self:Left(fight.from) + self:Left(fight.till)) / 2
			local left = Pixel.Snap(math.max(math.min(middle - width / 2, Scale(WIDTH) - width), taken))
			name:SetPoint('TOPLEFT', left, -Scale(NAMES.top))
			name:Show()
			taken = left + width + Scale(NAMES.gap)
		end
	end
	PoolHideFrom(self.names, count + 1)
end

function Line:PaintTab(picked)
	self.whole.text:SetTextColor(Color(picked and 'skinLabel' or 'skinTitle'))
	self.whole.line:SetShown(not picked)
end

function Line:Paint(run, picked)
	local timer = select(3, C_ChallengeMode.GetMapUIInfo(run.map))
	self.length = math.max(timer, run.seconds)
	self:PaintLimits(timer)
	self:PaintPieces(run, picked)
	self:PaintDeaths(run)
	self:PaintNames(run)
	self:PaintTab(picked)
end
