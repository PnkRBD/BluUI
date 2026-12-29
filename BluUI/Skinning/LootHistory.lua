local _, BUI = ...

local ipairs = ipairs

local Skin = BUI.Skinning

local ROLL = Enum.EncounterLootDropRollState

local function Icon(name)
	return CreateAtlasMarkup('lootroll-icon-' .. name, 14, 14)
end

local ROLL_ICONS = {
	[ROLL.NeedMainSpec] = Icon('need'),
	[ROLL.NeedOffSpec] = Icon('need'),
	[ROLL.Transmog] = Icon('transmog'),
	[ROLL.Greed] = Icon('greed'),
	[ROLL.Pass] = Icon('pass'),
}
local WINNER_ICON = Icon('checkmark')

local context = Skin.Define('loothistory', {
	name = 'Loot History',
	description = 'The Loot Rolls window drawn like the BluUI tooltip: flat shell, white timer, clean rows, and every roll listed when you hover an item.',
	icon = 'Interface/Icons/INV_Misc_Bag_10',
})
local Fade, FadeRegions = context.Fade, context.FadeRegions

local function PlayerName(roll)
	return RAID_CLASS_COLORS[roll.playerClass]:WrapTextInColorCode(roll.playerName)
end

local function AddRoll(roll)
	local name = PlayerName(roll)
	if roll.state == ROLL.NeedOffSpec then name = LOOT_HISTORY_OFF_SPEC_FMT:format(name) end
	if roll.isWinner then name = name .. ' ' .. WINNER_ICON end
	GameTooltip:AddDoubleLine(ROLL_ICONS[roll.state] .. ' ' .. name, roll.roll and tostring(roll.roll) or '', 1, 1, 1, 1, 1, 1)
end

-- happens when an item drops twice, blizzard skips these rolls too
local function BeatsWinner(roll, winner)
	return winner and not roll.isWinner and roll.roll and roll.roll > winner.roll
end

local function ShowRolls(row)
	local drop = row.dropInfo
	if not drop then return end

	GameTooltip:SetOwner(row, 'ANCHOR_RIGHT', -7, -6)
	local red, green, blue = row.ItemName:GetVertexColor()
	GameTooltip:AddLine(row.ItemName:GetText(), red, green, blue)

	local waiting = {}
	for _, roll in ipairs(drop.rollInfos) do
		if roll.state == ROLL.NoRoll then
			table.insert(waiting, PlayerName(roll))
		elseif not BeatsWinner(roll, drop.winner) then
			AddRoll(roll)
		end
	end

	if drop.allPassed then
		GameTooltip:AddLine(RED_FONT_COLOR:WrapTextInColorCode(LOOT_HISTORY_ALL_PASSED))
	elseif #waiting > 0 and not drop.winner then
		GameTooltip_AddBlankLineToTooltip(GameTooltip)
		GameTooltip_AddNormalLine(GameTooltip, LOOT_HISTORY_WAITING_ON .. table.concat(waiting, LOOT_HISTORY_PLAYER_DELIMITER), true)
	end
	GameTooltip:Show()
end

local function RowArt(row)
	local item = row.Item
	if item then
		FadeRegions(row.BackgroundArtFrame)
		Fade(item.IconBorder)
		Fade(item:GetNormalTexture())
		Skin.CropItemIcon(item, item.icon)
	end
	Skin.TipFaceTree(row, 2)
end

local function SkinRow(row)
	if not context.Enabled() or row:IsForbidden() then return end
	context.Once(row, RowArt)
	if not row.Item or row._buiRollsHook then return end
	row._buiRollsHook = true
	context.Hook(row, 'SetTooltip', ShowRolls)
end

local function RefreshTimer(frame)
	local fill = frame.Timer.Fill
	fill:SetTexture(BUI.GetGlobalTexture())
	fill:SetVertexColor(Skin.SELECTED_COLOR[1], Skin.SELECTED_COLOR[2], Skin.SELECTED_COLOR[3], 1)
end

local function SkinTimer(timer)
	Fade(timer.Background)
	Fade(timer.Border)
	if timer._buiTrack then return end
	local track = context.Own(timer:CreateTexture(nil, 'BACKGROUND'))
	track:SetAllPoints(timer)
	BUI.Tools.SetColorTex(track, 0, 0, 0, 0.5)
	timer._buiTrack = track
end

context.Window('GroupLootHistoryFrame', {
	skin = function(frame)
		Fade(frame.NineSlice)
		FadeRegions(frame.Bg)
		FadeRegions(frame)
		context.Shell(frame)
		context.Close(frame.ClosePanelButton)
		context.Title(frame.TitleContainer.TitleText)
		context.Dropdown(frame.EncounterDropdown)
		SkinTimer(frame.Timer)
		context.ScrollBar(frame.ScrollBar)
		Skin.SweepScrollBox(frame.ScrollBox, SkinRow)
	end,
	show = RefreshTimer,
})
