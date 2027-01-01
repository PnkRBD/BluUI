local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local UnitFrames = BUI.UnitFrames
local Engine = BUI.AuraEngine
local Scale = BUI.Pixel.Scale

local CYCLE_SECONDS = 1.5
local CYCLE = { 'Magic', 'Curse', 'Disease', 'Poison', 'Bleed', 'Enrage' }
local ANY_TYPE = { Magic = true, Curse = true, Disease = true, Poison = true, Bleed = true }
local TRANSPARENT = CreateColor(0, 0, 0, 0)

local TINT = { showWhenHarmful = true, style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset }
local BADGE = { showWhenHarmful = true, style = Enum.CustomAuraButtonDispelTypeTextureStyle.Icon }

function GroupFrames.DispelLook(settings)
	local border = settings.dispelBorder
	if not border.matchPlayer then return border.tintBar, border.tintStyle end
	local player = UnitFrames.GetUnitSettings('player')
	return player.debuffHighlightBar, player.debuffHighlightStyle
end

function GroupFrames.DispelHighlightWanted(settings)
	return GroupFrames.DispelLook(settings) or settings.dispelBorder.showBadge
end

local function BuildKit(host)
	local kit = {
		fill = host:CreateTexture(nil, 'OVERLAY', nil, 1),
		fade = host:CreateTexture(nil, 'OVERLAY', nil, 1),
		badge = host:CreateTexture(nil, 'OVERLAY', nil, 7),
	}
	kit.badge:SetTexture('Interface\\Buttons\\WHITE8X8')
	return kit
end

local curve, curveStamp

local function DispelCurve()
	if curveStamp ~= Engine.DispelPaletteStamp() then curve, curveStamp = Engine.BuildDispelCurve(TRANSPARENT) end
	return curve
end

-- Blizzard colors these three for us, the type is secret in combat
local function RegisterTextures(kit, wantTint, wantBadge, badge)
	TINT.customDispelColorCurve = DispelCurve()
	local signature = table.concat({ tostring(wantTint), tostring(wantBadge), badge.size, badge.anchor, badge.offsetX, badge.offsetY, curveStamp }, '#')
	if kit.signature == signature then return end

	local button = kit.button
	if kit.signature then button:ClearDispelTypeTextures() end
	kit.signature = signature
	if wantTint then
		button:AddDispelTypeTexture(kit.fill, TINT)
		button:AddDispelTypeTexture(kit.fade, TINT)
	else
		kit.fill:Hide()
		kit.fade:Hide()
	end
	if wantBadge then
		button:AddDispelTypeTexture(kit.badge, BADGE)
	else
		kit.badge:Hide()
	end
end

local function StyleKit(frame, kit)
	local settings = GroupFrames.SettingsForFrame(frame)
	local absorb, healAbsorb, badge = settings.absorb, settings.healAbsorb, settings.dispelBadge
	local wantTint, style = GroupFrames.DispelLook(settings)
	local wantBadge = settings.dispelBorder.showBadge

	local alpha = (kit.button or wantTint) and UnitFrames.GetSettings().dispelOpacity / 100 or 0
	local overlapping = UnitFrames.OverlappingAbsorb(frame, absorb.enabled, absorb.direction, healAbsorb.enabled, healAbsorb.direction)
	UnitFrames.AnchorDispelFill(kit, frame, style, overlapping, alpha, UnitFrames.FillDirection(settings.fillDirection))

	local size = Scale(badge.size)
	kit.badge:SetSize(size, size)
	kit.badge:ClearAllPoints()
	kit.badge:SetPoint(badge.anchor, frame.Health, badge.anchor, Scale(badge.offsetX), Scale(badge.offsetY))
	if kit.button then
		RegisterTextures(kit, wantTint, wantBadge, badge)
	else
		kit.badge:SetAlpha(wantBadge and 1 or 0)
	end
end

local restylePending = {}

function GroupFrames.RestyleDispelHighlight(frame)
	if not frame.dispelKits then return end
	if BUI.Tools.ShouldAurasBeSecret() then
		restylePending[frame] = true
		return
	end
	restylePending[frame] = nil
	for _, kit in ipairs(frame.dispelKits) do StyleKit(frame, kit) end
end

BUI.Tools.OnAuraQueriesUnblocked(function()
	for frame in pairs(restylePending) do GroupFrames.RestyleDispelHighlight(frame) end
end)

local lastBlacklist, excluded
local excludedKey = ''

-- built-in blacklisted debuffs still light up when you can dispel them
local function ExcludedSpells()
	local blacklist = BUI.AuraBlacklist.GroupSet('HARMFUL')
	if lastBlacklist == blacklist then return end
	lastBlacklist = blacklist

	local builtIn = BUI.AuraBlacklist.Curated('HARMFUL')
	excluded = {}
	for spellID in pairs(blacklist) do
		-- the rest the game won't hide on a friend anyway, see the aura rows
		if not builtIn[spellID] and BUI.AuraBlacklist.HidesOnFriendly(spellID, 'HARMFUL') then excluded[spellID] = true end
	end
	excludedKey = Engine.SortedKeys(excluded)
	if excludedKey == '' then excluded = nil end
end

local function SetGroupActive(container, group, active)
	if group.active == active then return end
	group.active = active
	container:SetAuraGroupMaxFrameCount(group.key, active and 1 or 0)
end

local function InitializeButton(frame, button)
	local kit = BuildKit(button)
	kit.button = button
	frame.dispelKits = frame.dispelKits or {}
	table.insert(frame.dispelKits, kit)
	StyleKit(frame, kit)
	button:SetMouseClickEnabled(false)
	button:SetMouseMotionEnabled(false)
end

-- a group can't change its filter or go away, so old ones are parked at 0
local function EnsureGroup(frame)
	ExcludedSpells()
	local container, groups = frame.dispelContainer, frame.dispelGroups
	local source = GroupFrames.SettingsForFrame(frame).dispelBorder.source
	local fingerprint = source .. '#' .. excludedKey
	for key, group in pairs(groups.byFilter) do SetGroupActive(container, group, key == fingerprint) end
	if groups.byFilter[fingerprint] then return end

	local all = source == 'all'
	groups.count = groups.count + 1
	local group = { key = 'hl' .. groups.count, active = true }
	groups.byFilter[fingerprint] = group
	container:AddAuraGroup(group.key, all and 'HARMFUL' or 'HARMFUL|RAID_PLAYER_DISPELLABLE', {
		maxFrameCount = 1,
		initializeFrame = function(button) InitializeButton(frame, button) end,
		candidateFilters = (all or excluded) and { excludeSpellIDs = excluded, includeDispelTypes = all and ANY_TYPE or nil } or nil,
	})
end

local function CreateContainer(frame)
	local container = Engine.NewContainer(frame.Health, true, 3)
	container:SetPoint('TOPLEFT', frame, 'TOPLEFT')
	frame.dispelContainer = container
	frame.dispelGroups = { byFilter = {}, count = 0 }
	return container
end

function GroupFrames.ConfigureDispelHighlight(frame)
	local container = frame.dispelContainer or CreateContainer(frame)
	local wanted = GroupFrames.DispelHighlightWanted(GroupFrames.SettingsForFrame(frame))
	if not wanted or (frame.decoy and not frame.dispelPreviewing) then
		container:Hide()
		Engine.BindUnit(container, nil)
		return
	end

	EnsureGroup(frame)
	GroupFrames.RestyleDispelHighlight(frame)
	if not frame.dispelPreviewing then container:SetShown(frame.aurasVisible ~= false) end
	Engine.BindUnit(container, frame.unit)
end

function GroupFrames.RestyleAllDispelBadges()
	Engine.InvalidateDispelPalette()
	GroupFrames.EachChild(function(child)
		GroupFrames.RestyleDispelHighlight(child)
		if child.dispelPreviewing then StyleKit(child, child.dispelSample.kit) end
	end)
end

local function CreateSample(frame)
	local host = CreateFrame('Frame', nil, frame.Health)
	host:SetFrameLevel(frame.Health:GetFrameLevel() + 3)
	host:EnableMouse(false)
	host.kit = BuildKit(host)
	frame.dispelSample = host
	return host
end

local function ShowSample(frame, dispelType)
	-- enrages use the bleed color and icon
	if dispelType == 'Enrage' then dispelType = 'Bleed' end
	frame.dispelPreviewing = true
	if frame.dispelContainer then frame.dispelContainer:Hide() end

	local sample = frame.dispelSample or CreateSample(frame)
	local kit = sample.kit
	StyleKit(frame, kit)
	local red, green, blue = Engine.DispelColorRGB(dispelType)
	kit.fill:SetVertexColor(red, green, blue)
	kit.fade:SetVertexColor(red, green, blue)
	kit.badge:SetAtlas('RaidFrame-Icon-Debuff' .. dispelType)
	kit.badge:SetVertexColor(1, 1, 1, 1)
	sample:Show()
end

function GroupFrames.PaintStageDispel(member)
	if member.decoy.dispel then ShowSample(member, member.decoy.dispel) end
end

local function HideSample(frame)
	if not frame.unit then return end
	frame.dispelPreviewing = nil
	if frame.dispelSample then frame.dispelSample:Hide() end
	GroupFrames.RefreshDispelBorder(frame)
end

local cycleTicker
local step = 0

local function StepCycle()
	local index = step
	step = step + 1
	GroupFrames.EachChild(function(child)
		if not child.unit then return end
		ShowSample(child, CYCLE[index % #CYCLE + 1])
		index = index + 1
	end)
end

function GroupFrames.StopDispelPreview()
	if cycleTicker then cycleTicker:Cancel() end
	cycleTicker = nil
	GroupFrames.EachChild(HideSample)
end

function GroupFrames.StartDispelPartyPreview()
	GroupFrames.StopDispelPreview()
	step = 0
	StepCycle()
	cycleTicker = C_Timer.NewTicker(CYCLE_SECONDS, StepCycle)
end

function GroupFrames.IsDispelPreviewActive()
	return cycleTicker ~= nil
end
