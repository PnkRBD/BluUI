local _, BUI = ...

local KeySummary = BUI.KeySummary
local Card = BUI.Auras.KeystoneCard
local DamageMeter = BUI.DamageMeter
local Fights = DamageMeter.Fights
local PoolGet, PoolHideFrom = BUI.Tools.PoolGet, BUI.Tools.PoolHideFrom
local Color = BUI.ThemeColor
local Scale = BUI.Pixel.Scale

local WIDTH, PAD = KeySummary.WIDTH, KeySummary.PAD
-- all odd like the text in them, or it ends up half a pixel off
local HEADER, ROW, ICON = 25, 27, 21
local FULL_PARTY = 5
KeySummary.TABLE_HEIGHT = HEADER + ROW * FULL_PARTY

-- right is where the numbers end, the header ends there too
local COLUMNS = {
	{ kind = 'rating', label = 'Rating', right = 176 },
	{ kind = 'damage', label = 'DPS', right = 258, isRate = true },
	{ kind = 'healing', label = 'HPS', right = 308, isRate = true },
	{ kind = 'interrupts', label = 'Kicks', right = 354 },
	{ kind = 'dispels', label = 'Dispels', right = 410 },
	{ kind = 'avoidable', label = 'Avoidable', right = 480 },
	{ kind = 'deaths', label = 'Deaths', right = 536 },
}
local GAIN = { left = 181 }
local LOOT = { left = 556, width = 198, most = 3 }
local DUNGEON = { left = 762, right = 894 }

-- numbers for everybody, one row each
local People = {}
local sortedBy = 'damage'
-- teleport buttons wait here during a fight
local shelf = CreateFrame('Frame')
shelf:Hide()

local function PlaceRight(text, row, right)
	text:SetPoint('RIGHT', row, 'LEFT', Scale(right), 0)
end

local function OnHeader(header)
	sortedBy = header.kind
	KeySummary.Repaint()
end

local function NewHeader(people, column)
	local header = CreateFrame('Button', nil, people)
	header.kind = column.kind
	header.text = Card.NewText(header, 11, 'RIGHT')
	header.text:SetPoint('RIGHT')
	header.text:SetText(column.label)
	header:SetSize(header.text:GetStringWidth() + Scale(8), Scale(HEADER))
	header:SetPoint('TOPRIGHT', people, 'TOPLEFT', Scale(column.right), 0)
	header:SetScript('OnClick', OnHeader)
	header:SetScript('OnEnter', function() header.text:SetTextColor(Color('skinTitle')) end)
	header:SetScript('OnLeave', function() people:PaintHeaders() end)
	KeySummary.PassMouse(header)
	people.headers[#people.headers + 1] = header
end

local function PlainHeader(people, label, justify)
	local text = Card.NewText(people, 11, justify)
	text:SetText(label)
	table.insert(people.plain, text)
	return text
end

function KeySummary.NewTable(window)
	local people = Mixin(CreateFrame('Frame', nil, window), People)
	people:SetSize(Scale(WIDTH), Scale(KeySummary.TABLE_HEIGHT))
	people.rows, people.headers, people.plain = {}, {}, {}
	for _, column in ipairs(COLUMNS) do NewHeader(people, column) end
	PlainHeader(people, 'Loot'):SetPoint('LEFT', people, 'TOPLEFT', Scale(LOOT.left), -Scale(HEADER / 2))
	PlainHeader(people, 'Key now', 'RIGHT'):SetPoint('RIGHT', people, 'TOPRIGHT', -Scale(PAD), -Scale(HEADER / 2))
	return people
end

-- anything on top of a row takes the mouse from it
local function LightRow(button, row)
	button:HookScript('OnEnter', function() row.light:Show() end)
	button:HookScript('OnLeave', function() row.light:Hide() end)
end

local function ShowItem(item)
	GameTooltip:SetOwner(item, 'ANCHOR_RIGHT')
	GameTooltip:SetHyperlink(item.link)
	GameTooltip:Show()
end

local function NewItem(row)
	local item = CreateFrame('Button', nil, row)
	item:SetHeight(Scale(ROW))
	item.icon = item:CreateTexture(nil, 'ARTWORK')
	item.icon:SetSize(Scale(ICON), Scale(ICON))
	item.icon:SetPoint('LEFT')
	item.name = Card.NewText(item, 13)
	item.name:SetPoint('LEFT', item.icon, 'RIGHT', Scale(7), 0)
	item.name:SetPoint('RIGHT')
	item:SetScript('OnEnter', ShowItem)
	item:SetScript('OnLeave', GameTooltip_Hide)
	LightRow(item, row)
	KeySummary.PassMouse(item)
	return item
end

-- the teleport button lights up under these
local function AddKeyWords(row)
	local words = CreateFrame('Frame', nil, row)
	words:SetAllPoints()
	words:SetFrameLevel(row:GetFrameLevel() + 5)
	row.dungeon = Card.NewText(words, 13, 'RIGHT')
	row.dungeon:SetPoint('LEFT', Scale(DUNGEON.left), 0)
	PlaceRight(row.dungeon, words, DUNGEON.right)
	row.keyLevel = Card.NewText(words, 13, 'RIGHT')
	PlaceRight(row.keyLevel, words, WIDTH - PAD)
end

local function NewRow(people)
	local row = CreateFrame('Button', nil, people)
	row:SetSize(Scale(WIDTH), Scale(ROW))
	-- not over the edge of the window
	local edge = BUI.Pixel.PixelSize(1)
	row.light = row:CreateTexture(nil, 'BACKGROUND')
	row.light:SetPoint('TOPLEFT', edge, 0)
	row.light:SetPoint('BOTTOMRIGHT', -edge, 0)
	row.light:SetColorTexture(1, 1, 1, 0.09)
	row.light:Hide()
	LightRow(row, row)
	KeySummary.PassMouse(row)

	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(Scale(ICON), Scale(ICON))
	row.icon:SetPoint('LEFT', Scale(PAD), 0)
	row.name = Card.NewText(row, 13)
	row.name:SetPoint('LEFT', row.icon, 'RIGHT', Scale(8), 0)
	row.gain = Card.NewText(row, 13)
	row.gain:SetPoint('LEFT', Scale(GAIN.left), 0)
	row.gain:SetTextColor(unpack(KeySummary.GOOD))
	row.numbers, row.items = {}, {}
	for index, column in ipairs(COLUMNS) do
		row.numbers[index] = Card.NewText(row, 13, 'RIGHT')
		PlaceRight(row.numbers[index], row, column.right)
	end
	row.name:SetPoint('RIGHT', row, 'LEFT', Scale(COLUMNS[1].right - 40), 0)
	AddKeyWords(row)
	return row
end

local function CountDeaths(run, picked, guid)
	local count = 0
	for _, death in ipairs(run.deaths) do
		local isHere = not picked or run.fights[death.fight] == picked
		if isHere and death.who == guid then count = count + 1 end
	end
	return count
end

-- nothing at all while the damage meter still hides them
local function Number(run, picked, person, kind)
	if kind == 'rating' then
		local rating = person.after or person.before
		return rating and math.round(rating)
	end
	if kind == 'deaths' then return CountDeaths(run, picked, person.guid) end
	local fight = picked or run.whole
	local own = fight and fight.numbers and fight.numbers[person.guid]
	return own and (own[kind] or 0)
end

local function NumberText(run, picked, column, number)
	if not number then return '' end
	if column.isRate then return Fights.Short(number / (picked or run.whole).seconds) end
	return column.kind == 'avoidable' and Fights.Short(number) or number
end

local function Sorted(run, picked)
	local people, numbers, places = {}, {}, {}
	for index, person in ipairs(run.people) do
		people[index], places[person] = person, index
		numbers[person] = Number(run, picked, person, sortedBy) or -1
	end
	table.sort(people, function(left, right)
		if numbers[left] ~= numbers[right] then return numbers[left] > numbers[right] end
		return places[left] < places[right]
	end)
	return people
end

function People:PaintHeaders()
	for _, header in ipairs(self.headers) do
		header.text:SetTextColor(Color(header.kind == sortedBy and 'skinTitle' or 'skinLabel'))
	end
	for _, text in ipairs(self.plain) do text:SetTextColor(Color('skinLabel')) end
end

-- one has room for its name, more are just icons
local function PaintLoot(row, loot)
	local isAlone = #loot == 1
	local count = math.min(#loot, LOOT.most)
	for index = 1, count do
		local item, link = PoolGet(row.items, index, NewItem, row), loot[index]
		item.link = link
		item:SetWidth(Scale(isAlone and LOOT.width or ICON))
		item:SetPoint('LEFT', Scale(LOOT.left + (index - 1) * (ICON + 4)), 0)
		DamageMeter.PaintPicture(item.icon, C_Item.GetItemIconByID(link))
		-- the name in the link has its color already, just not the brackets
		item.name:SetText(isAlone and link:gsub('|H.-|h%[(.-)%]|h', '%1') or '')
		item:Show()
	end
	PoolHideFrom(row.items, count + 1)
end

local function PaintRow(row, run, picked, person)
	row.person = person
	DamageMeter.PaintSpec(row.icon, DamageMeter.Runs.SpecIcon({ sourceGUID = person.guid }), person.class)
	row.name:SetText(Ambiguate(person.name, 'short'))
	row.name:SetTextColor(RAID_CLASS_COLORS[person.class]:GetRGB())
	for index, column in ipairs(COLUMNS) do
		row.numbers[index]:SetText(NumberText(run, picked, column, Number(run, picked, person, column.kind)))
		row.numbers[index]:SetTextColor(Color('skinTitle'))
	end

	local gain = person.before and person.after and math.round(person.after - person.before) or 0
	row.gain:SetText(gain > 0 and '+' .. gain or '')
	PaintLoot(row, person.loot or {})
	row.dungeon:SetText(Card.DungeonName(person.keyMap) or '')
	row.dungeon:SetTextColor(Color('skinTitle'))
	row.keyLevel:SetText(person.keyMap and '+' .. person.keyLevel or '')
	row.keyLevel:SetTextColor(unpack(KeySummary.GOOD))
end

function People:Paint(run, picked)
	self:PaintHeaders()
	local people = Sorted(run, picked)
	for index, person in ipairs(people) do
		local row = PoolGet(self.rows, index, NewRow, self)
		row:SetPoint('TOP', 0, -Scale(HEADER + (index - 1) * ROW))
		PaintRow(row, run, picked, person)
		row:Show()
	end
	PoolHideFrom(self.rows, #people + 1)
	if self:IsVisible() then self:PlaceKeys() end
end

local function NewTeleport(row, index)
	local button = Card.CastButton(row:GetParent():GetParent(), 'summary' .. index)
	button:SetSize(Scale(WIDTH - DUNGEON.left + 4), Scale(ROW))
	button.tipOnRight = true
	LightRow(button, row)
	return button
end

function People:PlaceKeys()
	if InCombatLockdown() then return end
	for index, row in ipairs(self.rows) do
		row.teleport = row.teleport or NewTeleport(row, index)
		local button, map = row.teleport, row.person.keyMap
		button:SetParent(self:GetParent())
		button:SetPoint('RIGHT', row)
		button:SetFrameLevel(row:GetFrameLevel() + 2)
		button:SetShown(map ~= nil and row:IsShown())
		Card.SetDungeon(button, Card.DungeonName(map), map)
	end
end

function People:DropKeys()
	for _, row in ipairs(self.rows) do
		local button = row.teleport
		button:ClearAllPoints()
		button:SetParent(shelf)
	end
end
