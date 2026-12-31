local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Fights = DamageMeter.Fights
local Window = DamageMeter.Window
local IsSecret = BUI.Tools.IsSecretValue

local WIDTH = { spells = 330, death = 420 }
local LINE_HEIGHT = 20
local TEXT_SIZE = 12
local INSET = 8
local BAR_HEIGHT = LINE_HEIGHT - 2
local WHITE, GREY = DamageMeter.WHITE, DamageMeter.GREY
local Write = DamageMeter.Write

-- right is how far the column ends from the right side
local COLUMNS = {
	share = { right = INSET, width = 54 },
	rate = { right = 66, width = 50 },
	amount = { right = 120, width = 56 },
}

-- look is the settings of the window you're pointing at
local panel, look
local lines = {}

local function BuildPanel()
	panel = CreateFrame('Frame', nil, UIParent)
	panel:SetFrameStrata('TOOLTIP')
	panel:SetClampedToScreen(true)
	DamageMeter.PaintBox(DamageMeter.BuildBox(panel), { 0.06, 0.06, 0.08, 0.97 }, { 0, 0, 0, 1 })
end

local function StyleLine(line, settings)
	DamageMeter.ApplyFont(line.name, TEXT_SIZE, settings)
	for column in pairs(COLUMNS) do DamageMeter.ApplyFont(line[column], TEXT_SIZE, settings) end
	-- thin lines would be lost in here, always a full bar
	DamageMeter.StyleFill(line, settings, BUI.Tools.ResolveBarTexture(settings.texture))
	line.line:SetReverseFill(settings.fillFromRight)
end

local function BuildLine(position)
	local line = CreateFrame('Frame', nil, panel)
	line:SetPoint('TOPLEFT', 0, -4 - (position - 1) * LINE_HEIGHT)
	line:SetPoint('RIGHT')
	line:SetHeight(LINE_HEIGHT)

	DamageMeter.BuildBar(line)
	line.line:SetPoint('RIGHT', -1, 0)
	line.line:SetHeight(BAR_HEIGHT)
	local words = CreateFrame('Frame', nil, line)
	words:SetAllPoints()
	words:SetFrameLevel(line.line:GetFrameLevel() + 2)

	line.icon = words:CreateTexture(nil, 'ARTWORK')
	line.icon:SetSize(BAR_HEIGHT, BAR_HEIGHT)
	line.icon:SetPoint('LEFT', 1, 0)
	line.name = words:CreateFontString(nil, 'OVERLAY')
	line.name:SetJustifyH('LEFT')
	line.name:SetWordWrap(false)
	for column, spot in pairs(COLUMNS) do
		local text = words:CreateFontString(nil, 'OVERLAY')
		text:SetPoint('RIGHT', -spot.right, 0)
		text:SetWidth(spot.width)
		text:SetWordWrap(false)
		text:SetJustifyH('RIGHT')
		line[column] = text
	end
	lines[position] = line
	StyleLine(line, look)
	return line
end

local function FillLine(position, texts, color, hasIcon)
	local line = lines[position] or BuildLine(position)
	local barLeft = hasIcon and BAR_HEIGHT + 2 or 1
	line.icon:SetShown(hasIcon)
	line.line:SetPoint('LEFT', barLeft, 0)
	line.name:ClearAllPoints()
	line.name:SetPoint('LEFT', hasIcon and barLeft + 6 or INSET, 0)
	line.name:SetPoint('RIGHT', -182, 0)
	Write(line.name, texts.name)
	line.name:SetTextColor(unpack(color))
	for column in pairs(COLUMNS) do
		Write(line[column], texts[column])
		line[column]:SetTextColor(unpack(color))
	end
	line:Show()
	return line
end

-- longest is a secret in a fight, the bar takes it anyway
local function FillBar(line, entry, longest, class)
	line.line:SetMinMaxValues(0, longest)
	line.line:SetValue(entry.totalAmount)
	DamageMeter.PaintFill(line, look, class)
	line.line:Show()
end

local function FillEntries(position, title, entries, most, kind, total, longest, class)
	local rates = kind.rates
	local share = not IsSecret(total) and '%' or ''
	local amount = rates and 'Amount' or 'Count'
	local header = FillLine(position, { name = title, amount = amount, rate = kind.rateName, share = share }, GREY, false)
	header.line:Hide()
	for index = 1, math.min(#entries, most) do
		local entry = entries[index]
		-- only targets come with a name
		local isSpell = entry.name == nil
		position = position + 1
		local line = FillLine(position, {
			name = entry.name or Fights.SpellName(entry),
			amount = Fights.Short(entry.totalAmount, look.longNumbers),
			rate = rates and Fights.PerSecond(entry.totalAmount, entry.amountPerSecond, look.longNumbers),
			share = Fights.Share(entry.totalAmount, total),
		}, WHITE, isSpell)
		if isSpell then DamageMeter.PaintEntry(line.icon, kind, entry) end
		FillBar(line, entry, longest, kind.units and entry.combatSpellDetails.unitClassFilename or class)
	end
	return position + 1
end

local function PlacePanel(window)
	local frame = window.frame
	panel:ClearAllPoints()
	if frame:GetTop() + panel:GetHeight() + 4 > UIParent:GetHeight() then
		panel:SetPoint('TOPLEFT', frame, 'BOTTOMLEFT', 0, -4)
	else
		panel:SetPoint('BOTTOMLEFT', frame, 'TOPLEFT', 0, 4)
	end
end

local function ShowPanel(window, width, position)
	for index = position, #lines do lines[index]:Hide() end
	panel:SnapSize(width, (position - 1) * LINE_HEIGHT + 8)
	PlacePanel(window)
	panel:Show()
end

local function BeforeDeath(hit, last)
	if IsSecret(hit.timestamp) then return '' end
	return ('%.1fs'):format(hit.timestamp - last.timestamp)
end

local function FillHit(position, hit, last, health, class)
	local name, picture = Fights.HitLook(hit)
	local line = FillLine(position, {
		name = name,
		amount = Fights.HitAmount(hit, look.longNumbers),
		rate = BeforeDeath(hit, last),
		share = Fights.Share(hit.currentHP, health),
	}, WHITE, true)
	DamageMeter.PaintPicture(line.icon, picture)
	-- the bar is what they had left
	line.line:SetMinMaxValues(0, health)
	line.line:SetValue(hit.currentHP)
	DamageMeter.PaintFill(line, look, class)
	line.line:Show()
end

-- reads down to the one that killed them
local function FillDeath(window, source)
	local hits, health = Fights.LastHits(source)
	if #hits == 0 then
		panel:Hide()
		return
	end

	local name = Ambiguate(source.name, 'short')
	FillLine(1, { name = name, amount = 'Hit', rate = 'Time', share = 'Health' }, GREY, false).line:Hide()
	local shown = math.min(#hits, look.hoverSpells)
	for index = shown, 1, -1 do FillHit(shown - index + 2, hits[index], hits[1], health, source.classFilename) end
	ShowPanel(window, WIDTH.death, shown + 2)
end

-- who got hit. the game gets asked once for every enemy, so that is when the mouse lands on somebody and not on every redraw
local function TargetsOf(window, span, player)
	local who = player.guid or player.name
	if window.targetsOf ~= who then window.targetsOf, window.targets = who, Fights.Targets(span, player) end
	return window.targets
end

local function Fill(window, player)
	local listed, span = window:Kind(), window:Span()
	local kindName = Fights.KINDS[listed].plain or listed
	local kind = Fights.KINDS[kindName]
	local spells, longest = Fights.Spells(kindName, span, player)
	if #spells == 0 then
		panel:Hide()
		return
	end

	local total = Fights.Total(kindName, spells)
	local position = FillEntries(1, player.name, spells, look.hoverSpells, kind, total, longest, player.class)
	-- who got hit is hidden in a fight too, and what was read before one is old after it
	if InCombatLockdown() then
		window.targetsOf = nil
	elseif kind.targets and look.hoverTargets > 0 then
		local targets = TargetsOf(window, span, player)
		if #targets > 0 then
			position = FillEntries(position, 'Targets', targets, look.hoverTargets, kind, total, targets[1].totalAmount, player.class)
		end
	end

	ShowPanel(window, WIDTH.spells, position)
end

function Window:ShowBreakdown(row)
	look = self:Settings()
	if self.player or not look.hover then return end
	self.hovered = row
	self.targetsOf = nil
	for _, line in ipairs(lines) do StyleLine(line, look) end
	self:RefreshBreakdown()
end

function Window:RefreshBreakdown()
	local row = self.hovered
	if not row then return end
	if not panel then BuildPanel() end

	local source = row:IsShown() and row.source
	if source and Fights.KINDS[self:Kind()].times then
		FillDeath(self, source)
		return
	end
	local player = source and Fights.PlayerFrom(source)
	if player then
		Fill(self, player)
	else
		panel:Hide()
	end
end

function Window:HideBreakdown()
	self.hovered = nil
	self.targetsOf, self.targets = nil, nil
	if panel then panel:Hide() end
end
