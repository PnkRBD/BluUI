local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local Engine = BUI.AuraEngine
local Pixel = BUI.Pixel

local HotSlots = {}
GroupFrames.HotSlots = HotSlots

HotSlots.SPECS = { 105, 1468, 270, 65, 256, 257, 264 }

local WHITE = 'Interface\\Buttons\\WHITE8X8'
local ICON_CROP = 0.07
local GROWTH = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }
local NONE = {}

local spellSets = setmetatable({}, { __mode = 'k' })
local pending = {}
local active
local specMissing = false

function HotSlots.SpellsFor(specID)
	return GroupFrames.GetDB().hotSpells[specID] or GroupFrames.AuraRegistry.healerHots[specID]
end

function HotSlots.EditableSpellsFor(specID)
	local saved = GroupFrames.GetDB().hotSpells
	if not saved[specID] then saved[specID] = CopyTable(GroupFrames.AuraRegistry.healerHots[specID]) end
	return saved[specID]
end

function HotSlots.ResetSpells(specID)
	GroupFrames.GetDB().hotSpells[specID] = nil
	HotSlots.Invalidate()
end

function HotSlots.Invalidate()
	active = nil
	specMissing = false
end

local function SpellSet(entry)
	local set = spellSets[entry]
	if set then return set end

	set = { [entry.id] = true }
	for _, spellID in ipairs(entry.also or NONE) do set[spellID] = true end
	spellSets[entry] = set
	return set
end

local function Active()
	if active then return active end

	local found = { entries = {}, spells = {}, signature = '' }
	local specID = PlayerUtil.GetCurrentSpecID()
	-- no spec yet at login, ask again next time
	if not specID then
		specMissing = true
		return found
	end

	for _, entry in ipairs(HotSlots.SpellsFor(specID) or NONE) do
		if C_Spell.DoesSpellExist(entry.id) then
			table.insert(found.entries, entry)
			MergeTable(found.spells, SpellSet(entry))
		end
	end
	found.signature = Engine.SortedKeys(found.spells)
	active = found
	return active
end

-- a hot with its own square doesn't need a buff icon too
function HotSlots.ExcludedSpells(settings)
	if not settings.hotSlots.enabled then return nil, '' end
	local current = Active()
	if #current.entries == 0 then return nil, '' end
	return current.spells, current.signature
end

local function Inset(texture, edge)
	texture:ClearAllPoints()
	texture:SetPoint('TOPLEFT', edge, -edge)
	texture:SetPoint('BOTTOMRIGHT', -edge, edge)
end

local function StyleSlot(slot, entry, size)
	local edge = Pixel.PixelSize(1)
	local isIcon = entry.style == 'icon'
	Inset(slot.fill, edge)
	Inset(slot.icon, edge)
	slot.icon:SetAlpha(isIcon and 1 or 0)
	slot.fill:SetShown(not isIcon)
	slot.fill:SetVertexColor(unpack(entry.color, 1, 3))
	Pixel.ApplyFont(slot.count, math.max(8, size - 1), BUI.GetGlobalFont(), 'OUTLINE')
end

local function BuildSlot(button)
	local border = button:CreateTexture(nil, 'BACKGROUND', nil, 0)
	border:SetAllPoints()
	border:SetTexture(WHITE)
	border:SetVertexColor(0, 0, 0, 1)

	local fill = button:CreateTexture(nil, 'BACKGROUND', nil, 1)
	fill:SetTexture(WHITE)
	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)

	local cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
	cooldown:SetAllPoints()
	cooldown:SetDrawEdge(false)
	cooldown:SetReverse(true)
	cooldown:SetHideCountdownNumbers(true)

	local countLayer = CreateFrame('Frame', nil, button)
	countLayer:SetAllPoints()
	countLayer:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	countLayer:EnableMouse(false)
	local count = countLayer:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
	count:SetPoint('BOTTOMRIGHT', 1, -1)

	button:SetIcon(icon)
	button:SetDurationCooldown(cooldown)
	button:SetApplicationCount(count, {})
	button:SetMouseClickEnabled(false)
	button:SetMouseMotionEnabled(false)
	return { fill = fill, icon = icon, count = count }
end

local function CreateHolder(frame)
	local container = Engine.NewContainer(frame, false, GroupFrames.Layers.indicators)
	container:SetAllPoints(frame)
	frame.hotSlots = { container = container, frames = {}, slots = {}, entries = {} }
	return frame.hotSlots
end

local function WatchSpell(holder, index, entry)
	local key = 'bluHot' .. index
	local filters = { includeSpellIDs = SpellSet(entry) }
	holder.entries[index] = entry
	if holder.frames[index] then
		holder.container:SetAuraSlotCandidateFilters(key, filters)
	else
		-- Blizzard makes the button when it feels like it, so style it then
		holder.frames[index] = holder.container:AddAuraSlot(key, 'HELPFUL|PLAYER', {
			candidateFilters = filters,
			initializeFrame = function(button)
				holder.slots[index] = BuildSlot(button)
				StyleSlot(holder.slots[index], holder.entries[index], holder.size)
			end,
		})
	end
	if holder.slots[index] then StyleSlot(holder.slots[index], entry, holder.size) end
end

local function PlaceSlots(holder, frame, slotSettings, count)
	local size = Pixel.Scale(slotSettings.size)
	local step = Pixel.Scale(slotSettings.size + slotSettings.spacing)
	local direction = GROWTH[slotSettings.growth]
	local x, y = Pixel.Scale(slotSettings.offsetX), Pixel.Scale(slotSettings.offsetY)
	for index = 1, count do
		local slot = holder.frames[index]
		local distance = step * (index - 1)
		slot:SetSize(size, size)
		slot:ClearAllPoints()
		slot:SetPoint(slotSettings.anchor, frame, slotSettings.anchor, x + direction[1] * distance, y + direction[2] * distance)
	end
end

function HotSlots.Apply(frame, settings)
	local holder = frame.hotSlots
	if holder and BUI.Tools.ShouldAurasBeSecret() then
		pending[frame] = true
		return
	end

	local slotSettings = settings.hotSlots
	local entries = slotSettings.enabled and Active().entries or NONE
	if #entries == 0 then
		if not holder then return end
		holder.active = false
		holder.container:Hide()
		Engine.BindUnit(holder.container, nil)
		return
	end

	holder = holder or CreateHolder(frame)
	holder.size = slotSettings.size
	for index, entry in ipairs(entries) do WatchSpell(holder, index, entry) end
	-- slots can't be removed, an empty list matches nothing
	for index = #entries + 1, #holder.frames do
		holder.container:SetAuraSlotCandidateFilters('bluHot' .. index, { includeSpellIDs = NONE })
	end
	PlaceSlots(holder, frame, slotSettings, #entries)

	holder.active = true
	holder.container:Show()
	Engine.BindUnit(holder.container, frame.unit)
end

function HotSlots.Bind(frame, unit)
	local holder = frame.hotSlots
	if holder and holder.active then Engine.BindUnit(holder.container, unit) end
end

function HotSlots.SetVisible(frame, visible)
	local holder = frame.hotSlots
	if holder and holder.active then holder.container:SetShown(visible) end
end

BUI.Tools.OnAuraQueriesUnblocked(function()
	for frame in pairs(pending) do
		pending[frame] = nil
		HotSlots.Apply(frame, GroupFrames.SettingsForFrame(frame))
	end
end)

BUI.Events:OnTalentBurst('GroupFrames.HotSlots', function()
	local before = active and active.signature
	local wasMissing = specMissing
	HotSlots.Invalidate()
	if not before and not wasMissing then return end
	if Active().signature ~= before then GroupFrames.RefreshAuras() end
end)
