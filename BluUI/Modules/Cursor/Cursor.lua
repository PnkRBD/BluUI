local _, BUI = ...

local Events = BUI.Events
local Pixel = BUI.Pixel
local SafeNumber = BUI.Tools.SafeNum
local GetCursorPosition = GetCursorPosition

local MouseCursor = {}
BUI.MouseCursor = MouseCursor

local RING_TEXTURE = BUI.C.CURSOR_RING_TEXTURE
local GCD_SPELL = 61304
local RING_NAMES = { 'inner', 'main', 'outer' }
local CAST_EVENTS = {
	'UNIT_SPELLCAST_START', 'UNIT_SPELLCAST_DELAYED', 'UNIT_SPELLCAST_CHANNEL_START', 'UNIT_SPELLCAST_CHANNEL_UPDATE',
	'UNIT_SPELLCAST_STOP', 'UNIT_SPELLCAST_INTERRUPTED', 'UNIT_SPELLCAST_FAILED', 'UNIT_SPELLCAST_CHANNEL_STOP',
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

function MouseCursor.NewRing(parent)
	local ring = { kind = 'none' }

	ring.holder = CreateFrame('Frame', nil, parent)
	ring.holder:SetAllPoints()

	ring.texture = ring.holder:CreateTexture(nil, 'OVERLAY')
	ring.texture:SetTexture(RING_TEXTURE)
	ring.texture:SetPoint('CENTER')
	ring.texture:Hide()

	ring.cooldown = CreateFrame('Cooldown', nil, ring.holder)
	ring.cooldown:SetPoint('CENTER')
	ring.cooldown:SetSwipeTexture(RING_TEXTURE)
	ring.cooldown:SetReverse(true)
	ring.cooldown:SetDrawSwipe(true)
	ring.cooldown:SetDrawEdge(false)
	ring.cooldown:SetDrawBling(false)
	ring.cooldown:SetHideCountdownNumbers(true)
	ring.cooldown:SetScript('OnCooldownDone', HideWhenDone)
	ring.cooldown:Hide()

	return ring
end

function MouseCursor.StyleRing(ring, ringSettings, baseLevel)
	local diameter = Pixel.Scale(math.max(4, Settings().size + ringSettings.offset))
	local red, green, blue, alpha = ringSettings.colorR, ringSettings.colorG, ringSettings.colorB, ringSettings.alpha

	ring.holder:SetFrameLevel(baseLevel + ringSettings.zOrder)
	ring.texture:SetSize(diameter, diameter)
	ring.texture:SetVertexColor(red, green, blue, alpha)
	ring.cooldown:SetSize(diameter, diameter)
	ring.cooldown:SetSwipeColor(red, green, blue, alpha)
end

local function StyleRings()
	local ringSettings = Settings().slots
	local level = cursorFrame:GetFrameLevel()
	for _, name in ipairs(RING_NAMES) do
		MouseCursor.StyleRing(rings[name], ringSettings[name], level)
	end
end

local function ApplyRings()
	StyleRings()

	local ringSettings = Settings().slots
	for _, name in ipairs(RING_NAMES) do
		local ring, settings = rings[name], ringSettings[name]
		ring.kind = settings.enabled and settings.kind or 'none'
		ring.texture:SetShown(ring.kind == 'static' or (ring.kind == 'click' and clicking))
		ring.cooldown:Hide()
	end
end

local function AnyRing(kind)
	for _, ring in pairs(rings) do
		if ring.kind == kind then return true end
	end
	return false
end

local function ShowGCD()
	local info = C_Spell.GetSpellCooldown(GCD_SPELL)
	if not info then return end

	local start, duration = SafeNumber(info.startTime), SafeNumber(info.duration)
	if not start or not duration or start <= 0 or duration <= 0 then return end

	for _, ring in pairs(rings) do
		if ring.kind == 'gcd' then
			ring.cooldown:SetCooldown(start, duration)
			ring.cooldown:Show()
		end
	end
end

local function SyncCastRings()
	local _, _, _, startMilliseconds, endMilliseconds = UnitCastingInfo('player')
	local channeling = false
	if not startMilliseconds then
		_, _, _, startMilliseconds, endMilliseconds = UnitChannelInfo('player')
		channeling = startMilliseconds ~= nil
	end

	local casting = startMilliseconds and endMilliseconds and endMilliseconds > startMilliseconds
	for _, ring in pairs(rings) do
		if ring.kind == 'cast' and casting then
			ring.cooldown:SetCooldown(startMilliseconds / 1000, (endMilliseconds - startMilliseconds) / 1000)
			ring.cooldown:SetReverse(not channeling)
			ring.cooldown:Show()
		elseif ring.kind == 'cast' then
			ring.cooldown:Hide()
		end
	end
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
		if ring.kind == 'click' then ring.texture:SetShown(down) end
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
	cursorFrame:SetScript('OnUpdate', FollowCursor)

	ApplyRings()
	ListenForRings()
	ShowGCD()
	SyncCastRings()
end

local function Unwire()
	wired = false
	clicking = false
	cursorFrame:SetScript('OnUpdate', nil)

	for _, ring in pairs(rings) do
		ring.texture:Hide()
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
	if cursorFrame:IsShown() then return Wire() end
	cursorFrame:Show()
end

local function HideCursor()
	if not cursorFrame then return end
	if cursorFrame:IsShown() then return cursorFrame:Hide() end
	if wired then Unwire() end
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
	if cursorFrame:IsShown() then Wire() end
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
