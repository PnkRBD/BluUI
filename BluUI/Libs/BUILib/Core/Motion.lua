local BUILib = LibStub('BUILib')

local Motion = {}
BUILib.Motion = Motion

local GetTime = GetTime

local SETTLED = 0.0001
local NO_OPTIONS = {}

Motion.Ease = {
	outQuad = function(progress) return progress * (2 - progress) end,
	outCubic = function(progress) return 1 - (1 - progress) ^ 3 end,
}

local properties = {}
local tweens = {}
local byTarget = {}
local thisFrame = {}

local driver = CreateFrame('Frame')
driver:Hide()

function Motion.RegisterProperty(name, get, set)
	properties[name] = { get = get, set = set }
end

Motion.RegisterProperty('alpha', function(region) return region:GetAlpha() end, function(region, value) region:SetAlpha(value) end)
Motion.RegisterProperty('width', function(region) return region:GetWidth() end, function(region, value) region:SetWidth(value) end)

Motion.RegisterProperty('x', function(frame)
	return (select(4, frame:GetPoint(1)))
end, function(frame, value)
	local point, relativeTo, relativePoint, _, y = frame:GetPoint(1)
	frame:SetPoint(point, relativeTo, relativePoint, value, y)
end)

Motion.RegisterProperty('y', function(frame)
	return (select(5, frame:GetPoint(1)))
end, function(frame, value)
	local point, relativeTo, relativePoint, x = frame:GetPoint(1)
	frame:SetPoint(point, relativeTo, relativePoint, x, value)
end)

local function Find(target, property)
	local owned = byTarget[target]
	return owned and owned[property]
end

local function Add(tween)
	table.insert(tweens, tween)
	tween.index = #tweens
	tween.active = true

	local owned = byTarget[tween.target] or {}
	byTarget[tween.target] = owned
	owned[tween.property] = tween
	driver:Show()
end

local function Remove(tween)
	tween.active = false

	-- the last one takes the free spot
	local last = table.remove(tweens)
	if last ~= tween then
		tweens[tween.index] = last
		last.index = tween.index
	end

	local owned = byTarget[tween.target]
	owned[tween.property] = nil
	if not next(owned) then byTarget[tween.target] = nil end
	if #tweens == 0 then driver:Hide() end
end

local function Settle(tween)
	Remove(tween)
	tween.set(tween.target, tween.to)
	if tween.onComplete then tween.onComplete(tween.target) end
end

local function Step(tween, now)
	local progress = (now - tween.start) / tween.duration
	if progress >= 1 then return Settle(tween) end

	local value = tween.from + (tween.to - tween.from) * tween.easing(progress)
	tween.set(tween.target, value)
	if tween.onUpdate then tween.onUpdate(tween.target, value, progress) end
end

-- goes over a copy, a callback can start or stop others halfway
driver:SetScript('OnUpdate', function()
	local now = GetTime()
	local count = #tweens
	for index = 1, count do thisFrame[index] = tweens[index] end
	for index = 1, count do
		local tween = thisFrame[index]
		thisFrame[index] = nil
		if tween.active then Step(tween, now) end
	end
end)

function Motion.To(target, property, value, duration, options)
	options = options or NO_OPTIONS
	local running = Find(target, property)
	if running then Remove(running) end

	local access = properties[property]
	local from = options.from or access.get(target)
	if duration <= 0 or math.abs(value - from) < SETTLED then
		access.set(target, value)
		if options.onComplete then options.onComplete(target) end
		return
	end

	access.set(target, from)
	Add({
		target = target,
		property = property,
		set = access.set,
		from = from,
		to = value,
		start = GetTime(),
		duration = duration,
		easing = options.easing or Motion.Ease.outQuad,
		onUpdate = options.onUpdate,
		onComplete = options.onComplete,
	})
end

function Motion.Finish(target, property)
	local tween = Find(target, property)
	if tween then Settle(tween) end
end

function Motion.Goal(target, property)
	local tween = Find(target, property)
	return tween and tween.to
end
