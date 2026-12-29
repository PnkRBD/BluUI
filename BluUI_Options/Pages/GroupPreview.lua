local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local GroupFrames = BUI.GroupFrames

local ART = { file = 'Interface\\AddOns\\BluUI\\Media\\Textures\\raven_blur.tga' }
local FRAMES = { x = 26, width = 460, height = 126, party = 134 }
local HIDDEN = { right = 26, title = 42, y = 64, icon = 26, gap = 3, alpha = 0.45 }
-- the party gets room for icons that sit next to a frame
local GRIDS = {
	party = {
		section = 'party', room = 34, width = FRAMES.width, height = FRAMES.party,
		layouts = { { columns = 3, count = 5 }, { columns = 2, count = 5 }, { columns = 5, count = 5 } },
	},
	raid = { section = 'raid', room = 0, width = FRAMES.width, height = FRAMES.height, layouts = { { columns = 4, count = 12 } } },
}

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

local function Details(role, powerType, health, power, changes)
	return Mixin({
		role = role, powerType = powerType, health = health, power = power, absorb = 0, healAbsorb = 0,
		maxHealth = 9000000, maxPower = powerType == 'MANA' and 500000 or 100, icons = {},
	}, changes or {})
end

-- everyone shows something else, so every setting has a place to show up
local DETAILS = {
	Details('TANK', 'RAGE', 0.62, 0.55, { absorb = 0.25, border = 'targetBorder', icons = { leader = true, combat = true } }),
	Details('HEALER', 'MANA', 0.85, 0.7, { healAbsorb = 0.25, border = 'mouseoverBorder', dispel = 'Poison' }),
	Details('DAMAGER', 'MANA', 0.9, 0.4, { absorb = 0.12, hasAggro = true }),
	Details('DAMAGER', 'ENERGY', 0, 0, { status = 'Dead' }),
	Details('DAMAGER', 'MANA', 0.74, 0.8, { healAbsorb = 0.12, icons = { raidTarget = true } }),
	Details('DAMAGER', 'FOCUS', 0.95, 0.6),
	Details('HEALER', 'MANA', 0.8, 0.5),
	Details('DAMAGER', 'MANA', 0.7, 0.75),
	Details('DAMAGER', 'MANA', 1, 0.9),
	Details('TANK', 'RUNIC_POWER', 0.55, 0.35, { absorb = 0.2 }),
	Details('DAMAGER', 'ENERGY', 0.88, 0.65),
	Details('DAMAGER', 'FURY', 0.78, 0.45),
}

local function FitLayout(spec, layout, width, height, gap)
	local gapAcross = gap + spec.room
	local rows = math.ceil(layout.count / layout.columns)
	local gridWidth = layout.columns * (width + gapAcross) - gapAcross
	local gridHeight = rows * (height + gap) - gap
	return {
		columns = layout.columns, count = layout.count,
		width = gridWidth, height = gridHeight,
		scale = math.min(1, spec.width / gridWidth, spec.height / gridHeight),
	}
end

-- some have long frames and some have tall ones, take the layout that shows them biggest
local function PickLayout(spec, width, height, gap)
	local best
	for _, layout in ipairs(spec.layouts) do
		local fit = FitLayout(spec, layout, width, height, gap)
		if not best or fit.scale > best.scale then best = fit end
	end
	return best
end

local function PaintGrid(grid)
	local spec = grid.spec
	local settings = GroupFrames.GetDB()[spec.section]
	for _, member in ipairs(grid.members) do GroupFrames.PaintStageMember(member, settings) end

	local width, height = grid.members[1]:GetSize()
	local gap = BUI.Pixel.Scale(settings.spacing)
	local layout = PickLayout(spec, width, height, gap)
	for index, member in ipairs(grid.members) do
		local column, row = (index - 1) % layout.columns, math.floor((index - 1) / layout.columns)
		member:SetPoint('TOPLEFT', column * (width + gap + spec.room), -row * (height + gap))
		member:SetShown(index <= layout.count)
	end
	grid:SetSize(layout.width, layout.height)
	grid:SetScale(layout.scale)
end

-- Setup shows these too
function BUI.GroupGrid(parent, spec)
	local grid = CreateFrame('Frame', nil, parent)
	grid.spec, grid.members, grid.Paint = spec, {}, PaintGrid

	local count = 0
	for _, layout in ipairs(spec.layouts) do count = math.max(count, layout.count) end
	for index = 1, count do
		grid.members[index] = GroupFrames.StageMember(grid, spec.section, Mixin({}, PEOPLE[index], spec.sample or DETAILS[index]))
	end
	return grid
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
		if not grids[section] then
			grids[section] = BUI.GroupGrid(card, GRIDS[section])
			grids[section]:SetPoint('LEFT', FRAMES.x, 0)
		end
		for key, grid in pairs(grids) do grid:SetShown(key == section) end
		grids[section]:Paint()
		PaintAuras(grids[section], settings)
		PaintHidden(hidden, settings, polarity)
	end

	-- hidden buffs or hidden debuffs, whichever row was opened last
	function card:SetHiddenKind(value)
		polarity = value
	end
	return card
end
