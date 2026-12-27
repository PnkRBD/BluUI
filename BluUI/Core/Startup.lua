local _, BUI = ...
local Modals = BUI.Modals

-- what our profile is called in other addons
local BUI_PROFILE = 'BUI'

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

local function WriteProfile(saved, settings)
	saved.profiles = saved.profiles or {}
	saved.profiles[BUI_PROFILE] = CopyTable(settings)
end

-- setup asks for it, but bartender can still be off until the reload
function BUI.ImportBartenderProfile()
	local character = BUI.db.char
	if not character.wantsBartenderProfile then return end
	character.wantsBartenderProfile = nil
	if not C_AddOns.IsAddOnLoaded('Bartender4') then return end

	local db = Bartender4.db
	if not tContains(db:GetProfiles(), BUI_PROFILE) then
		-- straight into its settings, a profile it makes itself gets blizzard's layout
		WriteProfile(db.sv, BUI.BartenderProfile.profile)
		for name, settings in pairs(BUI.BartenderProfile.modules) do WriteProfile(db:GetNamespace(name).sv, settings) end
	end
	db:SetProfile(BUI_PROFILE)

	-- only different when it has a profile for every spec
	local spec = C_SpecializationInfo.GetSpecialization()
	if db:GetDualSpecProfile(spec) ~= BUI_PROFILE then db:SetDualSpecProfile(BUI_PROFILE, spec) end
end

function BUI.ImportPlatynatorProfile()
	local imported, problem = pcall(Platynator.API.ImportString, BUI.PlatynatorProfileString, BUI_PROFILE)
	if not imported then
		geterrorhandler()(problem)
		BUI.Print('Platynator import failed: ' .. problem)
		return
	end

	BUI.db.global.platynatorImportedDate = BUI.PlatynatorProfileDate
	BUI.Print("Platynator profile 'BUI' imported!")
end

function BUI.DismissPlatynatorProfile()
	BUI.db.global.platynatorDismissedDate = BUI.PlatynatorProfileDate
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

	local overlay, dialog, close = Modals.CreateBase(440, 170, false)
	overlay:HookScript('OnHide', done)

	Modals.CreateTitle(dialog, 'Platynator Detected')
	Modals.CreateMessage(dialog,
		'Recommended: Import the BUI Platynator profile.\n'
		.. 'Last updated: ' .. BUI.PlatynatorProfileDate
	)

	Modals.LayoutButtons(dialog, {
		{
			text = 'Import Profile',
			width = 120,
			onClick = function(dismiss)
				BUI.ImportPlatynatorProfile()
				dismiss()
			end,
		},
		{
			text = "Don't Show Again",
			isDanger = true,
			width = 130,
			onClick = function(dismiss)
				BUI.DismissPlatynatorProfile()
				dismiss()
			end,
		},
		{
			text = 'Cancel',
			width = 80,
		},
	}, close)

	overlay:Show()
end
