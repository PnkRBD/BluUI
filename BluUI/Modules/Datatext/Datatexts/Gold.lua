local _, BUI = ...

local Datatext = BUI.Datatext
local Tip = Datatext.Tip

local MAX_CHARACTERS = 15
local GREEN, RED = { 0.3, 1, 0.3 }, { 1, 0.3, 0.3 }

local characterName, realmName = (UnitName('player')), GetRealmName()
local money
local earned, spent = 0, 0

local function RememberCharacter()
	local gold = BUI.db.global.datatextGold
	gold[realmName] = gold[realmName] or {}
	gold[realmName][characterName] = {
		money = money,
		class = select(2, UnitClass('player')),
		faction = UnitFactionGroup('player'),
		seen = time(),
	}
end

local function Read()
	local before = money
	money = GetMoney()
	if money == before then return end
	if before then
		earned = earned + math.max(money - before, 0)
		spent = spent + math.max(before - money, 0)
	end
	RememberCharacter()
	return true
end

local function MoneyText(copper)
	if copper < 0 then return '-' .. C_CurrencyInfo.GetCoinTextureString(-copper) end
	return C_CurrencyInfo.GetCoinTextureString(copper)
end

local function GoldText(copper)
	return MoneyText(copper - copper % 10000)
end

local function AddSession()
	Tip.Heading('Session')
	Tip.Row('Earned', MoneyText(earned))
	Tip.Row('Spent', MoneyText(spent))
	local net = earned - spent
	if net == 0 then return end
	local red, green, blue = unpack(net > 0 and GREEN or RED)
	GameTooltip:AddDoubleLine(net > 0 and 'Profit' or 'Deficit', MoneyText(net), red, green, blue, 1, 1, 1)
end

local function AddCharacters()
	local characters, total = {}, 0
	for name, saved in pairs(BUI.db.global.datatextGold[realmName]) do
		characters[#characters + 1] = { name = name, money = saved.money, class = saved.class }
		total = total + saved.money
	end
	table.sort(characters, function(first, second) return first.money > second.money end)

	Tip.Heading('Characters on ' .. realmName)
	for index = 1, math.min(#characters, MAX_CHARACTERS) do
		local character = characters[index]
		local color = RAID_CLASS_COLORS[character.class]
		local name = character.name
		if name == characterName then name = name .. ' ' .. Datatext.Tint(Datatext.DIM, '(you)') end
		GameTooltip:AddDoubleLine(name, GoldText(character.money), color.r, color.g, color.b, 1, 1, 1)
	end
	if #characters > MAX_CHARACTERS then Tip.Note('+' .. #characters - MAX_CHARACTERS .. ' more') end
	GameTooltip:AddDoubleLine('Total', GoldText(total), 1, 1, 1, 1, 1, 1)
end

Datatext.Register('gold', {
	name = 'Gold', show = 'showGold', label = 'G:',
	events = { 'PLAYER_MONEY', 'PLAYER_ENTERING_WORLD' },
	-- runs even when gold isn't on a bar, so the other characters still see this one
	OnLogin = Read,
	Read = Read,
	Value = function(_, Colored) return Colored(BreakUpLargeNumbers(math.floor(money / 10000))) end,
	Sample = function(_, Colored) return Colored('12,345') end,
	OnClick = function(button)
		if button == 'LeftButton' then
			if not InCombatLockdown() then Datatext.OpenCurrencies() end
			return true
		end
		if not IsControlKeyDown() then return end
		earned, spent = 0, 0
		return true
	end,
	secure = Datatext.CurrencyClick,
	OnEnter = function(hit)
		Tip.Open(hit, 'Gold')
		Tip.Row('Current', MoneyText(money))
		AddSession()
		AddCharacters()
		Tip.Hints('Left-Click', 'Currencies', 'Ctrl+Right-Click', 'Reset Session')
	end,
})
