local _, BUI = ...

local CooldownFlash = {}
BUI.CooldownFlash = CooldownFlash

local Pixel = BUI.Pixel
local Events = BUI.Events
local Dragging = BUI.Dragging
local IsSecret = BUI.Tools.IsSecretValue
local GetSpellCooldown = C_Spell.GetSpellCooldown
local GetSpellCharges = C_Spell.GetSpellCharges

local KEY = 'CooldownFlash'
local FADE_SECONDS = 0.4
local POP_SECONDS = 0.15
local SWEEP_ALPHA = 0.8
local RING_PIXELS = 2
-- inside out
local RING_ALPHAS = { 0.7, 0.4, 0.18 }

local DEFAULTS = {
	enabled = true,
	size = 48,
	holdSeconds = 2.5,
	color = { 1, 1, 1 },
	opacity = 100,
	glow = 'both',
	showIcon = true,
	text = '',
	showText = false,
	font = BUI.C.GLOBAL_OPTION,
	textSize = 14,
	textColor = { r = 1, g = 1, b = 1, a = 1 },
	sound = 'None',
	tts = false,
	ttsText = '',
}
CooldownFlash.ENTRY_DEFAULTS = DEFAULTS

local root, scan
local watching = false
-- slots on screen by spell, the spare ones wait in the pool
local active, pool = {}, {}
-- how every spell looked last time
local seen = {}
local tracked = {}

local function Settings() return BUI.GetDB().cooldownFlash end

local function IsPlacing()
	return Settings().showAnchor or Dragging.HasSample(KEY)
end

local function ListKey()
	local specID = PlayerUtil.GetCurrentSpecID()
	return specID and 'spec:' .. specID or 'class:' .. UnitClassBase('player')
end

function CooldownFlash.GetSpells()
	local lists, key = Settings().specs, ListKey()
	lists[key] = lists[key] or {}
	return lists[key]
end

function CooldownFlash.ListLabel()
	local className = UnitClass('player')
	local specIndex = C_SpecializationInfo.GetSpecialization()
	local specName = specIndex and select(2, C_SpecializationInfo.GetSpecializationInfo(specIndex))
	return specName and specName .. ' ' .. className or className
end

local function EntryFor(spellID)
	for _, entry in ipairs(CooldownFlash.GetSpells()) do
		if entry.id == spellID then return entry end
	end
end

local function TextOrName(text, spellID)
	return text ~= '' and text or C_Spell.GetSpellName(spellID)
end

local function Fade(group, from, to, seconds)
	local fade = group:CreateAnimation('Alpha')
	fade:SetFromAlpha(from)
	fade:SetToAlpha(to)
	fade:SetDuration(seconds)
	return fade
end

local function BeamHalf(beam, side)
	local half = beam:CreateTexture(nil, 'OVERLAY')
	half:SetColorTexture(1, 1, 1)
	half:SetBlendMode('ADD')
	half:SetPoint('TOP' .. side)
	half:SetPoint('BOTTOM' .. side)
	return half
end

local function AddSweep(slot)
	slot.clip = CreateFrame('Frame', nil, slot.body)
	slot.clip:SetAllPoints()
	slot.clip:SetClipsChildren(true)
	slot.beam = CreateFrame('Frame', nil, slot.clip)
	slot.lead = BeamHalf(slot.beam, 'LEFT')
	slot.trail = BeamHalf(slot.beam, 'RIGHT')

	slot.sweep = slot.beam:CreateAnimationGroup()
	slot.sweep:SetLooping('REPEAT')
	slot.slide = slot.sweep:CreateAnimation('Translation')
	slot.slide:SetDuration(0.5)
	slot.slide:SetSmoothing('IN_OUT')
	slot.slide:SetEndDelay(1.2)
end

local function AddRings(slot)
	-- same level as the slot or the rings end up over the icon
	local level = slot:GetFrameLevel()
	slot.halo = CreateFrame('Frame', nil, slot.body)
	slot.halo:SetFrameLevel(level)
	slot.halo:SetAllPoints()
	slot.rings = {}
	for index = 1, #RING_ALPHAS do
		slot.rings[index] = CreateFrame('Frame', nil, slot.halo)
		slot.rings[index]:SetFrameLevel(level)
	end

	slot.pulse = slot.halo:CreateAnimationGroup()
	slot.pulse:SetLooping('BOUNCE')
	Fade(slot.pulse, 1, 0.35, 0.6):SetSmoothing('IN_OUT')
end

local function Fit(slot, size)
	local width = size * 0.45
	slot:SetSize(size, size)
	slot.beam:SetSize(width, size)
	slot.beam:SetPoint('CENTER', slot.clip, 'LEFT', -width / 2, 0)
	slot.lead:SetWidth(width / 2)
	slot.trail:SetWidth(width / 2)
	slot.slide:SetOffset(size + width, 0)
	for index, ring in ipairs(slot.rings) do
		local reach = Pixel.PixelSizeFor(ring, RING_PIXELS * index)
		ring:SetPoint('TOPLEFT', slot.body, -reach, reach)
		ring:SetPoint('BOTTOMRIGHT', slot.body, reach, -reach)
	end
end

local function Layout()
	local x, height = 0, 0
	for _, entry in ipairs(CooldownFlash.GetSpells()) do
		local slot = active[entry.id]
		if slot then
			local size = Pixel.Scale(entry.size)
			Fit(slot, size)
			slot:ClearAllPoints()
			slot:SetPoint('LEFT', x, 0)
			x = x + size + Pixel.Scale(6)
			height = math.max(height, size)
		end
	end

	-- keeps something to grab when nothing is up
	local least = Pixel.Scale(48)
	root:SetSize(math.max(x - Pixel.Scale(6), least), math.max(height, least))
	-- one that just left the list still has to fade out
	root:SetShown(next(active) ~= nil or IsPlacing())
end

local function Release(slot)
	slot.sweep:Stop()
	slot.pulse:Stop()
	slot.fade:Stop()
	slot.enter:Stop()
	slot:Hide()
	active[slot.spellID] = nil
	slot.spellID = nil
	table.insert(pool, slot)
	Layout()
end

local function AddFades(slot)
	slot.fade = slot:CreateAnimationGroup()
	slot.hold = Fade(slot.fade, 1, 1, 0)
	local out = Fade(slot.fade, 1, 0, FADE_SECONDS)
	out:SetOrder(2)
	out:SetSmoothing('IN')
	slot.fade:SetScript('OnFinished', function()
		if IsPlacing() then slot.enter:Play() else Release(slot) end
	end)

	slot.enter = slot:CreateAnimationGroup()
	Fade(slot.enter, 0, 1, POP_SECONDS):SetSmoothing('OUT')
	local pop = slot.enter:CreateAnimation('Scale')
	pop:SetScaleFrom(1.35, 1.35)
	pop:SetScaleTo(1, 1)
	pop:SetDuration(POP_SECONDS)
	pop:SetSmoothing('OUT')

	slot.exit = slot:CreateAnimationGroup()
	Fade(slot.exit, 1, 0, FADE_SECONDS):SetSmoothing('IN')
	slot.exit:SetScript('OnFinished', function() Release(slot) end)
end

local function NewSlot()
	local slot = CreateFrame('Frame', nil, root)
	slot.body = CreateFrame('Frame', nil, slot)
	slot.body:SetAllPoints()
	Pixel.ApplyBorder(slot.body, 1)
	slot.icon = slot.body:CreateTexture(nil, 'ARTWORK')
	slot.icon:SetAllPoints()
	slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	AddSweep(slot)
	AddRings(slot)
	slot.label = slot.body:CreateFontString(nil, 'OVERLAY')
	AddFades(slot)
	return slot
end

local function PaintSweep(slot, color, isShown)
	local red, green, blue = unpack(color)
	local clear, bright = CreateColor(red, green, blue, 0), CreateColor(red, green, blue, SWEEP_ALPHA)
	slot.lead:SetGradient('HORIZONTAL', clear, bright)
	slot.trail:SetGradient('HORIZONTAL', bright, clear)
	slot.clip:SetShown(isShown)
end

local function PaintRings(slot, color, isShown)
	local red, green, blue = unpack(color)
	for index, ring in ipairs(slot.rings) do
		Pixel.ApplyBorder(ring, RING_PIXELS, red, green, blue, RING_ALPHAS[index])
	end
	slot.halo:SetShown(isShown)
	if isShown then slot.pulse:Play() else slot.pulse:Stop() end
end

local function PaintLabel(slot, entry)
	local label, color = slot.label, entry.textColor
	Pixel.ApplyFont(label, entry.textSize, BUI.GetModuleFont(entry))
	label:SetText(TextOrName(entry.text, entry.id))
	label:SetTextColor(color.r, color.g, color.b, color.a)
	label:ClearAllPoints()
	if entry.showIcon then
		label:SetPoint('TOP', slot.body, 'BOTTOM', 0, -Pixel.Scale(4))
	else
		label:SetPoint('CENTER')
	end
	label:SetShown(entry.showText)
end

local function Paint(slot, entry)
	local showIcon, glow = entry.showIcon, entry.glow
	slot.body:SetAlpha(entry.opacity / 100)
	slot.icon:SetTexture(C_Spell.GetSpellTexture(entry.id))
	slot.icon:SetShown(showIcon)
	if showIcon then Pixel.ShowBorder(slot.body) else Pixel.HideBorder(slot.body) end
	PaintSweep(slot, entry.color, showIcon and (glow == 'both' or glow == 'sweep'))
	PaintRings(slot, entry.color, showIcon and (glow == 'both' or glow == 'ring'))
	PaintLabel(slot, entry)
end

local function Dismiss(slot)
	if slot.exit:IsPlaying() then return end
	slot.fade:Stop()
	slot.enter:Stop()
	slot.exit:Play()
end

local function DismissAll()
	for _, slot in pairs(active) do Dismiss(slot) end
end

-- no seconds means it stays, that's the preview
local function Show(entry, seconds)
	local slot = active[entry.id]
	local isNew = not slot
	if isNew then
		slot = table.remove(pool) or NewSlot()
		slot.spellID = entry.id
		active[entry.id] = slot
	end

	Paint(slot, entry)
	slot.exit:Stop()
	slot.fade:Stop()
	slot:SetAlpha(1)
	slot:Show()
	Layout()

	slot.sweep:Restart()
	if isNew or seconds then slot.enter:Restart() end
	if seconds then
		slot.hold:SetDuration(seconds)
		slot.fade:Play()
	end
end

-- the preview stays, a running flash gets to finish
local function SyncPreview()
	local isPlacing, kept = IsPlacing(), {}
	for _, entry in ipairs(CooldownFlash.GetSpells()) do
		if isPlacing and entry.enabled then
			Show(entry)
			kept[entry.id] = true
		end
	end
	for spellID, slot in pairs(active) do
		if not kept[spellID] and not slot.fade:IsPlaying() then Dismiss(slot) end
	end
end

local function Flash(entry)
	Show(entry, entry.holdSeconds)
	BUI.PlaySoundByName(entry.sound)
	if entry.tts then BUI.TTS.Speak(TextOrName(entry.ttsText, entry.id)) end
end

-- busy or not, and the charges if it has any we're allowed to see
local function ReadSpell(spellID)
	local charges = GetSpellCharges(spellID)
	if charges and charges.maxCharges > 1 and not IsSecret(charges.currentCharges) then
		return charges.currentCharges < charges.maxCharges, charges.currentCharges
	end
	local cooldown = GetSpellCooldown(spellID)
	if not cooldown then return end
	return cooldown.isActive and not cooldown.isOnGCD or scan.HasAura(spellID) == true
end

local function Check(entry, mayFlash)
	local busy, charges = ReadSpell(entry.id)
	if busy == nil then return end

	local last = seen[entry.id]
	-- charges can turn secret, then it's a different count, so start over
	if not last or (last.charges == nil) ~= (charges == nil) then
		seen[entry.id] = { busy = busy, charges = charges }
		return
	end

	local isReady
	if charges then
		isReady = charges > last.charges
	else
		isReady = last.busy and not busy
	end
	last.busy, last.charges = busy, charges
	if isReady and mayFlash then Flash(entry) end
end

local function AnyBusy()
	for _, last in pairs(seen) do
		if last.busy then return true end
	end
	return false
end

local function CheckAll(mayFlash)
	for _, entry in ipairs(CooldownFlash.GetSpells()) do
		if entry.enabled then Check(entry, mayFlash) end
	end
	-- none of our events fire when a buff drops, so keep looking until it is all ready
	BUI.Scheduler.SetUpdateEnabled(KEY, AnyBusy())
end

-- runs a frame later, it may be off by then
local CheckSoon = BUI.Dispatcher.New(function()
	if watching then CheckAll(true) end
end)

local function SyncTracked()
	wipe(tracked)
	for _, entry in ipairs(CooldownFlash.GetSpells()) do
		if entry.enabled then tracked[entry.id] = true else seen[entry.id] = nil end
	end
	scan.ScheduleRebuild()
end

local function Restart()
	wipe(seen)
	DismissAll()
	SyncTracked()
	SyncPreview()
	CheckAll(false)
end

local function StartWatching()
	watching = true
	scan = scan or BUI.BuffTracking.NewCDMScan(tracked, function()
		if watching then CheckAll(false) end
	end)
	Events:Register('SPELL_UPDATE_COOLDOWN', KEY, CheckSoon)
	Events:Register('SPELL_UPDATE_CHARGES', KEY, CheckSoon)
	Events:Register('PLAYER_ENTERING_WORLD', KEY, Restart)
	Restart()
end

local function StopWatching()
	watching = false
	Events:UnregisterAll(KEY)
	BUI.Scheduler.SetUpdateEnabled(KEY, false)
	wipe(seen)
	DismissAll()
end

function CooldownFlash.Refresh()
	local settings = Settings()
	BUI.Anchor.ApplyPosition(root, settings)
	Dragging.SetLocked(root, not settings.showAnchor)

	if settings.enabled and watching then
		SyncTracked()
	elseif settings.enabled then
		StartWatching()
	elseif watching then
		StopWatching()
	end

	SyncPreview()
	Layout()
end

function CooldownFlash.FlashNow(spellID)
	local entry = EntryFor(spellID)
	if entry then Flash(entry) end
end

function CooldownFlash.AddSpell(spellID)
	if not C_Spell.GetSpellName(spellID) or EntryFor(spellID) then return false end
	local entry = CopyTable(DEFAULTS)
	entry.id = spellID
	table.insert(CooldownFlash.GetSpells(), entry)
	CooldownFlash.Refresh()
	return true
end

function CooldownFlash.RemoveSpell(spellID)
	local entry = EntryFor(spellID)
	if not entry then return end
	tDeleteItem(CooldownFlash.GetSpells(), entry)
	seen[spellID] = nil
	if active[spellID] then Dismiss(active[spellID]) end
	CooldownFlash.Refresh()
end

function CooldownFlash.ReorderSpells(ordered)
	local spells = CooldownFlash.GetSpells()
	wipe(spells)
	tAppendAll(spells, ordered)
	Layout()
end

local function BuildRoot()
	root = CreateFrame('Frame', 'BUI_CooldownFlash', UIParent)
	root:SetFrameStrata('MEDIUM')
	root:SetSize(1, 1)
	Dragging.MakeAnchoredAlert(root, {
		settings = Settings,
		isLocked = function() return not Settings().showAnchor end,
		onRightClick = function()
			Settings().showAnchor = false
			CooldownFlash.Refresh()
			BUI.NotifyModuleChange('cooldownFlash')
		end,
	})
end

-- another spec or profile, so another list
function CooldownFlash.Reload()
	CooldownFlash.Refresh()
	if watching then Restart() end
end

Events:OnLogin(KEY, function()
	BuildRoot()
	BUI.Scheduler.RegisterUpdate(KEY, CheckSoon, 0.1, false)
	-- own key, turning the module off clears the other one
	Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'CooldownFlash.Spec', CooldownFlash.Reload)
	CooldownFlash.Refresh()
	BUI.Visibility.Register(KEY, function()
		root:SetAlpha(BUI.Visibility.GetContextualOpacity(KEY) / 100)
	end, true)
end)

BUI.Anchor.Follow(KEY, function() return Settings().enabled and root end, Settings)
