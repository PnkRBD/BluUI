local _, BUI = ...

local CustomBars = {}
BUI.CustomBars = CustomBars

local CDM = BUI.CDM
local Pixel = BUI.Pixel
local Events = BUI.Events
local IconEngine = BUI.IconEngine
local IsSecret = BUI.Tools.IsSecretValue
local CountOf = CDM.Custom.AggregateCountPrio

local IsSpellUsable = C_Spell.IsSpellUsable
local GetSpellCooldown = C_Spell.GetSpellCooldown
local GetSpellCharges = C_Spell.GetSpellCharges

local GLOBAL_RECOVERY = Constants.SpellCooldownConsts.GLOBAL_RECOVERY_CATEGORY
local TRINKET_SLOTS = IconEngine.TRINKET_SLOTS
local MISSING_ICON = 134400
local NO_WRAP = 9999
-- trinkets and bags trickle in after you log in, that's not a bar that grows
local SETTLE_TIME = 5

local TEXT_INSETS = {
	TOPLEFT = { 2, -2 }, TOP = { 0, -2 }, TOPRIGHT = { -2, -2 },
	LEFT = { 2, 0 }, CENTER = { 0, 0 }, RIGHT = { -2, 0 },
	BOTTOMLEFT = { 2, 2 }, BOTTOM = { 0, 2 }, BOTTOMRIGHT = { -2, 2 },
}

local OUTSIDE_GAP = {
	TOP = 1, TOPLEFT = 1, TOPRIGHT = 1,
	BOTTOM = -1, BOTTOMLEFT = -1, BOTTOMRIGHT = -1,
}

local UNCOPIED = { name = true, posX = true, posY = true, iconCount = true, anchorFrame = true, customSpells = true }

local DEFAULTS = {
	enabled = true,
	locked = false,
	iconSize = 40,
	spacing = 1,
	zoom = 0.08,
	borderSize = 1,
	borderColor = { 0, 0, 0, 1 },
	growDirection = 'RIGHT',
	growVertical = 'DOWN',
	maxPerRow = 0,
	showTrinkets = false,
	trinketsUsableOnly = false,
	showRacials = false,
	hideIfNotInBags = false,
	showTooltips = true,
	hiddenIcons = {},
	iconSpecs = {},
	trinketBlacklist = {},
	hideWhenZero = {},
	showStackText = true,
	showCooldownText = true,
	stackTextPosition = 'BOTTOMRIGHT',
	stackTextOffsetX = 0,
	stackTextOffsetY = 0,
	cooldownTextPosition = 'CENTER',
	cooldownTextOffsetX = 0,
	cooldownTextOffsetY = 0,
	stackTextSize = 12,
	cooldownTextSize = 14,
	posX = 0,
	posY = 0,
	anchorFrame = '',
	anchorPoint = 'BOTTOM',
	anchorOffsetX = 0,
	anchorOffsetY = 0,
	frameStrata = 'MEDIUM',
	frameLevel = 5,
	hideGCD = false,
	barOpacity = 100,
}

local bars = {}
local running = false
local hasSettled = false
local playerKey
local RefreshEvents

local slotKeys = {}
for _, slot in ipairs(TRINKET_SLOTS) do slotKeys[slot] = 'auto:slot:' .. slot end

local racialKeys = {}
local parsedEntries = {}
local placed = {}
local known = {}
local listed = {}

local pass = {}
local seen = {}
-- refilled from the top every pass, don't hold on to an entry
local entryPool = {}
local poolCursor = 0
local awaited = {}
local collected = {}
local shown = {}
local position = { noGap = true }

local spellsPending, itemsPending, countsPending, usablePending = false, false, false, false
local everySpell = false
local changedSpells = {}
local listening = {}

local function PlayerKey()
	playerKey = playerKey or (UnitName('player') .. ' - ' .. GetRealmName())
	return playerKey
end

local function SpellStores()
	local global = BUI.db.global
	global.charCustomBarsSpells = global.charCustomBarsSpells or {}
	return global.charCustomBarsSpells
end

local function ProfileName()
	return BUI.db:GetCurrentProfile()
end

local function ProfileBucket(store, profileName)
	local bucket = store[profileName]
	if bucket then return bucket end

	bucket = {}
	store[profileName] = bucket
	-- older saves had the bars straight under the character
	for key, list in pairs(store) do
		if type(key) == 'number' then
			bucket[key] = list
			store[key] = nil
		end
	end
	return bucket
end

local function SpellStore()
	local stores = SpellStores()
	local key = PlayerKey()
	stores[key] = stores[key] or {}
	return ProfileBucket(stores[key], ProfileName())
end

local function ProfileOf(characterKey)
	local profileKeys = BUI.db.sv.profileKeys
	return profileKeys and profileKeys[characterKey]
end

local function BarsOf(characterKey)
	local profileName = ProfileOf(characterKey)
	local profiles = BUI.db.sv.profiles
	local profile = profileName and profiles and profiles[profileName]
	return profile and profile.customBars
end

local function SpellsOf(characterKey)
	local store = SpellStores()[characterKey]
	if not store then return end

	local profileName = ProfileOf(characterKey)
	local source = profileName and store[profileName] or store
	local spells = {}
	for barIndex, list in pairs(source) do
		if type(barIndex) == 'number' and type(list) == 'table' and #list > 0 then spells[barIndex] = list end
	end
	return next(spells) and spells or nil
end

local function Settings()
	return BUI.GetDB().customBars
end

local function BarSettings(index)
	return Settings()[index]
end

local function ApplyDefaults(settings)
	for key, default in pairs(DEFAULTS) do
		if settings[key] == nil then
			settings[key] = type(default) == 'table' and CopyTable(default) or default
		end
	end
end

local function RacialKey(spellID)
	local key = racialKeys[spellID]
	if not key then
		key = 'auto:racial:' .. spellID
		racialKeys[spellID] = key
	end
	return key
end

local function AutoToken(stored)
	if type(stored) ~= 'string' or stored:sub(1, 5) ~= 'auto:' then return end

	local slot = tonumber(stored:match('^auto:slot:(%d+)$'))
	if slot and slotKeys[slot] then return 'slot', slot end

	local racial = tonumber(stored:match('^auto:racial:(%d+)$'))
	if racial then return 'racial', racial end
end

local function ParseEntry(stored)
	local parsed = parsedEntries[stored]
	if parsed then return parsed end

	parsed = {}
	parsedEntries[stored] = parsed
	parsed.kind, parsed.value = AutoToken(stored)
	if parsed.kind then return parsed end

	parsed.kind = 'custom'
	parsed.followsSlot = IconEngine.IsSlotEntry(stored)
	if not parsed.followsSlot then
		parsed.id, parsed.isItem, parsed.isExplicitSpell = IconEngine.ExtractSpellItemID(stored)
	end
	return parsed
end

local function EntryID(stored, parsed)
	if parsed.followsSlot then return IconEngine.ExtractSpellItemID(stored) end
	return parsed.id, parsed.isItem, parsed.isExplicitSpell
end

function CustomBars.SlotKey(slot)
	return slotKeys[slot]
end

CustomBars.RacialKey = RacialKey

function CustomBars.ForEachIcon(settings, visit)
	local spells = settings.customSpells
	wipe(placed)
	wipe(known)
	wipe(listed)

	for _, stored in ipairs(spells) do
		local parsed = ParseEntry(stored)
		if parsed.kind ~= 'custom' then
			placed[stored] = true
		else
			local id, isItem = EntryID(stored, parsed)
			if id and not isItem then listed[id] = true end
		end
	end

	if settings.showTrinkets then
		for _, slot in ipairs(TRINKET_SLOTS) do
			if not placed[slotKeys[slot]] then visit('slot', slot) end
		end
	end

	if settings.showRacials then
		for _, spellID in ipairs(CDM.KnownRacials()) do
			known[spellID] = true
			if not placed[RacialKey(spellID)] and not listed[spellID] then visit('racial', spellID) end
		end
	end

	for _, stored in ipairs(spells) do
		local parsed = ParseEntry(stored)
		if parsed.kind == 'slot' then
			if settings.showTrinkets then visit('slot', parsed.value) end
		elseif parsed.kind == 'racial' then
			if known[parsed.value] and not listed[parsed.value] then visit('racial', parsed.value) end
		else
			visit('custom', stored, parsed)
		end
	end
end

local function NewEntry(id, iconType, texture)
	poolCursor = poolCursor + 1

	local entry = entryPool[poolCursor]
	if entry then
		wipe(entry)
	else
		entry = {}
		entryPool[poolCursor] = entry
	end

	entry.id, entry.iconType, entry.icon = id, iconType, texture
	return entry
end

local function Keep(entry)
	pass.count = pass.count + 1
	pass.out[pass.count] = entry
	seen[entry.id] = true
end

local function AwaitItem(itemID)
	if awaited[itemID] then return end

	awaited[itemID] = true
	Item:CreateFromItemID(itemID):ContinueOnItemLoad(function()
		awaited[itemID] = nil
		CustomBars.RefreshAllBars()
	end)
end

local function Skipped(hideKey)
	local settings = pass.settings
	if settings.hiddenIcons[hideKey] then return true end

	local specs = settings.iconSpecs[hideKey]
	return specs ~= nil and specs[CDM.GetBuildKey()] == false
end

local function CollectSlot(slot)
	local settings = pass.settings
	local itemID = GetInventoryItemID('player', slot)
	if not itemID or Skipped(slotKeys[slot]) or settings.trinketBlacklist[itemID] then return end

	if settings.trinketsUsableOnly then
		local spellID, settled = IconEngine.GetItemSpellID(itemID)
		if not settled then AwaitItem(itemID) end
		if spellID == nil then return end
	end

	Keep(NewEntry(itemID, 'trinket', GetInventoryItemTexture('player', slot)))
end

local function KeepSpell(spellID)
	local texture = C_Spell.GetSpellTexture(spellID)
	if not texture then return end

	local charges = GetSpellCharges(spellID)
	local entry = NewEntry(spellID, 'spell', texture)
	entry.hasCharges = charges ~= nil and charges.maxCharges > 1
	entry.charges = charges
	Keep(entry)
end

local function CollectRacial(spellID)
	if seen[spellID] or Skipped(RacialKey(spellID)) then return end
	KeepSpell(spellID)
end

local function CollectSpell(spellID)
	if seen[spellID] then return end

	if not IconEngine.IsKnownSpell(spellID) then
		if pass.unknown then pass.unknown[spellID] = true end
		return
	end

	KeepSpell(spellID)
end

local function CollectTrinket(entryID, itemID)
	local checkID = itemID or entryID
	if seen[checkID] or not C_Item.IsEquippedItem(checkID) then return end

	Keep(NewEntry(checkID, 'trinket', C_Item.GetItemIconByID(checkID) or MISSING_ICON))
end

local function CollectConsumable(entryID, itemID)
	local settings = pass.settings
	local checkID = itemID or entryID
	if seen[checkID] then return end

	local priority = CDM.GetPotionPrioFor(entryID)
	local count, carriedID = CountOf(checkID, priority)
	if count <= 0 then
		if settings.hideWhenZero[entryID] then return end
		if settings.hideIfNotInBags and not C_Item.IsEquippedItem(checkID) then return end
	end

	local entry = NewEntry(checkID, 'consumable', C_Item.GetItemIconByID(carriedID or checkID) or MISSING_ICON)
	entry.count = count
	entry.priority = priority
	entry.carried = carriedID
	Keep(entry)
end

local COLLECT_CUSTOM = { spell = CollectSpell, trinket = CollectTrinket, consumable = CollectConsumable }

local function CollectCustom(stored, parsed)
	local entryID, isItem, isExplicitSpell = EntryID(stored, parsed)
	if not entryID or Skipped(entryID) then return end

	if not isExplicitSpell then pass.watchesBags = true end

	local iconType, itemID = IconEngine.ClassifyAsSpellOrItem(entryID, isItem, nil, isExplicitSpell)
	return COLLECT_CUSTOM[iconType](entryID, itemID)
end

local COLLECT = { slot = CollectSlot, racial = CollectRacial, custom = CollectCustom }

local function CollectVisit(kind, value, parsed)
	return COLLECT[kind](value, parsed)
end

local function CollectItems(settings, out, unknown)
	poolCursor = 0
	wipe(out)
	wipe(seen)
	pass.settings, pass.out, pass.count, pass.watchesBags, pass.unknown = settings, out, 0, false, unknown

	CustomBars.ForEachIcon(settings, CollectVisit)
	return pass.count, pass.watchesBags
end

function CustomBars.ShownIcons(settings)
	ApplyDefaults(settings)

	local count = CollectItems(settings, shown)
	local textures = {}
	for index = 1, count do textures[index] = shown[index].icon end
	return textures
end

local function ForwardToBar(script)
	return function(icon, ...)
		local frame = icon:GetParent()
		return frame:GetScript(script)(frame, ...)
	end
end

local OnIconDragStart = ForwardToBar('OnDragStart')
local OnIconDragStop = ForwardToBar('OnDragStop')
local OnIconMouseUp = ForwardToBar('OnMouseUp')

local function OnIconEnter(icon)
	if BarSettings(icon.barIndex).showTooltips == false or not icon.entryID then return end

	GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
	if icon.iconType == 'spell' then
		GameTooltip:SetSpellByID(icon.entryID)
	else
		IconEngine.SetItemTooltip(GameTooltip, icon.entryID)
	end
	GameTooltip:Show()
end

local function OnIconLeave()
	GameTooltip:Hide()
end

local function CreateIcon(frame, barIndex, iconIndex)
	local icon = CreateFrame('Frame', 'BUI_TrackBar' .. barIndex .. 'Icon' .. iconIndex, frame)
	icon.barIndex = barIndex
	icon._keepMouseForTooltip = true
	icon:SnapSize(40)
	icon:EnableMouse(true)
	icon:RegisterForDrag('LeftButton')
	icon:SetScript('OnDragStart', OnIconDragStart)
	icon:SetScript('OnDragStop', OnIconDragStop)
	icon:SetScript('OnMouseUp', OnIconMouseUp)
	icon:SetScript('OnEnter', OnIconEnter)
	icon:SetScript('OnLeave', OnIconLeave)

	icon.texture = icon:CreateTexture(nil, 'ARTWORK')
	icon.texture:SetAllPoints()

	icon.highlight = icon:CreateTexture(nil, 'ARTWORK', nil, 1)
	icon.highlight:SetAllPoints(icon.texture)
	BUI.Tools.SetColorTex(icon.highlight, 0, 1, 0, 0.3)
	icon.highlight:Hide()

	local cooldown = CreateFrame('Cooldown', nil, icon, 'CooldownFrameTemplate')
	cooldown:SetAllPoints(icon.texture)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetHideCountdownNumbers(true)
	cooldown:SetCountdownMillisecondsThreshold(0)
	cooldown:SetCountdownFormatter(BUI.TimeFormat.GetFormatter(0))
	cooldown:SetSwipeColor(0, 0, 0, 0.8)
	icon.cooldown = cooldown

	local overlay = CreateFrame('Frame', nil, icon)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(icon:GetFrameLevel() + 20)

	icon.stack = overlay:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(icon.stack, 12, BUI.GetTrackingFont())

	return icon
end

local function PlaceText(text, anchor, point, offsetX, offsetY)
	local inset = TEXT_INSETS[point]
	text:ClearAllPoints()
	text:SetPoint(point, anchor, point, Pixel.Scale(offsetX + inset[1]), Pixel.Scale(offsetY + inset[2]))
end

local function StyleIcon(icon, settings)
	local font = BUI.GetTrackingFont()
	local edge = Pixel.Scale(settings.borderSize)
	local zoom = settings.zoom
	local color = settings.borderColor

	icon:SnapSize(settings.iconSize)
	icon.texture:ClearAllPoints()
	icon.texture:SetPoint('TOPLEFT', icon, 'TOPLEFT', edge, -edge)
	icon.texture:SetPoint('BOTTOMRIGHT', icon, 'BOTTOMRIGHT', -edge, edge)
	icon.texture:SetTexCoord(zoom, 1 - zoom, zoom, 1 - zoom)

	PlaceText(icon.stack, icon, settings.stackTextPosition, settings.stackTextOffsetX, settings.stackTextOffsetY)
	Pixel.ApplyFont(icon.stack, settings.stackTextSize, font)

	local timer = BUI.Tools.CooldownFontString(icon.cooldown)
	if timer then
		Pixel.ApplyFont(timer, settings.cooldownTextSize, font)
		PlaceText(timer, icon.cooldown, settings.cooldownTextPosition, settings.cooldownTextOffsetX, settings.cooldownTextOffsetY)
	end

	Pixel.ApplyBorder(icon, settings.borderSize, color[1], color[2], color[3], color[4])
	return timer ~= nil
end

local function TintStack(icon)
	local red, green, blue = BUI.Lookup.ItemCountColor(icon.iconType ~= 'spell' and icon.entryID or nil)
	icon.stack:SetTextColor(red or 1, green or 1, blue or 1)
end

local function ShowStack(icon, text, wanted)
	if not wanted then return icon.stack:Hide() end

	icon.stack:SetText(text)
	icon.stack:Show()
end

local function ShowSpell(icon, entry, bar, settings)
	local cooldownInfo = GetSpellCooldown(entry.id)
	IconEngine.SpellCooldownChanged(icon, entry.id, entry.hasCharges, cooldownInfo, entry.charges)

	local chargeText = IconEngine.ApplySpellVisual(icon.texture, icon.cooldown, entry.id, entry.hasCharges, bar.onExpiry, true, settings.hideGCD, nil, nil, cooldownInfo, entry.charges)
	ShowStack(icon, chargeText, entry.hasCharges and settings.showStackText)
end

local function ShowTrinket(icon, entry, bar)
	IconEngine.ApplyTrinketVisual(icon.texture, icon.cooldown, entry.id, IconEngine.GetItemSpellID(entry.id), bar.onExpiry, icon.stack)
end

local function ShowConsumable(icon, entry, bar, settings)
	ShowStack(icon, entry.count, settings.showStackText)
	IconEngine.ApplyItemVisual(icon.texture, icon.cooldown, entry.count, entry.carried, bar.onExpiry)
end

local SHOW = { spell = ShowSpell, trinket = ShowTrinket, consumable = ShowConsumable }

local function ShowPlaceholder(bar, index, settings, onCursor)
	local preview = bar.preview
	if not preview then
		preview = CreateIcon(bar.frame, index, 999)
		preview.texture:SetTexture(MISSING_ICON)
		bar.preview = preview
	end

	StyleIcon(preview, settings)
	preview:ClearAllPoints()
	preview:SetPoint('CENTER')
	preview.highlight:Show()
	preview:Show()
	preview:EnableMouse(not onCursor)
	bar.frame:SnapSize(settings.iconSize)
end

local function RidesMouse(settings)
	return settings.anchorFrame == 'Mouse'
end

local function FollowsFrame(settings)
	return settings.anchorFrame ~= '' and settings.anchorFrame ~= 'Mouse'
end

local function PositionBar(bar, settings)
	local frame = bar.frame
	frame:SetFrameStrata(settings.frameStrata)
	frame:SetFrameLevel(settings.frameLevel)

	position.anchorFrame = settings.anchorFrame
	position.anchorPoint = settings.anchorPoint
	position.anchorOffsetX = settings.anchorOffsetX
	position.anchorOffsetY = settings.anchorOffsetY
	position.posX = settings.posX
	position.posY = settings.posY
	local gap = FollowsFrame(settings) and OUTSIDE_GAP[settings.anchorPoint]
	if gap then position.anchorOffsetY = settings.anchorOffsetY + gap * Pixel.PixelSize(1) end
	BUI.Anchor.ApplyPosition(frame, position)

	local anchored = frame._isAnchored
	local locked = settings.locked or RidesMouse(settings) or BUI.EditMode.isOpen
	BUI.Dragging.SetLocked(frame, locked)
	if locked then return end

	local hint = frame.dragHint
	if anchored then
		hint.text:SetText('Anchored | Right-click to Lock')
		hint:Show()
		frame:EnableMouse(false)
	else
		hint.text:SetText('Drag to Reposition | Right-click to Lock')
	end
	hint:SetWidth(Pixel.Scale(hint.text:GetStringWidth() + 16))
end

local function FillIcon(icon, entry, bar, settings)
	if icon.entryID ~= entry.id or icon.iconType ~= entry.iconType then IconEngine.ResetVisual(icon.texture, icon.cooldown) end

	icon.entryID = entry.id
	icon.iconType = entry.iconType
	icon.hasCharges = entry.hasCharges
	icon.count = entry.count
	icon.priority = entry.priority
	icon.carriedID = entry.carried
	icon.texture:SetTexture(entry.icon)

	SHOW[entry.iconType](icon, entry, bar, settings)
	icon.cooldown:SetHideCountdownNumbers(not settings.showCooldownText)
	TintStack(icon)
end

local function IconsPerRow(settings)
	return settings.maxPerRow > 0 and settings.maxPerRow or NO_WRAP
end

local function PlaceIcon(icon, spot, settings)
	local perRow = IconsPerRow(settings)
	local step = Pixel.Scale(settings.iconSize) + Pixel.Scale(settings.spacing)
	local growRight, growDown = settings.growDirection == 'RIGHT', settings.growVertical ~= 'UP'
	local corner = (growDown and 'TOP' or 'BOTTOM') .. (growRight and 'LEFT' or 'RIGHT')
	local x, y = (spot - 1) % perRow * step, math.floor((spot - 1) / perRow) * step
	icon:ClearAllPoints()
	icon:SetPoint(corner, growRight and x or -x, growDown and -y or y)
end

local function BarSize(settings, count)
	local size, gap = Pixel.Scale(settings.iconSize), Pixel.Scale(settings.spacing)
	local perRow = IconsPerRow(settings)
	local columns, rows = math.min(count, perRow), math.ceil(count / perRow)
	return columns * (size + gap) - gap, rows * (size + gap) - gap
end

-- left and bottom are 0, right and top are 1
local function EdgeOf(point, low, high)
	return point:find(low) and 0 or point:find(high) and 1 or 0.5
end

-- the edges it hangs by, and the ones that stay put when it grows. a centered one stays centered,
-- and it never grows over the thing it hangs on
local function HeldEdges(side, firstX, firstY)
	local point, ownPoint, isInside = BUI.Anchor.ResolveAnchorPoint(side)
	local ownX, ownY = EdgeOf(ownPoint, 'LEFT', 'RIGHT'), EdgeOf(ownPoint, 'BOTTOM', 'TOP')
	local isBeside = not isInside and (point == 'LEFT' or point == 'RIGHT')
	local heldX = (ownX == 0.5 or isBeside) and ownX or firstX
	local heldY = (ownY == 0.5 or not isInside) and ownY or firstY
	return ownX, ownY, heldX, heldY
end

-- the saved spot is for the icons it had, so it goes along with the new ones and the first icon stays where it is
local function HoldFirstIcon(index, settings, count)
	local width, height = BarSize(settings, settings.iconCount)
	local newWidth, newHeight = BarSize(settings, count)
	local link = BUI.GetDB().editMode.links['customBar.' .. index]
	-- those get their size from what they hang on
	local growthX = link and link.matchWidth and 0 or newWidth - width
	local growthY = link and link.matchHeight and 0 or newHeight - height
	local heldX, heldY = settings.growDirection == 'LEFT' and 1 or 0, settings.growVertical == 'UP' and 0 or 1
	local ownX, ownY
	settings.iconCount = count

	-- one whose frame is gone sits on its own spot
	if settings.anchorFrame ~= '' and not BUI.Anchor.IsMissing(settings) then
		ownX, ownY, heldX, heldY = HeldEdges(settings.anchorPoint, heldX, heldY)
		settings.anchorOffsetX = settings.anchorOffsetX + (ownX - heldX) * growthX
		settings.anchorOffsetY = settings.anchorOffsetY + (ownY - heldY) * growthY
		return
	end

	if link and link.to then
		ownX, ownY, heldX, heldY = HeldEdges(link.side, heldX, heldY)
		link.x, link.y = link.x + (ownX - heldX) * growthX, link.y + (ownY - heldY) * growthY
	end
	settings.posX = settings.posX + (0.5 - heldX) * growthX
	settings.posY = settings.posY + (0.5 - heldY) * growthY
end

local function KeepSpot(bar, index, settings, count)
	-- older saves don't say how many icons they're for, so that's what it has now
	if not settings.iconCount then
		if hasSettled then settings.iconCount = count end
		return
	end
	if settings.iconCount == count then return end

	HoldFirstIcon(index, settings, count)
	PositionBar(bar, settings)
end

local function ShowIcons(bar, index, settings, count, onCursor)
	local unlocked = not settings.locked and not onCursor
	local hover = unlocked or (settings.showTooltips ~= false and not onCursor)
	for iconIndex = 1, count do
		local icon = bar.icons[iconIndex] or CreateIcon(bar.frame, index, iconIndex)
		bar.icons[iconIndex] = icon
		FillIcon(icon, collected[iconIndex], bar, settings)

		-- the timer text isn't always there yet, style it again next time if so
		if icon.styleStamp ~= bar.styleStamp then
			if StyleIcon(icon, settings) then icon.styleStamp = bar.styleStamp end
			PlaceIcon(icon, iconIndex, settings)
		end

		icon:Show()
		icon:SetMouseClickEnabled(unlocked)
		icon:SetMouseMotionEnabled(hover)
		icon.highlight:SetShown(iconIndex == 1 and unlocked)
	end
	for iconIndex = count + 1, #bar.icons do bar.icons[iconIndex]:Hide() end
end

-- an empty one gets a question mark so you can find it: unlocked, or in edit mode. not in its test fight or a layout you try, in a real fight it isn't there either
-- and not when you hid the bar there with the eye, or folded it away with a pile
local function ShowsEmpty(index, settings, onCursor)
	local editMode = BUI.EditMode
	if editMode.isOpen and editMode.hidden['customBar.' .. index] then return false end
	if not settings.locked then return true end
	return editMode.isOpen and editMode.mode == 'edit' and not onCursor
end

local function UpdateBar(index)
	local bar = bars[index]
	if not bar or bar.frame.dragActive then return end

	local frame = bar.frame
	local settings = BarSettings(index)
	if not settings.enabled then return frame:Hide() end

	local opacity = BUI.Visibility.GetContextualOpacity('CustomBars') / 100 * (settings.barOpacity / 100)
	if opacity <= 0 then return frame:Hide() end

	local count, watchesBags = CollectItems(settings, collected, wipe(bar.unknownSpells))
	bar.watchesBags = watchesBags
	if bar.preview then bar.preview:Hide() end

	local onCursor = RidesMouse(settings)
	ShowIcons(bar, index, settings, count, onCursor)
	bar.count = count

	if count > 0 then
		frame:SetSize(BarSize(settings, count))
	elseif ShowsEmpty(index, settings, onCursor) then
		ShowPlaceholder(bar, index, settings, onCursor)
	else
		return frame:Hide()
	end

	-- an empty one shows a single icon
	KeepSpot(bar, index, settings, math.max(count, 1))
	frame:SetAlpha(opacity)
	frame:Show()
end

local function RefreshSpell(icon, onExpiry, hideGCD, usableOnly)
	local spellID = icon.entryID
	local isUsable, notEnoughPower = IsSpellUsable(spellID)
	local cooldownInfo, chargeInfo, changed

	if not usableOnly then
		cooldownInfo = GetSpellCooldown(spellID)
		chargeInfo = icon.hasCharges and GetSpellCharges(spellID) or nil
		changed = IconEngine.SpellCooldownChanged(icon, spellID, icon.hasCharges, cooldownInfo, chargeInfo)
	end
	if not (changed or IconEngine.SpellUsableChanged(icon.texture, isUsable, notEnoughPower)) then return end

	local chargeText = IconEngine.ApplySpellVisual(icon.texture, icon.cooldown, spellID, icon.hasCharges, onExpiry, true, hideGCD, isUsable, notEnoughPower, cooldownInfo, chargeInfo)
	if icon.hasCharges and icon.stack:IsShown() then icon.stack:SetText(chargeText) end
end

local function RefreshCount(icon)
	local count, carriedID = CountOf(icon.entryID, icon.priority)
	if count == icon.count and carriedID == icon.carriedID then return false end

	if carriedID ~= icon.carriedID then icon.texture:SetTexture(C_Item.GetItemIconByID(carriedID or icon.entryID) or MISSING_ICON) end
	icon.count, icon.carriedID = count, carriedID
	if icon.stack:IsShown() then icon.stack:SetText(count) end
	return true
end

local function RefreshCooldowns(index, spells, items, counts, onlySpells, usable)
	local bar = bars[index]
	if not (bar and bar.frame:IsShown()) then return end

	local hideGCD = BarSettings(index).hideGCD
	local onExpiry = bar.onExpiry
	local icons = bar.icons

	for iconIndex = 1, bar.count do
		local icon = icons[iconIndex]
		local iconType = icon.iconType

		if iconType == 'spell' then
			if spells and (not onlySpells or onlySpells[icon.entryID]) then
				RefreshSpell(icon, onExpiry, hideGCD)
			elseif usable then
				RefreshSpell(icon, onExpiry, hideGCD, true)
			end
		elseif iconType == 'trinket' then
			if items then IconEngine.ApplyTrinketVisual(icon.texture, icon.cooldown, icon.entryID, IconEngine.GetItemSpellID(icon.entryID), onExpiry, icon.stack) end
		elseif (counts and RefreshCount(icon)) or items then
			IconEngine.ApplyItemVisual(icon.texture, icon.cooldown, icon.count, icon.carriedID, onExpiry)
		end
	end
end

local function LockBar(index)
	local settings = BarSettings(index)
	if not settings or settings.locked then return end

	settings.locked = true
	BUI.NotifyModuleChange('customBars')
	CustomBars.RefreshBar(index)
end

local function CreateBar(index)
	local frame = CreateFrame('Frame', 'BUI_TrackingBar' .. index, UIParent)
	frame:SetClampedToScreen(true)

	local bar = { frame = frame, icons = {}, count = 0, unknownSpells = {} }
	bar.onExpiry = function() RefreshCooldowns(index, true, true) end

	BUI.Dragging.MakeDraggable(frame, {
		isLocked = function()
			local settings = BarSettings(index)
			return (settings and settings.locked) or frame._isAnchored
		end,
		onPositionChanged = function(x, y)
			local settings = BarSettings(index)
			if settings then settings.posX, settings.posY = x, y end
		end,
		onRightClick = function() LockBar(index) end,
		showHint = true,
	})

	bars[index] = bar
	return bar
end

local function RebuildBar(index)
	local settings = BarSettings(index)
	local bar = bars[index]
	if not settings then
		if bar then bar.frame:Hide() end
		return
	end

	ApplyDefaults(settings)
	bar = bar or CreateBar(index)
	bar.styleStamp = (bar.styleStamp or 0) + 1
	PositionBar(bar, settings)
	UpdateBar(index)
end

function CustomBars.IsEmpty(index)
	local bar = bars[index]
	return bar ~= nil and bar.count == 0
end

function CustomBars.PlaceBar(index)
	PositionBar(bars[index], BarSettings(index))
end

function CustomBars.RefreshBar(index)
	if not running then return end

	RebuildBar(index)
	RefreshEvents()
end

function CustomBars.RefreshAllBars()
	if not running then return end

	local last = #Settings()
	for index in pairs(bars) do last = math.max(last, index) end
	for index = 1, last do RebuildBar(index) end
	RefreshEvents()
end

local function AnchorStale(frame, settings)
	if not FollowsFrame(settings) then return false end
	return not frame._isAnchored or frame._anchorTarget ~= BUI.ResolveAnchorFrame(settings.anchorFrame)
end

local function RefreshContents()
	local settings = Settings()

	for index = 1, #settings do
		local bar = bars[index]
		if bar then
			local made = #bar.icons
			UpdateBar(index)
			if #bar.icons ~= made or AnchorStale(bar.frame, settings[index]) then PositionBar(bar, settings[index]) end
		else
			RebuildBar(index)
		end
	end

	RefreshEvents()
end

local function RepositionAnchored()
	local settings = Settings()
	for index, bar in pairs(bars) do
		if settings[index] and FollowsFrame(settings[index]) then PositionBar(bar, settings[index]) end
	end
end

local function UpdateOpacity()
	local settings = Settings()
	local shared = BUI.Visibility.GetContextualOpacity('CustomBars') / 100

	for index = 1, #settings do
		local bar = bars[index]
		if bar then
			local opacity = shared * (settings[index].barOpacity / 100)
			if opacity <= 0 or not settings[index].enabled then
				bar.frame:Hide()
			elseif bar.frame:IsShown() then
				bar.frame:SetAlpha(opacity)
			else
				UpdateBar(index)
			end
		end
	end

	RefreshEvents()
end

local function Flush()
	local spells, items, counts, usable = spellsPending, itemsPending, countsPending, usablePending
	spellsPending, itemsPending, countsPending, usablePending = false, false, false, false

	local onlySpells = not everySpell and changedSpells or nil
	everySpell = false

	local settings = Settings()
	for index = 1, #settings do
		if settings[index].enabled then RefreshCooldowns(index, spells, items, counts, onlySpells, usable) end
	end
	wipe(changedSpells)
end

local QueueFlush = BUI.Dispatcher.New(Flush)
local QueueRefresh = BUI.Dispatcher.New(RefreshContents)

local function OnSpellCooldown(_, spellID, baseSpellID, _, recoveryCategory)
	if IsSecret(spellID) or IsSecret(baseSpellID) or IsSecret(recoveryCategory) or spellID == nil or recoveryCategory == GLOBAL_RECOVERY then
		everySpell = true
	else
		changedSpells[spellID] = true
		if baseSpellID then changedSpells[baseSpellID] = true end
	end

	spellsPending = true
	itemsPending = true
	QueueFlush()
end

local function OnUsable()
	usablePending = true
	QueueFlush()
end

local function OnItemCooldown()
	itemsPending = true
	QueueFlush()
end

local function OnItemCount()
	countsPending = true
	QueueFlush()
end

local function OnCharges()
	spellsPending = true
	everySpell = true
	countsPending = true
	QueueFlush()
end

local function OnBagsChanged()
	if CDM.Custom.BarItemsChanged() then return QueueRefresh() end
	OnItemCount()
end

local function OnSpellsChanged()
	local settings = Settings()
	local learned = false

	for index = 1, #settings do
		local bar = bars[index]
		if bar and settings[index].enabled then
			for spellID in pairs(bar.unknownSpells) do
				if IconEngine.IsKnownSpell(spellID) then
					bar.unknownSpells[spellID] = nil
					learned = true
				end
			end
		end
	end

	if learned then QueueRefresh() end
end

local function OnSettled()
	hasSettled = true
	RefreshContents()
end

local function OnEnteringWorld(_, isInitialLogin, isReloadingUi)
	if not isInitialLogin and not isReloadingUi then return end
	QueueRefresh()
	C_Timer.After(SETTLE_TIME, OnSettled)
end

local LISTENERS = {
	spellbook = { SPELLS_CHANGED = OnSpellsChanged, PET_BAR_UPDATE = OnSpellsChanged },
	bags = { BAG_UPDATE_DELAYED = OnBagsChanged, ITEM_COUNT_CHANGED = OnItemCount },
	cooldowns = { SPELL_UPDATE_COOLDOWN = OnSpellCooldown },
	usable = { SPELL_UPDATE_USABLE = OnUsable },
	charges = { SPELL_UPDATE_CHARGES = OnCharges },
	items = { BAG_UPDATE_COOLDOWN = OnItemCooldown, PLAYER_REGEN_DISABLED = OnItemCooldown, PLAYER_REGEN_ENABLED = OnItemCooldown },
}

local function Listen(group, wanted)
	if (listening[group] or false) == wanted then return end

	listening[group] = wanted
	for event, handler in pairs(LISTENERS[group]) do
		if wanted then
			Events:Register(event, 'CustomBars', handler)
		else
			Events:Unregister(event, 'CustomBars')
		end
	end
end

local function Wanted()
	local settings = Settings()
	local spells, items, counts, bags, spellbook = false, false, false, false, false

	for index = 1, #settings do
		local bar = bars[index]
		if bar and settings[index].enabled then
			if bar.watchesBags then bags = true end
			if next(bar.unknownSpells) then spellbook = true end
		end

		if bar and bar.frame:IsShown() then
			for iconIndex = 1, bar.count do
				local iconType = bar.icons[iconIndex].iconType
				if iconType == 'spell' then spells = true else items = true end
				if iconType == 'consumable' then counts = true end
			end
		end
	end

	return spells, items, counts, bags, spellbook
end

function RefreshEvents()
	local spells, items, counts, bags, spellbook = Wanted()

	Listen('spellbook', spellbook)
	Listen('bags', bags)
	Listen('cooldowns', spells or items)
	Listen('usable', spells)
	Listen('charges', spells or counts)
	Listen('items', items)
end

local function ByIndex(left, right)
	return left.index < right.index
end

function CustomBars.GetOtherCharacters()
	local mine = PlayerKey()
	local characters = {}
	for characterKey in pairs(SpellStores()) do
		if characterKey ~= mine and SpellsOf(characterKey) then characters[#characters + 1] = characterKey end
	end

	table.sort(characters)
	return characters
end

function CustomBars.GetBarInfoForCharacter(characterKey)
	local spells = SpellsOf(characterKey)
	if not spells then return {} end

	local sourceBars = BarsOf(characterKey)
	local info = {}
	for barIndex, list in pairs(spells) do
		local source = sourceBars and sourceBars[barIndex]
		info[#info + 1] = { index = barIndex, name = source and source.name or ('Bar ' .. barIndex), count = #list }
	end

	table.sort(info, ByIndex)
	return info
end

local function CopyBar(target, source, spells)
	if source then
		for key, value in pairs(source) do
			if not UNCOPIED[key] then target[key] = type(value) == 'table' and CopyTable(value) or value end
		end
	end

	wipe(target.customSpells)
	for spot, spell in ipairs(spells) do target.customSpells[spot] = spell end
end

function CustomBars.CopyBarsFromCharacter(characterKey, indices)
	local spells = SpellsOf(characterKey)
	if not spells then return end

	local sourceBars = BarsOf(characterKey)
	local settings = Settings()
	local wanted
	if indices then
		wanted = {}
		for _, index in ipairs(indices) do wanted[index] = true end
	end

	for sourceIndex, list in pairs(spells) do
		if not wanted or wanted[sourceIndex] then
			local source = sourceBars and sourceBars[sourceIndex]
			local index = CustomBars.AddBar(source and source.name or ('Imported Bar ' .. sourceIndex))
			CopyBar(settings[index], source, list)
		end
	end

	CustomBars.RefreshAllBars()
end

function CustomBars.DuplicateBar(index)
	local source = BarSettings(index)
	local copy = CustomBars.AddBar(source.name .. ' copy')
	CopyBar(BarSettings(copy), source, source.customSpells)
	CustomBars.RefreshBar(copy)
	return copy
end

function CustomBars.AddBar(name)
	local settings = Settings()
	local index = #settings + 1
	local bar = { name = name or ('Bar ' .. index), customSpells = {} }
	ApplyDefaults(bar)

	SpellStore()[index] = bar.customSpells
	settings[index] = bar
	CustomBars.RefreshBar(index)
	return index
end

local function ShiftDown(lists, from, last)
	for key in pairs(lists) do
		if type(key) == 'number' and key > last then last = key end
	end
	for index = from, last do lists[index] = lists[index + 1] end
end

function CustomBars.DeleteBar(index)
	local settings = Settings()
	local last = #settings
	if index < 1 or index > last then return false end

	local profileName = ProfileName()
	for characterKey, store in pairs(SpellStores()) do
		if ProfileOf(characterKey) == profileName then ShiftDown(store, index, last) end
		if type(store[profileName]) == 'table' then ShiftDown(store[profileName], index, last) end
	end

	table.remove(settings, index)
	BUI.EditMode.ForgetNumber('customBar.', index, last)
	CustomBars.RefreshAllBars()
	return true
end

function CustomBars.AdoptProfileSpells()
	local settings = Settings()
	local store = SpellStore()
	local count = #settings

	for index, bar in ipairs(settings) do
		bar.customSpells = bar.customSpells or {}
		store[index] = bar.customSpells
	end
	for key in pairs(store) do
		if type(key) == 'number' and key > count then store[key] = nil end
	end
end

local function BindSpellLists()
	local store = SpellStore()

	for index, bar in ipairs(Settings()) do
		if store[index] == nil then
			local seed = {}
			if bar.customSpells then
				for spot, spell in ipairs(bar.customSpells) do seed[spot] = spell end
			end
			store[index] = seed
		end
		bar.customSpells = store[index]
	end
end

local function Enable()
	if running then return end

	running = true
	Events:Register('PLAYER_EQUIPMENT_CHANGED', 'CustomBars', QueueRefresh)
	Events:Register('PLAYER_ENTERING_WORLD', 'CustomBars', OnEnteringWorld)
	Events:OnTalentBurst('CustomBars', CustomBars.RefreshAllBars)
	RefreshEvents()

	BUI.Visibility.Register('CustomBars', UpdateOpacity, true)
	Pixel.OnScaleChange('CustomBars', CustomBars.RefreshAllBars)
	BUI.Anchor.RegisterCallback('CustomBars', RepositionAnchored)
end

function CustomBars.Initialize()
	BindSpellLists()
	for _, bar in ipairs(Settings()) do ApplyDefaults(bar) end
	Enable()
end

Events:OnLogin('CustomBars', CustomBars.Initialize, 'cdm')
