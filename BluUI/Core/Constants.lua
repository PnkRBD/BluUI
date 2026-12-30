local _, BUI = ...

BUI.C = {}

BUI.C.BASE_MEDIA_PATH = [[Interface\AddOns\BluUI\Media\]]
BUI.C.MEDIA_PATH = BUI.C.BASE_MEDIA_PATH .. [[Textures\]]
BUI.C.FONT_PATH = BUI.C.BASE_MEDIA_PATH .. [[Fonts\gotham_narrow_ultra.ttf]]
BUI.C.ICON_PATH = BUI.C.BASE_MEDIA_PATH .. [[Icon\logo_tiny]]
BUI.C.ROUND_ICON_PATH = BUI.C.BASE_MEDIA_PATH .. [[Icon\logo_tiny_round]]
BUI.C.MEDIUM_ICON_PATH = BUI.C.BASE_MEDIA_PATH .. [[Icon\logo_medium]]
BUI.C.LOGO_PATH = BUI.C.BASE_MEDIA_PATH .. [[Icon\logo_small]]
BUI.C.BLIZZARD_FONT = [[Fonts\FRIZQT__.TTF]]

BUI.C.FALLBACK_TEXTURE = [[Interface\Buttons\WHITE8X8]]
BUI.C.RAID_ICON_TEXTURE = [[Interface\TargetingFrame\UI-RaidTargetingIcons]]
BUI.C.FADE_TEXTURE = BUI.C.MEDIA_PATH .. 'bui_fade.tga'

BUI.C.COLOR_PINK = 'FD008B'
BUI.C.COLOR_BRAND = '6D00FD'
BUI.C.CHAT_PREFIX = '|cff' .. BUI.C.COLOR_BRAND .. 'BluUI:|r '

BUI.C.DEFAULT_FONT = 'Gotham Narrow Ultra'
BUI.C.WINDOW_FONT = 'Expressway'
BUI.C.DEFAULT_TEXTURE = 'Solid'
BUI.C.GLOBAL_OPTION = 'GLOBAL'

BUI.C.ANCHOR_POINT_OPTIONS = {
	{ value = 'TOPLEFT', text = 'Top Left' },
	{ value = 'TOP', text = 'Top Center' },
	{ value = 'TOPRIGHT', text = 'Top Right' },
	{ value = 'LEFT', text = 'Center Left' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'RIGHT', text = 'Center Right' },
	{ value = 'BOTTOMLEFT', text = 'Bottom Left' },
	{ value = 'BOTTOM', text = 'Bottom Center' },
	{ value = 'BOTTOMRIGHT', text = 'Bottom Right' },
}

BUI.C.ANCHOR_POINT_OPTIONS_SHORT = {
	{ value = 'TOPLEFT', text = 'Top Left' },
	{ value = 'TOP', text = 'Top' },
	{ value = 'TOPRIGHT', text = 'Top Right' },
	{ value = 'LEFT', text = 'Left' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'RIGHT', text = 'Right' },
	{ value = 'BOTTOMLEFT', text = 'Bottom Left' },
	{ value = 'BOTTOM', text = 'Bottom' },
	{ value = 'BOTTOMRIGHT', text = 'Bottom Right' },
}

local function InsideAndOutside(insidePrefix, outsidePrefix)
	local inside, outside = {}, {}
	for _, point in ipairs(BUI.C.ANCHOR_POINT_OPTIONS_SHORT) do
		if point.value == 'CENTER' then
			inside[#inside + 1] = CopyTable(point)
		else
			inside[#inside + 1] = { value = insidePrefix .. point.value, text = 'Inside ' .. point.text }
			outside[#outside + 1] = { value = outsidePrefix .. point.value, text = 'Outside ' .. point.text }
		end
	end

	tAppendAll(inside, outside)
	return inside
end

-- yes these are saved differently, no we can't change it now
BUI.C.TEXT_PLACEMENT_OPTIONS = InsideAndOutside('', 'OUTSIDE_')
BUI.C.ANCHOR_PLACEMENT_OPTIONS = InsideAndOutside('INSIDE_', '')

BUI.C.TEXT_OR_ICON_OPTIONS = {
	{ value = 'text', text = 'Text' },
	{ value = 'icon', text = 'Icon' },
}

BUI.C.STRATA_OPTIONS = {
	{ value = 'BACKGROUND', text = 'Background' },
	{ value = 'LOW', text = 'Low' },
	{ value = 'MEDIUM', text = 'Medium' },
	{ value = 'HIGH', text = 'High' },
	{ value = 'DIALOG', text = 'Dialog' },
	{ value = 'TOOLTIP', text = 'Tooltip' },
}

BUI.C.ROW_GROWTH_OPTIONS = {
	{ value = 'Up', text = 'Up' },
	{ value = 'Down', text = 'Down' },
}

local FONTS = {
	{ file = 'PTSansNarrow', name = 'PT Sans Narrow' },
	{ file = 'Accidental Presidency', name = 'Accidental Presidency' },
	{ file = 'Expressway', name = 'Expressway' },
	{ file = 'gotham_narrow_ultra', name = 'Gotham Narrow Ultra' },
	{ file = 'gotham_narrow_ultra_french', name = 'Gotham Narrow Ultra FR' },
}

local BAR_TEXTURES = {
	{ file = 'melli', name = 'Melli' },
	{ file = 'solid', name = 'Solid' },
	{ file = 'bui_gradient', name = 'BUI Gradient' },
}

local SharedMedia = LibStub('LibSharedMedia-3.0')

for _, font in ipairs(FONTS) do
	SharedMedia:Register('font', font.name, BUI.C.BASE_MEDIA_PATH .. [[Fonts\]] .. font.file .. '.ttf')
end

for _, texture in ipairs(BAR_TEXTURES) do
	SharedMedia:Register('statusbar', texture.name, BUI.C.MEDIA_PATH .. texture.file .. '.tga')
end
