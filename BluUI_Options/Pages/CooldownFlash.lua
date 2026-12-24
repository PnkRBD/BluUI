local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local CooldownFlash = BUI.CooldownFlash

local PAGE_WIDTH = 960
local MENU_WIDTH = 150
local SEARCH_WIDTH = 220

local GLOWS = {
	{ value = 'both', text = 'Ring and sweep' },
	{ value = 'ring', text = 'Ring' },
	{ value = 'sweep', text = 'Sweep' },
	{ value = 'none', text = 'None' },
}
local DESCRIPTION = 'Saved for %s. Cooldowns flash when they are ready, buffs from the CDM buff viewer flash when they fall off. They flash in this order, drag a row to reorder it.'

local Kit = BUI.OptionsKit
local DEFAULTS = CooldownFlash.ENTRY_DEFAULTS
local fonts, sounds

-- the spells sit in a list, so there's no profile default to reset to
local function Option(entry, label, key, extra)
	local option = Kit.Option(entry, label, key, extra)
	option.default = function() return DEFAULTS[key] end
	return option
end

local function GlowColor(entry)
	local function Read(color)
		return color[1], color[2], color[3], 1
	end
	return {
		kind = 'swatch',
		tooltip = 'Sweep and glow color',
		get = function() return Read(entry.color) end,
		set = function(red, green, blue) entry.color = { red, green, blue } end,
		default = function() return Read(DEFAULTS.color) end,
	}
end

local function TextColor(entry)
	local function Read(color)
		return color.r, color.g, color.b, color.a
	end
	return {
		kind = 'swatch',
		label = 'Text color',
		opacity = true,
		get = function() return Read(entry.textColor) end,
		set = function(red, green, blue, alpha) entry.textColor = { r = red, g = green, b = blue, a = alpha } end,
		default = function() return Read(DEFAULTS.textColor) end,
	}
end

local function SpellTools(entry, name)
	return {
		GlowColor(entry),
		{ icon = 'text', title = name, options = {
			Option(entry, 'Font', 'font', { entries = fonts, width = MENU_WIDTH }),
			TextColor(entry),
			Option(entry, 'Text', 'text', { kind = 'input', placeholder = name }),
			Option(entry, 'Text size', 'textSize', { min = 10, max = 48, step = 1 }),
			Option(entry, 'Show text', 'showText', { separator = true }),
		} },
		{ icon = 'sound', title = name, options = {
			Option(entry, 'Sound', 'sound', { entries = sounds, onChange = function() BUI.PlaySoundByName(entry.sound) end }),
			Option(entry, 'Spoken text', 'ttsText', { kind = 'input', placeholder = name, separator = true }),
			Option(entry, 'Say it', 'tts'),
		} },
		{ title = name, options = {
			Option(entry, 'Size', 'size', { min = 24, max = 96, step = 1 }),
			Option(entry, 'Opacity', 'opacity', { min = 10, max = 100, step = 5 }),
			Option(entry, 'Stay for seconds', 'holdSeconds', { min = 0.5, max = 10, step = 0.5 }),
			Option(entry, 'Glow', 'glow', { entries = GLOWS, separator = true }),
			Option(entry, 'Show icon', 'showIcon'),
		} },
		{ icon = 'eye', slot = 'toggle', tooltip = 'Flash it now', onClick = function() CooldownFlash.FlashNow(entry.id) end },
		Kit.Toggle(entry, nil, 'enabled'),
		{
			slot = 'erase',
			icon = 'x',
			size = Layout.ERASE_SIZE,
			hover = 'danger',
			tooltip = 'Remove ' .. name,
			onClick = function()
				CooldownFlash.RemoveSpell(entry.id)
				Kit.RebuildPage()
			end,
		},
	}
end

local function AddSearchRow(ui, board)
	local row = board:AddRow('Add a spell or buff', 'Name, ID or link', SEARCH_WIDTH)
	local search = BUI.SpellSearch(ui, row, SEARCH_WIDTH, {
		spellsOnly = true,
		onPick = function(hit)
			if CooldownFlash.AddSpell(hit.id) then Kit.RebuildPage() end
		end,
	})
	search:SetPoint('RIGHT', -ui.ROW_INSET, 0)
end

local function SpellsBoard(ui, parent, width, page)
	local entries = CopyTable(CooldownFlash.GetSpells(), true)
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		title = 'Spells',
		description = DESCRIPTION:format(CooldownFlash.ListLabel()),
	}))
	AddSearchRow(ui, board)

	board:DragList(function(index, delta, count)
		Layout.ShiftBlock(entries, index, delta, count)
		page:Resize()
	end, function()
		CooldownFlash.ReorderSpells(entries)
	end)
	for _, entry in ipairs(entries) do
		local name = C_Spell.GetSpellName(entry.id) or ('Spell ' .. entry.id)
		board:AddDragTools(name, 'Spell ' .. entry.id, C_Spell.GetSpellTexture(entry.id), SpellTools(entry, name), CooldownFlash.Refresh)
	end
	if #entries == 0 then board:AddRow('Nothing yet', 'Search above to add a spell') end
	return board
end

BUI.PageEngine.RegisterPage('cooldownFlash', {
	title = 'Cooldown Flash',
	buttonText = 'Cooldown Flash',
	hidden = true,
	navParent = 'auras',
	OnBuild = function(pageFrame)
		fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		sounds = BUI.BuildSoundDropdownItems()
		local page = Layout.Page(pageFrame, PAGE_WIDTH)
		Layout.TablePage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'Cooldown Flash',
			placeholder = 'Search cooldown flash...',
			back = { label = 'Weaker Auras', onClick = function() BUI.PageEngine.NavigateToID('auras') end },
			tabs = { { label = 'Cooldown Flash', build = function(ui, _, parent, width, page)
				return { SpellsBoard(ui, parent, width, page) }
			end } },
		})
		pageFrame._page = page
		page:AutoRefresh()
	end,
})
