local _, BUI = ...

local Pixel = BUI.Pixel
local Scale = Pixel.Scale
local Events = BUI.Events
local Scheduler = BUI.Scheduler
local IsSecret = BUI.Tools.IsSecretValue

local GCDHistory = { debug = false }
BUI.GCDHistory = GCDHistory

local DEBUG_PREFIX = '|cff' .. BUI.C.COLOR_BRAND .. 'GCD:|r'
local EXPIRE = 'GCDHistory_Expire'
local FADE_TIME = 0.5
-- the same spell again this fast doesn't count
local REPEAT_GAP = 0.5
-- a channel with more than this left didn't end by itself
local CUT_SHORT_MS = 500
local BOUNCE = { peak = 1.3, up = 0.08, down = 0.12 }
local RED = { 1, 0, 0, 1 }

local BLANK_ICON = 136243
local PREVIEW_ICONS = { 134400, 136048, 135735 }
local PREVIEW_CAST_ICON = 135994

local AUTO_ATTACKS = {
	[6603] = true, [75] = true, [240022] = true,
	[467718] = true, [1228085] = true, [463429] = true, [7268] = true,
}

-- parts of other spells, nobody pressed these
local HIDDEN_NAMES = { '%[DNT%]', '%(DNT%)', ' [Ee]nd$', ' [Hh]it$', ' [Aa]ura$' }

local strip, activeCast, channel
local icons, fadingIcons = {}, {}
-- newest first
local history = {}
local itemOfSpell, itemsChanged = {}, true
local enabled = false

local function Settings()
	return BUI.GetDB().gcdHistory
end

local function IsPlacing()
	return not Settings().locked or BUI.Dragging.HasSample('gcdHistory')
end

local function Log(what, spellID)
	if GCDHistory.debug then print(DEBUG_PREFIX, what, spellID, C_Spell.GetSpellName(spellID)) end
end

local function ReadItems()
	wipe(itemOfSpell)
	itemsChanged = false
	for slot = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
		local itemID = GetInventoryItemID('player', slot)
		if itemID then
			local spellID, ready = BUI.IconEngine.GetItemSpellID(itemID)
			if spellID then itemOfSpell[spellID] = itemID end
			-- not loaded yet, look again next cast
			if not ready then itemsChanged = true end
		end
	end
end

local function SpellIcon(spellID)
	if IsSecret(spellID) then return end
	if itemsChanged then ReadItems() end
	local itemID = itemOfSpell[spellID]
	return itemID and C_Item.GetItemIconByID(itemID) or C_Spell.GetSpellTexture(spellID)
end

local function IsHiddenName(name)
	for _, pattern in ipairs(HIDDEN_NAMES) do
		if name:find(pattern) then return true end
	end
end

local function HistoryIcon(spellID)
	local texture = SpellIcon(spellID)
	if not texture or texture == BLANK_ICON then return end
	local settings = Settings()
	if settings.blacklist[spellID] or settings.hideAutoAttacks and AUTO_ATTACKS[spellID] then return end
	local name = C_Spell.GetSpellName(spellID)
	if name and IsHiddenName(name) then return end
	return texture
end

local function PaintBorder(icon, color)
	Pixel.ApplyBorder(icon, Settings().borderSize, unpack(color))
end

local function StyleIcon(icon, size)
	local settings = Settings()
	local edge, zoom = Scale(settings.borderSize), settings.zoom
	icon:SetSize(Scale(size), Scale(size))
	icon.picture:SetPoint('TOPLEFT', edge, -edge)
	icon.picture:SetPoint('BOTTOMRIGHT', -edge, edge)
	icon.picture:SetTexCoord(zoom, 1 - zoom, zoom, 1 - zoom)
	PaintBorder(icon, settings.borderColor)
end

local function NewIcon()
	local icon = CreateFrame('Frame', nil, strip)
	icon.picture = icon:CreateTexture(nil, 'ARTWORK')
	return icon
end

local function NewSpellIcon(list)
	local icon = NewIcon()
	icon.cross = icon:CreateTexture(nil, 'OVERLAY')
	icon.cross:SetAllPoints(icon.picture)
	icon.cross:SetTexture('Interface\\RaidFrame\\ReadyCheck-NotReady')
	StyleIcon(icon, Settings().iconSize)
	table.insert(list, icon)
	return icon
end

local function NewHistoryIcon()
	local icon = NewSpellIcon(icons)
	icon.highlight = icon:CreateTexture(nil, 'ARTWORK', nil, 1)
	icon.highlight:SetAllPoints(icon.picture)
	icon.highlight:SetColorTexture(0, 1, 0, 0.3)
	return icon
end

local function FadeOut(icon, elapsed)
	local alpha = icon:GetAlpha() - elapsed / FADE_TIME
	if alpha > 0.01 then
		icon:SetAlpha(alpha)
	else
		icon:Hide()
	end
end

local function FreeFadingIcon()
	for _, icon in ipairs(fadingIcons) do
		if not icon:IsShown() then return icon end
	end
	local icon = NewSpellIcon(fadingIcons)
	icon:SetScript('OnUpdate', FadeOut)
	return icon
end

-- the big one sits in the middle, the rest starts beside it
local function CastRoom(settings)
	if not settings.showActiveCast then return 0 end
	local size = Scale(settings.iconSize)
	return size * settings.activeCastScale / 2 + Scale(settings.spacing) + size / 2
end

local function SlotOffset(settings, slot)
	return Pixel.Snap(CastRoom(settings) + slot * (settings.iconSize + settings.spacing))
end

-- how far it goes to the left, to the right and how tall, with every slot full
function GCDHistory.Reach()
	local settings = Settings()
	local size = Scale(settings.iconSize)
	local tall = settings.showActiveCast and math.max(size, size * settings.activeCastScale) or size
	local short, long = tall / 2, SlotOffset(settings, settings.maxIcons - 1) + size / 2
	if settings.growDirection == 'RIGHT' then return short, long, tall end
	return long, short, tall
end

-- the first slot is 0
local function PlaceIcon(icon, slot, entry)
	local settings = Settings()
	local offset = SlotOffset(settings, slot)
	icon:SetPoint('CENTER', settings.growDirection == 'RIGHT' and offset or -offset, 0)
	icon.picture:SetTexture(entry.texture)
	PaintBorder(icon, entry.failed and RED or settings.borderColor)
	icon.cross:SetShown(entry.failed)
	icon:Show()
end

local function StartFade(entry, slot)
	local icon = FreeFadingIcon()
	icon:SetAlpha(1)
	PlaceIcon(icon, slot, entry)
end

local function DrawHistory()
	for index, entry in ipairs(history) do
		local icon = icons[index] or NewHistoryIcon()
		PlaceIcon(icon, index - 1, entry)
		icon.highlight:Hide()
	end
	for index = #history + 1, #icons do icons[index]:Hide() end
end

local function StyleActiveCast()
	local settings = Settings()
	StyleIcon(activeCast, settings.iconSize * settings.activeCastScale)
	-- goes a pixel under the border
	local edge = math.max(0, Scale(settings.borderSize) - Pixel.PixelSize(1))
	activeCast.swipe:SetPoint('TOPLEFT', edge, -edge)
	activeCast.swipe:SetPoint('BOTTOMRIGHT', -edge, edge)
end

local function Bounce(icon, elapsed)
	local time = icon.bounceTime + elapsed
	icon.bounceTime = time
	if time >= BOUNCE.up + BOUNCE.down then
		icon:SetScale(1)
		icon:SetScript('OnUpdate', nil)
	elseif time < BOUNCE.up then
		icon:SetScale(math.lerp(1, BOUNCE.peak, time / BOUNCE.up))
	else
		local progress = (time - BOUNCE.up) / BOUNCE.down
		icon:SetScale(math.lerp(BOUNCE.peak, 1, progress * progress))
	end
end

local function BuildActiveCast()
	activeCast = NewIcon()
	activeCast:SetPoint('CENTER')
	activeCast:SetFrameLevel(strip:GetFrameLevel() + 5)
	activeCast:Hide()

	local swipe = CreateFrame('Cooldown', nil, activeCast, 'CooldownFrameTemplate')
	swipe:SetDrawEdge(false)
	swipe:SetDrawBling(false)
	swipe:SetHideCountdownNumbers(true)
	swipe:SetSwipeColor(0, 0, 0, 0.6)
	activeCast.swipe = swipe
	StyleActiveCast()
end

local function ShowActiveCast(spellID, startMs, endMs)
	if not startMs or not Settings().showActiveCast then return end
	local texture = SpellIcon(spellID)
	if not texture then return end
	activeCast.picture:SetTexture(texture)
	activeCast.swipe:SetReverse(channel ~= nil)
	activeCast.swipe:SetCooldown(startMs / 1000, (endMs - startMs) / 1000)
	activeCast:Show()
	activeCast.bounceTime = 0
	activeCast:SetScale(1)
	activeCast:SetScript('OnUpdate', Bounce)
end

local function Clear()
	wipe(history)
	Scheduler.SetUpdateEnabled(EXPIRE, false)
	for _, icon in ipairs(icons) do icon:Hide() end
	for _, icon in ipairs(fadingIcons) do icon:Hide() end
	activeCast:Hide()
	channel = nil
end

local function ShowPreview()
	local settings = Settings()
	Clear()
	for index = 1, settings.maxIcons do
		history[index] = { texture = PREVIEW_ICONS[(index - 1) % #PREVIEW_ICONS + 1], failed = false }
	end
	DrawHistory()
	icons[1].highlight:Show()
	activeCast.picture:SetTexture(PREVIEW_CAST_ICON)
	activeCast.swipe:Clear()
	activeCast:SetShown(settings.showActiveCast)
end

local function IsRepeat(spellID, texture, now)
	for _, entry in ipairs(history) do
		if now - entry.time >= REPEAT_GAP then return false end
		if entry.spellID == spellID or entry.texture == texture then return true end
	end
end

local function AddSpell(spellID, failed)
	local texture = HistoryIcon(spellID)
	if not texture then
		Log('hidden', spellID)
		return
	end
	local now = GetTime()
	if IsRepeat(spellID, texture, now) then
		Log('repeat', spellID)
		return
	end

	Log(failed and 'added as failed' or 'added', spellID)
	table.insert(history, 1, { spellID = spellID, texture = texture, time = now, failed = failed })
	local most = Settings().maxIcons
	while #history > most do StartFade(table.remove(history), most) end
	DrawHistory()
	Scheduler.SetUpdateEnabled(EXPIRE, true)
end

local function RemoveOld()
	local settings = Settings()
	if not settings.fadeOldIcons then return end
	local count, oldest = #history, GetTime() - settings.fadeTime
	while #history > 0 and history[#history].time <= oldest do
		local entry = table.remove(history)
		StartFade(entry, #history)
	end
	if #history < count then DrawHistory() end
	if #history == 0 then Scheduler.SetUpdateEnabled(EXPIRE, false) end
end

local CAST_EVENTS = {
	UNIT_SPELLCAST_START = function(spellID)
		local _, _, _, startMs, endMs = UnitCastingInfo('player')
		ShowActiveCast(spellID, startMs, endMs)
	end,
	UNIT_SPELLCAST_CHANNEL_START = function(spellID)
		local _, _, _, startMs, endMs = UnitChannelInfo('player')
		channel = { spellID = spellID, endMs = endMs }
		ShowActiveCast(spellID, startMs, endMs)
	end,
	-- held spells fill up like a cast, not down like a channel
	UNIT_SPELLCAST_EMPOWER_START = function(spellID)
		local _, _, _, startMs, endMs = UnitChannelInfo('player')
		ShowActiveCast(spellID, startMs, endMs)
	end,
	UNIT_SPELLCAST_EMPOWER_STOP = function()
		if not UnitChannelInfo('player') then activeCast:Hide() end
	end,
	UNIT_SPELLCAST_STOP = function()
		if not UnitCastingInfo('player') then activeCast:Hide() end
	end,
	UNIT_SPELLCAST_CHANNEL_STOP = function()
		if channel then
			-- no end time, no idea if it got cut short
			AddSpell(channel.spellID, channel.endMs ~= nil and channel.endMs - GetTime() * 1000 > CUT_SHORT_MS)
		end
		channel = nil
		if not UnitChannelInfo('player') then activeCast:Hide() end
	end,
	-- channels go in when they end
	UNIT_SPELLCAST_SUCCEEDED = function(spellID)
		if not channel then AddSpell(spellID, false) end
	end,
	UNIT_SPELLCAST_INTERRUPTED = function(spellID)
		AddSpell(spellID, true)
		activeCast:Hide()
	end,
}

local function OnCastEvent(event, _, _, spellID)
	Log(event, spellID)
	-- the preview is up
	if IsPlacing() then return end
	CAST_EVENTS[event](spellID)
end

local function PlaceStrip()
	BUI.Anchor.ApplyPosition(strip, Settings())
end

local function Build()
	strip = CreateFrame('Frame', 'BUI_GCDHistory', UIParent)
	strip:SetClampedToScreen(true)
	BUI.Dragging.MakeDraggable(strip, {
		isLocked = function() return Settings().locked or strip._isAnchored end,
		onPositionChanged = function(x, y)
			local settings = Settings()
			settings.posX, settings.posY = math.floor(x), math.floor(y)
		end,
		onRightClick = function() GCDHistory.SetLocked(true) end,
		showHint = true,
	})
	BuildActiveCast()
	Scheduler.RegisterUpdate(EXPIRE, RemoveOld, 0.2, false)
end

local function ShowStrip()
	local settings = Settings()
	PlaceStrip()
	strip:SetSize(Scale(settings.iconSize), Scale(settings.iconSize))
	if IsPlacing() then ShowPreview() else DrawHistory() end
	strip:RefreshDragState()
	strip:SetFrameStrata(settings.locked and 'MEDIUM' or 'TOOLTIP')
	strip:Show()
end

local function Enable()
	enabled = true
	if not strip then Build() end
	ShowStrip()
	itemsChanged = true
	for event in pairs(CAST_EVENTS) do Events:RegisterUnit(event, 'player', 'GCDHistory', OnCastEvent) end
	Events:Register('PLAYER_EQUIPMENT_CHANGED', 'GCDHistory', function() itemsChanged = true end)
end

local function Disable()
	enabled = false
	Events:UnregisterAll('GCDHistory')
	Clear()
	strip:Hide()
end


function GCDHistory.SetDebug(on)
	GCDHistory.debug = on
end

-- the made up icons can't stay in there with your real casts
function GCDHistory.SyncPreview()
	if not enabled then return end
	Clear()
	ShowStrip()
end

function GCDHistory.SetLocked(locked)
	Settings().locked = locked
	GCDHistory.SyncPreview()
	BUI.NotifyModuleChange('gcdHistory')
end

function GCDHistory.UpdateAppearance()
	if not enabled then return end
	local size = Settings().iconSize
	for _, icon in ipairs(icons) do StyleIcon(icon, size) end
	for _, icon in ipairs(fadingIcons) do StyleIcon(icon, size) end
	StyleActiveCast()
	ShowStrip()
end

-- already on and on again is a new profile
function GCDHistory.Toggle(on)
	if on and enabled then
		Clear()
		GCDHistory.UpdateAppearance()
	elseif on then
		Enable()
	elseif enabled then
		Disable()
	end
end

Events:OnLogin('GCDHistory', function() GCDHistory.Toggle(Settings().enabled) end, 'streamerTools')

BUI.Anchor.RegisterCallback('GCDHistory', function()
	if strip and strip:IsShown() and Settings().locked then PlaceStrip() end
end)
