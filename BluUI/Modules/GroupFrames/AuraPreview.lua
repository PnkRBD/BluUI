local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local Pixel = BUI.Pixel
local Scale = Pixel.Scale

local ICON_CROP = 0.08

-- in a fight nobody has everything at once, everyone is a few steps further in these. how many there are of each
local IN_FIGHT = {
	buffs = { 2, 3, 1, 2, 4, 1, 3 },
	debuffs = { 0, 1, 0, 2, 0, 1, 0 },
	bigDef = { 0, 0, 1, 0, 0, 0, 0 },
	crowdControl = { 0, 0, 0, 0, 0, 1, 0 },
}
local STEPS_AHEAD, STEP_LENGTH = 2, 2.5
local SECTIONS = { 'party', 'raid' }

local active = {}
-- only there while the test fight runs, without it everyone has all of them
local fightStep

local function EachSectionChild(section, Visit)
	if section == 'party' then GroupFrames.EachPartyChild(Visit) else GroupFrames.EachRaidChild(Visit) end
end

function GroupFrames.CreateExampleIcon(holder)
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

local function SetExample(icon, example, auras)
	icon.example = example
	icon.texture:SetTexture(example.icon)
	local red, green, blue = 0, 0, 0
	if example.dispel then red, green, blue = BUI.AuraEngine.DispelColorRGB(example.dispel) end
	Pixel.SetBorderColor(icon, red, green, blue, 1)

	icon.count:SetShown(example.stacks ~= nil)
	if not example.stacks then return end
	local anchor = BUI.AuraEngine.StackAnchors[auras.stackPos]
	Pixel.ApplyFont(icon.count, auras.stackSize, STANDARD_TEXT_FONT, 'OUTLINE')
	icon.count:ClearAllPoints()
	icon.count:SetPoint(anchor[1], icon, anchor[1], anchor[2] + auras.stackOffsetX, anchor[3] + auras.stackOffsetY)
	icon.count:SetText(example.stacks)
end

local function LayoutIcons(holder, auras, examples, count, skip)
	local size, gap, rowGap = Scale(auras.size), Scale(auras.spacing), Scale(auras.rowSpacing)
	local perRow = math.max(1, auras.perRow)
	local growX, growY = GroupFrames.ResolveGrowth(auras.anchorPoint, auras.growDirection)
	local corner = (growY == 'UP' and 'BOTTOM' or 'TOP') .. (growX == 'RIGHT' and 'LEFT' or 'RIGHT')
	local towardX, towardY = growX == 'RIGHT' and 1 or -1, growY == 'UP' and 1 or -1
	local stepX, stepY = (size + gap) * towardX, (size + rowGap) * towardY
	local columns, rows = math.min(count, perRow), math.ceil(count / perRow)
	-- the game keeps the spacing free all around the real ones, and makes their row as big as what's in it
	holder:SetSize(columns * (size + gap) + gap, rows * (size + rowGap) - rowGap + gap * 2)

	for index = 1, math.max(count, #holder.icons) do
		local icon = holder.icons[index] or GroupFrames.CreateExampleIcon(holder)
		holder.icons[index] = icon
		icon:SetShown(index <= count)
		if index <= count then
			icon:SetSize(size, size)
			icon:ClearAllPoints()
			icon:SetPoint(corner, holder, corner, gap * towardX + (index - 1) % perRow * stepX, gap * towardY + math.floor((index - 1) / perRow) * stepY)
			SetExample(icon, examples[(index - 1 + skip) % #examples + 1], auras)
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

-- with a count over what there is they repeat. skip is how many of them come first for someone else
function GroupFrames.ShowExamples(child, kind, auras, examples, count, skip)
	local holder = child.auraSamples[kind] or CreateHolder(child, kind)
	if #examples == 0 or count == 0 then return holder:Hide() end

	holder:ClearAllPoints()
	holder:SetPoint(auras.anchorPoint, child, auras.relativePoint, Scale(auras.offsetX), Scale(auras.offsetY))
	LayoutIcons(holder, auras, examples, count, skip or 0)
	holder:Show()
end

local function HowMany(kind, most, member)
	if not fightStep then return most end
	local counts = IN_FIGHT[kind]
	return math.min(most, counts[(fightStep + member * STEPS_AHEAD) % #counts + 1])
end

local function PaintSection(section, kind, enabled)
	local settings = GroupFrames.GetDB()[section]
	local auras, examples = settings[kind], GroupFrames.Examples(settings, kind)
	local member = 0
	EachSectionChild(section, function(child)
		member = member + 1
		if enabled then
			GroupFrames.ShowExamples(child, kind, auras, examples, HowMany(kind, math.max(1, auras.max), member), fightStep and member * STEPS_AHEAD)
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

local function ShowKind(section, kind, enabled)
	active[section .. ':' .. kind] = enabled and { section = section, kind = kind } or nil
	PaintSection(section, kind, enabled)
end

function GroupFrames.PreviewAuraKind(section, kind, enabled)
	if enabled then EnsureFramesShown(section) end
	ShowKind(section, kind, enabled)
end

-- for edit mode, only what you turned on. it shows the frames itself, or you hid them there
function GroupFrames.PreviewGroupAuras(isShown)
	for _, section in ipairs(SECTIONS) do
		local settings = GroupFrames.GetDB()[section]
		for _, kind in ipairs(GroupFrames.AURA_KINDS) do ShowKind(section, kind, isShown and settings[kind].enabled) end
	end
end

-- they come and go while the test fight runs
function GroupFrames.RunGroupAuras(time)
	local step = math.floor(time / STEP_LENGTH)
	if step == fightStep then return end
	fightStep = step
	GroupFrames.ReapplyAuraPreviews()
end

function GroupFrames.StopGroupAuras()
	fightStep = nil
	GroupFrames.ReapplyAuraPreviews()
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
