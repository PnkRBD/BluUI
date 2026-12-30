local _, BUI = ...

local Menu = {}
BUI.MinimapMenu = Menu

local Pixel = BUI.Pixel
local Client = BUI.BUILibClient
local LibMedia = Client.GetLibMedia
local Widget = Client.Widget

-- same sizes as the friends and guild lists, they open right next to it
local MENU = { width = 232, title = 28, bottom = 6 }
local RULE = { inset = 8, gap = 4 }
local ROW = { height = 20, pad = 10, font = 11, hint = 10, icon = 13, gap = 7, arrow = 8, dot = 5, sideAlpha = 0.8 }
-- the letters and the calendar sit a bit too high on their own
local LOWER = 1
local LIST = { width = 208, gap = 4 }

local HUNTER_TRACKING_SUBTYPE = 1
local TOWNSFOLK_TRACKING_SUBTYPE = 2

local menu, calendarRow
local trackingRow, worldRow
local toolRows = {}

local function PaintText(fontString, role, size)
	Pixel.ApplyFont(fontString, size, Client.Font, '')
	fontString:SetTextColor(BUI.ThemeColor(role))
end

local function CreateRow(label)
	local row = CreateFrame('Button', nil, menu)
	row:SetHeight(Pixel.Scale(ROW.height))
	row.text = label

	row.hover = row:CreateTexture(nil, 'BACKGROUND', nil, 1)
	row.hover:SetAllPoints()
	row.hover:Hide()
	row:SetScript('OnEnter', function() row.hover:Show() end)
	row:SetScript('OnLeave', function() row.hover:Hide() end)

	row.label = row:CreateFontString(nil, 'OVERLAY')
	row.label:SetJustifyH('LEFT')
	row.hint = row:CreateFontString(nil, 'OVERLAY')
	row.hint:SetJustifyH('RIGHT')
	row.hint:SetAlpha(ROW.sideAlpha)
	return row
end

local function PlaceLeft(region, x)
	region:SetPoint('LEFT', Pixel.Scale(x), -Pixel.PixelSize(LOWER))
end

local function PaintRow(row)
	row.hover:SetColorTexture(BUI.ThemeColor('skinLine'))
	PaintText(row.label, 'skinText', ROW.font)
	PaintText(row.hint, 'skinText', ROW.hint)
	row.label:SetText(row.text)
end

local function PlaceAcross(region, y, inset)
	region:ClearAllPoints()
	region:SetPoint('TOPLEFT', inset, Pixel.Scale(-y))
	region:SetPoint('TOPRIGHT', -inset, Pixel.Scale(-y))
end

local function PlaceRow(row, y)
	PlaceAcross(row, y, Pixel.PixelSize(1))
	return y + ROW.height
end

local function PlaceRule(rule, y)
	PlaceAcross(rule, y, Pixel.Scale(RULE.inset))
	return y + 1 + RULE.gap
end

local function DisplayName(name)
	return (name:gsub('^Track ', ''):gsub('^Find ', ''))
end

local function IsTownsfolk(info)
	if info.subType == TOWNSFOLK_TRACKING_SUBTYPE then return true end
	return info.subType ~= HUNTER_TRACKING_SUBTYPE and not info.spellID and info.type ~= 'spell'
end

local function CollectTracking()
	local tracking, world = {}, {}
	local seen = {}
	for index = 1, C_Minimap.GetNumTrackingTypes() do
		local info = C_Minimap.GetTrackingInfo(index)
		if info and not seen[info.name] then
			seen[info.name] = true
			local items = IsTownsfolk(info) and world or tracking
			items[#items + 1] = { index = index, name = DisplayName(info.name), icon = info.texture }
		end
	end

	-- most classes track nothing, one row is plenty then
	if #tracking == 0 then return world, tracking end
	return tracking, world
end

local function IsTracking(item)
	local info = C_Minimap.GetTrackingInfo(item.index)
	return info ~= nil and info.active
end

local function ShowSummary(row)
	local count, first = 0, nil
	for _, item in ipairs(row.items) do
		if IsTracking(item) then
			count = count + 1
			first = first or item.name
		end
	end
	row.hint:SetText(count == 0 and NONE or count == 1 and first or format('%d selected', count))
end

local function OpenList(row)
	local lines = {}
	for index, item in ipairs(row.items) do
		lines[index] = {
			text = item.icon and ('|T%s:%d:%d:0:0|t  %s'):format(item.icon, ROW.icon, ROW.icon, item.name) or item.name,
			checked = IsTracking(item),
			callback = function(line)
				line.checked = not line.checked
				C_Minimap.SetTracking(item.index, line.checked)
				return true
			end,
		}
	end

	local opensLeft = UIParent:GetWidth() - menu:GetRight() < LIST.width + LIST.gap
	BUI.Skinning.ContextMenu(lines, {
		anchor = row, width = LIST.width,
		point = opensLeft and 'TOPRIGHT' or 'TOPLEFT',
		relPt = opensLeft and 'TOPLEFT' or 'TOPRIGHT',
		offsetX = opensLeft and -LIST.gap or LIST.gap, offsetY = 0,
		surface = 'defaultBackground',
		rowHeight = ROW.height,
		textSize = ROW.font,
	})
end

local function CreateTrackingRow(label)
	local row = CreateRow(label)
	PlaceLeft(row.label, ROW.pad)
	row.arrow = row:CreateTexture(nil, 'OVERLAY')
	row.arrow:SetTexture(LibMedia('dropdown'))
	row.arrow:SetRotation(math.pi / 2)
	row.arrow:SetSize(Pixel.Scale(ROW.arrow), Pixel.Scale(ROW.arrow))
	row.arrow:SetPoint('RIGHT', -Pixel.Scale(ROW.pad), 0)
	row.arrow:SetAlpha(ROW.sideAlpha)
	row.hint:SetPoint('RIGHT', row.arrow, 'LEFT', -Pixel.Scale(6), 0)
	row:SetScript('OnClick', OpenList)
	return row
end

local function CreateToolRow(tool)
	local row = CreateRow(tool.label)
	row.tool = tool
	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(Pixel.Scale(ROW.icon), Pixel.Scale(ROW.icon))
	row.icon:SetPoint('LEFT', Pixel.Scale(ROW.pad), 0)
	if tool.texture then Widget.SetGlyph(row.icon, tool.texture) end
	PlaceLeft(row.label, ROW.pad + ROW.icon + ROW.gap)
	row.hint:SetPoint('RIGHT', -Pixel.Scale(ROW.pad), 0)
	row:SetScript('OnClick', function()
		if tool.Run then tool.Run() end
		menu:Hide()
	end)
	if tool.relay then BUI.SecureRelay.Attach(row, { action = tool.relay }) end
	toolRows[#toolRows + 1] = row
	return row
end

local function CreateToolRows()
	CreateToolRow({ label = 'Settings', hint = SLASH_BUI1, texture = BUI.C.ICON_PATH, Run = BUI.PageEngine.Toggle })

	-- the calendar only opens clean from a real click on its button
	calendarRow = CreateToolRow({ label = 'Calendar', relay = function() return 'click', GameTimeFrame end })
	PlaceLeft(calendarRow.icon, ROW.pad)
	calendarRow.dot = calendarRow:CreateTexture(nil, 'OVERLAY')
	calendarRow.dot:SetSize(Pixel.Scale(ROW.dot), Pixel.Scale(ROW.dot))
	calendarRow.dot:SetPoint('RIGHT', calendarRow.hint, 'LEFT', -Pixel.Scale(6), 0)

	CreateToolRow({ label = 'Mythic+ loot', hint = '/bui ml', texture = BUI.C.MEDIA_PATH .. 'crown_16', Run = BUI.MythicLoot.Toggle })
	CreateToolRow({ label = 'Reload', hint = SLASH_BUIRL1, texture = LibMedia('reload'), tint = true, Run = BUI.Reload,
		relay = function() return BUI.SecureRelay.Slash('RELOAD') end })
end

local function RefreshZone()
	local zone, subZone = GetZoneText(), GetSubZoneText()
	if zone == '' or subZone == '' or subZone == zone then
		menu.zone:SetText(zone ~= '' and zone or subZone)
	else
		menu.zone:SetText(zone .. ' · ' .. subZone)
	end
end

local function RefreshCalendar()
	local pending = C_Calendar.GetNumPendingInvites()
	calendarRow.icon:SetAtlas('UI-HUD-Calendar-' .. tonumber(date('%d')) .. '-Up')
	calendarRow.dot:SetShown(pending > 0)
	calendarRow.dot:SetColorTexture(BUI.GetAccentColor())
	if pending > 0 then calendarRow.hint:SetText(pending == 1 and '1 invite' or format('%d invites', pending)) end
end

local function Repaint()
	menu.fill:SetVertexColor(BUI.Premade.Look.DefaultBackground())
	menu.edge:SetVertexColor(BUI.ThemeColor('skinBorder'))
	menu.titleRule:SetColorTexture(BUI.ThemeColor('skinBorder'))
	menu.toolRule:SetColorTexture(BUI.ThemeColor('skinBorder'))
	PaintText(menu.zone, 'skinTitle', 12)

	for _, row in ipairs({ trackingRow, worldRow }) do
		PaintRow(row)
		row.arrow:SetVertexColor(BUI.ThemeColor('skinText'))
	end
	for _, row in ipairs(toolRows) do
		PaintRow(row)
		row.hint:SetText(row.tool.hint or '')
		if row.tool.tint then row.icon:SetVertexColor(BUI.ThemeColor('skinText')) end
	end
end

local function LayoutRows()
	local y = PlaceRule(menu.titleRule, MENU.title)
	trackingRow.items, worldRow.items = CollectTracking()
	for _, row in ipairs({ trackingRow, worldRow }) do
		row:SetShown(#row.items > 0)
		if row:IsShown() then
			ShowSummary(row)
			y = PlaceRow(row, y)
		end
	end

	y = PlaceRule(menu.toolRule, y + RULE.gap)
	for _, row in ipairs(toolRows) do y = PlaceRow(row, y) end
	menu:SetHeight(Pixel.Scale(y + MENU.bottom))
end

local function ShowAtCursor()
	BUI.Datatext.HideSocial()
	Repaint()
	RefreshZone()
	RefreshCalendar()
	LayoutRows()

	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	menu:ClearAllPoints()
	menu:SetPoint('TOPRIGHT', UIParent, 'BOTTOMLEFT', x / scale, y / scale)
	menu:Show()
end

local function CloseOnOutsideClick()
	local pressedOutside = false

	local function MouseInside()
		return menu:IsMouseOver() or Client.Controls.ContextMenuIsMouseOver()
	end

	menu:SetScript('OnShow', function()
		pressedOutside = false
		BUI.Events:Register('GLOBAL_MOUSE_DOWN', 'Minimap.Menu', function() pressedOutside = not MouseInside() end)
		BUI.Events:Register('GLOBAL_MOUSE_UP', 'Minimap.Menu', function()
			if pressedOutside and not MouseInside() then menu:Hide() end
		end)
		BUI.Events:Register('MINIMAP_UPDATE_TRACKING', 'Minimap.Menu', function()
			ShowSummary(trackingRow)
			ShowSummary(worldRow)
		end)
	end)
	menu:SetScript('OnHide', function() BUI.Events:UnregisterAll('Minimap.Menu') end)
end

local function CreateRule()
	local rule = menu:CreateTexture(nil, 'ARTWORK')
	rule:SetHeight(Pixel.PixelSize(1))
	return rule
end

local function CreateMenu()
	menu = CreateFrame('Frame', 'BUI_MinimapMenu', UIParent)
	menu.fill, menu.edge = Widget.DrawSquareShape(menu, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, 'BACKGROUND', 0, Pixel.PixelSize(1))
	menu:SetWidth(Pixel.Scale(MENU.width))
	menu:SetFrameStrata('DIALOG')
	menu:SetFrameLevel(100)
	menu:SetClampedToScreen(true)
	menu:EnableMouse(true)
	menu:Hide()
	table.insert(UISpecialFrames, 'BUI_MinimapMenu')

	menu.zone = menu:CreateFontString(nil, 'OVERLAY')
	menu.zone:SetPoint('TOPLEFT', Pixel.Scale(ROW.pad), Pixel.Scale(-8))
	menu.zone:SetWidth(Pixel.Scale(MENU.width - ROW.pad * 2))
	menu.zone:SetJustifyH('LEFT')
	menu.zone:SetWordWrap(false)

	menu.titleRule = CreateRule()
	menu.toolRule = CreateRule()
	trackingRow = CreateTrackingRow('Tracking')
	worldRow = CreateTrackingRow('World & Townsfolk')
	CreateToolRows()
	CloseOnOutsideClick()
end

local function OpenCalendar()
	if InCombatLockdown() then BUI.Print('Calendar opens when combat ends.') end
	BUI.Events:AfterCombat(function() GameTimeFrame:Click() end, 'MinimapMenu.Calendar')
end

function Menu.Create()
	CreateMenu()

	local minimap = _G.Minimap
	local BlizzardMouseUp = minimap:GetScript('OnMouseUp')
	minimap:SetScript('OnMouseUp', function(self, button, ...)
		if button == 'RightButton' then
			ShowAtCursor()
		elseif button == 'MiddleButton' then
			OpenCalendar()
		elseif BlizzardMouseUp then
			BlizzardMouseUp(self, button, ...)
		end
	end)
end
