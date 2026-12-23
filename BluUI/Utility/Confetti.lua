local _, BUI = ...

local Confetti = {}
BUI.Confetti = Confetti

local PIECES = 480
local BIGGEST_SCALE = 1.3
local FULL_HEIGHT = 780
local GRAVITY = 1100
local DRAG = 3
local FADE = 1
local SWAY = 14
local THINNEST = 0.15
local OFF_SCREEN = -20
local ACCENT_SHARE = 0.2
local CANNON = { edge = 0.06, delay = 0.35, slowest = 2200, fastest = 3400, lowest = math.rad(45), steepest = math.rad(85) }
local RAIN = { delay = 1.2, above = 60, drift = 140, push = 220 }
local COLORS = {
	{ 1, 0.84, 0.25 }, { 0.3, 0.84, 0.52 }, { 0.94, 0.42, 0.42 },
	{ 0.35, 0.62, 1 }, { 1, 1, 1 }, { 0.95, 0.5, 0.85 },
}

local abs, cos, sin, max, min = math.abs, math.cos, math.sin, math.max, math.min

local screenHost

local function Between(low, high)
	return low + math.random() * (high - low)
end

local function Move(piece, elapsed, drag, fall)
	piece.speedX = piece.speedX * drag
	piece.speedY = (piece.speedY - fall) * drag
	piece.x = piece.x + piece.speedX * elapsed
	piece.y = piece.y + piece.speedY * elapsed
	piece.spin = piece.spin + piece.spinRate * elapsed
end

local function Draw(piece, layer, age, isTurning)
	local texture = piece.texture
	if isTurning then
		texture:SetWidth(piece.width * max(THINNEST, abs(cos(piece.phase + age * piece.flipRate))))
		texture:SetRotation(piece.spin)
	end
	texture:SetPoint('CENTER', layer, 'BOTTOMLEFT', piece.x + sin(piece.phase + age * 3) * SWAY * min(1, age), piece.y)
	local left = piece.life - age
	if left < FADE then texture:SetAlpha(left / FADE) end
	if piece.isShown then return end
	piece.isShown = true
	texture:Show()
end

local function Step(layer, elapsed)
	layer.clock = layer.clock + elapsed
	-- half of them turn on one frame, the other half on the next
	layer.turn = 1 - layer.turn
	local drag, fall = math.exp(-DRAG * elapsed), layer.gravity * elapsed
	local isBusy = false
	for index = 1, layer.count do
		local piece = layer.pieces[index]
		if not piece.isDone then
			local age = layer.clock - piece.delay
			if age >= piece.life or piece.y < OFF_SCREEN then
				piece.isDone = true
				piece.texture:Hide()
			else
				isBusy = true
				if age >= 0 then
					Move(piece, elapsed, drag, fall)
					Draw(piece, layer, age, index % 2 == layer.turn)
				end
			end
		end
	end
	if not isBusy then layer:Hide() end
end

local function Layer(host)
	if host.confettiLayer then return host.confettiLayer end
	local layer = CreateFrame('Frame', nil, host)
	layer:SetAllPoints()
	layer:SetFrameLevel(min(host:GetFrameLevel() + 500, 10000))
	layer:SetClipsChildren(true)
	layer:EnableMouse(false)
	layer:SetScript('OnUpdate', Step)
	layer:Hide()
	layer.pieces = {}
	host.confettiLayer = layer
	return layer
end

local function Piece(layer, index)
	local piece = layer.pieces[index]
	if piece then return piece end
	piece = { texture = layer:CreateTexture(nil, 'OVERLAY') }
	piece.texture:SetTexture(BUI.BUILibClient.Widget.WHITE)
	layer.pieces[index] = piece
	return piece
end

local function DropFromTop(piece, width, height, scale)
	piece.delay = Between(0, RAIN.delay)
	piece.x = Between(0, width)
	piece.y = height + Between(0, RAIN.above) * scale
	piece.speedX = Between(-RAIN.drift, RAIN.drift) * scale
	piece.speedY = -Between(0, RAIN.push) * scale
end

local function Shoot(piece, width, scale, isLeft)
	local angle = Between(CANNON.lowest, CANNON.steepest)
	local speed = Between(CANNON.slowest, CANNON.fastest) * scale
	piece.delay = Between(0, CANNON.delay)
	piece.x = width * (isLeft and CANNON.edge or 1 - CANNON.edge)
	piece.y = 0
	piece.speedX = cos(angle) * speed * (isLeft and 1 or -1)
	piece.speedY = sin(angle) * speed
end

local function Dress(piece, accent)
	local texture = piece.texture
	piece.isDone, piece.isShown = false, false
	piece.life = Between(3.4, 4.6)
	piece.width = Between(7, 12)
	piece.spin = Between(0, math.pi * 2)
	piece.spinRate = Between(-6, 6)
	piece.phase = Between(0, math.pi * 2)
	piece.flipRate = Between(4, 10)
	texture:Hide()
	texture:ClearAllPoints()
	texture:SetHeight(Between(12, 20))
	texture:SetAlpha(1)
	local color = math.random() < ACCENT_SHARE and accent or COLORS[math.random(#COLORS)]
	texture:SetVertexColor(color[1], color[2], color[3])
end

function Confetti.Burst(host)
	local layer = Layer(host)
	local width, height = layer:GetSize()
	if width <= 0 or height <= 0 then return end

	local scale = math.clamp(height / FULL_HEIGHT, 1, BIGGEST_SCALE)
	local accent = { BUI.BUILibClient.Theme.GetAccent() }
	layer.count = math.floor(PIECES * scale)
	for index = 1, layer.count do
		local piece = Piece(layer, index)
		-- one from the left, one from the right, one from the top
		local source = index % 3
		if source == 0 then DropFromTop(piece, width, height, scale) else Shoot(piece, width, scale, source == 1) end
		Dress(piece, accent)
	end
	for index = layer.count + 1, #layer.pieces do layer.pieces[index].texture:Hide() end

	layer.gravity = GRAVITY * scale
	layer.clock = 0
	layer.turn = 0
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
