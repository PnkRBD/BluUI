local BUI = BluUI
local Layout = BUI.BUILibClient.Layout
local Option = BUI.OptionsKit.Option

local RAIL_GROUPS = {
	{ title = 'BluUI', items = {
		{ id = 'theme', label = 'Theme', icon = 'theme' },
		{ id = 'appearance', label = 'Appearance', icon = 'glow' },
		{ id = 'sound', label = 'Sound', icon = 'sound' },
		{ id = 'visibility', label = 'Visibility', icon = 'eye' },
		{ id = 'modules', label = 'Modules', icon = 'modules5' },
		{ id = 'help', label = 'Help', icon = 'question' },
	} },
	{ title = 'Playing', items = {
		{ id = 'combat', label = 'Combat', icon = 'power' },
		{ id = 'automation', label = 'Automation', icon = 'reload' },
		{ id = 'restock', label = 'Restock', icon = 'bag' },
		{ id = 'markers', label = 'Markers', icon = 'markers' },
		{ id = 'celebrations', label = 'Celebrations', icon = 'sparkle' },
	} },
	{ title = 'Blizzard', items = {
		{ id = 'skinning', label = 'Skinning', icon = 'palette' },
		{ id = 'interface', label = 'Interface', icon = 'apps' },
		{ id = 'graphics', label = 'Graphics', icon = 'layout' },
	} },
	{ items = {
		{ id = 'danger', label = 'Danger zone', icon = 'skull' },
	} },
}
-- the search looks these up by number, not in the order of the list above
local TAB_IDS = {
	'appearance', 'sound', 'skinning', 'visibility', 'modules', 'help', 'theme',
	'combat', 'automation', 'markers', 'celebrations', 'interface', 'graphics', 'danger', 'restock',
}
local MENU_WIDTH = 200

local CHANNELS = {
	{ value = 'Master', text = 'Master' },
	{ value = 'SFX', text = 'Sound Effects' },
	{ value = 'Music', text = 'Music' },
	{ value = 'Ambience', text = 'Ambience' },
	{ value = 'Dialog', text = 'Dialog' },
}

local SoundPage = {}

function SoundPage.Sections(ui, _, parent, width)
	local general = BUI.GetDB().general
	local board = ui.Board(parent, width, {
		compact = true,
		title = 'Voice and sound',
		description = 'The voice BluUI speaks with, how loud it is, and the channel its alert sounds play on.',
	})
	board:AddTools('Voice', 'Used for every spoken alert', {
		Option(general, nil, 'ttsVoice', {
			entries = BUI.TTS.BuildVoiceDropdownItems(), width = MENU_WIDTH,
			onChange = function() BUI.TTS.Speak('Voice selected') end,
		}),
	})
	board:AddTools('Volume', 'For spoken alerts', {
		Option(general, nil, 'ttsVolume', { min = 0, max = 100, step = 5, width = 220 }),
	})
	board:AddTools('Alert sound channel', 'Where BluUI alert sounds play', {
		Option(general, nil, 'soundChannel', { entries = CHANNELS, width = MENU_WIDTH }),
	})
	return { board }
end

local PANES = {
	theme = BUI.ThemePage,
	sound = SoundPage,
	modules = BUI.ModulesPage,
	help = BUI.HelpPage,
	appearance = BUI.AppearancePage,
	skinning = BUI.SkinningPage,
	visibility = BUI.VisibilityPage,
	combat = BUI.QualityOfLife.combat,
	automation = BUI.QualityOfLife.automation,
	restock = BUI.RestockPage,
	markers = BUI.MarkersPage,
	celebrations = BUI.QualityOfLife.celebrations,
	interface = BUI.QualityOfLife.interface,
	graphics = BUI.QualityOfLife.graphics,
	danger = BUI.QualityOfLife.danger,
}

BUI.PageEngine.RegisterPage('settings', {
	title = 'Settings',
	icon = 'cog',
	OnBuild = function(pageFrame)
		local page = Layout.Page(pageFrame, 960)
		local rail = Layout.RailPage(page:GetTab(1), { window = BUI.PageEngine.window }, {
			title = 'Settings',
			placeholder = 'Search settings...',
			tabs = TAB_IDS,
			rail = { groups = RAIL_GROUPS },
			build = function(ui, shell, parent, width, item, railPage)
				return PANES[item.id].Sections(ui, shell, parent, width, railPage)
			end,
		})
		pageFrame._page = rail.adapter
		page:AutoRefresh()
	end,
})
