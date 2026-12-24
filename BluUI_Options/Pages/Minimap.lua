local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout, Modals, Widget = BUILib.Controls, BUILib.Layout, BUILib.Modals, BUILib.Widget
local MinimapModule = BUI.Minimap
local BuffFramesPage = BUI.BuffFramesPage
local Datatext = BUI.Datatext
local IconBars = BUI.MinimapIconBars
local AddonButtons = BUI.AddonButtons
local Pixel = BUI.Pixel
local Kit = BUI.OptionsKit
local Window, Repaint = Kit.Window, Kit.Repaint

local PAGE_WIDTH = 960
local RAIL_WIDTH = 176
local MENU_WIDTH = 160
local GAP = 8
local BAR_OFFSET = 250
local TEXT_OFFSET = 300
local OFF_ALPHA = 0.35
local MISSING_ICON = 134400
local OFF_TEXT = 'Off in its addon'
local FLYOUT_TEXT = 'In the flyout'
local ICON_CROP = { 0.08, 0.92, 0.08, 0.92 }

local HEADING = { height = 44, font = 18, longest = 400 }
local ICON_ROW = { height = 40, gap = 2, dimmed = 0.4 }
local PICKER = { width = 380, row = 32, rows = 8, icon = 18 }
local PREVIEW = { map = 200, margin = 8, tick = 2, minFont = 6, minDrag = 36, dragHeight = 14 }
local GHOST = { alpha = 0.38, edge = { 0.55, 0.55, 0.6 }, inset = 10, height = 24, pad = 9, gap = 6, glyph = 12 }
local DASH = { length = 4, step = 8 }

-- Darnassus, because it's pretty
local PREVIEW_PICTURE = 207727
-- the same map again, blurry, behind it
local PREVIEW_ART = { file = 'Interface\\AddOns\\BluUI\\Media\\Textures\\map_blur.tga' }

local PANE_IDS = { 'map', 'icons', 'text', 'datatext', 'buffFrames', 'buffBlacklist' }
local PICKER_TABS = { 'All', 'Map icons', 'Addon buttons' }

local DIFFICULTY_STYLES = {
	{ value = 'letters', text = 'Letters' },
	{ value = 'icon', text = 'Icon' },
}
local MAP_SPOTS = {
	{ value = 'TOPLEFT', text = 'Top left' },
	{ value = 'TOP', text = 'Top center' },
	{ value = 'TOPRIGHT', text = 'Top right' },
	{ value = 'LEFT', text = 'Middle left' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'RIGHT', text = 'Middle right' },
	{ value = 'BOTTOMLEFT', text = 'Bottom left' },
	{ value = 'BOTTOM', text = 'Bottom center' },
	{ value = 'BOTTOMRIGHT', text = 'Bottom right' },
}
local WALL_LABELS = { LEFT = 'From the left', RIGHT = 'From the right', TOP = 'From the top', BOTTOM = 'From the bottom' }
local PLACE_CHOICES = {
	{ value = false, text = 'Bar' },
	{ value = true, text = 'Flyout' },
}
local TEXT_BAR_SIDES = {
	{ value = 'BOTTOM', text = 'Bottom' },
	{ value = 'TOP', text = 'Top' },
	{ value = 'LEFT', text = 'Left' },
	{ value = 'RIGHT', text = 'Right' },
	{ value = 'INSIDE_BOTTOM', text = 'Inside bottom' },
	{ value = 'INSIDE_TOP', text = 'Inside top' },
}
local BAR_PLACES = {
	{ title = 'Inside the map' },
	{ value = 'BOTTOMLEFT:RIGHT:IN', text = 'Bottom left, grows right' },
	{ value = 'BOTTOMLEFT:UP:IN', text = 'Bottom left, grows up' },
	{ value = 'BOTTOMRIGHT:LEFT:IN', text = 'Bottom right, grows left' },
	{ value = 'BOTTOMRIGHT:UP:IN', text = 'Bottom right, grows up' },
	{ value = 'TOPLEFT:RIGHT:IN', text = 'Top left, grows right' },
	{ value = 'TOPLEFT:DOWN:IN', text = 'Top left, grows down' },
	{ value = 'TOPRIGHT:LEFT:IN', text = 'Top right, grows left' },
	{ value = 'TOPRIGHT:DOWN:IN', text = 'Top right, grows down' },
	{ title = 'Outside the map' },
	{ value = 'BOTTOMLEFT:UP:OUT', text = 'Outside left, grows up' },
	{ value = 'TOPLEFT:DOWN:OUT', text = 'Outside left, grows down' },
	{ value = 'BOTTOMRIGHT:UP:OUT', text = 'Outside right, grows up' },
	{ value = 'TOPRIGHT:DOWN:OUT', text = 'Outside right, grows down' },
	{ value = 'TOPLEFT:RIGHT:OUT', text = 'Above, grows right' },
	{ value = 'TOPRIGHT:LEFT:OUT', text = 'Above, grows left' },
	{ value = 'BOTTOMLEFT:RIGHT:OUT', text = 'Below, grows right' },
	{ value = 'BOTTOMRIGHT:LEFT:OUT', text = 'Below, grows left' },
}
local MAP_ICONS = {
	{ key = 'queue', name = 'Queue eye', hideKey = 'minimapHideQueue', art = 'Interface\\Icons\\Spell_Holy_MindVision' },
	{ key = 'mail', name = 'Mail', hideKey = 'minimapHideMail', art = 'Interface\\Icons\\INV_Letter_15' },
	{ key = 'crafting', name = 'Crafting orders', hideKey = 'minimapHideCrafting', art = 'Interface\\Icons\\Trade_BlackSmithing' },
	{ key = 'missions', name = 'Folio', hideKey = 'minimapHideGarrison', art = 'Interface\\Icons\\INV_Misc_Book_09' },
}
local MAP_TEXTS = {
	{ key = 'minimapClock', name = 'Clock', Refresh = MinimapModule.RefreshClock },
	{ key = 'minimapZone', name = 'Zone name', Refresh = MinimapModule.RefreshZoneText },
	{ key = 'minimapDifficulty', name = 'Difficulty', Refresh = MinimapModule.RefreshDifficulty },
}

local preview
local fonts
local railPage
local addIcons
local editing = 1
local showInactive = false

local function Interface()
	return BUI.GetDB().interface
end

local function EditingBar()
	local bars = IconBars.List()
	editing = math.clamp(editing, 1, #bars)
	return bars[editing]
end

-- hideKey only sits on the map's own icons, that's how the rest of this file tells them apart
local function Catalog()
	local settings = Interface()
	local live = IconBars.Live()
	local icons = {}
	for _, icon in ipairs(MAP_ICONS) do
		local entry = CopyTable(icon)
		entry.hidden = settings[icon.hideKey]
		entry.live = live[icon.key]
		icons[#icons + 1] = entry
	end
	for _, button in ipairs(AddonButtons.Entries()) do
		icons[#icons + 1] = {
			key = button.key,
			name = button.label,
			art = button.icon or MISSING_ICON,
			hidden = button.hidden,
			live = live[button.key],
		}
	end
	return icons
end

local function ByKey(icons)
	local byKey = {}
	for _, entry in ipairs(icons) do byKey[entry.key] = entry end
	return byKey
end

local function ApplyArt(texture, entry)
	if entry.hideKey then
		MinimapModule.ApplyIndicatorArt(texture, entry.key)
		return
	end
	texture:SetTexture(entry.art)
	texture:SetTexCoord(unpack(ICON_CROP))
end

-- turned off in its own addon counts too, we can't turn those back on
local function IsDimmed(entry)
	return entry.hidden or AddonButtons.IsOff(entry.key)
end

local function DimmedText(entry)
	if entry.hidden then return 'Hidden' end
	return AddonButtons.IsOff(entry.key) and OFF_TEXT or nil
end

local function PaintDimmed(icon, entry)
	local dimmed = IsDimmed(entry)
	icon:SetDesaturated(dimmed)
	icon:SetAlpha(dimmed and OFF_ALPHA or 1)
end

local function RefreshPreview()
	if preview then preview:UpdatePreview() end
end

local function IconBarsChanged()
	IconBars.Refresh()
	RefreshPreview()
	railPage:RefreshRail()
	Repaint()
end

local function SelectBar(index)
	editing = index
	RefreshPreview()
	railPage:Rebuild('icons')
	Repaint()
end

local function OpenBar(index)
	SelectBar(index)
	railPage:Select('icons')
end

local function SetHidden(entry, hidden)
	entry.hidden = hidden
	if entry.hideKey then
		Interface()[entry.hideKey] = hidden
		MinimapModule.RefreshIndicators()
	else
		AddonButtons.SetHidden(entry.key, hidden)
	end
end

local function ClampOffset(offset)
	return math.clamp(offset, -BAR_OFFSET, BAR_OFFSET)
end

local function ShiftBar(bar, x, y)
	local moveX, moveY = x - bar.offsetX, y - bar.offsetY
	bar.offsetX, bar.offsetY = x, y
	if not bar.linked then return end

	for _, other in ipairs(IconBars.List()) do
		if other ~= bar and other.linked then
			other.offsetX = ClampOffset(other.offsetX + moveX)
			other.offsetY = ClampOffset(other.offsetY + moveY)
		end
	end
end

local function TidyLinks()
	local linked = {}
	for _, bar in ipairs(IconBars.List()) do
		if bar.linked then linked[#linked + 1] = bar end
	end
	if #linked == 1 then linked[1].linked = nil end
end

local function SetLinked(bar, linked)
	bar.linked = linked or nil
	if not linked then return TidyLinks() end

	local bars = IconBars.List()
	if #bars == 2 then
		bars[1].linked = true
		bars[2].linked = true
	end
end

local function Pin(entry, barIndex)
	if barIndex and entry.hidden then SetHidden(entry, false) end
	IconBars.Pin({ entry.key }, barIndex)
end

local function ConfirmModule(value)
	local message = 'Turning the minimap module off needs a UI reload to put everything back.'
	if value then message = 'Turning the minimap module on needs a UI reload.' end
	Modals.Confirm({
		parent = Window().frame,
		title = 'Reload required',
		message = message,
		confirmText = 'Reload now',
		cancelText = 'Cancel',
		laterText = 'Later',
		onConfirm = function()
			BUI.SetModuleEnabled('minimap', value)
			BUI.Reload()
		end,
		onLater = function()
			BUI.SetModuleEnabled('minimap', value)
			Repaint()
		end,
		onCancel = Repaint,
	})
end

-- map pixels to preview pixels, on whole ones so the lines stay sharp
local function PreviewPixels(card, value)
	return math.round(value * card.uiScale / card.pixel) * card.pixel
end

local function PreviewMeasure(card, value)
	if value == 0 then return 0 end
	local pixels = math.max(card.pixel, PreviewPixels(card, math.abs(Pixel.Scale(value))))
	return value < 0 and -pixels or pixels
end

local function PlaceStage(card, shiftX, shiftY)
	local stage = card.stage
	card.shiftX, card.shiftY = shiftX, shiftY
	local left = math.round((card:GetWidth() - stage:GetWidth()) / 2 + shiftX)
	local top = math.round((card:GetHeight() - stage:GetHeight()) / 2 - shiftY)
	stage:ClearAllPoints()
	stage:SetPoint('TOPLEFT', card, 'TOPLEFT', left, -top)
end

local function FollowCursor(frame, Move)
	local scale = frame:GetEffectiveScale()
	local startX, startY = GetCursorPosition()
	frame:SetScript('OnUpdate', function()
		local x, y = GetCursorPosition()
		Move((x - startX) / scale, (y - startY) / scale)
	end)
end

local function BuildMap(card)
	local stage = card.stage
	card.border = CreateFrame('Frame', nil, stage)
	card.border:SetPoint('CENTER')
	local borderFill = card.border:CreateTexture(nil, 'BACKGROUND', nil, -1)
	borderFill:SetAllPoints()
	borderFill:SetColorTexture(0, 0, 0, 1)

	local map = CreateFrame('Frame', nil, stage)
	map:SetSize(PREVIEW.map, PREVIEW.map)
	map:SetPoint('CENTER')
	map:SetFrameLevel(stage:GetFrameLevel() + 2)
	map:SetClipsChildren(true)
	local picture = map:CreateTexture(nil, 'BACKGROUND')
	picture:SetAllPoints()
	picture:SetTexture(PREVIEW_PICTURE)
	card.map = map

	local overlay = CreateFrame('Frame', nil, map)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(map:GetFrameLevel() + 2)
	local vignette = overlay:CreateTexture(nil, 'ARTWORK', nil, 2)
	vignette:SetAllPoints(map)
	vignette:SetTexture('Interface\\FullScreenTextures\\LowHealth')
	vignette:SetBlendMode('BLEND')
	vignette:SetVertexColor(0, 0, 0, 0.45)
end

local function BuildGhostButton(card, kit)
	local button = CreateFrame('Button', nil, card)
	button:SetPoint('TOPRIGHT', -GHOST.inset, -GHOST.inset)
	button:SetFrameLevel(card.stage:GetFrameLevel() + 20)
	local edges = kit.Box(button, 'input', 'inputEdge')
	local glyph = button:CreateTexture(nil, 'ARTWORK')
	Widget.SetGlyph(glyph, BUILib.GetLibMedia('eye'))
	glyph:SetSize(GHOST.glyph, GHOST.glyph)
	glyph:SetPoint('LEFT', GHOST.pad, 0)
	local label = Window():Text(button, 'Show inactive icons', 11, 'text')
	label:SetPoint('LEFT', glyph, 'RIGHT', GHOST.gap, 0)
	button:SetSize(Widget.EvenSize(GHOST.pad * 2 + GHOST.glyph + GHOST.gap + label:GetStringWidth()), GHOST.height)

	function card:PaintGhostButton()
		for _, edge in ipairs(edges) do Window():Paint(edge, showInactive and 'accent' or 'inputEdge') end
		Window():Paint(glyph, showInactive and 'accent' or 'text')
	end
	card:PaintGhostButton()

	button:SetScript('OnEnter', function() Widget.ShowTip(button, 'Also draw the icons that are not on the map right now') end)
	button:SetScript('OnLeave', Widget.HideTip)
	button:SetScript('OnClick', function()
		showInactive = not showInactive
		card:PaintGhostButton()
		card:UpdatePreview()
	end)
end

local function Dash(tile, index)
	local dash = tile.dashes[index]
	if dash then return dash end

	dash = tile:CreateTexture(nil, 'BORDER')
	dash:SetColorTexture(unpack(GHOST.edge))
	tile.dashes[index] = dash
	return dash
end

local function DashLine(tile, count, corner, size, horizontal, pixel)
	for offset = 0, size - pixel, DASH.step * pixel do
		count = count + 1
		local dash = Dash(tile, count)
		local length = math.min(DASH.length * pixel, size - offset)
		dash:ClearAllPoints()
		if horizontal then
			dash:SetSize(length, pixel)
			dash:SetPoint(corner, tile, corner, offset, 0)
		else
			dash:SetSize(pixel, length)
			dash:SetPoint(corner, tile, corner, 0, -offset)
		end
		dash:Show()
	end
	return count
end

-- size 0 draws none and hides the old ones
local function DrawDashes(tile, size, pixel)
	local count = DashLine(tile, 0, 'TOPLEFT', size, true, pixel)
	count = DashLine(tile, count, 'BOTTOMLEFT', size, true, pixel)
	count = DashLine(tile, count, 'TOPLEFT', size, false, pixel)
	count = DashLine(tile, count, 'TOPRIGHT', size, false, pixel)
	for index = count + 1, #tile.dashes do tile.dashes[index]:Hide() end
end

local function InsetByPixel(region, pixel)
	region:SetPoint('TOPLEFT', pixel, -pixel)
	region:SetPoint('BOTTOMRIGHT', -pixel, pixel)
end

local function BarTile(frame, index)
	local tile = frame.tiles[index]
	if tile then return tile end

	tile = CreateFrame('Frame', nil, frame, 'BackdropTemplate')
	Widget.HairlineBackdrop(tile)
	local clip = CreateFrame('Frame', nil, tile)
	Widget.KeepHairline(clip, InsetByPixel)
	clip:SetClipsChildren(true)
	tile.art = CreateFrame('Frame', nil, clip)
	tile.art:SetPoint('CENTER')
	tile.icon = tile.art:CreateTexture(nil, 'ARTWORK')
	tile.icon:SetAllPoints()
	tile.dots = tile:CreateTexture(nil, 'ARTWORK')
	tile.dots:SetPoint('CENTER')
	tile.dots:SetTexture(BUILib.GetLibMedia('more'))
	tile.dashes = {}
	frame.tiles[index] = tile
	return tile
end

-- the map icons bring their own art size, addon icons fill the tile up to its edge
local function ArtSize(entry, size)
	local zoom = IconBars.Zoom(entry.key)
	if entry.hideKey then return size * zoom * MinimapModule.IndicatorArtShare(entry.key) end
	return (size - 2) * zoom
end

local function PaintTile(card, tile, entry, bar, size)
	tile:SetSize(size, size)
	tile.art:SetShown(entry ~= nil)
	if entry then
		local artSize = ArtSize(entry, size)
		tile.art:SetSize(artSize, artSize)
		ApplyArt(tile.icon, entry)
	end

	local isGhost = entry ~= nil and not entry.live
	local isFilled = bar.background and not isGhost
	local red, green, blue, alpha = unpack(bar.tileColor)
	tile:SetBackdropColor(red, green, blue, isFilled and alpha or 0)
	tile:SetBackdropBorderColor(0, 0, 0, isFilled and 1 or 0)
	tile.art:SetAlpha(isGhost and GHOST.alpha or 1)
	DrawDashes(tile, isGhost and size or 0, card.pixel)
end

local function IsDrawn(entry)
	if showInactive then return not IsDimmed(entry) end
	return entry.live
end

local function BarEntries(bar, byKey, placed, Wanted)
	local entries = {}
	for _, key in ipairs(bar.items) do
		local entry = byKey[key]
		if entry and not placed[key] and (not Wanted or Wanted(entry)) then
			entries[#entries + 1] = entry
			placed[key] = true
		end
	end
	return entries
end

-- what each bar draws, and how many icons are left for the flyout
local function Placement()
	local icons = Catalog()
	local byKey, placed, lists = ByKey(icons), {}, {}
	for index, bar in ipairs(IconBars.List()) do
		lists[index] = BarEntries(bar, byKey, placed, function(entry)
			return IsDrawn(entry) and not IconBars.Parked(bar, entry.key)
		end)
	end

	local loose = 0
	for _, entry in ipairs(icons) do
		if IsDrawn(entry) and not placed[entry.key] then loose = loose + 1 end
	end
	return lists, loose
end

local DrawBars

local function StartBarDrag(frame)
	local card = frame.card
	local bar = IconBars.List()[frame.index]
	local baseX, baseY = bar.offsetX, bar.offsetY
	local lists, loose = Placement()
	editing = frame.index
	FollowCursor(frame, function(movedX, movedY)
		local x = ClampOffset(math.round(baseX + movedX / card.uiScale))
		local y = ClampOffset(math.round(baseY + movedY / card.uiScale))
		if x == bar.offsetX and y == bar.offsetY then return end

		ShiftBar(bar, x, y)
		DrawBars(card, lists, loose)
	end)
end

local function StopBarDrag(frame)
	frame:SetScript('OnUpdate', nil)
	IconBars.Refresh()
	SelectBar(frame.index)
end

local function BarFrame(card, index)
	local frame = card.bars[index]
	if frame then return frame end

	frame = CreateFrame('Button', nil, card.stage)
	frame.card = card
	frame.index = index
	frame.tiles = {}
	frame:SetFrameLevel(card.map:GetFrameLevel() + 12)
	frame:RegisterForDrag('LeftButton')
	frame:SetScript('OnDragStart', StartBarDrag)
	frame:SetScript('OnDragStop', StopBarDrag)
	frame:SetScript('OnClick', function() OpenBar(index) end)
	frame:SetScript('OnEnter', function()
		Widget.ShowTip(frame, IconBars.List()[index].name .. '  |  Click to edit it, drag to move it')
	end)
	frame:SetScript('OnLeave', Widget.HideTip)
	card.bars[index] = frame
	return frame
end

local function DrawBar(card, barIndex, layout, entries, dots, room)
	local bar = IconBars.List()[barIndex]
	local frame = BarFrame(card, barIndex)
	local edge = IconBars.Arrange(bar, #layout.slots, function(value) return PreviewMeasure(card, value) end, room)
	local x = edge.x + PreviewPixels(card, layout.movedX)
	local y = edge.y + PreviewPixels(card, layout.movedY)
	local thinnest = 2 * card.pixel
	frame:SetSize(math.max(thinnest, PreviewPixels(card, layout.width)), math.max(thinnest, PreviewPixels(card, layout.height)))
	frame:ClearAllPoints()
	frame:SetPoint(layout.corner, card.map, layout.mapPoint, x, y)

	local size = PreviewPixels(card, layout.size)
	for index, slot in ipairs(layout.slots) do
		local tile = BarTile(frame, index)
		PaintTile(card, tile, entries[index - dots], bar, size)
		tile.dots:SetShown(index <= dots)
		tile.dots:SetSize(size * 0.7, size * 0.7)
		tile:ClearAllPoints()
		tile:SetPoint(layout.corner, frame, layout.corner, PreviewPixels(card, slot[1]), PreviewPixels(card, slot[2]))
		tile:Show()
	end
	for index = #layout.slots + 1, #frame.tiles do frame.tiles[index]:Hide() end
	frame:Show()
end

function DrawBars(card, lists, loose)
	local bars = IconBars.List()
	local home = loose > 0 and IconBars.Home()
	local mapScale = Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local room = Minimap:GetWidth() * mapScale

	local layouts = {}
	for index, bar in ipairs(bars) do
		local count = #lists[index] + (index == home and 1 or 0)
		-- the one being edited shows even when it's empty
		if not bar.hidden and (count > 0 or index == editing) then
			layouts[index] = IconBars.Arrange(bar, math.max(1, count), Pixel.Scale, room)
		end
	end
	IconBars.Settle(bars, layouts, room, Minimap:GetHeight() * mapScale)

	for index = 1, IconBars.MAX do
		if layouts[index] then
			DrawBar(card, index, layouts[index], lists[index], index == home and 1 or 0, room)
		elseif card.bars[index] then
			card.bars[index]:Hide()
		end
	end
end

local function TextDragger(card, mapText)
	local xKey, yKey = mapText.key .. 'X', mapText.key .. 'Y'
	local button = CreateFrame('Button', nil, card.textLayer)
	button:SetFrameLevel(card.textLayer:GetFrameLevel() + 5)
	button:SetPoint('CENTER', card.labels[mapText.key], 'CENTER')
	button:RegisterForDrag('LeftButton')
	local glow = button:CreateTexture(nil, 'BACKGROUND')
	glow:SetTexture('Interface\\Buttons\\WHITE8x8')
	glow:SetAllPoints()
	glow:SetVertexColor(1, 1, 1, 0)

	button:SetScript('OnDragStart', function()
		local settings = Interface()
		local baseX, baseY = settings[xKey], settings[yKey]
		FollowCursor(button, function(movedX, movedY)
			settings[xKey] = math.clamp(math.round(baseX + movedX / card.scale), -TEXT_OFFSET, TEXT_OFFSET)
			settings[yKey] = math.clamp(math.round(baseY + movedY / card.scale), -TEXT_OFFSET, TEXT_OFFSET)
			card:DrawTexts()
		end)
	end)
	button:SetScript('OnDragStop', function()
		button:SetScript('OnUpdate', nil)
		mapText.Refresh()
		Repaint()
	end)
	button:SetScript('OnEnter', function()
		glow:SetVertexColor(1, 1, 1, 0.12)
		Widget.ShowTip(button, mapText.name .. '  |  Drag to move')
	end)
	button:SetScript('OnLeave', function()
		glow:SetVertexColor(1, 1, 1, 0)
		Widget.HideTip()
	end)
	return button
end

local function BuildBanner(card)
	local banner = CreateFrame('Frame', nil, card.textLayer)
	banner.background = banner:CreateTexture(nil, 'BACKGROUND')
	banner.background:SetPoint('CENTER')
	banner.border = banner:CreateTexture(nil, 'ARTWORK')
	banner.border:SetPoint('CENTER')
	banner.mark = banner:CreateTexture(nil, 'ARTWORK', nil, 1)
	card.banner = banner
end

local function BuildTexts(card)
	card.textLayer = CreateFrame('Frame', nil, card.stage)
	card.textLayer:SetAllPoints(card.map)
	card.textLayer:SetFrameLevel(card.map:GetFrameLevel() + 3)
	BuildBanner(card)
	card.labels, card.draggers = {}, {}
	for _, mapText in ipairs(MAP_TEXTS) do
		card.labels[mapText.key] = card.textLayer:CreateFontString(nil, 'OVERLAY')
		card.draggers[mapText.key] = TextDragger(card, mapText)
	end
end

local function CopyAtlas(texture, source, scale)
	texture:SetAtlas(source:GetAtlas(), true)
	texture:SetSize(texture:GetWidth() * scale, texture:GetHeight() * scale)
end

local function DrawBanner(card)
	local settings = Interface()
	local banner = card.banner
	local live = _G.MinimapCluster.InstanceDifficulty
	local art = live.Default
	local scale = card.scale * settings.minimapDifficultyIconScale / 100
	CopyAtlas(banner.background, art.Background, scale)
	CopyAtlas(banner.border, art.Border, scale)
	CopyAtlas(banner.mark, art.MythicTexture, scale)
	banner.mark:ClearAllPoints()
	banner.mark:SetPoint('TOP', -art.rightPadding / 2 * scale, -art.topPadding * scale)

	local anchor = settings.minimapDifficultyIconAnchor
	local _, insetX, insetY = MinimapModule.TextSpot(anchor)
	local x = (settings.minimapDifficultyIconX + insetX) * card.scale
	local y = (settings.minimapDifficultyIconY + insetY) * card.scale
	banner:SetSize(live:GetWidth() * scale, live:GetHeight() * scale)
	banner:ClearAllPoints()
	banner:SetPoint(anchor, card.map, anchor, x, y)
end

-- the real ones sit in the middle of a box, so half of that comes on top
local function PlaceLabel(card, key, forcedSide)
	local settings = Interface()
	local anchor = settings[key .. 'Anchor']
	local side, insetX, insetY = MinimapModule.TextSpot(anchor)
	side = forcedSide or side
	if insetY > 0 then insetY = insetY + MinimapModule.TEXT_BOX_HEIGHT / 2 end
	if insetY < 0 then insetY = insetY - MinimapModule.TEXT_BOX_HEIGHT / 2 end

	local label = card.labels[key]
	local x = (settings[key .. 'X'] + insetX) * card.scale
	local y = (settings[key .. 'Y'] + insetY) * card.scale
	label:ClearAllPoints()
	label:SetPoint(side, card.map, anchor, x, y)
	label:SetJustifyH(side)
end

local function DrawLabel(card, key, text, shown, forcedSide)
	local settings = Interface()
	local label, dragger = card.labels[key], card.draggers[key]
	Pixel.ApplyFont(label, settings[key .. 'Size'] * card.scale, BUI.GetFontByName(settings[key .. 'Font']))
	label:SetText(text)
	label:SetShown(shown)
	PlaceLabel(card, key, forcedSide)
	dragger:SetSize(math.max(PREVIEW.minDrag, label:GetStringWidth() + 10), PREVIEW.dragHeight)
	dragger:SetShown(shown)
	return label
end

local function DrawTexts(card)
	local settings = Interface()
	local clock = DrawLabel(card, 'minimapClock', date('%H:%M'), settings.minimapClock)
	local clockColor = settings.minimapClockColor
	clock:SetTextColor(clockColor.r, clockColor.g, clockColor.b, 0.9)

	local zone = DrawLabel(card, 'minimapZone', GetMinimapZoneText(), settings.minimapZone)
	local zoneColor = settings.minimapZoneColor
	if settings.minimapZoneColorCustom then
		zone:SetTextColor(zoneColor.r, zoneColor.g, zoneColor.b, 0.9)
	else
		zone:SetTextColor(1, 0.82, 0, 0.6)
	end

	local shown = not settings.minimapHideDifficulty
	local asBanner = settings.minimapDifficultyStyle == 'icon'
	local sample, color = MinimapModule.DifficultySample()
	local difficulty = DrawLabel(card, 'minimapDifficulty', sample, shown and not asBanner, MinimapModule.DifficultySide())
	difficulty:SetTextColor(color[1], color[2], color[3], 0.9)
	card.banner:SetShown(shown and asBanner)
	if shown and asBanner then DrawBanner(card) end
end

local function BuildTextBar(card)
	local textBar = CreateFrame('Frame', nil, card.stage)
	textBar:SetFrameLevel(card.map:GetFrameLevel() + 10)
	textBar:Hide()
	textBar.fill = textBar:CreateTexture(nil, 'BACKGROUND')
	textBar.fill:SetAllPoints()
	textBar.sizer = textBar:CreateFontString(nil, 'ARTWORK')
	textBar.sizer:SetAlpha(0)
	textBar.parts = {}
	card.textBar = textBar
end

local function TextPart(textBar, index)
	local part = textBar.parts[index]
	if part then return part end

	part = textBar:CreateFontString(nil, 'OVERLAY')
	part:SetWordWrap(false)
	part:SetJustifyV('MIDDLE')
	textBar.parts[index] = part
	return part
end

local function WriteParts(card, config, texts)
	local textBar = card.textBar
	local fontPath = BUI.GetModuleFont(config)
	local fontSize = math.max(PREVIEW.minFont, math.round(config.fontSize * card.uiScale))
	Pixel.ApplyFont(textBar.sizer, fontSize, fontPath)

	local widths = {}
	for index, text in ipairs(texts) do
		textBar.sizer:SetText(text)
		widths[index] = math.ceil(textBar.sizer:GetStringWidth())
		local part = TextPart(textBar, index)
		Pixel.ApplyFont(part, fontSize, fontPath)
		part:SetText(text)
		part:Show()
	end
	for index = #texts + 1, #textBar.parts do textBar.parts[index]:Hide() end
	return widths
end

local function StackParts(card, config, widths, width, height)
	local layout, textBar = Datatext.LAYOUT, card.textBar
	local lineHeight = PreviewMeasure(card, config.fontSize + layout.lineExtra)
	local column = Datatext.LayoutColumn(widths, {
		spacing = PreviewMeasure(card, config.spacing),
		inset = PreviewMeasure(card, layout.columnInset),
		lineHeight = lineHeight,
		width = width,
		height = height,
	})
	for index = 1, #widths do
		local part = textBar.parts[index]
		part:ClearAllPoints()
		part:SetPoint('TOPLEFT', textBar, 'TOPLEFT', column.left, -column.tops[index])
		part:SetSize(column.lineWidth, lineHeight)
		part:SetJustifyH(config.align == 'SPREAD' and 'CENTER' or config.align)
	end
	return column.width, column.height
end

local function LineUpParts(card, config, widths, width, height)
	local layout, textBar = Datatext.LAYOUT, card.textBar
	height = height or PreviewMeasure(card, layout.rowHeight)
	local cells, rowWidth = Datatext.LayoutRow(widths, {
		spacing = PreviewMeasure(card, config.spacing),
		inset = PreviewMeasure(card, layout.rowInset),
		align = config.align,
		width = width,
	})
	for index, cell in ipairs(cells) do
		local part = textBar.parts[index]
		part:ClearAllPoints()
		part:SetPoint('LEFT', textBar, 'LEFT', math.round(cell.left), 0)
		part:SetSize(widths[index] + 1, height)
		part:SetJustifyH('LEFT')
	end
	return rowWidth, height
end

local function PlaceTextBar(card, config, anchor, width, height)
	local textBar = card.textBar
	local gap = PreviewMeasure(card, config.gap)
	local isInside = config.anchor == 'INSIDE_TOP' or config.anchor == 'INSIDE_BOTTOM'
	local shift = isInside and 0 or -0.5
	PlaceStage(card, shift * anchor.offsetX * (width + gap), shift * anchor.offsetY * (height + gap))
	textBar:SetSize(width, height)
	textBar:ClearAllPoints()
	textBar:SetPoint(anchor.selfPoint, card.border, anchor.minimapPoint, anchor.offsetX * gap, anchor.offsetY * gap)

	local fill, edge = config.bgColor, config.borderColor
	textBar.fill:SetColorTexture(fill.r, fill.g, fill.b, config.bgAlpha)
	Pixel.ApplyBorder(textBar, 1, edge.r, edge.g, edge.b, config.border and edge.a or 0)
end

local function DrawTextBar(card)
	local config = Datatext.GetMinimapDB()
	local isOn = Datatext.ModuleEnabled() and config.enabled
	local texts = isOn and Datatext.BuildTexts(config, 'Sample') or {}
	card.textBar:SetShown(#texts > 0)
	if #texts == 0 then return PlaceStage(card, 0, 0) end

	-- the side along the map is as long as the map, 0 on the other one fits the text
	local anchor = Datatext.MINIMAP_ANCHORS[config.anchor] or Datatext.MINIMAP_ANCHORS.BOTTOM
	local mapSide = card.border:GetWidth()
	local width = config.width > 0 and PreviewMeasure(card, config.width) or nil
	local height = config.height > 0 and PreviewMeasure(card, config.height) or nil
	if anchor.fullWidth then width = mapSide else height = mapSide end

	local PlaceParts = config.orientation == 'VERTICAL' and StackParts or LineUpParts
	PlaceTextBar(card, config, anchor, PlaceParts(card, config, WriteParts(card, config, texts), width, height))
end

local function UpdatePreview(card)
	card.scale = PREVIEW.map / Minimap:GetWidth()
	card.uiScale = card.scale * UIParent:GetEffectiveScale() / Minimap:GetEffectiveScale()
	card.pixel = Widget.OnePixel(card.stage)

	local borderedSize = PREVIEW.map + PreviewMeasure(card, Interface().minimapBorderWidth) * 2
	card.border:SetSize(borderedSize, borderedSize)
	DrawBars(card, Placement())
	card:DrawTexts()
	DrawTextBar(card)
end

local function BuildPreview(band, kit)
	local card = CreateFrame('Frame', nil, band)
	card:SetAllPoints()
	card.UpdatePreview = UpdatePreview
	card.DrawTexts = DrawTexts
	card.bars = {}
	card.stage = CreateFrame('Frame', nil, card)
	card.stage:SetSize(PREVIEW.map + PREVIEW.margin, PREVIEW.map + PREVIEW.margin)
	card.stage:SetFrameLevel(card:GetFrameLevel() + 5)
	PlaceStage(card, 0, 0)

	BuildMap(card)
	BuildGhostButton(card, kit)
	BuildTexts(card)
	BuildTextBar(card)

	local ticker
	card:SetScript('OnSizeChanged', function() PlaceStage(card, card.shiftX, card.shiftY) end)
	card:SetScript('OnShow', function()
		showInactive = false
		card:PaintGhostButton()
		card:UpdatePreview()
		ticker = C_Timer.NewTicker(PREVIEW.tick, function() card:UpdatePreview() end)
	end)
	card:SetScript('OnHide', function()
		if ticker then ticker:Cancel() end
		ticker = nil
	end)
	card:UpdatePreview()
	return card
end

-- the reset links swap the profile for a fresh one, so these ask for it every time
local function MapOption(key, Refresh, option)
	option.get = function() return Interface()[key] end
	option.set = function(value)
		Interface()[key] = value
		Refresh()
	end
	return option
end

local function ShippedMapSize()
	local scale = BUI.ShippedRead(function() return Interface().minimapScale end)
	return scale and MinimapModule.SizePixelsAt(scale)
end

local function MapDistance(axis, longest, middleLabel)
	return {
		label = longest, step = 1,
		labelNow = function() return WALL_LABELS[MinimapModule.WallOf(axis)] or middleLabel end,
		range = function()
			local least, most = MinimapModule.GetRange(axis)
			return math.ceil(least), math.floor(most)
		end,
		get = function() return math.round(MinimapModule.GetDistance(axis)) end,
		set = function(value) MinimapModule.SetDistance(axis, value) end,
	}
end

local function MapPlaceTool()
	return Kit.Position({
		{
			label = 'Spot', entries = MAP_SPOTS,
			get = MinimapModule.GetSpot, set = MinimapModule.SetSpot,
		},
		MapDistance(MinimapModule.ACROSS, 'From the right', 'Left or right'),
		MapDistance(MinimapModule.DOWN, 'From the bottom', 'Up or down'),
	})
end

local function MapLookTool()
	return { title = 'Minimap', options = {
		{
			label = 'Size in pixels', min = 100, max = 600, step = 1, default = ShippedMapSize,
			get = MinimapModule.GetSizePixels, set = MinimapModule.SetSizePixels,
		},
		{
			label = 'Border width', min = 0, max = 10, step = 1,
			get = function() return Interface().minimapBorderWidth end,
			set = MinimapModule.SetBorderWidth,
		},
		MapOption('rotateMinimap', function()
			MinimapModule.ToggleRotation(Interface().rotateMinimap)
		end, { label = 'Rotate with you', separator = true }),
		{ label = 'Hide the BluUI button', get = BUI.IsMinimapButtonHidden, set = BUI.SetMinimapButtonHidden },
	} }
end

local function MapBoard(ui, parent, width)
	local board = BUI.FullResetBoard(ui, ui.Board(parent, width, { compact = true, title = 'Map' }))
	board:AddTools('Minimap', 'Size, border, rotation and where it sits', { MapPlaceTool(), MapLookTool() }, RefreshPreview)
	return board
end

local function PickerMatches(picker, entry)
	if picker.tab == 2 and not entry.hideKey then return false end
	if picker.tab == 3 and entry.hideKey then return false end
	return picker.query == '' or entry.name:lower():find(picker.query, 1, true) ~= nil
end

local function PickerEye(picker, row)
	local ui = picker.ui
	local eye = CreateFrame('Button', nil, row)
	eye:SetSize(22, 22)
	eye:SetPoint('RIGHT', -6, 0)
	eye.glyph = ui.Glyph(eye, 'eye', 14, 'muted')
	eye.glyph:SetPoint('CENTER')
	eye:SetScript('OnEnter', function() Widget.ShowTip(eye, row.entry.hidden and 'Show it again' or 'Hide it everywhere') end)
	eye:SetScript('OnLeave', Widget.HideTip)
	eye:SetScript('OnClick', function()
		SetHidden(row.entry, not row.entry.hidden)
		picker:Changed()
	end)
	return eye
end

local function PickerRow(picker, index)
	local row = picker.rows[index]
	if row then return row end

	local ui, list = picker.ui, picker.scroll.child
	row = CreateFrame('Button', nil, list)
	row:SetSize(list:GetWidth(), PICKER.row)
	row:SetPoint('TOPLEFT', 0, -(index - 1) * PICKER.row)
	ui.Hover(row)
	local box = CreateFrame('Frame', nil, row)
	box:SetSize(16, 16)
	box:SetPoint('LEFT', 8, 0)
	ui.Box(box, 'input', 'inputEdge')
	row.check = ui.Glyph(box, 'check', 10, 'accent', 'OVERLAY')
	row.check:SetPoint('CENTER')
	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(PICKER.icon, PICKER.icon)
	row.icon:SetPoint('LEFT', 34, 0)
	row.eye = PickerEye(picker, row)
	row.where = ui.Text(row, '', 11, 'muted')
	row.where:SetPoint('RIGHT', row.eye, 'LEFT', -GAP, 0)
	row.name = ui.Text(row, '', 12, 'text')
	row.name:SetPoint('LEFT', 60, 0)
	row.name:SetPoint('RIGHT', row.where, 'LEFT', -GAP, 0)
	row.name:SetWordWrap(false)

	row:SetScript('OnClick', function()
		local key = row.entry.key
		Pin(row.entry, IconBars.BarOf(key) ~= editing and editing or nil)
		picker:Changed()
	end)
	picker.rows[index] = row
	return row
end

local function WhereText(entry, barIndex)
	local bar = IconBars.List()[barIndex]
	if IsDimmed(entry) then return DimmedText(entry) end
	if not bar or IconBars.Parked(bar, entry.key) then return FLYOUT_TEXT end
	return barIndex == editing and 'On this bar' or bar.name
end

local function PaintPickerRow(row, entry, barIndex)
	row.entry = entry
	ApplyArt(row.icon, entry)
	PaintDimmed(row.icon, entry)
	row.name:SetText(entry.name)
	row.where:SetText(WhereText(entry, barIndex))
	row.check:SetShown(barIndex == editing)
	Widget.SetGlyph(row.eye.glyph, BUILib.GetLibMedia(entry.hidden and 'hide' or 'eye'))
	row:Show()
end

local function FillPicker(picker)
	local shown, onBar = 0, 0
	for _, entry in ipairs(Catalog()) do
		local barIndex = IconBars.BarOf(entry.key)
		if barIndex == editing then onBar = onBar + 1 end
		if PickerMatches(picker, entry) then
			shown = shown + 1
			PaintPickerRow(PickerRow(picker, shown), entry, barIndex)
		end
	end
	for index = shown + 1, #picker.rows do picker.rows[index]:Hide() end
	picker.empty:SetShown(shown == 0)
	picker.scroll:SetChildHeight(math.max(1, shown * PICKER.row))
	picker.count:SetText(('%d on this bar'):format(onBar))
end

local function PinWhere(picker, barIndex, Wanted)
	local keys = {}
	for _, entry in ipairs(Catalog()) do
		if Wanted(entry, IconBars.BarOf(entry.key) == editing) then keys[#keys + 1] = entry.key end
	end
	IconBars.Pin(keys, barIndex)
	picker:Changed()
end

local function PickerButtons(picker, frame, x, y)
	local ui = picker.ui
	local clear = ui.Button(frame, 'Clear the bar', 'control', function()
		PinWhere(picker, nil, function(_, isOnBar) return isOnBar end)
	end)
	clear:SetPoint('TOPRIGHT', -x, -y)
	local all = ui.Button(frame, 'Add all', 'control', function()
		PinWhere(picker, editing, function(entry, isOnBar)
			return PickerMatches(picker, entry) and not entry.hidden and not isOnBar
		end)
	end)
	all:SetPoint('RIGHT', clear, 'LEFT', -GAP, 0)
	picker.count = ui.Text(frame, '', 11, 'muted')
	picker.count:SetPoint('LEFT', frame, 'TOPLEFT', x, -(y + clear:GetHeight() / 2))
	return clear:GetHeight()
end

local function BuildPicker(picker, frame, x, y, width)
	local ui = picker.ui
	local search = ui.Search(frame, 'Search icons...', function(text)
		picker.query = text
		FillPicker(picker)
	end)
	search:SetPoint('TOPLEFT', x, -y)
	search:SetWidth(width)
	y = y + search:GetHeight() + GAP

	local tabs = CreateFrame('Frame', nil, frame)
	tabs:SetPoint('TOPLEFT', x, -y)
	tabs:SetSize(width, 1)
	local tabsHeight = ui.Tabs(tabs, 0, PICKER_TABS, function(index)
		picker.tab = index
		FillPicker(picker)
	end)
	y = y + tabsHeight + GAP

	picker.scroll = Widget.Unwrap(Controls.ScrollFrame(frame, width, PICKER.row * PICKER.rows + 8, width - 16))
	picker.scroll:SetPoint('TOPLEFT', x, -y)
	picker.empty = ui.Text(picker.scroll.child, 'Nothing matches.', 12, 'muted', width - 32)
	picker.empty:SetPoint('TOPLEFT', 8, -10)
	y = y + picker.scroll:GetHeight() + GAP
	frame:SetHeight(y + PickerButtons(picker, frame, x, y) + x)
end

local function PickerTool(ui)
	local picker = { ui = ui, rows = {}, tab = 1, query = '' }
	function picker:Changed()
		self.isChanged = true
		FillPicker(self)
	end

	local popover = {
		width = PICKER.width,
		build = function(...) BuildPicker(picker, ...) end,
		onShow = function() FillPicker(picker) end,
		-- the bar under it waits with its new rows until this closes
		onHide = function()
			if not picker.isChanged then return end
			picker.isChanged = false
			SelectBar(editing)
		end,
	}
	return { slot = 'input', build = function(parent)
		addIcons = ui.Button(parent, 'Add icons', 'control', function() ui.Popover(addIcons, popover) end, 'plus')
		return addIcons
	end }
end

local function BarOption(bar, key, option)
	option.get = function() return bar[key] end
	option.set = function(value) bar[key] = value end
	return option
end

local function BarPlaceTool(bar)
	local offset = { min = -BAR_OFFSET, max = BAR_OFFSET, step = 1 }
	return Kit.Position({
		{
			label = 'Anchor', entries = BAR_PLACES, width = 230,
			get = function() return strjoin(':', bar.corner, bar.grow, bar.outside and 'OUT' or 'IN') end,
			set = function(value)
				local corner, grow, side = strsplit(':', value)
				bar.corner, bar.grow, bar.outside = corner, grow, side == 'OUT'
				bar.offsetX, bar.offsetY = 0, 0
			end,
		},
		Kit.Pixels(Mixin({
			label = 'Horizontal',
			get = function() return bar.offsetX end,
			set = function(value) ShiftBar(bar, value, bar.offsetY) end,
		}, offset)),
		Kit.Pixels(Mixin({
			label = 'Vertical',
			get = function() return bar.offsetY end,
			set = function(value) ShiftBar(bar, bar.offsetX, value) end,
		}, offset)),
	})
end

local function SetHoldsFlyout(holds)
	if holds then return IconBars.SetHome(editing) end
	if IconBars.Home() ~= editing then return end

	for index, bar in ipairs(IconBars.List()) do
		if index ~= editing and not bar.hidden then return IconBars.SetHome(index) end
	end
end

local function DeleteBar()
	IconBars.Remove(editing)
	TidyLinks()
	SelectBar(math.max(1, editing - 1))
end

local function BarLookTool(bar)
	local options = {
		BarOption(bar, 'size', { label = 'Icon size', min = 12, max = 40, step = 1 }),
		BarOption(bar, 'spacing', { label = 'Spacing', min = -10, max = 10, step = 1 }),
		BarOption(bar, 'perLine', { label = 'Icons per line, 0 wraps where the map ends', min = 0, max = IconBars.MAX_PER_LINE, step = 1 }),
		BarOption(bar, 'background', { label = 'Background behind each icon' }),
		{
			kind = 'swatch', label = 'Tile color', opacity = true,
			get = function() return unpack(bar.tileColor) end,
			set = function(red, green, blue, alpha) bar.tileColor = { red, green, blue, alpha } end,
		},
		{
			label = 'Show this bar',
			get = function() return not bar.hidden end,
			set = function(value) bar.hidden = not value or nil end,
		},
	}
	if #IconBars.List() > 1 then
		tAppendAll(options, {
			{ label = 'Holds the flyout', get = function() return IconBars.Home() == editing end, set = SetHoldsFlyout },
			{
				label = 'Moves with other linked bars',
				get = function() return bar.linked == true end,
				set = function(value) SetLinked(bar, value) end,
			},
			{
				kind = 'button', label = 'Delete this bar', text = 'Delete', style = 'control',
				tooltip = 'Its icons go to the flyout', onClick = DeleteBar,
			},
		})
	end
	return { title = 'Bar look', options = options }
end

local function BarHeading(ui, board, bar)
	local heading = board:AddHeading(HEADING.height)
	local name = ui.Text(heading, '', HEADING.font, 'text', nil, 'title')
	name:SetPoint('LEFT')
	name:SetWordWrap(false)
	local function ShowName()
		name:SetText(bar.name)
		name:SetWidth(math.min(HEADING.longest, math.ceil(name:GetUnboundedStringWidth())))
	end
	ShowName()

	local nameOption = {
		kind = 'input', label = 'Name', placeholder = 'Bar name',
		get = function() return bar.name end,
		set = function(value)
			value = strtrim(value)
			if value ~= '' then bar.name = value end
		end,
	}
	local rename = ui.Tool(heading, { icon = 'pencil', title = 'Rename', fromLeft = true, options = { nameOption } }, function()
		ShowName()
		IconBarsChanged()
	end)
	rename:SetPoint('LEFT', name, 'RIGHT', GAP, 0)

	local tools = ui.Tools(heading, { PickerTool(ui), BarPlaceTool(bar), BarLookTool(bar) }, IconBarsChanged)
	tools.Place(tools.widths)
end

local function HideTool(ui, entry)
	return { slot = 'icon', icon = 'eye', build = function(parent)
		local button = ui.IconButton(parent, 'eye', 'Show or hide this icon everywhere', function()
			SetHidden(entry, not entry.hidden)
			RefreshPreview()
			Repaint()
		end)
		ui.Bind(button, function() Widget.SetGlyph(button.glyph, BUILib.GetLibMedia(entry.hidden and 'hide' or 'eye')) end)
		return button
	end }
end

local function IconTools(ui, bar, entry)
	local zoom = Interface().iconBars.zoom
	return {
		{
			kind = 'choice', slot = 'button', width = 120, choices = PLACE_CHOICES,
			get = function() return IconBars.Parked(bar, entry.key) end,
			set = function(parked) IconBars.Park(bar, entry.key, parked) end,
		},
		{ title = entry.name, options = { {
			label = 'Zoom in percent', min = 50, max = 200, step = 5,
			get = function() return zoom[entry.key] or 100 end,
			set = function(value) zoom[entry.key] = value end,
		} } },
		HideTool(ui, entry),
		{ icon = 'x', tooltip = 'Take it off this bar', onClick = function()
			Pin(entry)
			SelectBar(editing)
		end },
	}
end

local function PaintIconRow(ui, row, entry)
	local choice, cog, eye, remove = unpack(row.controls)
	local fill = ui.Fill(row, 'panel', 'BACKGROUND', 1)
	fill:SetPoint('TOPLEFT')
	fill:SetPoint('BOTTOMRIGHT', 0, ICON_ROW.gap)
	local status = ui.Text(row, '', 11, 'muted')
	status:SetPoint('RIGHT', choice, 'LEFT', -GAP, 0)
	ApplyArt(row.icon, entry)
	Window():Paint(row.place, 'text')
	ui.Bind(row.icon, function()
		PaintDimmed(row.icon, entry)
		status:SetText(DimmedText(entry) or '')
	end)

	function row.onHover(hovered)
		for _, button in ipairs({ cog, eye, remove }) do button:SetAlpha(hovered and 1 or ICON_ROW.dimmed) end
	end
	row.onHover(false)
end

-- icons whose addon isn't loaded keep their place, behind the rest
local function SaveOrder(bar, entries, byKey)
	local items = {}
	for index, entry in ipairs(entries) do items[index] = entry.key end
	for _, key in ipairs(bar.items) do
		if not byKey[key] then items[#items + 1] = key end
	end
	bar.items = items
	IconBarsChanged()
end

local function IconsBoard(ui, parent, width, page)
	local board = ui.Board(parent, width, { compact = true, striped = false, dragRow = ICON_ROW.height })
	local bar = EditingBar()
	local byKey = ByKey(Catalog())
	local entries = BarEntries(bar, byKey, {})
	BarHeading(ui, board, bar)
	if #entries == 0 then
		board:AddRow('Nothing on this bar yet, add icons above')
		return board
	end

	board:DragList(function(index, delta, count)
		Layout.ShiftBlock(entries, index, delta, count)
		page:Resize()
	end, function() SaveOrder(bar, entries, byKey) end)
	for _, entry in ipairs(entries) do
		local row = board:AddDragTools(entry.name, nil, entry.art, IconTools(ui, bar, entry), IconBarsChanged)
		PaintIconRow(ui, row, entry)
	end
	return board
end

local function TextPlaceTool(key, Refresh)
	local function Offset(label, offsetKey)
		return Kit.Pixels(MapOption(offsetKey, Refresh, { label = label, min = -TEXT_OFFSET, max = TEXT_OFFSET, step = 1 }))
	end

	local anchorKey, xKey, yKey = key .. 'Anchor', key .. 'X', key .. 'Y'
	return Kit.Position({
		{
			label = 'Anchor', entries = BUI.C.ANCHOR_POINT_OPTIONS,
			get = function() return Interface()[anchorKey] end,
			set = function(value)
				local settings = Interface()
				-- old offsets make no sense from a new corner
				settings[anchorKey], settings[xKey], settings[yKey] = value, 0, 0
				Refresh()
			end,
		},
		Offset('Horizontal', xKey),
		Offset('Vertical', yKey),
	})
end

local function TextLookTool(title, key, Refresh, color)
	return { icon = 'text', title = title, options = {
		MapOption(key .. 'Font', Refresh, { label = 'Font', entries = fonts, width = MENU_WIDTH }),
		MapOption(key .. 'Size', Refresh, { label = 'Size', min = 8, max = 24, step = 1 }),
		color,
	} }
end

local function TextColor(key, Refresh)
	return {
		kind = 'swatch', label = 'Text color',
		get = function()
			local color = Interface()[key]
			return color.r, color.g, color.b, 1
		end,
		set = function(red, green, blue)
			Interface()[key] = { r = red, g = green, b = blue }
			Refresh()
		end,
	}
end

local function AddClock(board)
	local Refresh = MinimapModule.RefreshClock
	board:AddTools('Clock', 'The time in the corner of the map', {
		TextLookTool('Clock', 'minimapClock', Refresh, TextColor('minimapClockColor', Refresh)),
		TextPlaceTool('minimapClock', Refresh),
		{ title = 'Clock', options = {
			MapOption('minimapClock24h', Refresh, { label = '24-hour' }),
			MapOption('minimapClockServer', Refresh, { label = 'Server time' }),
		} },
		MapOption('minimapClock', Refresh, {}),
	}, RefreshPreview)
end

local function AddZone(board)
	local Refresh = MinimapModule.RefreshZoneText
	local color = TextColor('minimapZoneColor', function()
		Interface().minimapZoneColorCustom = true
		Refresh()
	end)
	board:AddTools('Zone name', 'The zone you are in, at the top of the map', {
		TextLookTool('Zone name', 'minimapZone', Refresh, color),
		TextPlaceTool('minimapZone', Refresh),
		{ title = 'Zone name', options = {
			MapOption('minimapZoneColorCustom', Refresh, { label = 'Your own color, off colors by zone type' }),
		} },
		MapOption('minimapZone', Refresh, {}),
	}, RefreshPreview)
end

-- letters and icon each keep their own size and spot
local function DifficultyLook(Refresh)
	if Interface().minimapDifficultyStyle == 'letters' then
		return TextLookTool('Difficulty', 'minimapDifficulty', Refresh), TextPlaceTool('minimapDifficulty', Refresh)
	end
	return { icon = 'resize', title = 'Difficulty', options = {
		MapOption('minimapDifficultyIconScale', Refresh, { label = 'Size %', min = 50, max = 200, step = 5 }),
	} }, TextPlaceTool('minimapDifficultyIcon', Refresh)
end

local function AddDifficulty(board)
	local Refresh = MinimapModule.RefreshDifficulty
	local look, place = DifficultyLook(Refresh)
	board:AddTools('Difficulty', 'Letters like M+10 or H25, or the instance banner', {
		look,
		place,
		{ title = 'Difficulty', options = {
			MapOption('minimapDifficultyStyle', function()
				Refresh()
				railPage:Rebuild('text')
			end, { label = 'Show as', entries = DIFFICULTY_STYLES }),
		} },
		{
			get = function() return not Interface().minimapHideDifficulty end,
			set = function(value)
				Interface().minimapHideDifficulty = not value
				Refresh()
			end,
		},
	}, RefreshPreview)
end

local function TextBoard(ui, parent, width)
	local board = BUI.FullResetBoard(ui, ui.Board(parent, width, { compact = true, title = 'Text' }))
	AddClock(board)
	AddZone(board)
	AddDifficulty(board)
	return board
end

local function ApplyDatatext()
	Datatext.Apply()
	RefreshPreview()
end

local function TextBarBoard(ui, parent, width, config)
	local tools = BUI.DatatextBarTools(config, fonts)
	tAppendAll(tools, {
		Kit.Position({
			Kit.Option(config, 'Side of the map', 'anchor', { entries = TEXT_BAR_SIDES }),
			Kit.Option(config, 'Gap from the map', 'gap', { min = 0, max = 40, step = 1 }),
		}),
		Kit.Toggle(config, nil, 'enabled'),
	})
	local board = BUI.FullResetBoard(ui, ui.Board(parent, width, { compact = true, title = 'Datatext bar' }))
	board:AddTools('Settings', 'Colors, text, layout and where it sits on the map', tools, ApplyDatatext)
	return board
end

local function Panes(ui, _, parent, width, item, page)
	if BuffFramesPage.Owns(item.id) then return BuffFramesPage.Build(ui, parent, width, item.id, page) end
	if item.id == 'map' then return { MapBoard(ui, parent, width) } end
	if item.id == 'icons' then return { IconsBoard(ui, parent, width, page) } end
	if item.id == 'text' then return { TextBoard(ui, parent, width) } end

	local config = Datatext.GetMinimapDB()
	return { TextBarBoard(ui, parent, width, config), BUI.DatatextsBoard(ui, parent, width, config, page, ApplyDatatext) }
end

local function AddBar()
	OpenBar(IconBars.Add())
	-- an empty bar is no use to anyone
	addIcons:Click()
end

local function BarLine(index)
	return {
		id = 'bar' .. index,
		under = 'icons',
		label = function() return IconBars.List()[index].name end,
		shown = function() return IconBars.List()[index] ~= nil end,
		isOn = function() return index == editing end,
		faint = function() return IconBars.List()[index].hidden end,
		onClick = function() OpenBar(index) end,
	}
end

local function RailGroups()
	local map = {
		{ id = 'map', label = 'Map', icon = 'minimap' },
		{ id = 'icons', label = 'Icons', icon = 'layout', header = true },
	}
	for index = 1, IconBars.MAX do map[#map + 1] = BarLine(index) end
	tAppendAll(map, {
		{
			id = 'newBar', under = 'icons', icon = 'plus', label = 'New bar',
			shown = function() return #IconBars.List() < IconBars.MAX end,
			onClick = AddBar,
		},
		{ id = 'text', label = 'Clock and zone', icon = 'clock' },
	})
	return {
		{ title = 'Map', items = map },
		{ title = 'Around the map', items = {
			{ id = 'datatext', label = 'Datatext bar', icon = 'textbar' },
		} },
		BuffFramesPage.group,
	}
end

local function BuildPage(pageFrame)
	fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	local page = Layout.Page(pageFrame, PAGE_WIDTH)
	local isEnabled = BUI.IsModuleEnabled('minimap')
	railPage = Layout.RailPage(page:GetTab(1), { window = Window() }, {
		plain = true,
		title = 'Minimap',
		placeholder = 'Search minimap settings...',
		tabs = PANE_IDS,
		disabled = function(item)
			if BuffFramesPage.Owns(item.id) then return BuffFramesPage.Disabled(item.id) end
			return not isEnabled
		end,
		tools = {
			{ icon = 'eye', tooltip = 'Unlock to drag it', get = MinimapModule.IsUnlocked, set = MinimapModule.ToggleUnlock },
			{ icon = 'enable', get = function() return BUI.IsModuleEnabled('minimap') end, set = ConfirmModule },
		},
		preview = {
			art = PREVIEW_ART,
			build = function(card, kit) preview = BuildPreview(card, kit) end,
			shown = function(item) return not BuffFramesPage.Owns(item.id) end,
		},
		rail = { groups = RailGroups(), width = RAIL_WIDTH, tall = true },
		build = Panes,
	})
	hooksecurefunc(railPage, 'Select', Repaint)
	pageFrame._page = railPage.adapter
	BUI.OnModuleChange('minimapLock', Repaint)
	BUI.OnModuleChange('buffFrames', Repaint)
	page:AutoRefresh()
end

BUI.PageEngine.RegisterPage('minimap', {
	title = 'Minimap',
	buttonText = 'Minimap',
	icon = 'minimap',
	OnBuild = BuildPage,
})
