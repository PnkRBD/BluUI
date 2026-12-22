local _, BUI = ...

local Datatext = BUI.Datatext
local Pixel = BUI.Pixel

local MAX_PULLS = 10
local END_DELAY = 1.5
local PANEL_WIDTH = 200
local ROW = { top = 34, height = 18, left = 12, timeLeft = PANEL_WIDTH - 52 }

local panel
local startedAt, endTimer, encounterName
local seconds, clock = 0, '00:00'

local function Pulls()
	return BUI.db.char.pullHistory
end

local function ClockText(duration)
	return ('%02d:%02d'):format(math.floor(duration / 60), math.floor(duration % 60))
end

local function RenderPanel()
	if not panel then return end
	local pulls = Pulls()
	for index, row in ipairs(panel.rows) do
		local pull = pulls[index]
		row.name:SetText(pull and index .. '. ' .. pull.name or '')
		row.time:SetText(pull and ClockText(pull.dur) or '')
	end
	panel.empty:SetShown(#pulls == 0)
	panel:SetHeight(Pixel.Scale(ROW.top + math.max(#pulls, 1) * ROW.height + 22))
end

local function CreatePanel()
	panel = Datatext.CreateHoverPanel('BUI_DatatextCombat', PANEL_WIDTH)
	panel.title:SetText('Recent pulls')

	local function Text(role, left, line)
		local text = Datatext.PanelText(panel, 11, role)
		text:SetPoint('TOPLEFT', Pixel.Scale(left), Pixel.Scale(-(ROW.top + (line - 1) * ROW.height)))
		text:SetJustifyH('LEFT')
		return text
	end
	panel.rows = {}
	for index = 1, MAX_PULLS do
		local name = Text('skinLabel', ROW.left, index)
		name:SetWidth(Pixel.Scale(ROW.timeLeft - 18))
		name:SetWordWrap(false)
		panel.rows[index] = { name = name, time = Text('skinText', ROW.timeLeft, index) }
	end
	panel.empty = Text('skinLabel', ROW.left, 1)
	panel.empty:SetText('No pulls recorded')
	Datatext.PanelHints(panel, 'Ctrl+Right-Click', 'Clear')
end

local function StartPull()
	if endTimer then endTimer:Cancel() end
	if startedAt then return end
	startedAt, seconds = GetTime(), 0
	Datatext.Update('combat')
end

local function EndPull()
	if UnitAffectingCombat('player') then return end
	startedAt = nil
	if seconds >= 1 then
		table.insert(Pulls(), 1, { dur = BUI.Round(seconds), name = encounterName or 'Trash' })
		Pulls()[MAX_PULLS + 1] = nil
		RenderPanel()
	end
	encounterName = nil
end

-- combat can drop and come right back, that's still one pull
local function EndPullSoon()
	if not startedAt then return end
	if endTimer then endTimer:Cancel() end
	endTimer = C_Timer.NewTimer(END_DELAY, EndPull)
end

Datatext.Register('combat', {
	name = 'Combat Time', show = 'showCombat', label = 'Combat:',
	events = { 'ENCOUNTER_START', 'PLAYER_REGEN_DISABLED', 'PLAYER_REGEN_ENABLED' },
	interval = 1,
	OnLogin = function()
		BUI.db.char.pullHistory = BUI.db.char.pullHistory or {}
	end,
	OnActivate = function()
		if UnitAffectingCombat('player') then StartPull() end
	end,
	OnEvent = function(event, _, name)
		if event == 'ENCOUNTER_START' then encounterName = name end
		if event == 'PLAYER_REGEN_DISABLED' then StartPull() end
		if event == 'PLAYER_REGEN_ENABLED' then EndPullSoon() end
	end,
	Read = function()
		if not startedAt then return end
		local before = clock
		seconds = GetTime() - startedAt
		clock = ClockText(seconds)
		return clock ~= before
	end,
	Value = function(_, Colored) return Colored(clock) end,
	Sample = function(_, Colored) return Colored('01:23') end,
	passLeft = true,
	OnClick = function(button)
		if button ~= 'RightButton' or not IsControlKeyDown() then return end
		wipe(Pulls())
		RenderPanel()
		return true
	end,
	OnEnter = function(hit)
		if not panel then CreatePanel() end
		if not panel:Claim(hit) then return end
		RenderPanel()
		panel:PlaceAtCursor()
		panel:Reveal()
	end,
})
