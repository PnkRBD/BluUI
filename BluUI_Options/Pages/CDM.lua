local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout, Modals, Motion, Widget = BUILib.Controls, BUILib.Layout, BUILib.Modals, BUILib.Motion, BUILib.Widget
local CDM = BUI.CDM
local CustomBarsPage = BUI.CustomBarsPage
local IconEngine = BUI.IconEngine
local Pixel, Tools = BUI.Pixel, BUI.Tools

local PAGE_WIDTH = 960
local MENU_WIDTH = 150
local SNAPSHOT_WIDTH = 220
local TEXT_OFFSET = { min = -30, max = 30, step = 1 }
local KEYBIND_OFFSET = { min = -20, max = 20, step = 1 }
local BAR_TEXT_OFFSET = { min = -40, max = 40, step = 1 }
local BAR_TEXT_SIZE = { min = 6, max = 24, step = 1 }
local BORDER_SIZE = { min = 0, max = 5, step = 1 }
local SAMPLE = { width = 620, height = 140, icons = 40, slideTime = 0.16, menu = 230 }
local UNKNOWN_ICON = 134400
local WHITE = { 1, 1, 1, 1 }

local SAMPLE_KEYS = { 'Q', 'E', 'R', 'F', 'T', 'G', 'Z', 'X', 'C', 'V' }
local SAMPLE_BARS = {
	{ name = 'Rejuvenation', duration = '12s', fill = 0.78, stacks = '3' },
	{ name = 'Battle Shout', duration = '48s', fill = 0.52 },
	{ name = 'Power Word: Shield', duration = '8s', fill = 0.24, stacks = '2' },
}
local CATEGORIES = {
	essential = Enum.CooldownViewerCategory.Essential,
	utility = Enum.CooldownViewerCategory.Utility,
	buffs = Enum.CooldownViewerCategory.TrackedBuff,
	buffBars = Enum.CooldownViewerCategory.TrackedBar,
}
local VIEWERS = {
	essential = {
		key = 'essential',
		title = 'Essential viewer',
		description = 'The Blizzard Essential viewer, reskinned.',
		frame = 'BUI_EssentialCooldownViewer',
		isCooldowns = true,
	},
	utility = {
		key = 'utility',
		title = 'Utility viewer',
		description = 'Utility and defensive cooldowns from the Utility viewer.',
		frame = 'BUI_UtilityCooldownViewer',
		isCooldowns = true,
	},
	buffs = {
		key = 'buffs',
		title = 'Buff icons',
		description = 'Tracked buff icons from the Buff viewer.',
		frame = 'BUI_BuffCooldownViewer',
		isCooldowns = false,
	},
}

local GLOW_TYPES = {}
for index, glowType in ipairs(CDM.GLOW_TYPES) do GLOW_TYPES[index] = { value = glowType.id, text = glowType.name } end
local POINTS = {
	{ value = 'TOPLEFT', text = 'Top left' },
	{ value = 'TOP', text = 'Top' },
	{ value = 'TOPRIGHT', text = 'Top right' },
	{ value = 'LEFT', text = 'Left' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'RIGHT', text = 'Right' },
	{ value = 'BOTTOMLEFT', text = 'Bottom left' },
	{ value = 'BOTTOM', text = 'Bottom' },
	{ value = 'BOTTOMRIGHT', text = 'Bottom right' },
}
local GROWTHS = {
	{ value = 'DOWN', text = 'Down' },
	{ value = 'UP', text = 'Up' },
}
local STACK_ATTACH = {
	{ value = 'ICON', text = 'The icon' },
	{ value = 'BAR', text = 'The bar' },
}

local EDIT_SYSTEMS = Enum.EditModeCooldownViewerSystemIndices
local EDIT_SETTINGS = Enum.EditModeCooldownViewerSetting
local EDIT_VIEWERS = {
	{ index = EDIT_SYSTEMS.Essential, name = 'Essential' },
	{ index = EDIT_SYSTEMS.Utility, name = 'Utility' },
	{ index = EDIT_SYSTEMS.BuffIcon, name = 'Buff icons' },
	{ index = EDIT_SYSTEMS.BuffBar, name = 'Buff bars' },
}
local EDIT_SETTING_NAMES = {
	[EDIT_SETTINGS.VisibleSetting] = 'Always visible',
	[EDIT_SETTINGS.ShowTimer] = 'Show timer',
	[EDIT_SETTINGS.HideWhenInactive] = 'Hide when inactive',
}

local RAIL_GROUPS = {
	{ title = 'Settings', items = {
		{ id = 'general', label = 'General', icon = 'cog' },
		{ id = 'layouts', label = 'Layouts', icon = 'layout' },
		{ id = 'icons', label = 'Icon management', icon = 'grabber' },
	} },
	{ title = 'Viewers', items = {
		{ id = 'essential', label = 'Essential', icon = 'clock' },
		{ id = 'utility', label = 'Utility', icon = 'cogcube' },
		{ id = 'buffs', label = 'Buff icons', icon = 'glow' },
		{ id = 'buffBars', label = 'Buff bars', icon = 'pill' },
	} },
}
-- the search results count these, don't move them around
local TABS = {
	'general', 'essential', 'utility', 'buffs', 'buffBars', 'layouts', 'icons',
	CustomBarsPage.BarID,
	function() return CustomBarsPage.IMPORT_ID end,
}
local ALL_LAYOUTS = '__all__'
local COUNT = { min = 0, max = 20, step = 1 }
local TEXT_SIZE = { min = 1, max = 30, step = 1 }

local Kit = BUI.OptionsKit
local Repaint, RebuildPane, Option, Toggle, Menu, Eye = Kit.Repaint, Kit.RebuildPane, Kit.Option, Kit.Toggle, Kit.Menu, Kit.Eye
local fonts
local selected = 'general'
local rail, preview
local isHooked = false
local fixAfterCombat = false
local snapshot
local exportChoice = ALL_LAYOUTS

local function Settings()
	return BUI.GetDB().cdm
end

local function RefreshPreview()
	if preview:IsVisible() then preview:Update() end
end

-- whatever changes the icons in the game changes the sample ones too
local function HookRefreshers()
	if isHooked then return end
	isHooked = true
	local function Hook(owner, name)
		hooksecurefunc(owner, name, RefreshPreview)
	end
	Hook(CDM, 'RefreshSkinSettings')
	Hook(CDM, 'RefreshLayoutOnly')
	Hook(CDM, 'RefreshBuffBarSkin')
	Hook(CDM, 'RefreshCooldownStyleFlags')
	Hook(CDM.Keybinds, 'StyleViewer')
	Hook(CDM.Keybinds, 'RefreshViewer')
end

local function SpellOf(icon)
	local cooldown = icon.cooldownInfo
	return cooldown and Tools.SafeNum(cooldown.overrideSpellID or cooldown.spellID)
end

local function TrackedSpells(viewerKey)
	local spells = {}
	local icons, count = CDM.GetTrackedIcons(viewerKey)
	-- nobody counts the buff bars
	for index = 1, count or 0 do
		local icon = icons[index]
		local key, spellID = CDM.GetSortKey(icon), SpellOf(icon)
		if not spellID and type(key) == 'number' then spellID = key end

		local texture = icon.Icon:GetTexture()
		if Tools.IsSecretValue(texture) then texture = nil end
		texture = texture or spellID and C_Spell.GetSpellTexture(spellID)
		if texture then table.insert(spells, { texture = texture, spellID = spellID, key = key }) end
	end
	return spells
end

local function CategorySpells(viewerKey)
	local spells = {}
	for _, cooldownID in ipairs(C_CooldownViewer.GetCooldownViewerCategorySet(CATEGORIES[viewerKey])) do
		local cooldown = C_CooldownViewer.GetCooldownViewerCooldownInfo(cooldownID)
		local spellID = cooldown and (cooldown.overrideSpellID or cooldown.spellID)
		local texture = spellID and C_Spell.GetSpellTexture(spellID)
		if texture then table.insert(spells, { texture = texture, spellID = spellID, key = spellID }) end
	end
	return spells
end

local function ViewerSpells(viewerKey)
	local spells = TrackedSpells(viewerKey)
	return #spells > 0 and spells or CategorySpells(viewerKey)
end

local function LiveIcons(viewerKey, settings)
	local entries, hidden = {}, CDM.GetHiddenIcons(settings)
	for _, icon in ipairs(CDM.GetViewerIcons(viewerKey)) do
		if not CDM.IsIconHiddenByUser(viewerKey, hidden, icon) then
			local spellID, frameData = SpellOf(icon), CDM.FrameData[icon]
			table.insert(entries, {
				texture = icon.Icon:GetTexture() or spellID and C_Spell.GetSpellTexture(spellID) or UNKNOWN_ICON,
				key = CDM.GetSortKey(icon),
				spellID = spellID,
				itemID = frameData and frameData.itemID,
			})
		end
	end
	return entries
end

local function SortByOrder(entries, order)
	local rank = tInvert(order)
	table.sort(entries, function(left, right)
		local leftRank, rightRank = rank[left.key], rank[right.key]
		if leftRank and rightRank then return leftRank < rightRank end
		if leftRank or rightRank then return leftRank ~= nil end
		return tostring(left.key) < tostring(right.key)
	end)
end

-- nothing on screen yet, go by what the viewer could show
local function PossibleIcons(viewerKey, settings)
	local entries, hidden = {}, CDM.GetHiddenIcons(settings)
	for _, spell in ipairs(ViewerSpells(viewerKey)) do
		spell.key = spell.key or spell.spellID
		local isHidden = spell.key and hidden[spell.key] or spell.spellID and hidden[spell.spellID]
		if not isHidden then table.insert(entries, spell) end
	end

	local order = CDM.GetIconOrder(settings)
	if order and #order > 0 then SortByOrder(entries, order) end
	return entries
end

local function ItemName(itemID)
	return C_Item.GetItemNameByID(itemID) or ('Item ' .. itemID)
end

local function KeyName(key)
	if type(key) == 'number' then return C_Spell.GetSpellName(key) or ('Spell ' .. key) end

	local itemID = IconEngine.GetItemEntryID(key)
	if itemID then return ItemName(itemID) end
	local customID = IconEngine.GetCustomKeyID(key)
	if customID then
		local isItem = not C_SpellBook.IsSpellKnown(customID) and C_Item.GetItemInfoInstant(customID)
		return isItem and ItemName(customID) or C_Spell.GetSpellName(customID) or ('Custom ' .. customID)
	end
	local slot = IconEngine.GetTrinketSlotNumber(key)
	if slot then return 'Trinket slot ' .. slot end
	if IconEngine.GetRacialSlotNumber(key) then return 'Racial' end
	return tostring(key)
end

local function EntryName(entry)
	local name = entry.itemID and C_Item.GetItemNameByID(entry.itemID) or entry.spellID and C_Spell.GetSpellName(entry.spellID)
	return name or entry.key and KeyName(entry.key) or 'Icon'
end

local function OpenMenu(items)
	Controls.ContextMenu(items, { width = SAMPLE.menu, window = Kit.Window() })
end

local function WriteText(label, text, size, font, color, outline)
	Pixel.ApplyFont(label, size, font, outline)
	label:SetText(text)
	label:SetTextColor(unpack(color))
end

local function Pin(region, anchor, point, x, y)
	region:ClearAllPoints()
	region:SetPoint(point, anchor, point, x, y)
end

local function Show(settings, key)
	CDM.SetHiddenIcon(settings, key, false)
end

local function OpenRestoreMenu(settings, keys)
	local hidden = {}
	for index, key in ipairs(keys) do hidden[index] = { key = key, name = KeyName(key) } end
	table.sort(hidden, function(left, right) return left.name < right.name end)

	local items = { { title = true, text = 'Restore' } }
	for _, entry in ipairs(hidden) do
		table.insert(items, { text = entry.name, callback = function()
			Show(settings, entry.key)
			CDM.RefreshLayoutOnly()
		end })
	end
	if #keys > 1 then
		table.insert(items, { separator = true })
		table.insert(items, { text = 'Restore all', callback = function()
			for _, key in ipairs(keys) do Show(settings, key) end
			CDM.RefreshLayoutOnly()
		end })
	end
	OpenMenu(items)
end

local function HiddenKeys(settings)
	local keys = {}
	for key, isHidden in pairs(CDM.GetHiddenIcons(settings)) do
		if isHidden == true then table.insert(keys, key) end
	end
	return keys
end

local function SpellMenuItems(settings, spellID)
	return {
		{
			text = CDM.GetProcConfig(spellID) and 'Alert settings, active' or 'Alert settings',
			callback = function() BUI.ShowCDMProcModal(spellID, CDM.RefreshLayoutOnly, settings) end,
		},
		{
			text = CDM.GetIconOverrides(settings)[spellID] and 'Change the icon, custom' or 'Change the icon',
			callback = function() BUI.ShowCDMIconOverrideModal(spellID, settings, CDM.RefreshLayoutOnly) end,
		},
	}
end

-- potions come with several ranks, that one has settings of its own
local function PotionMenuItem(viewerKey, settings, key)
	local icons, count = CDM.GetTrackedIcons(viewerKey)
	for index = 1, count do
		local frameData = CDM.FrameData[icons[index]]
		if frameData and frameData.customIcon and CDM.GetSortKey(icons[index]) == key then
			local itemID, stored = frameData.itemID or frameData.customSpellID, frameData.storedValue
			if frameData.iconType ~= 'consumable' or not CDM.Custom.IsPotionItem(itemID) or not stored then return end
			return {
				text = BUI.CDMPotionTitle(itemID) .. (CDM.GetPotionPrioFor(stored) and ', custom' or ''),
				callback = function() BUI.ShowCDMPotionModal(itemID, stored, false, CDM.RefreshLayoutOnly) end,
			}
		end
	end
end

local function OnlyOnCooldownItem(settings, key)
	local isOn = CDM.IsShowOnlyOnCD(settings, key)
	return { text = 'Show only on cooldown', checked = isOn, callback = function()
		CDM.SetShowOnlyOnCD(settings, key, not isOn)
		CDM.UpdateShowOnlyOnCDWatcher()
		CDM.RefreshLayoutOnly()
	end }
end

local function OpenIconMenu(viewerKey, settings, entry)
	local key = entry.key
	if not key then return end

	local items = { { title = true, text = EntryName(entry) } }
	local spellID = type(key) == 'number' and key or entry.spellID
	if spellID then tAppendAll(items, SpellMenuItems(settings, spellID)) end
	local potion = PotionMenuItem(viewerKey, settings, key)
	if potion then table.insert(items, potion) end
	if viewerKey ~= 'buffs' then table.insert(items, OnlyOnCooldownItem(settings, key)) end
	table.insert(items, { text = '|cffff6060Remove from the viewer|r', callback = function()
		CDM.SetHiddenIcon(settings, key, true)
		CDM.RefreshLayoutOnly()
		BUILib.Toast.Info('Icon removed', 'Click any icon and pick Restore icons to bring it back.')
	end })

	table.insert(items, { separator = true })
	local hidden = HiddenKeys(settings)
	if #hidden > 0 then
		table.insert(items, { text = ('Restore icons, %d'):format(#hidden), callback = function()
			OpenRestoreMenu(settings, hidden)
			return true
		end })
	end
	table.insert(items, { text = 'Manage icons', callback = function() rail:Select('icons') end })
	OpenMenu(items)
end

-- where every sample icon sits, plus the room they take together
local function IconSlots(settings, count)
	local width, height, spacing = settings.iconWidth, settings.iconHeight, settings.spacing
	local perRow = settings.iconsPerRow > 0 and settings.iconsPerRow or count
	local rows, columns = CDM.RowMetrics(count, perRow, settings.row2Count, settings.row3Count)
	local growsUp = settings.rowGrowth == 'Up'
	local function Span(icons, size)
		return icons * size + (icons - 1) * spacing
	end

	local across, down = columns, rows
	if settings.vertical then across, down = rows, columns end
	local slots = { width = Span(across, width), height = Span(down, height) }
	local left = count
	for row = 1, rows do
		local size = CDM.NextRowSize(row, left, perRow, settings.row2Count, settings.row3Count)
		local isPushedLeft = row == rows and rows > 1 and settings.centerLastRow == false
		left = left - size
		for column = 0, size - 1 do
			local slot = {}
			if settings.vertical then
				local place = growsUp and size - 1 - column or column
				slot.x = (row - 1) * (width + spacing)
				slot.y = (slots.height - Span(size, height)) / 2 + place * (height + spacing)
			else
				local place = growsUp and rows - row or row - 1
				slot.x = (isPushedLeft and 0 or (slots.width - Span(size, width)) / 2) + column * (width + spacing)
				slot.y = place * (height + spacing)
			end
			table.insert(slots, slot)
		end
	end
	return slots
end

local function FitSample(frame, width, height)
	frame:SetSize(width, height)
	frame:SetScale(math.min(1, SAMPLE.width / width, SAMPLE.height / height))
end

local drag, ghost
local IconSample = {}

local function FollowMouse()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	ghost:ClearAllPoints()
	ghost:SetPoint('CENTER', UIParent, 'BOTTOMLEFT', x / scale, y / scale)
	drag.sample:DragOver()
end

local function Ghost()
	if ghost then return ghost end
	ghost = CreateFrame('Frame', nil, UIParent)
	ghost:SetFrameStrata(BUILib.GetPopupStrata())
	ghost:SetFrameLevel(BUILib.GetPopupLevel() + 20)
	ghost.texture = ghost:CreateTexture(nil, 'OVERLAY')
	ghost.texture:SetAllPoints()
	ghost.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	ghost:SetScript('OnUpdate', FollowMouse)
	ghost:Hide()
	return ghost
end

function IconSample:SlotUnderMouse()
	local x, y = GetCursorPosition()
	local scale = self:GetEffectiveScale()
	x, y = x / scale - self:GetLeft(), self:GetTop() - y / scale
	for index, slot in ipairs(self.slots) do
		local right, bottom = slot.x + self.settings.iconWidth, slot.y + self.settings.iconHeight
		if x >= slot.x and x <= right and y >= slot.y and y <= bottom then return index end
	end
end

local function SlotWhileDragging(index, from, to)
	if index == from then return to end
	if from < index and index <= to then return index - 1 end
	if to <= index and index < from then return index + 1 end
	return index
end

function IconSample:DragOver()
	local over = self:SlotUnderMouse()
	if not over or over == drag.to then return end

	drag.to = over
	for index in ipairs(self.slots) do
		local slot = self.slots[SlotWhileDragging(index, drag.from, over)]
		Motion.To(self.cells[index], 'x', slot.x, SAMPLE.slideTime, { easing = Motion.Ease.outCubic })
		Motion.To(self.cells[index], 'y', -slot.y, SAMPLE.slideTime, { easing = Motion.Ease.outCubic })
	end
end

function IconSample:StartDrag(cell)
	if not cell.entry.key or not IsControlKeyDown() then return end

	drag = { sample = self, from = cell.slot, to = cell.slot }
	cell:SetAlpha(0)
	local scale = cell:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local picture = Ghost()
	picture:SetSize(cell:GetWidth() * scale, cell:GetHeight() * scale)
	picture.texture:SetTexture(cell.entry.texture)
	picture:Show()
end

function IconSample:StopDrag(cell)
	cell:SetAlpha(1)
	if not drag then return end

	local from, to = drag.from, drag.to
	drag = nil
	ghost:Hide()
	for _, other in ipairs(self.cells) do
		Motion.Finish(other, 'x')
		Motion.Finish(other, 'y')
	end
	-- the icons can change under you while you hold one
	local entries = self.entries
	if to == from or not entries[from] or not entries[to] then return self:Update() end

	table.insert(entries, to, table.remove(entries, from))
	local order = {}
	for _, entry in ipairs(entries) do
		if entry.key then table.insert(order, entry.key) end
	end
	CDM.SetIconOrder(self.settings, order)
	CDM.RefreshLayoutOnly()
end

function IconSample:Cell(index)
	if self.cells[index] then return self.cells[index] end

	local cell = CreateFrame('Button', nil, self)
	cell:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	cell:RegisterForDrag('LeftButton')
	cell.border = cell:CreateTexture(nil, 'BACKGROUND')
	cell.border:SetTexture(Widget.WHITE)
	cell.border:SetAllPoints()
	cell.icon = cell:CreateTexture(nil, 'ARTWORK')
	cell.swipe = cell:CreateTexture(nil, 'ARTWORK', nil, 1)
	cell.swipe:SetTexture(Widget.WHITE)
	cell.cooldown = cell:CreateFontString(nil, 'OVERLAY')
	cell.stack = cell:CreateFontString(nil, 'OVERLAY')
	cell.keybind = cell:CreateFontString(nil, 'OVERLAY')

	cell:SetScript('OnClick', function() OpenIconMenu(self.viewer.key, self.settings, cell.entry) end)
	cell:SetScript('OnDragStart', function() self:StartDrag(cell) end)
	cell:SetScript('OnDragStop', function() self:StopDrag(cell) end)
	cell:SetScript('OnLeave', Widget.HideTip)
	cell:SetScript('OnEnter', function()
		if not cell.entry.key then return end
		Widget.ShowTip(cell, EntryName(cell.entry) .. '|n|cff888888Ctrl drag to reorder, click for options|r')
	end)
	self.cells[index] = cell
	return cell
end

function IconSample:PaintIcon(cell)
	local settings, size = self.settings, self.settings.borderSize
	local red, green, blue, alpha = unpack(settings.borderColor)
	cell.border:SetVertexColor(red, green, blue, size > 0 and alpha or 0)
	cell.icon:ClearAllPoints()
	cell.icon:SetPoint('TOPLEFT', size, -size)
	cell.icon:SetPoint('BOTTOMRIGHT', -size, size)
	cell.icon:SetTexture(cell.entry.texture)
	cell.icon:SetTexCoord(CDM.GetAspectTexCoords(settings.zoom, settings.iconWidth, settings.iconHeight, settings.keepAspectRatio))
end

function IconSample:PaintCooldown(cell)
	local settings = self.settings
	-- a few of them, or you can't tell what the swipe looks like
	local isRunning = cell.slot % 3 == 2
	cell.swipe:SetShown(isRunning)
	cell.cooldown:SetShown(isRunning)
	if not isRunning then return end

	local edge, inset = settings.reverseSwipe and 'TOP' or 'BOTTOM', settings.borderSize * 2
	cell.swipe:SetSize(math.max(1, settings.iconWidth - inset), math.max(1, (settings.iconHeight - inset) * 0.55))
	Pin(cell.swipe, cell.icon, edge, 0, 0)
	cell.swipe:SetVertexColor(unpack(settings.swipeColor))

	local point, size, offsetY = settings.cooldownTextPosition, settings.cooldownTextSize, settings.cooldownTextOffsetY
	if point == 'CENTER' then offsetY = offsetY - Tools.CooldownTextCenterDrop(size) end
	WriteText(cell.cooldown, tostring(2 + cell.slot), size, BUI.GetGlobalFont(), settings.cooldownTextColor, 'OUTLINE')
	Pin(cell.cooldown, cell.icon, point, settings.cooldownTextOffsetX, offsetY)
end

function IconSample:PaintStack(cell)
	local settings, hasStacks = self.settings, cell.slot % 4 == 3
	cell.stack:SetShown(hasStacks)
	if not hasStacks then return end

	WriteText(cell.stack, '2', settings.textSize, BUI.GetGlobalFont(), settings.textColor, 'OUTLINE')
	Pin(cell.stack, cell.icon, settings.textPosition, settings.textOffsetX, settings.textOffsetY)
end

function IconSample:PaintKeybind(cell)
	local settings = self.settings
	local isShown = self.viewer.isCooldowns and settings.showKeybinds
	cell.keybind:SetShown(isShown)
	if not isShown then return end

	local key = SAMPLE_KEYS[(cell.slot - 1) % #SAMPLE_KEYS + 1]
	WriteText(cell.keybind, key, settings.keybindFontSize, BUI.GetFontByName(settings.keybindFont), settings.keybindColor, 'OUTLINE')
	Pin(cell.keybind, cell.icon, settings.keybindAnchor, settings.keybindOffsetX, settings.keybindOffsetY)
end

function IconSample:Update()
	local settings = Settings()[self.viewer.key]
	local entries = LiveIcons(self.viewer.key, settings)
	if #entries == 0 then entries = PossibleIcons(self.viewer.key, settings) end
	if #entries == 0 then return self:Hide() end

	local slots = IconSlots(settings, math.min(#entries, SAMPLE.icons))
	self.settings, self.entries, self.slots = settings, entries, slots
	FitSample(self, slots.width, slots.height)
	for index, slot in ipairs(slots) do
		local cell = self:Cell(index)
		cell.slot, cell.entry = index, entries[index]
		cell:ClearAllPoints()
		cell:SetPoint('TOPLEFT', slot.x, -slot.y)
		cell:SetSize(settings.iconWidth, settings.iconHeight)
		cell:SetAlpha(1)
		cell:Show()
		self:PaintIcon(cell)
		self:PaintCooldown(cell)
		self:PaintStack(cell)
		self:PaintKeybind(cell)
	end
	for index = #slots + 1, #self.cells do self.cells[index]:Hide() end
	self:Show()
end

local BarSample = {}

function BarSample:OpenBarMenu(bar)
	OpenMenu({
		{ title = true, text = bar.spellName },
		{
			text = CDM.GetProcConfig(bar.spellID) and 'Alert settings, active' or 'Alert settings',
			callback = function() BUI.ShowCDMProcModal(bar.spellID, function() self:Update() end) end,
		},
	})
end

function BarSample:Fill(layer)
	local fill = self:CreateTexture(nil, layer)
	fill:SetTexture(Widget.WHITE)
	return fill
end

function BarSample:Bar(index)
	if self.bars[index] then return self.bars[index] end

	-- all on one frame, or the borders of two bars cover each other
	local bar = {
		border = self:Fill('BACKGROUND'),
		background = self:Fill('BORDER'),
		fill = self:CreateTexture(nil, 'ARTWORK'),
		iconBorder = self:Fill('BACKGROUND'),
		icon = self:CreateTexture(nil, 'ARTWORK'),
		name = self:CreateFontString(nil, 'OVERLAY'),
		duration = self:CreateFontString(nil, 'OVERLAY'),
		stacks = self:CreateFontString(nil, 'OVERLAY', nil, 1),
		button = CreateFrame('Button', nil, self),
	}
	bar.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	local button = bar.button
	button:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	button:SetScript('OnClick', function() self:OpenBarMenu(button) end)
	button:SetScript('OnLeave', Widget.HideTip)
	button:SetScript('OnEnter', function()
		Widget.ShowTip(button, button.spellName .. '|n|cff888888Click for options|r')
	end)
	self.bars[index] = bar
	return bar
end

local function BarColor(settings)
	if not settings.useClassColor then return unpack(settings.barColor) end
	return RAID_CLASS_COLORS[UnitClassBase('player')]:GetRGB()
end

local function PlaceBox(region, x, y, width, height)
	region:ClearAllPoints()
	region:SetPoint('TOPLEFT', x, -y)
	region:SetSize(width, height)
end

function BarSample:PaintBorder(border, x, y, width, height)
	local size = self.settings.borderSize
	local red, green, blue, alpha = unpack(self.settings.borderColor)
	PlaceBox(border, x - size, y - size, width + size * 2, height + size * 2)
	border:SetVertexColor(red, green, blue, size > 0 and alpha or 0)
end

function BarSample:PaintIcon(bar, y, texture)
	local settings = self.settings
	bar.icon:SetShown(settings.showIcon)
	bar.iconBorder:SetShown(settings.showIcon)
	if not settings.showIcon then return end

	local size = settings.iconSize
	PlaceBox(bar.icon, 0, y, size, size)
	bar.icon:SetTexture(texture)
	self:PaintBorder(bar.iconBorder, 0, y, size, size)
end

function BarSample:PaintBar(bar, x, y, fill)
	local width, height = self.settings.barWidth, self.settings.barHeight
	self:PaintBorder(bar.border, x, y, width, height)
	PlaceBox(bar.background, x, y, width, height)
	bar.background:SetVertexColor(unpack(self.settings.bgColor))
	PlaceBox(bar.fill, x, y, math.max(1, width * fill), height)
	bar.fill:SetTexture(BUI.GetGlobalTexture())
	bar.fill:SetVertexColor(BarColor(self.settings))
	bar.border:Show()
	bar.background:Show()
	bar.fill:Show()
end

function BarSample:PaintTexts(bar, name, sample)
	local settings, font = self.settings, BUI.GetGlobalFont()
	bar.name:SetShown(settings.showName)
	if settings.showName then
		WriteText(bar.name, name, settings.nameSize, font, WHITE)
		Pin(bar.name, bar.background, 'LEFT', 4, 0)
	end

	bar.duration:SetShown(settings.showDuration)
	if settings.showDuration then
		WriteText(bar.duration, sample.duration, settings.durationSize, font, WHITE)
		Pin(bar.duration, bar.background, settings.durationPoint, settings.durationOffsetX, settings.durationOffsetY)
	end

	local hasStacks = settings.showStacks and sample.stacks ~= nil
	bar.stacks:SetShown(hasStacks)
	if hasStacks then
		local anchor = settings.showIcon and settings.stackAttach == 'ICON' and bar.icon or bar.background
		WriteText(bar.stacks, sample.stacks, settings.stackSize, font, settings.stackColor, 'OUTLINE')
		Pin(bar.stacks, anchor, settings.stackPoint, settings.stackOffsetX, settings.stackOffsetY)
	end
end

function BarSample:Update()
	local settings, spells = Settings().buffBars, ViewerSpells('buffBars')
	local count = math.min(#spells, #SAMPLE_BARS)
	if count == 0 then return self:Hide() end

	self.settings = settings
	local iconSize, barLeft = 0, 0
	if settings.showIcon then iconSize, barLeft = settings.iconSize, settings.iconSize + 2 end
	local rowHeight, width = math.max(settings.barHeight, iconSize), barLeft + settings.barWidth
	FitSample(self, width, count * rowHeight + (count - 1) * settings.spacing)

	for index, sample in ipairs(SAMPLE_BARS) do
		local spell = spells[index]
		if spell then
			local bar, border = self:Bar(index), settings.borderSize
			local name = C_Spell.GetSpellName(spell.spellID) or sample.name
			local top = (settings.growDirection == 'UP' and count - index or index - 1) * (rowHeight + settings.spacing)
			self:PaintIcon(bar, top + (rowHeight - iconSize) / 2, spell.texture)
			self:PaintBar(bar, barLeft, top + (rowHeight - settings.barHeight) / 2, sample.fill)
			self:PaintTexts(bar, name, sample)
			bar.button.spellID, bar.button.spellName = spell.spellID, name
			PlaceBox(bar.button, -border, top, width + border * 2, rowHeight)
			bar.button:Show()
		elseif self.bars[index] then
			for _, region in pairs(self.bars[index]) do region:Hide() end
		end
	end
	self:Show()
end

local Preview = {}

function Preview:Update()
	for _, sample in pairs(self.samples) do sample:Hide() end
	local isCustomBar = CustomBarsPage.Owns(selected)
	self.customBars:SetShown(isCustomBar)
	if isCustomBar then
		self.note:Hide()
		return self.customBars:Update()
	end

	local sample = self.samples[selected] or self.samples.essential
	sample:Update()
	self.note:SetShown(not sample:IsShown())
end

local function NewSample(stage, methods, key)
	local sample = Mixin(CreateFrame('Frame', nil, stage), methods)
	sample:SetPoint('CENTER')
	sample.viewer = VIEWERS[key]
	sample.cells, sample.bars = {}, {}
	return sample
end

local function BuildPreview(band, kit)
	local stage = CreateFrame('Frame', nil, band)
	stage:SetAllPoints()
	stage:SetClipsChildren(true)

	preview = Mixin(band, Preview)
	preview.samples = {
		essential = NewSample(stage, IconSample, 'essential'),
		utility = NewSample(stage, IconSample, 'utility'),
		buffs = NewSample(stage, IconSample, 'buffs'),
		buffBars = NewSample(stage, BarSample),
	}
	preview.customBars = CustomBarsPage.PreviewStage(band, kit)
	preview.note = kit.Text(band, 'Nothing tracked in this viewer yet', 12, 'muted')
	preview.note:SetPoint('CENTER')
	preview:HookScript('OnShow', preview.Update)
end

local function Confirm(question)
	question.parent = Kit.Window().frame
	Modals.Confirm(question)
end

local function Failed(title, message)
	Modals.Message({ parent = Kit.Window().frame, title = title, message = message })
end

local function ConfirmSkin(title, message, apply, later)
	Confirm({
		title = title,
		message = message,
		confirmText = 'Reload now',
		laterText = 'Later',
		cancelText = 'Cancel',
		onConfirm = function()
			apply()
			BUI.Reload()
		end,
		onLater = later,
		onCancel = Repaint,
	})
end

local function OfferReload(title, message)
	Confirm({ title = title, message = message, confirmText = 'Reload', cancelText = 'Later', onConfirm = BUI.Reload })
end

local function NewBoard(ui, parent, width, title, description)
	return BUI.ResetBoard(ui, ui.Board(parent, width, { title = title, description = description }))
end

local function RefreshEditMode()
	if selected == 'general' then RebuildPane(rail) end
end

local function NeedsFix(check)
	return check.isReady and not check.isPreset and not check.isCompliant
end

local function EditModeStatus(check)
	if not check.isReady then return 'Reload to load Edit Mode' end
	if check.isPreset then return 'Make a custom Edit Mode layout' end
	if fixAfterCombat then return 'Edit Mode fix applies after combat' end
	return check.isCompliant and 'Edit Mode is set up' or 'Edit Mode needs a fix'
end

local function MissingSettings(check)
	local missing, parts = {}, {}
	for _, mismatch in ipairs(check.mismatches) do
		table.insert(GetOrCreateTableEntry(missing, mismatch.systemIndex), EDIT_SETTING_NAMES[mismatch.setting])
	end
	for _, viewer in ipairs(EDIT_VIEWERS) do
		local names = missing[viewer.index]
		if names then table.insert(parts, viewer.name .. ': ' .. table.concat(names, ', ')) end
	end
	return 'Edit Mode needs these: ' .. table.concat(parts, '. ')
end

local function ApplyEditModeFix()
	local EditModeLock = CDM.EditModeLock
	if EditModeLock.ApplyRecommendedSettings() == 'in_combat' and not fixAfterCombat then
		fixAfterCombat = true
		BUI.Events:AfterCombat(function()
			fixAfterCombat = false
			EditModeLock.ApplyRecommendedSettings()
			RefreshEditMode()
		end, 'CDM.ApplyEditModeFix')
	end
	RefreshEditMode()
end

local function SetupBoard(ui, parent, width)
	local board = NewBoard(ui, parent, width, 'Cooldown Manager', 'Skin, arrange and extend the Blizzard Cooldown Manager.')
	local check = CDM.EditModeLock.GetCompliance()
	local tools = {
		{ text = 'Advanced CDM', onClick = BUI.ToggleCooldownSettings },
		{ key = 'editMode', text = 'Edit Mode', onClick = SLASH_EDITMODE1 and nop or BUI.ToggleEditMode },
		{ title = 'Advanced CDM', options = { Toggle(Settings(), 'BluUI overlay on the panel', 'showBlizzardOverlay') } },
	}
	if NeedsFix(check) then
		table.insert(tools, 1, { text = 'Apply fix', tooltip = MissingSettings(check), onClick = ApplyEditModeFix })
	end

	local row = board:AddTools('Blizzard settings', EditModeStatus(check), tools)
	BUI.SecureRelay.Attach(row.controls.editMode, { action = function() return BUI.SecureRelay.Slash('EDITMODE') end })
	return board
end

local function FontMenu()
	local general, GLOBAL = BUI.GetDB().general, BUI.C.GLOBAL_OPTION
	return {
		entries = fonts,
		width = MENU_WIDTH,
		get = function() return general.cdmFont or GLOBAL end,
		default = function() return BUI.FactoryOf(general).cdmFont or GLOBAL end,
		set = function(font)
			general.cdmFont = font ~= GLOBAL and font or nil
		end,
	}
end

local function BehaviorBoard(ui, parent, width)
	local settings = Settings()
	local board = NewBoard(ui, parent, width, 'Behavior', 'How the viewers act and what they show.')
	board:AddSwitch('Sync settings', function() return settings.syncViewers end, function(isOn)
		settings.syncViewers = isOn
	end, 'Essential and Utility share their look')
	board:AddSwitch('Tooltips', function() return settings.showTooltips end, function(isOn)
		settings.showTooltips = isOn
		CDM.MarkAllDirty()
	end, 'Spell tooltips on hover')
	board:AddSwitch('Buff time on cooldowns', function() return settings.showBuffDuration end, CDM.SetShowBuffDuration, 'Off shows the cooldown instead')
	board:AddTools('Font', 'Timer and stack text', { FontMenu() }, CDM.RefreshSkinSettings)
	return board
end

local function IsGlowShown()
	return CDM.glowPreview ~= nil and CDM.glowPreview:IsShown()
end

local function AddGlowRow(board)
	local glow = Settings().glow
	board:AddTools('Custom glows', 'Proc glow on the icons', {
		Kit.Color(glow, 'Glow color', 'color', { onChange = CDM.RefreshGlowPreview }),
		Menu(glow, 'type', GLOW_TYPES),
		{ title = 'Glow shape', options = {
			Option(glow, 'Speed %', 'speed', { min = 25, max = 400, step = 25 }),
			Option(glow, 'Lines, pixel style', 'lines', { min = 4, max = 16, step = 1 }),
			Option(glow, 'Thickness, pixel style', 'thickness', { min = 1, max = 5, step = 1 }),
		} },
		Eye('Preview the glow', IsGlowShown, function(isOn)
			if isOn then CDM.ShowGlowPreview() else CDM.HideGlowPreview() end
		end),
		Toggle(glow, nil, 'enabled', { onChange = CDM.RefreshSkinSettings }),
	}, CDM.RefreshActiveGlows)
end

local function AddAssistRow(board)
	board:AddTools('Assisted highlight', 'Blizzard\'s next-spell marker', {
		Kit.Color(Settings().assist, 'Highlight color', 'color'),
		{ get = function() return GetCVarBool('assistedCombatHighlight') end, set = function(isOn)
			if InCombatLockdown() then return Repaint() end
			SetCVar('assistedCombatHighlight', isOn and '1' or '0')
		end },
	}, CDM.RefreshAssistHighlight)
end

local function AddPressRow(board)
	local press = Settings().pressHighlight
	board:AddTools('Keypress highlight', 'Flash the icon when its key is pressed', {
		Kit.Color(press, 'Tint color', 'tintColor'),
		Menu(press, 'overlayStyle', CDM.PressHighlight.OVERLAY_STYLES),
		{ title = 'Keypress highlight', options = {
			Toggle(press, 'Tint the icon', 'showTint'),
			Toggle(press, 'Show the border', 'showBorder'),
			Kit.Color(press, 'Border color', 'borderColor'),
		} },
		Toggle(press, nil, 'enabled'),
	}, CDM.PressHighlight.Refresh)
end

local function EffectsBoard(ui, parent, width)
	local board = NewBoard(ui, parent, width, 'Glow and highlights', 'Procs, the assisted rotation marker and key presses.')
	AddGlowRow(board)
	AddAssistRow(board)
	AddPressRow(board)
	return board
end

local function GeneralPane(ui, parent, width)
	return {
		SetupBoard(ui, parent, width),
		BehaviorBoard(ui, parent, width),
		EffectsBoard(ui, parent, width),
	}
end

-- synced settings go to essential and utility, the module refreshes those itself
local function RefreshLook(viewer, key)
	if viewer.isCooldowns and CDM.SyncSetting(key, Settings()[viewer.key][key]) then return end
	if CDM.SIZE_SETTINGS[key] then CDM.RefreshSizeSettings() else CDM.RefreshSkinSettings() end
end

local function RefreshRows(viewer, key)
	if viewer.isCooldowns and CDM.SyncSettingLayout(key, Settings()[viewer.key][key]) then return end
	CDM.RefreshLayoutOnly()
end

local function RefreshSwipe(viewer, key)
	if viewer.isCooldowns then CDM.SyncSetting(key, Settings()[viewer.key][key]) end
	CDM.RefreshCooldownStyleFlags()
end

local function ViewerOption(refresh, viewer, make, label, key, extra)
	local option = make(Settings()[viewer.key], label, key, extra)
	option.onChange = function() refresh(viewer, key) end
	return option
end

local function Look(...) return ViewerOption(RefreshLook, ...) end
local function Rows(...) return ViewerOption(RefreshRows, ...) end
local function Swipe(...) return ViewerOption(RefreshSwipe, ...) end

-- centering moves the viewer right away, the rest is just saved
local function PositionSettings(viewer, settings)
	return setmetatable({}, {
		__index = settings,
		__newindex = function(_, key, value)
			if key ~= 'centerHorizontally' then
				settings[key] = value
				return
			end
			if viewer.isCooldowns then CDM.SyncSetting(key, value) end
			CDM.OnCenterHorizontallyChanged(viewer.key, value)
		end,
	})
end

local function IsBuffsPreviewShown()
	local buffs = CDM.state.buffsPreview
	return buffs ~= nil and buffs:IsShown()
end

local function SkinSwitch(viewer, settings)
	return { get = function() return settings.enabled end, set = function(isOn)
		local function Apply()
			settings.enabled = isOn
		end
		local title = viewer.title .. (isOn and ' skin on' or ' skin off')
		ConfirmSkin(title, 'This needs a reload of the interface to take effect.', Apply, Apply)
	end }
end

local function AddViewerRow(board, viewer, settings)
	local tools = { BUI.PositionTool(PositionSettings(viewer, settings), {
		fields = { posX = 'positionX', posY = 'positionY' },
		selfTag = viewer.frame,
	}) }
	if viewer.key == 'buffs' then
		table.insert(tools, Eye('Show a movable preview of the buff icons', IsBuffsPreviewShown, function(isOn)
			if isOn then CDM.ShowBuffsPreview() else CDM.HideBuffsPreview() end
		end))
	end
	table.insert(tools, SkinSwitch(viewer, settings))
	board:AddTools('Viewer', 'Position, preview and the skin on or off', tools, function()
		CDM.ApplyPosition(viewer.key)
		CDM.RefreshLayoutOnly()
	end)
end

local function AddRowsRow(board, viewer, settings)
	local options = {
		Rows(viewer, Option, 'Row growth', 'rowGrowth', { entries = BUI.C.ROW_GROWTH_OPTIONS }),
		Rows(viewer, Option, 'Row 1 count', 'iconsPerRow', COUNT),
		Rows(viewer, Option, 'Row 2 count', 'row2Count', COUNT),
	}
	if viewer.isCooldowns then table.insert(options, Rows(viewer, Option, 'Row 3 count', 'row3Count', COUNT)) end
	table.insert(options, Rows(viewer, Toggle, 'Hide icons past the last row', 'capRows'))
	if viewer.isCooldowns then
		table.insert(options, Toggle(settings, 'Center the last row', 'centerLastRow', { onChange = CDM.RefreshLayoutOnly }))
	end
	table.insert(options, Rows(viewer, Toggle, 'Vertical', 'vertical'))
	board:AddTools('Rows', 'Growth, counts and direction', { { title = 'Icon rows', options = options } })
end

local function ZoomOption(viewer, settings)
	local shipped = BUI.FactoryOf(settings)
	return {
		label = 'Zoom %',
		min = 0,
		max = 20,
		step = 1,
		get = function() return settings.zoom * 100 end,
		default = function() return shipped.zoom * 100 end,
		set = function(percent)
			settings.zoom = percent / 100
			RefreshLook(viewer, 'zoom')
		end,
	}
end

local function AspectOption(viewer, settings)
	local option = Toggle(settings, 'Keep the aspect ratio', 'keepAspectRatio')
	option.set = function(isOn)
		settings.keepAspectRatio = isOn or nil
		RefreshLook(viewer, 'keepAspectRatio')
	end
	return option
end

local function IconsBoard(ui, parent, width, viewer, settings)
	local board = NewBoard(ui, parent, width, viewer.title, viewer.description .. ' Turning the skin on or off needs a reload.')
	AddViewerRow(board, viewer, settings)
	AddRowsRow(board, viewer, settings)
	board:AddTools('Icons', 'Size, spacing and zoom', { { icon = 'resize', title = 'Icons', options = {
		Look(viewer, Option, 'Width', 'iconWidth', { min = 20, max = 100, step = 1 }),
		Look(viewer, Option, 'Height', 'iconHeight', { min = 10, max = 100, step = 1 }),
		Rows(viewer, Option, 'Spacing', 'spacing', { min = -20, max = 20, step = 1 }),
		ZoomOption(viewer, settings),
		AspectOption(viewer, settings),
	} } })
	board:AddTools('Border', 'Outline around each icon', {
		Look(viewer, Kit.Color, 'Border color', 'borderColor'),
		{ title = 'Border', options = { Look(viewer, Option, 'Thickness', 'borderSize', BORDER_SIZE) } },
	})
	board:AddTools('Swipe', 'Color, edge, flash and direction', {
		Look(viewer, Kit.Color, 'Swipe color', 'swipeColor'),
		{ title = 'Swipe', options = {
			Swipe(viewer, Toggle, 'Bright edge', 'showEdge'),
			Swipe(viewer, Toggle, 'Flash when ready', 'showFlash'),
			Look(viewer, Toggle, 'Reverse the sweep', 'reverseSwipe'),
		} },
	})
	return board
end

local function AddKeybindRow(board, viewer, settings)
	board:AddTools('Keybind text', 'Key labels on each icon, read from your action bars', {
		{ icon = 'text', title = 'Keybind text', options = {
			Option(settings, 'Font', 'keybindFont', { entries = fonts, width = MENU_WIDTH }),
			Kit.Color(settings, 'Text color', 'keybindColor'),
			Option(settings, 'Anchor', 'keybindAnchor', { entries = POINTS }),
			Option(settings, 'Size', 'keybindFontSize', { min = 8, max = 24, step = 1 }),
			Kit.Pixels(Option(settings, 'Horizontal', 'keybindOffsetX', KEYBIND_OFFSET)),
			Kit.Pixels(Option(settings, 'Vertical', 'keybindOffsetY', KEYBIND_OFFSET)),
		} },
		Toggle(settings, nil, 'showKeybinds', { onChange = function() CDM.Keybinds.RefreshViewer(viewer.key) end }),
	}, function() CDM.Keybinds.StyleViewer(viewer.key) end)
end

local function IconTextBoard(ui, parent, width, viewer, settings)
	local board = NewBoard(ui, parent, width, 'Text', 'Countdown, stacks and keybinds on each icon.')
	board:AddTools('Cooldown text', 'Remaining time on each icon', { { icon = 'text', title = 'Cooldown text', options = {
		Look(viewer, Kit.Color, 'Text color', 'cooldownTextColor'),
		Look(viewer, Option, 'Position', 'cooldownTextPosition', { entries = POINTS }),
		Look(viewer, Option, 'Size', 'cooldownTextSize', TEXT_SIZE),
		Kit.Pixels(Look(viewer, Option, 'Horizontal', 'cooldownTextOffsetX', TEXT_OFFSET)),
		Kit.Pixels(Look(viewer, Option, 'Vertical', 'cooldownTextOffsetY', TEXT_OFFSET)),
		Look(viewer, Toggle, 'Decimals', 'showCooldownDecimals'),
		Look(viewer, Option, 'Decimals under seconds', 'cooldownDecimalThreshold', TEXT_SIZE),
		Look(viewer, Option, 'Warning under seconds', 'cooldownWarnSeconds', { min = 0, max = 10, step = 1 }),
		Look(viewer, Kit.Color, 'Warning color', 'cooldownWarnColor', { tooltip = 'Countdown color inside the warning window' }),
	} } })
	board:AddTools('Stack text', 'Charge and stack counts on each icon', { { icon = 'text', title = 'Stack text', options = {
		Look(viewer, Kit.Color, 'Text color', 'textColor'),
		Look(viewer, Option, 'Position', 'textPosition', { entries = POINTS }),
		Look(viewer, Option, 'Size', 'textSize', TEXT_SIZE),
		Kit.Pixels(Look(viewer, Option, 'Horizontal', 'textOffsetX', TEXT_OFFSET)),
		Kit.Pixels(Look(viewer, Option, 'Vertical', 'textOffsetY', TEXT_OFFSET)),
	} } })
	if viewer.isCooldowns then AddKeybindRow(board, viewer, settings) end
	return board
end

local function ViewerPane(ui, parent, width, viewer)
	local settings = Settings()[viewer.key]
	return {
		IconsBoard(ui, parent, width, viewer, settings),
		IconTextBoard(ui, parent, width, viewer, settings),
	}
end

local function MoveBars()
	CDM.RepositionBuffBarRack()
	CDM.RefreshBuffBarSkin()
end

local function BarSkinSwitch(settings)
	local switch = Toggle(settings, nil, 'skinEnabled')
	switch.set = function(isOn)
		if isOn then
			settings.skinEnabled = true
			return MoveBars()
		end
		local function TurnOff()
			settings.skinEnabled = false
		end
		ConfirmSkin('Buff bar skin off', 'The bars keep their look until the interface reloads.', TurnOff, function()
			TurnOff()
			MoveBars()
		end)
	end
	return switch
end

local function BarsBoard(ui, parent, width, settings)
	local board = NewBoard(ui, parent, width, 'Buff bars', 'The Blizzard buff bar viewer, reskinned as compact bars.')
	board:AddTools('Bars', 'Position, growth, preview and the skin on or off', {
		BUI.PositionTool(settings, { fields = { posX = 'positionX', posY = 'positionY' }, matchWidth = true }),
		Menu(settings, 'growDirection', GROWTHS),
		Eye('Show a preview of the buff bars', CDM.IsBuffBarPreviewShown, function(isOn)
			if isOn then CDM.ShowBuffBarPreview() else CDM.HideBuffBarPreview() end
		end),
		BarSkinSwitch(settings),
	}, MoveBars)
	board:AddTools('Size', 'Width, height and spacing', { { icon = 'resize', title = 'Bars', options = {
		Option(settings, 'Width', 'barWidth', { min = 80, max = 400, step = 1 }),
		Option(settings, 'Height', 'barHeight', { min = 10, max = 50, step = 1 }),
		Option(settings, 'Spacing', 'spacing', { min = 0, max = 30, step = 1 }),
	} } }, CDM.RefreshBuffBarSkin)
	board:AddTools('Icon', 'Buff icon beside each bar', {
		{ icon = 'resize', title = 'Icon', options = { Option(settings, 'Icon size', 'iconSize', { min = 12, max = 64, step = 1 }) } },
		Toggle(settings, nil, 'showIcon'),
	}, MoveBars)
	board:AddTools('Colors', 'Bar, background and border', {
		Kit.Color(settings, 'Bar color', 'barColor'),
		Kit.Color(settings, 'Background', 'bgColor'),
		Kit.Color(settings, 'Border', 'borderColor'),
		{ title = 'Colors', options = { Option(settings, 'Border size', 'borderSize', BORDER_SIZE) } },
	}, CDM.RefreshBuffBarSkin)
	board:AddSwitch('Class color bar', function() return settings.useClassColor end, function(isOn)
		settings.useClassColor = isOn
		CDM.RefreshBuffBarSkin()
	end, 'Fill the bars with your class color')
	return board
end

local function BarTextBoard(ui, parent, width, settings)
	local board = NewBoard(ui, parent, width, 'Text', 'Name, duration and stacks on each bar.')
	board:AddTools('Name', 'Buff name on each bar', {
		{ icon = 'text', title = 'Name', options = { Option(settings, 'Size', 'nameSize', BAR_TEXT_SIZE) } },
		Toggle(settings, nil, 'showName'),
	}, CDM.RefreshBuffBarSkin)
	board:AddTools('Duration', 'Remaining time on each bar', {
		{ icon = 'text', title = 'Duration', options = {
			Option(settings, 'Position', 'durationPoint', { entries = POINTS }),
			Option(settings, 'Size', 'durationSize', BAR_TEXT_SIZE),
			Kit.Pixels(Option(settings, 'Horizontal', 'durationOffsetX', BAR_TEXT_OFFSET)),
			Kit.Pixels(Option(settings, 'Vertical', 'durationOffsetY', BAR_TEXT_OFFSET)),
		} },
		Toggle(settings, nil, 'showDuration'),
	}, CDM.RefreshBuffBarSkin)
	board:AddTools('Stacks', 'Stack count on each bar', {
		{ icon = 'text', title = 'Stacks', options = {
			Kit.Color(settings, 'Stack color', 'stackColor'),
			Option(settings, 'Attach to', 'stackAttach', { entries = STACK_ATTACH }),
			Option(settings, 'Position', 'stackPoint', { entries = POINTS }),
			Option(settings, 'Size', 'stackSize', BAR_TEXT_SIZE),
			Kit.Pixels(Option(settings, 'Horizontal', 'stackOffsetX', BAR_TEXT_OFFSET)),
			Kit.Pixels(Option(settings, 'Vertical', 'stackOffsetY', BAR_TEXT_OFFSET)),
		} },
		Toggle(settings, nil, 'showStacks'),
	}, CDM.RefreshBuffBarSkin)
	return board
end

local function BuffBarPane(ui, parent, width)
	local settings = Settings().buffBars
	return {
		BarsBoard(ui, parent, width, settings),
		BarTextBoard(ui, parent, width, settings),
	}
end

local function WriteSnapshot(name)
	local isSaved, result = CDM.Profiles.SaveSnapshot(name)
	if not isSaved then return Failed('Snapshot not saved', result) end
	snapshot = result
	RebuildPane(rail)
end

local function SaveSnapshot(text)
	local name = strtrim(text)
	if name == '' then return end
	if not CDM.Profiles.FindSnapshot(name) then return WriteSnapshot(name) end
	Confirm({
		title = 'Overwrite the snapshot',
		message = name .. ' already exists. Overwrite it with your current setup?',
		confirmText = 'Overwrite',
		cancelText = 'Cancel',
		onConfirm = function() WriteSnapshot(name) end,
	})
end

local function ApplySnapshot(name)
	local isBacked, backup = CDM.Profiles.AutoBackupSnapshot()
	local isApplied, reason = CDM.Profiles.ApplySnapshot(name)
	if not isApplied then return Failed('Snapshot not applied', reason) end
	RebuildPane(rail)

	local message = name .. ' is applied'
	if isBacked then message = message .. ' and the previous layouts were saved as ' .. backup end
	OfferReload('Snapshot applied', message .. '. Reload now to finish?')
end

local function ConfirmApply()
	local name = snapshot
	Confirm({
		title = 'Apply the snapshot',
		message = 'Replace your current Cooldown Manager layouts with ' .. name
			.. '? A backup snapshot of the current layouts is saved first, and a reload is needed afterwards.',
		confirmText = 'Apply',
		cancelText = 'Cancel',
		onConfirm = function() ApplySnapshot(name) end,
	})
end

local function ConfirmDelete()
	local name = snapshot
	Confirm({
		title = 'Delete the snapshot',
		message = 'Delete ' .. name .. '?',
		confirmText = 'Delete',
		cancelText = 'Cancel',
		onConfirm = function()
			local isDeleted, reason = CDM.Profiles.DeleteSnapshot(name)
			if not isDeleted then return Failed('Snapshot not deleted', reason) end
			snapshot = nil
			RebuildPane(rail)
		end,
	})
end

local function SnapshotEntries()
	local entries = {}
	for _, saved in ipairs(CDM.Profiles.GetSnapshots()) do
		table.insert(entries, { value = saved.name, text = saved.class and saved.name .. ', ' .. saved.class or saved.name })
	end
	table.sort(entries, function(left, right) return left.value < right.value end)
	return entries
end

local function SnapshotBoard(ui, parent, width)
	local board = ui.Board(parent, width, {
		title = 'Layouts',
		description = 'Save, restore and share your Cooldown Manager setup.',
	})
	board:AddTools('New snapshot', 'Save your current layouts under a name, then press Enter', { {
		kind = 'input',
		width = SNAPSHOT_WIDTH,
		placeholder = 'Snapshot name',
		get = function() return '' end,
		set = SaveSnapshot,
	} })

	local entries = SnapshotEntries()
	if #entries == 0 then
		board:AddRow('Saved snapshots', 'Nothing saved yet')
		return board
	end
	if not snapshot or not CDM.Profiles.FindSnapshot(snapshot) then snapshot = entries[1].value end
	board:AddTools('Saved snapshots', 'Apply a saved snapshot, or delete it', {
		{ entries = entries, width = SNAPSHOT_WIDTH, get = function() return snapshot end, set = function(name) snapshot = name end },
		{ text = 'Apply', onClick = ConfirmApply },
		{
			slot = 'erase',
			icon = 'x',
			size = Layout.ERASE_SIZE,
			hover = 'danger',
			tooltip = 'Delete this snapshot',
			onClick = ConfirmDelete,
		},
	})
	return board
end

local function AddLayouts(layoutString)
	local isAdded, result = CDM.Profiles.ImportLayoutString(layoutString)
	if not isAdded then return Failed('Layouts not added', result) end
	RebuildPane(rail)
	OfferReload('Layouts added', 'Added ' .. result .. ' layouts. Reload so everything picks them up?')
end

local function ReplaceLayouts(layoutString)
	local isBacked, backup = CDM.Profiles.AutoBackupSnapshot()
	local isReplaced, reason = CDM.Profiles.ApplyLayoutData(layoutString)
	if not isReplaced then return Failed('Setup not replaced', reason) end
	RebuildPane(rail)

	local message = isBacked and 'Done, the previous layouts were saved as ' .. backup or 'Done'
	OfferReload('Setup replaced', message .. '. Reload now to finish?')
end

local function ImportText(text)
	local isValid, layoutString = CDM.Profiles.IsLayoutString(text)
	if not isValid then return Failed('Not a layout string', 'That is not a Cooldown Manager layout string.') end
	Confirm({
		title = 'Import layouts',
		message = 'Add the pasted layouts next to your current ones, or replace your whole setup with them?'
			.. ' Replacing saves a backup snapshot first.',
		confirmText = 'Add to mine',
		laterText = 'Replace everything',
		cancelText = 'Cancel',
		onConfirm = function() AddLayouts(layoutString) end,
		onLater = function() ReplaceLayouts(layoutString) end,
	})
end

local function AskForImport()
	Modals.Input({
		parent = Kit.Window().frame,
		title = 'Import layouts',
		message = 'Paste the layout string.',
		confirmText = 'Next',
		onConfirm = ImportText,
	})
end

local function ExportLayouts()
	local text, reason
	if exportChoice == ALL_LAYOUTS then
		text, reason = CDM.Profiles.ExportCurrent()
	else
		text, reason = CDM.Profiles.ExportLayout(exportChoice)
	end
	if not text then return Failed('Nothing to export', reason) end
	Modals.Copy({ parent = Kit.Window().frame, title = 'Layout string', text = text })
end

local function ExportEntries()
	local entries, isKnown = { { value = ALL_LAYOUTS, text = 'Everything' } }, false
	for _, layout in ipairs(CDM.Profiles.GetBlizzardLayouts()) do
		if not layout.isDefault then
			table.insert(entries, { value = layout.id, text = 'Only ' .. layout.name })
			isKnown = isKnown or layout.id == exportChoice
		end
	end
	if not isKnown then exportChoice = ALL_LAYOUTS end
	return entries
end

local function ShareBoard(ui, parent, width)
	local board = ui.Board(parent, width, {
		title = 'Share',
		description = 'Copy your setup as a string, or import one someone sent you.',
	})
	board:AddTools('Export', 'Which layouts go into the string', {
		{
			entries = ExportEntries(),
			width = SNAPSHOT_WIDTH,
			get = function() return exportChoice end,
			set = function(layoutID) exportChoice = layoutID end,
		},
		{ text = 'Export', onClick = ExportLayouts },
	})
	board:AddTools('Import', 'Paste a layout string to add its layouts, or replace your whole setup with them', {
		{ text = 'Import', onClick = AskForImport },
	})
	return board
end

local function LayoutsPane(ui, parent, width)
	return {
		SnapshotBoard(ui, parent, width),
		ShareBoard(ui, parent, width),
	}
end

local function IconsPane(_, parent, width)
	local holder = CreateFrame('Frame', nil, parent)
	holder:SetWidth(width)
	local tab = Layout.ApplyContentMixin({
		frame = holder,
		child = holder,
		width = width - Layout.DEFAULT_PADDING * 2,
		y = 0,
		topPadding = 0,
	})
	BUI.BuildCDMIconManagementTab(tab)
	holder:SetHeight(math.abs(tab.y) + 8)
	return { holder }
end

local PANES = {
	general = GeneralPane,
	layouts = LayoutsPane,
	icons = IconsPane,
	buffBars = BuffBarPane,
}

local function BuildPane(ui, _, parent, width, item, page)
	if CustomBarsPage.Owns(item.id) then return CustomBarsPage.Pane(ui, parent, width, item, page) end
	if PANES[item.id] then return PANES[item.id](ui, parent, width) end
	return ViewerPane(ui, parent, width, VIEWERS[item.id])
end

local function WarnIfTurnedOff()
	if GetCVar('cooldownViewerEnabled') == '1' then return end
	local function TurnOn()
		SetCVar('cooldownViewerEnabled', '1')
	end
	Confirm({
		title = 'Cooldown Manager disabled',
		message = 'The Blizzard Cooldown Manager is turned off and BluUI needs it. Enable it and reload?',
		confirmText = 'Enable and reload',
		laterText = 'Enable later',
		cancelText = 'Close',
		onLater = TurnOn,
		onConfirm = function()
			TurnOn()
			BUI.Reload()
		end,
	})
end

local function BuildRail(tab, isEnabled)
	local spec = {
		title = 'Cooldown Manager',
		placeholder = 'Search cooldown manager...',
		tabs = TABS,
		rail = { groups = { RAIL_GROUPS[1], RAIL_GROUPS[2], CustomBarsPage.RailGroup(isEnabled) }, selected = selected },
		disabled = function() return not isEnabled end,
		build = BuildPane,
		tools = { {
			icon = 'enable',
			tooltip = 'Turn the cooldown manager module on or off, needs a reload',
			get = function() return BUI.IsModuleEnabled('cdm') end,
			set = function(isOn) BUI.ModulesPage.ConfirmReload('cdm', isOn, Repaint) end,
		} },
	}
	if isEnabled then spec.preview = { height = 150, build = BuildPreview } end
	return Layout.RailPage(tab, { window = Kit.Window() }, spec)
end

local function SelectPane(self, id)
	selected = id
	if CustomBarsPage.Owns(id) then CustomBarsPage.Select(id) end
	self:ShowPane(id)
	Repaint()
	RefreshPreview()
end

BUI.PageEngine.RegisterPage('cdm', {
	title = 'Cooldown Manager',
	buttonText = 'CDM',
	icon = 'cooldown',
	OnBuild = function(pageFrame)
		local page, isEnabled = Layout.Page(pageFrame, PAGE_WIDTH), BUI.IsModuleEnabled('cdm')
		fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		CustomBarsPage.Prepare(fonts)
		if isEnabled then
			CDM.Initialize()
			HookRefreshers()
		end

		if CustomBarsPage.Owns(selected) then selected = CustomBarsPage.ActiveID() end
		rail = BuildRail(page:GetTab(1), isEnabled)
		if isEnabled then
			rail.ShowPane, rail.Select = rail.Select, SelectPane
			pageFrame._page = rail.adapter
			BUI.OnModuleChange('cdmBuffsPreview', Repaint)
			BUI.OnModuleChange('cdmGlowPreview', Repaint)
			WarnIfTurnedOff()
			RefreshPreview()
		end
		page:AutoRefresh()
	end,
	OnHide = function()
		CDM.HideBuffsPreview()
		if IsGlowShown() then CDM.HideGlowPreview() end
		CDM.HideBuffBarPreview()
	end,
})

local function RefreshIfOpen()
	if BUI.PageEngine.GetCurrentPage() ~= 'cdm' then return end
	RefreshEditMode()
	BUI.RefreshCDMIconLists()
end

local RefreshSoon = BUI.Dispatcher.NewDelayed(RefreshIfOpen, 0.3)

BUI.Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'CDMPage', RefreshSoon)
BUI.Events:Register('TRAIT_CONFIG_UPDATED', 'CDMPage', RefreshSoon)
BUI.Events:Register('COOLDOWN_VIEWER_DATA_LOADED', 'CDMPage', RefreshSoon)
BUI.Events:Register('EDIT_MODE_LAYOUTS_UPDATED', 'CDMPage', RefreshIfOpen)
