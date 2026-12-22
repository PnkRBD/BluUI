local _, BUI = ...

local Datatext = BUI.Datatext
local Tip = Datatext.Tip

local equipped, overall = 0, 0

Datatext.Register('ilvl', {
	name = 'Item Level', show = 'showIlvl', label = 'iLvl:',
	events = { 'PLAYER_AVG_ITEM_LEVEL_UPDATE', 'PLAYER_EQUIPMENT_CHANGED', 'PLAYER_ENTERING_WORLD' },
	Read = function()
		local before = equipped
		overall, equipped = GetAverageItemLevel()
		-- the character sheet rounds down too
		overall, equipped = math.floor(overall), math.floor(equipped)
		return equipped ~= before
	end,
	Value = function(_, Colored) return Colored(equipped) end,
	Sample = function(_, Colored) return Colored(540) end,
	OnClick = function(button) return button == 'LeftButton' end,
	secure = function() return 'click', CharacterMicroButton end,
	OnEnter = function(hit)
		Tip.Open(hit, 'Item Level')
		Tip.Row('Equipped', equipped)
		Tip.Row('Overall', overall)
		Tip.Hints('Left-Click', 'Character Sheet')
	end,
})
