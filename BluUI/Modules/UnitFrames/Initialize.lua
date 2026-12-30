local _, BUI = ...

local oUF = BUI.oUF
local UnitFrames = BUI.UnitFrames
local Events = BUI.Events

local FRAME_NAMES = {
	player = 'BUI_PlayerFrame',
	target = 'BUI_TargetFrame',
	targettarget = 'BUI_TargetTargetFrame',
	focus = 'BUI_FocusFrame',
	pet = 'BUI_PetFrame',
}
for index = 1, 5 do FRAME_NAMES['boss' .. index] = 'BUI_BossFrame' .. index end

local function Spawn(unit)
	oUF:SetActiveStyle('BluUI')
	UnitFrames[unit] = oUF:Spawn(unit, FRAME_NAMES[unit])
end

local function RefreshFrame(unit)
	Events:AfterCombat(function()
		local isBoss = unit:match('^boss') ~= nil
		local enabled = UnitFrames.GetUnitSettings(isBoss and 'boss' or unit).enabled
		-- turned on after login, make them now
		if isBoss and enabled and not UnitFrames[unit] then Spawn(unit) end

		local frame = UnitFrames[unit]
		if not frame then return end
		if enabled then UnitFrames.ApplySettings(frame) end
		if frame.frozen then return end
		if not enabled then
			frame:Disable()
		elseif not frame:IsEnabled() then
			frame:Enable()
		end
	end, 'UF.Refresh:' .. unit)
end

function UnitFrames.Refresh()
	UnitFrames.RefreshAbbreviationSetting()
	-- turned off, nothing was ever made
	if not UnitFrames.player then return end
	for _, unit in ipairs(UnitFrames.SINGLES) do RefreshFrame(unit) end
	for index = 1, 5 do RefreshFrame('boss' .. index) end
	UnitFrames.UpdateDispels()
	UnitFrames.RefreshRangeFade()
end

-- the cooldown rows and power bars move around a lot, only follow when they really did
function UnitFrames.RefreshAnchoredFrames()
	if InCombatLockdown() then return end
	for _, unit in ipairs(UnitFrames.SINGLES) do
		local frame, unitSettings = UnitFrames[unit], UnitFrames.GetUnitSettings(unit)
		local target = frame and BUI.ResolveAnchorFrame(unitSettings.anchorFrame)
		if frame and unitSettings.anchorFrame ~= '' and UnitFrames.AnchorGeometryChanged(frame, target, BUI.Anchor.GetAnchorHeight(unitSettings)) then
			if unitSettings.matchAnchorHeight then
				UnitFrames.FitAnchoredHeight(frame)
			else
				UnitFrames.ApplyPosition(frame)
			end
		end
	end
end

-- some vehicles hide your own bars, then the pet frame shows you
local function ApplyVehicleToggle()
	local swap = UnitHasVehiclePlayerFrameUI('player') and true or false
	for _, unit in ipairs({ 'player', 'pet' }) do
		local frame = UnitFrames[unit]
		if frame:GetAttribute('toggleForVehicle') ~= swap then frame:SetAttribute('toggleForVehicle', swap) end
		-- setting it again makes it look
		frame:SetAttribute('unit', frame:GetAttribute('unit'))
	end
end

local QueueVehicleToggle = BUI.Dispatcher.New(function() Events:AfterCombat(ApplyVehicleToggle, 'UF.VehicleToggle') end)

local function UpdatePlayer()
	if UnitFrames.player:IsVisible() then UnitFrames.player:UpdateAllElements('LifeStateChanged') end
end

local function RegisterEvents()
	Events:Register('PLAYER_MOUNT_DISPLAY_CHANGED', 'UF.Vehicle', QueueVehicleToggle)
	Events:Register('PLAYER_ENTERING_WORLD', 'UF.Vehicle', QueueVehicleToggle)
	Events:RegisterUnit('UNIT_ENTERED_VEHICLE', 'player', 'UF.Vehicle', QueueVehicleToggle)
	Events:RegisterUnit('UNIT_EXITED_VEHICLE', 'player', 'UF.Vehicle', QueueVehicleToggle)
	for _, event in ipairs({ 'PLAYER_ALIVE', 'PLAYER_UNGHOST', 'PLAYER_DEAD' }) do Events:Register(event, 'UF.LifeState', UpdatePlayer) end
end

function UnitFrames.Initialize()
	if not UnitFrames.GetSettings().enabled then return end
	UnitFrames.HoldPlacements()
	oUF:Factory(function()
		for _, unit in ipairs(UnitFrames.SINGLES) do Spawn(unit) end
		if UnitFrames.GetUnitSettings('boss').enabled then
			for index = 1, 5 do Spawn('boss' .. index) end
		end
		ApplyVehicleToggle()
		RegisterEvents()
		UnitFrames.Refresh()
	end)
	BUI.Pixel.OnScaleChange('UnitFrames', UnitFrames.Refresh)
	BUI.Anchor.RegisterCallback('UnitFrames', UnitFrames.RefreshAnchoredFrames)
end
