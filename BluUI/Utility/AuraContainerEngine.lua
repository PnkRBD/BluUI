local _, BUI = ...

local Events = BUI.Events
local Pixel = BUI.Pixel
local Tools = BUI.Tools
local AuraRules = BUI.AuraRules

local InCombatLockdown = InCombatLockdown
local AurasSecret = Tools.ShouldAurasBeSecret

local Engine = {}
BUI.AuraEngine = Engine

local WHITE = 'Interface\\Buttons\\WHITE8X8'
local NAMEPLATE_ONLY = 'INCLUDE_NAME_PLATE_ONLY'

-- every set in a container gets this many places in the row
local SET_SIZE = 100

-- wider than any window we'd push something out of
local SLIDE = 10000
local LINK_GAP = 2

local DISPEL_TYPES = { 'Magic', 'Curse', 'Disease', 'Poison', 'Bleed' }
local DISPEL_KEYS = {
	Magic = 'dispel_magic',
	Curse = 'dispel_curse',
	Disease = 'dispel_disease',
	Poison = 'dispel_poison',
	Bleed = 'dispel_bleed',
}

-- Blizzard's own numbers for them, 9 and 11 are enrage and bleed
local DISPEL_POINTS = { Magic = { 1 }, Curse = { 2 }, Disease = { 3 }, Poison = { 4 }, Bleed = { 9, 11 } }

Engine.DISPEL_DEFAULTS = {
	Magic = { 0.20, 0.60, 1.00 },
	Curse = { 0.60, 0.00, 1.00 },
	Disease = { 0.60, 0.40, 0.00 },
	Poison = { 0.00, 0.60, 0.00 },
	Bleed = { 1.00, 0.20, 0.20 },
}

Engine.StackAnchors = {
	TOPLEFT = { 'TOPLEFT', 1, -1 },
	TOP = { 'TOP', 0, -1 },
	TOPRIGHT = { 'TOPRIGHT', -1, -1 },
	LEFT = { 'LEFT', 1, 0 },
	CENTER = { 'CENTER', 0, 0 },
	RIGHT = { 'RIGHT', -1, 0 },
	BOTTOMLEFT = { 'BOTTOMLEFT', 1, 1 },
	BOTTOM = { 'BOTTOM', 0, 1 },
	BOTTOMRIGHT = { 'BOTTOMRIGHT', -1, 1 },
}

local SORT_METHODS = {
	{ key = 'default', method = 'Default', label = 'Priority Order' },
	{ key = 'expiration', method = 'Expiration', label = 'Time Remaining' },
	{ key = 'applied', method = 'AuraInstanceIDOnly', label = 'Order Applied' },
	{ key = 'name', method = 'Name', label = 'Spell Name' },
}

-- change one of these and the icons get dressed again
local STYLE_KEYS = {
	'size', 'gap', 'rowGap', 'perRow', 'max', 'growX', 'growY', 'sortMethod', 'showDispelType', 'showStack',
	'stackSize', 'stackPos', 'showCd', 'cdSize', 'reverseSwipe', 'showTooltips', 'font', 'fontFlags', 'decimals',
	'stackOffsetX', 'stackOffsetY', 'cdPos', 'cdOffsetX', 'cdOffsetY',
}

-- ours by the button Blizzard made, they never go away again
local buttons = {}

local function Restricted()
	return AurasSecret() or Tools.AuraQueriesBlocked()
end

function Engine.DispelColorKey(dispelType)
	return DISPEL_KEYS[dispelType]
end

function Engine.DispelColorRGB(dispelType)
	local default = Engine.DISPEL_DEFAULTS[dispelType]
	if not default then return 1, 1, 1 end
	local colors = BUI.GetDB().colors
	local color = colors and colors[DISPEL_KEYS[dispelType]]
	if not color then return unpack(default) end
	return color.r, color.g, color.b
end

local palette, paletteColors

function Engine.InvalidateDispelPalette()
	palette = nil
end

-- all five colors in one string, so anyone can tell if they changed
function Engine.DispelPaletteStamp()
	local colors = BUI.GetDB().colors
	if palette and colors == paletteColors then return palette end
	local parts = {}
	for index, dispelType in ipairs(DISPEL_TYPES) do
		local red, green, blue = Engine.DispelColorRGB(dispelType)
		parts[index] = math.floor(red * 255) .. ':' .. math.floor(green * 255) .. ':' .. math.floor(blue * 255)
	end
	palette, paletteColors = table.concat(parts, '|'), colors
	return palette
end

function Engine.BuildDispelCurve(noTypeColor)
	local curve = C_CurveUtil.CreateColorCurve()
	curve:SetType(Enum.LuaCurveType.Step)
	curve:AddPoint(0, noTypeColor)
	for _, dispelType in ipairs(DISPEL_TYPES) do
		local red, green, blue = Engine.DispelColorRGB(dispelType)
		local color = CreateColor(red, green, blue, 1)
		for _, point in ipairs(DISPEL_POINTS[dispelType]) do curve:AddPoint(point, color) end
	end
	return curve, Engine.DispelPaletteStamp()
end

local borderCurve, borderStamp

function Engine.SyncDispelBorder(button, texture, lastStamp, showWithoutDispelType)
	local stamp = Engine.DispelPaletteStamp()
	if stamp == lastStamp then return stamp end
	if stamp ~= borderStamp then borderCurve, borderStamp = Engine.BuildDispelCurve(DEBUFF_TYPE_NONE_COLOR) end
	if lastStamp then button:RemoveDispelTypeTexture(texture) end
	button:AddDispelTypeTexture(texture, {
		showWhenHarmful = true,
		showWithoutDispelType = showWithoutDispelType,
		style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
		customDispelColorCurve = borderCurve,
	})
	return stamp
end

function Engine.GrowthToAnchor(growX, growY)
	return (growY == 'UP' and 'BOTTOM' or 'TOP') .. (growX == 'RIGHT' and 'LEFT' or 'RIGHT')
end

function Engine.SortedKeys(map)
	local keys = GetKeysArray(map)
	table.sort(keys)
	return table.concat(keys, ',')
end

function Engine.ResolveSortMethod(key)
	for _, choice in ipairs(SORT_METHODS) do
		if choice.key == key then return AuraContainerSortMethod[choice.method] end
	end
	return AuraContainerSortMethod.Default
end

function Engine.SortMethodItems()
	local items = {}
	for index, choice in ipairs(SORT_METHODS) do items[index] = { value = choice.key, text = choice.label } end
	return items
end

function Engine.ApplyFlowLayout(container, style)
	local Direction = AnchorUtil.FlowDirection
	container:SetFlowLayoutAnchorPoint(Engine.GrowthToAnchor(style.growX, style.growY))
	container:SetFlowLayoutGrowthDirection(
		style.growX == 'RIGHT' and Direction.Right or Direction.Left,
		style.growY == 'UP' and Direction.Up or Direction.Down)
	local padding = Pixel.Scale(style.padding or style.gap)
	container:SetFlowLayoutPadding(padding, padding, padding, padding)
	-- a hair more than the icons need
	container:SetFlowLayoutMaximumLineSize(Pixel.Scale(style.perRow * style.size + (style.perRow - 1) * style.gap + 0.4))
end

-- shift right-click hides an aura. the button won't say which one it shows, so we go by the icon
local function HideAura(button)
	local parts = buttons[button]
	local container = parts.container
	if not container._buiUnit or InCombatLockdown() or Restricted() then return end
	local texture = parts.icon:GetTexture()
	if not canaccessvalue(texture) or type(texture) ~= 'number' then return end

	local harmful = parts.group.harmful
	local filter = harmful and 'HARMFUL|INCLUDE_NAME_PLATE_ONLY' or 'HELPFUL'
	local match
	for _, aura in ipairs(C_UnitAuras.GetUnitAuras(container._buiUnit, filter, 40, 0, 0)) do
		local icon, spellID = aura.icon, aura.spellId
		if canaccessvalue(icon) and icon == texture and canaccessvalue(spellID) then
			-- two different ones with the same icon, no way to tell which got clicked
			if match and match ~= spellID then return BUI.Print('Two auras here share that icon. Hide it on the Filters page instead.') end
			match = spellID
		end
	end
	if not match then return end
	BUI.AuraBlacklist.SetRule(container._buiScope, harmful and 'HARMFUL' or 'HELPFUL', match, 'hide')
	BUI.AuraBlacklist.RefreshConsumers(container._buiScope)
	BUI.Print(('Blacklisted %s.'):format(C_Spell.GetSpellName(match) or 'spell ' .. match))
end

local function OnMouseDown(button, mouseButton)
	if mouseButton == 'RightButton' and IsShiftKeyDown() then HideAura(button) end
end

-- an icon only takes clicks while shift is down, the rest of the time they go through it
local clickable = {}
local letGoLater = false

local function StopClicks()
	if not clickable[1] then return end
	letGoLater = AurasSecret()
	if letGoLater then return end
	for _, button in ipairs(clickable) do button:SetMouseClickEnabled(false) end
	wipe(clickable)
end

local function IsUnderMouse(button)
	local isOver = button:IsMouseOver()
	return canaccessvalue(isOver) and isOver
end

local function TakeClicks()
	if InCombatLockdown() or AurasSecret() then return end
	StopClicks()
	-- the game won't say which ones are showing, but a hidden one can't be clicked anyway
	for button, parts in pairs(buttons) do
		if parts.finished and IsUnderMouse(button) then
			table.insert(clickable, button)
			button:SetMouseClickEnabled(true)
		end
	end
end

local function OnModifier(_, key, down)
	if key ~= 'LSHIFT' and key ~= 'RSHIFT' then return end
	if down == 1 then TakeClicks() else StopClicks() end
end

local function StyleCount(button, count, style)
	count:SetShown(style.showStack ~= false)
	if style.showStack == false then return end
	Pixel.ApplyFont(count, style.stackSize, style.font, style.fontFlags)
	local point, offsetX, offsetY = unpack(Engine.StackAnchors[style.stackPos] or Engine.StackAnchors.BOTTOMRIGHT)
	count:ClearAllPoints()
	count:SetPoint(point, button, point, offsetX + style.stackOffsetX, offsetY + style.stackOffsetY)
end

local function StyleCooldown(cooldown, style)
	cooldown:SetReverse(style.reverseSwipe and true or false)
	cooldown:SetHideCountdownNumbers(style.showCd == false)
	cooldown:SetCountdownMillisecondsThreshold(style.decimals)
	local text = style.showCd ~= false and Tools.CooldownFontString(cooldown)
	if not text then return end
	Pixel.ApplyFont(text, style.cdSize, style.font, style.fontFlags)
	Tools.PlaceCooldownText(text, cooldown, style.cdPos, style.cdOffsetX, style.cdOffsetY, style.cdSize)
end

local function SyncDispel(button, parts, style)
	if style.showDispelType then
		parts.dispelStamp = Engine.SyncDispelBorder(button, parts.dispel, parts.dispelStamp)
	elseif parts.dispelStamp then
		button:RemoveDispelTypeTexture(parts.dispel)
		parts.dispel:Hide()
		parts.dispelStamp = nil
	end
end

local function Dress(button, parts, style)
	local size, edge = Pixel.Scale(style.size), Pixel.PixelSize(1)
	button:SetSize(size, size)
	parts.icon:ClearAllPoints()
	parts.icon:SetPoint('TOPLEFT', edge, -edge)
	parts.icon:SetPoint('BOTTOMRIGHT', -edge, edge)
	parts.base:SetVertexColor(unpack(style.baseColor))
	if parts.finished then SyncDispel(button, parts, style) end
	StyleCount(button, parts.count, style)
	StyleCooldown(parts.cooldown, style)
end

-- buttons that couldn't be touched when we wanted to
local waiting = {}

local function Restyle(button)
	local parts = buttons[button]
	if not parts.group.active then
		waiting[button] = nil
		return
	end

	local stamp = parts.container._buiStyleStamp
	local dressed = parts.stamp == stamp
	if dressed and not parts.mouseLater then return end
	if parts.finished and AurasSecret() or dressed and InCombatLockdown() then
		waiting[button] = true
		return
	end

	local style = parts.group.style
	if not dressed then Dress(button, parts, style) end
	parts.stamp = stamp
	parts.mouseLater = InCombatLockdown()
	waiting[button] = parts.mouseLater or nil
	if parts.mouseLater then return end
	button:SetMouseMotionEnabled(style.showTooltips and true or false)
	button:SetPropagateMouseMotion(true)
end

function Engine.RepaintDispelBorders()
	Engine.InvalidateDispelPalette()
	for button, parts in pairs(buttons) do
		if parts.finished and parts.dispelStamp then
			parts.stamp = nil
			Restyle(button)
		end
	end
end

local function NewIcon(button)
	local base = button:CreateTexture(nil, 'BACKGROUND', nil, 0)
	base:SetAllPoints()
	base:SetTexture(WHITE)
	local dispel = button:CreateTexture(nil, 'BACKGROUND', nil, 1)
	dispel:SetAllPoints()
	dispel:SetTexture(WHITE)
	dispel:Hide()
	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	local cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
	cooldown:SetAllPoints()
	cooldown:SetDrawEdge(false)
	cooldown:SetCountdownAbbrevThreshold(20)

	-- on its own frame, or the swipe covers it
	local overlay = CreateFrame('Frame', nil, button)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	overlay:EnableMouse(false)
	local count = overlay:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
	return { base = base, dispel = dispel, icon = icon, cooldown = cooldown, count = count }
end

-- Blizzard makes them ten at a time and calls this for each one
local function ButtonBuilder(container, group)
	return function(button)
		local parts = NewIcon(button)
		parts.container, parts.group = container, group
		buttons[button] = parts
		table.insert(container._buiButtons, button)
		xpcall(Restyle, geterrorhandler(), button)

		button:SetIcon(parts.icon)
		button:SetDurationCooldown(parts.cooldown)
		button:SetApplicationCount(parts.count, {})
		SyncDispel(button, parts, group.style)
		button:HookScript('OnMouseDown', OnMouseDown)
		button:SetMouseClickEnabled(false)
		parts.finished = true
	end
end

local function HasToken(filter, token)
	return ('|' .. filter .. '|'):find('|' .. token .. '|', 1, true) ~= nil
end

-- a copy with one thing changed, nil takes it out
local function With(lists, key, value)
	local copy = CopyTable(lists or {}, true)
	copy[key] = value
	return copy
end

-- what an aura has to be for a rule to take it. a claim with nothing in it takes everything
local claims = {}

local function ClaimOf(rule)
	if claims[rule] then return claims[rule] end
	local claim = {}
	for token in (rule.engineFilter or ''):gmatch('[^|]+') do
		local negated = token:sub(1, 1) == '!'
		local name = negated and token:sub(2) or token
		if name ~= 'HARMFUL' and name ~= 'HELPFUL' then table.insert(claim, { token = name, negated = negated }) end
	end
	for flag, value in pairs(rule.engineCandidates or {}) do table.insert(claim, { flag = flag, value = value }) end
	claims[rule] = claim
	return claim
end

-- true, false, or nil when the group doesn't care
local function Meets(entry, condition)
	if condition.token then
		if HasToken(entry.filter, condition.token) then return not condition.negated end
		if HasToken(entry.filter, '!' .. condition.token) then return condition.negated end
		return nil
	end
	local value = entry.lists and entry.lists[condition.flag]
	if value == nil then return nil end
	return value == condition.value
end

local function Narrow(entry, condition, meets)
	if condition.token then
		local join = meets ~= condition.negated and '|' or '|!'
		return { filter = entry.filter .. join .. condition.token, lists = entry.lists, stamp = entry.stamp }
	end
	local value = condition.value == meets
	return { filter = entry.filter, lists = With(entry.lists, condition.flag, value), stamp = entry.stamp .. (value and '+' or '-') .. condition.flag }
end

local function IsApart(entry, claim)
	for _, condition in ipairs(claim) do
		if Meets(entry, condition) == false then return true end
	end
	return false
end

-- Blizzard shows an aura in every group it fits, so what a claim took gets cut out of the rest
local function CutOut(entries, claim)
	local kept = {}
	for _, entry in ipairs(entries) do
		if IsApart(entry, claim) then
			table.insert(kept, entry)
		else
			local inside = entry
			for _, condition in ipairs(claim) do
				if Meets(inside, condition) == nil then
					table.insert(kept, Narrow(inside, condition, false))
					inside = Narrow(inside, condition, true)
				end
			end
		end
	end
	return kept
end

-- one set of rules, turned into groups from left to right
local Row = {}

function Row:Add(filter, lists, stamp)
	local index = self.first + self.count
	self.count = self.count + 1
	self.wanted[self.prefix .. index .. self.suffix] = {
		index = index,
		filter = filter,
		lists = lists,
		stamp = stamp,
		style = self.style,
		harmful = self.harmful,
		sortMethod = self.sortMethod or self.style.sortMethod,
	}
end

-- hots with a square of their own only count when you cast them
function Row:AddWithoutOwn(entry)
	local own = entry.lists and entry.lists.ownExcludeSpellIDs
	if not own then return self:Add(entry.filter, entry.lists, entry.stamp) end

	local others = With(entry.lists, 'ownExcludeSpellIDs', nil)
	local excluded = CopyTable(others.excludeSpellIDs or {})
	MergeTable(excluded, own)
	local mine = With(others, 'excludeSpellIDs', excluded)
	-- even an empty list makes Blizzard rebuild the lot at every pull
	if not next(others) then others = nil end
	if HasToken(entry.filter, '!PLAYER') then
		self:Add(entry.filter, others, entry.stamp)
	elseif HasToken(entry.filter, 'PLAYER') then
		self:Add(entry.filter, mine, entry.stamp .. '+own')
	else
		self:Add(entry.filter .. '|PLAYER', mine, entry.stamp .. '+own')
		self:Add(entry.filter .. '|!PLAYER', others, entry.stamp)
	end
end

function Row:AddUnclaimed(entry, taken)
	local entries = { entry }
	for _, claim in ipairs(taken) do entries = CutOut(entries, claim) end
	for _, kept in ipairs(entries) do self:AddWithoutOwn(kept) end
end

-- the lust debuffs and such can come from anybody, going by your own casts would lose them
function Row:AddOpenPins(pins)
	if not self.harmful or self.pinFilter == self.filter then return end
	local open = {}
	for spellID in pairs(pins) do
		if C_Secrets.GetSpellAuraSecrecy(spellID) == Enum.SecrecyLevel.NeverSecret then open[spellID] = true end
	end
	if next(open) then self:Add(self.filter .. '|!PLAYER', { includeSpellIDs = open }, 'open/' .. self.stamp) end
end

function Row:AddPins()
	local pins = self.lists and self.lists.pinSpellIDs
	if not pins then return end
	self:Add(self.pinFilter, { includeSpellIDs = pins }, 'pin/' .. self.stamp)
	self:AddOpenPins(pins)
	self.lists = With(self.lists, 'pinSpellIDs', nil)
	if not next(self.lists) then self.lists = nil end
end

function Row:LimitDuration()
	local longest = self.style.maxDuration
	if not longest or longest <= 0 then return end
	self.lists = With(self.lists, 'maxDuration', longest)
	self.stamp = self.stamp .. '+max' .. longest
end

function Row:Entry(rule)
	local filter = rule.engineFilter or self.filter
	if HasToken(self.filter, NAMEPLATE_ONLY) and not HasToken(filter, NAMEPLATE_ONLY) then filter = filter .. '|' .. NAMEPLATE_ONLY end
	local lists = self.lists
	if rule.engineCandidates then
		lists = CopyTable(lists or {}, true)
		MergeTable(lists, rule.engineCandidates)
	end
	return { filter = filter, lists = lists, stamp = rule.id .. '/' .. self.stamp }
end

-- the rules below a sort rule still get to show their auras, it only takes what's left
function Row:ClaimsAround(rules, index)
	local taken = CopyTable(self.claims, true)
	for below = index + 1, #rules do
		local rule = AuraRules.BY_ID[rules[below]]
		if rule and not rule.sortFirst then table.insert(taken, ClaimOf(rule)) end
	end
	return taken
end

function Row:AddRules(rules)
	for index, id in ipairs(rules) do
		local rule = AuraRules.BY_ID[id]
		local hidden = rules.hidden and rules.hidden[id]
		if rule and rule.sortFirst then
			if not hidden then
				self:AddUnclaimed(self:Entry(rule), self:ClaimsAround(rules, index))
				self.sortMethod = AuraContainerSortMethod[rule.sortFirst]
			end
		elseif rule then
			-- a hidden rule still takes its auras, nothing below gets to show them
			if not hidden then self:AddUnclaimed(self:Entry(rule), self.claims) end
			table.insert(self.claims, ClaimOf(rule))
		end
	end
end

function Row:TakeClaims(rules)
	for _, id in ipairs(rules or {}) do
		local rule = AuraRules.BY_ID[id]
		local hidden = rules.hidden and rules.hidden[id]
		local claim = rule and not hidden and ClaimOf(rule)
		if claim and claim[1] then table.insert(self.claims, claim) end
	end
end

local function CollectSet(wanted, container, setIndex, set)
	local style, rules, filter, lists, stamp, excludeRules = unpack(set, 1, 6)
	local harmful = HasToken(filter, 'HARMFUL')
	local generation = container._buiGeneration
	local row = Mixin({
		wanted = wanted, style = style, filter = filter, pinFilter = filter, lists = lists, stamp = stamp or '',
		harmful = harmful, prefix = harmful and 'D' or 'B', suffix = generation > 0 and '@' .. generation or '',
		first = (setIndex - 1) * SET_SIZE, count = 0, claims = {},
	}, Row)

	if lists and lists.pinMineOnly then
		row.pinFilter = filter .. '|PLAYER'
		row.lists = With(lists, 'pinMineOnly', nil)
	end
	row:AddPins()
	row:TakeClaims(excludeRules)
	if row.lists and row.lists.includeSpellIDs then
		row:AddUnclaimed({ filter = row.pinFilter, lists = row.lists, stamp = 'only/' .. row.stamp }, row.claims)
		row:AddOpenPins(row.lists.includeSpellIDs)
		return
	end
	row:LimitDuration()
	row:AddRules(rules)
end

-- a group can't be deleted, and turning it off isn't safe while auras are secret
local function RetireGroups(container, wanted)
	for slot, group in pairs(container._buiGroups) do
		if group.active and not wanted[slot] then
			group.active, group.max = false, 0
			container:SetAuraGroupMaxFrameCount(group.key, 0)
		end
	end
end

local function GroupLayout(spec)
	local style = spec.style
	return {
		elementWidth = style.size,
		elementHeight = style.size,
		elementSpacing = style.gap,
		lineSpacing = style.rowGap or style.gap,
		layoutIndex = spec.index,
	}
end

local function AddGroup(container, slot, spec)
	container._buiGroupCount = container._buiGroupCount + 1
	local group = {
		key = 'bui' .. container._buiGroupCount,
		active = true,
		max = spec.style.max,
		style = spec.style,
		harmful = spec.harmful,
		filter = spec.filter,
		stamp = spec.stamp,
	}
	container:AddAuraGroup(group.key, spec.filter, {
		maxFrameCount = group.max,
		initializeFrame = ButtonBuilder(container, group),
		candidateFilters = spec.lists,
		layout = GroupLayout(spec),
		sortMethod = spec.sortMethod,
		sortDirection = AuraContainerSortDirection.Normal,
	})
	container._buiGroups[slot] = group
end

-- the filter and the spell lists make Blizzard read every aura again, so only when they changed
local function UpdateGroup(container, group, spec)
	group.active, group.style = true, spec.style
	if group.filter ~= spec.filter then
		group.filter = spec.filter
		container:SetAuraGroupFilterString(group.key, spec.filter)
	end
	if group.stamp ~= spec.stamp then
		group.stamp = spec.stamp
		container:SetAuraGroupCandidateFilters(group.key, spec.lists)
	end
	if group.max ~= spec.style.max then
		group.max = spec.style.max
		container:SetAuraGroupMaxFrameCount(group.key, group.max)
	end
	container:SetAuraGroupLayout(group.key, GroupLayout(spec))
	container:SetAuraGroupSortMethod(group.key, spec.sortMethod, AuraContainerSortDirection.Normal)
end

local function BuildGroups(container)
	local wanted = {}
	for setIndex, set in ipairs(container._buiSets) do CollectSet(wanted, container, setIndex, set) end

	RetireGroups(container, wanted)
	for slot, spec in pairs(wanted) do
		local group = container._buiGroups[slot]
		if group then UpdateGroup(container, group, spec) else AddGroup(container, slot, spec) end
	end
	container._buiBuilt = true
end

-- _bui on everything, the frame is Blizzard's and has fields of its own
function Engine.NewContainer(parent, isDebuff, levelOffset)
	local container = CreateFrame('AuraContainer', nil, parent, 'CustomAuraContainerTemplate')
	container:SetFrameLevel(parent:GetFrameLevel() + (levelOffset or 10))
	container:SetSize(1, 1)
	container._buiIsDebuff = isDebuff
	container._buiGroups = {}
	container._buiButtons = {}
	container._buiStyleStamp = 1
	container._buiGeneration = 0
	container._buiGroupCount = 0
	return container
end

local function StyleSignature(sets)
	local parts = { Pixel.PixelSize(1) }
	for _, set in ipairs(sets) do
		local style = set[1]
		for _, key in ipairs(STYLE_KEYS) do table.insert(parts, tostring(style[key])) end
		table.insert(parts, ('%.2f,%.2f,%.2f,%.2f'):format(unpack(style.baseColor)))
	end
	return table.concat(parts, '|')
end

local function HasLiveButtons(container)
	for _, button in ipairs(container._buiButtons) do
		local parts = buttons[button]
		if parts.finished and parts.group.active then return true end
	end
	return false
end

-- at login containers get their groups one per frame, there can be a lot of them
local queue = {}
local inWorld = false

local BuildNext
BuildNext = BUI.Dispatcher.New(function()
	local container = table.remove(queue, 1)
	if not container then return end
	BuildGroups(container)
	if container._buiOnHatch then container._buiOnHatch() end
	if container._buiUnit then container:UpdateAllAuras() end
	if queue[1] then BuildNext() end
end)

local remakeLater = {}

-- old buttons can't be touched while auras are secret, new ones can. so all new groups,
-- but not in a fight
local function RemakeGroups(container)
	if InCombatLockdown() then
		remakeLater[container] = true
		return false
	end
	container._buiGeneration = container._buiGeneration + 1
	return true
end

local function Apply(container, forced)
	local sets = container._buiSets
	local signature = StyleSignature(sets)
	local remade = false
	if forced or signature ~= container._buiSignature then
		container._buiSignature = signature
		container._buiStyleStamp = container._buiStyleStamp + 1
		remade = HasLiveButtons(container) and Restricted() and RemakeGroups(container)
	end

	Engine.ApplyFlowLayout(container, sets[1][1])
	if container._buiBuilt or inWorld and not queue[1] then
		BuildGroups(container)
	elseif not tContains(queue, container) then
		table.insert(queue, container)
	end
	container._buiGUID = nil
	if remade and container._buiUnit then container:UpdateAllAuras() end
	for _, button in ipairs(container._buiButtons) do Restyle(button) end
end

-- each set is { style, rules, filter, spell lists, stamp for the lists, rules shown elsewhere }
function Engine.ConfigureSets(container, sets)
	container._buiSets = sets
	Apply(container)
end

function Engine.Configure(container, ...)
	Engine.ConfigureSets(container, { { ... } })
end

local function CatchUp()
	for container in pairs(remakeLater) do
		remakeLater[container] = nil
		Apply(container, true)
	end
	if AurasSecret() then return end
	for button in pairs(waiting) do Restyle(button) end
end

local function Unbind(container)
	container._buiUnit, container._buiGUID = nil, nil
	if container._buiEnabled == false then return end
	container._buiEnabled = false
	container:SetEnabled(false)
end

-- true when it reads the auras again
function Engine.BindUnit(container, unit)
	if not unit then return Unbind(container) end

	local changed = false
	if not container._buiEnabled then
		container._buiEnabled = true
		container:SetEnabled(true)
		changed = true
	end
	if container._buiUnit ~= unit then
		container._buiUnit = unit
		container:SetUnit(unit)
		changed = true
	end
	local guid = UnitGUID(unit)
	if Tools.IsSecretValue(guid) then guid = 'secret' end
	if container._buiGUID ~= guid then
		container._buiGUID = guid
		changed = true
	end
	if changed then container:UpdateAllAuras() end
	return changed
end

function Engine.RebindUnit(container, unit)
	if not Engine.BindUnit(container, unit) then container:UpdateAllAuras() end
end

-- a driver is one icon that shows up while you have one of the spells, or the unit you give it
function Engine.NewAuraDriver(parent, unit, filter)
	return { parent = parent, unit = unit or 'player', filter = filter or 'HELPFUL', count = 0, groups = {}, pieces = {} }
end

local function BindDriver(driver)
	if driver.bound then return end
	driver.bound = true
	driver.container:Show()
	Engine.BindUnit(driver.container, driver.unit)
	if driver.unit ~= 'target' then return end
	Events:Register('PLAYER_TARGET_CHANGED', driver, function() Engine.RebindUnit(driver.container, 'target') end)
end

local function HideDriver(driver)
	if not driver.bound then return end
	driver.bound = false
	driver.container:Hide()
	Engine.BindUnit(driver.container, nil)
	if driver.unit == 'target' then Events:Unregister('PLAYER_TARGET_CHANGED', driver) end
end

local function AddDriverGroup(driver, spells, layout)
	driver.count = driver.count + 1
	local group = { key = 'acd' .. driver.count, buttons = {} }
	driver.container:AddAuraGroup(group.key, driver.filter, {
		maxFrameCount = 1,
		initializeFrame = function(button)
			table.insert(group.buttons, button)
			button:SetSize(driver.width, driver.height)
			driver:Dress(button)
			button:SetMouseClickEnabled(false)
			button:SetMouseMotionEnabled(false)
		end,
		candidateFilters = { includeSpellIDs = spells },
		layout = layout,
	})
	driver.groups[spells] = group
	return group
end

local function UpdateDriverGroup(driver, group, layout)
	driver.container:SetAuraGroupLayout(group.key, layout)
	for _, button in ipairs(group.buttons) do
		button:SetSize(driver.width, driver.height)
		driver:Dress(button)
	end
end

local function StyleDriver(driver, spells, stamp, width, height)
	if not driver.container then
		driver.container = Engine.NewContainer(driver.parent, false, 2)
		driver.container:SetPoint('CENTER', driver.parent)
	end
	local container = driver.container
	local layout = { elementWidth = width, elementHeight = height, layoutIndex = 1 }
	local group = driver.groups[spells]
	driver.width, driver.height = width, height

	if driver.group and driver.group ~= group then
		container:SetAuraGroupMaxFrameCount(driver.group.key, 0)
		if group then container:SetAuraGroupMaxFrameCount(group.key, 1) end
	end
	if group then
		UpdateDriverGroup(driver, group, layout)
	else
		group = AddDriverGroup(driver, spells, layout)
	end
	driver.group, driver.stamp, driver.bound = group, stamp, false
	container:UpdateAllAuras()
end

local function SyncDriver(driver, Dress, wanted, spells, stamp, width, height, style)
	if not wanted then return HideDriver(driver) end
	driver.Dress, driver.style = Dress, style
	-- restyling has to wait for the secrets, a new one can be made any time
	if not driver.container or driver.stamp ~= stamp and not Restricted() then StyleDriver(driver, spells, stamp, width, height) end
	BindDriver(driver)
end

local function DressCooldown(driver, button)
	local cooldown = driver.pieces[button]
	if not cooldown then
		cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
		cooldown:SetAllPoints(button)
		driver.pieces[button] = cooldown
		button:SetDurationCooldown(cooldown)
	end
	driver.style(cooldown, button)
end

local function DressText(driver, button)
	local text = driver.pieces[button]
	if not text then
		text = button:CreateFontString(nil, 'OVERLAY')
		text:SetPoint('CENTER', button)
		driver.pieces[button] = text
	end
	driver.style(text, button)
	return text
end

local function CountFormatter(driver)
	driver.formatter = driver.formatter or C_StringUtil.CreateNumericRuleFormatter()
	driver.formatter:SetBreakpoints({ { threshold = 0, format = driver.countFormat } })
	return driver.formatter
end

local function DressStack(driver, button)
	local isNew = not driver.pieces[button]
	local formatter = CountFormatter(driver)
	local text = DressText(driver, button)
	if isNew then button:SetApplicationCount(text, { formatter = formatter }) end
end

-- the bar brings its own fill and number, the game keeps both up to date
local function DressBar(driver, button)
	local isNew = not driver.pieces[button]
	local bar = driver.pieces[button] or driver.newBar(button)
	driver.pieces[button] = bar
	driver.style(bar, button)
	if isNew then button:SetApplicationCount(bar.number, { formatter = CountFormatter(driver) }) end
	if bar.maxStacks == driver.maxStacks then return end
	bar.maxStacks = driver.maxStacks
	button:SetApplicationBar(bar.fill, { maxApplications = driver.maxStacks })
end

function Engine.SyncAuraCooldownDriver(driver, ...)
	SyncDriver(driver, DressCooldown, ...)
end

function Engine.SyncAuraTextDriver(driver, ...)
	SyncDriver(driver, DressText, ...)
end

function Engine.SyncAuraStackDriver(driver, wanted, spells, stamp, width, height, style, countFormat)
	driver.countFormat = countFormat
	SyncDriver(driver, DressStack, wanted, spells, stamp, width, height, style)
end

function Engine.SyncAuraBarDriver(driver, wanted, spells, stamp, width, height, style, newBar, maxStacks)
	driver.countFormat, driver.newBar, driver.maxStacks = '%d', newBar, maxStacks
	SyncDriver(driver, DressBar, wanted, spells, stamp, width, height, style)
end

-- something that's up while none of the units have the aura. auras can be secret, so we never ask:
-- a link is 1 wide until its unit has the aura, then it's SLIDE wide and pushes the callout out of the window
function Engine.NewMissingWindow(parent, spellID, filter)
	local window = CreateFrame('Frame', nil, parent)
	window:SetClipsChildren(true)
	window:EnableMouse(false)
	window._buiSkipMouseWalk = true
	window.spells, window.filter, window.links = { [spellID] = true }, filter, {}

	window.callout = CreateFrame('Frame', nil, window, 'DisableUntrustedLayoutScriptsTemplate')
	window.callout:SetFrameLevel(window:GetFrameLevel() + 5)
	window.callout:EnableMouse(false)
	return window
end

local function NewLink(window, index)
	local link = Engine.NewContainer(window, false, 1)
	link:SetFlowLayoutAnchorPoint('TOPLEFT')
	link:EnableMouse(false)
	-- the group goes first, Blizzard won't let it hang on another link without one
	link:AddAuraGroup('missing', window.filter, {
		maxFrameCount = 1,
		candidateFilters = { includeSpellIDs = window.spells },
		layout = { elementWidth = SLIDE, elementHeight = 1 },
		initializeFrame = function(button)
			button:SetAlpha(0)
			button:EnableMouse(false)
		end,
	})
	if index == 1 then
		link:SetPoint('TOPRIGHT', window, 'TOPLEFT', -LINK_GAP, 0)
	else
		link:SetPoint('TOPRIGHT', window.links[index - 1], 'TOPLEFT')
	end
	window.links[index] = link
	return link
end

local function DropLinks(window, first)
	for index = first, #window.links do
		window.links[index]:Hide()
		Engine.BindUnit(window.links[index], nil)
	end
end

function Engine.WatchMissing(window, units)
	for index, unit in ipairs(units) do
		local link = window.links[index] or NewLink(window, index)
		link:Show()
		Engine.RebindUnit(link, unit)
	end
	DropLinks(window, #units + 1)
	window.callout:ClearAllPoints()
	window.callout:SetPoint('TOPLEFT', window.links[#units], 'TOPLEFT', LINK_GAP + #units, 0)
end

-- the callout just stays put, for dragging it around
function Engine.StopMissing(window)
	DropLinks(window, 1)
	window.callout:ClearAllPoints()
	window.callout:SetPoint('TOPLEFT')
end

BUI.Events:Once('PLAYER_ENTERING_WORLD', 'AuraEngine.Hatch', function()
	inWorld = true
	if queue[1] then BuildNext() end
end)
BUI.Events:Register('PLAYER_REGEN_ENABLED', 'AuraEngine.RestyleDrain', function() BUI.Events:AfterCombatSettled(CatchUp, 'AuraEngine.RestyleDrain') end)
BUI.Events:Register('PLAYER_ENTERING_WORLD', 'AuraEngine.RestyleDrain', CatchUp)
BUI.Events:Register('MODIFIER_STATE_CHANGED', 'AuraEngine.Capture', OnModifier)
BUI.Events:Register('PLAYER_REGEN_DISABLED', 'AuraEngine.Capture', StopClicks)
Tools.OnAuraQueriesUnblocked(function()
	if letGoLater then StopClicks() end
end)
