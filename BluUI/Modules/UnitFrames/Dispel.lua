local _, BUI = ...

local UnitFrames = BUI.UnitFrames
local Pixel = BUI.Pixel
local Engine = BUI.AuraEngine
local IsSecret = BUI.Tools.IsSecretValue

local WHITE_TEXTURE = [[Interface\Buttons\WHITE8X8]]
local FADE_TEXTURE = BUI.C.FADE_TEXTURE
local FADE_MIDDLE, FADE_FAR = 0.75, 1.05
local DISPEL_TYPES = { 'Magic', 'Curse', 'Disease', 'Poison', 'Bleed' }
local FILTERS = { any = 'HARMFUL', mine = 'HARMFUL|RAID_PLAYER_DISPELLABLE' }
-- without these talents the button doesn't cleanse anything
local HUNTER_TALENT, DEATH_KNIGHT_TALENT = 459517, 457574
local PREVIEW_SECONDS = 1.5
local CALLOUT = { icon = 46, font = 24, gap = 6, offsetY = 130 }

local _, playerClass = UnitClass('player')

local function SelfCleanses()
	local list = {}
	local function Add(word, spellID, ...)
		list[#list + 1] = { word = word, spellID = spellID, types = { ... } }
	end

	if playerClass == 'HUNTER' and C_SpellBook.IsSpellKnown(HUNTER_TALENT) then
		Add('FD', 5384, 'Poison', 'Disease')
		Add('TURT', 186265, 'Poison', 'Disease')
	end
	if playerClass == 'ROGUE' then Add('CLOAK', 31224, 'Magic') end
	if playerClass == 'DEATHKNIGHT' and C_SpellBook.IsSpellKnown(DEATH_KNIGHT_TALENT) then Add('AMS', 48707, 'Magic') end
	if playerClass == 'PALADIN' then Add('BUBBLE', 642, 'Magic') end
	if select(2, UnitRace('player')) == 'Dwarf' then Add('SF', 20594, 'Magic', 'Curse', 'Disease', 'Poison', 'Bleed') end
	return list
end

-- Blizzard's "can dispel" filter doesn't know about these
local function SelfCleanseTypes()
	local types = {}
	for _, cleanse in ipairs(SelfCleanses()) do
		for _, dispelType in ipairs(cleanse.types) do types[dispelType] = true end
	end
	return types, Engine.SortedKeys(types)
end

-- a shield that eats into the health bar, the tint has to stop there
function UnitFrames.OverlappingAbsorb(frame, damageEnabled, damageDirection, healEnabled, healDirection)
	if frame.Absorb and damageEnabled and damageDirection == 'left' then return frame.Absorb end
	if frame.HealAbsorb and healEnabled and healDirection == 'left' then return frame.HealAbsorb end
end

local function PrepareTexture(texture, asset, alpha)
	texture:ClearAllPoints()
	texture:SetTexture(asset, 'CLAMP', 'CLAMP')
	texture:SetBlendMode(UnitFrames.GetSettings().dispelBlend and 'ADD' or 'BLEND')
	texture:SetAlpha(alpha)
end

local function CoverHalf(texture, half, edges, topCoord, bottomCoord)
	local isTop = half == 'TOP'
	local fill = edges.fill
	texture:SetPoint('TOP' .. fill.start, edges.health, isTop and 'TOP' .. fill.start or fill.start)
	texture:SetPoint('BOTTOM' .. fill.lead, edges.stop, isTop and edges.stopSide or 'BOTTOM' .. edges.stopSide)
	texture:SetTexCoord(0, 1, topCoord, bottomCoord)
end

local function CoverAll(texture, edges)
	local corners = UnitFrames.SIDE_CORNERS
	local start = corners[edges.fill.start][1]
	texture:SetPoint(start, edges.health, start)
	texture:SetPoint(corners[edges.fill.lead][2], edges.stop, corners[edges.stopSide][2])
end

function UnitFrames.AnchorDispelFill(kit, frame, style, absorb, alpha, fill)
	fill = fill or UnitFrames.FillDirection('RIGHT')
	local health = frame.Health:GetStatusBarTexture()
	local edges = { fill = fill, health = health, stop = health, stopSide = fill.lead }
	if absorb then edges.stop, edges.stopSide = absorb:GetStatusBarTexture(), fill.start end

	local isFade = style == 'top' or style == 'bottom'
	PrepareTexture(kit.fill, isFade and FADE_TEXTURE or WHITE_TEXTURE, alpha)
	PrepareTexture(kit.fade, FADE_TEXTURE, alpha)

	if not isFade then
		CoverAll(kit.fill, edges)
		CoverAll(kit.fade, edges)
		kit.fill:SetTexCoord(0, 1, 0, 1)
		kit.fade:SetTexCoord(0, 1, 1, 1)
	elseif fill.orientation == 'VERTICAL' then
		-- one texture does the whole fade here, park the other one
		CoverAll(kit.fill, edges)
		if style == 'bottom' then kit.fill:SetTexCoord(0, 1, FADE_FAR, 0) else kit.fill:SetTexCoord(0, 1, 0, FADE_FAR) end
		kit.fade:SetPoint('TOPLEFT', health, 'TOPLEFT')
		kit.fade:SetPoint('BOTTOMRIGHT', health, 'TOPLEFT')
	elseif style == 'bottom' then
		CoverHalf(kit.fill, 'BOTTOM', edges, FADE_MIDDLE, 0)
		CoverHalf(kit.fade, 'TOP', edges, FADE_FAR, FADE_MIDDLE)
	else
		CoverHalf(kit.fill, 'TOP', edges, 0, FADE_MIDDLE)
		CoverHalf(kit.fade, 'BOTTOM', edges, FADE_MIDDLE, FADE_FAR)
	end
end

local function CreateKit(parent, sublevel)
	return {
		fill = parent:CreateTexture(nil, 'ARTWORK', nil, sublevel),
		fade = parent:CreateTexture(nil, 'ARTWORK', nil, sublevel),
	}
end

local function PaintKit(kit, typeName, alpha)
	local settings, player = UnitFrames.GetSettings(), UnitFrames.GetUnitSettings('player')
	local frame = UnitFrames.player
	local absorb = UnitFrames.OverlappingAbsorb(frame, settings.shieldEnabled, settings.shieldDirection, settings.healAbsorbEnabled, settings.healAbsorbDirection)
	UnitFrames.AnchorDispelFill(kit, frame, player.debuffHighlightStyle, absorb, alpha)
	local red, green, blue = Engine.DispelColorRGB(typeName)
	kit.fill:SetVertexColor(red, green, blue)
	kit.fade:SetVertexColor(red, green, blue)
end

local function TintAlpha()
	return UnitFrames.GetSettings().dispelOpacity / 100
end

local tint = { groups = {}, kits = {}, groupCount = 0 }

local function PaintTint(kit)
	PaintKit(kit, kit.typeName, UnitFrames.GetUnitSettings('player').debuffHighlightBar and TintAlpha() or 0)
end

local function PaintAllTints()
	tint.waiting = BUI.Tools.ShouldAurasBeSecret()
	if tint.waiting then return end
	for _, kit in ipairs(tint.kits) do PaintTint(kit) end
end

local function AddTintGroup(typeIndex, typeName, filter)
	tint.groupCount = tint.groupCount + 1
	local key = 'fg' .. tint.groupCount
	tint.container:AddAuraGroup(key, filter, {
		maxFrameCount = 1,
		candidateFilters = { includeDispelTypes = { [typeName] = true } },
		initializeFrame = function(button)
			local kit = CreateKit(button, #DISPEL_TYPES - typeIndex + 1)
			kit.typeName = typeName
			tint.kits[#tint.kits + 1] = kit
			PaintTint(kit)
			button:SetMouseClickEnabled(false)
			button:SetMouseMotionEnabled(false)
		end,
	})
	return { key = key, active = true }
end

-- groups can't be removed, so the wrong ones get turned down to zero icons
local function SyncTintGroups()
	local onlyMine = UnitFrames.GetUnitSettings('player').debuffHighlightClassFilter
	local cleansable = SelfCleanseTypes()
	for typeIndex, typeName in ipairs(DISPEL_TYPES) do
		local wanted = onlyMine and not cleansable[typeName] and 'mine' or 'any'
		for source, filter in pairs(FILTERS) do
			local slot = typeName .. source
			local group, active = tint.groups[slot], source == wanted
			if group and group.active ~= active then
				group.active = active
				tint.container:SetAuraGroupMaxFrameCount(group.key, active and 1 or 0)
			elseif active and not group then
				tint.groups[slot] = AddTintGroup(typeIndex, typeName, filter)
			end
		end
	end
end

local function TintStamp()
	local settings, player = UnitFrames.GetSettings(), UnitFrames.GetUnitSettings('player')
	local onlyMine = player.debuffHighlightClassFilter
	return strjoin('/', tostringall(onlyMine, onlyMine and select(2, SelfCleanseTypes()) or '', player.debuffHighlightStyle,
		settings.dispelBlend, settings.dispelOpacity, Engine.DispelPaletteStamp(),
		settings.shieldEnabled, settings.shieldDirection, settings.healAbsorbEnabled, settings.healAbsorbDirection))
end

local function UpdateTint(frame)
	if not UnitFrames.GetUnitSettings('player').debuffHighlightBar then
		if not tint.container then return end
		tint.container:Hide()
		Engine.BindUnit(tint.container, nil)
		tint.stamp = nil
		return
	end

	if not tint.container then
		tint.container = Engine.NewContainer(frame.Health, true, 3)
		tint.container:SetPoint('TOPLEFT', frame, 'TOPLEFT')
		frame.DispelContainer = tint.container
	end
	local stamp = TintStamp()
	if tint.stamp ~= stamp then
		tint.stamp = stamp
		SyncTintGroups()
		PaintAllTints()
	end
	tint.container:Show()
	Engine.BindUnit(tint.container, frame.unit or 'player')
end

-- you become the vehicle, the debuffs move there too
function UnitFrames.FollowDispelUnit(frame)
	local container = frame.DispelContainer
	if container and container._buiUnit and container._buiUnit ~= frame.unit then Engine.BindUnit(container, frame.unit) end
end

local preview = { index = 0 }

local function PreviewKit()
	if preview.kit then return preview.kit end
	local frame = UnitFrames.player
	if not frame then return end
	preview.host = CreateFrame('Frame', nil, frame.Health)
	preview.host:SetFrameLevel(frame.Health:GetFrameLevel() + 4)
	preview.host:EnableMouse(false)
	preview.kit = CreateKit(preview.host, 6)
	return preview.kit
end

function UnitFrames.IsDispelPreviewing()
	return preview.ticker ~= nil
end

function UnitFrames.RefreshDispelPreview()
	if not UnitFrames.IsDispelPreviewing() then return end
	local kit = PreviewKit()
	if not kit then return end
	PaintKit(kit, DISPEL_TYPES[preview.index], TintAlpha())
	preview.host:Show()
end

local function NextDispelPreview()
	preview.index = preview.index % #DISPEL_TYPES + 1
	UnitFrames.RefreshDispelPreview()
end

function UnitFrames.StopDispelPreview()
	if preview.ticker then preview.ticker:Cancel() end
	preview.ticker = nil
	if preview.host then preview.host:Hide() end
end

function UnitFrames.StartDispelPreview()
	UnitFrames.StopDispelPreview()
	preview.index = 0
	preview.ticker = C_Timer.NewTicker(PREVIEW_SECONDS, NextDispelPreview)
	NextDispelPreview()
end

-- the big "press this" icon in the middle of the screen
local callouts = { list = {} }

-- top, bottom, left, right, which of its types colors that side
local RING_SIDES = { { 1, 1, 1, 1 }, { 1, 2, 1, 2 } }

local function CalloutHost()
	if callouts.host then return callouts.host end
	local host = CreateFrame('Frame', nil, UIParent)
	host:SetSize(Pixel.Scale(1), Pixel.Scale(1))
	host:SetPoint('CENTER', UIParent, 'CENTER', 0, Pixel.Scale(CALLOUT.offsetY))
	host:SetFrameStrata('HIGH')
	host:EnableMouse(false)
	callouts.host = host
	callouts.ruler = host:CreateFontString(nil, 'OVERLAY')
	callouts.ruler:Hide()
	return host
end

local function CellWidth(list)
	local widest = CALLOUT.icon
	Pixel.ApplyFont(callouts.ruler, CALLOUT.font, BUI.GetGlobalFont(), 'OUTLINE')
	for _, callout in ipairs(list) do
		callouts.ruler:SetText(callout.word)
		widest = math.max(widest, callouts.ruler:GetStringWidth())
	end
	return widest + CALLOUT.gap
end

local function PaintRing(callout)
	if not callout.ring then return end
	local sides = RING_SIDES[#callout.types]
	for side, edge in ipairs(callout.ring) do
		if sides then
			local red, green, blue = Engine.DispelColorRGB(callout.types[sides[side]])
			edge:SetColorTexture(red, green, blue, 1)
		end
		edge:SetAlpha(sides and 1 or 0)
	end
end

local function PaintRings()
	callouts.ringsWaiting = BUI.Tools.ShouldAurasBeSecret()
	if callouts.ringsWaiting then return end
	for _, callout in ipairs(callouts.list) do PaintRing(callout) end
end

local function CreateRing(button, outline)
	local edge = Pixel.Scale(Pixel.ClampBorder(1))
	local function Side(from, fromX, fromY, to, toPoint, toX, toY)
		local texture = button:CreateTexture(nil, 'ARTWORK', nil, 1)
		texture:SetPoint(from, outline, from, fromX, fromY)
		texture:SetPoint(to, outline, toPoint, toX, toY)
		return texture
	end
	return {
		Side('TOPLEFT', 0, 0, 'BOTTOMRIGHT', 'TOPRIGHT', 0, -edge),
		Side('BOTTOMLEFT', 0, 0, 'TOPRIGHT', 'BOTTOMRIGHT', 0, edge),
		Side('TOPLEFT', 0, -edge, 'BOTTOMRIGHT', 'BOTTOMLEFT', edge, edge),
		Side('TOPRIGHT', 0, -edge, 'BOTTOMLEFT', 'BOTTOMRIGHT', -edge, edge),
	}
end

local function BuildCallout(callout, button, cellWidth)
	local size = Pixel.Scale(CALLOUT.icon + 2)
	button:SetSize(Pixel.Scale(cellWidth), size)
	button:SetMouseClickEnabled(false)
	button:SetMouseMotionEnabled(false)

	local outline = button:CreateTexture(nil, 'ARTWORK')
	outline:SetColorTexture(0, 0, 0, 1)
	outline:SetSize(size, size)
	outline:SetPoint('CENTER')

	local icon = button:CreateTexture(nil, 'OVERLAY', nil, 1)
	icon:SetTexture(C_Spell.GetSpellTexture(callout.spellID))
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetSize(Pixel.Scale(CALLOUT.icon), Pixel.Scale(CALLOUT.icon))
	icon:SetPoint('CENTER')

	local word = button:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(word, CALLOUT.font, BUI.GetGlobalFont(), 'OUTLINE')
	word:SetText(callout.word)
	word:SetPoint('TOP', outline, 'BOTTOM', 0, Pixel.Scale(-4))

	callout.ring = CreateRing(button, outline)
	PaintRing(callout)
end

local function IsReady(spellID)
	local cooldown = C_Spell.GetSpellCooldown(spellID)
	if not cooldown or IsSecret(cooldown.isEnabled) or IsSecret(cooldown.isActive) then return true end
	return cooldown.isEnabled and not cooldown.isActive
end

local function UpdateReady()
	for _, callout in ipairs(callouts.list) do
		local ready = IsReady(callout.spellID)
		if callout.ready ~= ready then
			callout.ready = ready
			callouts.container:SetAuraGroupMaxFrameCount(callout.groupKey, ready and 1 or 0)
		end
	end
end

local QueueReady = BUI.Dispatcher.New(UpdateReady)

local function BuildCallouts()
	local list = SelfCleanses()
	if #list == 0 then return end
	local host = CalloutHost()
	local cellWidth = CellWidth(list)
	local container = Engine.NewContainer(host, true, 1)
	container:SetPoint('CENTER', host, 'CENTER')
	Engine.ApplyFlowLayout(container, { growX = 'RIGHT', growY = 'DOWN', gap = CALLOUT.gap, size = cellWidth, perRow = #list })
	callouts.container, callouts.list = container, list

	for index, callout in ipairs(list) do
		local types = {}
		for _, dispelType in ipairs(callout.types) do types[dispelType] = true end
		callout.groupKey = 'co' .. index
		container:AddAuraGroup(callout.groupKey, FILTERS.any, {
			maxFrameCount = 1,
			candidateFilters = { includeDispelTypes = types },
			initializeFrame = function(button) BuildCallout(callout, button, cellWidth) end,
			layout = {
				elementWidth = cellWidth,
				elementHeight = CALLOUT.icon + 2,
				elementSpacing = CALLOUT.gap,
				lineSpacing = CALLOUT.gap,
				layoutIndex = index,
			},
		})
	end
	UpdateReady()
end

local function HideCallouts()
	BUI.Events:Unregister('SPELL_UPDATE_COOLDOWN', 'UF.DispelCallout')
	if not callouts.container then return end
	callouts.container:Hide()
	Engine.BindUnit(callouts.container, nil)
end

local function DropCallouts()
	HideCallouts()
	for _, callout in ipairs(callouts.list) do callouts.container:SetAuraGroupMaxFrameCount(callout.groupKey, 0) end
	callouts.container, callouts.list = nil, {}
end

local function UpdateCallouts()
	-- new talents, new list
	local _, types = SelfCleanseTypes()
	if callouts.types ~= types then DropCallouts() end
	callouts.types = types

	if not UnitFrames.GetUnitSettings('player').debuffHighlightTypeText then
		HideCallouts()
		return
	end
	if not callouts.container then
		if BUI.Tools.ShouldAurasBeSecret() or BUI.Tools.AuraQueriesBlocked() then return end
		BuildCallouts()
		if not callouts.container then return end
	end
	PaintRings()
	callouts.container:Show()
	Engine.BindUnit(callouts.container, 'player')
	BUI.Events:Register('SPELL_UPDATE_COOLDOWN', 'UF.DispelCallout', QueueReady)
end

function UnitFrames.UpdateDispels()
	if not UnitFrames.player then return end
	UpdateCallouts()
	UpdateTint(UnitFrames.player)
end

local QueueDispels = BUI.Dispatcher.New(UnitFrames.UpdateDispels)

BUI.Tools.OnAuraQueriesUnblocked(QueueDispels)
BUI.Events:Register('PLAYER_ENTERING_WORLD', 'UF.Dispel', QueueDispels)
BUI.Events:OnTalentBurst('UF.Dispel', QueueDispels)

-- colors changed mid fight, catch up now
local function PaintWaiting()
	if tint.waiting then PaintAllTints() end
	if callouts.ringsWaiting then PaintRings() end
end

BUI.Events:Register('PLAYER_ENTERING_WORLD', 'UF.Dispel.Paint', PaintWaiting)
BUI.Events:Register('PLAYER_REGEN_ENABLED', 'UF.Dispel.Paint', function() BUI.Events:AfterCombatSettled(PaintWaiting, 'UF.Dispel.Paint') end)
