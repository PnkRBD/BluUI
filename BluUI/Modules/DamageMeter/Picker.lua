local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Fights = DamageMeter.Fights
local Runs = DamageMeter.Runs
local Window = DamageMeter.Window
local Events = BUI.Events
local Widget = BUI.BUILibClient.Widget

local INSET = 10
local ROW_HEIGHT = 17
local GROUP_GAP = 10
local PULL_INDENT = 12
local TEXT_SIZE = 10
local SWITCH_HEIGHT = 24
local COLORS = {
	fill = { 0.08, 0.08, 0.105, 1 },
	edge = { 0, 0, 0, 1 },
	line = { 0.16, 0.16, 0.19, 1 },
}
local WHITE, GREY = DamageMeter.WHITE, DamageMeter.GREY

local panel
local rows, lines = {}, {}

local function NewText(parent)
	local text = BUI.Datatext.PanelText(parent, TEXT_SIZE)
	text:SetWordWrap(false)
	return text
end

-- shuts when you click anywhere else
function DamageMeter.NewPanel(name)
	local frame = CreateFrame('Frame', nil, UIParent)
	frame:EnableMouse(true)
	frame:Hide()
	frame.box = DamageMeter.BuildBox(frame)
	local function CloseOutside()
		if not frame:IsMouseOver() and not frame.anchor:IsMouseOver() then frame:Hide() end
	end
	frame:SetScript('OnShow', function() Events:Register('GLOBAL_MOUSE_DOWN', name, CloseOutside) end)
	-- goes when the meter goes, and stays gone
	frame:SetScript('OnHide', function()
		Events:UnregisterAll(name)
		frame:Hide()
	end)
	return frame
end

local function BuildSwitchButton(span)
	local button = CreateFrame('Button', nil, panel)
	button.text = NewText(button)
	button.text:SetPoint('CENTER')
	button.text:SetText(Fights.SPANS[span].name)
	button:SetSize(button.text:GetStringWidth() + 2 * INSET, SWITCH_HEIGHT)
	DamageMeter.AddHover(button)
	-- stays open, so you see the numbers change
	button:SetScript('OnClick', function()
		panel.window:ShowSpan(span)
		panel.window:FillKinds()
	end)
	return button
end

local function BuildPanel()
	panel = DamageMeter.NewPanel('DamageMeter.Picker')
	panel.isAsWide = true
	DamageMeter.PaintBox(panel.box, COLORS.fill, COLORS.edge)
	panel.switch = { current = BuildSwitchButton('current'), overall = BuildSwitchButton('overall') }
	panel.switch.current:SetPoint('TOPLEFT', 1, -1)
	panel.switch.overall:SetPoint('LEFT', panel.switch.current, 'RIGHT')
end

local function BuildRow(index)
	local row = CreateFrame('Button', nil, panel)
	row:SetHeight(ROW_HEIGHT)
	DamageMeter.AddHover(row)
	row.side = NewText(row)
	row.side:SetPoint('RIGHT', -INSET, 0)
	row.name = NewText(row)
	row.name:SetJustifyH('LEFT')
	row.name:SetPoint('RIGHT', row.side, 'LEFT', -INSET, 0)
	rows[index] = row
	return row
end

local function BuildLine(index)
	local line = panel:CreateTexture(nil, 'ARTWORK')
	line:SetColorTexture(unpack(COLORS.line))
	Widget.HairlineHeight(line)
	lines[index] = line
	return line
end

-- the list just got longer, so it might not fit where it was
local function ShowRun()
	local window = panel.window
	window:FillFights()
	DamageMeter.ShowPanel(panel, window, panel.anchor)
end

-- white is the one you're on
local function FillRow(row, choice, top)
	local color = choice.picked and WHITE or GREY
	row:SetPoint('TOPLEFT', 1, -top)
	row:SetPoint('TOPRIGHT', -1, -top)
	row.name:SetPoint('LEFT', INSET + (choice.indent or 0), 0)
	row.name:SetText(choice.name)
	row.name:SetTextColor(unpack(color))
	row.side:SetText(choice.side)
	row.side:SetTextColor(unpack(color))
	row:SetScript('OnClick', function()
		if not choice.staysOpen then panel:Hide() end
		choice.Pick()
		if choice.staysOpen then ShowRun() end
	end)
	row:Show()
end

local function PlaceLine(line, top)
	line:SetPoint('TOPLEFT', 1, -top)
	line:SetPoint('TOPRIGHT', -1, -top)
	line:Show()
end

local function Fill(groups, top)
	for _, row in ipairs(rows) do row:Hide() end
	for _, line in ipairs(lines) do line:Hide() end
	local used = 0
	for index, choices in ipairs(groups) do
		if top > 0 then PlaceLine(lines[index] or BuildLine(index), top) end
		top = top + GROUP_GAP / 2
		for _, choice in ipairs(choices) do
			used = used + 1
			FillRow(rows[used] or BuildRow(used), choice, top)
			top = top + ROW_HEIGHT
		end
		top = top + GROUP_GAP / 2
	end
	panel:SetHeight(top)
end

local function PaintSwitch(window, shown)
	for span, button in pairs(panel.switch) do
		button:SetShown(shown)
		button.text:SetTextColor(unpack(window:Span() == span and WHITE or GREY))
	end
end

function Window:KindChoice(kind)
	return {
		name = Fights.KINDS[kind].name,
		side = Fights.Own(kind, self:Span(), self:Settings().longNumbers),
		picked = self:Kind() == kind,
		Pick = function()
			self:Choice().kind = kind
			self.afterBoss = nil
			self:ShowPlayers()
			BUI.NotifyModuleChange('damageMeterLists')
		end,
	}
end

function Window:FillKinds()
	local groups = {}
	for index, kinds in ipairs(Fights.KIND_GROUPS) do
		groups[index] = {}
		for position, kind in ipairs(kinds) do groups[index][position] = self:KindChoice(kind) end
	end
	PaintSwitch(self, true)
	Fill(groups, SWITCH_HEIGHT + 1)
end

function Window:FightChoice(fight)
	return {
		name = fight.name,
		side = fight.length,
		picked = self:Span() == fight.id,
		Pick = function() self:ShowSpan(nil, fight) end,
	}
end

-- these come newest first, the list goes down to now
function Window:PastChoices()
	local choices, fights = {}, Fights.Past()
	for index = #fights, 1, -1 do table.insert(choices, self:FightChoice(fights[index])) end
	return choices
end

-- the run you're on has its pulls under it
function Window:RunChoices()
	local choices, runs = {}, Runs.List()
	for index = #runs, 1, -1 do
		local run = runs[index]
		local choice = self:FightChoice(run)
		table.insert(choices, choice)
		local pulls = run.pulls or {}
		choice.staysOpen = #pulls > 0
		if Runs.Holds(run, self:Span()) then
			for position = #pulls, 1, -1 do
				local pullChoice = self:FightChoice(pulls[position])
				pullChoice.indent = PULL_INDENT
				table.insert(choices, pullChoice)
			end
		end
	end
	return choices
end

function Window:FillFights()
	local live = {}
	for index, span in ipairs(Fights.SPAN_ORDER) do
		live[index] = {
			name = Fights.SPANS[span].name,
			side = Fights.Length(span),
			picked = self:Span() == span,
			Pick = function() self:ShowSpan(span) end,
		}
	end
	local groups = {}
	for _, choices in ipairs({ self:RunChoices(), self:PastChoices(), live }) do
		if #choices > 0 then table.insert(groups, choices) end
	end
	PaintSwitch(self, false)
	Fill(groups, 0)
end

-- hangs off the title bar, or sits on top of it when the meter is low
local function Place(frame, header)
	local near, far = 'TOP', 'BOTTOM'
	if header:GetBottom() <= frame:GetHeight() then near, far = far, near end
	frame:ClearAllPoints()
	frame:SetPoint(near .. 'RIGHT', header, far .. 'RIGHT', 1, 0)
	if frame.isAsWide then frame:SetPoint(near .. 'LEFT', header, far .. 'LEFT', -1, 0) end
end

function DamageMeter.ShowPanel(frame, window, anchor)
	frame.window, frame.anchor = window, anchor
	frame:SetParent(window.frame)
	frame:SetFrameStrata('DIALOG')
	Place(frame, window.header)
	frame:Show()
end

local function Toggle(window, anchor, FillList)
	if not panel then BuildPanel() end
	local isOpen = panel:IsShown() and panel.anchor == anchor
	panel:Hide()
	if isOpen then return end
	window:HideBreakdown()
	FillList(window)
	DamageMeter.ShowPanel(panel, window, anchor)
end

function Window:PickKind()
	if self.player then
		self:ShowPlayers()
	else
		Toggle(self, self.title, self.FillKinds)
	end
end

function Window:PickFight()
	Toggle(self, self.fights, self.FillFights)
end
