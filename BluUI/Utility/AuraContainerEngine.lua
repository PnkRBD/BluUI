local _, BUI = ...

local Pixel = BUI.Pixel
local AR    = BUI.AuraRules

local pairs, ipairs = pairs, ipairs
local tsort, tconcat = table.sort, table.concat
local floor = math.floor

local CreateFrame      = CreateFrame
local UnitGUID         = UnitGUID
local UnitExists       = UnitExists
local UnitCanAssist    = UnitCanAssist
local UnitIsPlayerControlledOrGroupMember = UnitIsPlayerControlledOrGroupMember
local GetTime          = GetTime
local InCombatLockdown = InCombatLockdown
local IsShiftKeyDown   = IsShiftKeyDown
local IsSecret         = BUI.Tools.IsSecretValue
local CanAccess        = canaccessvalue

local WHITE8X8 = [[Interface\Buttons\WHITE8X8]]

local Engine = {}
BUI.AuraEngine = Engine

local DISPEL_TOKENS = { 'Magic', 'Curse', 'Disease', 'Poison', 'Bleed' }
local DISPEL_COLOR_KEY = {
	Magic   = 'dispel_magic',
	Curse   = 'dispel_curse',
	Disease = 'dispel_disease',
	Poison  = 'dispel_poison',
	Bleed   = 'dispel_bleed',
}
local DISPEL_DEFAULTS = {
	Magic   = { 0.20, 0.60, 1.00 },
	Curse   = { 0.60, 0.00, 1.00 },
	Disease = { 0.60, 0.40, 0.00 },
	Poison  = { 0.00, 0.60, 0.00 },
	Bleed   = { 1.00, 0.20, 0.20 },
}
Engine.DISPEL_DEFAULTS = DISPEL_DEFAULTS

function Engine.DispelColorRGB(token)
	local fallback = DISPEL_DEFAULTS[token]
	if not fallback then return 1, 1, 1 end
	local colors = BUI.GetDB().colors
	local color = colors and colors[DISPEL_COLOR_KEY[token]]
	if not color then return fallback[1], fallback[2], fallback[3] end
	return color.r, color.g, color.b
end

function Engine.DispelColorKey(token)
	return DISPEL_COLOR_KEY[token]
end

function Engine.DispelColor(token)
	local red, green, blue = Engine.DispelColorRGB(token)
	return CreateColor(red, green, blue, 1)
end

function Engine.BuildDispelCurve(zeroColor)
	local curve = C_CurveUtil.CreateColorCurve()
	curve:SetType(Enum.LuaCurveType.Step)
	curve:AddPoint(0,  zeroColor)
	curve:AddPoint(1,  Engine.DispelColor('Magic'))
	curve:AddPoint(2,  Engine.DispelColor('Curse'))
	curve:AddPoint(3,  Engine.DispelColor('Disease'))
	curve:AddPoint(4,  Engine.DispelColor('Poison'))
	curve:AddPoint(9,  Engine.DispelColor('Bleed'))
	curve:AddPoint(11, Engine.DispelColor('Bleed'))
	return curve, Engine.DispelPaletteStamp()
end

local paletteStamp, paletteSource
local paletteParts = {}

function Engine.InvalidateDispelPalette()
	paletteStamp = nil
end

function Engine.DispelPaletteStamp()
	local source = BUI.GetDB().colors
	if paletteStamp and source == paletteSource then return paletteStamp end
	for tokenIndex = 1, #DISPEL_TOKENS do
		local red, green, blue = Engine.DispelColorRGB(DISPEL_TOKENS[tokenIndex])
		paletteParts[tokenIndex] = floor(red * 255) .. ':' .. floor(green * 255) .. ':' .. floor(blue * 255)
	end
	paletteStamp, paletteSource = tconcat(paletteParts, '|'), source
	return paletteStamp
end

local borderCurve, borderStamp

function Engine.SyncDispelBorder(button, texture, lastStamp, showWithoutDispelType)
	local stamp = Engine.DispelPaletteStamp()
	if stamp == lastStamp then return lastStamp end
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

Engine.StackAnchors = {
	TOPLEFT      = { 'TOPLEFT', 1, -1 },
	TOP          = { 'TOP', 0, -1 },
	TOPRIGHT     = { 'TOPRIGHT', -1, -1 },
	LEFT         = { 'LEFT', 1, 0 },
	CENTER       = { 'CENTER', 0, 0 },
	RIGHT        = { 'RIGHT', -1, 0 },
	BOTTOMLEFT   = { 'BOTTOMLEFT', 1, 1 },
	BOTTOM       = { 'BOTTOM', 0, 1 },
	BOTTOMRIGHT  = { 'BOTTOMRIGHT', -1, 1 },
}

function Engine.GrowthToAnchor(growX, growY)
	local vertical = growY == 'UP' and 'BOTTOM' or 'TOP'
	local horizontal = growX == 'RIGHT' and 'LEFT' or 'RIGHT'
	return vertical .. horizontal
end

function Engine.SortedKeys(map)
	local keys = {}
	for key in pairs(map) do keys[#keys + 1] = key end
	tsort(keys)
	return tconcat(keys, ',')
end

local SORT_CHOICES = {
	{ key = 'default',    enumKey = 'Default',            label = 'Priority Order' },
	{ key = 'expiration', enumKey = 'Expiration',         label = 'Time Remaining' },
	{ key = 'applied',    enumKey = 'AuraInstanceIDOnly', label = 'Order Applied' },
	{ key = 'name',       enumKey = 'Name',               label = 'Spell Name' },
}

function Engine.ResolveSortMethod(key)
	for choiceIndex = 1, #SORT_CHOICES do
		local choice = SORT_CHOICES[choiceIndex]
		if choice.key == key then return AuraContainerSortMethod[choice.enumKey] end
	end
	return AuraContainerSortMethod.Default
end

function Engine.SortMethodItems()
	local items = {}
	for choiceIndex = 1, #SORT_CHOICES do
		local choice = SORT_CHOICES[choiceIndex]
		items[choiceIndex] = { value = choice.key, text = choice.label }
	end
	return items
end

function Engine.ApplyFlowLayout(container, style)
	local FlowDirection = AnchorUtil.FlowDirection
	container:SetFlowLayoutAnchorPoint(Engine.GrowthToAnchor(style.growX, style.growY))
	container:SetFlowLayoutGrowthDirection(
		style.growX == 'RIGHT' and FlowDirection.Right or FlowDirection.Left,
		style.growY == 'UP' and FlowDirection.Up or FlowDirection.Down)
	local padding = Pixel.Scale(style.padding or style.gap)
	container:SetFlowLayoutPadding(padding, padding, padding, padding)
	local lineSize = style.perRow * style.size + (style.perRow - 1) * style.gap + 0.4
	container:SetFlowLayoutMaximumLineSize(Pixel.Scale(lineSize))
end

local buttonData = setmetatable({}, { __mode = 'k' })
local restyleQueue = {}

local captureButtons = setmetatable({}, { __mode = 'k' })
local armedButton
local disarmPending = false

local function CaptureSpell(container, buttonInfo)
	local unit = container._buiUnit
	if not unit then return end
	if InCombatLockdown() or BUI.Tools.ShouldAurasBeSecret() or BUI.Tools.AuraQueriesBlocked() then return end
	local fileID = buttonInfo.icon and buttonInfo.icon:GetTexture()
	if type(fileID) ~= 'number' then return end
	local harmful = buttonInfo.group.harmful
	local polarity = harmful and 'HARMFUL' or 'HELPFUL'
	local filter = harmful and 'HARMFUL|INCLUDE_NAME_PLATE_ONLY' or 'HELPFUL'
	local auras = C_UnitAuras.GetUnitAuras(unit, filter, 40, 0, 0)
	if not auras then return end
	for auraIndex = 1, #auras do
		local aura = auras[auraIndex]
		local icon, spellID = aura.icon, aura.spellId
		if CanAccess(icon) and icon == fileID and CanAccess(spellID) and type(spellID) == 'number' then
			local scope = container._buiScope
			BUI.AuraBlacklist.UserAdd(scope, polarity, spellID)
			BUI.AuraBlacklist.RefreshConsumers(scope)
			local name = C_Spell.GetSpellName(spellID)
			print(BUI.C.CHAT_PREFIX .. ('Blacklisted %s.'):format(name or ('spell ' .. spellID)))
			return
		end
	end
end

local function OnButtonMouseDown(button, mouseButton)
	if mouseButton ~= 'RightButton' or not IsShiftKeyDown() then return end
	local container = captureButtons[button]
	local buttonInfo = buttonData[button]
	if container and buttonInfo then CaptureSpell(container, buttonInfo) end
end

local function DisarmCapture()
	if not armedButton then return end
	if BUI.Tools.ShouldAurasBeSecret() then
		disarmPending = true
		return
	end
	armedButton:SetMouseClickEnabled(false)
	armedButton = nil
	disarmPending = false
end

local function ArmCapture()
	if InCombatLockdown() or BUI.Tools.ShouldAurasBeSecret() then return end
	local pointed
	for button in pairs(captureButtons) do
		if button:IsVisible() and button:IsMouseOver() then
			pointed = button
			break
		end
	end
	if pointed == armedButton then return end
	DisarmCapture()
	if pointed then
		pointed:SetMouseClickEnabled(true)
		armedButton = pointed
	end
end

local function OnModifierChanged(key, down)
	if key ~= 'LSHIFT' and key ~= 'RSHIFT' then return end
	if down == 1 then ArmCapture() else DisarmCapture() end
end

local function FinishPendingDisarm()
	if disarmPending then DisarmCapture() end
end

local function ApplyCooldownText(cooldown, style)
	local region = BUI.Tools.CooldownFontString(cooldown)
	if not region then return end
	Pixel.ApplyFont(region, style.cdSize, style.font, style.fontFlags)
	BUI.Tools.PlaceCooldownText(region, cooldown, style.cdPos, style.cdOffsetX, style.cdOffsetY, style.cdSize)
end

local function ApplyMouse(button, buttonInfo, style)
	buttonInfo.mousePending = nil
	button:SetMouseMotionEnabled(style.showTooltips and true or false)
	button:SetPropagateMouseMotion(true)
end

local function RestyleButton(container, button, buttonInfo, style)
	local size = Pixel.Scale(style.size)
	button:SetSize(size, size)

	local edge = Pixel.PixelSize(1)
	buttonInfo.icon:ClearAllPoints()
	buttonInfo.icon:SetPoint('TOPLEFT', edge, -edge)
	buttonInfo.icon:SetPoint('BOTTOMRIGHT', -edge, edge)

	buttonInfo.base:SetVertexColor(unpack(style.baseColor))
	if buttonInfo.dispelStamp then
		buttonInfo.dispelStamp = Engine.SyncDispelBorder(button, buttonInfo.dispel, buttonInfo.dispelStamp)
	end

	if style.showStack == false then
		buttonInfo.count:Hide()
	else
		Pixel.ApplyFont(buttonInfo.count, style.stackSize, style.font, style.fontFlags)
		local posData = Engine.StackAnchors[style.stackPos] or Engine.StackAnchors.BOTTOMRIGHT
		buttonInfo.count:ClearAllPoints()
		buttonInfo.count:SetPoint(posData[1], button, posData[1], posData[2] + style.stackOffsetX, posData[3] + style.stackOffsetY)
		buttonInfo.count:Show()
	end

	buttonInfo.cooldown:SetReverse(style.reverseSwipe and true or false)
	buttonInfo.cooldown:SetHideCountdownNumbers(style.showCd == false)
	buttonInfo.cooldown:SetCountdownMillisecondsThreshold(style.decimals)
	if style.showCd ~= false then
		ApplyCooldownText(buttonInfo.cooldown, style)
	end

	if InCombatLockdown() then
		buttonInfo.mousePending = true
		restyleQueue[button] = container
		return
	end
	ApplyMouse(button, buttonInfo, style)
end

local function Retired(buttonInfo)
	local group = buttonInfo.group
	return group ~= nil and not group.active
end

local function AttemptRestyle(container, button)
	local buttonInfo = buttonData[button]
	if not buttonInfo then return end
	local style = buttonInfo.group.style
	if Retired(buttonInfo) then
		restyleQueue[button] = nil
		return
	end
	if buttonInfo.stamp == container._buiStyleStamp and not buttonInfo.mousePending then return end

	if buttonInfo.created and BUI.Tools.ShouldAurasBeSecret() then
		restyleQueue[button] = container
		return
	end

	if buttonInfo.stamp == container._buiStyleStamp then
		if InCombatLockdown() then
			restyleQueue[button] = container
		else
			ApplyMouse(button, buttonInfo, style)
			restyleQueue[button] = nil
		end
		return
	end

	RestyleButton(container, button, buttonInfo, style)
	buttonInfo.stamp = container._buiStyleStamp
	restyleQueue[button] = buttonInfo.mousePending and container or nil
end

function Engine.RepaintDispelBorders()
	Engine.InvalidateDispelPalette()
	for button, container in pairs(captureButtons) do
		local buttonInfo = buttonData[button]
		if buttonInfo.dispelStamp then
			buttonInfo.stamp = nil
			AttemptRestyle(container, button)
		end
	end
end

local recreateQueue = {}
local ConfigureContainer

local function DrainRestyleQueue()
	for container in pairs(recreateQueue) do
		recreateQueue[container] = nil
		local args = container._buiLastConfig
		if args then ConfigureContainer(container, args, true) end
	end
	if BUI.Tools.ShouldAurasBeSecret() then return end
	for button, container in pairs(restyleQueue) do
		AttemptRestyle(container, button)
	end
end

local function MakeInitializer(container, groupInfo)
	return function(button)
		local buttonInfo = { group = groupInfo }
		buttonData[button] = buttonInfo
		container._buiButtons[#container._buiButtons + 1] = button

		local base = button:CreateTexture(nil, 'BACKGROUND', nil, 0)
		base:SetAllPoints()
		base:SetTexture(WHITE8X8)
		buttonInfo.base = base

		local dispel = button:CreateTexture(nil, 'BACKGROUND', nil, 1)
		dispel:SetAllPoints()
		dispel:SetTexture(WHITE8X8)
		dispel:Hide()
		buttonInfo.dispel = dispel

		local icon = button:CreateTexture(nil, 'ARTWORK')
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local edge = Pixel.PixelSize(1)
		icon:SetPoint('TOPLEFT', edge, -edge)
		icon:SetPoint('BOTTOMRIGHT', -edge, edge)
		buttonInfo.icon = icon

		local cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
		cooldown:SetAllPoints()
		cooldown:SetDrawEdge(false)
		cooldown:SetCountdownAbbrevThreshold(20)
		buttonInfo.cooldown = cooldown

		local countHost = CreateFrame('Frame', nil, button)
		countHost:SetAllPoints()
		countHost:SetFrameLevel(cooldown:GetFrameLevel() + 1)
		countHost:EnableMouse(false)
		local count = countHost:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
		buttonInfo.count = count

		xpcall(AttemptRestyle, geterrorhandler(), container, button)

		button:SetIcon(icon)
		button:SetDurationCooldown(cooldown)
		button:SetApplicationCount(count, {})

		if groupInfo.style.showDispelType then
			buttonInfo.dispelStamp = Engine.SyncDispelBorder(button, dispel)
		end

		captureButtons[button] = container
		button:HookScript('OnMouseDown', OnButtonMouseDown)
		button:SetMouseClickEnabled(false)

		buttonInfo.created = true
	end
end

local scratchWanted = {}

local NAMEPLATE_ONLY_TOKEN = 'INCLUDE_NAME_PLATE_ONLY'

local function HasFilterToken(filter, token)
	return ('|' .. filter .. '|'):find('|' .. token .. '|', 1, true) ~= nil
end

local SET_LAYOUT_STRIDE = 100

local function IdentityFiltersApply(unit, harmful)
	if not unit or not UnitExists(unit) then return false end
	if not harmful then
		local member = UnitIsPlayerControlledOrGroupMember(unit)
		if CanAccess(member) and member then return true end
	end
	local canAssist = UnitCanAssist('player', unit, true, true)
	if not CanAccess(canAssist) then return false end
	if harmful then return not canAssist end
	return canAssist and true or false
end

local function SyncGatedGroups(container)
	local unit = container._buiUnit
	for _, info in pairs(container._buiGroups) do
		if info.active and info.gated then
			local max = IdentityFiltersApply(unit, info.harmful) and info.style.max or 0
			if info.max ~= max then
				info.max = max
				container:SetAuraGroupMaxFrameCount(info.key, max)
			end
		end
	end
end

local NON_CONDITION_TOKENS = { HARMFUL = true, HELPFUL = true, [NAMEPLATE_ONLY_TOKEN] = true }

local ruleClaims = {}

local function RuleClaim(rule)
	local claim = ruleClaims[rule]
	if claim then return claim end
	claim = {}
	for token in (rule.engineFilter or ''):gmatch('[^|]+') do
		local negated = token:sub(1, 1) == '!'
		local name = negated and token:sub(2) or token
		if not NON_CONDITION_TOKENS[name] then claim[#claim + 1] = { token = name, negated = negated } end
	end
	for flag, value in pairs(rule.engineCandidates or {}) do
		if type(value) == 'boolean' then claim[#claim + 1] = { flag = flag, value = value } end
	end
	ruleClaims[rule] = claim
	return claim
end

local function ConditionState(entry, condition)
	if condition.token then
		if HasFilterToken(entry.filter, condition.token) then return not condition.negated end
		if HasFilterToken(entry.filter, '!' .. condition.token) then return condition.negated end
		return nil
	end
	local value = entry.cand and entry.cand[condition.flag]
	if value == nil then return nil end
	return value == condition.value
end

local function WithCondition(entry, condition, holds)
	if condition.token then
		local present = holds ~= condition.negated
		return { filter = entry.filter .. (present and '|' or '|!') .. condition.token, cand = entry.cand, sig = entry.sig }
	end
	local cand = {}
	for key, value in pairs(entry.cand or {}) do cand[key] = value end
	local value = condition.value == holds
	cand[condition.flag] = value
	return { filter = entry.filter, cand = cand, sig = entry.sig .. (value and '+' or '-') .. condition.flag }
end

local function ExcludeClaim(entries, claim)
	local kept = {}
	for entryIndex = 1, #entries do
		local entry = entries[entryIndex]
		local outside = false
		for conditionIndex = 1, #claim do
			if ConditionState(entry, claim[conditionIndex]) == false then
				outside = true
				break
			end
		end
		if outside then
			kept[#kept + 1] = entry
		else
			for conditionIndex = 1, #claim do
				local condition = claim[conditionIndex]
				if ConditionState(entry, condition) == nil then
					kept[#kept + 1] = WithCondition(entry, condition, false)
					entry = WithCondition(entry, condition, true)
				end
			end
		end
	end
	return kept
end

local function OwnSplit(cand, mine)
	local split = {}
	for key, value in pairs(cand) do
		if key ~= 'ownExcludeSpellIDs' then split[key] = value end
	end
	if not mine then return split end
	local exclude = {}
	for spellID in pairs(cand.excludeSpellIDs or {}) do exclude[spellID] = true end
	for spellID in pairs(cand.ownExcludeSpellIDs) do exclude[spellID] = true end
	split.excludeSpellIDs = exclude
	return split
end

local function SplitPinFilter(baseFilter, candidates)
	if not (candidates and candidates.pinMineOnly) then return baseFilter, candidates end
	local rest = {}
	for key, value in pairs(candidates) do
		if key ~= 'pinMineOnly' then rest[key] = value end
	end
	return baseFilter .. '|PLAYER', rest
end

local function CollectRuleGroups(wanted, container, setIndex, style, rules, baseFilter, candidates, candidateFingerprint, excludeRules)
	local harmful = HasFilterToken(baseFilter, 'HARMFUL')
	local slotPrefix = harmful and 'D' or 'B'
	local slotSuffix = container._buiGeneration > 0 and ('@' .. container._buiGeneration) or ''
	local layoutBase = (setIndex - 1) * SET_LAYOUT_STRIDE
	local candidateSig = candidateFingerprint or ''
	local position = 0
	local claims = {}
	local sortMethod

	local function Want(filter, cand, candSig, gated)
		local layoutIndex = layoutBase + position
		position = position + 1
		wanted[slotPrefix .. layoutIndex .. slotSuffix] = { index = layoutIndex, filter = filter, cand = cand, candSig = candSig, gated = gated, style = style, harmful = harmful, sortMethod = sortMethod }
	end

	local function WantUnclaimed(entry, claimList, gated)
		local entries = { entry }
		for claimIndex = 1, #claimList do entries = ExcludeClaim(entries, claimList[claimIndex]) end
		for entryIndex = 1, #entries do
			local kept = entries[entryIndex]
			local cand, filter = kept.cand, kept.filter
			if not (cand and cand.ownExcludeSpellIDs) then
				Want(filter, cand, kept.sig, gated)
			elseif HasFilterToken(filter, '!PLAYER') then
				Want(filter, OwnSplit(cand, false), kept.sig, gated)
			elseif HasFilterToken(filter, 'PLAYER') then
				Want(filter, OwnSplit(cand, true), kept.sig .. '+own', gated)
			else
				Want(filter .. '|PLAYER', OwnSplit(cand, true), kept.sig .. '+own', gated)
				Want(filter .. '|!PLAYER', OwnSplit(cand, false), kept.sig, gated)
			end
		end
	end

	local pinFilter
	pinFilter, candidates = SplitPinFilter(baseFilter, candidates)
	local pinIDs = candidates and candidates.pinSpellIDs
	if pinIDs then
		Want(pinFilter, { includeSpellIDs = pinIDs }, 'pin/' .. candidateSig, true)
		local rest = {}
		for key, value in pairs(candidates) do
			if key ~= 'pinSpellIDs' then rest[key] = value end
		end
		candidates = next(rest) and rest or nil
	end

	local excludeHidden = excludeRules and excludeRules.hidden
	for ruleIndex = 1, excludeRules and #excludeRules or 0 do
		local id = excludeRules[ruleIndex]
		local rule = AR.BY_ID[id]
		local claim = rule and not rule.sortFirst and not (excludeHidden and excludeHidden[id]) and RuleClaim(rule)
		if claim and #claim > 0 then claims[#claims + 1] = claim end
	end

	if candidates and candidates.includeSpellIDs then
		WantUnclaimed({ filter = pinFilter, cand = candidates, sig = 'only/' .. candidateSig }, claims, true)
		return
	end

	local maxDuration = style.maxDuration
	if maxDuration and maxDuration > 0 then
		local capped = {}
		for key, value in pairs(candidates or {}) do capped[key] = value end
		capped.maxDuration = maxDuration
		candidates = capped
		candidateSig = candidateSig .. '+max' .. maxDuration
	end

	local keepNameplateOnly = HasFilterToken(baseFilter, NAMEPLATE_ONLY_TOKEN)

	local function RuleEntry(rule)
		local filter = rule.engineFilter or baseFilter
		if keepNameplateOnly and not HasFilterToken(filter, NAMEPLATE_ONLY_TOKEN) then
			filter = filter .. '|' .. NAMEPLATE_ONLY_TOKEN
		end
		local cand = candidates
		if rule.engineCandidates then
			cand = {}
			for key, value in pairs(candidates or {}) do cand[key] = value end
			for key, value in pairs(rule.engineCandidates) do cand[key] = value end
		end
		return { filter = filter, cand = cand, sig = rule.id .. '/' .. candidateSig }
	end

	local function ClaimsAround(ruleIndex)
		local around = {}
		for claimIndex = 1, #claims do around[claimIndex] = claims[claimIndex] end
		for laterIndex = ruleIndex + 1, #rules do
			local later = AR.BY_ID[rules[laterIndex]]
			if later and not later.sortFirst then around[#around + 1] = RuleClaim(later) end
		end
		return around
	end

	local hidden = rules.hidden
	for ruleIndex = 1, #rules do
		local id = rules[ruleIndex]
		local rule = AR.BY_ID[id]
		local off = hidden and hidden[id]
		if rule and rule.sortFirst then
			if not off then
				WantUnclaimed(RuleEntry(rule), ClaimsAround(ruleIndex))
				sortMethod = AuraContainerSortMethod[rule.sortFirst]
			end
		elseif rule then
			if not off then WantUnclaimed(RuleEntry(rule), claims) end
			claims[#claims + 1] = RuleClaim(rule)
		end
	end
end

local function EnsureRuleGroups(container, sets)
	local wanted = scratchWanted
	wipe(wanted)
	for setIndex, args in ipairs(sets) do
		CollectRuleGroups(wanted, container, setIndex, unpack(args, 1, 6))
	end

	for slot, info in pairs(container._buiGroups) do
		if not wanted[slot] and info.active then
			info.active = false
			info.max = 0
			container:SetAuraGroupMaxFrameCount(info.key, 0)
		end
	end

	local sortDirection = AuraContainerSortDirection.Normal

	for slot, spec in pairs(wanted) do
		local style = spec.style
		local max = spec.gated and 0 or style.max
		local layout = {
			elementWidth = style.size, elementHeight = style.size,
			elementSpacing = style.gap, lineSpacing = style.rowGap or style.gap,
			layoutIndex = spec.index,
		}
		local info = container._buiGroups[slot]
		if info then
			info.active = true
			info.style = style
			info.gated = spec.gated
			if info.filter ~= spec.filter then
				info.filter = spec.filter
				container:SetAuraGroupFilterString(info.key, spec.filter)
			end
			if info.candSig ~= spec.candSig then
				info.candSig = spec.candSig
				container:SetAuraGroupCandidateFilters(info.key, spec.cand)
			end
			if not spec.gated and info.max ~= max then
				info.max = max
				container:SetAuraGroupMaxFrameCount(info.key, max)
			end
			container:SetAuraGroupLayout(info.key, layout)
			container:SetAuraGroupSortMethod(info.key, spec.sortMethod or style.sortMethod, sortDirection)
		else
			container._buiGroupSeq = container._buiGroupSeq + 1
			info = {
				key = 'bui' .. container._buiGroupSeq, active = true, max = max, style = style,
				harmful = spec.harmful, gated = spec.gated, filter = spec.filter, candSig = spec.candSig,
			}
			container:AddAuraGroup(info.key, spec.filter, {
				maxFrameCount = max,
				initializeFrame = MakeInitializer(container, info),
				candidateFilters = spec.cand,
				layout = layout,
				sortMethod = spec.sortMethod or style.sortMethod,
				sortDirection = sortDirection,
			})
			container._buiGroups[slot] = info
		end
	end

	SyncGatedGroups(container)
end

local liveContainers = setmetatable({}, { __mode = 'k' })

function Engine.NewContainer(parent, isDebuff, levelOffset)
	local container = CreateFrame('AuraContainer', nil, parent, 'CustomAuraContainerTemplate')
	container:SetFrameLevel(parent:GetFrameLevel() + (levelOffset or 10))
	container:SetSize(1, 1)
	container._buiAuraContainer = true
	container._buiIsDebuff = isDebuff
	container._buiGroups = {}
	container._buiButtons = {}
	container._buiStyleStamp = 1
	container._buiGeneration = 0
	container._buiGroupSeq = 0
	liveContainers[container] = true
	return container
end

function Engine.CountAuraGroups()
	local containers, shown, groups, slots = 0, 0, 0, 0
	for container in pairs(liveContainers) do
		containers = containers + 1
		if container:IsVisible() then
			shown = shown + 1
			for _, info in pairs(container._buiGroups) do
				if info.active then
					groups = groups + 1
					slots = slots + (info.max or 0)
				end
			end
		end
	end
	return containers, shown, groups, slots
end

function Engine.NewAuraDriver(parent)
	return { parent = parent, seq = 0, groupsBySet = {} }
end

local function SyncButtonDriver(driver, wanted, spellSet, stamp, width, height, init, style)
	if not wanted then
		if driver.container then
			driver.container:Hide()
			Engine.BindUnit(driver.container, nil)
			driver.bound = false
		end
		return
	end
	driver.init, driver.style = init, style
	if not driver.container or driver.stamp ~= stamp then
		if BUI.Tools.ShouldAurasBeSecret() or BUI.Tools.AuraQueriesBlocked() then
			if driver.container and not driver.bound then
				driver.container:Show()
				Engine.BindUnit(driver.container, 'player')
				driver.bound = true
			end
			return
		end
		if not driver.container then
			driver.container = Engine.NewContainer(driver.parent, false, 2)
			driver.container:SetPoint('CENTER', driver.parent, 'CENTER')
		end
		local container = driver.container
		driver.w, driver.h = width, height
		local layout = { elementWidth = width, elementHeight = height, layoutIndex = 1 }
		local entry
		if driver.spellSet == spellSet then
			entry = driver.entry
		else
			if driver.group then container:SetAuraGroupMaxFrameCount(driver.group, 0) end
			entry = driver.groupsBySet[spellSet]
			if entry then container:SetAuraGroupMaxFrameCount(entry.key, 1) end
		end
		if entry then
			container:SetAuraGroupLayout(entry.key, layout)
			for buttonIndex = 1, #entry.buttons do
				local button = entry.buttons[buttonIndex]
				button:SetSize(width, height)
				init(driver, button)
			end
		else
			driver.seq = driver.seq + 1
			local key = 'acd' .. driver.seq
			local buttons = {}
			entry = { key = key, buttons = buttons }
			container:AddAuraGroup(key, 'HELPFUL', {
				maxFrameCount = 1,
				initializeFrame = function(button)
					buttons[#buttons + 1] = button
					button:SetSize(driver.w, driver.h)
					driver.init(driver, button)
					button:SetMouseClickEnabled(false)
					button:SetMouseMotionEnabled(false)
				end,
				candidateFilters = { includeSpellIDs = spellSet },
				layout = layout,
			})
			driver.groupsBySet[spellSet] = entry
		end
		driver.entry = entry
		driver.group = entry.key
		driver.spellSet = spellSet
		driver.stamp = stamp
		driver.bound = false
		container:UpdateAllAuras()
	end
	if not driver.bound then
		driver.container:Show()
		Engine.BindUnit(driver.container, 'player')
		driver.bound = true
	end
end

local function InitCooldownButton(driver, button)
	local cooldown = button._buiDriverCd
	if not cooldown then
		cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
		cooldown:SetAllPoints(button)
		button._buiDriverCd = cooldown
		button:SetDurationCooldown(cooldown)
	end
	driver.style(cooldown, button)
end

local function InitTextButton(driver, button)
	local text = button._buiDriverText
	if not text then
		text = button:CreateFontString(nil, 'OVERLAY')
		text:SetPoint('CENTER', button, 'CENTER', 0, 0)
		button._buiDriverText = text
	end
	driver.style(text, button)
end

local function InitStackButton(driver, button)
	local text = button._buiDriverText
	if text then
		driver.style(text, button)
		return
	end
	text = button:CreateFontString(nil, 'OVERLAY')
	text:SetPoint('CENTER', button, 'CENTER', 0, 0)
	button._buiDriverText = text
	driver.style(text, button)
	button:SetApplicationCount(text, {})
end

function Engine.SyncAuraCooldownDriver(driver, wanted, spellSet, stamp, width, height, styleCooldown)
	SyncButtonDriver(driver, wanted, spellSet, stamp, width, height, InitCooldownButton, styleCooldown)
end

function Engine.SyncAuraTextDriver(driver, wanted, spellSet, stamp, width, height, styleText)
	SyncButtonDriver(driver, wanted, spellSet, stamp, width, height, InitTextButton, styleText)
end

function Engine.SyncAuraStackDriver(driver, wanted, spellSet, stamp, width, height, styleText)
	SyncButtonDriver(driver, wanted, spellSet, stamp, width, height, InitStackButton, styleText)
end

local STYLE_SIGNATURE_KEYS = {
	'size', 'gap', 'rowGap', 'perRow', 'max', 'growX', 'growY', 'sortMethod', 'showDispelType', 'showStack',
	'stackSize', 'stackPos', 'showCd', 'cdSize', 'reverseSwipe', 'showTooltips', 'font', 'fontFlags', 'decimals',
	'stackOffsetX', 'stackOffsetY', 'cdPos', 'cdOffsetX', 'cdOffsetY',
}

local signatureParts = {}
local function StyleSignature(style)
	wipe(signatureParts)
	for index = 1, #STYLE_SIGNATURE_KEYS do
		signatureParts[index] = tostring(style[STYLE_SIGNATURE_KEYS[index]])
	end
	local baseColor = style.baseColor
	signatureParts[#signatureParts + 1] = ('%.2f,%.2f,%.2f,%.2f'):format(baseColor[1], baseColor[2], baseColor[3], baseColor[4])
	signatureParts[#signatureParts + 1] = Pixel.PixelSize(1)
	return tconcat(signatureParts, '|')
end

local function RestyleRestricted()
	return BUI.Tools.ShouldAurasBeSecret() or BUI.Tools.AuraQueriesBlocked()
end

local function HasLiveButtons(container)
	local buttons = container._buiButtons
	for index = 1, #buttons do
		local buttonInfo = buttonData[buttons[index]]
		if buttonInfo and buttonInfo.created and not Retired(buttonInfo) then return true end
	end
	return false
end

local nest = {}
local worldReady = false

local HatchNext
HatchNext = BUI.Dispatcher.New(function()
	local container = table.remove(nest, 1)
	if not container then return end
	EnsureRuleGroups(container, container._buiLastConfig)
	container._buiHatched = true
	if container._buiOnHatch then container._buiOnHatch() end
	if container._buiUnit then container:UpdateAllAuras() end
	if nest[1] then HatchNext() end
end)

BUI.Events:Once('PLAYER_ENTERING_WORLD', 'AuraEngine.Hatch', function()
	worldReady = true
	if nest[1] then HatchNext() end
end)

local function SetsSignature(sets)
	local parts = {}
	for index, args in ipairs(sets) do parts[index] = StyleSignature(args[1]) end
	return tconcat(parts, '||')
end

ConfigureContainer = function(container, sets, forced)
	container._buiLastConfig = sets
	local signature = SetsSignature(sets)
	local styleChanged = forced or signature ~= container._buiStyleSig
	container._buiStyleSig = signature
	if styleChanged then container._buiStyleStamp = container._buiStyleStamp + 1 end

	local regenerated = false
	if styleChanged and HasLiveButtons(container) and RestyleRestricted() then
		if InCombatLockdown() then
			recreateQueue[container] = true
		else
			container._buiGeneration = container._buiGeneration + 1
			regenerated = true
		end
	end

	Engine.ApplyFlowLayout(container, sets[1][1])
	if container._buiHatched or (worldReady and not nest[1]) then
		EnsureRuleGroups(container, sets)
		container._buiHatched = true
	elseif not container._buiNested then
		container._buiNested = true
		nest[#nest + 1] = container
	end
	container._buiGUID = nil
	if regenerated and container._buiUnit then container:UpdateAllAuras() end

	for _, button in ipairs(container._buiButtons) do
		AttemptRestyle(container, button)
	end
end

function Engine.Configure(container, style, rules, baseFilter, candidates, candidateFingerprint, excludeRules)
	ConfigureContainer(container, { { style, rules, baseFilter, candidates, candidateFingerprint, excludeRules } }, false)
end

function Engine.ConfigureSets(container, sets)
	ConfigureContainer(container, sets, false)
end

function Engine.BindUnit(container, unit)
	if not unit then
		container._buiUnit = nil
		container._buiGUID = nil
		if container._buiEnabled ~= false then
			container._buiEnabled = false
			container:SetEnabled(false)
		end
		return
	end
	local changed = false
	if container._buiEnabled ~= true then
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
	if guid ~= nil and IsSecret(guid) then
		if container._buiGUID ~= 'secret' then changed = true end
		container._buiGUID = 'secret'
	else
		if guid ~= container._buiGUID then changed = true end
		container._buiGUID = guid
	end
	SyncGatedGroups(container)
	if changed then container:UpdateAllAuras() end
	return changed
end

function Engine.RebindUnit(container, unit)
	local now = GetTime()
	if container._buiRebindTime == now then return end
	container._buiRebindTime = now
	Engine.BindUnit(container, nil)
	Engine.BindUnit(container, unit)
	if container:IsShown() then
		container:Hide()
		container:Show()
	end
end

BUI.Events:Register('PLAYER_REGEN_ENABLED', 'AuraEngine.RestyleDrain', function() BUI.Events:AfterCombatSettled(DrainRestyleQueue, 'AuraEngine.RestyleDrain') end)
BUI.Events:Register('PLAYER_ENTERING_WORLD', 'AuraEngine.RestyleDrain', DrainRestyleQueue)
BUI.Events:Register('MODIFIER_STATE_CHANGED', 'AuraEngine.Capture', OnModifierChanged)
BUI.Events:Register('PLAYER_REGEN_DISABLED', 'AuraEngine.Capture', DisarmCapture)
BUI.Tools.OnAuraQueriesUnblocked(FinishPendingDisarm)
