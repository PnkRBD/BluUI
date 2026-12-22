local _, BUI = ...

local Auras = BUI.Auras
local Events = BUI.Events
local Pixel = BUI.Pixel
local Controls = BUI.BUILibClient.Controls
local Widget = BUI.BUILibClient.Widget
local FONT = BUI.BUILibClient.Font
local Color = BUI.ThemeColor
local Scale = Pixel.Scale

local Card = {}
Auras.KeystoneCard = Card

local ROWS_KEY = 'KeystoneReminder.Rows'
local SHOWN_KEY = 'KeystoneReminder.Card'
local PORTAL_KEY = 'KeystoneReminder.Portal.'
local WIDTH = 330
local PAD = 10
local INNER = WIDTH - PAD * 2
local TOP_HEIGHT = 28
local BOX_HEIGHT = 52
local BASE_HEIGHT = TOP_HEIGHT + BOX_HEIGHT + PAD
local GAP = 8
local PORTAL_SIZE = 36
local CLOSE_SIZE = 14
local ROW_HEIGHT = 36
local ROW_PORTAL = 30
local SCORE_WIDTH = 48
local FULL_PARTY = 5
local KEYSTONE_ICON = 'Interface\\Icons\\INV_Relics_Hourglass'
local ROLES = {
	TANK = { name = 'Tank', atlas = 'UI-LFG-RoleIcon-Tank-Micro-Raid' },
	HEALER = { name = 'Healer', atlas = 'UI-LFG-RoleIcon-Healer-Micro-Raid' },
	DAMAGER = { name = 'DPS', atlas = 'UI-LFG-RoleIcon-DPS-Micro-Raid' },
}

local card
local fillShade, edgeShade, stripeShade = {}, {}, {}
local shownRows = 0
local isWanted = false
-- who holds the key, nil when it's just a dungeon
local keyOwner

function Card.RoleLabel(role, text)
	local known = ROLES[role]
	return known and ('|A:%s:12:12|a %s'):format(known.atlas, text or known.name) or text
end

function Card.MapInfo(mapID)
	if not mapID then return end
	local name, _, _, texture = C_ChallengeMode.GetMapUIInfo(mapID)
	return name, texture
end

local function BestFor(mapID)
	local timed = C_MythicPlus.GetSeasonBestForMap(mapID)
	if timed and not BUI.Tools.IsSecretValue(timed.level) then return timed.level end
end

-- green when the key beats your best, otherwise whatever color you pass
local function LevelColor(mapID, level, normal)
	if not mapID or not level then return normal end
	local best = BestFor(mapID)
	return (not best or level > best) and 'positive' or normal
end

local function PaintEdge(portal, hovered)
	if hovered then
		local red, green, blue = Color('accent')
		portal:SetBackdropBorderColor(red, green, blue, 1)
	elseif portal.isEmpty then
		local red, green, blue = Color('skinLabel')
		portal:SetBackdropBorderColor(red, green, blue, 0.35)
	else
		portal:SetBackdropBorderColor(0, 0, 0, 1)
	end
end

local function ShowTooltip(portal)
	if not portal.spellID and not portal.mapID then return end
	GameTooltip:SetOwner(portal, 'ANCHOR_TOP')
	if portal.spellID then
		GameTooltip:SetSpellByID(portal.spellID)
	else
		GameTooltip:AddLine(Card.MapInfo(portal.mapID) or '', 1, 1, 1)
	end
	if portal.mapID then
		local best = BestFor(portal.mapID)
		GameTooltip:AddLine(best and ('Your best: +%d'):format(best) or 'Not timed yet', 1, 1, 1)
	end
	GameTooltip:Show()
end

local function OnEnter(button)
	local portal = button.portal
	if portal.isEmpty then return end
	PaintEdge(portal, true)
	if button.hover then button.hover:Show() end
	ShowTooltip(portal)
end

local function OnLeave(button)
	PaintEdge(button.portal, false)
	if button.hover then button.hover:Hide() end
	GameTooltip:Hide()
end

-- the button that casts is the whole row, or the picture itself on the big one
local function SetUpPortal(portal, button, id, size, countdownSize)
	portal:SetSize(Scale(size), Scale(size))
	Pixel.SetTemplate(portal, 0, 0, 0, 1, 0, 0, 0, 1, 1)
	button.portal = portal
	button:RegisterForClicks('LeftButtonUp')
	button:SetAttribute('type', 'spell')
	button:SetAttribute('useOnKeyDown', false)
	button:SetScript('OnEnter', OnEnter)
	button:SetScript('OnLeave', OnLeave)
	-- Dragging looks for this name
	button._keepMouseForTooltip = true

	portal.combatKey = PORTAL_KEY .. id
	function portal.ApplySpell()
		button:SetAttribute('spell', portal.known and portal.spellID or nil)
	end

	local inset = Pixel.PixelSize(1)
	portal.icon = portal:CreateTexture(nil, 'ARTWORK')
	portal.icon:SetPoint('TOPLEFT', inset, -inset)
	portal.icon:SetPoint('BOTTOMRIGHT', -inset, inset)
	portal.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	portal.cooldown = CreateFrame('Cooldown', nil, portal, 'CooldownFrameTemplate')
	portal.cooldown:SetAllPoints(portal.icon)
	portal.cooldown:SetDrawEdge(false)
	portal.cooldown:SetHideCountdownNumbers(false)
	portal.countdown = portal.cooldown:GetCountdownFontString()
	Pixel.ApplyFont(portal.countdown, countdownSize, FONT, 'OUTLINE')
	portal.countdown:ClearAllPoints()
end

local function NewText(parent, size, font, justify)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, font or FONT, '')
	text:SetJustifyH(justify or 'LEFT')
	text:SetWordWrap(false)
	return text
end

-- two lines that meet halfway up the portal
local function AddLines(parent, portal, width, gap, nameSize, detailSize, topOffset)
	local name = NewText(parent, nameSize)
	name:SetPoint('BOTTOMLEFT', portal, 'RIGHT', Scale(gap), Scale(1))
	name:SetWidth(Scale(width))
	local detail = NewText(parent, detailSize, BUI.ThemeFontPath('body'))
	detail:SetPoint('TOPLEFT', portal, 'RIGHT', Scale(gap), -Scale(topOffset))
	detail:SetWidth(Scale(width))
	return name, detail
end

local function BuildBox()
	local box = CreateFrame('Frame', nil, card)
	box:SetSize(Scale(INNER), Scale(BOX_HEIGHT))
	box:SetPoint('TOPLEFT', Scale(PAD), -Scale(TOP_HEIGHT))
	card.box = box

	card.portal = CreateFrame('Button', nil, box, 'SecureActionButtonTemplate, BackdropTemplate')
	SetUpPortal(card.portal, card.portal, 'main', PORTAL_SIZE, 13)
	card.portal:SetPoint('LEFT', Scale(GAP), 0)
	card.portal.countdown:SetPoint('TOP', 0, Scale(-3))

	local Premade = BUI.Premade
	local step = Premade.ROW.slot + Premade.ROW.slotGap
	card.slots = {}
	for index, role in ipairs(Premade.SLOT_ROLES) do
		card.slots[index] = Premade.CreateSlot(box, role)
		card.slots[index]:SetPoint('RIGHT', -Scale(GAP + (FULL_PARTY - index) * step), 0)
	end
	card.name, card.meta = AddLines(box, card.portal, INNER - GAP * 3 - PORTAL_SIZE - FULL_PARTY * step, GAP, 13, 11, 2)
end

local function BuildRow(index)
	local row = CreateFrame('Button', nil, card, 'SecureActionButtonTemplate')
	row:Hide()
	row:SetSize(Scale(INNER), Scale(ROW_HEIGHT))
	row:SetPoint('TOPLEFT', card, 'TOPLEFT', Scale(PAD), -Scale(TOP_HEIGHT + BOX_HEIGHT + GAP + (index - 1) * ROW_HEIGHT))
	row.stripe = row:CreateTexture(nil, 'BACKGROUND', nil, -1)
	row.stripe:SetAllPoints()
	row.stripe:SetTexture(Widget.WHITE)
	row.hover = row:CreateTexture(nil, 'BACKGROUND')
	row.hover:SetAllPoints()
	row.hover:SetTexture(Widget.WHITE)
	row.hover:Hide()

	local portal = CreateFrame('Frame', nil, row, 'BackdropTemplate')
	SetUpPortal(portal, row, index, ROW_PORTAL, 10)
	portal:SetPoint('LEFT', Scale(GAP), 0)
	portal.countdown:SetPoint('CENTER')

	-- has to sit above the cooldown swipe
	local overlay = CreateFrame('Frame', nil, portal)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(portal.cooldown:GetFrameLevel() + 1)
	portal.level = overlay:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(portal.level, 10, FONT, 'OUTLINE')
	portal.level:SetPoint('BOTTOMRIGHT', Scale(-1), Scale(1))
	portal.short = overlay:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(portal.short, 9, FONT, 'OUTLINE')
	portal.short:SetPoint('TOPLEFT', Scale(1), Scale(-1))

	row.name, row.dungeon = AddLines(row, portal, INNER - GAP * 4 - ROW_PORTAL - SCORE_WIDTH, GAP, 12, 10, 1)
	row.score = NewText(row, 12, nil, 'RIGHT')
	row.score:SetPoint('BOTTOMRIGHT', row, 'RIGHT', -Scale(GAP), Scale(1))
	row.best = NewText(row, 11, BUI.ThemeFontPath('body'), 'RIGHT')
	row.best:SetPoint('TOPRIGHT', row, 'RIGHT', -Scale(GAP), -Scale(1))
	return row
end

function Card.Build(onClose)
	if card then return card end
	card = CreateFrame('Frame', 'BUI_KeystoneReminder', UIParent)
	card:SetSize(Scale(WIDTH), Scale(BASE_HEIGHT))
	card:SetFrameStrata('HIGH')
	card.fill, card.edge = Widget.DrawSquareShape(card, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, 'BACKGROUND', 0, Pixel.PixelSize(1))
	card:EnableMouse(true)
	card:Hide()

	local close = Controls.Icon(card, { preset = 'close', size = CLOSE_SIZE, onClick = onClose })
	close:SetPoint('TOPRIGHT', Scale(-8), Scale(-8))
	Widget.Unwrap(close)._keepMouseForTooltip = true
	card.status = NewText(card, 10, BUI.ThemeFontPath('body'))
	card.status:SetPoint('TOPLEFT', Scale(PAD), -Scale(PAD))
	card.status:SetWidth(Scale(INNER - CLOSE_SIZE - 6))

	BuildBox()
	card.rows = {}
	for index = 1, FULL_PARTY do card.rows[index] = BuildRow(index) end
	return card
end

local function PaintCooldown(portal)
	local info = portal.known and C_Spell.GetSpellCooldown(portal.spellID)
	if not info then return end
	local isCooling = info.isActive and not info.isOnGCD
	if isCooling == portal.isCooling then return end
	portal.isCooling = isCooling
	if isCooling then
		portal.cooldown:SetCooldownFromDurationObject(C_Spell.GetSpellCooldownDuration(portal.spellID))
	else
		portal.cooldown:Clear()
	end
	return true
end

local function SetPortal(portal, dungeon, texture, mapID)
	local spellID = dungeon and BUI.PortalManager.TeleportSpell(dungeon) or nil
	portal.spellID, portal.mapID = spellID, mapID
	portal.known = spellID ~= nil and C_SpellBook.IsSpellInSpellBook(spellID)
	portal.icon:SetTexture(spellID and C_Spell.GetSpellTexture(spellID) or texture or KEYSTONE_ICON)
	portal.icon:SetDesaturated(spellID ~= nil and not portal.known)
	portal.cooldown:Clear()
	portal.isCooling = false
	PaintCooldown(portal)
	PaintEdge(portal, not portal.isEmpty and portal:IsMouseOver())
	Events:AfterCombat(portal.ApplySpell, portal.combatKey)
end

local function PlayerRole()
	local role = UnitGroupRolesAssigned('player')
	if role ~= 'NONE' then return role end
	local spec = C_SpecializationInfo.GetSpecialization()
	return spec and GetSpecializationRole(spec)
end

local function PaintMeta()
	if keyOwner then return card.meta:SetText(("%s's key"):format(keyOwner)) end
	local portal = card.portal
	local status
	if portal.spellID then
		status = not portal.known and 'Teleport not learned' or portal.isCooling and 'Teleport on cooldown' or 'Click to teleport'
	end
	local role = Card.RoleLabel(PlayerRole())
	card.meta:SetText(role and status and role .. '  ·  ' .. status or role or status or '')
end

local function PaintShades()
	local Skin, Look, shades = BUI.Skinning, BUI.Premade.Look, BUI.Premade.BESIDE
	card.fill:SetVertexColor(unpack(Look.Shade(fillShade, shades.background), 1, 4))
	card.edge:SetVertexColor(unpack(Look.Shade(edgeShade, shades.edge), 1, 4))
	Look.Shade(stripeShade, shades.stripe)
	Skin.ApplyBackdrop(card.box, Skin.PALETTE.card, Skin.PALETTE.edge)
	card.name:SetTextColor(Color('skinTitle'))
	card.meta:SetTextColor(Color('skinLabel'))
end

-- info has name, mapID, level, dungeon, texture and owner
function Card.PaintKey(info)
	keyOwner = info.owner
	PaintShades()
	SetPortal(card.portal, info.dungeon, info.texture, info.mapID)
	local name = info.name
	if info.level then
		local color = CreateColor(Color(LevelColor(info.mapID, info.level, 'accent')))
		name = name .. ' ' .. color:WrapTextInColorCode('+' .. info.level)
	end
	card.name:SetText(name)
	PaintMeta()
end

function Card.PaintStatus(text, color)
	card.status:SetText('MYTHIC+  ·  ' .. text)
	card.status:SetTextColor(Color(color))
end

-- everyone goes in the slot for their role, leftovers fill the holes
local function PaintSlots(members)
	local left, picked = CopyTable(members, true), {}
	for index, role in ipairs(BUI.Premade.SLOT_ROLES) do
		local spot = FindInTableIf(left, function(member) return member.role == role end)
		picked[index] = spot and table.remove(left, spot)
	end
	for index, slot in ipairs(card.slots) do
		local member = picked[index] or table.remove(left, 1)
		BUI.Premade.PaintSlot(slot, member and member.class)
	end
end

local function PaintPortal(portal, member)
	local dungeon, texture = Card.MapInfo(member.mapID)
	portal.isEmpty = not dungeon
	SetPortal(portal, dungeon, texture, member.mapID)
	portal.icon:SetAlpha(dungeon and 1 or 0)
	portal:SetBackdropColor(0, 0, 0, dungeon and 1 or 0)
	portal.short:SetText(dungeon and BUI.PortalManager.ShortName(dungeon) or '')
	portal.level:SetText(dungeon and member.level and '+' .. member.level or '')
	portal.level:SetTextColor(Color(LevelColor(member.mapID, member.level, 'skinTitle')))
	return dungeon
end

local function PaintRow(row, member, isStriped)
	local class = RAID_CLASS_COLORS[member.class]
	row.name:SetText(member.name)
	if class then
		row.name:SetTextColor(class.r, class.g, class.b)
	else
		row.name:SetTextColor(Color('skinTitle'))
	end
	row.dungeon:SetText(PaintPortal(row.portal, member) or 'No key')
	row.dungeon:SetTextColor(Color('skinLabel'))

	local score = member.score
	row.score:SetText(score and math.round(score) or '-')
	if score then
		row.score:SetTextColor(BUI.Tools.DungeonScoreColor(score):GetRGB())
	else
		row.score:SetTextColor(Color('skinLabel'))
	end
	row.best:SetText(member.best and member.best .. ('+'):rep(member.stars) or '-')
	row.best:SetTextColor(Color(member.best and 'skinTitle' or 'skinLabel'))

	local red, green, blue = Color('skinTitle')
	row.hover:SetVertexColor(red, green, blue, 0.07)
	red, green, blue = unpack(stripeShade)
	row.stripe:SetVertexColor(red, green, blue, isStriped and stripeShade[4] or 0)
end

function Card.HeightFor(rowCount)
	return Scale(BASE_HEIGHT + (rowCount > 0 and GAP + rowCount * ROW_HEIGHT or 0))
end

local function FitRows()
	for index, row in ipairs(card.rows) do row:SetShown(index <= shownRows) end
	card:SetSize(Scale(WIDTH), Card.HeightFor(shownRows))
end

function Card.PaintMembers(members, withRows)
	PaintSlots(members)
	shownRows = withRows and #members or 0
	for index = 1, shownRows do PaintRow(card.rows[index], members[index], index % 2 == 1) end
	Events:AfterCombat(FitRows, ROWS_KEY)
end

function Card.PaintCooldowns()
	if PaintCooldown(card.portal) then PaintMeta() end
	for _, row in ipairs(card.rows) do
		if row:IsShown() then PaintCooldown(row.portal) end
	end
end

local function ApplyShown()
	card:SetShown(isWanted)
end

-- it has cast buttons on it, so it can't show or hide in combat
function Card.SetShown(shown)
	isWanted = shown
	if card then Events:AfterCombat(ApplyShown, SHOWN_KEY) end
end
