local BUI = BluUI
local BUILib = BUI.BUILibClient
local Kit = BUI.OptionsKit

local LIST = { rows = 8, pad = 6, radius = 8, drop = 4, minWidth = 260 }
local ROW = { height = 28, icon = 18, iconX = 10, textX = 36 }
local MIN_LETTERS = 2
-- let them finish typing first
local TYPING_PAUSE = 0.2

local function ResultRow(ui, list, index)
	local row = CreateFrame('Button', nil, list)
	row:SetHeight(ROW.height)
	row:SetPoint('TOPLEFT', LIST.pad, -(LIST.pad + (index - 1) * ROW.height))
	row:SetPoint('RIGHT', -LIST.pad, 0)
	ui.Hover(row, true)

	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(ROW.icon, ROW.icon)
	row.icon:SetPoint('LEFT', ROW.iconX, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.label = ui.Text(row, '', 12, 'text')
	row.label:SetPoint('LEFT', ROW.textX, 0)
	row.label:SetPoint('RIGHT', -ROW.iconX, 0)
	row.label:SetWordWrap(false)
	return row
end

local function ResultList(ui, box, onPick)
	local window = Kit.Window()
	local list = CreateFrame('Frame', nil, window.frame)
	list:SetFrameStrata(BUILib.GetPopupStrata())
	list:SetFrameLevel(BUILib.GetPopupLevel())
	list:SetPoint('TOPRIGHT', box, 'BOTTOMRIGHT', 0, -LIST.drop)
	list:SetWidth(math.max(box:GetWidth(), LIST.minWidth))
	list:EnableMouse(true)
	list:Hide()
	ui.RoundBox(list, LIST.radius, 'card', 'cardEdge')

	local rows = {}
	for index = 1, LIST.rows do
		local row = ResultRow(ui, list, index)
		row:SetScript('OnClick', function() onPick(row.hit) end)
		rows[index] = row
	end

	function list:ShowHits(hits)
		for index, row in ipairs(rows) do
			local hit = hits[index]
			row.hit = hit
			row:SetShown(hit ~= nil)
			if hit then
				row.icon:SetTexture(hit.icon)
				row.label:SetText(hit.name)
			end
		end
		self:SetHeight(LIST.pad * 2 + math.min(#hits, LIST.rows) * ROW.height)
		self:SetShown(#hits > 0)
	end
	return list
end

local function Search(text, spellsOnly)
	local hits = BUI.Lookup.SearchSpellsAndItems(text)
	if not spellsOnly then return hits end
	return tFilter(hits, function(hit) return not hit.isItem end, true)
end

function BUI.SpellSearch(ui, parent, width, options)
	local hits = {}
	local isEnterPressed = false
	local box, list, timer

	local function Forget()
		hits = {}
		list:Hide()
	end

	local function Pick(hit)
		Forget()
		box.edit:SetText('')
		box.edit:ClearFocus()
		options.onPick(hit)
	end

	-- the box also hands its text over when you click away, only enter counts
	local function Submit(text)
		if not isEnterPressed or text == '' then return end
		local best = hits[1] or Search(text, options.spellsOnly)[1]
		if best then Pick(best) end
	end

	box = ui.Input(parent, width, { placeholder = 'Search...', get = function() return '' end, set = Submit })
	list = ResultList(ui, box, Pick)

	local edit = box.edit
	edit:HookScript('OnKeyDown', function(_, key) isEnterPressed = key == 'ENTER' or key == 'NUMPADENTER' end)
	edit:HookScript('OnTextChanged', function(_, userInput)
		if not userInput then return end

		if timer then timer:Cancel() end
		local text = edit:GetText()
		if #text < MIN_LETTERS then return Forget() end
		timer = C_Timer.NewTimer(TYPING_PAUSE, function()
			if not edit:HasFocus() then return end
			hits = Search(text, options.spellsOnly)
			list:ShowHits(hits)
		end)
	end)
	edit:HookScript('OnEditFocusLost', function()
		isEnterPressed = false
		if not list:IsMouseOver() then list:Hide() end
	end)
	edit:HookScript('OnEscapePressed', function() list:Hide() end)
	box:HookScript('OnHide', function() list:Hide() end)
	return box
end
