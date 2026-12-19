local _, BUI = ...
local IsSecret = BUI.Tools.IsSecretValue
local Pixel = BUI.Pixel

local BUILib = BluUI.BUILibClient
local Widget = BUILib.Widget
local Controls = BUILib.Controls
local FONT = BUILib.Font

local KeystoneReminder = {}
BUI.Auras.KeystoneReminder = KeystoneReminder

local FRAME_NAME = 'BUI_KeystoneReminder'
local EVENT_KEY = 'KeystoneReminder'
local COOLDOWN_KEY = 'KeystoneReminder.Cooldown'
local CARD_KEY = 'KeystoneReminder.Card'
local ROWS_KEY = 'KeystoneReminder.Rows'
local PLACE_KEY = 'KeystoneReminder.Place'
local PORTAL_KEY = 'KeystoneReminder.Portal.'
local WIDTH = 330
local PAD = 10
local TOP_HEIGHT = 28
local BOX_HEIGHT = 52
local BOX_PAD = 8
local BOX_GAP = 8
local PORTAL_SIZE = 36
local ROW_HEIGHT = 36
local ROW_PORTAL = 30
local ROW_SHORT_SIZE = 9
local ROW_PAD = 8
local ROW_GAP = 8
local SCORE_WIDTH = 48
local ROW_HOVER_ALPHA = 0.07
local WINDOW_FILL, FRAME_EDGE, STRIPE_FILL = {}, {}, {}
local KICKER_SIZE = 10
local HEADER_SIZE = 13
local META_SIZE = 11
local NAME_SIZE = 12
local LINE_SIZE = 10
local BEST_SIZE = 11
local LINE_GAP = 2
local BASE_HEIGHT = TOP_HEIGHT + BOX_HEIGHT + PAD
local TEST_PARTY = {
    { name = 'Brickwall', class = 'WARRIOR', role = 'TANK', level = 15, score = 3437, best = 17, stars = 1 },
    { name = 'Lightmender', class = 'PRIEST', role = 'HEALER', level = 14, score = 3576, best = 18, stars = 1 },
    { name = 'Pyrobelle', class = 'MAGE', role = 'DAMAGER', level = 12, score = 3211, best = 13, stars = 2 },
    { name = 'Shadowfang', class = 'ROGUE', role = 'DAMAGER', score = 3460, best = 16, stars = 1 },
}
local LEVEL_SIZE = 13
local ROW_LEVEL_SIZE = 10
local PREVIEW_LEVEL = 12
local PREVIEW_SCORE = 3400
local PREVIEW_SCORE_STEP = 120
local FULL_PARTY = 5
local PREVIEW_SIZE = 3
local PREVIEW_CLASSES = { 'WARRIOR', 'PRIEST', 'MAGE' }
local LEAVE_SETTLE = 1
local KEYS_SETTLE = 3
local KEYS_RETRIES = 3
local ROSTER_SETTLE = 2
local ROSTER_LATE = 8
local FILLING_TEXT = 'MYTHIC+  ·  FILLING %d/%d'
local PARTY_TEXT = 'MYTHIC+  ·  PARTY %d/%d'
local FULL_TEXT = 'MYTHIC+  ·  GROUP FULL'
local COMPLETE_TEXT = 'MYTHIC+  ·  KEY COMPLETE'
local NO_KEY_NAME = 'No key yet'
local NO_KEY_TEXT = 'No key'
local OWNER_TEXT = "%s's key"
local PARTY_ACTIVITY = 'party'
local CLOSE_SIZE = 14
local SOLID = { 1, 1, 1, 1 }
local EMPTY = {}
local ROLE_MARKUP = '|A:%s:12:12|a '
local ROLE_ATLAS = {
    TANK    = 'UI-LFG-RoleIcon-Tank-Micro-Raid',
    HEALER  = 'UI-LFG-RoleIcon-Healer-Micro-Raid',
    DAMAGER = 'UI-LFG-RoleIcon-DPS-Micro-Raid',
}
local ROLE_NAMES = { TANK = 'Tank', HEALER = 'Healer', DAMAGER = 'DPS' }
local UPGRADE_MARK = '+'
local THREE_STARS, TWO_STARS = 0.6, 0.8
local NO_VALUE = '-'
local BEST_TEXT = 'Your best: +%d'
local NO_BEST_TEXT = 'Not timed yet'
local OPEN_EDGE_ALPHA = 0.35
local KEYSTONE_ICON = 'Interface\\Icons\\INV_Relics_Hourglass'
local READY_TEXT = 'Click to teleport'
local COOLDOWN_TEXT = 'Teleport on cooldown'
local UNLEARNED_TEXT = 'Teleport not learned'
local PartyKeys = BUI.PartyKeys

local card, current, group, dismissed, keyDone
local ShowParty

local function GetDB() return BUI.GetDB().keystoneReminder end

local function Place()
    BUI.Anchor.ApplyPosition(card, GetDB())
end

local function Apply()
    BUI.Events:AfterCombat(Place, PLACE_KEY)
end

local function PlayerRole()
    local role = UnitGroupRolesAssigned('player')
    if role == 'NONE' then
        local spec = C_SpecializationInfo.GetSpecialization()
        role = spec and GetSpecializationRole(spec)
    end
    return role
end

local FindDungeon = BUI.Tools.ChallengeMapForActivity

local function MapInfo(mapID)
    if not mapID then return nil end
    local name, _, _, texture = C_ChallengeMode.GetMapUIInfo(mapID)
    return name, texture
end

local function BestFor(mapID)
    local timed = mapID and C_MythicPlus.GetSeasonBestForMap(mapID)
    if not timed or IsSecret(timed.level) then return nil end
    return timed.level
end

local function Needs(mapID, level)
    if not mapID or not level then return nil end
    local best = BestFor(mapID)
    return not best or level > best
end

local function PaintPortalEdge(portal, hovered)
    if hovered then
        local red, green, blue = BUI.ThemeColor('accent')
        portal:SetBackdropBorderColor(red, green, blue, 1)
    elseif portal._open then
        local red, green, blue = BUI.ThemeColor('skinLabel')
        portal:SetBackdropBorderColor(red, green, blue, OPEN_EDGE_ALPHA)
    else
        portal:SetBackdropBorderColor(0, 0, 0, 1)
    end
end

local function BuildPortal(parent, size, id, host)
    local portal
    if host then
        portal = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
    else
        portal = CreateFrame('Button', nil, parent, 'SecureActionButtonTemplate, BackdropTemplate')
    end
    local button = host or portal
    portal:SetSize(Pixel.Scale(size), Pixel.Scale(size))
    Pixel.SetTemplate(portal, 0, 0, 0, 1, 0, 0, 0, 1, 1)
    button:RegisterForClicks('LeftButtonUp')
    button:SetAttribute('type', 'spell')
    button:SetAttribute('useOnKeyDown', false)
    button._keepMouseForTooltip = true
    portal.button = button
    portal._combatKey = PORTAL_KEY .. id
    local inset = Pixel.PixelSize(1)
    portal.icon = portal:CreateTexture(nil, 'ARTWORK')
    portal.icon:SetPoint('TOPLEFT', inset, -inset)
    portal.icon:SetPoint('BOTTOMRIGHT', -inset, inset)
    portal.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    portal.cooldown = CreateFrame('Cooldown', nil, portal, 'CooldownFrameTemplate')
    portal.cooldown:SetAllPoints(portal.icon)
    portal.cooldown:SetDrawEdge(false)
    portal.cooldown:SetHideCountdownNumbers(false)
    local countdown = portal.cooldown:GetCountdownFontString()
    Pixel.ApplyFont(countdown, LEVEL_SIZE, FONT, 'OUTLINE')
    countdown:ClearAllPoints()
    countdown:SetPoint('TOP', 0, Pixel.Scale(-3))
    local overlay = CreateFrame('Frame', nil, portal)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(portal.cooldown:GetFrameLevel() + 1)
    portal.level = overlay:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(portal.level, LEVEL_SIZE, FONT, 'OUTLINE')
    portal.level:SetPoint('BOTTOMRIGHT', Pixel.Scale(-2), Pixel.Scale(2))
    button:SetScript('OnEnter', function()
        if portal._open then return end
        PaintPortalEdge(portal, true)
        if button.hover then button.hover:Show() end
        if not portal._spellID and not portal._mapID then return end
        GameTooltip:SetOwner(portal, 'ANCHOR_TOP')
        if portal._spellID then
            GameTooltip:SetSpellByID(portal._spellID)
        else
            GameTooltip:AddLine(MapInfo(portal._mapID) or '', 1, 1, 1)
        end
        if portal._mapID then
            local best = BestFor(portal._mapID)
            GameTooltip:AddLine(best and BEST_TEXT:format(best) or NO_BEST_TEXT, 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    button:SetScript('OnLeave', function()
        PaintPortalEdge(portal, false)
        if button.hover then button.hover:Hide() end
        GameTooltip:Hide()
    end)
    return portal
end

local function CardText(parent, size, fontPath)
    local text = parent:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(text, size, fontPath or FONT, '')
    text:SetJustifyH('LEFT')
    text:SetWordWrap(false)
    return text
end

local function DetailText(parent, size)
    return CardText(parent, size, BUI.ThemeFontPath('body'))
end

local function Dismiss()
    dismissed = current and current.activity
    KeystoneReminder.SetLocked(true)
end

local BuildRow
local shownRows = 0

local function Build()
    if card then return end
    card = CreateFrame('Frame', FRAME_NAME, UIParent)
    card:SetSize(Pixel.Scale(WIDTH), Pixel.Scale(BASE_HEIGHT))
    card:SetFrameStrata('HIGH')
    card.fill, card.edge = Widget.DrawSquareShape(card, SOLID, SOLID, 'BACKGROUND', 0, Pixel.PixelSize(1))
    card:Hide()

    local inner = WIDTH - PAD * 2
    local close = Controls.Icon(card, { preset = 'close', size = CLOSE_SIZE, onClick = Dismiss })
    close:SetPoint('TOPRIGHT', Pixel.Scale(-8), Pixel.Scale(-8))
    Widget.Unwrap(close)._keepMouseForTooltip = true

    card.kicker = DetailText(card, KICKER_SIZE)
    card.kicker:SetPoint('TOPLEFT', Pixel.Scale(PAD), -Pixel.Scale(PAD))
    card.kicker:SetWidth(Pixel.Scale(inner - CLOSE_SIZE - 6))

    local box = CreateFrame('Frame', nil, card)
    box:SetSize(Pixel.Scale(inner), Pixel.Scale(BOX_HEIGHT))
    box:SetPoint('TOPLEFT', Pixel.Scale(PAD), -Pixel.Scale(TOP_HEIGHT))
    card.box = box

    card.portal = BuildPortal(box, PORTAL_SIZE, 'main')
    card.portal:SetPoint('LEFT', Pixel.Scale(BOX_PAD), 0)

    local Premade = BUI.Premade
    local step = Premade.ROW.slot + Premade.ROW.slotGap
    card.comp = {}
    for index, role in ipairs(Premade.SLOT_ROLES) do
        local slot = Premade.CreateSlot(box, role)
        slot:SetPoint('RIGHT', -Pixel.Scale(BOX_PAD + (FULL_PARTY - index) * step), 0)
        card.comp[index] = slot
    end

    local textWidth = inner - BOX_PAD * 3 - PORTAL_SIZE - FULL_PARTY * step
    card.name = CardText(box, HEADER_SIZE)
    card.name:SetPoint('BOTTOMLEFT', card.portal, 'RIGHT', Pixel.Scale(BOX_PAD), Pixel.Scale(LINE_GAP / 2))
    card.name:SetWidth(Pixel.Scale(textWidth))

    card.meta = DetailText(box, META_SIZE)
    card.meta:SetPoint('TOPLEFT', card.portal, 'RIGHT', Pixel.Scale(BOX_PAD), -Pixel.Scale(LINE_GAP))
    card.meta:SetWidth(Pixel.Scale(textWidth))

    card.rows = {}
    for index = 1, FULL_PARTY do card.rows[index] = BuildRow(index) end

    card:EnableMouse(true)
    BUI.Dragging.MakeDraggable(card, {
        skipClickThrough = true,
        onRightClick = Dismiss,
        onPositionChanged = function() BUI.Anchor.SaveDrop(card, GetDB()) end,
    })
end

BuildRow = function(index)
    local width = WIDTH - PAD * 2
    local row = CreateFrame('Button', nil, card, 'SecureActionButtonTemplate')
    row:Hide()
    row:SetSize(Pixel.Scale(width), Pixel.Scale(ROW_HEIGHT))
    row:SetPoint('TOPLEFT', card, 'TOPLEFT', Pixel.Scale(PAD), -Pixel.Scale(TOP_HEIGHT + BOX_HEIGHT + BOX_GAP + (index - 1) * ROW_HEIGHT))

    row.stripe = row:CreateTexture(nil, 'BACKGROUND', nil, -1)
    row.stripe:SetAllPoints()
    row.stripe:SetTexture(Widget.WHITE)

    local hover = row:CreateTexture(nil, 'BACKGROUND')
    hover:SetAllPoints()
    hover:SetTexture(Widget.WHITE)
    hover:Hide()
    row.hover = hover

    local portal = BuildPortal(row, ROW_PORTAL, index, row)
    portal:SetPoint('LEFT', Pixel.Scale(ROW_PAD), 0)
    local countdown = portal.cooldown:GetCountdownFontString()
    Pixel.ApplyFont(countdown, ROW_LEVEL_SIZE, FONT, 'OUTLINE')
    countdown:ClearAllPoints()
    countdown:SetPoint('CENTER')
    Pixel.ApplyFont(portal.level, ROW_LEVEL_SIZE, FONT, 'OUTLINE')
    portal.level:ClearAllPoints()
    portal.level:SetPoint('BOTTOMRIGHT', Pixel.Scale(-1), Pixel.Scale(1))
    portal.short = portal.level:GetParent():CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(portal.short, ROW_SHORT_SIZE, FONT, 'OUTLINE')
    portal.short:SetPoint('TOPLEFT', Pixel.Scale(1), Pixel.Scale(-1))
    row.portal = portal

    local textWidth = width - ROW_PAD * 2 - ROW_PORTAL - ROW_GAP * 2 - SCORE_WIDTH
    row.name = CardText(row, NAME_SIZE)
    row.name:SetPoint('BOTTOMLEFT', portal, 'RIGHT', Pixel.Scale(ROW_GAP), Pixel.Scale(LINE_GAP / 2))
    row.name:SetWidth(Pixel.Scale(textWidth))

    row.key = DetailText(row, LINE_SIZE)
    row.key:SetPoint('TOPLEFT', portal, 'RIGHT', Pixel.Scale(ROW_GAP), -Pixel.Scale(LINE_GAP / 2))
    row.key:SetWidth(Pixel.Scale(textWidth))

    row.score = CardText(row, NAME_SIZE)
    row.score:SetJustifyH('RIGHT')
    row.score:SetPoint('BOTTOMRIGHT', row, 'RIGHT', -Pixel.Scale(ROW_PAD), Pixel.Scale(LINE_GAP / 2))

    row.best = DetailText(row, BEST_SIZE)
    row.best:SetJustifyH('RIGHT')
    row.best:SetPoint('TOPRIGHT', row, 'RIGHT', -Pixel.Scale(ROW_PAD), -Pixel.Scale(LINE_GAP / 2))
    return row
end

local function PaintCard()
    local Skin, Premade = BUI.Skinning, BUI.Premade
    local Look, shades = Premade.Look, Premade.BESIDE
    local fill = Look.Shade(WINDOW_FILL, shades.background)
    local edge = Look.Shade(FRAME_EDGE, shades.edge)
    Look.Shade(STRIPE_FILL, shades.stripe)
    card.fill:SetVertexColor(fill[1], fill[2], fill[3], fill[4])
    card.edge:SetVertexColor(edge[1], edge[2], edge[3], edge[4])
    Skin.ApplyBackdrop(card.box, Skin.PALETTE.card, Skin.PALETTE.edge)
    card.name:SetTextColor(BUI.ThemeColor('skinTitle'))
    card.meta:SetTextColor(BUI.ThemeColor('skinLabel'))
    PaintPortalEdge(card.portal, card.portal:IsMouseOver())
end

local function PaintCooldown(portal)
    local info = portal._known and C_Spell.GetSpellCooldown(portal._spellID)
    if not info then return false end
    local cooling = info.isActive and not info.isOnGCD
    if cooling == portal._cooling then return false end
    portal._cooling = cooling
    if cooling then
        portal.cooldown:SetCooldownFromDurationObject(C_Spell.GetSpellCooldownDuration(portal._spellID))
    else
        portal.cooldown:Clear()
    end
    return true
end

local function SetPortal(portal, spellID, texture, mapID)
    local known = spellID ~= nil and C_SpellBook.IsSpellInSpellBook(spellID)
    portal._spellID, portal._known, portal._cooling, portal._mapID = spellID, known, false, mapID
    portal.cooldown:Clear()
    portal._open = nil
    portal.icon:SetAlpha(1)
    portal:SetBackdropColor(0, 0, 0, 1)
    portal.icon:SetTexture(spellID and C_Spell.GetSpellTexture(spellID) or texture or KEYSTONE_ICON)
    portal.icon:SetDesaturated(spellID ~= nil and not known)
    PaintPortalEdge(portal, portal:IsMouseOver())
    PaintCooldown(portal)
    BUI.Events:AfterCombat(function()
        portal.button:SetAttribute('spell', known and spellID or nil)
    end, portal._combatKey)
end

local function EmptyPortal(portal)
    SetPortal(portal, nil, nil)
    portal._open = true
    portal.icon:SetAlpha(0)
    portal.level:SetText('')
    if portal.short then portal.short:SetText('') end
    portal:SetBackdropColor(0, 0, 0, 0)
    PaintPortalEdge(portal, false)
end

local function PortalStatus()
    local portal = card.portal
    if not portal._spellID then return nil end
    if not portal._known then return UNLEARNED_TEXT end
    return portal._cooling and COOLDOWN_TEXT or READY_TEXT
end

local function RoleMarkup(role)
    local atlas = ROLE_ATLAS[role]
    return atlas and ROLE_MARKUP:format(atlas) or ''
end

local function OwnerLabel(unit)
    if not unit or not UnitExists(unit) then return nil end
    local name = UnitName(unit)
    if IsSecret(name) then return nil end
    local classFile = select(2, UnitClass(unit))
    local color = not IsSecret(classFile) and RAID_CLASS_COLORS[classFile]
    local label = RoleMarkup(UnitGroupRolesAssigned(unit)) .. name
    return color and color:WrapTextInColorCode(label) or label
end

local function LevelRole(mapID, level, rest)
    return Needs(mapID, level) and 'positive' or rest
end

local function KeyText(name, mapID, level)
    if not level then return name end
    local color = CreateColor(BUI.ThemeColor(LevelRole(mapID, level, 'accent')))
    return name .. ' ' .. color:WrapTextInColorCode('+' .. level)
end

local function PaintMeta()
    if current.keyOwner then
        card.meta:SetText(OWNER_TEXT:format(current.keyOwner))
        return
    end
    local playerRole = PlayerRole()
    local role = ROLE_NAMES[playerRole] and (RoleMarkup(playerRole) .. ROLE_NAMES[playerRole])
    local status = PortalStatus()
    if role and status then
        card.meta:SetText(role .. '  ·  ' .. status)
    else
        card.meta:SetText(role or status or '')
    end
end

local function PaintLevel()
    local level = current.level
    if not level and current.mapID then
        local unit
        level, unit = PartyKeys.LevelFor(current.mapID)
        current.keyUnit, current.keyOwner = unit, OwnerLabel(unit)
    end
    card.portal.level:SetText('')
    card.name:SetText(KeyText(current.dungeon or current.activity or '', current.mapID, level))
end

local function UnitKey(unit)
    local key = PartyKeys.ForUnit(unit)
    local level = key and key.level or 0
    if level > 0 then return key.mapID, level end
end

local function Stars(run, mapID)
    if not run.finishedSuccess then return 0 end
    local _, _, limit = C_ChallengeMode.GetMapUIInfo(mapID)
    if not limit or limit <= 0 then return 1 end
    local share = run.bestRunDurationMS / 1000 / limit
    if share <= THREE_STARS then return 3 end
    if share <= TWO_STARS then return 2 end
    return 1
end

local function RosterStats(unit, mapID)
    local summary = C_PlayerInfo.GetPlayerMythicPlusRatingSummary(unit)
    if not summary or IsSecret(summary.currentSeasonScore) then return nil end
    local score = summary.currentSeasonScore
    if not mapID or not summary.runs then return score end
    for _, run in ipairs(summary.runs) do
        if run.challengeModeID == mapID then return score, run.bestRunLevel, Stars(run, mapID) end
    end
    return score
end

local function PartyEntries()
    local entries = {}
    for _, unit in ipairs(PartyKeys.UNITS) do
        if UnitExists(unit) then
            local mapID, level = UnitKey(unit)
            local classFile = select(2, UnitClass(unit))
            local score, best, stars = RosterStats(unit, current.mapID)
            entries[#entries + 1] = {
                name = UnitName(unit),
                class = not IsSecret(classFile) and classFile or nil,
                role = UnitGroupRolesAssigned(unit),
                level = level,
                mapID = mapID,
                score = score,
                best = best,
                stars = stars,
            }
        end
    end
    return entries
end

local function GroupKey()
    local bestMap, bestLevel, bestUnit
    for _, unit in ipairs(PartyKeys.UNITS) do
        if UnitExists(unit) then
            local mapID, level = UnitKey(unit)
            if level then
                if UnitIsGroupLeader(unit) then return mapID, level, unit end
                if not bestLevel or level > bestLevel then bestMap, bestLevel, bestUnit = mapID, level, unit end
            end
        end
    end
    local ownMap, ownLevel = UnitKey('player')
    if ownMap then return ownMap, ownLevel, 'player' end
    return bestMap, bestLevel, bestUnit
end

local function HeaderStale()
    if current.activity ~= PARTY_ACTIVITY then return false end
    local mapID, level, unit = GroupKey()
    return mapID ~= current.mapID or level ~= current.level or unit ~= current.keyUnit
end

local function BestLabel(best, stars)
    if not best then return NO_VALUE end
    local marks = stars and stars > 0 and UPGRADE_MARK:rep(stars) or ''
    return best .. marks
end

local function PaintRow(row, entry, index)
    local dungeon, texture = MapInfo(entry.mapID)
    local color = entry.class and RAID_CLASS_COLORS[entry.class]
    local name = entry.name or ''
    if IsSecret(name) then
        row.name:SetText(name)
    else
        row.name:SetText(RoleMarkup(entry.role) .. name)
    end
    if color then
        row.name:SetTextColor(color.r, color.g, color.b)
    else
        row.name:SetTextColor(BUI.ThemeColor('skinTitle'))
    end
    row.key:SetText(dungeon or NO_KEY_TEXT)
    row.key:SetTextColor(BUI.ThemeColor('skinLabel'))
    local score = entry.score
    row.score:SetText(score and tostring(math.floor(score + 0.5)) or NO_VALUE)
    if score then
        row.score:SetTextColor(BUI.Tools.DungeonScoreColor(score):GetRGB())
    else
        row.score:SetTextColor(BUI.ThemeColor('skinLabel'))
    end
    row.best:SetText(BestLabel(entry.best, entry.stars))
    row.best:SetTextColor(BUI.ThemeColor(entry.best and 'skinTitle' or 'skinLabel'))
    local red, green, blue = BUI.ThemeColor('skinTitle')
    row.hover:SetVertexColor(red, green, blue, ROW_HOVER_ALPHA)
    row.stripe:SetVertexColor(STRIPE_FILL[1], STRIPE_FILL[2], STRIPE_FILL[3], index % 2 == 1 and STRIPE_FILL[4] or 0)
    if dungeon then
        SetPortal(row.portal, BUI.PortalManager.TeleportSpell(dungeon), texture, entry.mapID)
        row.portal.short:SetText(BUI.PortalManager.ShortName(dungeon))
        row.portal.level:SetText(entry.level and ('+' .. entry.level) or '')
        row.portal.level:SetTextColor(BUI.ThemeColor(LevelRole(entry.mapID, entry.level, 'skinTitle')))
    else
        EmptyPortal(row.portal)
    end
end

local function Members()
    local members = {}
    if current.party then
        for index, entry in ipairs(current.party) do members[index] = { role = entry.role, class = entry.class } end
        for _ = #members + 1, math.min(current.size or #members, FULL_PARTY) do members[#members + 1] = { role = 'NONE' } end
        return members
    end
    for _, unit in ipairs(PartyKeys.UNITS) do
        if UnitExists(unit) then
            local role = UnitGroupRolesAssigned(unit)
            local classFile = select(2, UnitClass(unit))
            members[#members + 1] = {
                role = not IsSecret(role) and role or 'NONE',
                class = not IsSecret(classFile) and classFile or nil,
            }
        end
    end
    return members
end

local function CompSlots()
    local left, slots = Members(), {}
    for index, role in ipairs(BUI.Premade.SLOT_ROLES) do
        for spot, member in ipairs(left) do
            if member.role == role then
                slots[index] = table.remove(left, spot)
                break
            end
        end
    end
    for index = 1, FULL_PARTY do
        if not slots[index] and #left > 0 then slots[index] = table.remove(left, 1) end
    end
    return slots
end

local function PaintComp()
    local slots = CompSlots()
    for index, slot in ipairs(card.comp) do
        BUI.Premade.PaintSlot(slot, slots[index] and slots[index].class)
    end
end

local function SyncRows()
    for index, row in ipairs(card.rows) do row:SetShown(index <= shownRows) end
    local extra = shownRows > 0 and (BOX_GAP + shownRows * ROW_HEIGHT) or 0
    card:SetSize(Pixel.Scale(WIDTH), Pixel.Scale(BASE_HEIGHT + extra))
end

local function PaintRows()
    PaintComp()
    local entries = current.party or (BUI.PortalManager.ShowsPartyKeys() and PartyEntries()) or EMPTY
    local count = math.min(#entries, FULL_PARTY)
    for index = 1, count do PaintRow(card.rows[index], entries[index], index) end
    shownRows = count
    BUI.Events:AfterCombat(SyncRows, ROWS_KEY)
end

local function OnCooldown()
    if PaintCooldown(card.portal) then PaintMeta() end
    for _, row in ipairs(card.rows) do
        if row:IsShown() then PaintCooldown(row.portal) end
    end
end

local function MythicPlusActivity(activityID)
    local activity = activityID and C_LFGList.GetActivityInfoTable(activityID)
    if activity and activity.isMythicPlusActivity then return activity end
end

local function Recruiting()
    if current.size then return true end
    local entry = C_LFGList.GetActiveEntryInfo()
    return entry ~= nil and MythicPlusActivity(entry.activityIDs[1]) ~= nil
end

local function PaintStatus()
    if keyDone and current.activity == PARTY_ACTIVITY then
        card.kicker:SetText(COMPLETE_TEXT)
        card.kicker:SetTextColor(BUI.ThemeColor('positive'))
        return
    end
    local size = current.size or math.max(1, math.min(GetNumGroupMembers(), FULL_PARTY))
    local full = size >= FULL_PARTY
    card.kicker:SetText(full and FULL_TEXT or (Recruiting() and FILLING_TEXT or PARTY_TEXT):format(size, FULL_PARTY))
    card.kicker:SetTextColor(BUI.ThemeColor(full and 'positive' or 'skinLabel'))
end

local function SyncCard()
    card:SetShown(current ~= nil)
end

local function OnKeys()
    if not current then return end
    if HeaderStale() then
        ShowParty()
        return
    end
    PaintLevel()
    PaintMeta()
    PaintRows()
end

local function WantsKeys()
    return current.activity == PARTY_ACTIVITY or BUI.PortalManager.ShowsPartyKeys() or (not current.level and current.mapID ~= nil)
end

local function Paint(info)
    PaintCard()
    PaintStatus()
    SetPortal(card.portal, info.spellID, info.texture, info.mapID)
    PaintLevel()
    PaintMeta()
    PaintRows()
end

function KeystoneReminder.Show(info)
    Build()
    current = info
    Paint(info)
    BUI.Events:AfterCombat(SyncCard, CARD_KEY)
    BUI.Events:Register('SPELL_UPDATE_COOLDOWN', COOLDOWN_KEY, OnCooldown)
    if not info.party and WantsKeys() then
        PartyKeys.Listen(EVENT_KEY, OnKeys)
        PartyKeys.Request()
    end
end

function KeystoneReminder.Hide()
    current = nil
    BUI.Events:Unregister('SPELL_UPDATE_COOLDOWN', COOLDOWN_KEY)
    PartyKeys.Listen(EVENT_KEY, nil)
    if card then BUI.Events:AfterCombat(SyncCard, CARD_KEY) end
end

local function PreviewParty()
    local maps = C_ChallengeMode.GetMapTable()
    local party = {}
    for index, classFile in ipairs(PREVIEW_CLASSES) do
        party[index] = {
            name = 'Party member ' .. index,
            class = classFile,
            role = index == 1 and 'TANK' or index == 2 and 'HEALER' or 'DAMAGER',
            level = PREVIEW_LEVEL - index,
            mapID = maps[index + 1],
            score = PREVIEW_SCORE - index * PREVIEW_SCORE_STEP,
            best = PREVIEW_LEVEL + 2 - index,
            stars = 1,
        }
    end
    return party
end

function KeystoneReminder.ShowPreview()
    local dungeon = BUI.PortalData.seasons[1].dungeons[1].name
    local _, texture, mapID = FindDungeon(dungeon)
    KeystoneReminder.Show({
        dungeon = dungeon,
        texture = texture,
        mapID = mapID,
        level = PREVIEW_LEVEL,
        size = PREVIEW_SIZE,
        spellID = BUI.PortalManager.TeleportSpell(dungeon),
        party = BUI.PortalManager.ShowsPartyKeys() and PreviewParty() or EMPTY,
    })
end

local function ResultActivity(resultID)
    local result = C_LFGList.GetSearchResultInfo(resultID)
    return result and MythicPlusActivity(result.activityIDs[1])
end

local function InDungeon()
    return select(2, IsInInstance()) == 'party'
end

local function Busy()
    local inInstance = IsInInstance()
    return inInstance and not (keyDone and InDungeon())
end

local function KeyAlreadyDone()
    if C_ChallengeMode.GetChallengeCompletionInfo then
        local info = C_ChallengeMode.GetChallengeCompletionInfo()
        return (info and info.mapChallengeModeID or 0) > 0
    end
    if C_ChallengeMode.GetCompletionInfo then
        return (C_ChallengeMode.GetCompletionInfo() or 0) > 0
    end
    return false
end

local function ShowFor(activity)
    local dungeon, texture, mapID = FindDungeon(activity.fullName)
    KeystoneReminder.Show({
        dungeon = dungeon,
        mapID = mapID,
        activity = activity.fullName,
        texture = texture,
        spellID = dungeon and BUI.PortalManager.TeleportSpell(dungeon),
    })
end

ShowParty = function()
    local mapID, level, unit = GroupKey()
    local dungeon, texture = MapInfo(mapID)
    KeystoneReminder.Show({
        dungeon = dungeon or NO_KEY_NAME,
        mapID = mapID,
        level = level,
        keyUnit = unit,
        keyOwner = OwnerLabel(unit),
        activity = PARTY_ACTIVITY,
        texture = texture,
        spellID = dungeon and BUI.PortalManager.TeleportSpell(dungeon),
    })
end

local function Repaint()
    if HeaderStale() then
        ShowParty()
        return
    end
    PaintLevel()
    PaintMeta()
    PaintStatus()
    PaintRows()
    if WantsKeys() then PartyKeys.Request() end
end

local function KeyGroup()
    if IsInRaid() then return false end
    if keyDone then return true end
    return IsInGroup() and GroupKey() ~= nil
end

local function WantedActivity()
    if Busy() then return nil end
    if group and group.fullName ~= dismissed then return group.fullName end
    if KeyGroup() and dismissed ~= PARTY_ACTIVITY then return PARTY_ACTIVITY end
end

local function Sync()
    if not GetDB().locked then return end
    if current and current.test then return end
    local wanted = WantedActivity()
    if not wanted then
        if current then KeystoneReminder.Hide() end
    elseif not current or current.activity ~= wanted then
        if wanted == PARTY_ACTIVITY then ShowParty() else ShowFor(group) end
    else
        Repaint()
    end
end

local function Remember(activity)
    if not activity then return end
    group = activity
    Sync()
end

local function Forget()
    group, dismissed = nil, nil
    Sync()
end

local function OnJoined(_, resultID)
    Remember(ResultActivity(resultID))
end

local function OnListing(_, created)
    local entry = C_LFGList.GetActiveEntryInfo()
    if entry then
        if created then dismissed = nil end
        Remember(MythicPlusActivity(entry.activityIDs[1]))
    elseif not IsInGroup() then
        Forget()
    else
        group = nil
        Sync()
    end
end

local ResyncSoon = BUI.Dispatcher.NewDelayed(function()
    if current then Sync() end
end, ROSTER_SETTLE)

local ResyncLater = BUI.Dispatcher.NewDelayed(function()
    if current then Sync() end
end, ROSTER_LATE)

local function OnRoster()
    if not group and C_LFGList.HasActiveEntryInfo() then
        local entry = C_LFGList.GetActiveEntryInfo()
        group = entry and MythicPlusActivity(entry.activityIDs[1]) or nil
    end
    Sync()
    ResyncSoon()
    ResyncLater()
end

local function OnWorld()
    if InDungeon() then
        keyDone = KeyAlreadyDone()
        Forget()
    else
        Sync()
    end
end

local function OnKeyStart()
    keyDone = false
    Sync()
end

local function SettleKeys(remaining)
    if not current then return end
    if WantsKeys() then PartyKeys.Request() end
    OnKeys()
    if remaining > 0 and current and current.activity == PARTY_ACTIVITY and not current.mapID then
        C_Timer.After(KEYS_SETTLE, function() SettleKeys(remaining - 1) end)
    end
end

local function OnKeyDone()
    keyDone = true
    dismissed = nil
    Sync()
    C_Timer.After(KEYS_SETTLE, function() SettleKeys(KEYS_RETRIES) end)
end

local function Settle()
    if IsInGroup() or C_LFGList.HasActiveEntryInfo() then return end
    Forget()
end

local function OnGroupLeft()
    C_Timer.After(LEAVE_SETTLE, Settle)
end

function KeystoneReminder.Enable()
    Build()
    Apply()
    C_MythicPlus.RequestMapInfo()
    BUI.Events:Register('LFG_LIST_JOINED_GROUP', EVENT_KEY, OnJoined)
    BUI.Events:Register('LFG_LIST_ACTIVE_ENTRY_UPDATE', EVENT_KEY, OnListing)
    BUI.Events:Register('GROUP_ROSTER_UPDATE', EVENT_KEY, OnRoster)
    BUI.Events:Register('PARTY_LEADER_CHANGED', EVENT_KEY, OnRoster)
    BUI.Events:Register('PLAYER_ROLES_ASSIGNED', EVENT_KEY, OnRoster)
    BUI.Events:Register('GROUP_LEFT', EVENT_KEY, OnGroupLeft)
    BUI.Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, OnWorld)
    BUI.Events:Register('CHALLENGE_MODE_START', EVENT_KEY, OnKeyStart)
    BUI.Events:Register('CHALLENGE_MODE_COMPLETED', EVENT_KEY, OnKeyDone)
    BUI.Events:Register('BAG_UPDATE_DELAYED', EVENT_KEY, OnKeys)
    if InDungeon() then keyDone = KeyAlreadyDone() end
    OnListing()
    Sync()
end

function KeystoneReminder.Disable()
    BUI.Events:UnregisterAll(EVENT_KEY)
    group, dismissed, keyDone = nil, nil, false
    KeystoneReminder.Hide()
end

function KeystoneReminder.SetLocked(locked)
    local db = GetDB()
    db.locked = locked
    BUI.NotifyModuleChange('keystoneReminder')
    if not db.enabled then return end
    Build()
    Apply()
    if locked then
        KeystoneReminder.Hide()
        Sync()
    else
        KeystoneReminder.ShowPreview()
    end
end

function KeystoneReminder.Refresh()
    local db = GetDB()
    if not db.enabled then
        KeystoneReminder.Disable()
        return
    end
    KeystoneReminder.Enable()
    if not db.locked then KeystoneReminder.ShowPreview() end
end

function KeystoneReminder.ToggleTest()
    if current and current.test then
        KeystoneReminder.Hide()
        Sync()
        BUI.Print('Keystone reminder test hidden.')
        return
    end
    Build()
    Apply()
    local maps = C_ChallengeMode.GetMapTable()
    local party = {}
    for index, member in ipairs(TEST_PARTY) do
        party[index] = {
            name = member.name,
            class = member.class,
            role = member.role,
            level = member.level,
            mapID = member.level and maps[index] or nil,
        }
    end
    local dungeon, texture = MapInfo(maps[#maps])
    KeystoneReminder.Show({
        dungeon = dungeon or NO_KEY_NAME,
        mapID = maps[#maps],
        level = PREVIEW_LEVEL + 3,
        size = FULL_PARTY,
        texture = texture,
        spellID = dungeon and BUI.PortalManager.TeleportSpell(dungeon),
        party = party,
        test = true,
    })
    BUI.Print('Keystone reminder test shown. Run /bui party again to hide it.')
end

BUI.Events:OnLogin('KeystoneReminder', function()
    if GetDB().enabled then KeystoneReminder.Enable() end
end, 'auras')
