local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel
local Skin = BUI.Skinning
local Kit = Skin.Kit
local Widget = BUI.BUILibClient.Widget

local LIST = { width = 260, height = 560, edge = 12, search = 28, top = 74 }
local ROW = { height = 27, eye = 24 }

local window, content
local rows, headings = {}, {}
-- what you typed in the search box, in small letters
local wanted = ''

-- one you hid with the eye stays in the list, just fainter
local function PaintRow(row)
	local isSelected = EditMode.selected == row.thing
	row.fill:SetShown(isSelected or row:IsMouseOver())
	row.mark:SetShown(isSelected)
	local alpha = EditMode.IsVisible(row.thing) and 1 or 0.4
	row.name:SetAlpha(alpha)
	row.link:SetAlpha(alpha)
	row.eye:SetAlpha(alpha)
end

local function EyeTip(row)
	return EditMode.IsVisible(row.thing) and 'Hide it while you edit' or 'Show it'
end

local function NewEye(row)
	local eye = CreateFrame('Button', nil, row)
	eye:SetSize(ROW.eye, ROW.eye)
	eye:SetPoint('RIGHT', -4, 0)
	Kit.SharpIcon(eye, 'eye', 'text'):SetPoint('CENTER')
	eye:SetScript('OnClick', function()
		EditMode.SetHidden(row.thing, EditMode.IsVisible(row.thing))
		Widget.ShowTip(eye, EyeTip(row))
	end)
	eye:SetScript('OnEnter', function()
		PaintRow(row)
		Widget.ShowTip(eye, EyeTip(row))
	end)
	eye:SetScript('OnLeave', function()
		PaintRow(row)
		Widget.HideTip()
	end)
	return eye
end

local function NewRow()
	local row = CreateFrame('Button', nil, content)
	row:SetHeight(ROW.height)
	row.fill = Kit.Fill(row, 'hover')
	row.fill:SetAllPoints()
	row.mark = Kit.Fill(row, 'text', 'ARTWORK')
	row.mark:SetPoint('TOPLEFT')
	row.mark:SetPoint('BOTTOMLEFT')
	row.mark:SetWidth(2)
	row.eye = NewEye(row)
	row.name = Kit.Text(row, '', Panel.TEXT.label, 'text')
	row.name:SetPoint('LEFT', Panel.INSET, 0)
	row.link = Kit.Text(row, '', Panel.TEXT.heading, 'muted')
	row.link:SetPoint('LEFT', row.name, 'RIGHT', 8, 0)
	row.link:SetPoint('RIGHT', row.eye, 'LEFT', -2, 0)
	row.link:SetWordWrap(false)
	row:SetScript('OnClick', function() EditMode.Select(row.thing) end)
	row:SetScript('OnEnter', PaintRow)
	row:SetScript('OnLeave', PaintRow)
	return row
end

local function Build()
	window = Panel.Window(LIST.width, math.min(LIST.height, UIParent:GetHeight() - LIST.edge * 2), 'Everything on your screen')
	window:SetPoint('TOPLEFT', LIST.edge, -LIST.edge)
	local search = Kit.Search(window, 'Search...', function(text)
		wanted = text
		EditMode.RefreshList()
	end)
	search:SetSize(LIST.width - LIST.edge * 2, LIST.search)
	search:SetPoint('TOPLEFT', LIST.edge, -Panel.HEADER)

	local area = CreateFrame('Frame', nil, window)
	area:SetPoint('TOPLEFT', 1, -LIST.top)
	area:SetPoint('BOTTOMRIGHT', -1, 8)
	content = select(2, Skin.CreateScrollArea(area, ROW.height, 0))
end

-- by its own name or by the name of its group
local function IsWanted(thing)
	return thing:IsOn() and (thing.name:lower():find(wanted, 1, true) or thing.group:lower():find(wanted, 1, true))
end

-- under the last one, tells where the next one goes
local function PlaceAt(region, top)
	region:ClearAllPoints()
	region:SetPoint('TOPLEFT', 0, -top)
	region:SetPoint('RIGHT')
	region:Show()
	return top + region:GetHeight()
end

local function LinkText(thing)
	if thing.IsOnMouse and thing:IsOnMouse() then return 'on the mouse' end
	local parent = thing:Parent()
	return parent and 'on ' .. parent.name or ''
end

-- the pieces come in the order of their groups, so a new group name means a new heading
function EditMode.RefreshList()
	local isShown = BUI.GetDB().editMode.list and EditMode.mode == 'edit'
	if window then window:SetShown(isShown) end
	if not isShown then return end
	if not window then Build() end

	local rowCount, headingCount, top, group = 0, 0, 0, nil
	for _, thing in ipairs(EditMode.things) do
		if IsWanted(thing) then
			if thing.group ~= group then
				group = thing.group
				headingCount = headingCount + 1
				local heading = BUI.Tools.PoolGet(headings, headingCount, Panel.Heading, content)
				heading.text:SetText(group:upper())
				top = PlaceAt(heading, top)
			end
			rowCount = rowCount + 1
			local row = BUI.Tools.PoolGet(rows, rowCount, NewRow)
			row.thing = thing
			row.name:SetText(thing.name)
			row.link:SetText(LinkText(thing))
			PaintRow(row)
			top = PlaceAt(row, top)
		end
	end
	BUI.Tools.PoolHideFrom(rows, rowCount + 1)
	BUI.Tools.PoolHideFrom(headings, headingCount + 1)
	content:SetHeight(math.max(top, 1))
end
