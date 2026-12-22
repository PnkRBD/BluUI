local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local Pixel = BUI.Pixel
local Scale = Pixel.Scale

local ICON_CROP = 0.08

local SAMPLES = {
	buffs = { { spell = 21562, stack = 3 }, { spell = 1459 }, { spell = 6673, stack = 2 } },
	debuffs = { { spell = 589, dispel = 'Magic' }, { spell = 980, dispel = 'Curse', stack = 4 }, { spell = 703, dispel = 'Poison' } },
	bigDef = { { spell = 642 } },
	crowdControl = { { spell = 5782, dispel = 'Magic' }, { spell = 118, dispel = 'Magic' } },
}

local active = {}

local function EachSectionChild(section, Visit)
	if section == 'party' then GroupFrames.EachPartyChild(Visit) else GroupFrames.EachRaidChild(Visit) end
end

local function CreateIcon(holder)
	local icon = CreateFrame('Frame', nil, holder)
	Pixel.SetTemplate(icon, 0, 0, 0, 1, 0, 0, 0, 1, 1)
	local edge = Pixel.PixelSize(1)
	icon.texture = icon:CreateTexture(nil, 'ARTWORK')
	icon.texture:SetPoint('TOPLEFT', edge, -edge)
	icon.texture:SetPoint('BOTTOMRIGHT', -edge, edge)
	icon.texture:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
	icon.count = icon:CreateFontString(nil, 'OVERLAY')
	return icon
end

local function SetSample(icon, sample, auras)
	icon.texture:SetTexture(C_Spell.GetSpellTexture(sample.spell))
	local red, green, blue = 0, 0, 0
	if sample.dispel then red, green, blue = BUI.AuraEngine.DispelColorRGB(sample.dispel) end
	Pixel.SetBorderColor(icon, red, green, blue, 1)

	icon.count:SetShown(sample.stack ~= nil)
	if not sample.stack then return end
	local anchor = BUI.AuraEngine.StackAnchors[auras.stackPos]
	Pixel.ApplyFont(icon.count, auras.stackSize, STANDARD_TEXT_FONT, 'OUTLINE')
	icon.count:ClearAllPoints()
	icon.count:SetPoint(anchor[1], icon, anchor[1], anchor[2] + auras.stackOffsetX, anchor[3] + auras.stackOffsetY)
	icon.count:SetText(sample.stack)
end

local function LayoutIcons(holder, kind, auras)
	local size, gap, rowGap = Scale(auras.size), Scale(auras.spacing), Scale(auras.rowSpacing)
	local count, perRow = math.max(1, auras.max), math.max(1, auras.perRow)
	local growX, growY = GroupFrames.ResolveGrowth(auras.anchorPoint, auras.growDirection)
	local corner = (growY == 'UP' and 'BOTTOM' or 'TOP') .. (growX == 'RIGHT' and 'LEFT' or 'RIGHT')
	local stepX = (size + gap) * (growX == 'RIGHT' and 1 or -1)
	local stepY = (size + rowGap) * (growY == 'UP' and 1 or -1)
	local columns, rows = math.min(count, perRow), math.ceil(count / perRow)
	holder:SetSize(columns * (size + gap) - gap, rows * (size + rowGap) - rowGap)

	local samples = SAMPLES[kind]
	for index = 1, math.max(count, #holder.icons) do
		local icon = holder.icons[index] or CreateIcon(holder)
		holder.icons[index] = icon
		icon:SetShown(index <= count)
		if index <= count then
			icon:SetSize(size, size)
			icon:ClearAllPoints()
			icon:SetPoint(corner, holder, corner, (index - 1) % perRow * stepX, math.floor((index - 1) / perRow) * stepY)
			SetSample(icon, samples[(index - 1) % #samples + 1], auras)
		end
	end
end

local function CreateHolder(child, kind)
	local holder = CreateFrame('Frame', nil, child)
	holder.icons = {}
	holder:EnableMouse(false)
	holder:SetFrameLevel(child:GetFrameLevel() + GroupFrames.Layers.auras + 1)
	child.auraSamples[kind] = holder
	return holder
end

local function ShowSamples(child, kind, auras)
	local holder = child.auraSamples[kind] or CreateHolder(child, kind)
	holder:ClearAllPoints()
	holder:SetPoint(auras.anchorPoint, child, auras.relativePoint, Scale(auras.offsetX), Scale(auras.offsetY))
	LayoutIcons(holder, kind, auras)
	holder:Show()
end

local function PaintSection(section, kind, enabled)
	local auras = GroupFrames.GetDB()[section][kind]
	EachSectionChild(section, function(child)
		if enabled then
			ShowSamples(child, kind, auras)
		elseif child.auraSamples[kind] then
			child.auraSamples[kind]:Hide()
		end
	end)
end

-- solo there's nothing on screen to put icons on
local function EnsureFramesShown(section)
	if section == 'party' then
		if not GroupFrames.IsPartyPreviewShown() and not IsInGroup() then GroupFrames.SetPartyPreview(true) end
	elseif not GroupFrames.IsRaidPreviewShown() and not IsInRaid() then
		GroupFrames.SetRaidPreview(true)
	end
end

function GroupFrames.PreviewAuraKind(section, kind, enabled)
	active[section .. ':' .. kind] = enabled and { section = section, kind = kind } or nil
	if enabled then EnsureFramesShown(section) end
	PaintSection(section, kind, enabled)
end

function GroupFrames.IsAuraPreviewing(section, kind)
	return active[section .. ':' .. kind] ~= nil
end

function GroupFrames.ReapplyAuraPreviews()
	for _, preview in pairs(active) do PaintSection(preview.section, preview.kind, true) end
end

function GroupFrames.ClearAuraPreviews()
	for _, preview in pairs(active) do GroupFrames.PreviewAuraKind(preview.section, preview.kind, false) end
end

function GroupFrames.ReapplyAuraPreviewsLater()
	if next(active) then C_Timer.After(0, GroupFrames.ReapplyAuraPreviews) end
end
