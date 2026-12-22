local _, BUI = ...
local Modals = BUI.Modals

local waiting = {}
local running = false

local function RunNext()
	local check = table.remove(waiting, 1)
	running = check ~= nil
	if not check then return end

	-- windows can hide twice, only count the first
	local finished = false
	check(function()
		if finished then return end
		finished = true
		RunNext()
	end)
end

-- one popup at a time, nobody likes five
function BUI.QueueStartupCheck(check)
	waiting[#waiting + 1] = check
	if not running then RunNext() end
end

function BUI.ImportPlatynatorProfile()
	local imported, problem = pcall(Platynator.API.ImportString, BUI.PlatynatorProfileString, 'BluUI')
	if not imported then
		geterrorhandler()(problem)
		BUI.Print('Platynator import failed: ' .. problem)
		return
	end

	BUI.db.global.platynatorImportedDate = BUI.PlatynatorProfileDate
	BUI.Print("Platynator profile 'BluUI' imported!")
end

local function PlatynatorPromptDue()
	if not C_AddOns.IsAddOnLoaded('Platynator') then return false end

	local bundledDate = BUI.PlatynatorProfileDate
	local global = BUI.db.global
	return global.platynatorImportedDate ~= bundledDate and global.platynatorDismissedDate ~= bundledDate
end

function BUI.CheckPlatynatorPrompt(done)
	if not PlatynatorPromptDue() then
		done()
		return
	end

	local bundledDate = BUI.PlatynatorProfileDate
	local overlay, dialog, close = Modals.CreateBase(440, 170, false)
	overlay:HookScript('OnHide', done)

	Modals.CreateTitle(dialog, 'Platynator Detected')
	Modals.CreateMessage(dialog,
		'Recommended: Import the BluUI Platynator profile.\n'
		.. 'Last updated: ' .. bundledDate
	)

	Modals.LayoutButtons(dialog, {
		{
			text = 'Import Profile',
			color = Modals.BTN_CONFIRM,
			width = 120,
			onClick = function(dismiss)
				BUI.ImportPlatynatorProfile()
				dismiss()
			end,
		},
		{
			text = "Don't Show Again",
			color = Modals.BTN_WARNING,
			width = 130,
			onClick = function(dismiss)
				BUI.db.global.platynatorDismissedDate = bundledDate
				dismiss()
			end,
		},
		{
			text = 'Cancel',
			color = Modals.BTN_CANCEL,
			width = 80,
		},
	}, close)

	overlay:Show()
end
