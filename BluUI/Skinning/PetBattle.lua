local _, BUI = ...

local ipairs = ipairs

local Skin = BUI.Skinning
local Pixel = BUI.Pixel
local Painter = BUI.Painter

-- the button is a lot taller than the card you see in it
local CARD = { left = 13, right = 10, top = 152, bottom = 6 }

local context = Skin.Define('petBattle', {
	name = 'Pet Battle',
	description = 'The pet battle bar with square buttons, a white turn timer, a flat XP bar and pet picker cards.',
	icon = 'Interface/Icons/INV_Pet_BattlePetTraining',
	newLook = true,
})
local Hook = context.Hook
local Fade, FadeKeys, FadeRegions = context.Fade, context.FadeKeys, context.FadeRegions
local Shell = context.Shell

local timerBox

local function EvenWidth(frame)
	frame:SetWidth(math.ceil(frame:GetWidth() / 2) * 2)
end

local function Overlay(texture, button)
	texture:SetBlendMode('BLEND')
	texture:ClearAllPoints()
	texture:SetAllPoints(button)
	return texture
end

local function SkinButton(button)
	if not button._buiPetButton then
		button._buiPetButton = true
		Skin.CropIcon(button.Icon)
		Skin.FlatTexture(Overlay(button:GetHighlightTexture(), button), 1, 1, 1, 0.15)
		Skin.FlatTexture(Overlay(button:GetPushedTexture(), button), 1, 1, 1, 0.25)
		Skin.SelectedTexture(Overlay(button.SelectedHighlight, button), 0.2)
	end
	Fade(button.NormalTexture)
	Fade(button.CooldownShadow)
	local settings = BUI.ActionBars.GetSettings()
	Pixel.ApplyBorder(button, settings.borderSize, unpack(settings.borderColor, 1, 4))
end

local function EachButton(bar, Act)
	for _, button in ipairs(bar.abilityButtons) do Act(button) end
	Act(bar.SwitchPetButton)
	Act(bar.CatchButton)
	Act(bar.ForfeitButton)
end

local function SkinBar(bar)
	local switch = bar.SwitchPetButton
	FadeRegions(bar)
	FadeRegions(bar.FlowFrame)
	FadeRegions(bar.Delimiter)
	FadeRegions(bar.MicroButtonFrame)
	Skin.SelectedTexture(Overlay(switch:GetCheckedTexture(), switch), 0.2)
	EachButton(bar, SkinButton)
	Skin.TipFont(bar.FlowFrame.SelectPetInstruction, 'title', 4 / 3)
end

local function TimerBox(timer)
	local skip = timer.SkipButton
	local box = context.Own(CreateFrame('Frame', nil, timer:GetParent()))
	box:SetPoint('TOPLEFT', skip, 'TOPRIGHT', Skin.CONTROL_GAP, 0)
	box:SetPoint('BOTTOMLEFT', skip, 'BOTTOMRIGHT', Skin.CONTROL_GAP, 0)
	box:SetWidth(339)

	local track = box:CreateTexture(nil, 'ARTWORK')
	track:SetPoint('BOTTOMLEFT', 1, 1)
	track:SetPoint('BOTTOMRIGHT', -1, 1)
	track:SetHeight(3)
	Painter.Fill(track, 'skinLine')
	return box
end

local function SkinTimer(timer)
	FadeKeys(timer, { 'TimerBG', 'ArtFrame', 'ArtFrame2' })
	timer:SetPoint('CENTER', timer:GetParent(), 'TOP', 0, -12)
	EvenWidth(timer)
	context.Button(timer.SkipButton)
	Shell(timerBox)

	timer.Bar:ClearAllPoints()
	timer.Bar:SetPoint('BOTTOMLEFT', timerBox, 1, 1)
	timer.Bar:SetHeight(3)
	Painter.Fill(timer.Bar, 'skinTitle')

	timer.TimerText:ClearAllPoints()
	timer.TimerText:SetPoint('CENTER', timerBox)
	context.Body(timer.TimerText)
end

local function SkinXPBar(bar)
	bar:SetStatusBarTexture(BUI.GetGlobalTexture())
	context.Keep(bar:GetStatusBarTexture())
	FadeRegions(bar)
	Shell(bar, -1)
	Skin.TipCount(bar.TextString)
end

local function MarkCard(pet)
	if pet._buiPetCard then Skin.SetActiveEdge(pet, pet.SelectedTexture:IsShown()) end
end

local function SkinCard(pet)
	pet._buiPetCard = true
	FadeKeys(pet, { 'Framing', 'SelectedTexture', 'MouseoverHighlight' })
	context.Card(pet, CARD)
	pet.DeadOverlay:ClearAllPoints()
	pet.DeadOverlay:SetPoint('TOPLEFT', CARD.left, -CARD.top)
	pet.DeadOverlay:SetPoint('BOTTOMRIGHT', -CARD.right, CARD.bottom)
	context.Title(pet.Name)
	Skin.TipCount(pet.Level)
	Skin.TipCount(pet.HealthText)
	MarkCard(pet)
end

local function RefreshTimerBox(frame)
	timerBox:SetShown(frame.BottomFrame.TurnTimer.TimerBG:IsShown())
end

context.Window('PetBattleFrame', {
	skin = function(frame)
		local bar = frame.BottomFrame
		SkinBar(bar)
		SkinTimer(bar.TurnTimer)
		SkinXPBar(bar.xpBar)
		for index = 1, NUM_BATTLE_PETS_IN_BATTLE do SkinCard(bar.PetSelectionFrame['Pet' .. index]) end
	end,
	show = RefreshTimerBox,
	install = function(frame)
		timerBox = TimerBox(frame.BottomFrame.TurnTimer)
		Hook('PetBattleFrame_UpdateActionBarLayout', function()
			EvenWidth(frame.BottomFrame)
			EachButton(frame.BottomFrame, SkinButton)
		end)
		Hook('PetBattleFrame_UpdatePassButtonAndTimer', RefreshTimerBox)
		Hook('PetBattleUnitFrame_UpdateDisplay', MarkCard)
	end,
})

context.OnDisable(function()
	if timerBox then EachButton(PetBattleFrame.BottomFrame, Pixel.HideBorder) end
end)
