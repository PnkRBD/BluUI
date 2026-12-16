local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout, Modals, Widget = BUILib.Controls, BUILib.Layout, BUILib.Modals, BUILib.Widget
local MinimapModule = BUI.Minimap
local BuffFramesPage = BUI.BuffFramesPage
local Datatext = BUI.Datatext
local ButtonBar = BUI.MinimapButtonBar
local IconBars = BUI.MinimapIconBars
local AddonButtons = BUI.AddonButtons
local Pixel = BUI.Pixel
local Kit = BUI.OptionsKit

local floor, max, min = math.floor, math.max, math.min
local format = string.format
local FONT = BUI.C.FONT_PATH

local PAGE_WIDTH = 960
local RAIL_WIDTH = 176
local PREVIEW_HEIGHT = 264
local PREVIEW_MAP = 200
local PREVIEW_TICK = 2
local MENU_WIDTH = 160
local OFFSET_RANGE = 250
local COMBO_WIDTH = 230
local CORNER_WIDTH = 230
local LIST_WIDTH = 390
local LIST_ROW = 38
local NOTE_HEIGHT = 14
local PICK_WIDTH = 380
local PICK_ROW = 32
local PICK_ROWS = 8
local PICK_ICON = 18
local ICON_ROW = 34
local STRIP_ICONS = 4
local STRIP_ICON = 16
local STRIP_X = 176
local GAP = 8
local DASH = { HEIGHT = 28, PAD = 12, PLUS = 10, GAP = 6, STARTS = { 0, 0.75 } }
local GHOST = { ALPHA = 0.38, EDGE = { 0.55, 0.55, 0.6 }, INSET = 10, HEIGHT = 24, PAD = 9, GAP = 6, GLYPH = 12 }
local DOT_TILE = 8
local TOGGLE_TILE = 26
local TOGGLE_GAP = 4
local TOGGLE_INSET = 3
local OFF_ALPHA = 0.35
local MISSING_ICON = 134400
local TILE_COLOR = { 0.06, 0.06, 0.07, 1 }

local RAIL_GROUPS = {
	{ title = 'Map', items = {
		{ id = 'map', label = 'Map', icon = 'minimap' },
		{ id = 'icons', label = 'Icons', icon = 'layout' },
		{ id = 'text', label = 'Clock and zone', icon = 'clock' },
	} },
	{ title = 'Around the map', items = {
		{ id = 'datatext', label = 'Datatext bar', icon = 'text' },
	} },
	BuffFramesPage.group,
}
local PANE_IDS = { 'map', 'icons', 'text', 'datatext', 'buffFrames', 'buffBlacklist' }

local SIDES = {
	{ value = 'LEFT', text = 'Left' },
	{ value = 'RIGHT', text = 'Right' },
	{ value = 'TOP', text = 'Top' },
	{ value = 'BOTTOM', text = 'Bottom' },
}
local ALIGNS = {
	{ value = 'START', text = 'Start' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'END', text = 'End' },
}
local ANCHORS = {
	{ value = 'BOTTOM', text = 'Bottom' },
	{ value = 'TOP', text = 'Top' },
	{ value = 'LEFT', text = 'Left' },
	{ value = 'RIGHT', text = 'Right' },
	{ value = 'INSIDE_BOTTOM', text = 'Inside bottom' },
	{ value = 'INSIDE_TOP', text = 'Inside top' },
}

local MAP_ICONS = {
	{ key = 'queue', name = 'Queue eye', hide = 'minimapHideQueue', art = 'Interface\\Icons\\Spell_Holy_MindVision' },
	{ key = 'mail', name = 'Mail', hide = 'minimapHideMail', art = 'Interface\\Icons\\INV_Letter_15' },
	{ key = 'crafting', name = 'Crafting orders', hide = 'minimapHideCrafting', art = 'Interface\\Icons\\Trade_BlackSmithing' },
	{ key = 'missions', name = 'Folio', hide = 'minimapHideGarrison', art = 'Interface\\Icons\\INV_Misc_Book_09' },
}

local CORNER_NAMES = { BOTTOMLEFT = 'Bottom left', BOTTOMRIGHT = 'Bottom right', TOPLEFT = 'Top left', TOPRIGHT = 'Top right' }
local GROW_NAMES = { RIGHT = 'grows right', LEFT = 'grows left', UP = 'grows up', DOWN = 'grows down' }
local SIDE_NAMES = { LEFT = 'Outside left', RIGHT = 'Outside right', TOP = 'Above', BOTTOM = 'Below' }

local function PlaceName(corner, grow, outside)
	if not outside then return CORNER_NAMES[corner] .. ', ' .. GROW_NAMES[grow] end
	local side = (grow == 'UP' or grow == 'DOWN') and (corner:find('LEFT') and 'LEFT' or 'RIGHT') or (corner:find('TOP') and 'TOP' or 'BOTTOM')
	return SIDE_NAMES[side] .. ', ' .. GROW_NAMES[grow]
end

local CORNERS = { { title = 'Inside the map' } }
for _, pair in ipairs({
	{ 'BOTTOMLEFT', 'RIGHT' }, { 'BOTTOMLEFT', 'UP' }, { 'BOTTOMRIGHT', 'LEFT' }, { 'BOTTOMRIGHT', 'UP' },
	{ 'TOPLEFT', 'RIGHT' }, { 'TOPLEFT', 'DOWN' }, { 'TOPRIGHT', 'LEFT' }, { 'TOPRIGHT', 'DOWN' },
}) do
	CORNERS[#CORNERS + 1] = { value = pair[1] .. ':' .. pair[2] .. ':IN', text = PlaceName(pair[1], pair[2]) }
end
CORNERS[#CORNERS + 1] = { title = 'Outside the map' }
for _, pair in ipairs({
	{ 'BOTTOMLEFT', 'UP' }, { 'TOPLEFT', 'DOWN' }, { 'BOTTOMRIGHT', 'UP' }, { 'TOPRIGHT', 'DOWN' },
	{ 'TOPLEFT', 'RIGHT' }, { 'TOPRIGHT', 'LEFT' }, { 'BOTTOMLEFT', 'RIGHT' }, { 'BOTTOMRIGHT', 'LEFT' },
}) do
	CORNERS[#CORNERS + 1] = { value = pair[1] .. ':' .. pair[2] .. ':OUT', text = PlaceName(pair[1], pair[2], true) }
end
local PICK_TABS = { 'All', 'Map icons', 'Addon buttons' }
local MODES = {
	{ value = 'ICONBAR', text = 'Icon bars', sub = 'Bars on the map hold what you pin, the rest wait in the flyout' },
	{ value = 'DRAWER', text = 'Drawer', sub = 'Addon buttons slide out of a tab on the edge of the map' },
	{ value = 'BAR', text = 'Button bar', sub = 'Addon buttons sit in a row beside the map, always in view' },
}

local MINIMAP_YARDS = { 466.67, 400, 333.33, 266.67, 200, 133.33 }
local ADT_TILE = 533.3333333333333

local preview
local fonts
local railPage
local editing = 1
local showInactive = false

local Window, Repaint = BUI.OptionsKit.Window, BUI.OptionsKit.Repaint

local function Interface()
	return BUI.GetDB().interface
end

local function IconConfig()
	return Interface().iconBars
end

local function Bars()
	return IconBars.List()
end

local function Pinning()
	return Interface().addonButtons == 'ICONBAR'
end

local function Mode()
	local current = Interface().addonButtons
	for _, mode in ipairs(MODES) do
		if mode.value == current then return mode end
	end
	return MODES[1]
end

local function EditingBar()
	local bars = Bars()
	editing = max(1, min(editing, #bars))
	return bars[editing]
end

local function FirstBar()
	return Bars()[1]
end

local function CornerText(bar)
	return PlaceName(bar.corner, bar.grow, bar.outside)
end

local function PlaceValue(bar)
	return bar.corner .. ':' .. bar.grow .. (bar.outside and ':OUT' or ':IN')
end

local function Catalog()
	local interfaceDB = Interface()
	local live = IconBars.Live()
	local list, byKey = {}, {}
	for _, def in ipairs(MAP_ICONS) do
		local entry = { key = def.key, name = def.name, def = def, art = def.art, hidden = interfaceDB[def.hide] == true, live = live[def.key] == true }
		list[#list + 1], byKey[def.key] = entry, entry
	end
	if Pinning() then
		for _, button in ipairs(AddonButtons.Entries()) do
			local entry = { key = button.id, name = button.label, art = button.icon or MISSING_ICON, hidden = not button.included, live = live[button.id] == true }
			list[#list + 1], byKey[button.id] = entry, entry
		end
	end
	return list, byKey
end

local function ApplyArt(texture, entry)
	if entry.def then
		MinimapModule.ApplyIndicatorArt(texture, entry.key)
		return
	end
	texture:SetTexture(entry.art)
	texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

local function Shown(entry)
	return not entry.hidden
end

local function Live(entry)
	return entry.live
end

local function BarEntries(bar, byKey, placed, test)
	local entries = {}
	for _, key in ipairs(bar.items) do
		local entry = byKey[key]
		if entry and not placed[key] and (not test or test(entry)) then
			entries[#entries + 1] = entry
			placed[key] = true
		end
	end
	return entries
end

local function Placement(test)
	local list, byKey = Catalog()
	local pinning = Pinning()
	local placed, lists = {}, {}
	for index, bar in ipairs(Bars()) do
		local entries = BarEntries(bar, byKey, placed, test)
		if pinning or index == 1 then
			lists[index] = entries
		else
			lists[index] = {}
			for _, entry in ipairs(entries) do table.insert(lists[1], entry) end
		end
	end
	local loose = 0
	for _, entry in ipairs(list) do
		if test(entry) and not placed[entry.key] then
			if pinning then loose = loose + 1 else table.insert(lists[1], entry) end
		end
	end
	return lists, loose, list, byKey
end

local function Bar()
	return Datatext.GetMinimapDB()
end

local function Buttons()
	return Interface().buttonBar
end

local function RefreshPreview()
	if preview then preview:UpdatePreview() end
end

local function IconBarsChanged()
	IconBars.Refresh()
	RefreshPreview()
	Repaint()
end

local function SelectBar(index)
	editing = index
	RefreshPreview()
	if railPage then railPage:Rebuild('icons') end
	Repaint()
end

local function SetHidden(entry, hidden)
	entry.hidden = hidden
	if entry.def then
		Interface()[entry.def.hide] = hidden
		MinimapModule.ApplyVisibility()
	else
		AddonButtons.SetIncluded(entry.key, not hidden)
	end
end

local function ShiftBar(bar, x, y)
	local moveX, moveY = x - bar.offsetX, y - bar.offsetY
	bar.offsetX, bar.offsetY = x, y
	if not bar.linked or not Pinning() then return end
	for _, other in ipairs(Bars()) do
		if other ~= bar and other.linked then
			other.offsetX = max(-OFFSET_RANGE, min(OFFSET_RANGE, other.offsetX + moveX))
			other.offsetY = max(-OFFSET_RANGE, min(OFFSET_RANGE, other.offsetY + moveY))
		end
	end
end

local function TidyLinks()
	local linked = {}
	for _, bar in ipairs(Bars()) do
		if bar.linked then linked[#linked + 1] = bar end
	end
	if #linked == 1 then linked[1].linked = nil end
end

local function SetLinked(index, on)
	local bars = Bars()
	bars[index].linked = on or nil
	if not on then
		TidyLinks()
	elseif #bars == 2 then
		bars[1].linked, bars[2].linked = true, true
	end
end

local function Pin(entry, barIndex)
	if barIndex and entry.hidden then SetHidden(entry, false) end
	IconBars.Pin({ entry.key }, barIndex)
end

local function Switch(board, label, get, set, tip)
	board:AddSwitch(label, get, function(value)
		set(value)
		RefreshPreview()
	end, tip)
end

local function ConfirmModule(value)
	Modals.Confirm({
		parent = Window().frame,
		title = 'Reload required',
		message = value and 'Turning the minimap module on needs a UI reload.' or 'Turning the minimap module off needs a UI reload to put everything back.',
		confirmText = 'Reload now', cancelText = 'Cancel', laterText = 'Later',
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

local function DashEdges(frame)
	local edges = {}
	for _, side in ipairs({ 'TOP', 'BOTTOM', 'LEFT', 'RIGHT' }) do
		local flat = side == 'TOP' or side == 'BOTTOM'
		for _, start in ipairs(DASH.STARTS) do
			local edge = frame:CreateTexture(nil, 'BORDER')
			edge:SetTexture(BUILib.GetLibMedia('dots'), 'REPEAT', 'REPEAT', 'NEAREST')
			if flat then
				edge:SetPoint(side .. 'LEFT')
				edge:SetPoint(side .. 'RIGHT')
				edge:SetHeight(1)
			else
				edge:SetPoint('TOP' .. side)
				edge:SetPoint('BOTTOM' .. side)
				edge:SetWidth(1)
			end
			edge.flat, edge.start = flat, start
			edges[#edges + 1] = edge
		end
	end
	return edges
end

local function SizeDashes(edges, width, height)
	for _, edge in ipairs(edges) do
		local start = edge.start
		local stop = start + (edge.flat and width or height) / DOT_TILE
		if edge.flat then
			edge:SetTexCoord(start, stop, 0, 1)
		else
			edge:SetTexCoord(start, 0, stop, 0, start, 1, stop, 1)
		end
	end
end

local function BuildPreview(band)
	local card = CreateFrame('Frame', nil, band)
	card:SetAllPoints()
	local stage = CreateFrame('Frame', nil, card)
	stage:SetSize(PREVIEW_MAP + 8, PREVIEW_MAP + 8)
	stage:SetPoint('CENTER')
	stage:SetFrameLevel(card:GetFrameLevel() + 5)

	local interfaceDB, scale, uiScale

	local function PreviewPixels(value)
		return floor(value * uiScale + 0.5)
	end

	local function YardsAtZoom()
		return MINIMAP_YARDS[Minimap:GetZoom() + 1]
	end

	local borderFrame = CreateFrame('Frame', nil, stage)
	borderFrame:SetPoint('CENTER')
	local borderBackground = borderFrame:CreateTexture(nil, 'BACKGROUND', nil, -1)
	borderBackground:SetAllPoints()
	borderBackground:SetColorTexture(0, 0, 0, 1)

	local mapFrame = CreateFrame('Frame', nil, stage)
	mapFrame:SetSize(PREVIEW_MAP, PREVIEW_MAP)
	mapFrame:SetPoint('CENTER')
	mapFrame:SetFrameLevel(stage:GetFrameLevel() + 2)
	mapFrame:SetClipsChildren(true)
	local mapBackground = mapFrame:CreateTexture(nil, 'BACKGROUND')
	mapBackground:SetAllPoints()

	local content = CreateFrame('Frame', nil, mapFrame)
	content:SetAllPoints()
	local overlay = CreateFrame('Frame', nil, mapFrame)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(content:GetFrameLevel() + 1)

	local vignette = overlay:CreateTexture(nil, 'ARTWORK', nil, 2)
	vignette:SetAllPoints(mapFrame)
	vignette:SetTexture('Interface\\FullScreenTextures\\LowHealth')
	vignette:SetBlendMode('BLEND')
	vignette:SetVertexColor(0, 0, 0, 0.45)

	local ghosts = CreateFrame('Button', nil, card)
	ghosts:SetPoint('TOPLEFT', GHOST.INSET, -GHOST.INSET)
	ghosts:SetFrameLevel(stage:GetFrameLevel() + 20)
	local ghostGlyph = ghosts:CreateTexture(nil, 'ARTWORK')
	Widget.SetGlyph(ghostGlyph, BUILib.GetLibMedia('eye'))
	ghostGlyph:SetSize(GHOST.GLYPH, GHOST.GLYPH)
	ghostGlyph:SetPoint('LEFT', GHOST.PAD, 0)
	local ghostLabel = Window():Text(ghosts, 'Show inactive icons', 11, 'muted')
	ghostLabel:SetPoint('LEFT', ghostGlyph, 'RIGHT', GHOST.GAP, 0)
	ghosts:SetSize(Widget.EvenSize(GHOST.PAD * 2 + GHOST.GLYPH + GHOST.GAP + ghostLabel:GetStringWidth()), GHOST.HEIGHT)
	local ghostEdges = {}
	for index, side in ipairs({ 'TOP', 'BOTTOM', 'LEFT', 'RIGHT' }) do
		local edge = Window():Fill(ghosts, 'rule', 'BORDER')
		if index < 3 then
			edge:SetPoint(side .. 'LEFT')
			edge:SetPoint(side .. 'RIGHT')
			edge:SetHeight(1)
		else
			edge:SetPoint('TOP' .. side)
			edge:SetPoint('BOTTOM' .. side)
			edge:SetWidth(1)
		end
		ghostEdges[index] = edge
	end

	local function PaintGhosts()
		for _, edge in ipairs(ghostEdges) do Window():Paint(edge, showInactive and 'accent' or 'rule') end
		Window():Paint(ghostGlyph, showInactive and 'accent' or 'muted')
		Window():Paint(ghostLabel, showInactive and 'text' or 'muted')
	end
	PaintGhosts()
	ghosts:SetScript('OnEnter', function(self) Widget.ShowTip(self, 'Also draw the icons that are not on the map right now') end)
	ghosts:SetScript('OnLeave', Widget.HideTip)

	local hint = card:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(hint, 9, FONT, '')
	hint:SetPoint('BOTTOM', card, 'BOTTOM', 0, 6)
	hint:SetTextColor(0.42, 0.42, 0.47, 0.9)
	hint:SetText('Drag bars and text to move them  ·  Click a bar to edit it')

	local tilePool = {}
	local tileCache, tileCacheDir

	local function DecodeTiles(dir)
		if tileCacheDir == dir then return tileCache end
		tileCacheDir, tileCache = dir, nil
		local stream = dir and BUI.MinimapTiles[dir]
		if not stream then return nil end
		local tiles = {}
		local tileIndex, fileDataID = 0, 0
		for indexToken, fileToken in stream:gmatch('([^;.]+)%.([^;]+)') do
			tileIndex = tileIndex + (indexToken:sub(1, 1) == '!' and -tonumber(indexToken:sub(2), 36) or tonumber(indexToken, 36))
			fileDataID = fileDataID + (fileToken:sub(1, 1) == '!' and -tonumber(fileToken:sub(2), 36) or tonumber(fileToken, 36))
			tiles[tileIndex] = fileDataID
		end
		tileCache = tiles
		return tiles
	end

	local function Tile(index)
		local tile = tilePool[index]
		if not tile then
			tile = content:CreateTexture(nil, 'BACKGROUND')
			tilePool[index] = tile
		end
		return tile
	end

	local function ApplyMapArt()
		local mapID = C_Map.GetBestMapForUnit('player')
		if not mapID then return end
		local layer = C_Map.GetMapArtLayers(mapID)[1]
		if not layer or layer.tileWidth <= 0 then return end
		local textures = C_Map.GetMapArtLayerTextures(mapID, 1)
		if #textures == 0 then return end

		local position = C_Map.GetPlayerMapPosition(mapID, 'player')
		local playerX = position and position.x or 0.5
		local playerY = position and position.y or 0.5

		local yards = YardsAtZoom()
		local worldWidth, worldHeight = C_Map.GetMapWorldSize(mapID)
		local fracX = worldWidth > 0 and min(1, yards / worldWidth) or 0.25
		local fracY = worldHeight > 0 and min(1, yards / worldHeight) or 0.25

		local windowWidth = fracX * layer.layerWidth
		local windowHeight = fracY * layer.layerHeight
		local centerX = max(windowWidth / 2, min(layer.layerWidth - windowWidth / 2, playerX * layer.layerWidth))
		local centerY = max(windowHeight / 2, min(layer.layerHeight - windowHeight / 2, playerY * layer.layerHeight))
		local left, top = centerX - windowWidth / 2, centerY - windowHeight / 2

		local scaleX = PREVIEW_MAP / windowWidth
		local scaleY = PREVIEW_MAP / windowHeight
		local cols = math.ceil(layer.layerWidth / layer.tileWidth)
		local tileCount = 0
		for textureIndex = 1, #textures do
			local tileX = ((textureIndex - 1) % cols) * layer.tileWidth
			local tileY = floor((textureIndex - 1) / cols) * layer.tileHeight
			if tileX < left + windowWidth and tileX + layer.tileWidth > left
				and tileY < top + windowHeight and tileY + layer.tileHeight > top then
				tileCount = tileCount + 1
				local tile = Tile(tileCount)
				tile:SetTexture(textures[textureIndex])
				tile:SetVertexColor(0.75, 0.75, 0.75, 1)
				tile:SetSize(layer.tileWidth * scaleX, layer.tileHeight * scaleY)
				tile:ClearAllPoints()
				tile:SetPoint('TOPLEFT', mapFrame, 'TOPLEFT', (tileX - left) * scaleX, -(tileY - top) * scaleY)
				tile:Show()
			end
		end
	end

	local function ApplyMapSnapshot()
		for tileIndex = 1, #tilePool do tilePool[tileIndex]:Hide() end
		mapBackground:SetColorTexture(0.08, 0.08, 0.08, 1)

		if _G.HybridMinimap and _G.HybridMinimap:IsShown() then
			ApplyMapArt()
			return
		end

		local posX, posY, _, instanceID = UnitPosition('player')
		if not posX then return end
		local tiles = DecodeTiles(BUI.MinimapTileDirs[instanceID])
		if not tiles then return end

		local yards = YardsAtZoom()
		local half = yards / 2
		local tilePixelSize = ADT_TILE * (PREVIEW_MAP / yards)

		local columnFraction = 32 - (posY + half) / ADT_TILE
		local rowFraction = 32 - (posX + half) / ADT_TILE
		local span = yards / ADT_TILE

		local tileCount = 0
		for col = floor(columnFraction), floor(columnFraction + span) do
			for row = floor(rowFraction), floor(rowFraction + span) do
				local fileDataID = col >= 0 and col <= 63 and row >= 0 and row <= 63 and tiles[col * 64 + row]
				if fileDataID then
					tileCount = tileCount + 1
					local tile = Tile(tileCount)
					tile:SetTexture(fileDataID)
					tile:SetVertexColor(1, 1, 1, 1)
					tile:SetSize(tilePixelSize, tilePixelSize)
					tile:ClearAllPoints()
					tile:SetPoint('TOPLEFT', mapFrame, 'TOPLEFT', (col - columnFraction) * tilePixelSize, -(row - rowFraction) * tilePixelSize)
					tile:Show()
				end
			end
		end
	end

	local function ApplyBorder()
		local borderWidth = PreviewPixels(max(0, interfaceDB.minimapBorderWidth))
		borderFrame:SetSize(PREVIEW_MAP + borderWidth * 2, PREVIEW_MAP + borderWidth * 2)
	end

	local barFrames = {}
	local RefreshBars

	local function BarTile(frame, index)
		local tile = frame.tiles[index]
		if tile then return tile end
		tile = CreateFrame('Frame', nil, frame, 'BackdropTemplate')
		tile:SetBackdrop({ bgFile = 'Interface\\Buttons\\WHITE8X8', edgeFile = 'Interface\\Buttons\\WHITE8X8', edgeSize = 1 })
		tile:SetBackdropColor(TILE_COLOR[1], TILE_COLOR[2], TILE_COLOR[3], TILE_COLOR[4])
		tile:SetBackdropBorderColor(0, 0, 0, 1)
		local clip = CreateFrame('Frame', nil, tile)
		clip:SetPoint('TOPLEFT', 1, -1)
		clip:SetPoint('BOTTOMRIGHT', -1, 1)
		clip:SetClipsChildren(true)
		tile.art = CreateFrame('Frame', nil, clip)
		tile.art:SetPoint('CENTER')
		tile.icon = tile.art:CreateTexture(nil, 'ARTWORK')
		tile.icon:SetAllPoints()
		tile.more = tile:CreateTexture(nil, 'ARTWORK')
		tile.more:SetPoint('CENTER')
		tile.more:SetTexture(BUILib.GetLibMedia('more'))
		frame.tiles[index] = tile
		return tile
	end

	local function BarFrame(index)
		local frame = barFrames[index]
		if frame then return frame end
		frame = CreateFrame('Button', nil, stage)
		frame.index = index
		frame.tiles = {}
		frame:SetFrameLevel(mapFrame:GetFrameLevel() + 12)
		frame:RegisterForDrag('LeftButton')
		frame:SetScript('OnDragStart', function(self)
			local bar = Bars()[self.index]
			if not bar then return end
			editing = self.index
			local effective = self:GetEffectiveScale()
			local cursorX, cursorY = GetCursorPosition()
			local startX, startY, baseX, baseY = cursorX / effective, cursorY / effective, bar.offsetX, bar.offsetY
			self:SetScript('OnUpdate', function()
				local nowX, nowY = GetCursorPosition()
				ShiftBar(bar,
					max(-OFFSET_RANGE, min(OFFSET_RANGE, floor(baseX + (nowX / effective - startX) / uiScale + 0.5))),
					max(-OFFSET_RANGE, min(OFFSET_RANGE, floor(baseY + (nowY / effective - startY) / uiScale + 0.5))))
				RefreshBars()
			end)
		end)
		frame:SetScript('OnDragStop', function(self)
			self:SetScript('OnUpdate', nil)
			IconBars.Refresh()
			SelectBar(self.index)
		end)
		frame:SetScript('OnClick', function(self)
			SelectBar(self.index)
			railPage:Select('icons')
		end)
		frame:SetScript('OnEnter', function(self)
			local bar = Bars()[self.index]
			if bar then Widget.ShowTip(self, bar.name .. '  |  Click to edit it, drag to move it') end
		end)
		frame:SetScript('OnLeave', Widget.HideTip)
		barFrames[index] = frame
		return frame
	end

	RefreshBars = function()
		local config = interfaceDB.iconBars
		local bars = Bars()
		local lists, loose = Placement(showInactive and Shown or Live)
		local selected = Pinning() and editing or 1
		local home = IconBars.Home()
		local room = Minimap:GetWidth() * Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
		for index = 1, IconBars.MAX do
			local bar, entries = bars[index], lists[index]
			if bar and IconBars.Shows(bar) and (#entries > 0 or index == selected or (index == home and loose > 0)) then
				local frame = BarFrame(index)
				local more = (index == home and loose > 0) and 1 or 0
				local count = max(1, #entries + more)
				local layout = IconBars.Arrange(config, bar, count, Pixel.Scale, room)
				local size = PreviewPixels(layout.size)
				frame:SetSize(max(2, PreviewPixels(layout.width)), max(2, PreviewPixels(layout.height)))
				frame:ClearAllPoints()
				frame:SetPoint(layout.corner, mapFrame, layout.mapPoint, PreviewPixels(layout.x), PreviewPixels(layout.y))
				for slot = 1, count do
					local tile = BarTile(frame, slot)
					local entry = entries[slot - more]
					tile:SetSize(size, size)
					tile:ClearAllPoints()
					tile:SetPoint(layout.corner, frame, layout.corner, PreviewPixels(layout.slots[slot][1]), PreviewPixels(layout.slots[slot][2]))
					tile.art:SetShown(entry ~= nil)
					tile.more:SetShown(slot <= more)
					if entry then
						local art = (size - 2) * IconBars.Zoom(entry.key)
						tile.art:SetSize(art, art)
						ApplyArt(tile.icon, entry)
					else
						tile.more:SetSize(size * 0.7, size * 0.7)
					end
					local ghost = entry ~= nil and not entry.live
					tile:SetBackdropColor(TILE_COLOR[1], TILE_COLOR[2], TILE_COLOR[3], ghost and 0 or TILE_COLOR[4])
					tile:SetBackdropBorderColor(0, 0, 0, ghost and 0 or 1)
					tile.art:SetAlpha(ghost and GHOST.ALPHA or 1)
					if ghost and not tile.dashes then
						tile.dashes = DashEdges(tile)
						for _, edge in ipairs(tile.dashes) do edge:SetVertexColor(GHOST.EDGE[1], GHOST.EDGE[2], GHOST.EDGE[3]) end
					end
					if tile.dashes then
						if ghost then SizeDashes(tile.dashes, size, size) end
						for _, edge in ipairs(tile.dashes) do edge:SetShown(ghost) end
					end
					tile:Show()
				end
				for slot = count + 1, #frame.tiles do frame.tiles[slot]:Hide() end
				frame:Show()
			elseif barFrames[index] then
				barFrames[index]:Hide()
			end
		end
	end

	local clockLabel = overlay:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(clockLabel, 9, FONT, '')
	local zoneLabel = overlay:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(zoneLabel, 8, FONT, '')
	local difficultyLabel = overlay:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(difficultyLabel, 9, FONT, '')

	local textDraggers = {}
	local PlaceText

	local function MakeTextDragger(name, fontString, keyX, keyY, onStop)
		local button = CreateFrame('Button', nil, overlay)
		button:SetFrameLevel(overlay:GetFrameLevel() + 5)
		button:SetPoint('CENTER', fontString, 'CENTER')
		button:RegisterForDrag('LeftButton')

		local glow = button:CreateTexture(nil, 'BACKGROUND')
		glow:SetTexture('Interface\\Buttons\\WHITE8x8')
		glow:SetAllPoints()
		glow:SetVertexColor(1, 1, 1, 0)

		button:SetScript('OnDragStart', function(self)
			local cursorX, cursorY = GetCursorPosition()
			local effectiveScale = self:GetEffectiveScale()
			self._startX, self._startY = cursorX / effectiveScale, cursorY / effectiveScale
			self._baseX = interfaceDB[keyX]
			self._baseY = interfaceDB[keyY]
			self:SetScript('OnUpdate', function(dragButton)
				local newX, newY = GetCursorPosition()
				newX, newY = newX / effectiveScale, newY / effectiveScale
				interfaceDB[keyX] = max(-300, min(300, floor(dragButton._baseX + (newX - dragButton._startX) / scale + 0.5)))
				interfaceDB[keyY] = max(-300, min(300, floor(dragButton._baseY + (newY - dragButton._startY) / scale + 0.5)))
				PlaceText()
			end)
		end)
		button:SetScript('OnDragStop', function(self)
			self:SetScript('OnUpdate', nil)
			onStop()
			Repaint()
		end)
		button:SetScript('OnEnter', function(self)
			glow:SetVertexColor(1, 1, 1, 0.12)
			Widget.ShowTip(self, name .. '  |  Drag to move')
		end)
		button:SetScript('OnLeave', function()
			glow:SetVertexColor(1, 1, 1, 0)
			Widget.HideTip()
		end)
		textDraggers[#textDraggers + 1] = { button = button, fontString = fontString }
	end

	MakeTextDragger('Clock', clockLabel, 'minimapClockX', 'minimapClockY', MinimapModule.RefreshClock)
	MakeTextDragger('Zone name', zoneLabel, 'minimapZoneX', 'minimapZoneY', MinimapModule.RefreshZoneText)
	MakeTextDragger('Difficulty', difficultyLabel, 'minimapDifficultyX', 'minimapDifficultyY', MinimapModule.RefreshDifficulty)

	local function SyncTextDraggers()
		for _, entry in ipairs(textDraggers) do
			entry.button:SetSize(max(36, entry.fontString:GetStringWidth() + 10), 14)
			entry.button:SetShown(entry.fontString:IsShown())
		end
	end

	PlaceText = function()
		clockLabel:SetText(date('%H:%M'))
		zoneLabel:SetText(GetMinimapZoneText())
		Pixel.ApplyFont(clockLabel, interfaceDB.minimapClockSize * scale, BUI.GetFontByName(interfaceDB.minimapClockFont))
		Pixel.ApplyFont(zoneLabel, interfaceDB.minimapZoneSize * scale, BUI.GetFontByName(interfaceDB.minimapZoneFont))
		clockLabel:ClearAllPoints()
		zoneLabel:ClearAllPoints()
		clockLabel:SetShown(interfaceDB.minimapClock ~= false)
		zoneLabel:SetShown(interfaceDB.minimapZone ~= false)
		local inset, middle = MinimapModule.TEXT_INSET, MinimapModule.TEXT_INSET + MinimapModule.TEXT_BOX_HEIGHT / 2
		clockLabel:SetPoint('RIGHT', mapFrame, 'TOPRIGHT', (interfaceDB.minimapClockX - inset) * scale, (interfaceDB.minimapClockY - middle) * scale)
		clockLabel:SetJustifyH('RIGHT')
		zoneLabel:SetPoint('LEFT', mapFrame, 'TOPLEFT', (interfaceDB.minimapZoneX + inset) * scale, (interfaceDB.minimapZoneY - middle) * scale)
		zoneLabel:SetJustifyH('LEFT')
		local clockColor = interfaceDB.minimapClockColor
		clockLabel:SetTextColor(clockColor.r, clockColor.g, clockColor.b, 0.9)
		if interfaceDB.minimapZoneColorCustom then
			local zoneColor = interfaceDB.minimapZoneColor
			zoneLabel:SetTextColor(zoneColor.r, zoneColor.g, zoneColor.b, 0.9)
		else
			zoneLabel:SetTextColor(1, 0.82, 0, 0.6)
		end
		local label, color = MinimapModule.DifficultySample()
		difficultyLabel:SetText(label)
		Pixel.ApplyFont(difficultyLabel, interfaceDB.minimapDifficultySize * scale, BUI.GetFontByName(interfaceDB.minimapDifficultyFont))
		difficultyLabel:SetTextColor(color[1], color[2], color[3], 0.9)
		difficultyLabel:ClearAllPoints()
		difficultyLabel:SetPoint('RIGHT', mapFrame, 'BOTTOMRIGHT', (interfaceDB.minimapDifficultyX - inset) * scale, (interfaceDB.minimapDifficultyY + middle) * scale)
		difficultyLabel:SetJustifyH('RIGHT')
		difficultyLabel:SetShown(not interfaceDB.minimapHideDifficulty)
		SyncTextDraggers()
	end

	local drawerTab = CreateFrame('Frame', nil, stage, 'BackdropTemplate')
	drawerTab:SetFrameLevel(mapFrame:GetFrameLevel() + 12)
	Pixel.SetTemplate(drawerTab, 0.85, 0.85, 0.85, 1, 0.1, 0.1, 0.1, 1)
	drawerTab:Hide()

	local function RefreshDrawer()
		if interfaceDB.addonButtons ~= 'DRAWER' then
			drawerTab:Hide()
			return
		end
		local width, height, point, x, y = BUI.Drawer.TabLayout(interfaceDB.drawerSide, interfaceDB.drawerX, interfaceDB.drawerY, PreviewPixels)
		drawerTab:SetSize(max(2, width), max(2, height))
		drawerTab:ClearAllPoints()
		drawerTab:SetPoint('CENTER', mapFrame, point, x, y)
		drawerTab:Show()
	end

	local barHolder = CreateFrame('Frame', nil, stage)
	barHolder:SetFrameLevel(mapFrame:GetFrameLevel() + 12)
	barHolder:Hide()
	local barProxies = {}

	local function BarProxy(index)
		local proxy = barProxies[index]
		if proxy then return proxy end
		proxy = CreateFrame('Frame', nil, barHolder, 'BackdropTemplate')
		proxy:SetBackdrop({ bgFile = 'Interface\\Buttons\\WHITE8X8', edgeFile = 'Interface\\Buttons\\WHITE8X8', edgeSize = 1 })
		proxy:SetBackdropBorderColor(0, 0, 0, 1)
		proxy.icon = proxy:CreateTexture(nil, 'ARTWORK')
		proxy.icon:SetPoint('TOPLEFT', 1, -1)
		proxy.icon:SetPoint('BOTTOMRIGHT', -1, 1)
		proxy.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		barProxies[index] = proxy
		return proxy
	end

	local function RefreshButtonBar()
		local config = interfaceDB.buttonBar
		local entries = {}
		if interfaceDB.addonButtons == 'BAR' then
			for _, entry in ipairs(AddonButtons.Entries()) do
				if entry.live then entries[#entries + 1] = entry end
			end
		end

		local count = #entries
		if count == 0 then
			barHolder:Hide()
			return
		end

		local layout = ButtonBar.Arrange(config, count, Pixel.Scale)
		barHolder:SetSize(PreviewPixels(layout.width), PreviewPixels(layout.height))
		barHolder:ClearAllPoints()
		barHolder:SetPoint(layout.point, mapFrame, layout.relativePoint, PreviewPixels(layout.x), PreviewPixels(layout.y))

		local background = config.background
		local size = PreviewPixels(layout.size)
		for index = 1, count do
			local proxy = BarProxy(index)
			local slot = layout.slots[index]
			proxy:SetSize(size, size)
			proxy:SetBackdropColor(background[1], background[2], background[3], background[4])
			proxy:ClearAllPoints()
			proxy:SetPoint(layout.corner, barHolder, layout.corner, PreviewPixels(slot[1]), PreviewPixels(slot[2]))
			proxy.icon:SetTexture(entries[index].icon or MISSING_ICON)
			proxy:Show()
		end
		for index = count + 1, #barProxies do barProxies[index]:Hide() end
		barHolder:Show()
	end

	local textBar = CreateFrame('Frame', nil, stage)
	textBar:SetFrameLevel(mapFrame:GetFrameLevel() + 10)
	textBar:Hide()
	local textBarFill = textBar:CreateTexture(nil, 'BACKGROUND')
	textBarFill:SetAllPoints()
	local textSizer = textBar:CreateFontString(nil, 'ARTWORK')
	textSizer:SetAlpha(0)
	local textParts, textWidths = {}, {}
	local textLayout = { textLeft = {}, textWidth = {}, hitLeft = {}, hitWidth = {}, lineTop = {} }

	local function TextPart(index)
		local part = textParts[index]
		if not part then
			part = textBar:CreateFontString(nil, 'OVERLAY')
			part:SetWordWrap(false)
			part:SetJustifyV('MIDDLE')
			textParts[index] = part
		end
		return part
	end

	local function RefreshTextBar()
		local config = Bar()
		local texts = Datatext.ModuleEnabled() and config.enabled and Datatext.BuildSampleParts(config) or {}
		local count = #texts
		for index = count + 1, #textParts do textParts[index]:Hide() end
		stage:ClearAllPoints()
		if count == 0 then
			stage:SetPoint('CENTER')
			textBar:Hide()
			return
		end

		local layout = Datatext.LAYOUT
		local anchor = Datatext.MINIMAP_ANCHORS[config.anchor] or Datatext.MINIMAP_ANCHORS.BOTTOM
		local side = borderFrame:GetWidth()
		local fontPath = BUI.GetModuleFont(config)
		local fontSize = max(6, floor(config.fontSize * scale + 0.5))
		Pixel.ApplyFont(textSizer, fontSize, fontPath)
		for index = 1, count do
			textSizer:SetText(texts[index])
			textWidths[index] = math.ceil(textSizer:GetStringWidth())
		end

		local fixedWidth = anchor.fullWidth and side or (config.width > 0 and config.width * scale or nil)
		local fixedHeight = not anchor.fullWidth and side or (config.height > 0 and config.height * scale or nil)
		local spacing = config.spacing * scale
		local lineHeight = (config.fontSize + layout.lineExtra) * scale
		local vertical = config.orientation == 'VERTICAL'
		local width, height
		if vertical then
			width, height = Datatext.LayoutColumn(textWidths, count, spacing, layout.columnInset * scale, lineHeight, fixedWidth, fixedHeight, textLayout)
		else
			width = Datatext.LayoutRow(textWidths, count, spacing, layout.rowInset * scale, fixedWidth, config.align, textLayout)
			height = fixedHeight or layout.rowHeight * scale
		end

		local justify = config.align == 'SPREAD' and 'CENTER' or config.align
		for index = 1, count do
			local part = TextPart(index)
			Pixel.ApplyFont(part, fontSize, fontPath)
			part:SetText(texts[index])
			part:ClearAllPoints()
			if vertical then
				part:SetPoint('TOPLEFT', textBar, 'TOPLEFT', textLayout.lineLeft, -textLayout.lineTop[index])
				part:SetSize(textLayout.lineWidth, lineHeight)
				part:SetJustifyH(justify)
			else
				part:SetPoint('LEFT', textBar, 'LEFT', floor(textLayout.textLeft[index] + 0.5), 0)
				part:SetSize(textWidths[index] + 1, height)
				part:SetJustifyH('LEFT')
			end
			part:Show()
		end

		local gap = PreviewPixels(config.gap)
		local inside = config.anchor == 'INSIDE_TOP' or config.anchor == 'INSIDE_BOTTOM'
		local shift = inside and 0 or -0.5
		stage:SetPoint('CENTER', card, 'CENTER', shift * anchor.offsetX * (width + gap), shift * anchor.offsetY * (height + gap))
		textBar:SetSize(width, height)
		textBar:ClearAllPoints()
		textBar:SetPoint(anchor.selfPoint, borderFrame, anchor.minimapPoint, anchor.offsetX * gap, anchor.offsetY * gap)
		local background, border = config.bgColor, config.borderColor
		textBarFill:SetColorTexture(background.r, background.g, background.b, config.bgAlpha)
		Pixel.ApplyBorder(textBar, 1, border.r, border.g, border.b, config.border and border.a or 0)
		textBar:Show()
	end

	function card:UpdatePreview()
		interfaceDB = Interface()
		scale = PREVIEW_MAP / Minimap:GetWidth()
		uiScale = scale * UIParent:GetEffectiveScale() / Minimap:GetEffectiveScale()
		ApplyMapSnapshot()
		ApplyBorder()
		RefreshBars()
		PlaceText()
		RefreshDrawer()
		RefreshButtonBar()
		RefreshTextBar()
	end

	ghosts:SetScript('OnClick', function()
		showInactive = not showInactive
		PaintGhosts()
		card:UpdatePreview()
	end)

	local ticker
	card:HookScript('OnShow', function(self)
		showInactive = false
		PaintGhosts()
		self:UpdatePreview()
		ticker = C_Timer.NewTicker(PREVIEW_TICK, function() self:UpdatePreview() end)
	end)
	card:HookScript('OnHide', function()
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
	end)
	card:UpdatePreview()
	return card
end

local function MapBoard(ui, parent, width)
	local board = ui.Board(parent, width, {
		stacked = true,
		title = 'Map',
		description = 'The square minimap: where it sits, how big it is and the frame around it. The eye in the header unlocks the real map to drag it, right-click it there to lock it again.',
	})
	Switch(board, 'Rotate with you', function() return Interface().rotateMinimap == true end, function(value)
		Interface().rotateMinimap = value
		MinimapModule.ToggleRotation(value)
	end)
	Switch(board, 'Hide the BluUI button', BUI.IsMinimapButtonHidden, BUI.SetMinimapButtonHidden)
	board:AddTools('Size and frame', 'How big the map is and the border around it', {
		{ tooltip = 'Size and border', title = 'Map', options = {
			{ label = 'Size in pixels', min = 100, max = 600, step = 1, get = MinimapModule.GetSizePixels, set = MinimapModule.SetSizePixels },
			{ label = 'Border width', min = 0, max = 10, step = 1, get = function() return Interface().minimapBorderWidth end, set = MinimapModule.SetBorderWidth },
		} },
	}, RefreshPreview)
	board:AddTools('Position', 'Distance from the right and top edges of the screen', {
		{ icon = 'location', tooltip = 'Position', title = 'Position', options = {
			{ label = 'From the right edge', min = 0, max = floor(GetScreenWidth()), step = 1, get = function() return -(MinimapModule.GetPosition()) end, set = function(value) MinimapModule.SetPositionX(-value) end },
			{ label = 'From the top edge', min = 0, max = floor(GetScreenHeight()), step = 1, get = function() local _, y = MinimapModule.GetPosition() return -y end, set = function(value) MinimapModule.SetPositionY(-value) end },
		} },
	}, RefreshPreview)
	return board
end

local function BarCombo(ui)
	local rows = {}
	local dirty = false
	local anchor, host, left, top, inner, addButton, note
	local spec = { width = LIST_WIDTH }
	local Fill

	local function PaintLine(row)
		local bar = Bars()[row.index]
		if not bar then return end
		Widget.SetGlyph(row.eye.glyph, BUILib.GetLibMedia(bar.hidden and 'hide' or 'eye'))
		Window():Paint(row.eye.glyph, bar.hidden and 'muted' or 'text')
		Window():Paint(row.link.glyph, bar.linked and 'accent' or 'muted')
	end

	local function Close()
		if anchor.popover then anchor.popover:Hide() end
	end

	local function ListRow(index)
		local row = rows[index]
		if row then return row end
		row = CreateFrame('Button', nil, host)
		row:SetHeight(LIST_ROW)
		ui.Hover(row)
		row.mark = ui.Fill(row, 'accent', 'ARTWORK')
		row.mark:SetPoint('TOPLEFT')
		row.mark:SetPoint('BOTTOMLEFT')
		row.mark:SetWidth(2)
		row.name = ui.Text(row, '', 12, 'text')
		row.name:SetPoint('TOPLEFT', 12, -5)
		row.name:SetWidth(STRIP_X - 20)
		row.name:SetWordWrap(false)
		row.corner = ui.Text(row, '', 11, 'muted')
		row.corner:SetPoint('BOTTOMLEFT', 12, 5)
		row.corner:SetWidth(STRIP_X - 20)
		row.corner:SetWordWrap(false)
		row.strip = {}
		for slot = 1, STRIP_ICONS do
			local icon = row:CreateTexture(nil, 'ARTWORK')
			icon:SetSize(STRIP_ICON, STRIP_ICON)
			icon:SetPoint('LEFT', STRIP_X + (slot - 1) * (STRIP_ICON + 2), 0)
			row.strip[slot] = icon
		end
		row.extra = ui.Text(row, '', 11, 'muted')
		row.trash = ui.IconButton(row, 'delete', 'Delete this bar, its icons go to the flyout', function()
			IconBars.Remove(row.index)
			TidyLinks()
			if editing > row.index or (editing == row.index and editing > 1) then editing = editing - 1 end
			dirty = true
			Fill()
		end)
		row.trash:SetPoint('RIGHT', -6, 0)
		row.eye = ui.IconButton(row, 'eye', 'Show or hide this bar and everything on it', function()
			local bar = Bars()[row.index]
			bar.hidden = not bar.hidden or nil
			IconBars.Refresh()
			RefreshPreview()
			dirty = true
			Fill()
		end)
		row.eye:SetPoint('RIGHT', row.trash, 'LEFT', -4, 0)
		row.eye:HookScript('OnLeave', function() PaintLine(row) end)
		row.link = ui.IconButton(row, 'link', 'Linked bars move together when you drag or nudge one', function()
			SetLinked(row.index, not Bars()[row.index].linked)
			dirty = true
			Fill()
		end)
		row.link:SetPoint('RIGHT', row.eye, 'LEFT', -4, 0)
		row.link:HookScript('OnLeave', function() PaintLine(row) end)
		row:SetScript('OnClick', function()
			editing = row.index
			dirty = true
			Close()
		end)
		rows[index] = row
		return row
	end

	Fill = function()
		local bars = Bars()
		local _, byKey = Catalog()
		local y = top
		for index, bar in ipairs(bars) do
			local row = ListRow(index)
			row.index = index
			row:ClearAllPoints()
			row:SetPoint('TOPLEFT', left, -y)
			row:SetWidth(inner)
			row.mark:SetShown(index == editing)
			row.name:SetText(bar.name)
			row.corner:SetText(bar.hidden and 'Turned off' or CornerText(bar))
			local count = 0
			for _, key in ipairs(bar.items) do
				local entry = byKey[key]
				if entry then
					count = count + 1
					if count <= STRIP_ICONS then ApplyArt(row.strip[count], entry) end
				end
			end
			for slot = 1, STRIP_ICONS do row.strip[slot]:SetShown(slot <= count) end
			row.extra:ClearAllPoints()
			row.extra:SetPoint('LEFT', STRIP_X + min(count, STRIP_ICONS) * (STRIP_ICON + 2) + (count > 0 and 2 or 0), 0)
			row.extra:SetText(count > STRIP_ICONS and ('+' .. (count - STRIP_ICONS)) or (count == 0 and 'Empty' or ''))
			row.trash:SetShown(#bars > 1)
			row.link:SetShown(#bars > 1)
			PaintLine(row)
			row:Show()
			y = y + LIST_ROW
		end
		for index = #bars + 1, #rows do rows[index]:Hide() end
		note:SetShown(#bars > 1)
		if #bars > 1 then
			note:ClearAllPoints()
			note:SetPoint('TOPLEFT', left + 12, -(y + GAP))
			y = y + GAP + NOTE_HEIGHT
		end
		addButton:SetShown(#bars < IconBars.MAX)
		if addButton:IsShown() then
			addButton:ClearAllPoints()
			addButton:SetPoint('TOPLEFT', left, -(y + GAP))
			y = y + GAP + addButton:GetHeight()
		end
		host:SetHeight(y + left)
	end

	spec.build = function(frame, x, y, width)
		host, left, top, inner = frame, x, y, width
		note = ui.Text(frame, 'Bars with the chain lit move together.', 11, 'muted')
		addButton = ui.Button(frame, 'Add a bar', 'secondary', function()
			local index = IconBars.Add()
			if index then editing = index end
			dirty = true
			Close()
		end, 'plus')
	end
	spec.onShow = Fill
	spec.onHide = function()
		if not dirty then return end
		dirty = false
		SelectBar(editing)
	end

	return { build = function(parent)
		anchor = CreateFrame('Button', nil, parent)
		anchor:SetSize(COMBO_WIDTH, 30)
		ui.Fill(anchor, 'control'):SetAllPoints()
		ui.Hover(anchor, true)
		local label = ui.Text(anchor, '', 12, 'controlText')
		label:SetPoint('LEFT', 12, 0)
		label:SetPoint('RIGHT', -84, 0)
		label:SetWordWrap(false)
		local count = ui.Text(anchor, '', 11, 'muted')
		count:SetPoint('RIGHT', -28, 0)
		ui.Glyph(anchor, 'dropdown', 9, 'controlText'):SetPoint('RIGHT', -12, 0)
		anchor:SetScript('OnClick', function(self) ui.Popover(self, spec) end)
		ui.Bind(anchor, function()
			label:SetText(EditingBar().name)
			count:SetText(format('%d of %d', editing, #Bars()))
		end)
		return anchor
	end }
end

local function IconPicker(ui)
	local rows = {}
	local tab, query = 1, ''
	local dirty = false
	local scroll, empty, countText
	local spec = { width = PICK_WIDTH }
	local Fill

	local function Matches(entry)
		if tab == 2 and not entry.def then return false end
		if tab == 3 and entry.def then return false end
		return query == '' or entry.name:lower():find(query, 1, true) ~= nil
	end

	local function Changed()
		dirty = true
		Fill()
	end

	local function PickRow(index)
		local row = rows[index]
		if row then return row end
		row = CreateFrame('Button', nil, scroll.child)
		row:SetHeight(PICK_ROW)
		ui.Hover(row)
		local box = CreateFrame('Frame', nil, row)
		box:SetSize(16, 16)
		box:SetPoint('LEFT', 8, 0)
		ui.Box(box, 'input', 'inputEdge')
		row.check = ui.Glyph(box, 'check', 10, 'accent', 'OVERLAY')
		row.check:SetPoint('CENTER')
		row.icon = row:CreateTexture(nil, 'ARTWORK')
		row.icon:SetSize(PICK_ICON, PICK_ICON)
		row.icon:SetPoint('LEFT', 34, 0)
		row.eye = CreateFrame('Button', nil, row)
		row.eye:SetSize(22, 22)
		row.eye:SetPoint('RIGHT', -6, 0)
		row.eyeGlyph = ui.Glyph(row.eye, 'eye', 14, 'muted')
		row.eyeGlyph:SetPoint('CENTER')
		row.eye:SetScript('OnEnter', function(self) Widget.ShowTip(self, row.entry.hidden and 'Show it again' or 'Hide it everywhere') end)
		row.eye:SetScript('OnLeave', Widget.HideTip)
		row.eye:SetScript('OnClick', function()
			SetHidden(row.entry, not row.entry.hidden)
			Changed()
		end)
		row.where = ui.Text(row, '', 11, 'muted')
		row.where:SetPoint('RIGHT', row.eye, 'LEFT', -GAP, 0)
		row.name = ui.Text(row, '', 12, 'text')
		row.name:SetPoint('LEFT', 60, 0)
		row.name:SetPoint('RIGHT', row.where, 'LEFT', -GAP, 0)
		row.name:SetWordWrap(false)
		row:SetScript('OnClick', function()
			Pin(row.entry, IconBars.BarOf(row.entry.key) ~= editing and editing or nil)
			Changed()
		end)
		rows[index] = row
		return row
	end

	Fill = function()
		local bars = Bars()
		local count, onBar = 0, 0
		for _, entry in ipairs((Catalog())) do
			local barIndex = IconBars.BarOf(entry.key)
			if barIndex == editing then onBar = onBar + 1 end
			if Matches(entry) then
				count = count + 1
				local row = PickRow(count)
				row.entry = entry
				row:ClearAllPoints()
				row:SetPoint('TOPLEFT', 0, -(count - 1) * PICK_ROW)
				row:SetWidth(scroll.child:GetWidth())
				ApplyArt(row.icon, entry)
				row.icon:SetDesaturated(entry.hidden)
				row.icon:SetAlpha(entry.hidden and 0.35 or 1)
				row.name:SetText(entry.name)
				row.where:SetText(entry.hidden and 'Hidden' or barIndex == editing and 'On this bar' or barIndex and bars[barIndex].name or 'In the flyout')
				row.check:SetShown(barIndex == editing)
				Widget.SetGlyph(row.eyeGlyph, BUILib.GetLibMedia(entry.hidden and 'hide' or 'eye'))
				row:Show()
			end
		end
		for index = count + 1, #rows do rows[index]:Hide() end
		empty:SetShown(count == 0)
		scroll:SetChildHeight(max(1, count * PICK_ROW))
		countText:SetText(format('%d on this bar', onBar))
	end

	local function Keys(test)
		local keys = {}
		for _, entry in ipairs((Catalog())) do
			if test(entry) then keys[#keys + 1] = entry.key end
		end
		return keys
	end

	spec.build = function(frame, x, y, width)
		local search = ui.Search(frame, 'Search icons...', function(text)
			query = text
			Fill()
		end)
		search:SetPoint('TOPLEFT', x, -y)
		search:SetWidth(width)
		y = y + search:GetHeight() + GAP
		local tabs = CreateFrame('Frame', nil, frame)
		tabs:SetPoint('TOPLEFT', x, -y)
		tabs:SetSize(width, 1)
		y = y + ui.Tabs(tabs, 0, PICK_TABS, function(index)
			tab = index
			Fill()
		end) + GAP
		scroll = Widget.Unwrap(Controls.ScrollFrame(frame, width, PICK_ROW * PICK_ROWS + 8, 1, width - 16))
		scroll:SetPoint('TOPLEFT', x, -y)
		empty = ui.Text(scroll.child, 'Nothing matches.', 12, 'muted', width - 32)
		empty:SetPoint('TOPLEFT', 8, -10)
		y = y + scroll:GetHeight() + GAP
		local clear = ui.Button(frame, 'Clear the bar', 'secondary', function()
			IconBars.Pin(Keys(function(entry) return IconBars.BarOf(entry.key) == editing end), nil)
			Changed()
		end)
		clear:SetPoint('TOPRIGHT', -x, -y)
		local all = ui.Button(frame, 'Add all', 'secondary', function()
			IconBars.Pin(Keys(function(entry) return Matches(entry) and not entry.hidden and IconBars.BarOf(entry.key) ~= editing end), editing)
			Changed()
		end)
		all:SetPoint('RIGHT', clear, 'LEFT', -GAP, 0)
		countText = ui.Text(frame, '', 11, 'muted')
		countText:SetPoint('LEFT', frame, 'TOPLEFT', x, -(y + clear:GetHeight() / 2))
		frame:SetHeight(y + clear:GetHeight() + x)
	end
	spec.onShow = Fill
	spec.onHide = function()
		if not dirty then return end
		dirty = false
		SelectBar(editing)
	end

	return { slot = 'input', build = function(parent)
		local button = CreateFrame('Button', nil, parent)
		local plus = ui.Glyph(button, 'plus', DASH.PLUS, 'text')
		plus:SetPoint('LEFT', DASH.PAD, 0)
		local label = ui.Text(button, 'Add icons', 11, 'text')
		label:SetPoint('LEFT', DASH.PAD + DASH.PLUS + DASH.GAP, 0)
		local width = Widget.EvenSize(DASH.PAD * 2 + DASH.PLUS + DASH.GAP + label:GetStringWidth())
		button:SetSize(width, DASH.HEIGHT)
		local edges = DashEdges(button)
		SizeDashes(edges, width, DASH.HEIGHT)
		local function Tone(edgeRole, textRole)
			for _, edge in ipairs(edges) do Window():Paint(edge, edgeRole) end
			Window():Paint(plus, textRole)
			Window():Paint(label, textRole)
		end
		Tone('muted', 'text')
		button:SetScript('OnEnter', function() Tone('accent', 'accent') end)
		button:SetScript('OnLeave', function() Tone('muted', 'text') end)
		button:SetScript('OnClick', function(self) ui.Popover(self, spec) end)
		return button
	end }
end

local function EyeTool(ui, tooltip, isOff, turn)
	return { slot = 'icon', build = function(parent)
		local button
		button = ui.IconButton(parent, 'eye', tooltip, function()
			turn(not isOff())
			RefreshPreview()
			Repaint()
		end)
		ui.Bind(button, function() Widget.SetGlyph(button.glyph, BUILib.GetLibMedia(isOff() and 'hide' or 'eye')) end)
		return button
	end }
end

local function DimWhenOff(ui, icon, isOff)
	ui.Bind(icon, function()
		local off = isOff()
		icon:SetDesaturated(off)
		icon:SetAlpha(off and OFF_ALPHA or 1)
	end)
end

local function ButtonsChanged()
	AddonButtons.Refresh()
	ButtonBar.Refresh()
	RefreshPreview()
end

local function CornerTool(bar)
	return { entries = CORNERS, width = CORNER_WIDTH,
		get = function() return PlaceValue(bar()) end,
		set = function(value)
			local current = bar()
			local corner, grow, where = strsplit(':', value)
			current.corner, current.grow, current.outside = corner, grow, where == 'OUT'
			current.offsetX, current.offsetY = 0, 0
		end }
end

local function OffsetTool(bar)
	return { icon = 'location', tooltip = 'Nudge this bar', title = 'Offsets', options = {
		Kit.Pixels({ label = 'Horizontal offset', min = -OFFSET_RANGE, max = OFFSET_RANGE, step = 1, get = function() return bar().offsetX end, set = function(value) ShiftBar(bar(), value, bar().offsetY) end }),
		Kit.Pixels({ label = 'Vertical offset', min = -OFFSET_RANGE, max = OFFSET_RANGE, step = 1, get = function() return bar().offsetY end, set = function(value) ShiftBar(bar(), bar().offsetX, value) end }),
	} }
end

local function BarRows(ui, board, page)
	local bars = Bars()
	local bar = EditingBar()
	local _, loose, _, byKey = Placement(Shown)
	local entries = BarEntries(bar, byKey, {})

	local mates = {}
	for _, other in ipairs(bars) do
		if bar.linked and other.linked and other ~= bar then mates[#mates + 1] = other.name end
	end
	local about = #mates > 0 and ('Linked: it moves together with ' .. table.concat(mates, ' and '))
		or format('%d of %d bars. Pick one to edit it, or drag it on the preview to move it', #bars, IconBars.MAX)
	board:AddTools('Bar', about, {
		BarCombo(ui),
		{ icon = 'text', size = 11, tooltip = 'Rename this bar', title = 'Rename', options = {
			{ kind = 'input', label = 'Name', placeholder = 'Bar name', get = function() return EditingBar().name end, set = function(value)
				value = strtrim(value)
				if value ~= '' then EditingBar().name = value end
			end },
		} },
	}, IconBarsChanged)
	board:AddTools('On the bar', format('%d on it, %d in the flyout', #entries, loose), {
		IconPicker(ui),
		CornerTool(EditingBar),
		OffsetTool(EditingBar),
	}, IconBarsChanged)

	if #entries == 0 then
		board:AddRow('Nothing on this bar yet', 'Add icons above, everything else waits in the flyout')
		return
	end
	board:DragList(function(index, delta, count)
		Layout.ShiftBlock(entries, index, delta, count)
		page:Resize()
	end, function()
		local items = {}
		for position, entry in ipairs(entries) do items[position] = entry.key end
		for _, key in ipairs(bar.items) do
			if not byKey[key] then items[#items + 1] = key end
		end
		bar.items = items
		IconBarsChanged()
	end)
	for _, entry in ipairs(entries) do
		local row = board:AddDragTools(entry.name, nil, entry.art, {
			{ tooltip = 'Icon settings', title = entry.name, options = {
				{ label = 'Zoom in percent', min = 50, max = 200, step = 5, get = function() return IconConfig().zoom[entry.key] or 100 end, set = function(value) IconConfig().zoom[entry.key] = value end },
			} },
			EyeTool(ui, 'Show or hide this icon everywhere', function() return entry.hidden end, function(off) SetHidden(entry, off) end),
			{ icon = 'x', tooltip = 'Send it to the flyout', onClick = function()
				Pin(entry, nil)
				SelectBar(editing)
			end },
		}, IconBarsChanged)
		ApplyArt(row.icon, entry)
		DimWhenOff(ui, row.icon, function() return entry.hidden end)
	end
end

local function DrawerRow(board)
	board:AddTools('Drawer', 'The edge of the map its tab sits on', {
		{ entries = SIDES, width = MENU_WIDTH, get = function() return Interface().drawerSide end, set = function(value) Interface().drawerSide = value end },
		{ icon = 'location', tooltip = 'Nudge the tab', title = 'Offsets', options = {
			Kit.Pixels({ label = 'Horizontal offset', min = -300, max = 300, step = 1, get = function() return Interface().drawerX end, set = function(value) Interface().drawerX = value end }),
			Kit.Pixels({ label = 'Vertical offset', min = -300, max = 300, step = 1, get = function() return Interface().drawerY end, set = function(value) Interface().drawerY = value end }),
		} },
	}, ButtonsChanged)
end

local function ButtonBarRow(board)
	board:AddTools('Button bar', 'The side of the map it hangs on, and its look', {
		{ entries = SIDES, width = MENU_WIDTH, get = function() return Buttons().side end, set = function(value) Buttons().side = value end },
		{ kind = 'swatch', tooltip = 'Tile background', opacity = true,
			get = function() local color = Buttons().background return color[1], color[2], color[3], color[4] end,
			set = function(red, green, blue, alpha) Buttons().background = { red, green, blue, alpha } end },
		{ tooltip = 'Size and spacing', title = 'Button bar', options = {
			{ label = 'Icon size', min = 12, max = 40, step = 1, get = function() return Buttons().size end, set = function(value) Buttons().size = value end },
			{ label = 'Spacing', min = -1, max = 10, step = 1, get = function() return Buttons().spacing end, set = function(value) Buttons().spacing = value end },
			{ label = 'Per line, 0 keeps one line', min = 0, max = 20, step = 1, get = function() return Buttons().perLine end, set = function(value) Buttons().perLine = value end },
		} },
		{ icon = 'location', tooltip = 'Align, gap and offsets', title = 'Position', options = {
			{ label = 'Align', entries = ALIGNS, get = function() return Buttons().align end, set = function(value) Buttons().align = value end },
			{ label = 'Gap from the map', min = 0, max = 10, step = 1, get = function() return Buttons().gap end, set = function(value) Buttons().gap = value end },
			Kit.Pixels({ label = 'Horizontal offset', min = -300, max = 300, step = 1, get = function() return Buttons().offsetX end, set = function(value) Buttons().offsetX = value end }),
			Kit.Pixels({ label = 'Vertical offset', min = -300, max = 300, step = 1, get = function() return Buttons().offsetY end, set = function(value) Buttons().offsetY = value end }),
		} },
	}, ButtonsChanged)
end

local function MapIconTiles(ui)
	return { slot = 'input', build = function(parent)
		local holder = CreateFrame('Frame', nil, parent)
		holder:SetSize(#MAP_ICONS * (TOGGLE_TILE + TOGGLE_GAP) - TOGGLE_GAP, TOGGLE_TILE)
		for index, def in ipairs(MAP_ICONS) do
			local tile = CreateFrame('Button', nil, holder)
			tile:SetSize(TOGGLE_TILE, TOGGLE_TILE)
			tile:SetPoint('LEFT', (index - 1) * (TOGGLE_TILE + TOGGLE_GAP), 0)
			ui.Box(tile, 'input', 'inputEdge')
			local art = tile:CreateTexture(nil, 'ARTWORK')
			art:SetPoint('TOPLEFT', TOGGLE_INSET, -TOGGLE_INSET)
			art:SetPoint('BOTTOMRIGHT', -TOGGLE_INSET, TOGGLE_INSET)
			MinimapModule.ApplyIndicatorArt(art, def.key)
			DimWhenOff(ui, art, function() return Interface()[def.hide] == true end)
			tile:SetScript('OnEnter', function(self)
				Widget.ShowTip(self, def.name .. (Interface()[def.hide] and '  |  Off, click to turn it back on' or '  |  Click to turn it off'))
			end)
			tile:SetScript('OnLeave', Widget.HideTip)
			tile:SetScript('OnClick', function()
				Interface()[def.hide] = not Interface()[def.hide]
				MinimapModule.ApplyVisibility()
				RefreshPreview()
				Repaint()
			end)
		end
		return holder
	end }
end

local function ButtonRows(ui, board, page, title)
	local entries = AddonButtons.Entries()
	if #entries == 0 then
		board:AddRow('No addon buttons yet', 'They appear here as addons add buttons to the minimap')
		return
	end
	local head, _, count = board:AddTools(title, '', {
		{ build = function(parent)
			return ui.Search(parent, 'Search buttons...', function(text)
				board:FilterDragRows(text)
				page:Resize()
			end)
		end },
	})
	ui.Bind(head, function()
		local shown = 0
		for _, entry in ipairs(entries) do
			if entry.included then shown = shown + 1 end
		end
		count:SetText(format('%d of %d showing. Drag a row to reorder it', shown, #entries))
	end)
	board:DragList(function(index, delta, moved)
		Layout.ShiftBlock(entries, index, delta, moved)
		page:Resize()
	end, function()
		local names = {}
		for position, entry in ipairs(entries) do names[position] = entry.id end
		AddonButtons.SetOrder(names)
		RefreshPreview()
	end)
	for _, entry in ipairs(entries) do
		local row = board:AddDragTools(entry.label, nil, entry.icon or MISSING_ICON, {
			EyeTool(ui, 'Show or hide this button', function() return not entry.included end, function(off)
				entry.included = not off
				AddonButtons.SetIncluded(entry.id, not off)
			end),
		})
		DimWhenOff(ui, row.icon, function() return not entry.included end)
	end
end

local function IconsBoards(ui, parent, width, page)
	local mode = Mode()
	local board = ui.Board(parent, width, {
		stacked = true,
		dragRow = ICON_ROW,
		title = 'Icons',
		description = 'Every icon on the map, in one place. Pick how they show, and only that choice has its settings here.',
	})
	board:AddTools('Show icons as', mode.sub, {
		{ entries = MODES, width = COMBO_WIDTH, get = function() return Mode().value end, set = function(value)
			MinimapModule.SetAddonButtons(value)
			railPage:Rebuild('icons')
		end },
		{ tooltip = 'Icon size and spacing on the map', title = 'Icons on the map', options = {
			{ label = 'Icon size', min = 12, max = 40, step = 1, get = function() return IconConfig().size end, set = function(value) IconConfig().size = value end },
			{ label = 'Spacing', min = 0, max = 10, step = 1, get = function() return IconConfig().spacing end, set = function(value) IconConfig().spacing = value end },
		} },
	}, IconBarsChanged)
	if mode.value == 'ICONBAR' then
		BarRows(ui, board, page)
		return { board }
	end
	if mode.value == 'DRAWER' then DrawerRow(board) else ButtonBarRow(board) end
	board:AddTools('Map icons', 'They stay on the map. Click one to turn it off', {
		MapIconTiles(ui),
		CornerTool(FirstBar),
		OffsetTool(FirstBar),
	}, IconBarsChanged)
	ButtonRows(ui, board, page, mode.value == 'DRAWER' and 'In the drawer' or 'On the button bar')
	return { board }
end

local function TextBoard(ui, parent, width)
	local board = ui.Board(parent, width, {
		stacked = true,
		title = 'Text',
		description = 'The clock, the zone name and the instance difficulty on the map. Drag them in the preview above, or nudge them from their cogs.',
	})
	board:AddTools('Clock', 'The time in the corner of the map', {
		{ kind = 'swatch', tooltip = 'Text color',
			get = function() local color = Interface().minimapClockColor return color.r, color.g, color.b, 1 end,
			set = function(red, green, blue) Interface().minimapClockColor = { r = red, g = green, b = blue } MinimapModule.RefreshClock() end },
		{ entries = fonts, width = MENU_WIDTH,
			get = function() return Interface().minimapClockFont end,
			set = function(value) Interface().minimapClockFont = value MinimapModule.RefreshClock() end },
		{ icon = 'text', tooltip = 'Size', title = 'Clock', options = {
			{ label = 'Size', min = 8, max = 24, step = 1, get = function() return Interface().minimapClockSize end, set = function(value) Interface().minimapClockSize = value MinimapModule.RefreshClock() end },
		} },
		{ tooltip = 'Format and offsets', title = 'Clock', options = {
			{ label = '24-hour', get = function() return Interface().minimapClock24h == true end, set = function(value) Interface().minimapClock24h = value MinimapModule.SetClockFormat(value) end },
			{ label = 'Server time', get = function() return Interface().minimapClockServer == true end, set = function(value) Interface().minimapClockServer = value MinimapModule.SetClockSource(value) end },
			Kit.Pixels({ label = 'Horizontal offset', min = -300, max = 300, step = 1, get = function() return Interface().minimapClockX end, set = function(value) Interface().minimapClockX = value MinimapModule.RefreshClock() end }),
			Kit.Pixels({ label = 'Vertical offset', min = -300, max = 300, step = 1, get = function() return Interface().minimapClockY end, set = function(value) Interface().minimapClockY = value MinimapModule.RefreshClock() end }),
		} },
		{ get = function() return Interface().minimapClock == true end, set = function(value) Interface().minimapClock = value MinimapModule.ToggleClock(value) end },
	}, RefreshPreview)
	board:AddTools('Zone name', 'The zone you are in, at the top of the map', {
		{ kind = 'swatch', tooltip = 'Custom color',
			get = function() local color = Interface().minimapZoneColor return color.r, color.g, color.b, 1 end,
			set = function(red, green, blue)
				Interface().minimapZoneColorCustom = true
				Interface().minimapZoneColor = { r = red, g = green, b = blue }
				MinimapModule.RefreshZoneText()
			end },
		{ entries = fonts, width = MENU_WIDTH,
			get = function() return Interface().minimapZoneFont end,
			set = function(value) Interface().minimapZoneFont = value MinimapModule.RefreshZoneText() end },
		{ icon = 'text', tooltip = 'Size', title = 'Zone name', options = {
			{ label = 'Size', min = 8, max = 24, step = 1, get = function() return Interface().minimapZoneSize end, set = function(value) Interface().minimapZoneSize = value MinimapModule.RefreshZoneText() end },
		} },
		{ tooltip = 'Color and offsets', title = 'Zone name', options = {
			{ label = 'Custom color, off colors by zone type', get = function() return Interface().minimapZoneColorCustom == true end, set = function(value) Interface().minimapZoneColorCustom = value MinimapModule.RefreshZoneText() end },
			Kit.Pixels({ label = 'Horizontal offset', min = -300, max = 300, step = 1, get = function() return Interface().minimapZoneX end, set = function(value) Interface().minimapZoneX = value MinimapModule.RefreshZoneText() end }),
			Kit.Pixels({ label = 'Vertical offset', min = -300, max = 300, step = 1, get = function() return Interface().minimapZoneY end, set = function(value) Interface().minimapZoneY = value MinimapModule.RefreshZoneText() end }),
		} },
		{ get = function() return Interface().minimapZone == true end, set = function(value) Interface().minimapZone = value MinimapModule.ToggleZoneText(value) end },
	}, RefreshPreview)
	board:AddTools('Difficulty', 'Letters for the instance you are in, like M+10 or H25', {
		{ entries = fonts, width = MENU_WIDTH,
			get = function() return Interface().minimapDifficultyFont end,
			set = function(value) Interface().minimapDifficultyFont = value MinimapModule.RefreshDifficulty() end },
		{ icon = 'text', tooltip = 'Size', title = 'Difficulty', options = {
			{ label = 'Size', min = 8, max = 24, step = 1, get = function() return Interface().minimapDifficultySize end, set = function(value) Interface().minimapDifficultySize = value MinimapModule.RefreshDifficulty() end },
		} },
		{ tooltip = 'Offsets', title = 'Difficulty', options = {
			Kit.Pixels({ label = 'Horizontal offset', min = -300, max = 300, step = 1, get = function() return Interface().minimapDifficultyX end, set = function(value) Interface().minimapDifficultyX = value MinimapModule.RefreshDifficulty() end }),
			Kit.Pixels({ label = 'Vertical offset', min = -300, max = 300, step = 1, get = function() return Interface().minimapDifficultyY end, set = function(value) Interface().minimapDifficultyY = value MinimapModule.RefreshDifficulty() end }),
		} },
		{ get = function() return not Interface().minimapHideDifficulty end, set = function(value) Interface().minimapHideDifficulty = not value MinimapModule.ToggleTextDifficulty(value) end },
	}, RefreshPreview)
	return board
end

local function ApplyDatatext()
	Datatext.Apply()
	RefreshPreview()
end

local function DatatextBoard(ui, parent, width)
	local config = Bar()
	local tools = BUI.DatatextBarTools(config, fonts)
	tools[#tools + 1] = { icon = 'location', tooltip = 'Where it hangs on the map', title = 'Position', options = {
		{ label = 'Side of the map', entries = ANCHORS, get = function() return config.anchor end, set = function(value) config.anchor = value end },
		{ label = 'Gap from the map', min = 0, max = 40, step = 1, get = function() return config.gap end, set = function(value) config.gap = value end },
	} }
	tools[#tools + 1] = { get = function() return config.enabled == true end, set = function(value) config.enabled = value end }
	local board = ui.Board(parent, width, {
		stacked = true,
		title = 'Datatext bar',
		description = 'A strip of datatexts attached to the map. It spans the side it hangs on, so width counts on the left and right, height on the top and bottom, and zero fits the text.',
	})
	board:AddTools('Settings', 'Colors, text, layout and where it sits on the map', tools, ApplyDatatext)
	return board
end

local function Panes(ui, shell, parent, width, item, page)
	if BuffFramesPage.Owns(item.id) then return BuffFramesPage.Build(ui, shell, parent, width, item, page) end
	if item.id == 'map' then return { MapBoard(ui, parent, width) } end
	if item.id == 'icons' then return IconsBoards(ui, parent, width, page) end
	if item.id == 'text' then return { TextBoard(ui, parent, width) } end
	return { DatatextBoard(ui, parent, width), BUI.DatatextsBoard(ui, parent, width, Bar(), page, ApplyDatatext) }
end

BUI.PageEngine.RegisterPage('minimap', {
	title = 'Minimap',
	buttonText = 'Minimap',
	icon = 'minimap',
	OnBuild = function(pageFrame)
		fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		local page = Layout.Page(pageFrame, nil, PAGE_WIDTH)
		local enabled = BUI.IsModuleEnabled('minimap')
		local rail
		rail = Layout.RailPage(page:GetTab(1), { window = Window() }, {
			icon = 'minimap',
			title = 'Minimap',
			placeholder = 'Search minimap settings...',
			tabs = PANE_IDS,
			disabled = function(item)
				if BuffFramesPage.Owns(item.id) then return BuffFramesPage.Disabled(item.id) end
				return not enabled
			end,
			tools = {
				{ icon = 'enable', tooltip = 'Turn the minimap module on or off, needs a reload', get = function() return BUI.IsModuleEnabled('minimap') end, set = ConfirmModule },
				{ icon = 'eye', tooltip = 'Unlock the map to drag it, right-click it to lock', get = MinimapModule.IsUnlocked, set = MinimapModule.ToggleUnlock },
			},
			preview = { height = PREVIEW_HEIGHT, build = function(band) preview = BuildPreview(band) end },
			rail = { groups = RAIL_GROUPS, width = RAIL_WIDTH, tall = true },
			build = Panes,
		})
		local Select = rail.Select
		function rail:Select(id)
			Select(self, id)
			Repaint()
		end
		railPage = rail
		pageFrame._page = rail.adapter
		BUI.OnModuleChange('minimapLock', Repaint)
		page:AutoRefresh()
	end,
})
