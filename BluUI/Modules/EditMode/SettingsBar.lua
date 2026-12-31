local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel

-- what the small bar turns into with the cog: words for what you can change, the rows on top of it
local BAR = { pad = 6, room = 6, cog = 8, least = 330 }
local WORD = { height = 28, text = Panel.TEXT.label, pad = 10, line = 8 }
local COG_LINE = 6
local ROWS_PAD = 4
local PLACE = 'Place'

local bar, rows
local tabs = {}
-- stays the same when you pick another piece, as long as that one has it too
local wantedTab = ''
-- finding out takes a read of everything we ship for it, so that's once for every piece you pick
local asked, canReset

local function NewTab()
	local tab
	tab = Panel.WordButton(bar, WORD, '', function()
		wantedTab = tab.name
		EditMode.RefreshSettingsBar()
	end)
	tab.line = Panel.OnLine(tab, WORD.line)
	return tab
end

local function Build()
	bar = EditMode.NewSmallBar()
	Panel.OnLine(bar.cog, COG_LINE)
	bar.cog:SetPoint('RIGHT', -BAR.cog / 2, 0)
	bar.cogSplit:SetPoint('RIGHT', bar.cog, 'LEFT', -BAR.room, 0)
	bar.defaults = Panel.WordButton(bar, WORD, 'Defaults', function()
		EditMode.Change(EditMode.selected, function(thing) thing:Reset() end)
	end)
	bar.more = Panel.WordButton(bar, WORD, 'All settings', EditMode.OpenPage)

	rows = CreateFrame('Frame', nil, bar)
	rows:EnableMouse(true)
	Panel.DarkBack(rows, true)
	BUI.Pixel.SetBorderColor(rows, unpack(EditMode.PLUM_EDGE))
end

-- where it sits is always the last one
local function TabNames(thing)
	local names = {}
	for index, group in ipairs(thing.knobs or {}) do names[index] = group.name end
	table.insert(names, PLACE)
	return names
end

local function CanReset(thing)
	if thing ~= asked then asked, canReset = thing, thing:CanReset() end
	return canReset
end

local function LineUp(thing, names, current)
	local pieces = {}
	for index, name in ipairs(names) do
		local tab = BUI.Tools.PoolGet(tabs, index, NewTab)
		tab.name = name
		tab.SetWord(name)
		tab.line:SetShown(name == current)
		tab:Show()
		pieces[index] = tab
	end
	BUI.Tools.PoolHideFrom(tabs, #names + 1)

	bar.defaults:SetShown(CanReset(thing))
	tAppendAll(pieces, { BAR.room, bar.split, BAR.room, bar.defaults, bar.more, BAR.room * 2 + BAR.cog + bar.cog:GetWidth() })
	Panel.LineUp(bar, pieces, 0, BAR.pad)
	bar:SetWidth(math.max(bar:GetWidth(), BAR.least))
end

local function RowsHeight(count)
	return count * Panel.ROW + ROWS_PAD * 2
end

-- the grey line on top of where it sits is in the list too, that one is no row
local function Stack(list)
	rows:SetHeight(Panel.StackUp(list, ROWS_PAD) + ROWS_PAD)
	local count = 0
	for _, row in ipairs(list) do
		if row.stripe then
			count = count + 1
			row.stripe:SetShown(count % 2 == 1)
			row.Refresh()
		end
	end
end

-- by the longest list, or it jumps around when you go from one word to the next
local function Tallest(thing, placeRows)
	local most = #placeRows
	for _, group in ipairs(thing.knobs or {}) do most = math.max(most, #group) end
	return RowsHeight(most)
end

local function HangRows()
	rows:ClearAllPoints()
	if bar.isUnder then
		rows:SetPoint('TOPLEFT', bar, 'BOTTOMLEFT', 0, 1)
		rows:SetPoint('TOPRIGHT', bar, 'BOTTOMRIGHT', 0, 1)
	else
		rows:SetPoint('BOTTOMLEFT', bar, 'TOPLEFT', 0, -1)
		rows:SetPoint('BOTTOMRIGHT', bar, 'TOPRIGHT', 0, -1)
	end
end

-- where it came up or where you dragged it, as long as you're on the same piece. the arrow keys move the piece, not this
local function StaysPut(thing)
	return bar:IsShown() and bar.thing == thing
end

function EditMode.RefreshSettingsBar()
	local box = EditMode.isTuning and EditMode.SelectedBox()
	if not box then
		if bar then bar:Hide() end
		return
	end
	if not bar then Build() end

	local thing = EditMode.selected
	local names = TabNames(thing)
	local current = tContains(names, wantedTab) and wantedTab or names[1]
	local placeRows = EditMode.PlaceRows(rows, thing)
	LineUp(thing, names, current)
	EditMode.HidePlaceRows()
	EditMode.HideKnobRows()
	Stack(current == PLACE and placeRows or EditMode.KnobRows(rows, thing.knobs[tIndexOf(names, current)]))

	if not StaysPut(thing) then
		bar.thing = thing
		EditMode.PlaceSmallBar(bar, box, Tallest(thing, placeRows))
		HangRows()
	end
	bar:Show()
end
