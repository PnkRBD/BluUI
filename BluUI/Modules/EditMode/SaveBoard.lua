local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel
local Kit = BUI.Skinning.Kit
local Controls = BUI.BUILibClient.Controls

local BOARD = { width = 240, pad = 8, lift = 1 }
local ROW = { height = 28, pad = Panel.INSET, text = Panel.TEXT.label }
-- the first one has a second line under it
local HERE = { height = 44, shade = 0.1 }
local FIELD = { gap = 6, button = 56 }
local LINE = { room = 6, alpha = 0.1 }
local NOTE = 'Only what you changed just now goes to it. Yours goes back to how it was.'

local board, here, field, note
local top, others, rows = {}, {}, {}

local function SaveNew(text)
	local name = strtrim(text)
	if name == '' then return field.editbox:SetFocus() end
	if tContains(BUI.db:GetProfiles(), name) then return BUI.Print(('A profile called "%s" already exists.'):format(name)) end
	EditMode.SaveAsNew(name)
end

local function NewHere()
	local button = CreateFrame('Button', nil, board)
	button:SetHeight(HERE.height)
	button.name = Kit.Text(button, '', ROW.text, 'text')
	button.name:SetPoint('BOTTOMLEFT', button, 'LEFT', ROW.pad, 1)
	Kit.Text(button, "The profile you're on", Panel.TEXT.heading, 'muted'):SetPoint('TOPLEFT', button, 'LEFT', ROW.pad, -4)
	local shade = Kit.Fill(button, 'text', 'HIGHLIGHT')
	shade:SetAllPoints()
	shade:SetAlpha(HERE.shade)
	button:SetScript('OnClick', EditMode.Save)
	return button
end

local function NewLine()
	local line = CreateFrame('Frame', nil, board)
	line:SetHeight(LINE.room * 2 + 1)
	local fill = line:CreateTexture(nil, 'ARTWORK')
	fill:SetPoint('LEFT')
	fill:SetPoint('RIGHT')
	fill:SetHeight(BUI.Pixel.PixelSize(1))
	fill:SetColorTexture(1, 1, 1, LINE.alpha)
	return line
end

local function NewField()
	local row = CreateFrame('Frame', nil, board)
	row:SetHeight(ROW.height)
	field = Controls.TextBox(row, '', SaveNew, nil, BOARD.width - ROW.pad * 2 - FIELD.gap - FIELD.button)
	field:SetPoint('LEFT', ROW.pad, 0)
	local save = Panel.WordButton(row, ROW, 'Save', function() SaveNew(field.editbox:GetText()) end)
	save:SetPoint('RIGHT', -ROW.pad, 0)
	return row
end

local function NewNote()
	local holder = CreateFrame('Frame', nil, board)
	local words = Kit.Text(holder, NOTE, Panel.TEXT.heading, 'muted')
	words:SetPoint('TOPLEFT', ROW.pad, -LINE.room)
	words:SetWidth(BOARD.width - ROW.pad * 2)
	words:SetJustifyH('LEFT')
	holder:SetHeight(Kit.Height(words) + LINE.room * 2)
	return holder
end

local function NewRow(index)
	rows[index] = Panel.WordButton(board, ROW, '', function(row) EditMode.SaveInto(row.profile) end)
	return rows[index]
end

local function Build()
	board = CreateFrame('Frame', nil, EditMode.stage)
	board:SetFrameStrata('DIALOG')
	board:SetWidth(BOARD.width)
	board:EnableMouse(true)
	Panel.DarkBack(board, true)
	here, note = NewHere(), NewNote()
	top = { here, NewLine(), Panel.Heading(board, 'New profile'), NewField() }
	others = { NewLine(), Panel.Heading(board, 'Another profile') }
	board:Hide()
end

-- under each other, the board gets as high as they are
local function Stack(pieces)
	local y = BOARD.pad
	for _, piece in ipairs(pieces) do
		piece:ClearAllPoints()
		piece:SetPoint('TOPLEFT', 0, -y)
		piece:SetPoint('RIGHT')
		piece:Show()
		y = y + piece:GetHeight()
	end
	board:SetHeight(y + BOARD.pad)
end

local function OtherProfiles()
	local own = BUI.db:GetCurrentProfile()
	local names = tFilter(BUI.db:GetProfiles(), function(name) return name ~= own end, true)
	table.sort(names)
	return names
end

local function Fill()
	here.name:SetText('Save to ' .. BUI.db:GetCurrentProfile())
	field.editbox:SetText('')

	local names = OtherProfiles()
	local pieces = { unpack(top) }
	-- with only the one profile there's no other to give it to
	for _, piece in ipairs(others) do piece:SetShown(#names > 0) end
	note:SetShown(#names > 0)
	for _, row in ipairs(rows) do row:Hide() end
	if #names > 0 then tAppendAll(pieces, others) end
	for index, name in ipairs(names) do
		local row = rows[index] or NewRow(index)
		row.profile = name
		row.SetWord(name)
		table.insert(pieces, row)
	end
	if #names > 0 then table.insert(pieces, note) end
	Stack(pieces)
end

function EditMode.IsSaveBoardOpen()
	return board ~= nil and board:IsShown()
end

function EditMode.CloseSaveBoard()
	if board then board:Hide() end
end

-- hangs under the button you pressed
function EditMode.ToggleSaveBoard(button)
	if not board then Build() end
	board:SetShown(not board:IsShown())
	if not board:IsShown() then return end
	board:SetPoint('TOPRIGHT', button, 'BOTTOMRIGHT', 0, -BOARD.lift)
	Fill()
end
