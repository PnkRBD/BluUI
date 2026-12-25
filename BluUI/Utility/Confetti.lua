local _, BUI = ...

local Confetti = {}
BUI.Confetti = Confetti

local PIECES = 480
local BIGGEST_SCALE = 1.3
local FULL_HEIGHT = 780
local GRAVITY = 1100
local DRAG = 3
local FADE = 1
local THINNEST = 0.15
local ACCENT_SHARE = 0.2
local FULL_TURN = math.pi * 2
local SWAY = { width = 28, times = 4 }
local CANNON = { edge = 0.06, seconds = 0.35, slowest = 2200, fastest = 3400, lowest = math.rad(45), steepest = math.rad(85) }
local RAIN = { seconds = 1.2, above = 60, drift = 140, push = 220 }
local COLORS = {
	{ 1, 0.84, 0.25 }, { 0.3, 0.84, 0.52 }, { 0.94, 0.42, 0.42 },
	{ 0.35, 0.62, 1 }, { 1, 1, 1 }, { 0.95, 0.5, 0.85 },
}

local screenHost

local function Between(low, high)
	return low + math.random() * (high - low)
end

local function Animation(group, kind, seconds)
	local animation = group:CreateAnimation(kind)
	animation:SetDuration(seconds)
	return animation
end
Confetti.Animation = Animation

local function Land(layer, piece)
	piece.texture:Hide()
	piece.flip:Stop()
	layer.flying = layer.flying - 1
	if layer.flying == 0 and not layer:GetScript('OnUpdate') then layer:Hide() end
end

-- left, right, left while it comes down
local function AddSway(flight, life)
	local seconds = life / SWAY.times
	local side = math.random() < 0.5 and 1 or -1
	for turn = 1, SWAY.times do
		local drift = Animation(flight, 'Translation', seconds)
		drift:SetSmoothing('IN_OUT')
		drift:SetStartDelay((turn - 1) * seconds)
		drift:SetOffset(side * SWAY.width, 0)
		side = -side
	end
end

local function AddFlip(texture)
	local flip = texture:CreateAnimationGroup()
	flip:SetLooping('BOUNCE')
	local turn = Animation(flip, 'Scale', Between(0.16, 0.4))
	turn:SetSmoothing('IN_OUT')
	turn:SetScaleFrom(1, 1)
	turn:SetScaleTo(THINNEST, 1)
	return flip
end

-- the game does the flying. moving 600 of these from an OnUpdate ate the CPU
local function NewPiece(layer)
	local life = Between(3.4, 4.6)
	local texture = layer.sheet:CreateTexture(nil, 'OVERLAY')
	texture:SetTexture(BUI.BUILibClient.Widget.WHITE)
	texture:SetSize(Between(7, 12), Between(12, 20))
	texture:SetRotation(Between(0, FULL_TURN))

	local flight = texture:CreateAnimationGroup()
	local piece = { texture = texture, life = life, flight = flight, flip = AddFlip(texture) }
	piece.launch = Animation(flight, 'Translation', 1)
	piece.launch:SetSmoothing('OUT')
	piece.fall = Animation(flight, 'Translation', life - 1 / DRAG)
	piece.fall:SetStartDelay(1 / DRAG)
	AddSway(flight, life)
	Animation(flight, 'Rotation', life):SetRadians(Between(-6, 6) * life)
	local fade = Animation(flight, 'Alpha', FADE)
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0)
	fade:SetStartDelay(life - FADE)
	flight:SetScript('OnFinished', function() Land(layer, piece) end)
	return piece
end

local function Throw(layer, index, x, y, speedX, speedY)
	local piece = layer.pieces[index]
	if not piece then
		piece = NewPiece(layer)
		layer.pieces[index] = piece
	end

	local color = math.random() < ACCENT_SHARE and layer.accent or COLORS[math.random(#COLORS)]
	piece.texture:SetVertexColor(color[1], color[2], color[3])
	piece.texture:SetPoint('CENTER', layer, 'BOTTOMLEFT', x, y)
	piece.launch:SetOffset(speedX / DRAG, speedY / DRAG)
	piece.fall:SetOffset(0, -GRAVITY * layer.scale / DRAG * (piece.life - 1 / DRAG))
	piece.texture:Show()
	piece.flight:Play()
	piece.flip:Play()
	layer.flying = layer.flying + 1
end

local function DropFromTop(layer, index)
	local scale = layer.scale
	local x, y = Between(0, layer.width), layer.height + Between(0, RAIN.above) * scale
	Throw(layer, index, x, y, Between(-RAIN.drift, RAIN.drift) * scale, -Between(0, RAIN.push) * scale)
end

local function Shoot(layer, index, isLeft)
	local angle = Between(CANNON.lowest, CANNON.steepest)
	local speed = Between(CANNON.slowest, CANNON.fastest) * layer.scale
	local x = layer.width * (isLeft and CANNON.edge or 1 - CANNON.edge)
	Throw(layer, index, x, 0, math.cos(angle) * speed * (isLeft and 1 or -1), math.sin(angle) * speed)
end

local function DueBy(layer, seconds)
	return math.floor(layer.each * math.min(1, layer.clock / seconds))
end

-- a few per frame, building them all at once would hitch
local function ThrowMore(layer, elapsed)
	layer.clock = layer.clock + elapsed
	for number = layer.shot + 1, DueBy(layer, CANNON.seconds) do
		Shoot(layer, number * 3 - 2, true)
		Shoot(layer, number * 3 - 1, false)
		layer.shot = number
	end
	for number = layer.dropped + 1, DueBy(layer, RAIN.seconds) do
		DropFromTop(layer, number * 3)
		layer.dropped = number
	end
	if layer.dropped == layer.each then layer:SetScript('OnUpdate', nil) end
end

local function Clear(layer)
	layer:SetScript('OnUpdate', nil)
	if layer.flying > 0 then
		for _, piece in pairs(layer.pieces) do
			piece.flight:Stop()
			piece.flip:Stop()
			piece.texture:Hide()
		end
		layer.flying = 0
	end
	layer:Hide()
end

local function Layer(host)
	if host.confettiLayer then return host.confettiLayer end
	local layer = CreateFrame('Frame', nil, host)
	layer:SetAllPoints()
	layer:SetFrameLevel(math.min(host:GetFrameLevel() + 500, 10000))
	layer:SetClipsChildren(true)
	layer:EnableMouse(false)
	layer:Hide()
	layer.sheet = CreateFrame('Frame', nil, layer)
	layer.sheet:SetAllPoints()
	layer.pieces = {}
	layer.flying = 0
	-- the window can close with half of it still in the air
	layer:SetScript('OnHide', Clear)
	host.confettiLayer = layer
	return layer
end

function Confetti.Burst(host)
	local layer = Layer(host)
	local width, height = layer:GetSize()
	if width <= 0 or height <= 0 then return end

	Clear(layer)
	layer.width, layer.height = width, height
	layer.scale = math.clamp(height / FULL_HEIGHT, 1, BIGGEST_SCALE)
	layer.accent = { BUI.BUILibClient.Theme.GetAccent() }
	-- a third from the left, a third from the right, a third from the top
	layer.each = math.floor(PIECES * layer.scale / 3)
	layer.clock, layer.shot, layer.dropped = 0, 0, 0
	layer:SetScript('OnUpdate', ThrowMore)
	layer:Show()
end

function Confetti.IsOnScreen()
	return screenHost ~= nil and screenHost.confettiLayer:IsShown()
end

function Confetti.BurstOnScreen()
	if not screenHost then
		screenHost = CreateFrame('Frame', 'BUI_Confetti', UIParent)
		screenHost:SetAllPoints(UIParent)
		screenHost:SetFrameStrata('FULLSCREEN_DIALOG')
		screenHost:EnableMouse(false)
	end
	Confetti.Burst(screenHost)
end
