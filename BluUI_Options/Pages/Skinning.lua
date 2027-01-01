local BUI = BluUI
local BUILib = BUI.BUILibClient
local Kit = BUI.OptionsKit

local GROUPS = {
	{ title = 'Character', skins = {
		'characterFrame', 'inspect', 'spellbook', 'professions', 'collections', 'achievements', 'dressup', 'transmog', 'barbershop',
		'itemupgrade', 'itemsocketing', 'iteminteraction', 'currencyManager', 'currencytransfer', 'reputationManager', 'experiencebar',
	} },
	{ title = 'Dungeons', skins = {
		'groupfinder', 'premadegroups', 'journeys', 'greatvault', 'delves', 'queuepopups', 'readycheck', 'instanceabandon',
		'deathrecap', 'pvpmatch', 'petBattle', 'portalManager',
	} },
	{ title = 'Loot', skins = { 'lootwindow', 'grouploot', 'loothistory', 'bonusroll', 'alerts' } },
	{ title = 'Shops', skins = {
		'auctionhouse', 'merchant', 'mail', 'trade', 'trainer', 'tradingpost', 'catalogshop', 'travel', 'petstable',
	} },
	{ title = 'Quests', skins = {
		'worldmap', 'objectivetracker', 'questdialogs', 'playerchoice', 'questoverlay', 'talkinghead', 'landingpage', 'housing',
	} },
	{ title = 'People', skins = {
		'chat', 'chatpanels', 'friends', 'bnetToast', 'guild', 'guildinvite', 'petition', 'guildregistrar', 'tabard',
	} },
	{ title = 'Game', skins = {
		'gameMenu', 'microbuttons', 'systempanels', 'cooldownmanager', 'menus', 'staticpopup', 'tooltips', 'calendar', 'clock',
		'mirrortimers', 'help', 'splash',
	} },
}
local KEEP_SPOT = {
	{ value = 'remember', text = 'Always' },
	{ value = 'session', text = 'Until you reload' },
	{ value = 'reset', text = 'Until you close it' },
}
-- these leave something behind when you turn them off
local RELOAD_SKINS = { chat = true, objectivetracker = true }

local SUMMARY_POSITION = { noCenter = true, noAnchor = true, fields = { posX = 'offsetX', posY = 'offsetY' }, onChange = BUI.KeySummary.OnMoved }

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

local function AddWindowDragging(board)
	board:AddCaption('Moving windows')
	local MoveFrames = BUI.MoveFrames
	local name = 'Drag Blizzard windows'
	if MoveFrames.blockedBy then
		board:AddRow(name .. ', handled by ' .. MoveFrames.blockedBy, MoveFrames.blockedBy .. ' is loaded, so BluUI leaves moving windows to it')
		return
	end

	local settings = MoveFrames.GetConfig()
	board:AddTools(name, 'Click and hold on a Blizzard window to move it', {
		{ title = name, options = {
			Kit.Option(settings, 'Keep the new spot', 'positionMode', {
				entries = KEEP_SPOT, width = 150, tip = 'Toasts and popups always keep theirs',
			}),
			{ kind = 'button', label = 'Windows you moved', text = 'Put them all back', style = 'control', onClick = MoveFrames.ResetPositions },
		} },
		{ get = function() return settings.enabled end, set = MoveFrames.SetEnabled },
	})
end

local function AddKeySummary(board)
	local settings = BUI.GetDB().keySummary
	board:AddCaption('Mythic+')
	board:AddTools('Summary after a key', 'Time, deaths, numbers, loot and the keys everybody has now. /bui key brings it back', {
		BUI.PositionTool(settings, SUMMARY_POSITION),
		{ icon = 'play', tooltip = 'Show a made up one', onClick = BUI.KeySummary.Try },
		Kit.Toggle(settings, nil, 'enabled'),
	})
	BUI.OnModuleChange('keySummary', Kit.Repaint)
end

local function TurnSkin(id, skin, enabled)
	BUI.Skinning.SetSkinEnabled(id, enabled)
	if not enabled and RELOAD_SKINS[id] then BUI.SkinningPage.ConfirmReload(skin) end
end

local function SkinTools(id, skin, half)
	local tools = {
		half = half,
		{
			get = function() return BUI.Skinning.IsSkinEnabled(id) end,
			set = function(enabled) TurnSkin(id, skin, enabled) end,
		},
	}
	if skin.unlock then table.insert(tools, Mixin({ icon = 'eye' }, skin.unlock)) end
	if skin.page then
		table.insert(tools, { icon = 'cog', tooltip = 'Options', onClick = function() BUI.PageEngine.NavigateToID(skin.page) end })
	elseif skin.settings then
		table.insert(tools, { title = skin.name, options = skin.settings })
	end
	return tools
end

local function AddSkin(ui, board, id, skin, half)
	local row, title = board:AddTools(skin.name, skin.description, SkinTools(id, skin, half), skin.settings and Kit.Repaint)
	if not BUI.Skinning.IsSkinNew(id) then return end

	local mark = ui.Text(row, 'NEW', 9, 'accent')
	mark:SetPoint('LEFT', title, 'LEFT', math.ceil(title:GetStringWidth()) + 6, 0)
	ui.Bind(mark, function() mark:SetShown(BUI.Skinning.IsSkinNew(id)) end)
end

local function AddGroup(ui, board, group, registry, order)
	-- the whole list comes by name, so a group is the ones of it that are in there
	local isInGroup = tInvert(group.skins)
	local skins = tFilter(order, function(id) return isInGroup[id] ~= nil end, true)

	local function CountOn()
		local on = 0
		for _, id in ipairs(skins) do
			if BUI.Skinning.IsSkinEnabled(id) then on = on + 1 end
		end
		return on
	end

	board:AddSwitchCaption(group.title, function() return CountOn() > 0 end, function(enabled)
		for _, id in ipairs(skins) do
			if BUI.Skinning.IsSkinEnabled(id) ~= enabled then TurnSkin(id, registry[id], enabled) end
		end
		Kit.Repaint()
	end, function()
		local on = CountOn()
		return on < #skins and ('%d of %d'):format(on, #skins) or ''
	end)

	for index = 1, #skins, 2 do
		local first, second = skins[index], skins[index + 1]
		local left, right, line = board:AddHalves()
		AddSkin(ui, board, first, registry[first], left)
		line:SetShown(second ~= nil)
		if second then AddSkin(ui, board, second, registry[second], right) end
	end
end

-- people close the window with things still unlocked
local function LockOnClose(registry)
	if isWatchingWindow then return end

	isWatchingWindow = true
	Kit.Window().frame:HookScript('OnHide', function()
		for _, skin in pairs(registry) do
			if skin.unlock and skin.unlock.get() then skin.unlock.set(false) end
		end
		Kit.Repaint()
	end)
end

function BUI.SkinningPage.Sections(ui, _, parent, width)
	local registry, order = BUI.Skinning.GetSkinRegistry()
	local board = ui.Board(parent, width, {
		compact = true,
		compactRow = 30,
		title = 'Skinning',
		description = "The BluUI look for Blizzard's windows. Hover a name for what it covers, ones added in an update start off and say new.",
	})
	AddWindowDragging(board)
	AddKeySummary(board)
	for _, group in ipairs(GROUPS) do AddGroup(ui, board, group, registry, order) end
	LockOnClose(registry)
	return { board }
end
