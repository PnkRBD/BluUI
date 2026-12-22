local _, BUI = ...

local ActionBars = BUI.ActionBars
local Plain = ActionBars.Plain

local EVENT_KEY = 'ActionBars.StanceBar'
local BUTTON_COUNT = 10
local UNUSABLE_TINT = 0.4

local bar
local paintedForm, paintedFormID

local function OnEnter(button)
	if not button._hasAction then return end

	GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
	GameTooltip:SetShapeshift(button:GetID())
	GameTooltip:Show()
end

local function CreateBar()
	bar = ActionBars.NewBar({
		key = 'stance',
		frameName = 'BUI_StanceBar',
		command = 'SHAPESHIFTBUTTON',
		clickButton = 'LeftButton',
		visibility = '[petbattle][vehicleui][overridebar][possessbar] hide; show',
	})
	for index = 1, BUTTON_COUNT do
		local button = ActionBars.NewTemplateButton(bar, index, 'ActionButtonTemplate, SecureActionButtonTemplate')
		button:SetAttribute('type', 'spell')
		button:SetScript('OnEnter', OnEnter)
	end
end

local function UpdateButton(button, index)
	local texture, isActive, isCastable, spellID = GetShapeshiftFormInfo(index)
	button._hasAction = true
	button._spellID = Plain(spellID)
	button.icon:SetTexture(texture)
	button.icon:Show()
	button:SetChecked(Plain(isActive) == true)

	local tint = Plain(isCastable) == false and UNUSABLE_TINT or 1
	button.icon:SetVertexColor(tint, tint, tint)
	CooldownFrame_Set(button.cooldown, GetShapeshiftFormCooldown(index))
	ActionBars.SyncButtonBorder(button)
	ActionBars.SyncEmptyButtonAlpha(button)
end

local function FormCount()
	return math.min(GetNumShapeshiftForms(), BUTTON_COUNT)
end

local function UpdateVisuals()
	paintedForm, paintedFormID = GetShapeshiftForm(), GetShapeshiftFormID()
	for index = 1, FormCount() do UpdateButton(bar.buttons[index], index) end
end

local QueueVisuals = BUI.Dispatcher.New(UpdateVisuals)

-- fires far more often than the form really changes
local function OnFormChanged()
	if GetShapeshiftForm() == paintedForm and GetShapeshiftFormID() == paintedFormID then return end

	QueueVisuals()
end

local function OnFormsLearned()
	ActionBars.RunSecure('StanceForms', ActionBars.RefreshStanceBar)
end

local function UpdateCooldowns()
	for index = 1, FormCount() do
		CooldownFrame_Set(bar.buttons[index].cooldown, GetShapeshiftFormCooldown(index))
	end
end

local function RegisterEvents()
	BUI.Events:Register('UPDATE_SHAPESHIFT_USABLE', EVENT_KEY, QueueVisuals)
	BUI.Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, QueueVisuals)
	BUI.Events:Register('UPDATE_SHAPESHIFT_FORM', EVENT_KEY, OnFormChanged)
	BUI.Events:Register('UPDATE_SHAPESHIFT_COOLDOWN', EVENT_KEY, UpdateCooldowns)
	BUI.Events:Register('UPDATE_SHAPESHIFT_FORMS', EVENT_KEY, OnFormsLearned)
end

local function AssignForms(formCount)
	for index, button in ipairs(bar.buttons) do
		local spellID = index <= formCount and select(4, GetShapeshiftFormInfo(index)) or nil
		button:SetAttribute('spell', Plain(spellID))
	end
end

function ActionBars.RefreshStanceBar()
	local barSettings = ActionBars.GetBarSettings('stance')
	if not barSettings.enabled then
		BUI.Events:UnregisterAll(EVENT_KEY)
		if bar then ActionBars.SetBarActive(bar, false) end
		return
	end

	if not bar then CreateBar() end
	local formCount = FormCount()
	AssignForms(formCount)
	ActionBars.StyleTemplateButtons(bar)

	local shownCount = math.min(formCount, barSettings.buttonCount)
	ActionBars.LayoutBar(bar, shownCount)
	ActionBars.SetBarContentHidden(bar, shownCount == 0)
	ActionBars.ApplyBarMouse(bar)
	ActionBars.PositionBar(bar)
	ActionBars.SetBarActive(bar, true)
	ActionBars.HideBlizzardFrame(StanceBar)

	RegisterEvents()
	UpdateVisuals()
end
