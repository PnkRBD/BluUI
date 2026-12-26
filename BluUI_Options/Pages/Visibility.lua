local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout, Widget = BUILib.Layout, BUILib.Widget
local Visibility = BUI.Visibility
local Kit = BUI.OptionsKit

local SLIDER_WIDTH = 220
local NOTE = { x = 206, size = 11, gap = 12 }
local ART = { file = 'Interface\\AddOns\\BluUI\\Media\\Textures\\hall_blur.tga' }
local ICON = { size = 44, step = 45 }
local SEGMENT = { count = 5, filled = 3, step = 46 }
local MARKER = { count = 8, size = 16, step = 17 }

local STATES = {
	combat = { name = 'In combat', note = 'While you are fighting' },
	mounted = { name = 'Mounted', note = 'On a mount or in travel form' },
	flying = { name = 'Flying', note = 'In the air' },
	vehicle = { name = 'In a vehicle', note = 'Riding a vehicle' },
	inInstance = { name = 'In an instance', note = 'Dungeons, raids, arenas and battlegrounds' },
	dead = { name = 'Dead', note = 'Dead or a ghost' },
	override = { name = 'Override or puzzle', note = 'An override bar or a puzzle is up' },
	petBattle = { name = 'Pet battle', note = 'During a pet battle' },
	outOfCombat = { name = 'The rest of the time', note = 'When none of the others fit' },
}

-- everything the reset puts back
local SAVED = { 'visibilityOpacity', 'visibilityPriority', 'visibilityModulesDisabled' }

-- the one the picture shows
local picked = 'flying'

local function AddIcons(piece, first, count, x, y)
	local icons = BUI.CDM.PreviewIcons
	for index = 0, count - 1 do
		local icon = icons[(first + index - 1) % #icons + 1]
		piece:AddIcon(icon, ICON.size):SetPoint('TOPLEFT', x + index * ICON.step, -y)
	end
end

local function DrawUnitFrame(piece)
	local box = piece:AddBar(1)
	box:SetAllPoints()
	piece:AddText(box.bar, UnitName('player'), 13, 'LEFT', 8)
	piece:AddText(box.bar, '100%', 13, 'RIGHT', -8)
end

local function DrawCastBar(piece)
	local box = piece:AddBar(0.62)
	box:SetAllPoints()
	piece:AddText(box.bar, 'Holy Light', 11, 'CENTER', 0)
end

local function DrawCooldowns(piece)
	AddIcons(piece, 1, 6, 0, 0)
	AddIcons(piece, 7, 5, math.floor(ICON.step / 2), ICON.step)
end

local function DrawSegments(piece)
	for index = 1, SEGMENT.count do
		local box = piece:AddBar(index <= SEGMENT.filled and 1 or 0)
		box:SetSize(SEGMENT.step - 1, piece:GetHeight())
		box:SetPoint('LEFT', (index - 1) * SEGMENT.step, 0)
	end
end

local function DrawBuff(piece)
	local box = piece:AddIcon(BUI.CDM.PreviewIcons[5], ICON.size)
	box:SetPoint('CENTER')
	piece:AddText(box, '12', 18, 'CENTER', 0)
end

local function DrawMarkers(piece)
	for index = 1, MARKER.count do
		local mark = piece:CreateTexture(nil, 'ARTWORK')
		mark:SetTexture('Interface\\TargetingFrame\\UI-RaidTargetingIcon_' .. index)
		mark:SetSize(MARKER.size, MARKER.size)
		mark:SetPoint('LEFT', (index - 1) * MARKER.step, 0)
	end
end

-- everything that can fade and where it sits in the picture, x counts from the middle
local PIECES = {
	UnitFrames = { name = 'Unit Frames', x = -264, y = 104, width = 210, height = 44, Draw = DrawUnitFrame },
	CastBars = { name = 'Cast Bars', x = -264, y = 152, width = 210, height = 20, Draw = DrawCastBar },
	CDM = { name = 'Cooldown Manager', x = -54, y = 104, width = 269, height = 89, Draw = DrawCooldowns },
	SecondaryPower = { name = 'Secondary Power', x = -34, y = 93, width = 229, height = 10, Draw = DrawSegments },
	PowerBar = {
		name = 'Power Bar', x = 50, y = 64, width = 60, height = 22,
		Draw = function(piece) piece:AddText(piece, '100', 19, 'CENTER', 0) end,
	},
	CustomBars = {
		name = 'Custom Bars', x = 232, y = 104, width = 134, height = 44,
		Draw = function(piece) AddIcons(piece, 4, 3, 0, 0) end,
	},
	BuffTracking = { name = 'Buff Tracking', x = -194, y = 44, width = 44, height = 44, Draw = DrawBuff },
	CooldownFlash = {
		name = 'Cooldown Flash', x = -370, y = 104, width = 44, height = 44,
		Draw = function(piece) AddIcons(piece, 3, 1, 0, 0) end,
	},
	CDAnnouncer = {
		name = 'CD Announcer', x = 214, y = 60, width = 160, height = 20,
		Draw = function(piece) piece:AddText(piece, 'Avenging Wrath ready', 14, 'CENTER', 0) end,
	},
	Markers = { name = 'Markers', x = 232, y = 160, width = 135, height = 16, Draw = DrawMarkers },
}

local function General()
	return BUI.GetDB().general
end

local function Apply()
	Visibility.Update(true)
end

local function Fades(key)
	return not General().visibilityModulesDisabled[key]
end

local function SetFades(key, fades)
	General().visibilityModulesDisabled[key] = not fades or nil
	Apply()
end

local function Pick(state)
	picked = state
	Kit.Repaint()
end

local function AddPiece(ui, card, key)
	local spec = PIECES[key]
	local piece = Kit.Sample(card, BUI.GetGlobalFont)
	piece:SetSize(spec.width, spec.height)
	piece:SetPoint('TOPLEFT', card, 'TOP', spec.x, -spec.y)
	spec.Draw(piece)

	piece:SetScript('OnClick', function()
		SetFades(key, not Fades(key))
		Kit.Repaint()
	end)
	Layout.RowTip(piece, function()
		return spec.name .. (Fades(key) and ': fades, click to keep it on' or ': stays on, click to let it fade')
	end)
	ui.Bind(piece, function()
		piece:Paint(BUI.Tools.GetUnitClassColor('player'))
		piece:SetAlpha(Fades(key) and General().visibilityOpacity[picked] / 100 or 1)
	end)
end

local function Scene(ui, parent, width)
	local card = ui.ArtCard(parent, width, Layout.PREVIEW_HEIGHT, ART)
	for _, key in ipairs(Visibility.GetRegisteredKeys()) do AddPiece(ui, card, key) end
	local name = ui.Shadowed(card, '', 12)
	name:SetPoint('TOPLEFT', 16, -16)
	ui.Bind(card, function() name:SetText(STATES[picked].name) end)
	return card
end

local function FadeOptions()
	local keys = Visibility.GetRegisteredKeys()
	table.sort(keys, function(first, second) return PIECES[first].name < PIECES[second].name end)

	local options = {}
	for index, key in ipairs(keys) do
		options[index] = {
			label = PIECES[key].name,
			get = function() return Fades(key) end,
			set = function(fades) SetFades(key, fades) end,
		}
	end
	return options
end

local function IsChanged()
	local general = General()
	local factory = BUI.FactoryOf(general)
	for _, key in ipairs(SAVED) do
		if not tCompare(general[key], factory[key]) then return true end
	end
	return false
end

local function ResetAll(page)
	local general = General()
	local factory = BUI.FactoryOf(general)
	for _, key in ipairs(SAVED) do general[key] = CopyTable(factory[key]) end
	Apply()
	Kit.RebuildPane(page)
end

local function RowFill(ui, row, role)
	local fill = ui.Fill(row, role)
	fill:SetAllPoints()
	return fill
end

local function AddState(ui, board, row, state)
	local note = STATES[state].note
	ui.Text(row, note, NOTE.size, 'secondaryText'):SetPoint('LEFT', NOTE.x, 0)
	local line = board.rows[#board.rows]
	line.search = line.search .. ' ' .. note:lower()

	local pickedFill, hover = RowFill(ui, row, 'hover'), RowFill(ui, row, 'panel')
	hover:Hide()
	local mark = ui.Fill(row, 'text', 'ARTWORK')
	mark:SetPoint('TOPLEFT')
	mark:SetPoint('BOTTOMLEFT')
	Widget.HairlineWidth(mark, 2)
	ui.Bind(row, function()
		pickedFill:SetShown(picked == state)
		mark:SetShown(picked == state)
	end)
	row:EnableMouse(true)
	row:HookScript('OnEnter', function() hover:Show() end)
	row:HookScript('OnLeave', function() hover:Hide() end)
	row:HookScript('OnMouseDown', function() Pick(state) end)

	-- fives when you drag it, but an odd number you typed in stays
	ui.Slider(row, SLIDER_WIDTH, {
		min = 0, max = 100, step = 5, precise = true,
		get = function() return General().visibilityOpacity[state] end,
		set = function(value)
			General().visibilityOpacity[state] = value
			Apply()
			Pick(state)
		end,
	}):SetPoint('RIGHT', -ui.ROW_INSET, 0)
end

local function StateBoard(ui, parent, width, page)
	local board = ui.Board(parent, width, { compact = true, title = 'When', keepsGrips = true })
	local hint = ui.Text(board.frame, 'The top one that fits wins', NOTE.size, 'secondaryText')
	hint:SetPoint('LEFT', board.title, 'RIGHT', NOTE.gap, 0)
	board.line:SetPoint('LEFT', hint, 'RIGHT', NOTE.gap, 0)
	board:AddTitleLink(ui.Tool(board.frame, { title = 'What fades', options = FadeOptions() }))
	board:AddTitleLink(BUI.ResetLink(ui, board.frame, 'Reset all', function() ResetAll(page) end, IsChanged))

	board:DragList(function(index, delta, count)
		Layout.ShiftBlock(General().visibilityPriority, index, delta, count)
		page:Resize()
	end, function()
		Apply()
		Kit.Repaint()
	end)
	for _, state in ipairs(General().visibilityPriority) do
		AddState(ui, board, board:AddDragRow(STATES[state].name, SLIDER_WIDTH), state)
	end

	-- always last, so there's nothing to drag
	local name = STATES.outOfCombat.name
	local rest = Layout.TableSection.AddRow(board, name)
	rest:SetHeight(board.compactRow)
	ui.RowTitle(rest, name, nil, Layout.DRAG_TITLE_X)
	AddState(ui, board, rest, 'outOfCombat')
	return board
end

BUI.VisibilityPage = {}

function BUI.VisibilityPage.Sections(ui, _, parent, width, page)
	return { Scene(ui, parent, width), StateBoard(ui, parent, width, page) }
end
