local _, BUI = ...

local CDM = BUI.CDM
local Pixel = BUI.Pixel
local Events = BUI.Events
local GlowManager = BUI.GlowManager
local FrameData = CDM.FrameData
local LibCustomGlow = LibStub('LibCustomGlow-1.0')

local GLOW_KEY = '_BUIPressHL'
local WHITE_GLOW = 'bags-glow-white'

-- a quick tap still has to show up
local SHORTEST_FLASH = 0.05
local LONGEST_HOLD = 2
local HELD_CHECK = 0.05

local MODIFIERS = { SHIFT = 1, CTRL = 2, ALT = 4 }

local MOUSE_BUTTONS = { BUTTON1 = 1, BUTTON2 = 2, BUTTON3 = 3, BUTTON4 = 4, BUTTON5 = 5 }

local MOUSE_KEYS = {
	LeftButton = 'BUTTON1',
	RightButton = 'BUTTON2',
	MiddleButton = 'BUTTON3',
	Button4 = 'BUTTON4',
	Button5 = 'BUTTON5',
}

local ATLASES = {
	pressed = 'UI-HUD-ActionBar-IconFrame-Down',
	glow = WHITE_GLOW,
	['glow-green'] = 'bags-glow-green',
	['glow-blue'] = 'bags-glow-blue',
	['glow-purple'] = 'bags-glow-purple',
	['glow-orange'] = 'bags-glow-orange',
}

local PressHighlight = {}
CDM.PressHighlight = PressHighlight

PressHighlight.OVERLAY_STYLES = {
	{ value = 'tint', text = 'Color Tint' },
	{ value = 'pressed', text = 'Pressed' },
	{ value = 'glow', text = 'Glow (White)' },
	{ value = 'glow-green', text = 'Glow (Green)' },
	{ value = 'glow-blue', text = 'Glow (Blue)' },
	{ value = 'glow-purple', text = 'Glow (Purple)' },
	{ value = 'glow-orange', text = 'Glow (Orange)' },
	{ value = 'pixel', text = 'Pixel Spin' },
	{ value = 'autocast', text = 'Autocast' },
	{ value = 'proc', text = 'Proc Swirl' },
	{ value = 'buttonglow', text = 'Action Glow' },
	{ value = 'pulse', text = 'Pulse' },
	{ value = 'explode', text = 'Explode' },
	{ value = 'strobe', text = 'Strobe' },
	{ value = 'ripple', text = 'Ripple' },
	{ value = 'glass', text = 'Glass Shine' },
}

local running = false
local showTint, showBorder = true, false
local overlayStyle = 'tint'
local tintColor = { 1, 1, 1, 0.3 }
local borderColor = { 1, 1, 1, 1 }
local styleStamp = 0

-- key, then modifiers held, then the icons it presses
local bindings = {}
local builtGeneration = -1

local lit = {}
local pressed = {}
local heldKeys = {}
local checkQueued = false
local listener

-- what we built on each icon
local iconParts = setmetatable({}, { __mode = 'k' })

local function HeldModifiers()
	return (IsShiftKeyDown() and 1 or 0) + (IsControlKeyDown() and 2 or 0) + (IsAltKeyDown() and 4 or 0)
end

local function SplitBinding(binding)
	local held = 0
	local modifier, key = binding:match('^(%u+)%-(.+)$')
	while MODIFIERS[modifier] do
		held = held + MODIFIERS[modifier]
		binding = key
		modifier, key = binding:match('^(%u+)%-(.+)$')
	end
	return binding, held
end

local function BindIcon(icon)
	for _, binding in ipairs(CDM.Keybinds.KeysForIcon(icon)) do
		local key, held = SplitBinding(binding)
		local byModifiers = GetOrCreateTableEntry(bindings, key)
		table.insert(GetOrCreateTableEntry(byModifiers, held), icon)
	end
end

local function RebuildBindings()
	wipe(bindings)
	builtGeneration = CDM.Keybinds.GetGeneration()
	for _, viewerKey in ipairs(CDM.VIEWER_KEYS) do
		if viewerKey ~= 'buffs' and CDM.IsViewerEnabled(viewerKey) then
			local icons, count = CDM.GetTrackedIcons(viewerKey)
			for index = 1, count do BindIcon(icons[index]) end
		end
	end
end

local function CreateOverlay(icon)
	local overlay = icon:CreateTexture(nil, 'OVERLAY', nil, 7)
	overlay:Hide()
	return overlay
end

local function StyleOverlay(overlay, icon)
	local atlas = ATLASES[overlayStyle]
	overlay:ClearAllPoints()
	if atlas then
		overlay:SetAtlas(atlas, false)
		overlay:SetAllPoints(icon)
	else
		overlay:SetColorTexture(1, 1, 1, 1)
		overlay:SetAllPoints(icon.Icon)
	end
	overlay:SetVertexColor(unpack(tintColor))
end

local function CreateBorder(icon)
	local border = CreateFrame('Frame', nil, icon, 'BackdropTemplate')
	border:SetFrameLevel(icon:GetFrameLevel() + 3)
	border:SetPoint('TOPLEFT', Pixel.Scale(-1), Pixel.Scale(1))
	border:SetPoint('BOTTOMRIGHT', Pixel.Scale(1), Pixel.Scale(-1))
	Pixel.ApplyBorder(border, 1)
	border:Hide()
	return border
end

local function CreateClip(icon, region)
	local clip = CreateFrame('Frame', nil, icon)
	clip:SetAllPoints(region)
	clip:SetClipsChildren(true)
	clip:SetFrameLevel(icon:GetFrameLevel() + 4)
	return clip
end

local function CreateLoop(texture)
	local loop = texture:CreateAnimationGroup()
	loop:SetLooping('REPEAT')
	return loop
end

local function AddStep(loop, kind, order, duration, smoothing, delay)
	local step = loop:CreateAnimation(kind)
	step:SetOrder(order)
	step:SetDuration(duration)
	if smoothing then step:SetSmoothing(smoothing) end
	if delay then step:SetStartDelay(delay) end
	return step
end

local function AddFade(loop, order, from, to, duration, smoothing, delay)
	local fade = AddStep(loop, 'Alpha', order, duration, smoothing, delay)
	fade:SetFromAlpha(from)
	fade:SetToAlpha(to)
end

local function CreateGlowPiece(clip, sublevel)
	local piece = clip:CreateTexture(nil, 'OVERLAY', nil, sublevel)
	piece:SetAtlas(WHITE_GLOW)
	piece:SetPoint('CENTER')
	piece:SetBlendMode('ADD')
	piece:SetAlpha(0)
	return piece
end

local function CreateGlassPiece(clip, sublevel)
	local piece = clip:CreateTexture(nil, 'OVERLAY', nil, sublevel)
	piece:SetColorTexture(1, 1, 1, 1)
	piece:SetRotation(math.rad(25))
	return piece
end

local function ColorPiece(piece, alpha)
	piece:SetVertexColor(tintColor[1], tintColor[2], tintColor[3], alpha)
end

local EFFECTS = {}

EFFECTS.pulse = {
	Create = function(_, effect)
		local loop = CreateLoop(effect.frame)
		AddFade(loop, 1, 1, 0.15, 0.4, 'IN_OUT')
		AddFade(loop, 2, 0.15, 1, 0.4, 'IN_OUT')
		effect.loops[1] = loop
	end,
}

EFFECTS.strobe = {
	Create = function(_, effect)
		local loop = CreateLoop(effect.frame)
		AddFade(loop, 1, 0, 0.7, 0.06)
		AddFade(loop, 2, 0.7, 0, 0.06)
		AddFade(loop, 3, 0, 0.7, 0.06)
		AddFade(loop, 4, 0.7, 0, 0.06)
		AddFade(loop, 5, 0, 0, 0.35)
		effect.loops[1] = loop
	end,
}

local SPARK_DIRECTIONS = { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }

local function AddSpark(clip, effect, index)
	local spark = CreateGlowPiece(clip, 7)
	local loop = CreateLoop(spark)
	effect.sparks[index] = spark
	effect.moves[index] = AddStep(loop, 'Translation', 1, 0.18, 'OUT')
	AddFade(loop, 1, 0, 1, 0.02)
	AddFade(loop, 1, 1, 0, 0.18, nil, 0.02)
	AddFade(loop, 2, 0, 0, 0.5)
	table.insert(effect.loops, loop)
end

EFFECTS.explode = {
	clipped = true,
	Create = function(clip, effect)
		effect.flash = CreateGlowPiece(clip, 6)
		local loop = CreateLoop(effect.flash)
		AddFade(loop, 1, 0, 1, 0.02)
		AddFade(loop, 2, 1, 0, 0.2, 'OUT')
		AddFade(loop, 3, 0, 0, 0.5)
		effect.loops[1] = loop

		effect.sparks, effect.moves = {}, {}
		for index = 1, #SPARK_DIRECTIONS do AddSpark(clip, effect, index) end
	end,
	Style = function(effect, width, height)
		effect.flash:SetSize(width * 1.2, height * 1.2)
		ColorPiece(effect.flash, 1)
		for index, direction in ipairs(SPARK_DIRECTIONS) do
			effect.sparks[index]:SetSize(width * 0.45, width * 0.45)
			ColorPiece(effect.sparks[index], 1)
			effect.moves[index]:SetOffset(direction[1] * width * 0.5, direction[2] * width * 0.5)
		end
	end,
}

local function AddWave(clip, effect, index)
	local wave = CreateGlowPiece(clip, 7 - index)
	local loop = CreateLoop(wave)
	local delay, alpha = (index - 1) * 0.12, 0.4 - index * 0.08
	local grow = AddStep(loop, 'Scale', 1, 0.3, 'OUT', delay)
	grow:SetScaleFrom(0.3, 0.3)
	grow:SetScaleTo(1.4, 1.4)
	AddFade(loop, 1, 0, alpha, 0.06, nil, delay)
	AddFade(loop, 1, alpha, 0, 0.24, nil, delay + 0.06)
	AddFade(loop, 2, 0, 0, 0.6 - delay)
	effect.waves[index] = wave
	effect.loops[index] = loop
end

EFFECTS.ripple = {
	clipped = true,
	Create = function(clip, effect)
		effect.waves = {}
		for index = 1, 3 do AddWave(clip, effect, index) end
	end,
	Style = function(effect, width, height)
		for _, wave in ipairs(effect.waves) do
			wave:SetSize(width, height)
			ColorPiece(wave, 1)
		end
	end,
}

local function AddShine(clip, effect, sublevel, width, alpha)
	local piece = CreateGlassPiece(clip, sublevel)
	local loop = CreateLoop(piece)
	local sweep = AddStep(loop, 'Translation', 1, 0.7, 'OUT')
	AddStep(loop, 'Translation', 2, 0.4):SetOffset(0, 0)
	table.insert(effect.shines, { piece = piece, sweep = sweep, width = width, alpha = alpha })
	table.insert(effect.loops, loop)
end

EFFECTS.glass = {
	clipped = true,
	Create = function(clip, effect)
		effect.shines = {}
		AddShine(clip, effect, 6, 0.5, 0.15)
		AddShine(clip, effect, 7, 0.12, 0.5)
	end,
	Style = function(effect, width, height)
		for _, shine in ipairs(effect.shines) do
			shine.piece:SetSize(width * shine.width, height * 3)
			ColorPiece(shine.piece, shine.alpha)
			shine.piece:ClearAllPoints()
			shine.piece:SetPoint('CENTER', effect.frame, 'CENTER', -width * 0.7, 0)
			shine.sweep:SetOffset(width * 1.4, 0)
		end
	end,
}

local procSettings = {
	color = tintColor,
	duration = 1,
	key = GLOW_KEY,
	frameLevel = CDM.GLOW_LAYER,
	startAnim = false,
}

local GLOWS = {
	pixel = function(icon)
		LibCustomGlow.PixelGlow_Start(icon, tintColor, 8, 0.25, nil, 2, 0, 0, true, GLOW_KEY, CDM.GLOW_LAYER)
	end,
	autocast = function(icon)
		LibCustomGlow.AutoCastGlow_Start(icon, tintColor, 4, 0.6, 1, 0, 0, GLOW_KEY, CDM.GLOW_LAYER)
	end,
	proc = function(icon)
		LibCustomGlow.ProcGlow_Start(icon, procSettings)
	end,
}

local function PartsOf(icon)
	return GetOrCreateTableEntry(iconParts, icon)
end

local function OverlayOf(icon)
	local parts = PartsOf(icon)
	parts.overlay = parts.overlay or CreateOverlay(icon)
	return parts.overlay
end

local function CreateEffect(icon)
	local style = EFFECTS[overlayStyle]
	local effect = { loops = {} }
	effect.frame = style.clipped and CreateClip(icon, icon.Icon) or OverlayOf(icon)
	style.Create(effect.frame, effect)
	effect.frame:Hide()
	return effect
end

local function EffectSize(icon)
	local width, height = FrameData[icon].sizeW, FrameData[icon].sizeH
	if width and height and width >= 1 and height >= 1 then return width, height end
end

local function StartEffect(icon)
	local parts, style = PartsOf(icon), EFFECTS[overlayStyle]
	parts[overlayStyle] = parts[overlayStyle] or CreateEffect(icon)
	local effect = parts[overlayStyle]

	if style.clipped then
		local width, height = EffectSize(icon)
		if not width then return end
		style.Style(effect, width, height)
	else
		StyleOverlay(effect.frame, icon)
	end
	effect.frame:Show()
	for _, loop in ipairs(effect.loops) do loop:Play() end
end

local function StopEffect(effect)
	for _, loop in ipairs(effect.loops) do loop:Stop() end
	effect.frame:Hide()
end

-- the button glow spills over the icon, so it gets a frame that cuts it off
local function StartButtonGlow(icon)
	local parts = PartsOf(icon)
	parts.buttonClip = parts.buttonClip or CreateClip(icon, icon)
	parts.buttonClip:Show()
	LibCustomGlow.ButtonGlow_Start(parts.buttonClip, tintColor, 0.1, 1)
end

local function StopButtonGlow(parts)
	if not parts.buttonClip then return end
	GlowManager.Stop(parts.buttonClip, 'button')
	parts.buttonClip:Hide()
end

local function IsAnimated()
	return EFFECTS[overlayStyle] or GLOWS[overlayStyle] or overlayStyle == 'buttonglow'
end

local function StartTint(icon)
	if EFFECTS[overlayStyle] then return StartEffect(icon) end
	if GLOWS[overlayStyle] then return GLOWS[overlayStyle](icon) end
	if overlayStyle == 'buttonglow' then return StartButtonGlow(icon) end

	local overlay, parts = OverlayOf(icon), PartsOf(icon)
	if parts.overlayStamp ~= styleStamp then
		parts.overlayStamp = styleStamp
		StyleOverlay(overlay, icon)
	end
	overlay:Show()
end

local function StopTint(icon)
	local parts = PartsOf(icon)
	if parts.overlay then parts.overlay:Hide() end
	if parts[overlayStyle] then StopEffect(parts[overlayStyle]) end
	if GLOWS[overlayStyle] then GlowManager.Stop(icon, overlayStyle, GLOW_KEY) end
	if overlayStyle == 'buttonglow' then StopButtonGlow(parts) end
end

local function ShowBorder(icon)
	local parts = PartsOf(icon)
	parts.border = parts.border or CreateBorder(icon)
	if parts.borderStamp ~= styleStamp then
		parts.borderStamp = styleStamp
		parts.border:SetBackdropBorderColor(unpack(borderColor))
	end
	parts.border:Show()
end

local function Light(icon)
	if lit[icon] then return end
	lit[icon] = true
	if showTint then StartTint(icon) end
	if showBorder then ShowBorder(icon) end
end

local function Unlight(icon)
	lit[icon] = nil
	StopTint(icon)
	local border = PartsOf(icon).border
	if border then border:Hide() end
end

function PressHighlight.ForceClear()
	for icon in pairs(lit) do Unlight(icon) end
end

local function UpdateLit()
	local held = HeldModifiers()
	wipe(pressed)
	for key in pairs(heldKeys) do
		local icons = bindings[key] and bindings[key][held]
		for _, icon in ipairs(icons or {}) do pressed[icon] = true end
	end

	for icon in pairs(lit) do
		if not pressed[icon] then Unlight(icon) end
	end
	for icon in pairs(pressed) do Light(icon) end
end

local function IsDown(key)
	local button = MOUSE_BUTTONS[key]
	return button and IsMouseButtonDown(button) or IsKeyDown(key)
end

local function ReleaseKey(key)
	heldKeys[key] = nil
	UpdateLit()
end

-- the listener only hears keys go down, so letting go has to be checked
local function CheckHeldKeys()
	checkQueued = false
	local now, released = GetTime(), false
	for key, pressedAt in pairs(heldKeys) do
		local heldFor = now - pressedAt
		if heldFor >= LONGEST_HOLD or (heldFor >= SHORTEST_FLASH and not IsDown(key)) then
			heldKeys[key] = nil
			released = true
		end
	end
	if released then UpdateLit() end
	return next(heldKeys) ~= nil
end

local function QueueHeldCheck()
	if checkQueued then return end
	checkQueued = true
	C_Timer.After(HELD_CHECK, function()
		if CheckHeldKeys() then QueueHeldCheck() end
	end)
end

local function OnPress(key)
	if not running or UnitIsDeadOrGhost('player') or GetCurrentKeyBoardFocus() then return end
	if CDM.Keybinds.GetGeneration() ~= builtGeneration then RebuildBindings() end
	if not bindings[key] then return end
	heldKeys[key] = GetTime()
	UpdateLit()
	QueueHeldCheck()
end

local function OnRelease(key)
	local pressedAt = heldKeys[key]
	if not pressedAt then return end
	local timeLeft = SHORTEST_FLASH - (GetTime() - pressedAt)
	if timeLeft <= 0 then return ReleaseKey(key) end
	C_Timer.After(timeLeft, function()
		if heldKeys[key] == pressedAt and not IsDown(key) then ReleaseKey(key) end
	end)
end

local function LetGo()
	wipe(heldKeys)
	PressHighlight.ForceClear()
end

local function CreateListener()
	listener = CreateFrame('Frame', nil, UIParent)
	listener:EnableKeyboard(true)
	listener:SetPropagateKeyboardInput(true)
	listener:SetScript('OnKeyDown', function(_, key) OnPress(key) end)
end

local function StartListening()
	if not listener then
		if InCombatLockdown() then
			Events:AfterCombat(function()
				if running then StartListening() end
			end, 'CDM.PressHL.Listener')
			return
		end
		CreateListener()
	end
	listener:Show()

	Events:Register('GLOBAL_MOUSE_DOWN', 'CDM.PressHL', function(_, button)
		if MOUSE_KEYS[button] then OnPress(MOUSE_KEYS[button]) end
	end)
	Events:Register('GLOBAL_MOUSE_UP', 'CDM.PressHL', function(_, button)
		if MOUSE_KEYS[button] then OnRelease(MOUSE_KEYS[button]) end
	end)
	Events:Register('MODIFIER_STATE_CHANGED', 'CDM.PressHL', function()
		if next(heldKeys) then UpdateLit() end
	end)
	Events:Register('PLAYER_DEAD', 'CDM.PressHL', LetGo)
end

local function StopListening()
	if listener then listener:Hide() end
	Events:UnregisterAll('CDM.PressHL')
	LetGo()
	wipe(bindings)
end

function PressHighlight.Invalidate(viewerKey)
	if viewerKey ~= 'buffs' then builtGeneration = -1 end
end

local function ReadSettings()
	local settings = BUI.GetDB().cdm.pressHighlight
	if settings.overlayStyle ~= overlayStyle then
		for icon in pairs(lit) do StopTint(icon) end
	end

	showTint, showBorder = settings.showTint, settings.showBorder
	overlayStyle = settings.overlayStyle
	-- the glows hold on to tintColor, fill it instead of swapping it
	for channel = 1, 4 do tintColor[channel] = settings.tintColor[channel] end
	borderColor = settings.borderColor
	styleStamp = styleStamp + 1

	if settings.enabled == running then return end
	running = settings.enabled
	if running then
		StartListening()
	else
		StopListening()
	end
end

function PressHighlight.Refresh()
	ReadSettings()
	CDM.Keybinds.UpdateConsumerState()
	if not running then return end

	PressHighlight.Invalidate()
	if not showTint or IsAnimated() then return end
	for icon in pairs(lit) do
		local overlay = PartsOf(icon).overlay
		if overlay then StyleOverlay(overlay, icon) end
	end
end

function PressHighlight.Initialize()
	ReadSettings()
	CDM.OnTrackedIconsChanged(PressHighlight.Invalidate)
end
