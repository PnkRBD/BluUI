local _, BUI = ...

local Menu = {}
BUI.MinimapMenu = Menu

local Pixel = BUI.Pixel
local Client = BUI.BUILibClient
local Controls = Client.Controls
local LibMedia = Client.GetLibMedia
local SetColorTex = BUI.Tools.SetColorTex
local Widget = Client.Widget

local MENU_W       = 260
local EDGE_PAD     = 6
local ROW_PAD      = 12
local ROW_H        = 28
local ZONE_H       = 28
local ZONE_TOP     = 6
local ZONE_SIZE    = 11
local LABEL_SIZE   = 12
local HINT_SIZE    = 11
local RULE_GAP     = 6
local ICON_SIZE    = 15
local ICON_GAP     = 9
local ARROW_SIZE   = 8
local ARROW_GAP    = 6
local DOT_SIZE     = 5
local DOT_GAP      = 6
local LIST_W       = 200
local LIST_MIN_W   = 220
local LIST_GAP     = 4
local QUARTER_TURN = math.pi / 2
local ICON_MARKUP  = '|T%s:14:14:0:0|t  %s'

local SECTIONS = {
	{ key = 'tracking', label = 'Tracking' },
	{ key = 'world',    label = 'World & Townsfolk' },
}

local HUNTER_TRACKING_SUBTYPE = 1
local TOWNSFOLK_TRACKING_SUBTYPE = 2

local function SectionKey(info)
	if info.subType == TOWNSFOLK_TRACKING_SUBTYPE then return 'world' end
	if info.subType == HUNTER_TRACKING_SUBTYPE or info.spellID or info.type == 'spell' then return 'tracking' end
	return 'world'
end

local function DisplayName(name)
	return (name:gsub('^Track ', ''):gsub('^Find ', ''))
end

local menu
local sectionRows = {}
local listOpensLeft = false

local function PaintText(fontString, role, size)
	Pixel.ApplyFont(fontString, size, Client.Font, '')
	fontString:SetTextColor(BUI.ThemeColor(role))
end

local function ShowHover(row) row.hover:Show() end
local function HideHover(row) row.hover:Hide() end

local function CreateRow()
	local row = CreateFrame('Button', nil, menu)
	row:SetHeight(Pixel.Scale(ROW_H))
	row.hover = row:CreateTexture(nil, 'BACKGROUND', nil, 1)
	row.hover:SetAllPoints()
	row.hover:Hide()
	row.label = row:CreateFontString(nil, 'OVERLAY')
	row.label:SetJustifyH('LEFT')
	row.hint = row:CreateFontString(nil, 'OVERLAY')
	row.hint:SetJustifyH('RIGHT')
	row:SetScript('OnEnter', ShowHover)
	row:SetScript('OnLeave', HideHover)
	return row
end

local function PaintRow(row)
	row.hover:SetColorTexture(BUI.ThemeColor('skinLine'))
	PaintText(row.label, 'skinText', LABEL_SIZE)
	PaintText(row.hint, 'skinLabel', HINT_SIZE)
	row.label:SetText(row.text)
end

local function PlaceRow(row, y)
	local inset = Pixel.PixelSize(1)
	row:ClearAllPoints()
	row:SetPoint('TOPLEFT', menu, 'TOPLEFT', inset, Pixel.Scale(-y))
	row:SetPoint('TOPRIGHT', menu, 'TOPRIGHT', -inset, Pixel.Scale(-y))
end

local function CalendarAtlas()
	return 'UI-HUD-Calendar-' .. tonumber(date('%d')) .. '-Up'
end

local function OpenCalendar()
	if InCombatLockdown() then BUI.Print('Calendar opens when combat ends.') end
	BUI.Events:AfterCombat(function() GameTimeFrame:Click() end, 'MinimapMenu.Calendar')
end

local CALENDAR_RELAY = {
	action = function() return 'click', GameTimeFrame end,
}

local RELOAD_RELAY = {
	action = function() return BUI.SecureRelay.Slash('RELOAD') end,
}

local function CollectSections()
	local buckets = {}
	for _, section in ipairs(SECTIONS) do
		buckets[section.key] = { items = {}, indexes = {} }
	end

	local seen = {}
	for trackingIndex = 1, C_Minimap.GetNumTrackingTypes() do
		local info = C_Minimap.GetTrackingInfo(trackingIndex)
		if info and not seen[info.name] then
			seen[info.name] = true
			local bucket = buckets[SectionKey(info)]
			bucket.items[#bucket.items + 1] = { value = trackingIndex, text = DisplayName(info.name), icon = info.texture }
			bucket.indexes[#bucket.indexes + 1] = trackingIndex
		end
	end

	if #buckets.tracking.items == 0 then
		buckets.tracking, buckets.world = buckets.world, buckets.tracking
	end
	return buckets
end

local function Summary(row)
	local count, first = 0, nil
	for _, trackingIndex in ipairs(row.indexes) do
		local info = C_Minimap.GetTrackingInfo(trackingIndex)
		if info and info.active then
			count = count + 1
			first = first or DisplayName(info.name)
		end
	end
	if count == 0 then return NONE end
	if count == 1 then return first end
	return format('%d selected', count)
end

local function ListWidth()
	return math.max(Pixel.Scale(LIST_W), LIST_MIN_W)
end

local function OpenList(row)
	local items = {}
	for _, entry in ipairs(row.items) do
		local info = C_Minimap.GetTrackingInfo(entry.value)
		items[#items + 1] = {
			text = entry.icon and ICON_MARKUP:format(entry.icon, entry.text) or entry.text,
			checked = info and info.active or false,
			callback = function(item)
				item.checked = not item.checked
				C_Minimap.SetTracking(entry.value, item.checked)
				return true
			end,
		}
	end
	BUI.Skinning.ContextMenu(items, {
		anchor = row, width = ListWidth(),
		point = listOpensLeft and 'TOPRIGHT' or 'TOPLEFT',
		relPt = listOpensLeft and 'TOPLEFT' or 'TOPRIGHT',
		offsetX = listOpensLeft and -LIST_GAP or LIST_GAP, offsetY = 0,
		surface = 'defaultBackground',
	})
end

local function CreateSectionRow(section)
	local row = CreateRow()
	row.items, row.indexes, row.text = {}, {}, section.label
	row.label:SetPoint('LEFT', Pixel.Scale(ROW_PAD), 0)
	row.arrow = row:CreateTexture(nil, 'OVERLAY')
	row.arrow:SetTexture(LibMedia('dropdown'))
	row.arrow:SetRotation(QUARTER_TURN)
	row.arrow:SetSize(Pixel.Scale(ARROW_SIZE), Pixel.Scale(ARROW_SIZE))
	row.arrow:SetPoint('RIGHT', -Pixel.Scale(ROW_PAD), 0)
	row.hint:SetPoint('RIGHT', row.arrow, 'LEFT', -Pixel.Scale(ARROW_GAP), 0)
	row:SetScript('OnClick', OpenList)
	sectionRows[section.key] = row
end

local function RefreshZone()
	local parts = {}
	local zone = GetZoneText()
	local subZone = GetSubZoneText()
	if zone and zone ~= '' then parts[#parts + 1] = zone end
	if subZone and subZone ~= '' and subZone ~= zone then parts[#parts + 1] = subZone end
	menu.zone:SetText(table.concat(parts, ' · '))
end

local function RefreshSelection()
	for _, row in pairs(sectionRows) do
		if row:IsShown() then row.hint:SetText(Summary(row)) end
	end
end

local toolActions = {
	{ label = 'Settings', hint = SLASH_BUI1,   texture = BUI.C.ICON_PATH,    onClick = function() BUI.PageEngine.Toggle() end },
	{ label = 'Calendar', dynamic = true,      onClick = nop, relay = CALENDAR_RELAY },
	{ label = 'Mythic+ loot', hint = '/bui ml', texture = BUI.C.MEDIA_PATH .. 'crown_16', onClick = function() BUI.MythicLoot.Toggle() end },
	{ label = 'Reload',   hint = SLASH_BUIRL1, texture = LibMedia('reload'), tint = true, onClick = BUI.Reload, relay = RELOAD_RELAY },
}

local function CreateToolRow(action)
	local row = CreateRow()
	row.action, row.text = action, action.label
	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(Pixel.Scale(ICON_SIZE), Pixel.Scale(ICON_SIZE))
	row.icon:SetPoint('LEFT', Pixel.Scale(ROW_PAD), 0)
	if action.dynamic then
		row.icon:SetAtlas(CalendarAtlas())
	else
		Widget.SetGlyph(row.icon, action.texture)
	end
	row.label:SetPoint('LEFT', row.icon, 'RIGHT', Pixel.Scale(ICON_GAP), 0)
	row.hint:SetPoint('RIGHT', -Pixel.Scale(ROW_PAD), 0)
	row.dot = row:CreateTexture(nil, 'OVERLAY')
	row.dot:SetSize(Pixel.Scale(DOT_SIZE), Pixel.Scale(DOT_SIZE))
	row.dot:SetPoint('RIGHT', row.hint, 'LEFT', -Pixel.Scale(DOT_GAP), 0)
	row.dot:Hide()
	row:SetScript('OnClick', function(self)
		self.action.onClick()
		menu:Hide()
	end)
	return row
end

local function BuildToolRows()
	menu._toolRows = {}
	for actionIndex = 1, #toolActions do
		local action = toolActions[actionIndex]
		local row = CreateToolRow(action)
		menu._toolRows[actionIndex] = row
		if action.dynamic then menu.calendarRow = row end
		if action.relay then BUI.SecureRelay.Attach(row, action.relay) end
	end
end

local function RefreshCalendar()
	local row = menu.calendarRow
	row.icon:SetAtlas(CalendarAtlas())
	local pending = C_Calendar.GetNumPendingInvites()
	row.dot:SetShown(pending > 0)
	if pending > 0 then
		local red, green, blue = BUI.GetAccentColor()
		SetColorTex(row.dot, red, green, blue, 1)
		row.hint:SetText(pending == 1 and '1 invite' or format('%d invites', pending))
	else
		row.hint:SetText('')
	end
end

local function Repaint()
	menu.fill:SetVertexColor(BUI.Premade.Look.DefaultBackground())
	menu.edge:SetVertexColor(BUI.ThemeColor('skinBorder'))
	menu.rule:SetColorTexture(BUI.ThemeColor('skinBorder'))
	PaintText(menu.zone, 'skinLabel', ZONE_SIZE)

	for _, row in pairs(sectionRows) do
		PaintRow(row)
		row.arrow:SetVertexColor(BUI.ThemeColor('skinLabel'))
	end

	for _, row in ipairs(menu._toolRows) do
		PaintRow(row)
		row.hint:SetText(row.action.hint or '')
		if row.action.tint then row.icon:SetVertexColor(BUI.ThemeColor('skinText')) end
	end
end

local function BuildMenu()
	if menu then return menu end

	menu = CreateFrame('Frame', 'BUI_MinimapMenu', UIParent)
	menu.fill, menu.edge = Widget.DrawSquareShape(menu, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, 'BACKGROUND', 0, Pixel.PixelSize(1))
	menu:SetSize(Pixel.Scale(MENU_W), Pixel.Scale(200))
	menu:SetFrameStrata('DIALOG')
	menu:SetFrameLevel(100)
	menu:SetClampedToScreen(true)
	menu:EnableMouse(true)
	menu:Hide()
	table.insert(UISpecialFrames, 'BUI_MinimapMenu')

	local function MouseInside()
		return menu:IsMouseOver() or Controls.ContextMenuIsMouseOver()
	end

	local pressedOutside = false
	local function OnGlobalMouse(event)
		if event == 'GLOBAL_MOUSE_DOWN' then
			pressedOutside = not MouseInside()
		elseif event == 'GLOBAL_MOUSE_UP' and pressedOutside and not MouseInside() then
			menu:Hide()
		end
	end
	menu:SetScript('OnShow', function()
		pressedOutside = false
		BUI.Events:Register('GLOBAL_MOUSE_DOWN', 'Minimap.Menu', OnGlobalMouse)
		BUI.Events:Register('GLOBAL_MOUSE_UP',   'Minimap.Menu', OnGlobalMouse)
		BUI.Events:Register('MINIMAP_UPDATE_TRACKING', 'Minimap.Menu', function()
			if menu:IsShown() then RefreshSelection() end
		end)
	end)
	menu:SetScript('OnHide', function()
		BUI.Events:UnregisterAll('Minimap.Menu')
	end)

	menu.zone = menu:CreateFontString(nil, 'OVERLAY')
	menu.zone:SetPoint('TOPLEFT', Pixel.Scale(ROW_PAD), Pixel.Scale(-(EDGE_PAD + ZONE_TOP)))
	menu.zone:SetWidth(Pixel.Scale(MENU_W - ROW_PAD * 2))
	menu.zone:SetJustifyH('LEFT')
	menu.zone:SetWordWrap(false)

	menu.rule = menu:CreateTexture(nil, 'ARTWORK')
	menu.rule:SetHeight(Pixel.PixelSize(1))

	for _, section in ipairs(SECTIONS) do CreateSectionRow(section) end

	BuildToolRows()
	return menu
end

local function LayoutRows()
	local buckets = CollectSections()
	local y = EDGE_PAD + ZONE_H

	for _, section in ipairs(SECTIONS) do
		local row = sectionRows[section.key]
		local bucket = buckets[section.key]
		local shown = #bucket.items > 0
		row:SetShown(shown)
		if shown then
			row.items, row.indexes = bucket.items, bucket.indexes
			row.hint:SetText(Summary(row))
			PlaceRow(row, y)
			y = y + ROW_H
		end
	end

	y = y + RULE_GAP
	local inset = Pixel.PixelSize(1)
	menu.rule:ClearAllPoints()
	menu.rule:SetPoint('TOPLEFT', menu, 'TOPLEFT', inset, Pixel.Scale(-y))
	menu.rule:SetPoint('TOPRIGHT', menu, 'TOPRIGHT', -inset, Pixel.Scale(-y))
	y = y + RULE_GAP

	for _, row in ipairs(menu._toolRows) do
		PlaceRow(row, y)
		y = y + ROW_H
	end

	menu:SetHeight(Pixel.Scale(y + EDGE_PAD))
end

local function AimLists()
	listOpensLeft = UIParent:GetWidth() - menu:GetRight() < ListWidth() + LIST_GAP
end

local function ShowMenu()
	BUI.Datatext.HideSocial()
	BuildMenu()
	Repaint()
	RefreshZone()
	RefreshCalendar()
	LayoutRows()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	menu:ClearAllPoints()
	menu:SetPoint('TOPRIGHT', UIParent, 'BOTTOMLEFT', x / scale, y / scale)
	menu:Show()
	AimLists()
end

local hooked = false

function Menu.Setup()
	if hooked then return end
	hooked = true
	BuildMenu()
	local minimap = _G.Minimap
	local originalOnMouseUp = minimap:GetScript('OnMouseUp')
	minimap:SetScript('OnMouseUp', function(self, button, ...)
		if button == 'RightButton' then
			ShowMenu()
		elseif button == 'MiddleButton' then
			OpenCalendar()
		elseif originalOnMouseUp then
			originalOnMouseUp(self, button, ...)
		end
	end)
end
