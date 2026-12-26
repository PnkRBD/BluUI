local _, BUI = ...

local Auras = BUI.Auras
local Events = BUI.Events
local Pixel = BUI.Pixel
local Controls = BUI.BUILibClient.Controls
local Widget = BUI.BUILibClient.Widget
local Color = BUI.ThemeColor
local Scale = Pixel.Scale
local IsSecret = BUI.Tools.IsSecretValue

local Card = {}
Auras.KeystoneCard = Card

local ROWS_KEY = 'KeystoneReminder.Rows'
local SHOWN_KEY = 'KeystoneReminder.Card'
local CAST_KEY = 'KeystoneReminder.Cast'
local SPELL_KEY = 'KeystoneReminder.Spell.'
local WIDTH = 330
local PAD = 12
local HERO_HEIGHT = 112
local ROW_HEIGHT = 27
local ROWS_PAD = 5
local LEVEL_WIDTH = 32
local BIG_LEVEL_WIDTH = 66
local SCORE_WIDTH = 40
local DUNGEON_WIDTH = 104
local COLUMN_GAP = 6
local CLOSE_SIZE = 14
local FULL_PARTY = 5
local HOVER_ALPHA = 0.1
local CAST_ALPHA = 0.45
local HERO_SHAPE = WIDTH / HERO_HEIGHT
local SCREEN_SHAPE = 16 / 9
-- the good part of a painting is usually a bit above the middle
local FOCUS = 0.4
-- the journal picture only fills this much of its file
local JOURNAL = { right = 0.7617187, top = 0, bottom = 0.65625, shape = 390 / 336 }
local DARK = { 0.031, 0.031, 0.043 }
local ROLES = {
	TANK = { name = 'Tank', atlas = 'UI-LFG-RoleIcon-Tank-Micro-Raid' },
	HEALER = { name = 'Healer', atlas = 'UI-LFG-RoleIcon-Healer-Micro-Raid' },
	DAMAGER = { name = 'DPS', atlas = 'UI-LFG-RoleIcon-DPS-Micro-Raid' },
}

local card
local fillShade, edgeShade = {}, {}
local shownRows = 0
local isWanted = false
local castDriver = CreateFrame('Frame')
local clicked, casting, castSpell
local castStart, castEnd = 0, 0

function Card.RoleLabel(role, text)
	local known = ROLES[role]
	return known and ('|A:%s:12:12|a %s'):format(known.atlas, text or known.name) or text
end

function Card.DungeonName(mapID)
	return mapID and (C_ChallengeMode.GetMapUIInfo(mapID))
end

local function BestFor(mapID)
	local timed = C_MythicPlus.GetSeasonBestForMap(mapID)
	if timed and not IsSecret(timed.level) then return timed.level end
end

local function OnEnter(button)
	if not button.mapID then return end
	button.hover:Show()
	GameTooltip:SetOwner(button, 'ANCHOR_NONE')
	GameTooltip:SetPoint('TOPRIGHT', button, 'TOPLEFT', -6, 0)
	if button.spellID then
		GameTooltip:SetSpellByID(button.spellID)
	else
		GameTooltip:AddLine(Card.DungeonName(button.mapID), 1, 1, 1)
	end
	if button.spellID and not button.known then GameTooltip:AddLine('Teleport not learned', Color('skinLabel')) end
	local best = BestFor(button.mapID)
	GameTooltip:AddLine(best and ('Your best: +%d'):format(best) or 'Not timed yet', 1, 1, 1)
	GameTooltip:Show()
end

local function OnLeave(button)
	button.hover:Hide()
	GameTooltip:Hide()
end

local function StopCast()
	if casting then
		casting.castFill:Hide()
		casting.castEdge:Hide()
	end
	casting = nil
	castDriver:Hide()
end

local function FillCast()
	-- hiding the driver can still let one last update through
	if not casting then return end

	local progress = (GetTime() - castStart) / (castEnd - castStart)
	-- the list can shuffle mid cast
	if progress >= 1 or casting.spellID ~= castSpell then return StopCast() end
	casting.castFill:SetWidth(math.max(1, (casting:GetWidth() - Pixel.PixelSize(2)) * progress))
end

-- two people can hold the same dungeon, so go by the one you clicked
local function OnCastStart(_, _, _, spellID)
	if IsSecret(spellID) or not clicked or clicked.spellID ~= spellID then return end
	local _, _, _, startTime, endTime = UnitCastingInfo('player')
	if IsSecret(startTime) or not startTime then return end
	StopCast()
	casting, castSpell = clicked, spellID
	castStart, castEnd = startTime / 1000, endTime / 1000
	local red, green, blue = Color('accent')
	casting.castFill:SetVertexColor(red, green, blue, CAST_ALPHA)
	casting.castFill:Show()
	casting.castEdge:Show()
	FillCast()
	castDriver:Show()
end

castDriver:Hide()
castDriver:SetScript('OnUpdate', FillCast)

local function AddCastFill(button)
	local edge = Pixel.PixelSize(1)
	button.castFill = button:CreateTexture(nil, 'BACKGROUND', nil, 2)
	button.castFill:SetPoint('TOPLEFT', edge, 0)
	button.castFill:SetPoint('BOTTOMLEFT', edge, 0)
	button.castFill:SetTexture(BUI.GetGlobalTexture())
	button.castFill:Hide()
	button.castEdge = button:CreateTexture(nil, 'BACKGROUND', nil, 3)
	button.castEdge:SetPoint('TOPRIGHT', button.castFill)
	button.castEdge:SetPoint('BOTTOMRIGHT', button.castFill)
	button.castEdge:SetWidth(edge)
	button.castEdge:SetColorTexture(1, 1, 1, 0.9)
	button.castEdge:Hide()
	button:SetScript('PostClick', function() clicked = button end)
end

-- buttons cover the whole card, so they hand drags and right clicks to it
local function PassToCard(button, script)
	button:SetScript(script, function(_, ...) card:GetScript(script)(card, ...) end)
end

local function CastButton(id)
	local button = CreateFrame('Button', nil, card, 'SecureActionButtonTemplate')
	button:RegisterForClicks('LeftButtonUp')
	button:RegisterForDrag('LeftButton')
	button:SetAttribute('type', 'spell')
	button:SetAttribute('useOnKeyDown', false)
	button:SetScript('OnEnter', OnEnter)
	button:SetScript('OnLeave', OnLeave)
	PassToCard(button, 'OnDragStart')
	PassToCard(button, 'OnDragStop')
	PassToCard(button, 'OnMouseUp')

	local edge = Pixel.PixelSize(1)
	button.hover = button:CreateTexture(nil, 'BORDER')
	button.hover:SetPoint('TOPLEFT', edge, 0)
	button.hover:SetPoint('BOTTOMRIGHT', -edge, 0)
	button.hover:SetColorTexture(1, 1, 1, HOVER_ALPHA)
	button.hover:Hide()
	AddCastFill(button)

	-- Dragging looks for this name
	button._keepMouseForTooltip = true

	button.combatKey = SPELL_KEY .. id
	function button.ApplySpell()
		button:SetAttribute('spell', button.known and button.spellID or nil)
	end
	return button
end

local function SetDungeon(button, dungeon, mapID)
	local spellID = dungeon and BUI.PortalManager.TeleportSpell(dungeon)
	button.mapID, button.spellID = mapID, spellID
	button.known = spellID and C_SpellBook.IsSpellInSpellBook(spellID)
	Events:AfterCombat(button.ApplySpell, button.combatKey)
end

local function NewText(parent, size, justify)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, BUI.BUILibClient.Font, '')
	text:SetJustifyH(justify or 'LEFT')
	text:SetWordWrap(false)
	return text
end

-- text on a painting stays light no matter the theme
local function HeroText(size, justify)
	local text = NewText(card.hero, size, justify)
	text:SetTextColor(1, 1, 1)
	Pixel.ShadowText(text, 1, 0.9)
	return text
end

local function BuildHero()
	local hero = CastButton('main')
	card.hero = hero
	hero:SetSize(Scale(WIDTH), Scale(HERO_HEIGHT))
	hero:SetPoint('TOP')

	local edge = Pixel.PixelSize(1)
	hero.picture = hero:CreateTexture(nil, 'BACKGROUND')
	hero.picture:SetPoint('TOPLEFT', edge, -edge)
	hero.picture:SetPoint('BOTTOMRIGHT', -edge, 0)
	local shade = hero:CreateTexture(nil, 'BACKGROUND', nil, 1)
	shade:SetPoint('TOPLEFT', edge, -Scale(HERO_HEIGHT * 0.3))
	shade:SetPoint('BOTTOMRIGHT', -edge, 0)
	shade:SetTexture(Widget.WHITE)
	local red, green, blue = unpack(DARK)
	shade:SetGradient('VERTICAL', CreateColor(red, green, blue, 0.88), CreateColor(red, green, blue, 0))

	card.level = HeroText(34, 'RIGHT')
	card.level:SetPoint('BOTTOMRIGHT', -Scale(PAD), Scale(8))
	card.owner = HeroText(11)
	card.owner:SetPoint('BOTTOMLEFT', Scale(PAD), Scale(10))
	card.name = HeroText(19)
	card.name:SetPoint('BOTTOMLEFT', card.owner, 'TOPLEFT', 0, Scale(2))
	card.name:SetWidth(Scale(WIDTH - PAD * 2 - BIG_LEVEL_WIDTH))
end

local function BuildRow(index)
	local row = CastButton(index)
	row:Hide()
	row:SetSize(Scale(WIDTH), Scale(ROW_HEIGHT))
	row:SetPoint('TOP', 0, -Scale(HERO_HEIGHT + ROWS_PAD + (index - 1) * ROW_HEIGHT))

	row.score = NewText(row, 13, 'RIGHT')
	row.score:SetPoint('RIGHT', -Scale(PAD), 0)
	row.score:SetWidth(Scale(SCORE_WIDTH))
	row.level = NewText(row, 12, 'RIGHT')
	row.level:SetPoint('RIGHT', row.score, 'LEFT', -Scale(COLUMN_GAP), 0)
	row.level:SetWidth(Scale(LEVEL_WIDTH))
	row.dungeon = NewText(row, 11)
	row.dungeon:SetPoint('RIGHT', row.level, 'LEFT', -Scale(COLUMN_GAP), 0)
	row.dungeon:SetWidth(Scale(DUNGEON_WIDTH))
	row.name = NewText(row, 13)
	row.name:SetPoint('LEFT', Scale(PAD), 0)
	row.name:SetPoint('RIGHT', row.dungeon, 'LEFT', -Scale(COLUMN_GAP), 0)
	return row
end

function Card.Build(onClose)
	if card then return card end
	card = CreateFrame('Frame', 'BUI_KeystoneReminder', UIParent)
	card:SetSize(Scale(WIDTH), Card.HeightFor(0))
	card:SetFrameStrata('HIGH')
	card.fill, card.edge = Widget.DrawSquareShape(card, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, 'BACKGROUND', 0, Pixel.PixelSize(1))
	card:EnableMouse(true)
	card:Hide()

	BuildHero()
	local close = Controls.Icon(card.hero, { preset = 'close', size = CLOSE_SIZE, idleColor = { 1, 1, 1, 0.7 }, onClick = onClose })
	close:SetPoint('TOPRIGHT', Scale(-8), Scale(-8))
	Widget.Unwrap(close)._keepMouseForTooltip = true

	card.rows = {}
	for index = 1, FULL_PARTY do card.rows[index] = BuildRow(index) end
	return card
end

local function PaintingOf(instanceMapID)
	for mapID, painting in pairs(BUI.PortalData.paintings) do
		if select(6, C_ChallengeMode.GetMapUIInfo(mapID)) == instanceMapID then return painting end
	end
	return BUI.PortalData.raidPaintings[instanceMapID]
end

-- whatever has no painting yet uses its journal picture
local function PictureFor(mapID, instanceMapID)
	local painting = BUI.PortalData.paintings[mapID]
	if mapID then instanceMapID = select(6, C_ChallengeMode.GetMapUIInfo(mapID)) end
	if instanceMapID and not painting then painting = PaintingOf(instanceMapID) end
	if painting then
		return painting.file, { right = 1, top = painting.top, bottom = painting.bottom, shape = SCREEN_SHAPE / (painting.bottom - painting.top) }
	end
	local journalID = instanceMapID and C_EncounterJournal.GetInstanceForGameMap(instanceMapID)
	if journalID then return select(5, EJ_GetInstanceInfo(journalID)), JOURNAL end
end

-- outside a key there's no Mythic+ ID, just the instance you're in
function Card.PaintPicture(picture, shape, mapID, instanceMapID)
	local file, crop = PictureFor(mapID, instanceMapID)
	picture:SetShown(file ~= nil)
	if not file then return end

	local across, down = shape / crop.shape, 1
	-- wider than the picture, so cut some height off instead
	if across > 1 then across, down = 1, 1 / across end
	local left = (1 - across) / 2 * crop.right
	local tall = crop.bottom - crop.top
	local top = crop.top + (1 - down) * FOCUS * tall
	picture:SetTexture(file)
	picture:SetTexCoord(left, left + across * crop.right, top, top + down * tall)
end

local function PlayerRole()
	local role = UnitGroupRolesAssigned('player')
	if role ~= 'NONE' then return role end
	local spec = C_SpecializationInfo.GetSpecialization()
	return spec and GetSpecializationRole(spec)
end

local function PaintShades()
	local Look, shades = BUI.Premade.Look, BUI.Premade.BESIDE
	card.fill:SetVertexColor(unpack(Look.Shade(fillShade, shades.background), 1, 4))
	card.edge:SetVertexColor(unpack(Look.Shade(edgeShade, shades.edge), 1, 4))
end

-- info has name, mapID, level, dungeon and owner
function Card.PaintKey(info)
	PaintShades()
	Card.PaintPicture(card.hero.picture, HERO_SHAPE, info.mapID)
	SetDungeon(card.hero, info.dungeon, info.mapID)
	card.name:SetText(info.name)
	card.owner:SetText(info.owner and info.owner .. ' key' or Card.RoleLabel(PlayerRole()) or '')
	card.level:SetText(info.level and '+' .. info.level or '')
end

local function PaintRow(row, member)
	local class = RAID_CLASS_COLORS[member.class]
	row.name:SetText(member.name)
	if class then
		row.name:SetTextColor(class.r, class.g, class.b)
	else
		row.name:SetTextColor(Color('skinTitle'))
	end

	local dungeon = Card.DungeonName(member.mapID)
	SetDungeon(row, dungeon, dungeon and member.mapID)
	row.dungeon:SetText(dungeon or 'No key')
	row.dungeon:SetTextColor(Color('skinTitle'))
	row.level:SetText(dungeon and '+' .. member.level or '')
	row.level:SetTextColor(Color('skinTitle'))

	local score = member.score
	row.score:SetText(score and math.round(score) or '')
	if score then row.score:SetTextColor(BUI.Tools.DungeonScoreColor(score):GetRGB()) end
end

function Card.HeightFor(rowCount)
	return Scale(HERO_HEIGHT + (rowCount > 0 and ROWS_PAD * 2 + rowCount * ROW_HEIGHT or 0))
end

local function FitRows()
	for index, row in ipairs(card.rows) do row:SetShown(index <= shownRows) end
	card:SetSize(Scale(WIDTH), Card.HeightFor(shownRows))
end

function Card.PaintMembers(members)
	shownRows = #members
	for index, member in ipairs(members) do PaintRow(card.rows[index], member) end
	Events:AfterCombat(FitRows, ROWS_KEY)
end

local function ApplyShown()
	card:SetShown(isWanted)
end

-- it has cast buttons on it, so it can't show or hide in combat
function Card.SetShown(shown)
	isWanted = shown
	if shown then
		Events:RegisterUnit('UNIT_SPELLCAST_START', 'player', CAST_KEY, OnCastStart)
		Events:RegisterUnit('UNIT_SPELLCAST_STOP', 'player', CAST_KEY, StopCast)
	else
		Events:UnregisterAll(CAST_KEY)
		StopCast()
	end
	if card then Events:AfterCombat(ApplyShown, SHOWN_KEY) end
end
