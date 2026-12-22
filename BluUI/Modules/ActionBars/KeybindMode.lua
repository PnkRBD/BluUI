local _, BUI = ...

local ActionBars = BUI.ActionBars
local Pixel = BUI.Pixel
local BUILib = BUI.BUILibClient

local IGNORED_KEYS = {
	LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true, RMETA = true, UNKNOWN = true,
}
local MOUSE_KEYS = { MiddleButton = 'BUTTON3', Button4 = 'BUTTON4', Button5 = 'BUTTON5' }
local HINT_TEXT = 'Hover a button and press a key or mouse button.  Escape clears the hovered button.  Escape with nothing hovered exits.'

local active = false
local hovered
local hooked = {}
local capture, banner, highlight, hoverText

-- nil for the vehicle button, there's nothing to bind it to
local function ButtonCommand(button)
	return button.config.keyBoundTarget
end

local function BoundKeysText(command)
	local first, second = GetBindingKey(command)
	if not first then return 'not bound' end
	if not second then return BUI.Keybinds.Format(first) end
	return BUI.Keybinds.Format(first) .. ', ' .. BUI.Keybinds.Format(second)
end

local function ButtonLabel(button)
	local spellID = ActionBars.Plain(button:GetSpellId())
	local spellName = spellID and C_Spell.GetSpellName(spellID)
	if spellName then return spellName end

	local label = ButtonCommand(button):gsub('BUTTON', ' ')
	return label
end

local function RefreshHoverText()
	hoverText:SetText(hovered and ButtonLabel(hovered) .. '  ·  ' .. BoundKeysText(ButtonCommand(hovered)) or 'Nothing hovered')
end

local function SetHovered(button)
	hovered = button
	highlight:SetShown(button ~= nil)
	if button then
		highlight:ClearAllPoints()
		highlight:SetAllPoints(button)
	end
	RefreshHoverText()
end

local function Bind(button, key)
	local chord = CreateKeyChordString(key)
	if not SetBinding(chord, ButtonCommand(button)) then return BUI.Print('Could not bind ' .. chord .. '.') end

	SaveBindings(GetCurrentBindingSet())
	BUI.Print(BUI.Keybinds.Format(chord) .. ' bound to ' .. ButtonLabel(button) .. '.')
	RefreshHoverText()
end

local function ClearBindings(button)
	local first, second = GetBindingKey(ButtonCommand(button))
	if not first then return end

	SetBinding(first)
	if second then SetBinding(second) end
	SaveBindings(GetCurrentBindingSet())
	BUI.Print('Cleared keybinds on ' .. ButtonLabel(button) .. '.')
	RefreshHoverText()
end

local function OnKeyDown(_, key)
	if key == 'ESCAPE' then
		if hovered then ClearBindings(hovered) else ActionBars.SetKeybindMode(false) end
	elseif hovered and not IGNORED_KEYS[key] then
		Bind(hovered, key)
	end
end

local function OnButtonEnter(button)
	if active then SetHovered(button) end
end

local function OnButtonLeave(button)
	if hovered == button then SetHovered(nil) end
end

local function OnButtonMouseDown(button, mouseButton)
	if hovered == button and MOUSE_KEYS[mouseButton] then Bind(button, MOUSE_KEYS[mouseButton]) end
end

local function OnButtonWheel(button, delta)
	if hovered == button then Bind(button, delta > 0 and 'MOUSEWHEELUP' or 'MOUSEWHEELDOWN') end
end

-- hooks can't come off again, so they stay on and check if we're active
local function HookButton(button)
	if hooked[button] then return end

	hooked[button] = true
	button:HookScript('OnEnter', OnButtonEnter)
	button:HookScript('OnLeave', OnButtonLeave)
	button:HookScript('OnMouseDown', OnButtonMouseDown)
end

local function PrepareButtons()
	ActionBars.ForEachButton(function(button)
		if not ButtonCommand(button) then return end

		if active then HookButton(button) end
		button:SetScript('OnMouseWheel', active and OnButtonWheel or nil)
		button:EnableMouseWheel(active)
	end)
end

local function BannerText(size, shade, corner, offsetY)
	local text = banner:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, BUI.C.FONT_PATH, 'OUTLINE')
	text:SetPoint(corner .. 'LEFT', 12, offsetY)
	text:SetPoint(corner .. 'RIGHT', -90, offsetY)
	text:SetJustifyH('LEFT')
	text:SetTextColor(shade, shade, shade)
	return text
end

local function CreateFrames()
	capture = CreateFrame('Frame', 'BUI_KeybindCapture', UIParent)
	capture:SetSize(1, 1)
	capture:SetPoint('CENTER')
	capture:SetScript('OnKeyDown', OnKeyDown)

	highlight = CreateFrame('Frame', nil, UIParent)
	highlight:SetFrameStrata('TOOLTIP')

	banner = CreateFrame('Frame', 'BUI_KeybindBanner', UIParent)
	banner:SetSize(520, 58)
	banner:SetPoint('TOP', 0, -120)
	banner:SetFrameStrata('DIALOG')
	Pixel.SetTemplate(banner, 0.05, 0.05, 0.06, 0.95, 0.15, 0.15, 0.18, 1, 1)

	local hint = BannerText(11, 0.86, 'TOP', -9)
	hint:SetWordWrap(true)
	hint:SetText(HINT_TEXT)
	hoverText = BannerText(12, 1, 'BOTTOM', 9)

	local done = BUILib.Controls.Button(banner, 'Done', 70, function() ActionBars.SetKeybindMode(false) end)
	done.frame:SetPoint('RIGHT', -10, 0)
end

function ActionBars.KeybindModeActive()
	return active
end

function ActionBars.SetKeybindMode(wanted)
	if active == wanted then return end
	if wanted and (InCombatLockdown() or not BUI.IsModuleEnabled('actionBars')) then
		return BUI.Print('Keybind mode needs the Action Bars module enabled and no combat.')
	end

	if not capture then CreateFrames() end
	active = wanted
	SetHovered(nil)
	ActionBars.SetClickThroughSuspended(active)
	PrepareButtons()

	local red, green, blue = BUILib.Theme.GetAccent()
	Pixel.ApplyBorder(highlight, 2, red, green, blue, 1)
	capture:EnableKeyboard(active)
	capture:SetPropagateKeyboardInput(not active)
	capture:SetShown(active)
	banner:SetShown(active)
	ActionBars.RefreshFade()
end

function ActionBars.ToggleKeybindMode()
	ActionBars.SetKeybindMode(not active)
end

BUI.Events:Register('PLAYER_REGEN_DISABLED', 'ActionBars.KeybindMode', function() ActionBars.SetKeybindMode(false) end)
