local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout, Modals, Theme, Widget = BUILib.Controls, BUILib.Layout, BUILib.Modals, BUILib.Theme, BUILib.Widget
local CDM, IconEngine, Lookup = BUI.CDM, BUI.IconEngine, BUI.Lookup
local Pixel, Tools = BUI.Pixel, BUI.Tools

local GetCooldownInfo = C_CooldownViewer.GetCooldownViewerCooldownInfo
local GetCategorySet = C_CooldownViewer.GetCooldownViewerCategorySet

local UNKNOWN_ICON = 134400
local LIST_HEIGHT = 370
local ROW_ICON = 18
local ICON_CROP = { 0.07, 0.93, 0.07, 0.93 }
local WINDOW = { width = 560, padding = 24, headerTop = 46, bodyTop = 96 }

local WHITE = { 1, 1, 1 }
local GOLD = { 1, 0.82, 0 }
local LABEL = { 0.7, 0.7, 0.7 }
local MUTED = { 0.55, 0.55, 0.55 }
local DIM = { 0.5, 0.5, 0.5 }

local CATEGORY = Enum.CooldownViewerCategory
local BUFF_CATEGORIES = { CATEGORY.TrackedBuff, CATEGORY.TrackedBar }
local COOLDOWN_CATEGORIES = { CATEGORY.Essential, CATEGORY.Utility }
local ALL_CATEGORIES = { CATEGORY.Essential, CATEGORY.Utility, CATEGORY.TrackedBuff, CATEGORY.TrackedBar }
local GAME_VIEWERS = {
	{ frame = 'EssentialCooldownViewer', label = 'Essential' },
	{ frame = 'UtilityCooldownViewer', label = 'Utility' },
	{ frame = 'BuffIconCooldownViewer', label = 'Buffs' },
	{ frame = 'BuffBarCooldownViewer', label = 'Bars' },
}

local SOUNDS = {
	{ value = 0, text = 'None' },
	{ value = 8959, text = 'Raid Warning' },
	{ value = 12889, text = 'Alarm Clock' },
	{ value = 8960, text = 'Ready Check' },
	{ value = 8174, text = 'Flag Taken' },
	{ value = 878, text = 'Quest Complete' },
	{ value = 888, text = 'Level Up' },
	{ value = 12867, text = 'Power Aura' },
}

local function Text(parent, text, size, color, outline)
	local label = parent:CreateFontString(nil, 'OVERLAY')
	BUI.SetFont(label, BUILib.Font, size, outline or '')
	label:SetText(text)
	if color then label:SetTextColor(unpack(color)) end
	return label
end

local function AddPicture(parent, size, x, y, texture)
	local picture = parent:CreateTexture(nil, 'ARTWORK')
	picture:SetSize(size, size)
	picture:SetPoint('TOPLEFT', x, y)
	picture:SetTexture(texture)
	picture:SetTexCoord(unpack(ICON_CROP))

	local border = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	Widget.PixelPoint(border, 'TOPLEFT', picture, 'TOPLEFT', -1, 1)
	Widget.PixelPoint(border, 'BOTTOMRIGHT', picture, 'BOTTOMRIGHT', 1, -1)
	Widget.HairlineEdge(border)
	border:SetBackdropBorderColor(BUI.ThemeColor('cardEdge'))
	return picture
end

local function AddHeading(parent, picture, name, detail, gap)
	local title = Text(parent, name, 14, GOLD)
	title:SetPoint('TOPLEFT', picture, 'TOPRIGHT', 12, -gap)
	local line = Text(parent, detail, 11)
	line:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -gap)
	return line
end

local function OpenWindow(width, height, title)
	local _, dialog, Close = Modals.CreateBase(width, height, true, BUI.PageEngine.window.frame)
	Modals.CreateTitle(dialog, title)
	return dialog, Close
end

local function GrayID(id)
	return '|cff888888ID: ' .. id .. '|r'
end

local function SpellName(spellID)
	return C_Spell.GetSpellName(spellID) or 'Spell ' .. spellID
end

local function SpellIcon(spellID)
	return C_Spell.GetSpellTexture(spellID) or UNKNOWN_ICON
end

local function PlayPicked(soundID)
	if soundID ~= 0 then PlaySound(soundID, 'Master') end
end

local function GlowStyles(first)
	local entries = { first }
	for _, glowType in ipairs(CDM.GLOW_TYPES) do table.insert(entries, { value = glowType.id, text = glowType.name }) end
	return entries
end

-- a number, a path, or just the name of an icon
local function TypedIcon(text)
	text = strtrim(text)
	if text == '' then return nil end
	return tonumber(text) or text:find('[\\/]') and text or 'Interface\\Icons\\' .. text
end

local function PreviewTyped(picture, text, stockIcon)
	local number = tonumber(text)
	if text == '' then
		picture:SetTexture(stockIcon)
	elseif number then
		picture:SetTexture(number)
	elseif text:find('[\\/]') and not picture:SetTexture(text) then
		picture:SetTexture(stockIcon)
	end
end

local function Cooldowns(categories)
	local found = {}
	for _, category in ipairs(categories) do
		for _, cooldownID in ipairs(GetCategorySet(category, true)) do
			local cooldown = GetCooldownInfo(cooldownID)
			if cooldown and cooldown.spellID then table.insert(found, cooldown) end
		end
	end
	return found
end

local function HasAny(set, spellIDs)
	for _, spellID in ipairs(spellIDs) do
		if set[spellID] then return true end
	end
	return false
end

local function AddAll(set, spellIDs)
	for _, spellID in ipairs(spellIDs) do set[spellID] = true end
end

local function SecondsIn(text)
	return text and tonumber(text:match('for (%d+%.?%d*) sec')
		or text:match('lasting (%d+%.?%d*) sec')
		or text:match('(%d+%.?%d*) sec duration')
		or text:match('(%d+%.?%d*) sec%.'))
end

-- nobody tells us how long a buff lasts, but it's usually in the tooltip
local function ReadDuration(entryID)
	local id = IconEngine.EntryNumber(entryID)
	local seconds = SecondsIn(C_Spell.GetSpellDescription(id))
	if seconds or not IconEngine.GetItemEntryID(entryID) and C_SpellBook.IsSpellKnown(id) then return seconds end

	local _, useSpell = C_Item.GetItemSpell(id)
	seconds = useSpell and SecondsIn(C_Spell.GetSpellDescription(useSpell))
	if seconds then return seconds end

	local tooltip = C_TooltipInfo.GetItemByID(id)
	for _, line in ipairs(tooltip and tooltip.lines or {}) do
		seconds = SecondsIn(line.leftText)
		if seconds then return seconds end
	end
end

local function TrinketSlot(settings, slot)
	local itemID = IconEngine.ResolveTrinketSlot(slot)
	return {
		settings = settings,
		title = 'Trinket Slot ' .. slot,
		currentID = itemID,
		currentName = itemID and C_Item.GetItemNameByID(itemID) or 'Empty',
		hint = 'Blacklisted trinkets are ignored when equipped in this slot.',
		buttonText = itemID and 'Blacklist Current Trinket' or 'No Trinket Equipped',
		menuText = 'Equipped Trinket',
		editText = 'Edit Trinket Slot...',
		GetBlacklist = CDM.GetTrinketBlacklist,
		IsBlacklisted = CDM.IsTrinketBlacklisted,
		SetBlacklisted = CDM.SetTrinketBlacklisted,
		Describe = function(id)
			local icon, name = Lookup.GetItemInfo(id)
			return icon or UNKNOWN_ICON, name or 'Item ' .. id
		end,
	}
end

local function RacialSlot(settings, slot)
	local spellID = CDM.ResolveRacialSlot(slot)
	return {
		settings = settings,
		title = 'Racial Slot',
		currentID = spellID,
		currentName = spellID and C_Spell.GetSpellName(spellID) or 'None',
		hint = 'Blacklisted racials are ignored in this viewer.',
		buttonText = spellID and 'Blacklist Current Racial' or 'No Racial Known',
		menuText = 'Current Racial',
		editText = 'Edit Racial Slot...',
		GetBlacklist = CDM.GetRacialBlacklist,
		IsBlacklisted = CDM.IsRacialBlacklisted,
		SetBlacklisted = CDM.SetRacialBlacklisted,
		Describe = function(id) return SpellIcon(id), SpellName(id) end,
	}
end

local function SlotOf(settings, entryID)
	local trinket, racial = IconEngine.GetTrinketSlotNumber(entryID), IconEngine.GetRacialSlotNumber(entryID)
	if trinket then return TrinketSlot(settings, trinket) end
	return racial and RacialSlot(settings, racial)
end

local function ShowSlotWindow(slot, onChange)
	local dialog, Close = OpenWindow(400, 360, slot.title)
	local current = Text(dialog, '|cffaaaaaaCurrent:|r ' .. slot.currentName, 12)
	current:SetPoint('TOPLEFT', Pixel.Scale(30), Pixel.Scale(-52))
	local title = Text(dialog, 'Blacklist', 13, nil, 'OUTLINE')
	title:SetPoint('TOPLEFT', current, 'BOTTOMLEFT', 0, Pixel.Scale(-16))
	local hint = Text(dialog, slot.hint, 10, MUTED)
	hint:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, Pixel.Scale(-4))

	local list
	local function Fill()
		list:ClearItems()
		for id in pairs(slot.GetBlacklist(slot.settings)) do
			local icon, name = slot.Describe(id)
			list:AddItem(icon, name, id, true, true)
		end
	end
	local function SetBlacklisted(id, isBlacklisted)
		slot.SetBlacklisted(slot.settings, id, isBlacklisted)
		Fill()
		onChange()
	end

	local button = Controls.Button(dialog, slot.buttonText, 200, function() SetBlacklisted(slot.currentID, true) end)
	button:SetPoint('TOPLEFT', hint, 'BOTTOMLEFT', 0, Pixel.Scale(-8))
	button:SetEnabled(slot.currentID ~= nil)
	list = Controls.ItemList(dialog, {
		width = 340,
		height = 140,
		onRemove = function(entry) SetBlacklisted(entry.id, nil) end,
	})
	list:SetPoint('TOPLEFT', button, 'BOTTOMLEFT', 0, Pixel.Scale(-8))
	Fill()
	Modals.LayoutButtons(dialog, { { text = 'Close', color = Modals.BTN_CONFIRM } }, Close)
end

local MANUAL = { width = 400, padding = 30, sectionGap = 18, gap = 6, labelGap = 4, footer = 72 }
local GLOW_TIMES = {
	{ value = 'always', text = 'Whole Buff' },
	{ value = 'below', text = 'Only While Expiring' },
	{ value = 'above', text = 'Only While Fresh' },
}
local ManualBuff = {}

local function EntryNameAndIcon(entryID)
	local id = IconEngine.EntryNumber(entryID)
	local name, icon = C_Spell.GetSpellName(id), C_Spell.GetSpellTexture(id)
	if IconEngine.GetItemEntryID(entryID) then
		name = C_Item.GetItemNameByID(id) or name
		icon = select(5, C_Item.GetItemInfoInstant(id)) or icon
	end
	return name or tostring(entryID), icon or UNKNOWN_ICON
end

function ManualBuff:Label(text, size, color)
	return Text(self.dialog, text, size, color or DIM)
end

function ManualBuff:Input(text, width)
	local input = Modals.CreateInput(self.dialog, text, width)
	input:SetAutoFocus(false)
	return input
end

function ManualBuff:Swatch(anchor, color, onPick)
	local label = self:Label('Color', 10)
	label:SetPoint('LEFT', anchor.frame, 'RIGHT', 10, 0)
	local swatch = Controls.ColorSwatch(self.dialog, {
		r = color[1],
		g = color[2],
		b = color[3],
		a = color[4] or 1,
		callback = function(red, green, blue, alpha) onPick({ red, green, blue, alpha }) end,
	})
	swatch:SetPoint('LEFT', label, 'RIGHT', 4, 0)
end

-- the buff can be another spell than the one you press
function ManualBuff:AddOverride(spellID, line)
	local overrideID = Tools.GetOverrideSpell(spellID)
	if overrideID == spellID then return end

	local dialog = self.dialog
	local label = Text(dialog, '|cff55bbffOverrides to:|r', 10)
	label:SetPoint('TOPLEFT', line, 'BOTTOMLEFT', 0, -4)
	local icon = dialog:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(20, 20)
	icon:SetPoint('LEFT', label, 'RIGHT', 6, 0)
	icon:SetTexture(SpellIcon(overrideID))
	icon:SetTexCoord(unpack(ICON_CROP))
	local name = C_Spell.GetSpellName(overrideID) or tostring(overrideID)
	local text = Text(dialog, '|cffffffff' .. name .. '|r |cff888888(' .. overrideID .. ')|r', 10)
	text:SetPoint('LEFT', icon, 'RIGHT', 4, 0)
	return label
end

function ManualBuff:AddHeader(saved)
	self.preview = AddPicture(self.dialog, 36, MANUAL.padding, -52, saved.icon or self.icon)
	local line = AddHeading(self.dialog, self.preview, self.name, GrayID(self.id), 2)
	if not IconEngine.GetItemEntryID(self.id) then
		self.override = self:AddOverride(IconEngine.EntryNumber(self.id), line)
	end
end

function ManualBuff:AddDuration(saved)
	local label, read = self:Label('Duration (sec)', 11, LABEL), ReadDuration(self.id)
	if self.override then
		label:SetPoint('TOPLEFT', self.override, 'BOTTOMLEFT', -48, -12)
	else
		label:SetPoint('TOPLEFT', self.preview, 'BOTTOMLEFT', 0, -MANUAL.sectionGap)
	end

	local seconds = saved.duration or read
	self.duration = Modals.CreateInput(self.dialog, seconds and tostring(seconds) or '', self.half)
	self.duration:SetPoint('TOPLEFT', label, 'BOTTOMLEFT', 0, -MANUAL.labelGap)
	self.duration:SetNumeric(true)
	self.duration:SetScript('OnEnterPressed', function() self:Confirm() end)
	if read and not saved.duration then
		local note = Text(self.dialog, '|cff00ff00auto-detected|r', 9)
		note:SetPoint('BOTTOMRIGHT', self.duration, 'TOPRIGHT', 0, 2)
	end
	self:AddIcon(saved, label)
end

function ManualBuff:AddIcon(saved, durationLabel)
	local label = self:Label('Icon ID (optional)', 11, LABEL)
	label:SetPoint('TOPLEFT', durationLabel, 'TOPLEFT', self.half + 10, 0)
	self.iconID = self:Input(saved.icon and tostring(saved.icon) or '', self.half)
	self.iconID:SetPoint('TOPLEFT', label, 'BOTTOMLEFT', 0, -MANUAL.labelGap)
	self.iconID:SetScript('OnEnterPressed', function() self:Confirm() end)
	self.iconID:SetScript('OnTextChanged', function()
		self.preview:SetTexture(tonumber(self.iconID:GetText()) or self.icon)
	end)
end

function ManualBuff:AddGlow()
	local dialog, glow = self.dialog, self.glow
	local check = Controls.StampCheckbox(dialog, 'Enable Glow', glow.enabled, function(isOn) glow.enabled = isOn end)
	check:SetPoint('TOPLEFT', self.duration, 'BOTTOMLEFT', 0, -MANUAL.sectionGap)
	self:Swatch(check, glow.color or { 0.95, 0.95, 0.32 }, function(color) glow.color = color end)

	self.threshold = self:Input(tostring(glow.threshold), 40)
	self.threshold:SetNumeric(true)
	self.seconds = self:Label('sec', 11)
	self.seconds:SetPoint('LEFT', self.threshold, 'RIGHT', 4, 0)

	self.mode = Controls.Dropdown(dialog, GLOW_TIMES, glow.mode, function(mode)
		glow.mode = mode
		self:Arrange()
	end, nil, self.half)
	self.mode:SetPoint('TOPLEFT', check, 'BOTTOMLEFT', 0, -MANUAL.gap)
	self.threshold:SetPoint('TOPLEFT', self.mode.frame, 'BOTTOMLEFT', 0, -MANUAL.gap)
	local style = Controls.Dropdown(dialog, GlowStyles(), glow.style, function(value) glow.style = value end, nil, self.half)
	style:SetPoint('LEFT', self.mode, 'RIGHT', 10, 0)
end

function ManualBuff:AddWarning()
	local warning = self.glow.warning
	self.warning = Controls.StampCheckbox(self.dialog, 'Show Warning Text', warning.enabled, function(isOn) warning.enabled = isOn end)
	self:Swatch(self.warning, warning.color or { 1, 0.2, 0.2 }, function(color) warning.color = color end)
	self.text = self:Input(warning.text or self.name .. ' EXPIRING!', self.width)
	self.text:SetPoint('TOPLEFT', self.warning.frame, 'BOTTOMLEFT', 0, -MANUAL.labelGap)
	local hint = Text(self.dialog, '|cff888888Tags: [time] = countdown, [name] = spell name|r', 9)
	hint:SetPoint('TOPLEFT', self.text, 'BOTTOMLEFT', 0, -2)

	local fontLabel, soundLabel = self:Label('Font', 10), self:Label('Sound', 10)
	fontLabel:SetPoint('TOPLEFT', hint, 'BOTTOMLEFT', 0, -12)
	soundLabel:SetPoint('LEFT', fontLabel, 'LEFT', self.half + 10, 0)

	local GLOBAL = BUI.C.GLOBAL_OPTION
	self.font = Controls.Dropdown(self.dialog, BUI.BuildFontDropdownItems(GLOBAL), warning.font or GLOBAL, function(font)
		warning.font = font ~= GLOBAL and font or nil
	end, nil, self.half)
	self.font:SetPoint('TOPLEFT', fontLabel, 'BOTTOMLEFT', 0, -2)
	local sound = Controls.Dropdown(self.dialog, SOUNDS, warning.sound or 0, function(soundID)
		warning.sound = soundID ~= 0 and soundID or nil
		PlayPicked(soundID)
	end, nil, self.half)
	sound:SetPoint('TOPLEFT', soundLabel, 'BOTTOMLEFT', 0, -2)
end

function ManualBuff:AddScope()
	local dialog = self.dialog
	local line = dialog:CreateTexture(nil, 'BACKGROUND')
	line:SetSize(self.width, 1)
	line:SetColorTexture(0.3, 0.3, 0.3, 1)
	line:SetPoint('TOPLEFT', self.font.frame, 'BOTTOMLEFT', 0, -14)
	local title = Text(dialog, 'Save Scope', 13, WHITE, 'OUTLINE')
	title:SetPoint('TOPLEFT', line, 'BOTTOMLEFT', 0, -8)

	local allSpecs
	local function Pick(isGlobal)
		self.isGlobal = isGlobal
		self.oneSpec:SetValue(not isGlobal)
		allSpecs:SetValue(isGlobal)
	end
	self.oneSpec = Controls.StampCheckbox(dialog, 'Per Spec', not self.isGlobal, function() Pick(false) end)
	self.oneSpec:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -6)
	allSpecs = Controls.StampCheckbox(dialog, 'Global (all specs)', self.isGlobal, function() Pick(true) end)
	allSpecs:SetPoint('LEFT', self.oneSpec, 'RIGHT', 110, 0)
end

function ManualBuff:Arrange()
	local isTimed = self.glow.mode ~= 'always'
	self.threshold:SetShown(isTimed)
	self.seconds:SetShown(isTimed)
	self.warning:ClearAllPoints()
	self.warning:SetPoint('TOPLEFT', isTimed and self.threshold or self.mode, 'BOTTOMLEFT', 0, -MANUAL.sectionGap)
	self.dialog:SetHeight(math.ceil(self.dialog:GetTop() - self.oneSpec:GetBottom()) + MANUAL.footer)
end

function ManualBuff:Save()
	local iconID, text = tonumber(self.iconID:GetText()), self.text:GetText()
	self.glow.threshold = tonumber(self.threshold:GetText()) or 5
	self.glow.warning.text = text ~= '' and text or nil
	CDM.SetIconOverride(self.settings, self.id, iconID or Tools.GetStableSpellTexture(self.id))
	CDM.SetManualBuff(self.settings, self.id, {
		duration = tonumber(self.duration:GetText()),
		icon = iconID,
		glow = self.glow,
	}, self.isGlobal)
	self.Close()
	self.onSaved()
end

function ManualBuff:Confirm()
	local seconds = tonumber(self.duration:GetText())
	if not seconds or seconds <= 0 then
		self.duration:SetFocus()
		self.duration:SetTextColor(1, 0.3, 0.3)
		C_Timer.After(0.8, function() self.duration:SetTextColor(1, 1, 1) end)
	elseif self.wasGlobal and not self.isGlobal then
		Modals.Confirm({
			parent = self.dialog,
			title = 'Convert to Per Spec?',
			message = 'This buff is currently saved globally. Saving as Per Spec will remove it from all other specs.',
			confirmText = 'Convert',
			cancelText = 'Cancel',
			onConfirm = function() self:Save() end,
		})
	else
		self:Save()
	end
end

-- a copy to change, the saved one stays until you hit save
local function EditableGlow(saved)
	local warning = saved.warning or {}
	return {
		enabled = saved.enabled ~= false,
		mode = saved.mode or 'always',
		color = saved.color,
		style = saved.style or BUI.GetDB().cdm.glow.type,
		threshold = saved.threshold or 5,
		warning = {
			enabled = warning.enabled or false,
			text = warning.text,
			color = warning.color,
			font = warning.font,
			sound = warning.sound,
		},
	}
end

local function ShowManualBuffWindow(settings, entryID, onSaved)
	local saved, scope = CDM.GetManualBuffScope(settings, entryID)
	saved = saved or {}
	local window = Mixin({ settings = settings, id = entryID, onSaved = onSaved }, ManualBuff)
	window.name, window.icon = EntryNameAndIcon(entryID)
	window.wasGlobal, window.isGlobal = scope == 'global', scope == 'global'
	window.glow = EditableGlow(saved.glow or {})
	window.dialog, window.Close = OpenWindow(MANUAL.width, 500, 'Manual Buff')
	window.width = window.dialog:GetWidth() - MANUAL.padding * 2
	window.half = (window.width - 10) / 2

	window:AddHeader(saved)
	window:AddDuration(saved)
	window:AddGlow()
	window:AddWarning()
	window:AddScope()
	window:Arrange()
	Modals.LayoutButtons(window.dialog, {
		{ text = 'Save', color = Modals.BTN_CONFIRM, onClick = function() window:Confirm() end },
		{ text = 'Cancel', color = Modals.BTN_CANCEL },
	}, window.Close)
end

local GRID = { columns = 12, most = 24, size = 30, step = 34, top = 20, height = 92 }
local SEARCH_HINT = 'Type a spell name and click an icon, e.g. aimed'
local IconPicker = {}

function IconPicker:Tile(index)
	if self.tiles[index] then return self.tiles[index] end

	local column, row = (index - 1) % GRID.columns, math.floor((index - 1) / GRID.columns)
	local tile = CreateFrame('Button', nil, self.grid, 'BackdropTemplate')
	tile:SetSize(GRID.size, GRID.size)
	tile:SetPoint('TOPLEFT', column * GRID.step, -(GRID.top + row * GRID.step))
	tile.icon = tile:CreateTexture(nil, 'ARTWORK')
	tile.icon:SetAllPoints()
	tile.icon:SetTexCoord(unpack(ICON_CROP))
	Widget.HairlineEdge(tile)
	tile:SetBackdropBorderColor(BUI.ThemeColor('cardEdge'))

	tile:SetScript('OnClick', function() self.input:SetText(tostring(tile.hit.icon)) end)
	tile:SetScript('OnEnter', function()
		tile:SetBackdropBorderColor(1, 0.82, 0, 1)
		if tile.hit.name then Widget.ShowTip(tile, tile.hit.name) end
	end)
	tile:SetScript('OnLeave', function()
		tile:SetBackdropBorderColor(BUI.ThemeColor('cardEdge'))
		Widget.HideTip()
	end)
	self.tiles[index] = tile
	return tile
end

function IconPicker:ShowHits(hits)
	for index, hit in ipairs(hits) do
		local tile = self:Tile(index)
		tile.hit = hit
		tile.icon:SetTexture(hit.icon)
		tile:Show()
	end
	for index = #hits + 1, #self.tiles do self.tiles[index]:Hide() end
end

function IconPicker:Search()
	local hits, seen, IconSearch = {}, {}, BUI.IconSearch
	local function Take(found)
		for _, hit in ipairs(found) do
			if #hits < GRID.most and hit.icon and not seen[hit.icon] then
				seen[hit.icon] = true
				table.insert(hits, hit)
			end
		end
	end

	Take(Lookup.SearchSpellsAndItems(self.query, 40))
	if IconSearch.Ready() then
		Take(IconSearch.Search(self.query, GRID.most))
		self.status:SetText(#hits > 0 and 'Click an icon to use it' or 'No matching icons found')
	else
		self.status:SetText(('Building icon index... %d%%'):format(IconSearch.Progress() * 100))
		IconSearch.EnsureIndex(function()
			if self.query then self:Search() end
		end)
	end
	self:ShowHits(hits)
end

function IconPicker:TextChanged()
	local text = strtrim(self.input:GetText())
	PreviewTyped(self.preview, text, self.stockIcon)
	if #text < 2 or tonumber(text) or text:find('[\\/]') then
		self.query = nil
		self:ShowHits({})
		self.status:SetText(#text == 1 and 'Keep typing...' or SEARCH_HINT)
		return
	end

	self.query = text
	C_Timer.After(0.15, function()
		if self.query == text then self:Search() end
	end)
end

function IconPicker:AddRow(width, current)
	local row = Controls.SettingRow(self.dialog, {
		width = width,
		title = 'Custom Icon',
		description = 'Pick a search result, or type a texture ID directly.',
		controlWidth = 210,
		control = function(parent)
			self.input = Modals.CreateInput(parent, current and tostring(current) or '', 190, 24)
			self.input:SetAutoFocus(false)
			return self.input
		end,
		extra = function(parent)
			self.grid = CreateFrame('Frame', nil, parent)
			self.grid:SetSize(width - 40, GRID.height)
			self.status = Text(self.grid, SEARCH_HINT, 10, { 0.55, 0.55, 0.58 })
			self.status:SetPoint('TOPLEFT', 0, -2)
			return self.grid
		end,
	})
	row:SetPoint('TOPLEFT', WINDOW.padding, -WINDOW.bodyTop)
	self.dialog:SetHeight(WINDOW.bodyTop + row.layoutHeight + 70)
end

function IconPicker:Save()
	CDM.SetIconOverride(self.settings, self.spellID, TypedIcon(self.input:GetText()))
	CDM.RefreshIconOverrideForSpell(self.spellID)
	CDM.Custom.Refresh()
	self.Close()
	self.onSaved()
end

function BUI.ShowCDMIconOverrideModal(spellID, settings, onSaved)
	local current = CDM.GetIconOverrides(settings)[spellID]
	local picker = Mixin({ spellID = spellID, settings = settings, onSaved = onSaved, tiles = {} }, IconPicker)
	picker.stockIcon = SpellIcon(spellID)
	picker.dialog, picker.Close = OpenWindow(WINDOW.width, 380, 'Change Icon')
	BUI.IconSearch.EnsureIndex()

	picker.preview = AddPicture(picker.dialog, 36, WINDOW.padding, -WINDOW.headerTop, current or picker.stockIcon)
	AddHeading(picker.dialog, picker.preview, SpellName(spellID), GrayID(spellID), 2)
	picker:AddRow(picker.dialog:GetWidth() - WINDOW.padding * 2, current)
	picker.input:SetScript('OnTextChanged', function() picker:TextChanged() end)

	local function Save()
		picker:Save()
	end
	picker.input:SetScript('OnEnterPressed', Save)
	Modals.LayoutButtons(picker.dialog, {
		{ text = 'Save', color = Modals.BTN_CONFIRM, onClick = Save },
		{ text = 'Cancel', color = Modals.BTN_CANCEL },
	}, picker.Close)
end

local CARD = { width = 118, height = 116, gap = 13, columns = 4, icon = 44, edge = { 0.20, 0.22, 0.26, 0.55 } }
local TIER_WORDS = { 'Silver', 'Gold' }
local POTION_HELP = 'Drag cards to set the order - the icon shows the first version you still carry, and when it runs out the next one '
	.. 'takes over. Untick a card to ignore that version completely.'
local Potion, Card = {}, {}

local function IsFlask(itemID)
	local class, subclass = select(6, C_Item.GetItemInfoInstant(itemID))
	return class == Enum.ItemClass.Consumable and subclass == Enum.ItemConsumableSubclass.Flasksphials
end

function BUI.CDMPotionTitle(itemID)
	return IsFlask(itemID) and 'Flask display' or 'Potion display'
end

local function PlainItemName(name)
	return strtrim((name:gsub('|[AT][^|]-|[at]', '')))
end

-- only what sets it apart, the icon already says which potion it is
local function VersionName(name, root, quality, hasBadge)
	local first, last = name:find(root, 1, true)
	local extra = first and strtrim(name:sub(1, first - 1) .. name:sub(last + 1)) or name
	if hasBadge then return extra end

	local tier = TIER_WORDS[quality] or quality > 0 and 'Tier ' .. quality
	if extra == '' then return tier or name end
	return tier and extra .. ' ' .. tier or extra
end

-- the card you drag is a second one with the same face
local function AddFace(card)
	card.icon = card:CreateTexture(nil, 'ARTWORK', nil, 2)
	card.icon:SetSize(CARD.icon, CARD.icon)
	card.icon:SetPoint('TOP', 0, -14)
	card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	card.badge = card:CreateTexture(nil, 'OVERLAY')
	card.badge:SetSize(20, 20)
	card.badge:SetPoint('TOPRIGHT', card.icon, 'TOPRIGHT', 7, 5)

	card.name = Text(card, '', 11, { 0.9, 0.9, 0.9 })
	card.name:SetPoint('TOPLEFT', 6, -64)
	card.name:SetPoint('TOPRIGHT', -6, -64)
	card.name:SetHeight(24)
	card.name:SetJustifyH('CENTER')
	card.name:SetJustifyV('TOP')
	card.name:SetWordWrap(true)
	card.number = Text(card, '', 10, { 0.42, 0.42, 0.42 })
	card.number:SetPoint('BOTTOM', 0, 8)
end

local function ShowBadge(card, atlas)
	card.badge:SetShown(atlas ~= nil)
	if atlas then card.badge:SetAtlas(atlas) end
end

function Card:Paint()
	local isOn, shade = self.isOn, self.isOn and 0.9 or 0.45
	for _, texture in ipairs({ self.icon, self.badge }) do
		texture:SetDesaturated(not isOn)
		texture:SetAlpha(isOn and 1 or 0.4)
	end
	self.name:SetTextColor(shade, shade, shade)
	self.mark:SetShown(isOn)
end

function Card:Fill(version)
	self.id, self.isOn, self.atlas = version.id, version.isOn, version.atlas
	self.icon:SetTexture(select(5, C_Item.GetItemInfoInstant(version.id)) or UNKNOWN_ICON)
	ShowBadge(self, version.atlas)
	self.name:SetText(version.name)
	self.number:SetText(version.id)

	local shade = version.count > 0 and 1 or 0.45
	self.count:SetText('x' .. version.count)
	self.count:SetTextColor(shade, shade, shade)
	Widget.SetRectColor(self.edge, unpack(CARD.edge))
	self:Paint()
	self:Show()
end

function Card:Hover()
	local red, green, blue = Theme.GetAccent()
	Widget.SetRectColor(self.edge, red, green, blue, 0.6)
	GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
	GameTooltip:SetItemByID(self.id)
	GameTooltip:Show()
end

function Card:Leave()
	if self:IsMouseOver() then return end
	Widget.SetRectColor(self.edge, unpack(CARD.edge))
	GameTooltip:Hide()
end

function Card:AddTick(onClick)
	local tick = Widget.New(self, 'Button', { bg = Theme.bg.input, border = Theme.border.input, size = { 16, 16 } }).frame
	tick:SetPoint('TOPRIGHT', -7, -7)
	tick:SetFrameLevel(self:GetFrameLevel() + 6)
	self.mark = Widget.Create(tick, Theme.GetAccent())
	self.mark:SetSize(10, 10)
	self.mark:SetPoint('CENTER')
	tick:SetScript('OnEnter', function() self:Hover() end)
	tick:SetScript('OnLeave', function() self:Leave() end)
	tick:SetScript('OnClick', function()
		self.isOn = not self.isOn
		self:Paint()
		onClick()
	end)
end

function Potion:NewCard()
	local card = Mixin(CreateFrame('Frame', nil, self.grid), Card)
	card:SetSize(CARD.width, CARD.height)
	card.edge = Widget.DrawRoundedRect(card, 8, CARD.edge, 'BACKGROUND', 0, 0)
	Widget.DrawRoundedRect(card, 7, Theme.bg.card, 'BACKGROUND', 1, 1)
	AddFace(card)
	card.count = Text(card, '', 12, nil, 'OUTLINE')
	card.count:SetPoint('BOTTOMRIGHT', card.icon, 'BOTTOMRIGHT', 5, -3)
	card.place = Text(card, '', 11, DIM)
	card.place:SetPoint('TOPLEFT', 8, -8)
	card:AddTick(function() self:Save() end)

	card:EnableMouse(true)
	card:RegisterForDrag('LeftButton')
	card:SetScript('OnEnter', card.Hover)
	card:SetScript('OnLeave', card.Leave)
	card:SetScript('OnDragStart', function() self:StartDrag(card) end)
	card:SetScript('OnDragStop', function() self:StopDrag() end)
	return card
end

function Potion:AddGhost()
	local dialog = self.dialog
	local ghost = CreateFrame('Frame', nil, dialog)
	local red, green, blue = Theme.GetAccent()
	ghost:SetSize(CARD.width, CARD.height)
	ghost:SetFrameLevel(dialog:GetFrameLevel() + 50)
	Widget.DrawRoundedRect(ghost, 8, { red, green, blue, 0.9 }, 'BACKGROUND', 0, 0)
	Widget.DrawRoundedRect(ghost, 7, Theme.bg.card, 'BACKGROUND', 1, 1)
	ghost:SetAlpha(0.92)
	ghost:Hide()
	AddFace(ghost)
	self.ghost = ghost
end

function Potion:PlaceCards()
	local cards, stepX, stepY = self.cards, CARD.width + CARD.gap, CARD.height + CARD.gap
	local left = 0
	if #cards > 0 and #cards < CARD.columns then left = math.floor((self.width - (#cards * stepX - CARD.gap)) / 2) end

	for index, card in ipairs(cards) do
		local column, row = (index - 1) % CARD.columns, math.floor((index - 1) / CARD.columns)
		card:ClearAllPoints()
		card:SetPoint('TOPLEFT', left + column * stepX, -row * stepY)
		card.place:SetText('#' .. index)
		card:SetAlpha(card == self.dragged and 0.3 or 1)
	end
	local rows = math.max(1, math.ceil(#cards / CARD.columns))
	self.grid:SetHeight(rows * stepY - CARD.gap)
end

function Potion:StartDrag(card)
	self.dragged = card
	self.ghost.icon:SetTexture(card.icon:GetTexture())
	self.ghost.name:SetText(card.name:GetText())
	self.ghost.number:SetText(card.number:GetText())
	ShowBadge(self.ghost, card.atlas)
	self.ghost:Show()
	self.grid:SetScript('OnUpdate', function() self:FollowMouse() end)
end

function Potion:FollowMouse()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	x, y = x / scale, y / scale
	self.ghost:ClearAllPoints()
	self.ghost:SetPoint('CENTER', UIParent, 'BOTTOMLEFT', x, y)

	for index, card in ipairs(self.cards) do
		local left, bottom = card:GetLeft(), card:GetBottom()
		if x >= left and x <= left + CARD.width and y >= bottom and y <= bottom + CARD.height then
			if card == self.dragged then return end
			tDeleteItem(self.cards, self.dragged)
			table.insert(self.cards, index, self.dragged)
			return self:PlaceCards()
		end
	end
end

function Potion:StopDrag()
	self.dragged = nil
	self.ghost:Hide()
	self.grid:SetScript('OnUpdate', nil)
	self:PlaceCards()
	self:Save()
end

function Potion:Changed()
	CDM.Custom.Refresh()
	BUI.CustomBars.RefreshAllBars()
	self.onChanged()
end

function Potion:Save()
	local order, off = {}, {}
	for index, card in ipairs(self.cards) do
		order[index] = card.id
		if not card.isOn then off[card.id] = true end
	end
	CDM.SetSharedPotionPrio(self.stored, { order = order, off = next(off) and off, combine = self.isCombined or nil })
	self:Changed()
end

-- your own order first, then the ones it doesn't know yet
function Potion:Versions()
	local saved = CDM.GetPotionPrioFor(self.stored) or {}
	local carried, pending = CDM.Custom.GetPotionVersions(self.itemID, self.isForBars)
	local counts, listed, versions = {}, {}, {}
	pending = pending or {}
	local function Add(id)
		if listed[id] then return end
		listed[id] = true
		table.insert(versions, { id = id, isOn = not (saved.off and saved.off[id]) })
	end
	for _, id in ipairs(saved.order or {}) do Add(id) end
	for _, version in ipairs(carried) do
		counts[version.id] = version.count
		Add(version.id)
	end

	local root
	for _, version in ipairs(versions) do
		local name = C_Item.GetItemInfo(version.id)
		version.count = counts[version.id] or 0
		if name then
			version.fullName = PlainItemName(name)
			version.quality, version.atlas = CDM.Custom.GetCraftedQualityInfo(version.id)
			if not root or #version.fullName < #root then root = version.fullName end
		else
			table.insert(pending, version.id)
		end
	end
	for _, version in ipairs(versions) do
		version.name = version.fullName and VersionName(version.fullName, root, version.quality or 0, version.atlas) or 'Item ' .. version.id
	end
	return versions, pending
end

function Potion:Refresh()
	local versions, pending = self:Versions()
	for _, card in ipairs(self.cards) do
		card:Hide()
		table.insert(self.spare, card)
	end
	wipe(self.cards)
	for index, version in ipairs(versions) do
		local card = table.remove(self.spare) or self:NewCard()
		card:Fill(version)
		self.cards[index] = card
	end
	self:PlaceCards()

	local top = WINDOW.bodyTop + self.helpHeight + 14
	self.grid:SetPoint('TOPLEFT', WINDOW.padding, -top)
	top = top + self.grid:GetHeight() + 16
	self.combine:SetPoint('TOPLEFT', WINDOW.padding, -top)
	self.dialog:SetHeight(top + self.combine.layoutHeight + 92)
	self:WaitFor(pending)
end

function Potion:WaitFor(itemIDs)
	for _, itemID in ipairs(itemIDs) do
		if not self.awaited[itemID] then
			self.awaited[itemID] = true
			Item:CreateFromItemID(itemID):ContinueOnItemLoad(function()
				if self.dialog:IsShown() then self:Refresh() end
			end)
		end
	end
end

function Potion:Reset()
	CDM.SetSharedPotionPrio(self.stored, nil)
	self.isCombined = false
	self.combine:SetValue(false)
	self:Changed()
	self:Refresh()
end

function Potion:AddBody()
	local dialog = self.dialog
	local help = Text(dialog, '', 12, { 0.65, 0.65, 0.65 })
	help:SetPoint('TOPLEFT', WINDOW.padding, -WINDOW.bodyTop)
	help:SetWidth(self.width)
	help:SetJustifyH('LEFT')
	help:SetWordWrap(true)
	help:SetSpacing(2)
	help:SetText(POTION_HELP)
	self.helpHeight = math.ceil(help:GetStringHeight())

	self.grid = CreateFrame('Frame', nil, dialog)
	self.grid:SetSize(self.width, CARD.height)
	self:AddGhost()
	self.combine = Controls.SettingRow(dialog, {
		width = self.width,
		title = 'Combined Count',
		description = ('The count adds up every ticked version instead of just the %s on display.'):format(IsFlask(self.itemID) and 'flask' or 'potion'),
		checked = self.isCombined,
		callback = function(isOn)
			self.isCombined = isOn
			self:Save()
		end,
	})
end

function BUI.ShowCDMPotionModal(itemID, stored, isForBars, onChanged)
	local icon, name = Lookup.GetItemInfo(itemID)
	local saved = CDM.GetPotionPrioFor(stored)
	local window = Mixin({ itemID = itemID, stored = stored, isForBars = isForBars, onChanged = onChanged }, Potion)
	window.cards, window.spare, window.awaited = {}, {}, {}
	window.isCombined = saved and saved.combine or false

	local dialog, Close = OpenWindow(WINDOW.width, 300, IsFlask(itemID) and 'Flask Display' or 'Potion Display')
	window.dialog, window.width = dialog, dialog:GetWidth() - WINDOW.padding * 2
	local picture = AddPicture(dialog, 36, WINDOW.padding, -WINDOW.headerTop, icon or UNKNOWN_ICON)
	AddHeading(dialog, picture, name or 'Item ' .. itemID, GrayID(itemID), 2)
	window:AddBody()
	window:Refresh()
	Modals.LayoutButtons(dialog, {
		{ text = 'Done', color = Modals.BTN_CONFIRM },
		{ text = 'Reset', color = Modals.BTN_CANCEL, onClick = function() window:Reset() end },
	}, Close)
end

local ALERT = { label = 120, row = 30, preview = 40 }
local TRIGGERS = {
	{ value = 'proc', text = 'It procs' },
	{ value = 'appear', text = 'Its own buff is active' },
	{ value = 'watch', text = 'Another buff is active' },
	{ value = 'both', text = 'It procs, or its own buff is active' },
}
local BUFF_TIMES = {
	{ value = 'always', text = 'The buff is up' },
	{ value = 'below', text = 'The buff is expiring' },
	{ value = 'above', text = 'The buff is fresh' },
}
local Row, Alert = {}, {}

function Row:Place(control, width, gap)
	local frame = Widget.Unwrap(control)
	frame:ClearAllPoints()
	frame:SetPoint('LEFT', self.x, 0)
	self.x = self.x + width + (gap or 12)
end

function Row:Words(text, gap)
	local words = Text(self, text, 10, { 0.6, 0.62, 0.66 })
	words:SetPoint('LEFT', self.x, 0)
	self.x = self.x + math.ceil(words:GetStringWidth()) + (gap or 6)
end

function Row:Menu(settings, key, entries, width, onChange)
	self:Place(Controls.Dropdown(self, entries, settings[key], function(value)
		settings[key] = value
		if onChange then onChange(value) end
	end, nil, width), width)
end

function Row:Stepper(settings, key, range, width, gap, onChange)
	self:Place(Controls.Stepper(self, settings[key], range[1], range[2], range[3], function(value)
		settings[key] = value
		if onChange then onChange() end
	end, width, 24), width, gap)
end

function Row:Switch(settings, key, onChange)
	local switch = Controls.SwitchToggle(self, settings[key], function(isOn)
		settings[key] = isOn
		if onChange then onChange() end
	end, 40, 22)
	self:Place(switch, 40, 10)
	return switch
end

function Row:TextBox(text, tooltip)
	local box = Controls.TextBox(self, text, nil, tooltip, 300)
	self:Place(box, 300)
	return box
end

-- picking a color ticks the box, unticking it gives the old color back
function Row:Color(tooltip, color, isCustom, onPick, onTick)
	local check
	local swatch = Controls.ColorSwatch(self, {
		r = color[1],
		g = color[2],
		b = color[3],
		a = color[4] or 1,
		tooltip = tooltip,
		callback = function(red, green, blue, alpha, isCancelled)
			if isCancelled then return end
			check:SetValue(true)
			onPick({ red, green, blue, alpha })
		end,
	})
	self:Place(swatch, 18, 8)
	check = Controls.StampCheckbox(self, 'Custom color', isCustom, function(isOn)
		local red, green, blue, alpha = unpack(onTick(isOn))
		swatch:SetColor(red, green, blue, alpha or 1)
	end)
	self:Place(check, check:GetWidth())
end

-- one of the two spells is the one you cast, the other is the buff it gives
local function RelatedSpells(spellID, openedFrom)
	local applied, sources, seen = {}, {}, { [spellID] = true }
	if openedFrom then seen[openedFrom] = true end
	local isCast = C_SpellBook.IsSpellKnown(spellID)
	local function Add(otherID, isApplied)
		if seen[otherID] or not C_Spell.GetSpellName(otherID) then return end
		seen[otherID] = true
		if C_SpellBook.IsSpellKnown(otherID) ~= isCast then isApplied = isCast end
		table.insert(isApplied and applied or sources, otherID)
	end

	for _, cooldown in ipairs(Cooldowns(BUFF_CATEGORIES)) do
		local baseID, overrideID, linked = cooldown.spellID, cooldown.overrideSpellID, cooldown.linkedSpellIDs
		if baseID == spellID then
			if overrideID then Add(overrideID, true) end
			for _, linkedID in ipairs(linked) do Add(linkedID, true) end
		elseif overrideID == spellID then
			Add(baseID, false)
		end
		if baseID ~= spellID and tContains(linked, spellID) then
			Add(baseID, false)
			if overrideID then Add(overrideID, true) end
		end
	end
	return applied, sources
end

local function SettingsFor(spellID)
	local found
	CDM.ForAllIcons(function(icon, viewerKey)
		local cooldown = icon.cooldownInfo
		if found or not cooldown then return end
		if Tools.SafeNum(cooldown.spellID) == spellID or Tools.SafeNum(cooldown.overrideSpellID) == spellID then
			found = CDM.GetSettings(viewerKey)
		end
	end)
	return found
end

-- the watched spell comes second, third means it's an old alert that had it stored somewhere else
local function SavedTrigger(saved, hasOwnBuff)
	if saved.watchSpell then return 'watch', saved.watchSpell end
	local trigger = saved.trigger or saved.glowTargetSpell and 'appear' or 'proc'
	if trigger ~= 'proc' and saved.glowTargetSpell and not hasOwnBuff then return 'watch', saved.glowTargetSpell, true end
	return trigger
end

function Alert:LikelyTrigger(hasOwnBuff)
	if hasOwnBuff then return 'appear' end
	if self.source then return 'watch', self.source.viaSpellID end
	if #self.applied == 1 then return 'watch', self.applied[1] end
	return #self.sources > 0 and 'appear' or 'proc'
end

local function Labeled(spellID, name)
	return (name or C_Spell.GetSpellName(spellID) or 'Spell') .. ' (' .. spellID .. ')'
end

function Alert:NewDraft(saved)
	local hasOwnBuff = self.source ~= nil and not self.source.viaSpellID
	local trigger, watchID, isOldWatch, glowTarget
	if self.isSaved then
		trigger, watchID, isOldWatch = SavedTrigger(saved, hasOwnBuff)
		glowTarget = saved.glowTarget or ''
	else
		trigger, watchID = self:LikelyTrigger(hasOwnBuff)
		glowTarget = trigger ~= 'proc' and self.settings ~= CDM.GetSettings('buffs') and 'cooldown' or ''
	end

	local glow = self.stockGlow
	self.duration = ReadDuration(self.spellID)
	return {
		trigger = trigger,
		watchID = watchID,
		watchText = watchID and Labeled(watchID) or '',
		glowTarget = glowTarget,
		glowTargetSpell = not isOldWatch and saved.glowTargetSpell or nil,
		glowMode = saved.glowMode or 'always',
		glowThreshold = saved.glowThreshold or 5,
		duration = saved.duration or self.duration or 0,
		style = saved.style or '',
		speed = saved.speed or glow.speed,
		lines = saved.lines or glow.lines,
		thickness = saved.thickness or glow.thickness,
		hasColor = saved.color ~= nil,
		color = saved.color,
		msg = saved.msg or false,
		msgText = CDM.GetProcMessageText(self.spellID),
		msgAnchor = saved.msgAnchor or 'center',
		msgSize = saved.msgSize or 14,
		msgOffsetX = saved.msgOffsetX or 0,
		msgOffsetY = saved.msgOffsetY or 0,
		msgColor = saved.msgColor,
		tts = saved.tts or false,
		sound = saved.sound or 0,
	}
end

function Alert:WatchedSpell()
	local draft = self.draft
	if draft.watchID then return draft.watchID end
	local text = strtrim(draft.watchText)
	if text == '' then return nil end

	local id = tonumber(text) or tonumber(text:match('%((%d+)%)$')) or tonumber(text:match('spell:(%d+)'))
	if id then return id end
	local spell = C_Spell.GetSpellInfo(text)
	return spell and spell.spellID
end

function Alert:FindBuffs(text)
	local wanted, found, seen = text:lower(), {}, { [self.spellID] = true }
	for _, cooldown in ipairs(Cooldowns(BUFF_CATEGORIES)) do
		local id = cooldown.spellID
		local name = not seen[id] and C_Spell.GetSpellName(id)
		if name and (name:lower():find(wanted, 1, true) or tostring(id):find(wanted, 1, true)) then
			seen[id] = true
			table.insert(found, { id = id, name = name, icon = SpellIcon(id) })
		end
	end
	return #found > 0 and found or Lookup.SearchSpells(text, nil, 'buffs')
end

function Alert:GlowColor()
	return self.draft.hasColor and self.draft.color or self.stockGlow.color
end

function Alert:AddBlock(frame, height, gap, isNeeded)
	frame:SetSize(self.width, height)
	frame.gap, frame.isNeeded = gap, isNeeded
	table.insert(self.blocks, frame)
	return frame
end

function Alert:Arrange()
	local top = 0
	for _, block in ipairs(self.blocks) do
		local isShown = not block.isNeeded or block.isNeeded()
		block:SetShown(isShown)
		if isShown then
			block:SetPoint('TOPLEFT', 0, -top)
			top = top + block:GetHeight() + block.gap
		end
	end
	self.height = top
	self.content:Refresh()
end

function Alert:Section(title)
	local frame = CreateFrame('Frame', nil, self.child)
	local red, green, blue = Theme.GetAccent()
	local label = Text(frame, title:upper(), 10, { red, green, blue, 0.95 }, 'OUTLINE')
	label:SetPoint('BOTTOMLEFT', 0, 7)
	local line = frame:CreateTexture(nil, 'ARTWORK')
	line:SetColorTexture(1, 1, 1, 0.08)
	Widget.HairlineHeight(line)
	line:SetPoint('BOTTOMLEFT')
	line:SetPoint('BOTTOMRIGHT')
	self:AddBlock(frame, 28, 8)
end

function Alert:Row(title, isNeeded)
	local row = Mixin(CreateFrame('Frame', nil, self.child), Row)
	local label = Text(row, title, 11, { 0.85, 0.85, 0.88 })
	label:SetPoint('LEFT', 2, 0)
	label:SetWidth(ALERT.label - 8)
	label:SetJustifyH('LEFT')
	row.x = ALERT.label
	return self:AddBlock(row, ALERT.row, 4, isNeeded)
end

function Alert:Note()
	local note = CreateFrame('Frame', nil, self.child)
	local label = Text(note, '', 10)
	label:SetPoint('TOPLEFT', ALERT.label + 2, 0)
	label:SetWidth(self.width - ALERT.label - 4)
	label:SetJustifyH('LEFT')
	label:SetWordWrap(true)
	label:SetSpacing(2)
	function note:Write(text, isWarning)
		label:SetText(text)
		if isWarning then label:SetTextColor(1, 0.62, 0.25) else label:SetTextColor(0.55, 0.58, 0.62) end
		self:SetHeight(math.max(14, math.ceil(label:GetStringHeight())))
	end
	return self:AddBlock(note, 14, 8)
end

function Alert:AddPreview(header)
	self.picture = AddPicture(header, ALERT.preview, 0, 0, self.icon)
	self.glowFrame = CreateFrame('Frame', nil, header)
	self.glowFrame:SetPoint('TOPLEFT', self.picture)
	self.glowFrame:SetSize(ALERT.preview, ALERT.preview)
	self.glowFrame:SetFrameLevel(header:GetFrameLevel() + 5)
	self.glowFrame.Icon = self.picture
	self.dialog:HookScript('OnHide', function() CDM.StopProcGlow(self.glowFrame) end)

	local holder = CreateFrame('Frame', nil, header)
	holder:SetPoint('TOPLEFT', self.picture)
	holder:SetSize(ALERT.preview, ALERT.preview)
	holder:SetFrameLevel(self.glowFrame:GetFrameLevel() + 20)
	self.message = holder:CreateFontString(nil, 'OVERLAY', nil, 7)
	self.message:SetJustifyH('CENTER')
end

function Alert:AddSpellButton(header, spellID, x, y)
	local button = CreateFrame('Button', nil, header, 'BackdropTemplate')
	button:SetSize(24, 24)
	button:SetPoint('TOPLEFT', x, -y)
	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetAllPoints()
	icon:SetTexture(SpellIcon(spellID))
	icon:SetTexCoord(unpack(ICON_CROP))
	Widget.HairlineEdge(button)

	local red, green, blue, note = 0.3, 0.3, 0.3, '|cff888888Click to set up an alert for this spell.|r'
	if CDM.GetProcConfig(spellID) then
		red, green, blue = Theme.GetAccent()
		note = '|cffffe066Has an alert. Click to edit it.|r'
	end
	button:SetBackdropBorderColor(red, green, blue, 1)
	button:SetScript('OnClick', function() self:Open(spellID) end)
	button:SetScript('OnEnter', function()
		button:SetBackdropBorderColor(1, 0.82, 0, 1)
		GameTooltip:SetOwner(button, 'ANCHOR_TOP')
		GameTooltip:SetSpellByID(spellID)
		GameTooltip:AddLine(note)
		GameTooltip:Show()
	end)
	button:SetScript('OnLeave', function()
		button:SetBackdropBorderColor(red, green, blue, 1)
		GameTooltip:Hide()
	end)
end

function Alert:AddSpellStrip(header, title, spells, y)
	if #spells == 0 then return y end
	local label = Text(header, title, 11, { 0.7, 0.7, 0.74 })
	label:SetPoint('LEFT', header, 'TOPLEFT', 0, -(y + 12))
	for index, spellID in ipairs(spells) do self:AddSpellButton(header, spellID, 90 + (index - 1) * 28, y) end
	return y + 28
end

function Alert:AddHeader()
	local header = CreateFrame('Frame', nil, self.child)
	self:AddPreview(header)
	local detail, source = 'ID ' .. self.spellID, self.source
	if source then
		detail = detail .. '   •   Buff tracked in ' .. source.label .. (source.displayed and '' or ' (Not Displayed)')
	end
	AddHeading(header, self.picture, self.name, detail, 3):SetTextColor(0.55, 0.55, 0.58)

	if self.openedFrom then
		local red, green, blue = Theme.GetAccent()
		local back = Modals.CreateButton(header, '< ' .. (C_Spell.GetSpellName(self.openedFrom) or 'previous'), { red, green, blue, 1 }, 150)
		back:SetPoint('TOPRIGHT', 0, -6)
		back:SetScript('OnClick', function() self:Open(self.openedFrom) end)
	end

	local top = self:AddSpellStrip(header, 'Applies buff:', self.applied, 48)
	local bottom = self:AddSpellStrip(header, 'Applied by:', self.sources, top)
	self:AddBlock(header, bottom > 48 and bottom or 44, 10)
end

function Alert:ShowGlow()
	local draft = self.draft
	CDM.StopProcGlow(self.glowFrame)
	CDM.StartProcGlow(self.glowFrame, {
		enabled = true,
		style = draft.style ~= '' and draft.style or nil,
		color = draft.hasColor and self:GlowColor() or nil,
		speed = draft.speed,
		lines = draft.lines,
		thickness = draft.thickness,
	})
end

function Alert:ShowMessage()
	local draft, message = self.draft, self.message
	message:SetShown(draft.msg)
	if not draft.msg then return end

	Pixel.ApplyFont(message, draft.msgSize, BUI.GetGlobalFont(), 'OUTLINE')
	local red, green, blue = unpack(draft.msgColor or self:GlowColor())
	message:SetTextColor(red, green, blue)
	message:SetText(draft.msgText)
	local point, iconPoint, y = CDM.GetProcMsgAnchor(draft.msgAnchor)
	message:ClearAllPoints()
	message:SetPoint(point, self.picture, iconPoint, Pixel.Scale(draft.msgOffsetX), Pixel.Scale(y + draft.msgOffsetY))
end

local function SourceNote(name, source)
	if source.displayed then return name .. ' is tracked in ' .. source.label .. '. The alert fires whenever it is shown there.' end
	return name .. ' is in ' .. source.label
		.. " but set to Not Displayed. Move it out of Not Displayed in /cdm or this alert can't fire.", true
end

function Alert:WatchNote()
	local watchedID = self:WatchedSpell()
	if not watchedID then
		return 'Type a buff name above and pick it from the list. Only buffs shown in Buff Icons or Buff Bars can fire this alert.', true
	end
	local name, source = SpellName(watchedID), CDM.FindTrackedBuffSource(watchedID)
	if source then return SourceNote(name, source) end
	return name .. " isn't tracked in Buff Icons or Buff Bars, so this alert can't fire.", true
end

-- second one is true when the alert would never go off
function Alert:TriggerNote()
	local trigger, source = self.draft.trigger, self.source
	if trigger == 'proc' then return "Uses Blizzard's proc highlight for this spell. Nothing else to set up." end
	if trigger == 'watch' then return self:WatchNote() end
	if source then return SourceNote(source.viaSpellID and C_Spell.GetSpellName(source.viaSpellID) or self.name, source) end
	return self.name .. "'s buff isn't tracked in Buff Icons or Buff Bars, so this alert can't fire. "
		.. 'Pick "Another buff is active" to watch a tracked buff instead.', true
end

function Alert:Refresh()
	self.triggerNote:Write(self:TriggerNote())
	self:Arrange()
	self:ShowGlow()
	self:ShowMessage()
end

function Alert:AddTrigger()
	local draft = self.draft
	self:Section('Trigger')
	local watch
	self:Row('When'):Menu(draft, 'trigger', TRIGGERS, 300, function(trigger)
		self:Refresh()
		if trigger == 'watch' and not self:WatchedSpell() then watch:SetFocus() end
	end)

	local row = self:Row('Buff to watch', function() return draft.trigger == 'watch' end)
	local box = row:TextBox(draft.watchText, 'Only buffs shown in Buff Icons or Buff Bars can fire this alert.')
	watch = box.editbox
	watch:HookScript('OnTextChanged', function(_, isTyped)
		if not isTyped then return end
		draft.watchText, draft.watchID = watch:GetText(), nil
		self:Refresh()
	end)
	Controls.AttachAutocomplete(watch, function(text) return self:FindBuffs(text) end, function(buff)
		draft.watchText, draft.watchID = Labeled(buff.id, buff.name), buff.id
		watch:SetText(draft.watchText)
		watch:ClearFocus()
		self:Refresh()
	end, box.frame)
	self.triggerNote = self:Note()
end

function Alert:AddGlowStyle(HasBuff)
	local draft = self.draft
	local function ShowGlow()
		self:ShowGlow()
	end
	local function ColorChanged()
		self:ShowGlow()
		self:ShowMessage()
	end

	local targetID = draft.glowTargetSpell
	self:Row('Light up', HasBuff):Menu(draft, 'glowTarget', {
		{ value = 'cooldown', text = targetID and (C_Spell.GetSpellName(targetID) or 'Target') .. "'s icon" or "This spell's icon" },
		{ value = '', text = "The buff's icon" },
		{ value = 'both', text = 'Both icons' },
	}, 220)

	local style = self:Row('Style')
	style:Menu(draft, 'style', GlowStyles({ value = '', text = 'Global default' }), 160, ShowGlow)
	style:Color('Glow color. Picking one turns on the custom color.', self:GlowColor(), draft.hasColor, function(color)
		draft.color, draft.hasColor = color, true
		ColorChanged()
	end, function(isOn)
		draft.hasColor = isOn
		ColorChanged()
		return self:GlowColor()
	end)

	local speed = self:Row('Speed')
	speed:Stepper(draft, 'speed', { 25, 400, 25 }, 88, 6, ShowGlow)
	speed:Words('% of normal')
	local pixel = self:Row('Pixel glow')
	pixel:Words('Lines')
	pixel:Stepper(draft, 'lines', { 4, 16, 1 }, 72, 14, ShowGlow)
	pixel:Words('Thickness')
	pixel:Stepper(draft, 'thickness', { 1, 5, 1 }, 72, nil, ShowGlow)
end

function Alert:AddGlow()
	local draft = self.draft
	local function HasBuff()
		return draft.trigger ~= 'proc'
	end
	self:Section('Glow')
	self:AddGlowStyle(HasBuff)
	self:Row('Glow while', HasBuff):Menu(draft, 'glowMode', BUFF_TIMES, 220, function() self:Refresh() end)

	local timing = self:Row('Timing', function() return HasBuff() and draft.glowMode ~= 'always' end)
	timing:Words('Threshold')
	timing:Stepper(draft, 'glowThreshold', { 1, 30, 1 }, 72, 4)
	timing:Words('s', 14)
	timing:Words('Duration')
	timing:Stepper(draft, 'duration', { 0, 120, 1 }, 72, 4)
	timing:Words(self.duration and 's (auto ' .. self.duration .. ')' or 's')
end

function Alert:AddMessage()
	local draft = self.draft
	local function ShowMessage()
		self:ShowMessage()
	end
	local function HasMessage()
		return draft.msg
	end

	local row = self:Row('Message')
	local switch = row:Switch(draft, 'msg', function() self:Refresh() end)
	Widget.Tooltip(switch.track, 'Show this text on the icon while the alert is active.')
	local text = row:TextBox(draft.msgText).editbox
	text:HookScript('OnTextChanged', function()
		draft.msgText = text:GetText()
		ShowMessage()
	end)

	local style = self:Row('Message style', HasMessage)
	style:Menu(draft, 'msgAnchor', CDM.PROC_MSG_POSITIONS, 120, ShowMessage)
	style:Words('Size')
	style:Stepper(draft, 'msgSize', { 8, 32, 1 }, 72, nil, ShowMessage)
	local color = draft.msgColor or self:GlowColor()
	style:Color('Message color. Picking one turns on the custom color.', color, draft.msgColor ~= nil, function(picked)
		draft.msgColor = picked
		ShowMessage()
	end, function(isOn)
		draft.msgColor = isOn and CopyTable(self:GlowColor()) or nil
		ShowMessage()
		return self:GlowColor()
	end)

	local offset = self:Row('Message offset', HasMessage)
	offset:Words('X')
	offset:Stepper(draft, 'msgOffsetX', { -200, 200, 1 }, 84, 14, ShowMessage)
	offset:Words('Y')
	offset:Stepper(draft, 'msgOffsetY', { -200, 200, 1 }, 84, nil, ShowMessage)
end

function Alert:AddAlerts()
	self:Section('Alerts')
	self:AddMessage()
	local speech = self:Row('Text-to-speech')
	speech:Switch(self.draft, 'tts')
	speech:Words('Speaks the message aloud when the alert fires.')
	self:Row('Sound'):Menu(self.draft, 'sound', SOUNDS, 220, PlayPicked)
end

function Alert:AddIcon()
	local current = CDM.GetIconOverrides(self.settings)[self.spellID]
	self.savedIcon = current and tostring(current) or ''
	self:Section('Icon')
	self.iconText = self:Row('Override texture'):TextBox(self.savedIcon).editbox
	self.iconText:HookScript('OnTextChanged', function()
		PreviewTyped(self.picture, strtrim(self.iconText:GetText()), self.icon)
	end)
	self:Note():Write('Texture ID or icon name, e.g. ability_hunter_focusedaim. Leave empty for the default icon.')
end

local function UnlessSame(value, stock)
	if value ~= stock then return value end
end

-- only what differs from the defaults gets saved
function Alert:Config()
	local draft, glow = self.draft, self.stockGlow
	local hasBuff, isWatch = draft.trigger ~= 'proc', draft.trigger == 'watch'
	local config = {
		trigger = isWatch and 'appear' or hasBuff and draft.trigger or nil,
		watchSpell = isWatch and self:WatchedSpell() or nil,
		style = UnlessSame(draft.style, ''),
		color = draft.hasColor and CopyTable(self:GlowColor()) or nil,
		speed = UnlessSame(draft.speed, glow.speed),
		lines = UnlessSame(draft.lines, glow.lines),
		thickness = UnlessSame(draft.thickness, glow.thickness),
		msg = draft.msg or nil,
		msgText = draft.msgText ~= '' and UnlessSame(draft.msgText, self.name .. ' Proc!') or nil,
		msgColor = draft.msgColor,
		msgAnchor = UnlessSame(draft.msgAnchor, 'center'),
		msgSize = UnlessSame(draft.msgSize, 14),
		msgOffsetX = UnlessSame(draft.msgOffsetX, 0),
		msgOffsetY = UnlessSame(draft.msgOffsetY, 0),
		tts = draft.tts or nil,
		sound = UnlessSame(draft.sound, 0),
	}
	if hasBuff and draft.glowTarget ~= '' then
		config.glowTarget, config.glowTargetSpell = draft.glowTarget, draft.glowTargetSpell
	end
	if hasBuff and draft.glowMode ~= 'always' then
		config.glowMode, config.glowThreshold = draft.glowMode, draft.glowThreshold
		config.duration = draft.duration > 0 and draft.duration or nil
	end
	return config
end

function Alert:IsIconChanged()
	return self.iconText ~= nil and self.iconText:GetText() ~= self.savedIcon
end

function Alert:Save()
	CDM.SetProcConfig(self.spellID, self:Config())
	if self:IsIconChanged() then
		CDM.SetIconOverride(self.settings, self.spellID, TypedIcon(self.iconText:GetText()))
		CDM.RefreshIconOverrideForSpell(self.spellID)
		CDM.Custom.Refresh()
	end
	self.Close()
	self.onSaved()
end

function Alert:Family()
	local spells = CopyTable(self.applied)
	tAppendAll(spells, self.sources)
	return spells
end

function Alert:Remove(spells)
	for _, spellID in ipairs(spells) do CDM.SetProcConfig(spellID, nil) end
	self.Close()
	self.onSaved()
end

function Alert:ConfirmRemove()
	local hasFamily = self.familyAlerts > 0
	local question = {
		parent = self.dialog,
		title = 'Remove Alert',
		message = 'Remove the alert for ' .. self.name .. '?',
		confirmText = 'Remove',
		onConfirm = function() self:Remove({ self.spellID }) end,
	}
	if hasFamily then
		local count = self.familyAlerts + (self.isSaved and 1 or 0)
		question.message = 'Remove this alert, or the alerts on all ' .. count .. ' spells in this family?'
		question.laterText = 'Remove All'
		question.onLater = function()
			local spells = self:Family()
			table.insert(spells, 1, self.spellID)
			self:Remove(spells)
		end
	end
	Modals.Confirm(question)
end

local ShowAlertWindow

function Alert:Open(spellID)
	local openedFrom = spellID ~= self.openedFrom and self.spellID or nil
	local function Go()
		self.Close()
		ShowAlertWindow(spellID, self.onSaved, self.settings, openedFrom)
	end
	if tCompare(self:Config(), self.savedConfig, 2) and not self:IsIconChanged() then return Go() end
	Modals.Confirm({
		parent = self.dialog,
		title = 'Unsaved Changes',
		message = 'Save your changes to ' .. self.name .. ' before switching?',
		confirmText = 'Save',
		laterText = 'Discard',
		onLater = Go,
		onConfirm = function()
			self:Save()
			Go()
		end,
	})
end

function Alert:OpenDialog()
	local buttons = {
		{ text = 'Save', color = Modals.BTN_CONFIRM, width = 90, onClick = function() self:Save() end },
		{ text = 'Cancel', color = Modals.BTN_NEUTRAL, width = 90 },
	}
	if self.isSaved or self.familyAlerts > 0 then
		table.insert(buttons, { text = 'Remove Alert', color = Modals.BTN_WARNING, width = 110, onClick = function() self:ConfirmRemove() end })
	end
	self.content, self.Close = Modals.Settings({
		title = 'Alert Settings',
		width = 560,
		height = 660,
		parent = BUI.PageEngine.window.frame,
		buttons = buttons,
	})
	self.content.GetContentHeight = function() return self.height end
	self.dialog, self.child, self.width = self.content.dialog, self.content.child, self.content.contentWidth
end

function ShowAlertWindow(spellID, onSaved, settings, openedFrom)
	local saved = CDM.GetProcConfig(spellID)
	local alert = Mixin({ spellID = spellID, onSaved = onSaved, openedFrom = openedFrom, blocks = {}, height = 0 }, Alert)
	alert.isSaved = saved ~= nil
	alert.settings = settings or SettingsFor(spellID)
	alert.name, alert.icon = C_Spell.GetSpellName(spellID) or tostring(spellID), SpellIcon(spellID)
	alert.stockGlow = BUI.GetDB().cdm.glow
	alert.source = CDM.FindTrackedBuffSource(spellID)
	alert.applied, alert.sources = RelatedSpells(spellID, openedFrom)
	alert.familyAlerts = #tFilter(alert:Family(), CDM.GetProcConfig, true)
	alert.draft = alert:NewDraft(saved or {})

	alert:OpenDialog()
	alert:AddHeader()
	alert:AddTrigger()
	alert:AddGlow()
	alert:AddAlerts()
	if alert.settings then alert:AddIcon() end
	alert.savedConfig = alert:Config()
	alert:Refresh()
end

function BUI.ShowCDMProcModal(spellID, onSaved, settings)
	ShowAlertWindow(spellID, onSaved, settings)
end

local BUTTONS = { height = 26, gap = 10 }
local PER_SPEC = { 'hiddenIcons', 'iconOverrides', 'buffTracking' }
local ALERT_TAGS = { appear = '|cffffe066[On Appear]|r', both = '|cffffe066[Proc + Appear]|r' }
local GLOW_TAGS = { below = '|cffff88ff[Glow <%ss]|r', above = '|cffff88ff[Glow >%ss]|r' }
local SCOPE_TAGS = { global = '|cff66ccff[Global]|r', spec = '|cffaaaaaa[Per Spec]|r' }
local lists = {}
local List = {}

local function HiddenKey(entryID, isCustom)
	return isCustom and IconEngine.EntryKey(entryID) or entryID
end

local function SortKey(entry)
	return entry.isCustom and not entry.isSlot and IconEngine.CustomKey(entry.number) or entry.id
end

local function TrinketEntry(settings, slot)
	local id, itemID, title = IconEngine.TrinketEntry(slot), IconEngine.ResolveTrinketSlot(slot), 'Trinket Slot ' .. slot
	local entry = {
		id = id,
		number = itemID,
		name = title .. ' [Empty]',
		icon = UNKNOWN_ICON,
		isCustom = true,
		isItem = true,
		isSlot = true,
		place = 190000 + slot,
	}
	if itemID then
		local icon, name = Lookup.GetItemInfo(itemID)
		entry.name = (name or 'Item ' .. itemID) .. ' [' .. title .. ']'
		entry.icon = icon or UNKNOWN_ICON
		entry.isBlacklisted = CDM.IsTrinketBlacklisted(settings, itemID)
		entry.isPassive = not IconEngine.IsOnUseTrinketSlot(slot)
	end
	if not entry.isBlacklisted then entry.problem = CDM.GetUnavailableTag(id, true) end
	return entry
end

local function RacialEntry(settings, slot)
	local id, spellID = IconEngine.RacialEntry(slot), CDM.ResolveRacialSlot(slot)
	local entry = {
		id = id,
		number = spellID,
		name = 'Racial [None]',
		icon = UNKNOWN_ICON,
		isCustom = true,
		isSlot = true,
		place = 190009 + slot,
	}
	if spellID then
		entry.name = SpellName(spellID) .. ' [Racial]'
		entry.icon = SpellIcon(spellID)
		entry.isBlacklisted = CDM.IsRacialBlacklisted(settings, spellID)
	end
	if not entry.isBlacklisted then entry.problem = CDM.GetUnavailableTag(id, false) end
	return entry
end

local function ItemLook(id, name, icon)
	local rank = name and Lookup.CraftedQuality(id) or 0
	local tag = rank > 0 and ' [Item R' .. rank .. ']' or ' [Item]'
	return (name or 'Item ' .. id) .. tag, name and icon or UNKNOWN_ICON
end

local function SpellLook(id, isBuff)
	local activeID = isBuff and id or Tools.GetActiveChoice(id)
	if activeID ~= id and not C_SpellBook.IsSpellKnown(activeID) then activeID = id end
	local name = C_Spell.GetSpellName(activeID) or SpellName(id)
	return name .. ' [Spell]', C_Spell.GetSpellTexture(activeID) or SpellIcon(id)
end

-- old lists have items in them without the item: in front
local function ItemOf(stored, id, isBuff)
	if IconEngine.GetItemEntryID(stored) then
		local icon, name = Lookup.GetItemInfo(id)
		return true, name, icon
	end
	if isBuff or C_SpellBook.IsSpellKnown(id) then return false end
	local name, _, _, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
	return name ~= nil and (C_Item.GetItemCount(id, true) > 0 or C_Item.IsEquippedItem(id)), name, icon
end

function List:CustomEntry(stored, index)
	local id = IconEngine.GetItemEntryID(stored) or tonumber(stored)
	if not id then return end

	local overrides = CDM.GetIconOverrides(self.settings)
	local isItem, itemName, itemIcon = ItemOf(stored, id, self.isBuffs)
	local name, icon
	if isItem then name, icon = ItemLook(id, itemName, itemIcon) else name, icon = SpellLook(id, self.isBuffs) end
	return {
		id = stored,
		number = id,
		name = name,
		icon = overrides[stored] or overrides[id] or icon,
		isCustom = true,
		isItem = isItem,
		problem = not self.isBuffs and CDM.GetUnavailableTag(stored, isItem) or nil,
		place = 100000 + index,
	}
end

function List:AddCustom(entries)
	if self.key == 'essential' then
		table.insert(entries, TrinketEntry(self.settings, 1))
		table.insert(entries, TrinketEntry(self.settings, 2))
	end
	if not self.isBuffs then table.insert(entries, RacialEntry(self.settings, 1)) end

	local seen = {}
	for index, stored in ipairs(CDM.GetCustomSpells(self.settings)) do
		local entry = not seen[stored] and self:CustomEntry(stored, index)
		seen[stored] = true
		if entry then table.insert(entries, entry) end
	end
end

function List:AddTracked(entries)
	local icons, count = CDM.GetTrackedIcons(self.key)
	local overrides, seen = CDM.GetIconOverrides(self.settings), {}
	for index = 1, count do
		local icon = icons[index]
		local frameData, cooldown = CDM.FrameData[icon], icon.cooldownInfo
		local spellID = cooldown and cooldown.spellID
		local isTheirs = icon:IsShown() and not (frameData and frameData.customIcon)
		if isTheirs and spellID and not seen[spellID] then
			seen[spellID] = true
			local shownID = cooldown.overrideSpellID or spellID
			table.insert(entries, {
				id = spellID,
				name = C_Spell.GetSpellName(shownID) or SpellName(spellID),
				icon = overrides[spellID] or C_Spell.GetSpellTexture(shownID) or SpellIcon(spellID),
				place = icon.layoutIndex or 99999,
			})
		end
	end
	return seen
end

local function SpellsIn(viewerKey)
	local spells = {}
	local icons, count = CDM.GetTrackedIcons(viewerKey)
	for index = 1, count do
		local cooldown = icons[index].cooldownInfo
		if cooldown then
			if cooldown.spellID then spells[cooldown.spellID] = true end
			if cooldown.overrideSpellID then spells[cooldown.overrideSpellID] = true end
			AddAll(spells, cooldown.linkedSpellIDs)
		end
	end
	return spells
end

local function BuffStates()
	local active, enabled = {}, {}
	for _, viewer in ipairs({ BuffIconCooldownViewer, BuffBarCooldownViewer }) do
		for item in viewer.itemFramePool:EnumerateActive() do
			local cooldownID = item.cooldownID
			if cooldownID and not issecretvalue(cooldownID) then active[cooldownID] = true end
		end
	end
	for _, category in ipairs(BUFF_CATEGORIES) do AddAll(enabled, GetCategorySet(category, false)) end
	return function(cooldown)
		local isActive = active[cooldown.cooldownID]
		local isKnown = cooldown.isKnown or isActive
		return isKnown, false, isKnown and not enabled[cooldown.cooldownID] and not isActive
	end
end

local function CooldownStates(viewerKey)
	local own, other = SpellsIn(viewerKey), SpellsIn(viewerKey == 'essential' and 'utility' or 'essential')
	return function(cooldown)
		local spellID, linked = cooldown.spellID, cooldown.linkedSpellIDs
		local isKnown = C_SpellBook.IsSpellKnown(spellID)
		local isElsewhere = other[spellID] or HasAny(other, linked)
		return isKnown, isElsewhere, isKnown and not isElsewhere and not own[spellID] and not HasAny(own, linked)
	end
end

function List:ProblemTag(isKnown, isElsewhere)
	local parts = {}
	if isElsewhere then
		table.insert(parts, self.key == 'essential' and '|cff5599ddIn Utility|r' or '|cff5599ddIn Essentials|r')
	end
	if not isKnown then table.insert(parts, '|cff888888Not Learned|r') end
	return parts[1] and table.concat(parts, ' + ')
end

-- everything the game could show here but doesn't right now
function List:AddOthers(entries, seen)
	local categories = self.isBuffs and BUFF_CATEGORIES or COOLDOWN_CATEGORIES
	local StateOf = self.isBuffs and BuffStates() or CooldownStates(self.key)
	local linked = self.isBuffs and {} or seen
	for _, cooldown in ipairs(Cooldowns(categories)) do
		local spellID = cooldown.spellID
		local isLinked = HasAny(linked, cooldown.linkedSpellIDs)
		AddAll(linked, cooldown.linkedSpellIDs)
		if not isLinked and not seen[spellID] and not linked[spellID] then
			seen[spellID], linked[spellID] = true, true
			local isKnown, isElsewhere, isNotDisplayed = StateOf(cooldown)
			table.insert(entries, {
				id = spellID,
				name = SpellName(spellID),
				icon = SpellIcon(spellID),
				isUnlearned = not isKnown,
				isElsewhere = isElsewhere,
				isNotDisplayed = isNotDisplayed,
				problem = self:ProblemTag(isKnown, isElsewhere),
				place = 200000 + cooldown.cooldownID,
			})
		end
	end
end

local function SortEntries(entries, order)
	local rank = tInvert(order)
	local function RankOf(entry)
		return rank[SortKey(entry)] or rank[entry.id] or 99999
	end
	table.sort(entries, function(left, right)
		local leftRank, rightRank = RankOf(left), RankOf(right)
		if leftRank ~= rightRank then return leftRank < rightRank end
		return left.place < right.place
	end)
end

-- rows stay where they were, whatever's new goes to the end
local function KeepPlaces(entries, places)
	local sorted = tInvert(entries)
	table.sort(entries, function(left, right)
		local leftPlace, rightPlace = places[SortKey(left)], places[SortKey(right)]
		if leftPlace and rightPlace and leftPlace ~= rightPlace then return leftPlace < rightPlace end
		if (leftPlace ~= nil) ~= (rightPlace ~= nil) then return leftPlace ~= nil end
		return sorted[left] < sorted[right]
	end)
end

function List:Entries(keepPlaces)
	local entries = {}
	self:AddCustom(entries)
	self:AddOthers(entries, self:AddTracked(entries))
	SortEntries(entries, CDM.GetIconOrder(self.settings) or {})
	if keepPlaces and next(self.places) then KeepPlaces(entries, self.places) end

	wipe(self.places)
	for index, entry in ipairs(entries) do self.places[SortKey(entry)] = index end
	return entries
end

local function AddSection(sections, cooldown, label)
	local section = sections[cooldown.spellID] or { labels = {} }
	sections[cooldown.spellID] = section
	if label then section.labels[label] = true end
	for _, linkedID in ipairs(cooldown.linkedSpellIDs) do sections[linkedID] = sections[linkedID] or section end
end

-- where the game itself shows each spell
local function GameSections()
	local sections = {}
	for _, viewer in ipairs(GAME_VIEWERS) do
		for item in _G[viewer.frame].itemFramePool:EnumerateActive() do
			local cooldown = item.cooldownInfo
			if cooldown and cooldown.spellID then AddSection(sections, cooldown, viewer.label) end
		end
	end
	if not next(sections) then return sections end

	for _, cooldown in ipairs(Cooldowns(ALL_CATEGORIES)) do
		if cooldown.isKnown and not sections[cooldown.spellID] and not HasAny(sections, cooldown.linkedSpellIDs) then
			AddSection(sections, cooldown)
		end
	end
	return sections
end

local function SectionTag(section)
	local labels = {}
	for _, viewer in ipairs(GAME_VIEWERS) do
		if section.labels[viewer.label] then table.insert(labels, viewer.label) end
	end
	if #labels == 0 then return '|cffffff00[CDM: Not Displayed]|r' end
	return '|cff5599dd[CDM: ' .. table.concat(labels, ' + ') .. ']|r'
end

function List:AddCustomTags(tags, entry, buff)
	if not buff or not buff.duration then
		table.insert(tags, '[Custom]')
		return
	end

	local glow = buff.glow
	table.insert(tags, '|cff00ff00[' .. buff.duration .. 's]|r')
	if glow and glow.enabled then
		local tag = GLOW_TAGS[glow.mode]
		table.insert(tags, tag and tag:format(glow.threshold or 5) or '|cffff88ff[Glow]|r')
		if glow.warning and glow.warning.enabled then table.insert(tags, '|cffff4444[Warn]|r') end
	end
	local _, scope = CDM.GetManualBuffScope(self.settings, entry.id)
	table.insert(tags, SCOPE_TAGS[scope])
end

function List:AddSpellTags(tags, entry, sections)
	local spellID = not entry.isItem and (entry.number or not entry.isCustom and entry.id)
	local section = spellID and not entry.isSlot and not entry.isElsewhere and sections[spellID]
	if section then table.insert(tags, SectionTag(section)) end
	if entry.problem then
		table.insert(tags, '(' .. entry.problem .. ')')
	elseif spellID and entry.isCustom and CDM.IsRacialSpell(spellID) then
		table.insert(tags, '(Racial)')
	end

	local choices = spellID and Tools.GetChoiceAlternatives(spellID)
	if choices and #choices > 1 then table.insert(tags, '|cffff8800[Choice Node]|r') end
end

function List:AddSettingTags(tags, entry, key)
	if not self.isBuffs then
		if CDM.IsShowOnlyOnCD(self.settings, key) then table.insert(tags, '|cff44bbff[On CD Only]|r') end
		if CDM.IsHideWhenZero(self.settings, key) then table.insert(tags, '|cff44ddaa[Hide @ 0]|r') end
	end
	local spellID = tonumber(entry.id)
	local alert = spellID and CDM.GetProcConfig(spellID)
	if alert then table.insert(tags, ALERT_TAGS[alert.trigger] or '|cffffe066[Proc]|r') end
end

function List:AddRow(entry, sections, buffs)
	local key = HiddenKey(entry.id, entry.isCustom)
	local isForced = entry.isCustom and not self.isBuffs and CDM.IsAlwaysShow(self.settings, key)
	local isBlocked = entry.isUnlearned or entry.isElsewhere or entry.isBlacklisted
		or entry.isCustom and entry.problem ~= nil and not isForced

	local tags = { entry.name }
	if entry.isSlot then table.insert(tags, '|cff44bbff[Auto Added]|r') end
	if entry.isPassive then table.insert(tags, '|cffff8844[Hidden (No Use)]|r') end
	if entry.isCustom and not entry.isSlot then self:AddCustomTags(tags, entry, buffs[entry.id]) end
	self:AddSpellTags(tags, entry, sections)
	self:AddSettingTags(tags, entry, key)
	if isForced then table.insert(tags, '|cffffcc33[Always Show]|r') end
	if entry.isBlacklisted then
		table.insert(tags, '|cffc080ff[Blacklisted]|r')
	elseif isBlocked then
		table.insert(tags, '|cffff4040[Disabled]|r')
	end

	local isOn = not isBlocked and not CDM.IsIconHiddenEffective(self.key, CDM.GetHiddenIcons(self.settings), key)
	local isRemovable = entry.isCustom and not entry.isSlot or false
	local row = self.rows:AddItem(entry.icon, table.concat(tags, ' '), entry.id, isRemovable, isOn).data
	row.locked = isBlocked
	row.sortKey = SortKey(entry)
	row.isNotDisplayed = entry.isNotDisplayed
	row.isItem = entry.isItem
end

function List:Refresh(keepPlaces)
	self.isStale = false
	self.rows:ClearItems()
	local sections = GameSections()
	local buffs = self.isBuffs and CDM.GetManualBuffs(self.settings) or {}
	for _, entry in ipairs(self:Entries(keepPlaces)) do self:AddRow(entry, sections, buffs) end
end

function List:RefreshCustom()
	CDM.Custom.Refresh(self.key)
	self:Refresh()
end

function List:RefreshLayout()
	CDM.RefreshLayoutOnly()
	self:Refresh()
end

function List:OpenBuff(entryID)
	ShowManualBuffWindow(self.settings, entryID, function() self:RefreshCustom() end)
end

function List:OpenSlot(slot)
	ShowSlotWindow(slot, function() self:RefreshCustom() end)
end

function List:OpenAlert(spellID)
	ShowAlertWindow(spellID, function() self:Refresh() end, self.settings)
end

function List:OpenOptions(row)
	local slot = SlotOf(self.settings, row.id)
	if slot then
		self:OpenSlot(slot)
	elseif self.isBuffs and row.removable then
		self:OpenBuff(row.id)
	else
		self:OpenAlert(tonumber(row.id))
	end
end

local function RowTool(frame, tooltip, onClick)
	return Controls.Icon(frame, {
		size = Pixel.Scale(ROW_ICON),
		iconScale = Layout.TOOL_GLYPH / ROW_ICON,
		tooltip = tooltip,
		onClick = onClick,
	})
end

local function ExplainNotDisplayed()
	Modals.Message({
		parent = BUI.PageEngine.window.frame,
		title = 'Not Displayed',
		message = 'You have items in the Not Displayed section.\n\nMove them out of Not Displayed in /cdm to add them.',
	})
end

function List:AddRowTools(frame)
	frame.cog = RowTool(frame, 'Options', function() self:OpenOptions(frame.data) end)
	frame.cog:SetFrameLevel(frame:GetFrameLevel() + 5)
	frame.notDisplayed = RowTool(frame, 'Not Displayed — click for info', ExplainNotDisplayed)
	frame.notDisplayed:SetPoint('RIGHT', frame.id, 'LEFT', Pixel.Scale(-4), 0)
end

function List:BindRow(frame, row)
	if not frame.cog then self:AddRowTools(frame) end
	local isAlertRow = not row.isNotDisplayed and tonumber(row.id) ~= nil
	local hasOptions = isAlertRow or self.isBuffs and row.removable or IconEngine.IsSlotEntry(row.id)
	frame.notDisplayed:SetShown(row.isNotDisplayed or false)
	frame.cog:SetShown(hasOptions)

	local textRight = -28
	frame.cog:ClearAllPoints()
	if row.removable then
		frame.cog:SetPoint('RIGHT', -30, 0)
		if hasOptions then textRight = -34 - frame.cog:GetWidth() end
	else
		frame.cog:SetPoint('RIGHT', Pixel.Scale(-6), 0)
	end
	frame.id:SetPoint('RIGHT', textRight, 0)
	frame.name:SetPoint('RIGHT', frame.id, 'LEFT', -8, 0)
end

function List:SaveOrder(rows)
	local order = {}
	for index, row in ipairs(rows) do order[index] = row.sortKey end
	CDM.SetIconOrder(self.settings, order)
	return #order
end

-- buffs get what the spellbook shows, the buff itself changes its picture
function List:PinIcon(spellID)
	if CDM.GetIconOverrides(self.settings)[spellID] then return end
	CDM.SetIconOverride(self.settings, spellID, Tools.GetStableSpellTexture(spellID))
end

function List:IsAdded(entryID)
	for _, known in ipairs(CDM.GetCustomSpells(self.settings)) do
		if known == entryID or tonumber(known) == entryID then return true end
	end
	return false
end

function List:Add(id, isItem)
	local name = isItem and (C_Item.GetItemInfo(id) or 'Item ' .. id) or SpellName(id)
	if not self.isBuffs and not isItem then
		if CDM.IsBlizzardCDMSpell(id, self.key) then
			return BUILib.Toast.Error('Already tracked', name .. ' is in this viewer')
		end
		local activeID = Tools.GetActiveChoice(id)
		if activeID ~= id and not C_SpellBook.IsSpellKnown(id) then CDM.SetChoiceNode(self.settings, id, activeID) end
	end

	local entryID = isItem and IconEngine.ItemEntry(id) or id
	if self:IsAdded(entryID) then return BUILib.Toast.Info('Already added', name) end
	if self.isBuffs then
		if not isItem then self:PinIcon(id) end
		return self:OpenBuff(entryID)
	end
	CDM.AddCustomSpell(self.settings, entryID, false)
	self:RefreshCustom()
	BUILib.Toast.Success('Added!', name)
end

function List:AddText(text)
	if text:match('^%s*$') then
		return BUILib.Toast.Warning('Nothing to add', 'Type a spell or item name, paste an ID, or drag from your spellbook.')
	end
	local itemID, spellID = IconEngine.GetItemEntryID(text), IconEngine.GetSpellEntryID(text)
	if itemID or spellID then return self:Add(itemID or spellID, itemID ~= nil) end

	local number = tonumber(text:match('^%s*(%d+)'))
	if number then
		local _, useSpell = C_Item.GetItemSpell(number)
		return Controls.ShowDragDropPicker(nil, number, useSpell or number, function(kind, id) self:Add(id, kind == 'item') end, true)
	end
	local id, isItem = Lookup.ParseSpellOrItemInput(text)
	if not id then return BUILib.Toast.Error('Not found', 'No spell or item matched "' .. text .. '"') end
	self:Add(id, isItem)
end

function List:Forget(entryID)
	local number = IconEngine.EntryNumber(entryID)
	for _, id in ipairs({ entryID, number }) do
		CDM.SetManualBuff(self.settings, id, nil)
		CDM.SetIconOverride(self.settings, id, nil)
	end
	CDM.SetBuffTracking(self.settings, number, nil)
	self:RefreshCustom()
end

function List:Remove(row)
	local _, scope = CDM.GetManualBuffScope(self.settings, row.id)
	if not self.isBuffs or scope ~= 'global' then return self:Forget(row.id) end
	Modals.Confirm({
		parent = BUI.PageEngine.window.frame,
		title = 'Delete Global Buff?',
		message = 'This buff is saved globally and will be removed from all specs.',
		confirmText = 'Delete',
		cancelText = 'Cancel',
		onConfirm = function() self:Forget(row.id) end,
		onCancel = function() self:Refresh() end,
	})
end

function List:ToggleAlwaysShow(key)
	CDM.SetAlwaysShow(self.settings, key, not CDM.IsAlwaysShow(self.settings, key))
	self:RefreshCustom()
end

function List:ToggleOnlyOnCooldown(key)
	CDM.SetShowOnlyOnCD(self.settings, key, not CDM.IsShowOnlyOnCD(self.settings, key))
	CDM.UpdateShowOnlyOnCDWatcher()
	self:RefreshLayout()
end

function List:ToggleHideWhenZero(key)
	CDM.SetHideWhenZero(self.settings, key, not CDM.IsHideWhenZero(self.settings, key))
	CDM.UpdateHideWhenZeroWatcher()
	self:RefreshLayout()
end

function List:IconClicked(row)
	local key = HiddenKey(row.id, row.removable)
	if self.isBuffs then
		if IsControlKeyDown() and row.removable then self:OpenBuff(row.id) end
	elseif IsAltKeyDown() then
		if row.removable then self:ToggleAlwaysShow(key) end
	elseif IsShiftKeyDown() then
		self:ToggleOnlyOnCooldown(key)
	end
end

local function RunsOut(row)
	local itemID = IconEngine.GetItemEntryID(row.id) or row.isItem and tonumber(row.id)
	if not itemID then return false end
	local _, _, _, equipSlot, _, class = C_Item.GetItemInfoInstant(itemID)
	return class ~= nil and equipSlot ~= 'INVTYPE_TRINKET'
end

function List:AddToggles(items, row)
	local settings, key = self.settings, HiddenKey(row.id, row.removable)
	local function AddToggle(text, isOn, method)
		table.insert(items, { text = text, checked = isOn, callback = function() self[method](self, key) end })
	end
	AddToggle('Show Only On Cooldown', CDM.IsShowOnlyOnCD(settings, key), 'ToggleOnlyOnCooldown')
	-- an old plain number doesn't count as an item once the bags are empty
	local hidesAtZero = CDM.IsHideWhenZero(settings, key)
	if hidesAtZero or RunsOut(row) then AddToggle('Hide When 0', hidesAtZero, 'ToggleHideWhenZero') end
	if row.removable then AddToggle('Always Show', CDM.IsAlwaysShow(settings, key), 'ToggleAlwaysShow') end
end

function List:AddAlertItems(items, spellID)
	local hasAlert = CDM.GetProcConfig(spellID) ~= nil
	table.insert(items, { separator = true })
	table.insert(items, {
		text = hasAlert and 'Settings... |cffffe066(active)|r' or 'Settings...',
		callback = function() self:OpenAlert(spellID) end,
	})
	if not hasAlert then return end
	table.insert(items, { text = '|cffff6666Remove Alert|r', callback = function()
		CDM.SetProcConfig(spellID, nil)
		self:Refresh()
	end })
end

function List:AddSlotItems(items, slot)
	local isBlacklisted = slot.currentID and slot.IsBlacklisted(self.settings, slot.currentID)
	table.insert(items, { separator = true })
	table.insert(items, {
		text = (isBlacklisted and 'Unblacklist ' or 'Blacklist ') .. slot.menuText,
		disabled = not slot.currentID,
		callback = function()
			slot.SetBlacklisted(self.settings, slot.currentID, not isBlacklisted or nil)
			self:RefreshCustom()
		end,
	})
	table.insert(items, { text = slot.editText, callback = function() self:OpenSlot(slot) end })
end

function List:OpenMenu(row)
	local items, spellID, slot = { { text = row.name, title = true } }, tonumber(row.id), SlotOf(self.settings, row.id)
	if not self.isBuffs then self:AddToggles(items, row) end
	if spellID then self:AddAlertItems(items, spellID) end
	if slot then self:AddSlotItems(items, slot) end
	if row.removable then
		if self.isBuffs then
			table.insert(items, { separator = true })
			table.insert(items, { text = 'Set Buff Duration...', callback = function() self:OpenBuff(row.id) end })
		end
		table.insert(items, { separator = true })
		table.insert(items, { text = '|cffff6060Remove|r', callback = function() self.rows:RemoveItem(row) end })
	end
	Controls.ContextMenu(items, { width = 240 })
end

function List:SaveClicked()
	local count = self:SaveOrder(self.rows:GetItems())
	self:RefreshLayout()
	local spec = C_SpecializationInfo.GetSpecialization()
	local name = spec and select(2, C_SpecializationInfo.GetSpecializationInfo(spec)) or 'current'
	BUILib.Toast.Success('Order saved', ('%s spec, %d entries'):format(name, count))
end

function List:ResetOrder()
	CDM.SetIconOrder(self.settings, {})
	self:Refresh()
	CDM.RefreshLayoutOnly()
	BUILib.Toast.Info('Order reset', 'Icons restored to default sort')
end

function List:ResetAll()
	local settings, buildKey = self.settings, CDM.GetBuildKey()
	CDM.ClearAllCustomSpells(settings)
	CDM.SetIconOrder(settings, {})
	for _, field in ipairs(PER_SPEC) do
		if settings[field] then settings[field][buildKey] = nil end
	end
	self:RefreshCustom()
	CDM.RefreshLayoutOnly()
	BUILib.Toast.Success('Reset complete', 'Custom spells, overrides, and order cleared for this spec')
end

function List:ConfirmReset()
	Modals.Confirm({
		parent = BUI.PageEngine.window.frame,
		title = 'Reset All Icons',
		message = 'This will delete all custom spells (across all specs), and reset icon overrides, hidden icons, and saved order for this spec.'
			.. '\n\nContinue?',
		confirmText = 'Reset All',
		cancelText = 'Cancel',
		onConfirm = function() self:ResetAll() end,
	})
end

function List:AddRows()
	self.rows = Layout.ItemList(self.tab, {
		hint = 'Search spells/items, paste ID, or drag here...',
		height = LIST_HEIGHT,
		orderable = true,
		showCheckbox = true,
		noDragPicker = self.isBuffs,
		searchFunc = function(text) return Lookup.SearchSpellsAndItems(text, nil, self.key) end,
		onSearchSelect = function(found) self:Add(found.id, found.isItem) end,
		onAdd = function(text) self:AddText(text) end,
		onRemove = function(row) self:Remove(row) end,
		onBindRow = function(frame, row) self:BindRow(frame, row) end,
		onIconClick = function(_, frame) self:IconClicked(frame.data) end,
		onRowRightClick = function(_, frame) self:OpenMenu(frame.data) end,
		onReorder = function(rows)
			self:SaveOrder(rows)
			CDM.RefreshLayoutOnly()
		end,
		onCheckboxChange = function(id, isOn, frame)
			CDM.SetHiddenIcon(self.settings, HiddenKey(id, frame.data.removable), not isOn)
			CDM.RefreshLayoutOnly()
		end,
	})
end

function List:AddHint()
	local shortcuts = 'Right-click for options  |  Shift+click the icon to show it only on cooldown'
		.. '  |  Alt+click a custom icon to always show it'
	if self.isBuffs then shortcuts = 'Right-click for options  |  Ctrl+click the icon to set its duration' end
	local hint = Text(self.tab.child, shortcuts, 10, MUTED)
	hint:SetWidth(self.tab.width)
	hint:SetJustifyH('LEFT')
	Layout.PositionInTab(self.tab, hint, 14, 6)
end

function List:AddButtons()
	local holder = CreateFrame('Frame', nil, self.tab.child)
	holder:SetSize(self.tab.width, BUTTONS.height)
	local width = math.floor((self.tab.width - BUTTONS.gap * 2) / 3)
	local save = Controls.Button(holder, 'Save Order', width, function() self:SaveClicked() end)
	local reset = Controls.Button(holder, 'Reset Order', width, function() self:ResetOrder() end)
	local resetAll = Controls.Button(holder, 'Reset All', width, function() self:ConfirmReset() end)
	save:SetPoint('LEFT')
	reset:SetPoint('LEFT', save, 'RIGHT', BUTTONS.gap, 0)
	resetAll:SetPoint('LEFT', reset, 'RIGHT', BUTTONS.gap, 0)
	Layout.PositionInTab(self.tab, holder, BUTTONS.height, 4)
end

local function NewList(parent, viewerKey)
	local frame = CreateFrame('Frame', nil, parent.child)
	frame:SetPoint('TOPLEFT', parent.lastControl, 'BOTTOMLEFT', -Layout.DEFAULT_PADDING, 0)
	frame:SetPoint('RIGHT', parent.child)
	local tab = Layout.ApplyContentMixin({ frame = frame, child = frame, width = parent.width })
	local list = Mixin({ key = viewerKey, settings = CDM.GetSettings(viewerKey), isBuffs = viewerKey == 'buffs', tab = tab, places = {} }, List)
	list:AddRows()
	list:AddHint()
	list:AddButtons()
	list.height = math.abs(tab.y) + 20
	frame:SetHeight(list.height)
	frame:SetScript('OnShow', function()
		if list.isStale then list:Refresh(true) end
	end)
	C_Timer.After(0.1, function() list:Refresh() end)
	return list
end

-- your spec or talents changed
function BUI.RefreshCDMIconLists()
	for _, list in pairs(lists) do
		if list.tab.frame:IsVisible() then list:Refresh(true) else list.isStale = true end
	end
end

local VIEWERS = {
	{ value = 'essential', text = 'Essential' },
	{ value = 'utility', text = 'Utility' },
	{ value = 'buffs', text = 'Buffs' },
}
local shownViewer = 'essential'

function BUI.BuildCDMIconManagementTab(tab)
	local pageLists = {}
	local function ShowViewer(viewerKey)
		shownViewer = viewerKey
		if not pageLists[viewerKey] then
			pageLists[viewerKey] = NewList(tab, viewerKey)
			lists[viewerKey] = pageLists[viewerKey]
		end
		for key, list in pairs(pageLists) do list.tab.frame:SetShown(key == viewerKey) end
	end

	local row = Controls.SettingRow(tab.child, {
		width = tab.width,
		title = 'Viewer',
		description = 'Each viewer keeps its own icon list.',
		controlWidth = 130,
		control = function(parent) return Controls.Dropdown(parent, VIEWERS, shownViewer, ShowViewer, nil, 120) end,
	})
	Layout.Add(tab, row.frame, 8)
	ShowViewer(shownViewer)
	tab:AddY(10 + pageLists[shownViewer].height)
end
