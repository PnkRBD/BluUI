local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local GroupFrames = BUI.GroupFrames

local ART = { file = 'Interface\\AddOns\\BluUI\\Media\\Textures\\raven_blur.tga' }
local FRAMES = { x = 26, width = 460, height = 126 }
local HIDDEN = { right = 26, title = 42, y = 64, icon = 26, gap = 3, alpha = 0.45 }
-- the party gets room for icons that sit next to a frame
local GRIDS = { party = { columns = 3, count = 3, room = 34 }, raid = { columns = 4, count = 12, room = 0 } }

local HEALTH = 0.82
local PEOPLE = {
	{ name = 'Tank', class = 'WARRIOR' },
	{ name = 'Healer', class = 'PRIEST' },
	{ name = 'Mage', class = 'MAGE' },
	{ name = 'Rogue', class = 'ROGUE' },
	{ name = 'Druid', class = 'DRUID' },
	{ name = 'Hunter', class = 'HUNTER' },
	{ name = 'Paladin', class = 'PALADIN' },
	{ name = 'Shaman', class = 'SHAMAN' },
	{ name = 'Warlock', class = 'WARLOCK' },
	{ name = 'Knight', class = 'DEATHKNIGHT' },
	{ name = 'Monk', class = 'MONK' },
	{ name = 'Demon', class = 'DEMONHUNTER' },
}

local function CreateGrid(card, section)
	local grid = CreateFrame('Frame', nil, card)
	grid:SetPoint('LEFT', FRAMES.x, 0)
	grid.members = {}
	for index = 1, GRIDS[section].count do
		local person = PEOPLE[index]
		grid.members[index] = GroupFrames.StageMember(grid, section, { name = person.name, class = person.class, health = HEALTH })
	end
	return grid
end

local function PlaceMembers(grid, section, settings)
	local columns = GRIDS[section].columns
	local gap = BUI.Pixel.Scale(settings.spacing)
	local gapAcross = gap + GRIDS[section].room
	for _, member in ipairs(grid.members) do GroupFrames.PaintStageMember(member, settings) end

	local width, height = grid.members[1]:GetSize()
	for index, member in ipairs(grid.members) do
		local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
		member:SetPoint('TOPLEFT', column * (width + gapAcross), -row * (height + gap))
	end

	local rows = #grid.members / columns
	local gridWidth, gridHeight = columns * (width + gapAcross) - gapAcross, rows * (height + gap) - gap
	grid:SetSize(gridWidth, gridHeight)
	grid:SetScale(math.min(1, FRAMES.width / gridWidth, FRAMES.height / gridHeight))
end

local function AddTip(icon)
	if icon.hasTip then return end
	icon.hasTip = true
	Layout.RowTip(icon, function() return icon.example.words end)
end

local function PaintAuras(grid, settings)
	for _, kind in ipairs(GroupFrames.AURA_KINDS) do
		local auras = settings[kind]
		local examples = auras.enabled and GroupFrames.Examples(settings, kind) or {}
		for index, member in ipairs(grid.members) do
			local own = tFilter(examples, function(example) return example.member == index end, true)
			GroupFrames.ShowExamples(member, kind, auras, own, math.min(#own, auras.max))
			for _, icon in ipairs(member.auraSamples[kind].icons) do AddTip(icon) end
		end
	end
end

local function CreateHidden(kit, card)
	local hidden = CreateFrame('Frame', nil, card)
	hidden:SetAllPoints()
	hidden.icons = {}
	hidden.title = kit.Shadowed(hidden, '', 12)
	hidden.title:SetPoint('TOPRIGHT', -HIDDEN.right, -HIDDEN.title)
	hidden.nothing = kit.Shadowed(hidden, 'Nothing', 12)
	hidden.nothing:SetPoint('TOPRIGHT', -HIDDEN.right, -HIDDEN.y)
	return hidden
end

local function HiddenIcon(hidden, index)
	if hidden.icons[index] then return hidden.icons[index] end

	local icon = GroupFrames.CreateExampleIcon(hidden)
	icon:SetSize(HIDDEN.icon, HIDDEN.icon)
	icon:SetPoint('TOPRIGHT', -HIDDEN.right - (index - 1) * (HIDDEN.icon + HIDDEN.gap), -HIDDEN.y)
	icon:SetAlpha(HIDDEN.alpha)
	icon.texture:SetDesaturated(true)
	AddTip(icon)
	hidden.icons[index] = icon
	return icon
end

local function PaintHidden(hidden, settings, polarity)
	local examples = GroupFrames.HiddenExamples(settings, polarity)
	hidden.title:SetText(polarity == 'HARMFUL' and 'Hidden debuffs' or 'Hidden buffs')
	hidden.nothing:SetShown(#examples == 0)
	for index = 1, math.max(#examples, #hidden.icons) do
		local icon, example = HiddenIcon(hidden, index), examples[index]
		icon:SetShown(example ~= nil)
		if example then
			icon.example = example
			icon.texture:SetTexture(example.icon)
		end
	end
end

-- made up people, so it works alone and in a fight too
function BUI.GroupPreview(band, kit)
	local card = kit.ArtCard(band, band:GetWidth() - 2, band:GetHeight() - 2, ART)
	card:SetPoint('CENTER')
	card:SetClipsChildren(true)
	local hidden = CreateHidden(kit, card)
	local polarity = 'HARMFUL'
	local grids = {}

	function card:Paint(section)
		local settings = GroupFrames.GetDB()[section]
		grids[section] = grids[section] or CreateGrid(card, section)
		for key, grid in pairs(grids) do grid:SetShown(key == section) end
		PlaceMembers(grids[section], section, settings)
		PaintAuras(grids[section], settings)
		PaintHidden(hidden, settings, polarity)
	end

	-- hidden buffs or hidden debuffs, whichever row was opened last
	function card:SetHiddenKind(value)
		polarity = value
	end
	return card
end
