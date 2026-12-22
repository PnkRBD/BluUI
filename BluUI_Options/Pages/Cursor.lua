local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout, Modals, Widget = BUILib.Layout, BUILib.Modals, BUILib.Widget
local MouseCursor = BUI.MouseCursor

local PAGE_WIDTH = 960
local MENU_WIDTH = 170
local SLIDER_WIDTH = 240
local VISIBILITY_ROOM = 240
local POINTER_SIZE = 18
local POINTER_TIP_X, POINTER_TIP_Y = 5, 2
local LINK_GAP = 8
local SEPARATOR_INSET = 10
local GCD_DURATION = 1.2
local CAST_DURATION = 1.8

local RINGS = {
	{ key = 'main', name = 'Main ring', about = 'Your primary cursor outline' },
	{ key = 'inner', name = 'Inner ring', about = 'Sits inside the main ring' },
	{ key = 'outer', name = 'Outer ring', about = 'Sits outside the main ring' },
}

local BEHAVIORS = {
	{ value = 'static', text = 'Always visible' },
	{ value = 'click', text = 'On click' },
	{ value = 'gcd', text = 'GCD swipe' },
	{ value = 'cast', text = 'Cast progress' },
}

-- talent window art, same names Blizzard uses
local SPEC_ART = {
	[250] = 'deathknight-blood', [251] = 'deathknight-frost', [252] = 'deathknight-unholy',
	[577] = 'demonhunter-havoc', [581] = 'demonhunter-vengeance', [1480] = 'demonhunter-devourer',
	[102] = 'druid-balance', [103] = 'druid-feral', [104] = 'druid-guardian', [105] = 'druid-restoration',
	[1467] = 'evoker-devastation', [1468] = 'evoker-preservation', [1473] = 'evoker-augmentation',
	[253] = 'hunter-beastmastery', [254] = 'hunter-marksmanship', [255] = 'hunter-survival',
	[62] = 'mage-arcane', [63] = 'mage-fire', [64] = 'mage-frost',
	[268] = 'monk-brewmaster', [269] = 'monk-windwalker', [270] = 'monk-mistweaver',
	[65] = 'paladin-holy', [66] = 'paladin-protection', [70] = 'paladin-retribution',
	[256] = 'priest-discipline', [257] = 'priest-holy', [258] = 'priest-shadow',
	[259] = 'rogue-assassination', [260] = 'rogue-outlaw', [261] = 'rogue-subtlety',
	[262] = 'shaman-elemental', [263] = 'shaman-enhancement', [264] = 'shaman-restoration',
	[265] = 'warlock-affliction', [266] = 'warlock-demonology', [267] = 'warlock-destruction',
	[71] = 'warrior-arms', [72] = 'warrior-fury', [73] = 'warrior-protection',
}

local preview

local Window = BUI.OptionsKit.Window

local function Config()
	return BUI.GetDB().cursor
end

local function Restyle()
	MouseCursor.Restyle()
	preview:UpdateRing()
end

local function Changed()
	MouseCursor.Apply()
	preview:UpdateRing()
	Window():Repaint()
end

local resetDialog

local function Reset()
	if resetDialog and resetDialog:IsShown() then return end
	resetDialog = Modals.Confirm({
		title = 'Reset cursor',
		message = 'Put every cursor setting back to its default?',
		confirmText = 'Reset', cancelText = 'Cancel',
		onConfirm = function()
			local config = Config()
			wipe(config)
			for key, value in pairs(CopyTable(BUI.Defaults.profile.cursor)) do config[key] = value end
			MouseCursor.Refresh()
			Changed()
		end,
	})
end

local function BuildPreview(stage, kit)
	local card = stage:GetParent()
	local holder = CreateFrame('Frame', nil, stage)
	holder:SetSize(1, 1)
	holder:SetPoint('CENTER', card, 'CENTER')
	local holderLevel = holder:GetFrameLevel()

	local rings = {}
	for _, ring in ipairs(RINGS) do
		rings[ring.key] = MouseCursor.NewRing(holder)
	end

	local pointerLayer = CreateFrame('Frame', nil, holder)
	pointerLayer:SetSize(1, 1)
	pointerLayer:SetPoint('CENTER')
	pointerLayer:SetFrameLevel(holderLevel + 20)
	local pointer = kit.Glyph(pointerLayer, 'cursor', POINTER_SIZE, 'text', 'OVERLAY')
	pointer:SetPoint('TOPLEFT', pointerLayer, 'CENTER', -POINTER_TIP_X, POINTER_TIP_Y)

	local view = {}
	local held = false
	local lastX, lastY

	function view:UpdateRing()
		local config = Config()
		for key, ring in pairs(rings) do
			local slot = config.slots[key]
			ring.kind = slot.enabled and slot.kind or 'none'
			ring.texture:Hide()
			ring.cooldown:Hide()
			if ring.kind ~= 'none' then
				MouseCursor.StyleRing(ring, slot, holderLevel)
				ring.texture:SetShown(ring.kind == 'static' or (ring.kind == 'click' and held))
			end
		end
	end

	local function Press(down)
		held = down
		local now = GetTime()
		for _, ring in pairs(rings) do
			if ring.kind == 'click' then
				ring.texture:SetShown(down)
			elseif down and (ring.kind == 'gcd' or ring.kind == 'cast') then
				ring.cooldown:Show()
				ring.cooldown:SetCooldown(now, ring.kind == 'gcd' and GCD_DURATION or CAST_DURATION)
			end
		end
	end

	local function Follow(self)
		local cursorX, cursorY = GetCursorPosition()
		if cursorX == lastX and cursorY == lastY then return end
		lastX, lastY = cursorX, cursorY
		local scale = self:GetEffectiveScale()
		holder:SetPoint('CENTER', self, 'BOTTOMLEFT', cursorX / scale - self:GetLeft(), cursorY / scale - self:GetBottom())
	end

	local function Rest(self)
		self:SetScript('OnUpdate', nil)
		lastX, lastY = nil, nil
		if held then Press(false) end
		holder:SetPoint('CENTER', card, 'CENTER')
		pointer:Show()
	end

	stage:EnableMouse(true)
	stage:SetScript('OnEnter', function(self)
		pointer:Hide()
		self:SetScript('OnUpdate', Follow)
	end)
	stage:SetScript('OnLeave', Rest)
	stage:SetScript('OnMouseDown', function(_, button) if button == 'LeftButton' then Press(true) end end)
	stage:SetScript('OnMouseUp', function(_, button) if button == 'LeftButton' then Press(false) end end)
	stage:HookScript('OnShow', function() view:UpdateRing() end)
	stage:HookScript('OnHide', Rest)
	view:UpdateRing()
	return view
end

local function SetCombatOnly(value)
	Config().combatOnly = value
	MouseCursor.Refresh()
	Changed()
end

local function VisibilityItems()
	local combatOnly = Config().combatOnly
	return {
		{ text = 'Always shown', checked = not combatOnly, callback = function() SetCombatOnly(false) end },
		{ text = 'In combat only', checked = combatOnly, callback = function() SetCombatOnly(true) end },
	}
end

local function SizeOption(label, store, key, min, max)
	return {
		label = label, min = min, max = max, step = 1,
		get = function() return store()[key] end,
		set = function(value)
			store()[key] = value
			Restyle()
		end,
		default = function() return BUI.FactoryOf(store())[key] end,
	}
end

local function SameValues(option)
	local current1, current2, current3, current4 = option.get()
	local shipped1, shipped2, shipped3, shipped4 = option.default()
	return current1 == shipped1 and current2 == shipped2 and current3 == shipped3 and current4 == shipped4
end

local function RingRow(kit, board, ring, refreshLinks)
	local function slot() return Config().slots[ring.key] end
	local function shipped() return BUI.FactoryOf(slot()) end

	local behaviour = { entries = BEHAVIORS, width = MENU_WIDTH, get = function() return slot().kind end, set = function(value)
		slot().kind = value
		Changed()
	end, default = function() return shipped().kind end }
	local colour = { kind = 'swatch', opacity = true, tooltip = 'Ring colour', get = function()
		local current = slot()
		return current.colorR, current.colorG, current.colorB, current.alpha
	end, set = function(red, green, blue, alpha)
		local current = slot()
		current.colorR, current.colorG, current.colorB, current.alpha = red, green, blue, alpha
		Restyle()
	end, default = function()
		local factory = shipped()
		return factory.colorR, factory.colorG, factory.colorB, factory.alpha
	end }
	local sizeOffset = SizeOption('Size offset', slot, 'offset', -40, 80)
	local layer = SizeOption('Layer', slot, 'zOrder', 1, 10)
	local shown = { get = function() return slot().enabled == true end, set = function(value)
		slot().enabled = value
		Changed()
	end, default = function() return shipped().enabled == true end }
	local settings = { behaviour, colour, sizeOffset, layer, shown }

	local handle = {}
	function handle.IsChanged()
		for _, option in ipairs(settings) do
			if not SameValues(option) then return true end
		end
		return false
	end
	function handle.ResetQuietly()
		for _, option in ipairs(settings) do option.set(option.default()) end
	end
	local function ResetRing()
		handle.ResetQuietly()
		Changed()
	end

	local _, title = board:AddTools(ring.name, ring.about, {
		behaviour, colour,
		{ tooltip = 'Size and layer', title = ring.name, options = {
			sizeOffset, layer,
			{ label = 'Defaults', text = 'Reset this ring', onClick = ResetRing, separator = true, disabled = function() return not handle.IsChanged() end },
		} },
		shown,
	}, refreshLinks)
	local function BesideTitle(link)
		link:ClearAllPoints()
		link:SetPoint('LEFT', title, 'LEFT', math.ceil(title:GetUnboundedStringWidth()) + LINK_GAP, 0)
	end
	handle.link = BUI.ResetLink(kit, title:GetParent(), 'Reset', ResetRing, handle.IsChanged, BesideTitle)
	return handle
end

local function CursorBoard(kit, parent, width)
	local board = kit.Board(parent, width, { stacked = true, compact = true })
	local half = math.floor(board.panelWidth / 2)
	local row = board:AddRow('Cursor size', nil, board.panelWidth - half + SLIDER_WIDTH)
	local slider = kit.Slider(row, SLIDER_WIDTH, { min = 8, max = 160, step = 1, get = function() return Config().size end, set = function(value)
		Config().size = value
		Restyle()
	end })
	slider:SetPoint('RIGHT', row, 'LEFT', half - kit.ROW_INSET, 0)
	local separator = kit.Fill(row, 'captionLine', 'ARTWORK')
	separator:SetPoint('TOPLEFT', half, -SEPARATOR_INSET)
	separator:SetPoint('BOTTOMLEFT', half, SEPARATOR_INSET)
	Widget.HairlineWidth(separator)
	-- two settings on one row, no room for notes
	kit.RowTitle(row, 'Show the rings', nil, half + kit.ROW_INSET, half - kit.ROW_INSET * 2 - VISIBILITY_ROOM)
	kit.Select(row, {
		icon = 'eye',
		label = 'Visibility',
		value = function() return Config().combatOnly and 'In combat only' or 'Always shown' end,
		items = VisibilityItems,
	}):SetPoint('RIGHT', -kit.ROW_INSET, 0)
	return board
end

local function RingsBoard(kit, parent, width)
	local board = kit.Board(parent, width, { stacked = true, compact = true, title = 'Rings' })
	local handles = {}
	local resetAll
	local function RefreshLinks()
		for _, handle in ipairs(handles) do handle.link.Refresh() end
		resetAll.Refresh()
	end
	for _, ring in ipairs(RINGS) do handles[#handles + 1] = RingRow(kit, board, ring, RefreshLinks) end

	local function AnyChanged()
		for _, handle in ipairs(handles) do
			if handle.IsChanged() then return true end
		end
		return false
	end
	local function ResetAllRings()
		for _, handle in ipairs(handles) do handle.ResetQuietly() end
		Changed()
	end
	resetAll = BUI.ResetLink(kit, board.frame, 'Reset all rings', ResetAllRings, AnyChanged)
	resetAll:SetPoint('TOPRIGHT', board.frame, 'TOPRIGHT', 0, -kit.STACK_TITLE_TOP)
	return board
end

local function SpecArt()
	local art = SPEC_ART[PlayerUtil.GetCurrentSpecID()]
	return art and 'talents-background-' .. art
end

BUI.PageEngine.RegisterPage('cursor', {
	title = 'Cursor',
	buttonText = 'Cursor',
	icon = 'cursor',
	OnBuild = function(pageFrame)
		local page = Layout.Page(pageFrame, PAGE_WIDTH)
		Layout.SplitPage(page:GetTab(1), { window = Window() }, {
			title = 'Cursor',
			disabled = function() return not BUI.IsModuleEnabled('cursor') end,
			enable = { get = function() return BUI.IsModuleEnabled('cursor') end, set = function(value) BUI.SetModuleEnabled('cursor', value) end },
			build = function(kit, main, width)
				return { kit.BoardItem(main, width, CursorBoard), kit.BoardItem(main, width, RingsBoard) }
			end,
			preview = {
				title = 'Live preview',
				caption = 'Move and click here to try it',
				art = SpecArt,
				action = { text = 'Reset to defaults', onClick = Reset },
				build = function(stage, kit) preview = BuildPreview(stage, kit) end,
			},
		})
		pageFrame._page = page
		page:AutoRefresh()
	end,
})
