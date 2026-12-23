local _, BUI = ...

local Scale = {}
BUI.Scale = Scale

local PRESETS = {
	{ key = '1080p', value = 768 / 1080 },
	{ key = '1440p', value = 768 / 1440 },
	{ key = '4K', value = 768 / 2160 },
}
local SAME_SCALE = 0.000001

local buttons

local function SavedScale()
	return BUI.GetDB().uiScale.scale
end

local function PresetFor(scale)
	for _, preset in ipairs(PRESETS) do
		if BUI.ApproxEqual(scale, preset.value) then return preset.key end
	end
end

-- a profile change gets here before the window is ever opened
function Scale.SyncButtons()
	if not buttons then return end
	local scale = SavedScale()
	local active = scale and (PresetFor(scale) or 'Custom')
	for _, preset in ipairs(PRESETS) do buttons[preset.key]:SetActive(preset.key == active) end
	buttons.Custom:SetActive(active == 'Custom')
end

local function Apply(scale)
	BUI.GetDB().uiScale.scale = scale
	if InCombatLockdown() then BUI.Print('Scale will apply after combat.') end
	BUI.ApplyScale()
	Scale.SyncButtons()
end

local function Describe(value, Format)
	local width, height = GetPhysicalScreenSize()
	local perfect = BUI.Pixel.PerfectScale()
	if BUI.ApproxEqual(value, perfect, SAME_SCALE) then return ('Pixel perfect for %d x %d'):format(width, height) end
	local key = PresetFor(value)
	if key then return 'The ' .. key .. ' preset' end
	return ('Pixel perfect for %d x %d is %s'):format(width, height, Format(perfect))
end

local function ShowCustomDialog()
	local lowest, highest = BUI.ScaleBounds()
	local choices = { { label = 'Pixel perfect', value = BUI.Pixel.PerfectScale() } }
	for _, preset in ipairs(PRESETS) do table.insert(choices, { label = preset.key, value = preset.value }) end
	BUI.Modals.Number({
		parent = BUI.PageEngine.frame,
		title = 'Custom scale',
		message = 'Type the exact value or drag the slider. Lower numbers make the interface smaller.',
		value = SavedScale() or BUI.ClampedUIScale(),
		min = lowest,
		max = highest,
		decimals = 8,
		presets = choices,
		hint = Describe,
		confirmText = 'Apply',
		onConfirm = Apply,
	})
end

function Scale.GetFooterButtons()
	local footer = {}
	for _, preset in ipairs(PRESETS) do
		table.insert(footer, { key = preset.key, text = preset.key .. ' Scale', indicator = true, callback = function() Apply(preset.value) end })
	end
	table.insert(footer, { key = 'Custom', text = 'Custom', indicator = true, callback = ShowCustomDialog })
	table.insert(footer, { key = 'finish', text = 'Finish & Reload', callback = BUI.Reload })
	return footer
end

function Scale.SetupButtons(window)
	buttons = window.footerButtons
	Scale.SyncButtons()
end

function Scale.Reset()
	Apply(BUI.ClampedUIScale())
end

-- something else changed it, put ours back
local function ProtectScale()
	if BUI._applyingScale or InCombatLockdown() then return end
	if not BUI.ApproxEqual(UIParent:GetScale(), BUI.AppliedUIScale()) then BUI.ApplyScale() end
end

for _, event in ipairs({ 'UI_SCALE_CHANGED', 'DISPLAY_SIZE_CHANGED', 'PLAYER_REGEN_ENABLED' }) do
	BUI.Events:Register(event, 'Scale.Protect', ProtectScale)
end
