local _, BUI = ...

local Pixel = BUI.Pixel
local BUILib = BUI.BUILibClient
local Layout, Modals, Widget = BUILib.Layout, BUILib.Modals, BUILib.Widget
local CopyClean = BUI.ExportImport.CopyClean
local MergeDefaults = BUI.ExportImport.MergeDefaults
local COMPANIONS = BUI.ExportImport.CompanionKeys

local ImportChooser = {}
BUI.ImportChooser = ImportChooser

local LEVEL = { overlay = 300, dialog = 310 }

-- not in here means nobody can import it
local GROUPS = {
	{ header = 'Core', sections = {
		{ key = 'general', name = 'Theme & Fonts' },
		{ key = 'windowTheme', name = 'Window Look' },
		{ key = 'modules', name = 'Module Toggles' },
		{ key = 'interface', name = 'Interface & Minimap' },
		{ key = 'skinning', name = 'Skinning' },
		{ key = 'dashboardPage', name = 'Dashboard' },
		{ key = 'colors', name = 'Colors' },
	}},
	{ header = 'Frames', sections = {
		{ key = 'unitFrames', name = 'Unit Frames' },
		{ key = 'groupFrames', name = 'Group Frames' },
		{ key = 'castBars', name = 'Cast Bars' },
		{ key = 'actionBars', name = 'Action Bars' },
	}},
	{ header = 'Cooldowns & Power', sections = {
		{ key = 'cdm', name = 'Cooldown Manager' },
		{ key = 'powerBar', name = 'Primary Power' },
		{ key = 'secondaryPower', name = 'Secondary Power' },
	}},
	{ header = 'Auras & Tracking', sections = {
		{ key = 'customBars', name = 'Custom Bars' },
		{ key = 'auras', name = 'Warning Auras' },
		{ key = 'auraFilters', name = 'Aura Filters' },
		{ key = 'cdAnnouncer', name = 'CD Announcer' },
		{ key = 'cooldownFlash', name = 'Cooldown Flash' },
		{ key = 'bloodlust', name = 'Bloodlust Tracker' },
		{ key = 'gatewayAlert', name = 'Gateway Alert' },
		{ key = 'keystoneReminder', name = 'Keystone Reminder' },
		{ key = 'keyReroll', name = 'Key Re-roll' },
		{ key = 'privateWarning', name = 'Private Warning' },
		{ key = 'durabilityWarning', name = 'Durability Warning' },
		{ key = 'talentReminder', name = 'Talent Reminder' },
		{ key = 'secondaryStats', name = 'Secondary Stats' },
		{ key = 'auraGroups', name = 'Aura Groups' },
	}},
	{ header = 'HUD', sections = {
		{ key = 'datatextBars', name = 'Datatext Bars' },
		{ key = 'cursor', name = 'Cursor' },
		{ key = 'crosshair', name = 'Crosshair' },
		{ key = 'markers', name = 'Markers' },
		{ key = 'buffFrames', name = 'Buffs & Debuffs' },
		{ key = 'gcdHistory', name = 'GCD History' },
	}},
	{ header = 'Automation & Social', sections = {
		{ key = 'social', name = 'Social' },
		{ key = 'premadeGroups', name = 'Premade Groups' },
		{ key = 'mythicLoot', name = 'Mythic+ Loot' },
		{ key = 'automation', name = 'Automation' },
		{ key = 'combatLogging', name = 'Combat Logging' },
		{ key = 'celebrations', name = 'Celebrations' },
	}},
	{ header = 'Combat', sections = {
		{ key = 'damageMeter', name = 'Damage Meter' },
		{ key = 'combatMessage', name = 'Combat Message' },
		{ key = 'combatTimer', name = 'Combat Timer' },
		{ key = 'combatRes', name = 'Combat Rez' },
	}},
	{ header = 'Buff Tracking', sections = {
		{ key = 'hunterTip', name = 'Hunter Tip' },
		{ key = 'hunterPreciseShots', name = 'Hunter Precise Shots' },
		{ key = 'hunterLockAndLoad', name = 'Hunter Lock and Load' },
		{ key = 'hunterBulletstorm', name = 'Hunter Bulletstorm' },
		{ key = 'hunterKillCommand', name = 'Hunter Kill Command' },
		{ key = 'hunterCobraFang', name = 'Hunter Cobra Fang' },
		{ key = 'hunterRaptorSwipe', name = 'Hunter Raptor Swipe' },
		{ key = 'hunterRaptorPrompt', name = 'Hunter Raptor Prompt' },
		{ key = 'hunterChakram', name = 'Hunter Moonlight Chakram' },
		{ key = 'packLeader', name = 'Pack Leader' },
		{ key = 'smartMisdirect', name = 'Smart Misdirection' },
		{ key = 'misdirectAlert', name = 'Misdirect Alert' },
		{ key = 'petAlert', name = 'Pet Alert' },
		{ key = 'killCommandOverlay', name = 'Pack Leader Overlay on KC' },
		{ key = 'monkVivaciousVivification', name = 'Monk Vivacious Vivification' },
		{ key = 'druidLifebloom', name = 'Druid Lifebloom Refresh' },
		{ key = 'druidClearcasting', name = 'Druid Clearcasting' },
		{ key = 'mageArcaneSalvo', name = 'Mage Arcane Salvo' },
		{ key = 'mageFreezing', name = 'Mage Freezing' },
		{ key = 'paladinInfusionOfLight', name = 'Paladin Infusion of Light' },
		{ key = 'paladinHandOfDivinity', name = 'Paladin Hand of Divinity' },
		{ key = 'paladinEmpyreanLegacy', name = 'Paladin Empyrean Legacy' },
		{ key = 'paladinBeaconOfLight', name = 'Paladin Beacon of Light' },
		{ key = 'paladinBeaconOfFaith', name = 'Paladin Beacon of Faith' },
	}},
	{ header = 'Layout', sections = {
		{ key = 'framePositions', name = 'Frame Positions' },
		{ key = 'moveFrames', name = 'Moved Blizzard Frames' },
		{ key = 'alerts', name = 'Alert Position' },
		{ key = 'uiScale', name = 'UI Scale' },
	}},
}

local function Filled(settings, key)
	local filled = CopyClean(settings or {})
	MergeDefaults(filled, BUI.Defaults.profile[key] or {})
	return filled
end

local function IsSame(left, right)
	if type(left) ~= 'table' or type(right) ~= 'table' then return left == right end
	return tCompare(left, right, math.huge)
end

local function ChangedKeys(current, imported)
	local changed = {}
	for key, value in pairs(current) do
		if not IsSame(value, imported[key]) then table.insert(changed, tostring(key)) end
	end
	for key in pairs(imported) do
		if current[key] == nil then table.insert(changed, tostring(key)) end
	end
	table.sort(changed)
	return changed
end

-- nil if the string doesn't have it, empty if it's what you already use
local function SectionChanges(key, currentDB, importData)
	local present = importData[key] ~= nil
	local changed = present and ChangedKeys(Filled(currentDB[key], key), Filled(importData[key], key)) or {}
	for _, companion in ipairs(COMPANIONS[key] or {}) do
		local current, imported = currentDB[companion], importData[companion]
		if current == nil then current = BUI.Defaults.profile[companion] end
		if type(current) == 'table' then current = Filled(current, companion) end
		if type(imported) == 'table' then imported = Filled(imported, companion) end
		if imported ~= nil and not IsSame(current, imported) then table.insert(changed, companion) end
	end
	if present or #changed > 0 then return changed end
end

local function CompareAll(currentDB, importData)
	local groups, anyChanged = {}, false
	for _, group in ipairs(GROUPS) do
		local sections = {}
		for _, section in ipairs(group.sections) do
			local changed = SectionChanges(section.key, currentDB, importData)
			if changed then
				table.insert(sections, { key = section.key, name = section.name, changed = changed })
				anyChanged = anyChanged or #changed > 0
			end
		end
		if #sections > 0 then table.insert(groups, { header = group.header, sections = sections }) end
	end
	return groups, anyChanged
end

local function ShowMessage(title, message)
	Modals.Message({ title = title, message = message, fullscreen = true }):SetFrameLevel(LEVEL.overlay)
end

local function NewText(parent, size, outline, text)
	local label = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(label, size, BUILib.Font, outline)
	label:SetText(text)
	return label
end

local function AddWarning(content)
	local box = CreateFrame('Frame', nil, content.child)
	box:SetWidth(content.contentWidth)
	local text = NewText(box, 10, '', 'Checked sections overwrite your current settings.')
	text:SetPoint('TOPLEFT')
	text:SetWidth(content.contentWidth)
	text:SetJustifyH('LEFT')
	text:SetTextColor(0.7, 0.7, 0.7)
	box:SetHeight(text:GetStringHeight() + 2)
	Layout.Add(content, box, 8)
end

local function NewLink(row, text, x, OnClick)
	local red, green, blue = BUILib.Theme.GetAccent()
	local link = CreateFrame('Button', nil, row)
	local label = NewText(link, 11, '', text)
	label:SetTextColor(red, green, blue)
	label:SetPoint('LEFT')
	link:SetSize(label:GetStringWidth() + 4, Pixel.Scale(18))
	link:SetPoint('LEFT', x, 0)
	link:SetScript('OnEnter', function() label:SetTextColor(1, 1, 1) end)
	link:SetScript('OnLeave', function() label:SetTextColor(red, green, blue) end)
	link:SetScript('OnClick', OnClick)
	return link
end

local function AddLinks(content, checkboxes)
	local row = CreateFrame('Frame', nil, content.child)
	row:SetSize(content.contentWidth, Pixel.Scale(18))
	Layout.Add(content, row, 4)

	local function CheckAll(checked)
		for _, checkbox in pairs(checkboxes) do checkbox:SetValue(checked) end
	end
	local selectAll = NewLink(row, 'Select All', 0, function() CheckAll(true) end)
	NewLink(row, 'Deselect All', selectAll:GetWidth() + 12, function() CheckAll(false) end)
end

local function AddHeader(content, title, margin)
	local red, green, blue = BUILib.Theme.GetAccent()
	local header = CreateFrame('Frame', nil, content.child)
	header:SetSize(content.contentWidth, Pixel.Scale(16))
	local text = NewText(header, 11, 'OUTLINE', title)
	text:SetPoint('LEFT', Pixel.Scale(2), 0)
	text:SetTextColor(red, green, blue, 0.9)
	local line = header:CreateTexture(nil, 'ARTWORK')
	line:SetHeight(Pixel.PixelSize(1))
	line:SetPoint('LEFT', text, 'RIGHT', Pixel.Scale(8), 0)
	line:SetPoint('RIGHT', Pixel.Scale(-2), 0)
	line:SetTexture(Widget.WHITE)
	line:SetVertexColor(red, green, blue, 0.15)
	Layout.Add(content, header, margin)
end

local function ShowChangesTip(row, section)
	GameTooltip:SetOwner(row, 'ANCHOR_RIGHT')
	GameTooltip:AddLine(section.name .. ' changes', 1, 0.8, 0.2)
	for _, key in ipairs(section.changed) do GameTooltip:AddLine('  ' .. key, 0.8, 0.8, 0.8) end
	GameTooltip:Show()
end

local function AddSection(content, section)
	local count = #section.changed
	local checkbox = BUILib.Controls.StampCheckbox(content.child, section.name, count > 0)
	Layout.Add(content, checkbox, 5)

	local row = checkbox.frame
	row:SetWidth(content.contentWidth)
	local badge = NewText(row, 10, 'OUTLINE', count > 0 and count .. ' changed' or 'No Changes')
	badge:SetPoint('RIGHT', Pixel.Scale(-4), 0)
	if count > 0 then
		badge:SetTextColor(1, 0.8, 0.2)
		row:SetScript('OnEnter', function() ShowChangesTip(row, section) end)
		row:SetScript('OnLeave', GameTooltip_Hide)
	else
		badge:SetTextColor(0.4, 0.4, 0.4)
	end
	return checkbox
end

function ImportChooser.ShowChooser(importData, currentDB, onConfirm)
	local groups, anyChanged = CompareAll(currentDB, importData)
	if #groups == 0 then
		ShowMessage('Nothing to Import', 'The import string contains no recognized settings sections.')
		return
	end
	if not anyChanged then
		ShowMessage('Already Up to Date', 'Your settings already match the imported profile. Nothing to update.')
		return
	end

	local checkboxes = {}
	local function ImportChecked(close)
		local selected = {}
		for key, checkbox in pairs(checkboxes) do
			if checkbox:GetValue() then table.insert(selected, key) end
		end
		close()
		onConfirm(selected)
	end

	local content = Modals.Settings({
		title = 'Update Manager',
		width = 580,
		height = 500,
		fullscreen = true,
		buttons = {
			{ text = 'Import Selected', color = Modals.BTN_CONFIRM, width = 150, onClick = ImportChecked },
			{ text = 'Cancel', color = Modals.BTN_NEUTRAL, width = 100 },
		},
	})
	AddWarning(content)
	AddLinks(content, checkboxes)
	for index, group in ipairs(groups) do
		AddHeader(content, group.header, index == 1 and 6 or 14)
		for _, section in ipairs(group.sections) do checkboxes[section.key] = AddSection(content, section) end
	end
	content:Refresh()
	content.overlay:SetFrameLevel(LEVEL.overlay)
	content.dialog:SetFrameLevel(LEVEL.dialog)
end
