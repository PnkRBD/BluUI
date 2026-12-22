local _, BUI = ...

local ActionBars = BUI.ActionBars
local Plain = ActionBars.Plain
local Pixel = BUI.Pixel
local Theme = BUI.BUILibClient.Theme

local EVENT_KEY = 'ActionBars.PetBar'
local BUTTON_COUNT = 10
local UNUSABLE_TINT = 0.4
local UPDATE_EVENTS = {
	'PET_UI_UPDATE', 'PET_BAR_UPDATE', 'PET_BAR_UPDATE_USABLE', 'PLAYER_CONTROL_GAINED', 'PLAYER_CONTROL_LOST',
	'PLAYER_ENTERING_WORLD', 'PLAYER_FARSIGHT_FOCUS_CHANGED', 'SPELLS_CHANGED',
}

local bar
local QueueUpdate

local function OnEnter(button)
	if not button._hasAction then return end

	GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
	GameTooltip:SetPetAction(button:GetID())
	GameTooltip:Show()
end

local function OnReceiveDrag(button)
	if InCombatLockdown() then return end

	PickupPetAction(button:GetID())
	QueueUpdate()
end

local function OnDragStart(button)
	if ActionBars.GetSettings().lockButtons and not IsModifiedClick('PICKUPACTION') then return end

	OnReceiveDrag(button)
end

local function CreateBar()
	bar = ActionBars.NewBar({
		key = 'pet',
		frameName = 'BUI_PetBar',
		command = 'BONUSACTIONBUTTON',
		clickButton = 'LeftButton',
		visibility = '[petbattle] hide; [novehicleui,pet,nooverridebar,nopossessbar] show; hide',
	})
	for index = 1, BUTTON_COUNT do
		local button = ActionBars.NewTemplateButton(bar, index, 'PetActionButtonTemplate')
		button:RegisterForDrag('LeftButton')
		button:SetScript('OnEnter', OnEnter)
		button:SetScript('OnDragStart', OnDragStart)
		button:SetScript('OnReceiveDrag', OnReceiveDrag)
	end
end

local function PaintBorder(button, active)
	ActionBars.SyncButtonBorder(button)
	if not button._hasAction then return end

	local settings = ActionBars.GetSettings()
	local color = active and settings.petActiveColor or settings.borderColor
	if active and not settings.petActiveColor then color = { Theme.GetAccent() } end
	Pixel.SetBorderColor(button, color[1], color[2], color[3], active and 1 or color[4])
end

local function UpdateButton(button, index, hasActionBar)
	local name, texture, isToken, isActive, _, autoCastOn, spellID = GetPetActionInfo(index)
	button._hasAction = texture ~= nil
	button._spellID = Plain(spellID)
	button:SetChecked(false)

	-- follow, stay and friends come as the name of a global
	if texture then button.icon:SetTexture(Plain(isToken) and _G[texture] or texture) end
	button.icon:SetShown(texture ~= nil)

	-- pet you can't boss around, everything but follow is dead weight
	local muted = hasActionBar == false and texture ~= nil and Plain(name) ~= 'PET_ACTION_FOLLOW'
	local dimmed = muted or Plain(GetPetActionSlotUsable(index)) == false
	local tint = dimmed and UNUSABLE_TINT or 1
	button.icon:SetDesaturated(dimmed)
	button.icon:SetVertexColor(tint, tint, tint)

	CooldownFrame_Set(button.cooldown, GetPetActionCooldown(index))
	PaintBorder(button, not muted and (Plain(isActive) == true or Plain(autoCastOn) == true))
	ActionBars.SyncEmptyButtonAlpha(button)
end

local function UpdateAll()
	local hasActionBar = Plain(PetHasActionBar())
	for index, button in ipairs(bar.buttons) do UpdateButton(button, index, hasActionBar) end
end

QueueUpdate = BUI.Dispatcher.New(UpdateAll)

local function UpdateCooldowns()
	for index, button in ipairs(bar.buttons) do
		CooldownFrame_Set(button.cooldown, GetPetActionCooldown(index))
	end
end

local function RegisterEvents()
	for _, event in ipairs(UPDATE_EVENTS) do BUI.Events:Register(event, EVENT_KEY, QueueUpdate) end
	BUI.Events:RegisterUnit('UNIT_PET', 'player', EVENT_KEY, QueueUpdate)
	BUI.Events:RegisterUnit('UNIT_FLAGS', 'pet', EVENT_KEY, QueueUpdate)
	BUI.Events:Register('PET_BAR_UPDATE_COOLDOWN', EVENT_KEY, UpdateCooldowns)
end

function ActionBars.RefreshPetBar()
	local barSettings = ActionBars.GetBarSettings('pet')
	if not barSettings.enabled then
		BUI.Events:UnregisterAll(EVENT_KEY)
		if bar then ActionBars.SetBarActive(bar, false) end
		return
	end

	if not bar then CreateBar() end
	for _, button in ipairs(bar.buttons) do button.config.showGrid = not barSettings.hideEmptyButtons end
	ActionBars.StyleTemplateButtons(bar)
	ActionBars.LayoutBar(bar)
	ActionBars.PositionBar(bar)
	ActionBars.ApplyBarMouse(bar)
	ActionBars.SetBarActive(bar, true)
	ActionBars.HideBlizzardFrame(PetActionBar)

	RegisterEvents()
	UpdateAll()
end
