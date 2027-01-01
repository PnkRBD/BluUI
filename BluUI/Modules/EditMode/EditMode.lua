local _, BUI = ...

local EditMode = BUI.EditMode
local Events = BUI.Events
local Controls = BUI.BUILibClient.Controls
local GroupFrames = BUI.GroupFrames
local UnitFrames = BUI.UnitFrames

local KEY = 'EditMode'
local ARROWS = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }
-- both from the house editor
local SAVE_SOUND = 286163
local CLICK = BUI.C.BASE_MEDIA_PATH .. [[Sounds\click.ogg]]
-- in seconds. pieces take a moment to get where they go, after that they only move now and then
local LOOK = { after = 0.3, every = 0.2 }

EditMode.isOpen = false
-- edit, layouts or fight
EditMode.mode = 'edit'
-- tuning is when the settings of the picked one are open
EditMode.isTuning = false
EditMode.hidden = {}

-- true while its sample is up, false when that went away again and edit mode is still open
local previewed = {}
local showsAuras = false
-- you hold Alt to look under the boxes
local isPeeking = false
-- while it asks whether to save
local isAsking = false
local sinceChange, sinceLook = 0, 0

-- a number from the game goes through PlaySound, a file of ours through PlaySoundFile
local function Play(With, sound)
	if BUI.GetDB().editMode.sound then With(sound, BUI.GetDB().general.soundChannel) end
end

function EditMode.IsVisible(thing)
	return not EditMode.hidden[thing.key] and thing:IsOn()
end

function EditMode.ShowsBoxes()
	return EditMode.mode == 'edit' and not isPeeking
end

-- they make a mess of it, so those are for the fight. or you turn them on at the top
function EditMode.HidesAuras()
	return EditMode.isOpen and EditMode.mode ~= 'fight' and not BUI.GetDB().editMode.auras
end

local function IsUpNow(thing)
	if EditMode.mode == 'fight' then return EditMode.IsUp(thing) end
	return EditMode.mode == 'edit' or EditMode.IsPartOfLayout(thing)
end

-- your own frame is the real one, so it turns into a sample for as long as they show
local function SamplePlayer(isOn)
	if isOn then return UnitFrames.ShowPreview('player') end
	UnitFrames.HidePreview('player')
	-- that takes the cast along, the stack can be the one that has it
	local castBar = EditMode.PieceFor('castBar.player')
	if previewed[castBar] then castBar:Preview(true) end
end

local function SyncAuras()
	local isShown = EditMode.isOpen and not EditMode.HidesAuras()
	if isShown == showsAuras then return end
	showsAuras = isShown
	SamplePlayer(isShown)
	UnitFrames.UpdatePreviews()
	GroupFrames.PreviewGroupAuras(isShown)
end

-- its module looks at isOpen, so one you hid with the eye has to hear about the close as well
local function WantsPreview(thing)
	if not EditMode.isOpen then return nil end
	if EditMode.IsVisible(thing) and IsUpNow(thing) then return true end
	if previewed[thing] ~= nil then return false end
end

local function SyncPreview(thing)
	local wanted = WantsPreview(thing)
	if previewed[thing] == wanted then return end
	previewed[thing] = wanted
	thing:Preview(wanted == true)
end

-- shows the ones that are only there in a fight or in a group
function EditMode.RefreshPreviews()
	for _, thing in ipairs(EditMode.things) do
		if thing.Preview then SyncPreview(thing) end
	end
	SyncAuras()
end

-- a settings page puts its samples away when you leave it, and those are the same ones
function EditMode.BringBackPreviews()
	if not EditMode.isOpen then return end
	wipe(previewed)
	showsAuras = false
	EditMode.RefreshPreviews()
end

-- unlocked frames show their own drag hint, not under our boxes. one with a sample hears it there
local function RefreshDragHints()
	for _, thing in ipairs(EditMode.things) do
		local frame = not thing.Preview and thing:IsOn() and thing:Frame()
		if frame and frame.RefreshDragState then frame:RefreshDragState() end
	end
end

function EditMode.RefreshWindows()
	EditMode.cover:SetShown(EditMode.ShowsBoxes())
	EditMode.RefreshHandles()
	EditMode.RefreshLinks()
	EditMode.RefreshList()
	EditMode.RefreshTopBar()
	EditMode.CloseSaveBoard()
	EditMode.RefreshStatus()
	EditMode.RefreshPieceBar()
	EditMode.RefreshSettingsBar()
	EditMode.RefreshReport()
end

function EditMode.Refresh()
	EditMode.RefreshPreviews()
	EditMode.RefreshBoxes()
	EditMode.RefreshWindows()
	sinceChange = 0
end

function EditMode.SetMode(mode)
	EditMode.mode = mode
	EditMode.pointed = nil
	EditMode.DropPile()
	EditMode.Refresh()
end

function EditMode.SetTuning(isTuning)
	EditMode.isTuning = isTuning
	EditMode.PaintBoxes()
	EditMode.RefreshWindows()
end

-- the settings are for the one you opened them on, another piece starts with them closed
function EditMode.Select(thing)
	-- one that is not in the pile you have open: the pile goes back first
	if thing and not EditMode.IsSpread(thing) then EditMode.DropPile() end
	if thing ~= EditMode.selected then
		EditMode.isTuning = false
		if thing then Play(PlaySoundFile, CLICK) end
	end
	EditMode.selected = thing
	EditMode.PaintBoxes()
	EditMode.RefreshWindows()
end

-- what its eye says, in the list and in an open pile
function EditMode.EyeTip(thing)
	return EditMode.IsVisible(thing) and 'Hide it while you edit' or 'Show it'
end

-- a list of them, a pile goes away all at once
function EditMode.SetHidden(things, isHidden)
	for _, thing in ipairs(things) do
		EditMode.hidden[thing.key] = isHidden or nil
		if isHidden and EditMode.selected == thing then EditMode.selected = nil end
	end
	EditMode.Refresh()
end

function EditMode.ShowHidden()
	wipe(EditMode.hidden)
	EditMode.Refresh()
end

-- how many of these. one you turned off on its page since then isn't coming back, so it doesn't count
function EditMode.CountHidden(things)
	local count = 0
	for _, thing in ipairs(things) do
		if EditMode.hidden[thing.key] and thing:IsOn() then count = count + 1 end
	end
	return count
end

-- they may have a new size now, tell everything that hangs on them
local function ShowNew()
	BUI.Anchor.OnAnchorSizeChanged()
	EditMode.Refresh()
end

function EditMode.ShowChange(things)
	for _, thing in ipairs(things) do thing:Restyle() end
	EditMode.SettleLinks()
	ShowNew()
end

-- the end of a step you see right away
function EditMode.ShowStep()
	EditMode.SettleLinks()
	EditMode.EndStep()
	ShowNew()
end

function EditMode.Change(thing, Run)
	EditMode.BeginStep({ thing })
	Run(thing)
	thing:Apply()
	EditMode.ShowStep()
end

-- icons keep their shape, so for those it's one or the other
function EditMode.SetMatch(thing, axis, isOn)
	local other = axis == 'width' and 'height' or 'width'
	if isOn and not thing:IsFree() and thing:Matches(other) then thing:SetMatch(other, false) end
	thing:SetMatch(axis, isOn)
end

-- only the way you go, and from the number you see
local function Nudge(direction)
	local step = EditMode.Panel.StepSize()
	EditMode.Change(EditMode.selected, function(thing)
		thing:StartWhereShown()
		local x, y = thing:Numbers()
		if direction[1] ~= 0 then x = math.round(x) + direction[1] * step end
		if direction[2] ~= 0 then y = math.round(y) + direction[2] * step end
		thing:SetNumbers(x, y)
	end)
end

-- esc with nothing left to put away. it never saves by itself: when you changed something it asks
local function Leave()
	if not EditMode.CanUndo() then return EditMode.Close() end
	isAsking = true
	BUI.Modals.Confirm({
		title = 'Leave edit mode', message = 'Save what you changed?', fullscreen = true,
		confirmText = 'Save', laterText = "Don't save", cancelText = 'Keep editing',
		onConfirm = function()
			isAsking = false
			EditMode.Save()
		end,
		onLater = function()
			isAsking = false
			EditMode.Cancel()
		end,
		onCancel = function() isAsking = false end,
	})
end

-- one thing at a time, the last one you started goes first
local function Escape()
	-- the question is up, that one has the key
	if isAsking then return true end
	if EditMode.IsPressing() then
		EditMode.CancelPress()
	elseif EditMode.IsSaveBoardOpen() then
		EditMode.CloseSaveBoard()
	elseif EditMode.mode == 'fight' then
		EditMode.StopFight()
	elseif EditMode.mode == 'layouts' then
		EditMode.CloseLayouts()
	elseif EditMode.selected then
		-- you can have the mouse down already
		EditMode.DropPress()
		EditMode.Select(nil)
	elseif not EditMode.ClosePile() and not EditMode.CloseReport() then
		Leave()
	end
	return true
end

local function RunKey(key)
	if key == 'ESCAPE' then return Escape() end
	-- halfway a pull or a fight these would start a step of their own
	if EditMode.mode ~= 'edit' or EditMode.IsPressing() then return false end
	if ARROWS[key] and EditMode.selected and EditMode.IsSpread(EditMode.selected) then
		-- in the row of a pile it is not where it belongs, there is nothing to nudge
		return true
	elseif ARROWS[key] and EditMode.selected and EditMode.selected:Rect() then
		Nudge(ARROWS[key])
	elseif key == 'Z' and IsControlKeyDown() then
		EditMode.Undo()
	elseif key == 'Y' and IsControlKeyDown() then
		EditMode.Redo()
	else
		return false
	end
	return true
end

-- the rest goes to the game, you can still walk around
local function OnKeyDown(stage, key)
	stage:SetPropagateKeyboardInput(not RunKey(key))
end

local function WatchAlt()
	if IsAltKeyDown() == isPeeking then return end
	isPeeking = not isPeeking
	EditMode.RefreshWindows()
end

-- measuring all of them every frame is most of what edit mode costs
local function PiecesToFollow(elapsed)
	sinceChange, sinceLook = sinceChange + elapsed, sinceLook + elapsed
	if sinceChange > LOOK.after and sinceLook < LOOK.every then return EditMode.moving end
	sinceLook = 0
	return EditMode.things
end

local function OnUpdate(_, elapsed)
	EditMode.StepPress()
	EditMode.StepSweep()
	EditMode.StepFight(elapsed)
	WatchAlt()
	if not EditMode.ShowsBoxes() then return end
	local pieces = PiecesToFollow(elapsed)
	local hasMoved, hasNewSize = EditMode.FollowBoxes(pieces)
	if not hasMoved then return end
	EditMode.RefreshHandles()
	EditMode.RefreshLinks()
	-- not every frame for one that's on its way somewhere
	if pieces == EditMode.things then EditMode.RefreshPiles() end
	-- the words at the top only have the size in them
	if hasNewSize then EditMode.RefreshStatus() end
end

local function Build()
	EditMode.stage = EditMode.BuildStage(OnUpdate)
	EditMode.stage:SetScript('OnKeyDown', OnKeyDown)
	EditMode.stage:EnableKeyboard(true)
	EditMode.BuildHandles()
	-- a layout you're only trying out is in your profile for as long as you look at it
	BUI.db.RegisterCallback(EditMode, 'OnDatabaseShutdown', EditMode.Close)
end

function EditMode.Open()
	if EditMode.isOpen then return end
	if InCombatLockdown() then
		BUI.Print("Edit mode doesn't open in combat.")
		return
	end

	-- both want the same frames
	if UnitFrames.TestMode.IsActive() then UnitFrames.TestMode.Toggle() end
	if not EditMode.stage then Build() end
	EditMode.Collect()
	EditMode.isOpen = true
	Events:Register('PLAYER_REGEN_DISABLED', KEY, EditMode.Close)
	EditMode.RefreshGrid()
	EditMode.FadeInStage()
	EditMode.HideBoxes()
	EditMode.Refresh()
	EditMode.ReportOutside()
	RefreshDragHints()
	EditMode.StartSweep()
end

-- whatever you were still in the middle of
function EditMode.PutDown()
	EditMode.DropPress()
	EditMode.DropPile()
	Controls.FinishColorPicker()
	EditMode.CloseLayouts()
	EditMode.StopFight()
	EditMode.CloseReport()
	EditMode.FinishStep()
end

-- everything is saved the moment you change it, so this only puts it away
function EditMode.Close()
	if not EditMode.isOpen then return end
	-- before the rest, or a fight that stops here shows everything again
	EditMode.isOpen = false
	-- it takes the keyboard, so it can't stay up when something below goes wrong
	EditMode.stage:Hide()
	Events:UnregisterAll(KEY)
	EditMode.PutDown()
	EditMode.selected, EditMode.pointed = nil, nil
	EditMode.isTuning, isPeeking = false, false
	wipe(EditMode.hidden)
	EditMode.RefreshPreviews()
	RefreshDragHints()
	EditMode.ForgetSteps()
end

function EditMode.Save()
	Play(PlaySound, SAVE_SOUND)
	EditMode.Close()
end

function EditMode.Cancel()
	EditMode.PutDown()
	EditMode.UndoAll()
	EditMode.Close()
end

function EditMode.Toggle()
	if EditMode.isOpen then EditMode.Save() else EditMode.Open() end
end

function EditMode.OpenAt(key)
	EditMode.Open()
	if not EditMode.isOpen then return end
	-- not through Select, that clicks and opening is silent
	EditMode.selected = EditMode.byKey[key]
	EditMode.Refresh()
end

local function PickRow(page, row)
	local frame = BUI.PageEngine.pages[page].frame
	-- the first time the settings take a moment to load
	if not frame then return C_Timer.After(0, function() PickRow(page, row) end) end
	if frame._selectModule then return frame._selectModule(row) end
	frame.railPage:Select(row)
end

function EditMode.OpenPage()
	local thing = EditMode.selected
	BUI.PageEngine.NavigateToID(thing.page)
	BUI.PageEngine.Show()
	if thing.row then PickRow(thing.page, thing.row) end
end
