local BUI = BluUI
local BUILib = BUI.BUILibClient
local Kit = BUI.OptionsKit
local Repaint = Kit.Repaint

local ICON = { glyph = 13, room = 24, gap = 10 }
-- these leave something behind when you turn them off
local RELOAD_SKINS = { chat = true, objectivetracker = true }
local POSITION_MODES = {
	{ value = 'remember', text = 'Remember' },
	{ value = 'session', text = 'Keep until reload' },
	{ value = 'reset', text = 'Reset when closed' },
}

local isWatchingWindow = false

BUI.SkinningPage = {}

function BUI.SkinningPage.ConfirmReload(skin)
	BUILib.Modals.Confirm({
		parent = Kit.Window().frame,
		title = 'Reload recommended',
		message = skin.name .. ' skin is now off, but some of its hooks only release on an interface reload.\n\nReload now for a 100% default ' .. skin.name .. '?',
		confirmText = 'Reload now', cancelText = 'Later',
		onConfirm = BUI.Reload,
	})
end

local function AddFrames(board)
	local MoveFrames = BUI.MoveFrames
	board:AddCaption('Blizzard frames', 'Click and hold on a Blizzard window to drag it, and choose what happens to it once you let go.')
	if MoveFrames.blockedBy then
		board:AddRow('Handled by ' .. MoveFrames.blockedBy, MoveFrames.blockedBy .. ' is loaded, so BluUI leaves frame moving to it')
		return
	end

	local settings = MoveFrames.GetConfig()
	board:AddSwitchRow('Movable frames', 'Drag Blizzard windows by clicking and holding on them',
		function() return settings.enabled end, MoveFrames.SetEnabled)
	board:AddTools('After a move', 'What happens to a window once you let go, toasts and popups always keep their spot', {
		Kit.Menu(settings, 'positionMode', POSITION_MODES, 170),
	})
	board:AddTools('Saved positions', 'Put every window back where Blizzard puts it', {
		{ text = 'Reset positions', style = 'control', onClick = MoveFrames.ResetPositions },
	})
end

local function AreAll(order, enabled)
	for _, id in ipairs(order) do
		if BUI.Skinning.IsSkinEnabled(id) ~= enabled then return false end
	end
	return true
end

local function AllButton(text, order, enabled)
	return {
		text = text, icon = 'check',
		active = function() return AreAll(order, enabled) end,
		onClick = function()
			BUI.Skinning.SetAllSkinsEnabled(enabled)
			Repaint()
		end,
	}
end

local function RowIcon(ui, row, name, tip, onClick, isActive)
	local button
	local function Paint()
		Kit.Window():Paint(button.glyph, isActive and isActive() and 'accent' or 'muted')
	end

	button = ui.IconButton(row, name, tip, function()
		onClick()
		Paint()
	end, 'text')
	button.glyph:SetSize(ICON.glyph, ICON.glyph)
	button:HookScript('OnLeave', Paint)
	return ui.Bind(button, Paint)
end

local function SettingsIcon(ui, row, skin)
	local cog
	local function Open()
		if skin.page then return BUI.PageEngine.NavigateToID(skin.page) end
		ui.Popover(cog, { title = skin.name, options = skin.settings }, Repaint)
	end
	cog = RowIcon(ui, row, 'cog', 'Settings', Open)
	return cog
end

local function UnlockIcon(ui, row, unlock)
	return RowIcon(ui, row, 'eye', unlock.tooltip, function() unlock.set(not unlock.get()) end, unlock.get)
end

local function AddMark(ui, row, title, text, role)
	local mark = ui.Text(row, text, 9, role)
	mark:SetPoint('LEFT', title, 'LEFT', math.ceil(title:GetStringWidth()) + 6, 0)
	return mark
end

local function AddSkin(ui, board, id, skin)
	local Skin = BUI.Skinning
	local hasSettings = skin.page or skin.settings
	local iconCount = (skin.unlock and 1 or 0) + (hasSettings and 1 or 0)
	local newMark
	local switch, row, title = board:AddSwitchRow(skin.name, skin.description, function() return Skin.IsSkinEnabled(id) end, function(enabled)
		Skin.SetSkinEnabled(id, enabled)
		Repaint()
		if newMark then newMark:Hide() end
		if not enabled and RELOAD_SKINS[id] then BUI.SkinningPage.ConfirmReload(skin) end
	end, iconCount * ICON.room)

	if Skin.IsSkinNew(id) then
		newMark = AddMark(ui, row, title, 'NEW', 'accent')
	elseif skin.newLook then
		AddMark(ui, row, title, 'NEW LOOK', 'positive')
	end

	local anchor, gap = switch, ICON.gap
	if hasSettings then
		local cog = SettingsIcon(ui, row, skin)
		cog:SetPoint('RIGHT', anchor, 'LEFT', -gap, 0)
		anchor, gap = cog, 0
	end
	if skin.unlock then UnlockIcon(ui, row, skin.unlock):SetPoint('RIGHT', anchor, 'LEFT', -gap, 0) end
end

-- people close the window with things still unlocked
local function LockOnClose(registry)
	if isWatchingWindow then return end

	isWatchingWindow = true
	Kit.Window().frame:HookScript('OnHide', function()
		for _, skin in pairs(registry) do
			if skin.unlock and skin.unlock.get() then skin.unlock.set(false) end
		end
		Repaint()
	end)
end

function BUI.SkinningPage.Sections(ui, _, parent, width)
	local registry, order = BUI.Skinning.GetSkinRegistry()
	local board = ui.Board(parent, width, {
		compact = true,
		title = 'Skinning',
		description = 'Move Blizzard windows and give them the BluUI look. Hover a name for what it covers.',
	})
	AddFrames(board)

	board:AddCaption('Skins', 'Hover a name for what it covers. Skins added in an update start off and are marked new.', {
		AllButton('All off', order, false),
		AllButton('All on', order, true),
	})
	for _, id in ipairs(order) do AddSkin(ui, board, id, registry[id]) end
	LockOnClose(registry)
	return { board }
end
