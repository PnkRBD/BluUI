local BUI = BluUI

local BUILib = BluUI.BUILibClient
local Widget = BUILib.Widget

BUI.SkinningPage = {}

local ICON_SIZE = 22
local ICON_ROOM = 24
local ICON_GAP = 10
local DROPDOWN_WIDTH = 170
local BUTTON_ROOM = 150
local RELOAD_SKINS = { chat = true, objectivetracker = true }
local POSITION_MODES = {
	{ value = 'remember', text = 'Remember' },
	{ value = 'session', text = 'Keep until reload' },
	{ value = 'reset', text = 'Reset when closed' },
}

local Window, Repaint = BUI.OptionsKit.Window, BUI.OptionsKit.Repaint

local function RowIcon(ui, row, glyph, tip, onClick, active)
	local window = Window()
	local button = CreateFrame('Button', nil, row)
	button:SetSize(ICON_SIZE, ICON_SIZE)
	local icon = ui.Glyph(button, glyph, 13, 'muted')
	icon:SetPoint('CENTER')
	local function Paint() window:Paint(icon, active and active() and 'accent' or 'muted') end
	window:Bind(button, Paint)
	button:SetScript('OnEnter', function(self)
		window:Paint(icon, 'text')
		Widget.ShowTip(self, tip)
	end)
	button:SetScript('OnLeave', function()
		Paint()
		Widget.HideTip()
	end)
	button:SetScript('OnClick', function()
		onClick()
		Paint()
	end)
	return button
end

local function AddFrames(ui, board)
	local MoveFrames = BUI.MoveFrames
	board:AddCaption('Blizzard frames', 'Click and hold on a Blizzard window to drag it, and choose what happens to it once you let go.')
	if MoveFrames.blockedBy then
		board:AddRow('Handled by ' .. MoveFrames.blockedBy, MoveFrames.blockedBy .. ' is loaded, so BluUI leaves frame moving to it')
		return
	end
	local config = MoveFrames.GetConfig()
	board:AddSwitchRow('Movable frames', 'Drag Blizzard windows by clicking and holding on them', function() return config.enabled end, function(enabled) MoveFrames.SetEnabled(enabled) end)
	local mode = board:AddRow('After a move', 'What happens to a window once you let go, toasts and popups always keep their spot', DROPDOWN_WIDTH)
	ui.Menu(mode, DROPDOWN_WIDTH, {
		entries = POSITION_MODES,
		get = function() return config.positionMode end,
		set = function(value) config.positionMode = value end,
	}):SetPoint('RIGHT', -ui.ROW_INSET, 0)
	local saved = board:AddRow('Saved positions', 'Put every window back where Blizzard puts it', BUTTON_ROOM)
	ui.Button(saved, 'Reset positions', 'control', function() MoveFrames.ResetPositions() end):SetPoint('RIGHT', -ui.ROW_INSET, 0)
end

local function ConfirmReload(info)
	BUILib.Modals.Confirm({
		parent = Window().frame,
		title = 'Reload recommended',
		message = info.name .. ' skin is now off, but some of its hooks only release on an interface reload.\n\nReload now for a 100% default ' .. info.name .. '?',
		confirmText = 'Reload now', cancelText = 'Later',
		onConfirm = BUI.Reload,
	})
end
BUI.SkinningPage.ConfirmReload = ConfirmReload

local function AllSkins(order, enabled)
	for _, id in ipairs(order) do
		if (BUI.Skinning.IsSkinEnabled(id) and true or false) ~= enabled then return false end
	end
	return true
end

local function AddSkins(ui, board)
	local Skin = BUI.Skinning
	local registry, order = Skin.GetSkinRegistry()

	board:AddCaption('Skins', 'Hover a name for what it covers. Skins added in an update start off and are marked new.', {
		{ text = 'All off', icon = 'check', active = function() return AllSkins(order, false) end, onClick = function()
			Skin.SetAllSkinsEnabled(false)
			Repaint()
		end },
		{ text = 'All on', icon = 'check', active = function() return AllSkins(order, true) end, onClick = function()
			Skin.SetAllSkinsEnabled(true)
			Repaint()
		end },
	})
	for _, id in ipairs(order) do
		local info = registry[id]
		local tag
		local icons = (info.unlock and 1 or 0) + ((info.page or info.settings) and 1 or 0)
		local switch, row, title = board:AddSwitchRow(info.name, info.description, function() return Skin.IsSkinEnabled(id) end, function(enabled)
			Skin.SetSkinEnabled(id, enabled)
			Repaint()
			if tag then tag:Hide() end
			if not enabled and RELOAD_SKINS[id] then ConfirmReload(info) end
		end, icons * ICON_ROOM)
		local mark = Skin.IsSkinNew(id) and 'NEW' or info.newLook and 'NEW LOOK'
		if mark then
			local text = ui.Text(row, mark, 9, mark == 'NEW' and 'accent' or 'positive')
			text:SetPoint('LEFT', title, 'LEFT', math.ceil(title:GetStringWidth()) + 6, 0)
			if mark == 'NEW' then tag = text end
		end
		local cog
		if info.page then
			cog = RowIcon(ui, row, 'cog', 'Settings', function() BUI.PageEngine.NavigateToID(info.page) end)
		elseif info.settings then
			local popover = { title = info.name, options = info.settings }
			cog = RowIcon(ui, row, 'cog', 'Settings', function() ui.Popover(cog, popover, Repaint) end)
		end
		if cog then cog:SetPoint('RIGHT', switch, 'LEFT', -ICON_GAP, 0) end
		if info.unlock then
			local eye = RowIcon(ui, row, 'eye', info.unlock.tooltip, function() info.unlock.set(not info.unlock.get()) end, info.unlock.get)
			eye:SetPoint('RIGHT', cog or switch, 'LEFT', cog and 0 or -ICON_GAP, 0)
		end
	end

	local windowFrame = Window().frame
	if not windowFrame._buiSkinUnlockHooked then
		windowFrame._buiSkinUnlockHooked = true
		windowFrame:HookScript('OnHide', function()
			for _, info in pairs(registry) do
				if info.unlock and info.unlock.get() then info.unlock.set(false) end
			end
			Repaint()
		end)
	end
end

function BUI.SkinningPage.Sections(ui, _, parent, width)
	local board = ui.Board(parent, width, {
		stacked = true,
		compact = true,
		title = 'Skinning',
		description = 'Move Blizzard windows and give them the BluUI look. Hover a name for what it covers.',
	})
	AddFrames(ui, board)
	AddSkins(ui, board)
	return { board }
end
