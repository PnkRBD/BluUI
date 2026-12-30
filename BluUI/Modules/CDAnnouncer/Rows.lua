local _, BUI = ...

local CDAnnouncer = BUI.CDAnnouncer
local Dragging = BUI.Dragging
local Pixel = BUI.Pixel
local TimeFormat = BUI.TimeFormat

local Rows = {}
CDAnnouncer.Rows = Rows

local SPACING = 2
local DECIMALS_BELOW = 10
-- what the unlocked anchor counts from when nothing is running
local SAMPLE_SECONDS = 12
local LOW_COLOR = { r = 1, g = 0.2, b = 0.2, a = 1 }
local BLINK = { { 1, 0.4, 0.09 }, { 0.4, 1, 0.12 }, { 1, 0.4, 0.09 }, { 0.4, 1, 0.12 } }
local PHASES = {
	countdown = { text = 'showText', icon = 'showIcon', format = 'cdDisplayFormat' },
	ready = { text = 'showTextReady', icon = 'showIconReady', format = 'readyDisplayFormat' },
}
local TEXT_SIDES = {
	right = { icon = 'LEFT', text = 'LEFT', to = 'RIGHT', x = 6, y = 0 },
	top = { icon = 'BOTTOM', text = 'BOTTOM', to = 'TOP', x = 0, y = 4, isStacked = true },
	bottom = { icon = 'TOP', text = 'TOP', to = 'BOTTOM', x = 0, y = -4, isStacked = true },
}
local GROWTH = {
	up = { stack = 'BOTTOM', row = 'BOTTOM', to = 'TOP', gap = SPACING, hint = 'TOP', hintTo = 'BOTTOM', hintGap = -2, note = 'New rows stack upward from here' },
	down = { stack = 'TOP', row = 'TOP', to = 'BOTTOM', gap = -SPACING, hint = 'BOTTOM', hintTo = 'TOP', hintGap = 2, note = 'New rows stack downward from here' },
	center = { stack = 'CENTER', row = 'TOP', to = 'BOTTOM', gap = -SPACING, hint = 'BOTTOM', hintTo = 'TOP', hintGap = 2, note = 'Rows stack out from the middle' },
}

local root, stack, shade, hint
local rows = {}
local font, outline

local function Settings() return BUI.GetDB().cdAnnouncer end

function Rows.IsPlacing()
	return Settings().showAnchor or Dragging.HasSample('cdAnnouncer')
end

local function AddFade(animation, from, to, seconds, order)
	local fade = animation:CreateAnimation('Alpha')
	fade:SetFromAlpha(from)
	fade:SetToAlpha(to)
	fade:SetDuration(seconds)
	fade:SetOrder(order)
	fade:SetSmoothing('IN_OUT')
	return fade
end

local function Pulse(region)
	local pulse = region:CreateAnimationGroup()
	pulse:SetLooping('BOUNCE')
	AddFade(pulse, 1, 0.45, 0.35, 1)
	return pulse
end

local function Blink(row)
	local blink = row:CreateAnimationGroup()
	for order, step in ipairs(BLINK) do AddFade(blink, step[1], step[2], step[3], order) end
	return blink
end

local function PopIn(row)
	local popIn = row:CreateAnimationGroup()
	AddFade(popIn, 0, 1, 0.18, 1):SetSmoothing('OUT')
	local grow = popIn:CreateAnimation('Scale')
	grow:SetScaleFrom(0.9, 0.9)
	grow:SetScaleTo(1, 1)
	grow:SetDuration(0.18)
	grow:SetSmoothing('OUT')
	return popIn
end

local Row = {}

local function BuildRow(index)
	local row = Mixin(CreateFrame('Frame', nil, root), Row)
	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.border = CreateFrame('Frame', nil, row, 'BackdropTemplate')
	Pixel.ApplyBorder(row.border, 1, 0, 0, 0, 1)
	row.border:SetPoint('TOPLEFT', row.icon, Pixel.Scale(-1), Pixel.Scale(1))
	row.border:SetPoint('BOTTOMRIGHT', row.icon, Pixel.Scale(1), Pixel.Scale(-1))
	row.text = row:CreateFontString(nil, 'OVERLAY')
	row.iconTime = row:CreateFontString(nil, 'OVERLAY')

	row.lowPulse = Pulse(row.text)
	row.readyPulse = Pulse(row)
	row.blink = Blink(row)
	row.popIn = PopIn(row)
	rows[index] = row
	return row
end

-- only runs after something changed, not on every tick
function Row:Style(entry, look)
	self.entry = entry
	self.hasIcon, self.under, self.bucket = nil, nil, nil

	local face = entry.font == BUI.C.GLOBAL_OPTION and font or BUI.GetFontByName(entry.font)
	Pixel.ApplyFont(self.text, entry.fontSize, face, outline)
	Pixel.ApplyFont(self.iconTime, entry.iconTimeSize or math.max(8, math.floor(entry.iconSize * 0.45)), face, outline)

	local size = Pixel.Scale(entry.iconSize)
	self.icon:SetSize(size, size)
	self.icon:SetTexture(look.iconID)
	self.iconTime:ClearAllPoints()
	self.iconTime:SetPoint(entry.iconTimeAnchor, self.icon, entry.iconTimeAnchor, entry.iconTimeX, entry.iconTimeY)
end

function Row:Write(entry, phase, name, remaining)
	local bucket = remaining and TimeFormat.Bucket(remaining, DECIMALS_BELOW) or 'ready'
	if self.bucket == bucket then return end
	self.bucket = bucket

	local time = remaining and TimeFormat.Format(remaining, DECIMALS_BELOW)
	self.text:SetText(CDAnnouncer.Fill(entry[phase.format], name, time))
	self.iconTime:SetText(time or '')
end

function Row:Color(color)
	self.text:SetTextColor(color.r, color.g, color.b, color.a or 1)
	self.iconTime:SetTextColor(color.r, color.g, color.b, color.a or 1)
end

function Row:ShowIcon(entry, shown)
	if self.hasIcon == shown then return end
	self.hasIcon = shown
	self.icon:SetShown(shown)
	self.border:SetShown(shown)
	self.text:ClearAllPoints()
	if not shown then return self.text:SetPoint('LEFT') end

	local side = TEXT_SIDES[entry.textAnchor]
	self.icon:ClearAllPoints()
	self.icon:SetPoint(side.icon)
	self.text:SetPoint(side.text, self.icon, side.to, Pixel.Scale(side.x), Pixel.Scale(side.y))
end

function Row:PulseLow(isLow)
	if isLow == self.lowPulse:IsPlaying() then return end
	if isLow then return self.lowPulse:Play() end
	self.lowPulse:Stop()
	self.text:SetAlpha(1)
end

function Row:Fit(entry)
	local textWidth = self.text:IsShown() and self.text:GetStringWidth() or 0
	local width, height = textWidth, entry.fontSize + 2
	if self.hasIcon then
		local size = self.icon:GetWidth()
		if TEXT_SIDES[entry.textAnchor].isStacked then
			width = math.max(textWidth, size)
			height = size + (textWidth > 0 and entry.fontSize + 6 or 0)
		else
			width = textWidth + size + 6
			height = math.max(height, size)
		end
	end
	width = math.max(width, 16)
	self:SetSize(width, height)
	return width, height
end

function Row:Place(entry, previous)
	local under = entry.useCustomPos and UIParent or previous or stack
	if self.under == under then return end
	self.under = under
	self:ClearAllPoints()
	if entry.useCustomPos then return self:SetPoint(entry.posAnchor, UIParent, entry.posAnchor, entry.posX, entry.posY) end

	local growth = GROWTH[Settings().growth]
	if previous then
		self:SetPoint(growth.row, previous, growth.to, 0, Pixel.Scale(growth.gap))
	else
		self:SetPoint(growth.row, stack)
	end
end

function Row:Appear()
	if self:IsShown() then return end
	self:Show()
	self:SetAlpha(1)
	if not self.readyPulse:IsPlaying() then self.popIn:Play() end
end

function Row:StopReady()
	self.readyPulse:Stop()
	self:SetAlpha(1)
end

function Row:StopEffects()
	self:PulseLow(false)
	self:StopReady()
	self.popIn:Stop()
	self.blink:Stop()
end

function Row:Vanish()
	self:Hide()
	self.under = nil
	self:StopEffects()
end

function Row:FlashReady(entry)
	self:PulseLow(false)
	self:SetAlpha(1)
	local flash = entry.readyMode == 'flash' and self.readyPulse or self.blink
	flash:Stop()
	flash:Play()
end

local function IsLow(entry, remaining)
	return entry.lowPhase and remaining > 0 and remaining <= entry.lowThreshold
end

-- what to show, the seconds left, and whether it just came back up
local function Phase(entry, isSample)
	local cooldown = CDAnnouncer.Cooldown(entry)
	if isSample and not cooldown.onCooldown then
		if entry.cdPhase then return PHASES.countdown, SAMPLE_SECONDS end
		return PHASES.ready
	end
	if entry.readyPhase and cooldown.readyUntil and GetTime() < cooldown.readyUntil then return PHASES.ready, nil, true end
	if cooldown.onCooldown then
		if entry.cdPhase or IsLow(entry, cooldown.remaining) then return PHASES.countdown, cooldown.remaining end
	elseif entry.readyPhase and entry.readyMode == 'persist' then
		return PHASES.ready
	end
end

-- true when there's something to show for it right now
function Row:Paint(entry, settings, isSample)
	if not entry.enabled then return end
	local skipsUnknown = settings.hideUnusable and not Rows.IsPlacing() and entry.kind ~= 'item'
	if skipsUnknown and not C_SpellBook.IsSpellKnown(CDAnnouncer.ActiveID(entry)) then return end
	local look = CDAnnouncer.Look(entry)
	if not look then return end
	local phase, remaining, isFlash = Phase(entry, isSample)
	if not phase then return end

	if self.entry ~= entry then self:Style(entry, look) end
	if remaining and self.readyPulse:IsPlaying() then self:StopReady() end
	self:Write(entry, phase, look.name, remaining)
	local isLow = remaining ~= nil and IsLow(entry, remaining)
	if isLow then
		self:Color(entry.lowColor or LOW_COLOR)
	elseif remaining then
		self:Color(entry.color or settings.cdColor)
	else
		self:Color(entry.readyColor or settings.readyColor)
	end
	self:PulseLow(isLow and entry.flashLow)

	self.text:SetShown(entry[phase.text] and not (isFlash and entry.flashScope == 'icon'))
	self:ShowIcon(entry, entry[phase.icon] and not (isFlash and entry.flashScope == 'text'))
	self.iconTime:SetShown(remaining ~= nil and entry.timeInIcon and self.hasIcon)
	return true
end

function Rows.Get(index)
	return rows[index] or BuildRow(index)
end

function Rows.Restyle()
	for _, row in ipairs(rows) do row.entry = nil end
end

function Rows.StopEffects()
	for _, row in ipairs(rows) do row:StopEffects() end
end

local function HideAll()
	for _, row in ipairs(rows) do row:Vanish() end
	root:Hide()
end

local function CheckFont(settings)
	local newFont, newOutline = BUI.GetModuleFont(settings), BUI.GetFontOutline()
	if newFont == font and newOutline == outline then return end
	font, outline = newFont, newOutline
	Rows.Restyle()
end

function Rows.Render()
	local settings = Settings()
	local isPlacing = Rows.IsPlacing()
	local isHidden = not settings.enabled or UnitIsDeadOrGhost('player')
	if isHidden and not isPlacing and not CDAnnouncer.isPreviewing then return HideAll() end

	CheckFont(settings)
	local spells = CDAnnouncer.GetSpells()
	local width, height, anchorHeight = 0, 0, nil
	local previous
	for index, entry in ipairs(spells) do
		local row = Rows.Get(index)
		if row:Paint(entry, settings, isPlacing and not anchorHeight) then
			local rowWidth, rowHeight = row:Fit(entry)
			row:Place(entry, previous)
			row:Appear()
			anchorHeight = anchorHeight or rowHeight
			if not entry.useCustomPos then
				previous = row
				width = math.max(width, rowWidth)
				height = height + rowHeight + SPACING
			end
		else
			row:Vanish()
		end
	end
	for index = #spells + 1, #rows do rows[index]:Vanish() end
	if not anchorHeight and not isPlacing then return root:Hide() end

	width = math.max(width + 8, 120)
	stack:SetSize(width, math.max(height, 20))
	root:SetSize(width, math.max(anchorHeight or 0, 20))
	root:Show()
end

local DRAG = {
	isCentered = function() return Settings().centerHorizontally end,
	onSave = function() Dragging.SaveCenterPosition(root, Settings()) end,
	onRightClick = function()
		Settings().showAnchor = false
		CDAnnouncer.Refresh()
		BUI.NotifyModuleChange('cdAnnouncer')
	end,
}

function Rows.Place()
	local settings = Settings()
	root:ClearAllPoints()
	root:SetPoint('CENTER', UIParent, 'CENTER', settings.centerHorizontally and 0 or settings.posX, settings.posY)
end

function Rows.Refresh()
	Rows.Place()
	local settings = Settings()
	local isUnlocked = settings.showAnchor and not BUI.EditMode.isOpen
	if isUnlocked then
		Dragging.EnableAnchorDrag(root, DRAG)
	else
		Dragging.DisableAnchorDrag(root)
	end
	shade:SetShown(isUnlocked)
	hint:SetShown(isUnlocked)

	local growth = GROWTH[settings.growth]
	stack:ClearAllPoints()
	stack:SetPoint(growth.stack)
	hint:ClearAllPoints()
	hint:SetPoint(growth.hint, root, growth.hintTo, 0, Pixel.Scale(growth.hintGap))
	hint:SetText('Drag to Reposition | Right-Click to Lock\n' .. growth.note)
	Rows.Restyle()
end

function Rows.SetPreviewing(isPreviewing)
	CDAnnouncer.isPreviewing = isPreviewing
	-- over the settings window while you test it
	root:SetFrameStrata(isPreviewing and 'FULLSCREEN_DIALOG' or 'MEDIUM')
end

function Rows.UpdateOpacity()
	root:SetAlpha(BUI.Visibility.GetContextualOpacity('CDAnnouncer') / 100)
end

function Rows.Build()
	if root then return end
	root = CreateFrame('Frame', 'BUI_CDAnnouncerFrame', UIParent)
	root:SetFrameStrata('MEDIUM')
	root:SetFrameLevel(10)
	root:SetClampedToScreen(true)
	root:Hide()
	stack = CreateFrame('Frame', nil, root)

	shade = root:CreateTexture(nil, 'BACKGROUND', nil, -8)
	shade:SetAllPoints()
	shade:SetColorTexture(0, 0, 0, 0.3)
	hint = root:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(hint, 10, BUI.GetGlobalFont(), 'OUTLINE')
	hint:SetJustifyH('CENTER')
end
