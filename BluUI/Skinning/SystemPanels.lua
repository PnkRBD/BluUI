local _, BUI = ...

local Painter = BUI.Painter
local Skin = BUI.Skinning

local CHECK_INSET = { small = 4, large = 6 }
local ROW_ALPHA = { hover = 0.06, selected = 0.12 }

local context = Skin.Define('systempanels', {
	name = 'Settings & Editors',
	description = 'The game settings window, Edit Mode manager and dialogs, quick keybinding, macro editor and addon list: segmented tabs, left titles, library controls, flat sliders and clean list rows.',
	icon = 'Interface/Icons/INV_Misc_Gear_01',
	newLook = true,
})
local Hook, Enabled = context.Hook, context.Enabled
local Fade, Refade, FadeRegions, FadeArt, FadeStates = context.Fade, context.Refade, context.FadeRegions, context.FadeArt, context.FadeStates
local Shell, Button, Close, Dropdown, EditBox, CheckBox = context.Shell, context.Button, context.Close, context.Dropdown, context.EditBox, context.CheckBox
local TextBox, ScrollBar, Face, Title, Body = context.TextBox, context.ScrollBar, context.Face, context.Title, context.Body

local function Each(frame, keys, SkinPiece)
	for _, key in ipairs(keys) do SkinPiece(frame[key]) end
end

local function LabelFont(fontString)
	Skin.TipFont(fontString, 'label')
end

local function ReplaceDivider(texture, parent)
	Refade(texture)
	texture._buiLine = texture._buiLine or context.Line(parent, texture)
end

local function FlatHover(texture)
	texture:SetBlendMode('BLEND')
	Skin.FlatTexture(texture, 1, 1, 1, ROW_ALPHA.hover)
end

local function PointArrow(button, isExpanded)
	local arrow = button._buiTipArrow
	if arrow then arrow:SetRotation(isExpanded and 0 or math.pi / 2) end
end

local function Stepper(button, direction)
	Skin.TipStepper(button, direction)
	FadeRegions(button)
end

local STEP_TEXTS = { 'LeftText', 'RightText', 'TopText', 'MinText', 'MaxText' }

local function StepSlider(stepper)
	if not stepper then return end
	Skin.TipSliderTrack(stepper.Slider, context)
	Stepper(stepper.Back, 'previous')
	Stepper(stepper.Forward, 'next')
	Each(stepper, STEP_TEXTS, Face)
end

-- sometimes the dropdown itself, sometimes a box with one in it
local function DropdownControl(control)
	if not control then return end
	if control.SetupMenu then
		Dropdown(control)
		return
	end
	Dropdown(control.Dropdown)
	Stepper(control.DecrementButton, 'previous')
	Stepper(control.IncrementButton, 'next')
	Face(control.Label)
end

local function LabeledCheck(holder)
	CheckBox(holder.Button, CHECK_INSET.large)
	Face(holder.Label)
end

local function PaintTab(tab)
	local selected = tab:IsSelected()
	Skin.SetSegmentSelected(tab, selected)
	Skin.SegmentText(tab.Text, selected or tab.over)
	tab.Text:ClearAllPoints()
	tab.Text:SetPoint('CENTER')
end

local function TabBox(first, last)
	local box = CreateFrame('Frame', nil, first:GetParent())
	box:SetPoint('TOPLEFT', first, 'TOPLEFT', -2, 2)
	box:SetPoint('BOTTOMRIGHT', last, 'BOTTOMRIGHT', 2, -2)
	box:SetFrameLevel(math.max(0, first:GetFrameLevel() - 1))
	return box
end

local function SegmentTabs(first, last)
	for _, tab in ipairs({ first, last }) do
		Skin.SegmentButton(tab)
		if not tab._buiSegmentHook then
			tab._buiSegmentHook = true
			local Repaint = context.Guard(PaintTab)
			Hook(tab, 'OnSelected', PaintTab)
			tab:HookScript('OnEnter', Repaint)
			tab:HookScript('OnLeave', Repaint)
		end
		PaintTab(tab)
	end
	first._buiStrip = first._buiStrip or TabBox(first, last)
	Shell(first._buiStrip)
end

-- Blizzard swaps the atlas for hover and picked, that's the only way to tell them apart
local function PaintCategory(button)
	Skin.TipFont(button.Label, 'body')
	local texture = button.Texture
	if not texture:IsShown() then return end

	local atlas = texture:GetAtlas()
	if atlas == 'Options_List_Active' then
		Skin.SelectedTexture(texture, ROW_ALPHA.selected)
		Painter.Text(button.Label, 'skinTitle')
	elseif atlas == 'Options_List_Hover' then
		Skin.FlatTexture(texture, 1, 1, 1, ROW_ALPHA.hover)
	end
end

local function CategoryRow(button)
	if not Enabled() or button:IsForbidden() then return end
	if button.Toggle then
		if not button._buiCategoryRow then
			button._buiCategoryRow = true
			Skin.TipPageButton(button.Toggle, 'down')
			Hook(button, 'UpdateStateInternal', PaintCategory)
		end
		local category = button:GetElementData().data.category
		FadeStates(button.Toggle)
		PointArrow(button.Toggle, category and category:IsExpanded())
		PaintCategory(button)
	elseif button.Background then
		Refade(button.Background)
		LabelFont(button.Label)
	end
end

local function BindingButton(button)
	if not button then return end
	local highlight = button.SelectedHighlight or button.selectedHighlight
	if highlight and not button._buiTipButton then
		context.Keep(highlight)
		highlight:SetBlendMode('BLEND')
		Skin.SelectedTexture(highlight, 0.15)
	end
	Button(button)
end

local BINDING_BUTTONS = { 'Button1', 'Button2', 'CustomButton' }

local function Control(control)
	if control:IsForbidden() then return end
	Face(control.Label)
	if control.Button1 or control.Button2 then
		Skin.SelectedTexture(control.Highlight, ROW_ALPHA.hover)
		Each(control, BINDING_BUTTONS, BindingButton)
		return
	end
	Face(control.text)
	Body(control.Text)
	CheckBox(control.Checkbox, CHECK_INSET.small)
	StepSlider(control.SliderWithSteppers)
	DropdownControl(control.Control)
end

local function ControlGroup(holder)
	for _, control in ipairs(holder.Controls or {}) do Control(control) end
end

local function PointSectionArrow(button)
	local data = button:GetParent():GetElementData().data
	PointArrow(button, data and data.expanded)
end

local function SectionButton(button)
	if not button._buiSection then
		button._buiSection = true
		FadeRegions(button)
		Shell(button)
		Skin.TipArrow(button, false, 0)
		Skin.TipFont(button.Text, 'title')
		button:HookScript('OnClick', context.Guard(PointSectionArrow))
	end
	Refade(button.Left)
	Refade(button.Right)
	PointSectionArrow(button)
end

local function PaintRowText(row, enabled)
	row._buiTextEnabled = enabled ~= false
	Skin.TipFont(row.Text, row._buiTextEnabled and 'body' or 'label')
end

-- we missed the call that grayed it out, the color still says so
local function LooksEnabled(fontString)
	local red, green, blue = fontString:GetTextColor()
	local gray = GRAY_FONT_COLOR
	return math.abs(red - gray.r) >= 0.02 or math.abs(green - gray.g) >= 0.02 or math.abs(blue - gray.b) >= 0.02
end

local function RowText(row)
	if not row.Text then return end
	if row._buiTextEnabled == nil then
		row._buiTextEnabled = LooksEnabled(row.Text)
		if row.DisplayEnabled then Hook(row, 'DisplayEnabled', PaintRowText) end
	end
	PaintRowText(row, row._buiTextEnabled)
end

local function QualitySection(row)
	if not row._buiQualityTabs then
		row._buiQualityTabs = true
		row.BaseTab:SetHeight(24)
		row.RaidTab:SetHeight(24)
		row.RaidTab:ClearAllPoints()
		row.RaidTab:SetPoint('TOPRIGHT', -8, 4)
	end
	SegmentTabs(row.BaseTab, row.RaidTab)
	ControlGroup(row.BaseQualityControls)
	ControlGroup(row.RaidQualityControls)
end

local ROW_BUTTONS = { 'Button1', 'Button2', 'PushToTalkKeybindButton', 'ToggleTest' }
local QUALITY_BOX = { left = -12, right = 6, top = 28, bottom = -16 }

local function SettingsRow(row)
	if not Enabled() or row:IsForbidden() then return end
	RowText(row)
	Skin.TipFont(row.Title, 'title', 1.2)
	if row.MouseoverOverlay then FlatHover(row.MouseoverOverlay) end
	CheckBox(row.Checkbox, CHECK_INSET.small)
	StepSlider(row.SliderWithSteppers)
	DropdownControl(row.Control)
	DropdownControl(row.Dropdown)
	if row.Button and row.OnExpandedChanged then
		SectionButton(row.Button)
	else
		Button(row.Button)
	end
	Each(row, ROW_BUTTONS, Button)
	if row.NineSlice then
		Fade(row.NineSlice)
		Shell(row, row.BaseQualityControls and QUALITY_BOX)
	end
	ControlGroup(row)
	if row.BaseQualityControls then QualitySection(row) end
end

local function SkinSettings(frame)
	FadeRegions(frame)
	FadeRegions(frame.Bg)
	FadeRegions(frame.NineSlice)
	Title(frame.NineSlice.Text)
	Shell(frame)
	Close(frame.ClosePanelButton)
	Body(frame.OutputText)
	EditBox(frame.SearchBox)
	Button(frame.ApplyButton)
	Button(frame.CloseButton)

	Shell(frame.CategoryList)
	ScrollBar(frame.CategoryList.ScrollBar)
	Skin.SweepScrollBox(frame.CategoryList.ScrollBox, CategoryRow)

	local list = frame.Container.SettingsList
	Shell(frame.Container)
	for _, region in ipairs({ list.Header:GetRegions() }) do
		if region:IsObjectType('Texture') and not region.__buiSkin then ReplaceDivider(region, list.Header) end
	end
	Skin.TipFont(list.Header.Title, 'title', 1.4)
	Button(list.Header.DefaultsButton)
	ScrollBar(list.ScrollBar)
	Skin.SweepScrollBox(list.ScrollBox, SettingsRow)
end

local function RefreshSettings(frame)
	SegmentTabs(frame.GameTab, frame.AddOnsTab)
	Skin.ForEachScrollFrame(frame.CategoryList.ScrollBox, CategoryRow)
	Skin.ForEachScrollFrame(frame.Container.SettingsList.ScrollBox, SettingsRow)
end

local MANAGER_CHECKS = { 'ShowGridCheckButton', 'EnableSnapCheckButton', 'EnableAdvancedOptionsCheckButton' }
local MANAGER_TITLES = { 'FramesTitle', 'CombatTitle', 'MiscTitle' }

local function SkinEditMode(frame)
	FadeArt(frame.Border)
	Shell(frame)
	Title(frame.Title)
	LabelFont(frame.LayoutLabel)
	Close(frame.CloseButton)
	Dropdown(frame.LayoutDropdown)
	Each(frame, MANAGER_CHECKS, LabeledCheck)
	StepSlider(frame.GridSpacingSlider.Slider)
	Button(frame.SaveChangesButton)
	Button(frame.RevertAllChangesButton)

	local account = frame.AccountSettings
	local box = account.SettingsContainer
	FadeRegions(box.BorderArt)
	Shell(box)
	ScrollBar(box.ScrollBar)
	for _, key in ipairs(MANAGER_TITLES) do Title(box.ScrollChild.AdvancedOptionsContainer[key].Title) end
	ReplaceDivider(account.Expander.Divider, account.Expander)
	Face(account.Expander.Label)
end

local function RefreshEditMode(frame)
	for _, check in pairs(frame.AccountSettings.settingsCheckButtons) do LabeledCheck(check) end
end

local function SystemSetting(frame)
	if frame:IsForbidden() then return end
	if frame.Dropdown then
		Dropdown(frame.Dropdown)
		Face(frame.Label)
	elseif frame.Slider then
		StepSlider(frame.Slider)
		Face(frame.Label)
	elseif frame.Button and frame.Label then
		LabeledCheck(frame)
	elseif frame:IsObjectType('Button') then
		Button(frame)
	end
end

local function RefreshSystemDialog(dialog)
	for frame in dialog.pools:EnumerateActive() do SystemSetting(frame) end
end

local function SkinSystemDialog(dialog)
	FadeArt(dialog.Border)
	Shell(dialog)
	Title(dialog.Title)
	Close(dialog.CloseButton)
	Button(dialog.Buttons.RevertChangesButton)
	ReplaceDivider(dialog.Buttons.Divider, dialog.Buttons)
end

local lockHints = {}

local function ShowLockHint(nameBox)
	nameBox._buiLockHint:SetShown(not nameBox:IsEnabled())
end

-- says why the name box won't take any typing
local function AddLockHint(nameBox, instructions, textLeft)
	local hint = nameBox:CreateFontString(nil, 'OVERLAY')
	hint:SetFontObject(instructions:GetFontObject())
	hint:SetTextColor(instructions:GetTextColor())
	hint:SetPoint('LEFT', nameBox, 'LEFT', textLeft, 0)
	hint:SetText('Paste a valid layout string first')
	nameBox._buiLockHint = hint
	lockHints[hint] = true
	Hook(nameBox, 'SetEnabled', ShowLockHint)
end

local function PlaceLabel(label, box, inset)
	if not label or not box then return end
	label:ClearAllPoints()
	label:SetPoint('BOTTOMLEFT', box, 'TOPLEFT', inset.left, 4 - inset.top)
end

local NO_INSET = { left = 0, top = 0 }
local LAYOUT_NAME_INSET = { left = -5, right = -5, top = 6, bottom = 6 }
local IMPORT_NAME_INSET = { left = 0, right = -10, top = 6, bottom = 6 }

local function SkinLayoutDialog(dialog)
	FadeArt(dialog.Border)
	Shell(dialog)
	Title(dialog.Title)
	LabelFont(dialog.EditBoxLabel)
	LabelFont(dialog.NameEditBoxLabel)

	local importBox, nameBox = dialog.ImportBox, dialog.LayoutNameEditBox
	local nameInset = importBox and IMPORT_NAME_INSET or LAYOUT_NAME_INSET
	EditBox(nameBox, nameInset)
	nameBox:SetTextInsets(6 + nameInset.left, 6, 0, 0)
	if importBox then
		TextBox(importBox)
		ScrollBar(importBox.ScrollBar)
		if not nameBox._buiLockHint then AddLockHint(nameBox, importBox.EditBox.Instructions, 6 + nameInset.left) end
	end
	PlaceLabel(dialog.EditBoxLabel, importBox, NO_INSET)
	PlaceLabel(dialog.NameEditBoxLabel, nameBox, nameInset)

	LabeledCheck(dialog.CharacterSpecificLayoutCheckButton)
	Button(dialog.AcceptButton)
	Button(dialog.CancelButton)
end

local function RefreshLayoutDialog(dialog)
	if dialog.LayoutNameEditBox._buiLockHint then ShowLockHint(dialog.LayoutNameEditBox) end
end

local function SkinUnsavedDialog(dialog)
	FadeArt(dialog.Border)
	Shell(dialog)
	Body(dialog.Title)
	Button(dialog.SaveAndProceedButton)
	Button(dialog.ProceedButton)
	Button(dialog.CancelButton)
end

local MACRO_BUTTONS = { 'MacroEditButton', 'MacroSaveButton', 'MacroCancelButton', 'MacroDeleteButton', 'MacroNewButton', 'MacroExitButton' }

local function SkinMacros(frame)
	Skin.TipFaceTree(frame, 1)
	context.Chrome(frame)
	Title(MacroFrameSelectedMacroName)
	LabelFont(MacroFrameEnterMacroText)
	LabelFont(MacroFrameCharLimitText)
	Skin.RegisterTabStrip(frame, { MacroFrameTab1, MacroFrameTab2 }, context)
	Skin.TipIconSelector(context, frame.MacroSelector)
	Each(_G, MACRO_BUTTONS, Button)
	FadeArt(MacroFrameTextBackground)
	Shell(MacroFrameTextBackground)
	Face(MacroFrameText)
	ScrollBar(MacroFrameScrollFrame.ScrollBar)
end

local function RefreshMacros(frame)
	Skin.RefreshTabStrip(frame)
	Skin.SweepIconSelector(frame.MacroSelector)
	Skin.TipIconButton(frame.SelectedMacroButton)
end

local function FlatRowHighlight(row)
	row:GetHighlightTexture():SetBlendMode('BLEND')
	Skin.RowHighlight(row)
end

local function AddonEntry(entry)
	if not entry._buiAddonRow then
		entry._buiAddonRow = true
		FlatRowHighlight(entry)
		Face(entry.Title)
		Face(entry.Status)
		Face(entry.Reload)
		CheckBox(entry.Enabled, CHECK_INSET.small)
		Button(entry.LoadAddonButton)
	end
	Skin.TipCheckGlyph(entry.Enabled, entry.Enabled.state == Enum.AddOnEnableState.Some)
end

local function AddonCategory(row)
	local toggle = row.CollapseExpand
	if not row._buiAddonCategory then
		row._buiAddonCategory = true
		FlatRowHighlight(row)
		Title(row.Title)
		Skin.TipPageButton(toggle, 'down')
	end
	FadeStates(toggle)
	PointArrow(toggle, not (toggle.treeNode and toggle.treeNode:IsCollapsed()))
end

local function AddonRow(row)
	if not Enabled() or row:IsForbidden() then return end
	if row.CollapseExpand then
		AddonCategory(row)
	elseif row.Enabled then
		AddonEntry(row)
	end
end

local ADDON_BUTTONS = { 'EnableAllButton', 'DisableAllButton', 'OkayButton', 'CancelButton' }
local PERFORMANCE_TEXTS = { 'Current', 'Average', 'Peak' }

local function SkinAddonList(frame)
	context.Chrome(frame)
	Dropdown(frame.Dropdown)
	CheckBox(frame.ForceLoad, CHECK_INSET.small)
	Skin.TipFaceTree(frame.ForceLoad, 1)
	EditBox(frame.SearchBox)
	Title(frame.Performance.Header)
	Each(frame.Performance, PERFORMANCE_TEXTS, Face)
	ReplaceDivider(frame.Performance.Divider, frame.Performance)
	ScrollBar(frame.ScrollBar)
	Each(frame, ADDON_BUTTONS, Button)
	Skin.SweepScrollBox(frame.ScrollBox, AddonRow)
end

local function RefreshAddonList(frame)
	Skin.ForEachScrollFrame(frame.ScrollBox, AddonRow)
end

local function SkinAddonDialog()
	FadeArt(AddonDialogBackground)
	Shell(AddonDialogBackground)
	Body(AddonDialogText)
	Button(AddonDialogButton1)
	Button(AddonDialogButton2)
end

local KEYBIND_TEXTS = { 'InstructionText', 'CancelDescriptionText', 'OutputText' }
local KEYBIND_BUTTONS = { 'DefaultsButton', 'CancelButton', 'OkayButton' }

local function SkinQuickKeybind(frame)
	FadeArt(frame.BG)
	Shell(frame)
	FadeRegions(frame.Header)
	Title(frame.Header.Text)
	Each(frame, KEYBIND_TEXTS, Body)
	CheckBox(frame.UseCharacterBindingsButton, CHECK_INSET.large)
	Each(frame, KEYBIND_BUTTONS, Button)
end

context.Window('SettingsPanel', { skin = SkinSettings, show = RefreshSettings })
context.Window('EditModeManagerFrame', { skin = SkinEditMode, show = RefreshEditMode })
context.Window('EditModeSystemSettingsDialog', {
	skin = SkinSystemDialog,
	show = RefreshSystemDialog,
	install = function(dialog)
		Hook(dialog, 'UpdateSettings', RefreshSystemDialog)
		Hook(dialog, 'UpdateExtraButtons', RefreshSystemDialog)
	end,
})
for _, name in ipairs({
	'EditModeLayoutDialog', 'EditModeImportLayoutDialog', 'EditModeImportLayoutLinkDialog',
	'CooldownViewerLayoutDialog', 'CooldownViewerImportLayoutDialog',
}) do
	context.Window(name, { skin = SkinLayoutDialog, show = RefreshLayoutDialog })
end
context.Window('EditModeUnsavedChangesDialog', { skin = SkinUnsavedDialog })
context.Window('AddonList', { skin = SkinAddonList, show = RefreshAddonList })
context.Window('AddonDialog', { skin = SkinAddonDialog })
context.Window('MacroFrame', { skin = SkinMacros, show = RefreshMacros })
context.Window('MacroPopupFrame', {
	skin = function(popup) Skin.TipIconPopup(context, popup) end,
	show = function(popup) Skin.SweepIconSelector(popup.IconSelector) end,
})
context.Window('QuickKeybindFrame', { skin = SkinQuickKeybind })

context.OnDisable(function()
	for hint in pairs(lockHints) do hint:Hide() end
end)
