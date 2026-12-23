local _, BUI = ...

local ipairs = ipairs

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning

local context = Skin.Define('delves', {
	name = 'Delves',
	description = 'The delve entrance window where you pick a tier, plus the companion panels: the metal frame stripped off, the delve scene left alone.',
	icon = 'Interface/Icons/INV_Misc_Cave_01',
})
local Hook, Guard, Once = context.Hook, context.Guard, context.Once
local Fade, FadeRegions, Shell = context.Fade, context.FadeRegions, context.Shell

-- edge only, the delve picture has to stay visible
local function SkinDialog(frame)
	FadeRegions(frame.NineSlice)
	FadeRegions(frame.Border)
	Shell(frame)
	BUILib.Skin.SetShellFill(frame, { 0, 0, 0, 0 })

	context.Close(frame.CloseButton)
	frame.CloseButton:ClearAllPoints()
	frame.CloseButton:SetPoint('TOPRIGHT', -4, -4)
	Skin.TipFaceTree(frame, 3)
end

local function RewardsCover(frame)
	local cover = context.Own(frame:CreateTexture(nil, 'BACKGROUND', nil, -7))
	BUI.Painter.Fill(cover, 'skinBackground')
	cover:SetPoint('TOPRIGHT', -1, -1)
	cover:SetPoint('BOTTOMRIGHT', -1, 1)
	return cover
end

local function FitCover(frame)
	local right, left = frame:GetRight(), frame.DelveRewardsContainerFrame:GetLeft()
	if not right or not left or right <= left then return false end

	frame._buiDelveCover = frame._buiDelveCover or RewardsCover(frame)
	frame._buiDelveCover:SetWidth(right - left + 6)
	return true
end

local function BuildReward(row)
	Fade(row.NameFrame)
	Fade(row.IconBorder)
	Skin.SquareIcon(row, row.Icon)
	Skin.TipFaceTree(row, 1)
end

local function SkinReward(row)
	Once(row, BuildReward)
	Skin.SetIconEdgeQuality(row.Icon, row.IconBorder)
end

local function SkinRewardsButton(button)
	context.ToolButton(button)
	if button._buiRewardsGlyph then return end

	local glyph = context.Own(button:CreateTexture(nil, 'OVERLAY'))
	BUILib.Widget.SetGlyph(glyph, BUILib.GetLibMedia('dungeon'))
	glyph:SetSize(16, 16)
	glyph:SetPoint('CENTER')
	BUI.Painter.Tint(glyph, 'skinLabel')
	button._buiRewardsGlyph = glyph
	button:HookScript('OnEnter', function() glyph:SetVertexColor(unpack(Skin.HoverColor())) end)
	button:HookScript('OnLeave', function() BUI.Painter.Tint(glyph, 'skinLabel') end)
end

local function SkinPicker(frame)
	local rewards = frame.DelveRewardsContainerFrame
	SkinDialog(frame)
	Skin.TipFont(frame.Title, 'title', 1.3)
	Skin.TipFont(frame.ScenarioLabel, 'label')
	Skin.TipFont(frame.DelveModifiersWidgetContainer.ModifiersLabel, 'title')
	Skin.TipFont(frame.ChallengesContainerFrame.Title, 'title')
	context.Dropdown(frame.Dropdown)
	context.Button(frame.EnterDelveButton)
	SkinRewardsButton(frame.TieredEntranceViewRewardsButton)
	context.ScrollBar(rewards.ScrollBar)
	Skin.SweepScrollBox(rewards.ScrollBox, Guard(SkinReward))

	-- no size yet on the very first open
	if not FitCover(frame) then C_Timer.After(0, function() FitCover(frame) end) end
end

local function BuildOption(row)
	Fade(row.Border)
	Skin.SquareIcon(row, row.Icon)
	Skin.RowHighlight(row)
	context.Face(row.Name)
end

local function SkinOption(row)
	Once(row, BuildOption)
	local red, green, blue = row.Border:GetVertexColor()
	if row.Border:IsShown() and (red < 1 or green < 1 or blue < 1) then
		Skin.SetIconEdgeColor(row.Icon, red, green, blue)
	else
		Skin.SetIconEdgeColor(row.Icon)
	end
end

local function SkinOptions(slot)
	local list = slot.OptionsList
	FadeRegions(list)
	Shell(list)
	Skin.SweepScrollBox(list.ScrollBox, Guard(SkinOption))
end

local function SkinCompanion(frame)
	local companion, slots = frame.CompanionInfoFrame, frame.CompanionSlots
	SkinDialog(frame)
	Skin.TipFont(companion.CompanionName, 'title', 1.3)
	Fade(CompanionInfoGLine)
	frame._buiDelveDivider = frame._buiDelveDivider or context.Line(companion, CompanionInfoGLine, false, 0, 0, 'ARTWORK')
	context.Button(frame.CompanionConfigShowAbilitiesButton)
	SkinOptions(slots.CompanionCombatRoleSlot)
	SkinOptions(slots.CompanionFlavorSlot)
	SkinOptions(slots.CompanionCombatTrinketSlot)
	SkinOptions(slots.CompanionUtilityTrinketSlot)
end

local function BuildAbility(button)
	Skin.SquareIcon(button, button.Icon)
	context.Face(button.Name)
	context.Face(button.UnlockCondition)
	context.Face(button.Rank)
end

local function SkinAbilities(frame)
	for _, button in ipairs(frame.buttons) do Once(button, BuildAbility) end
end

local function RefreshPaging(paging)
	Skin.RefreshPageButtons(paging.PrevPageButton, paging.NextPageButton)
end

context.Window('DelvesDifficultyPickerFrame', { skin = SkinPicker, show = FitCover })
context.Window('DelvesCompanionConfigurationFrame', { skin = SkinCompanion })
context.Window('DelvesCompanionAbilityListFrame', {
	skin = function(frame)
		local paging = frame.DelvesCompanionAbilityListPagingControls
		Skin.TipFaceTree(frame, 3)
		context.Chrome(frame)
		context.Dropdown(frame.DelvesCompanionRoleDropdown)
		context.Paging(paging)
		RefreshPaging(paging)
		SkinAbilities(frame)
	end,
	install = function(frame)
		Hook(frame, 'Refresh', SkinAbilities)
		Hook(frame.DelvesCompanionAbilityListPagingControls, 'Refresh', RefreshPaging)
	end,
})
