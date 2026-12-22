local _, BUI = ...

local Datatext = BUI.Datatext
local Tip = Datatext.Tip

local PERCENT = Datatext.Tint('ffffff', '%')
local SLOTS = {
	{ id = 1, name = 'Head' }, { id = 3, name = 'Shoulder' }, { id = 5, name = 'Chest' }, { id = 6, name = 'Waist' },
	{ id = 7, name = 'Legs' }, { id = 8, name = 'Feet' }, { id = 9, name = 'Wrist' }, { id = 10, name = 'Hands' },
	{ id = 16, name = 'Main Hand' }, { id = 17, name = 'Off Hand' }, { id = 18, name = 'Ranged' },
}

local lowest = 100
local worn = {}

local function Read()
	local before, slots, minimum = lowest, {}, 100
	for _, slot in ipairs(SLOTS) do
		local current, maximum = GetInventoryItemDurability(slot.id)
		if maximum and maximum > 0 then
			local percent = current / maximum * 100
			minimum = math.min(minimum, percent)
			slots[#slots + 1] = { name = slot.name, percent = math.floor(percent) }
		end
	end
	-- nothing on that can break, keep the last number
	if #slots == 0 then return end
	lowest, worn = math.floor(minimum), slots
	return lowest ~= before
end

local function Graded(percent, text, Colored)
	if percent <= 30 then return Datatext.Tint(Datatext.RED, text) end
	if percent < 60 then return Datatext.Tint(Datatext.YELLOW, text) end
	return Colored(text)
end

Datatext.Register('durability', {
	name = 'Durability', show = 'showDurability', label = 'D:',
	events = { 'UPDATE_INVENTORY_DURABILITY', 'MERCHANT_SHOW', 'PLAYER_EQUIPMENT_CHANGED', 'PLAYER_ENTERING_WORLD' },
	Read = Read,
	Value = function(_, Colored) return Graded(lowest, lowest, Colored) .. PERCENT end,
	Sample = function(_, Colored) return Colored(95) .. PERCENT end,
	OnClick = function(button) return button == 'LeftButton' end,
	secure = function() return 'click', CharacterMicroButton end,
	OnEnter = function(hit)
		Read()
		local Colored = Datatext.ValueColor(hit.bar.config)
		Tip.Open(hit, 'Durability')
		for _, slot in ipairs(worn) do
			GameTooltip:AddDoubleLine(slot.name, Graded(slot.percent, slot.percent .. '%', Colored), 0.8, 0.8, 0.8)
		end
		if #worn == 0 then Tip.Note('Nothing equipped with durability') end
		Tip.Hints('Left-Click', 'Character Sheet')
	end,
})
