local _, BUI = ...

local Datatext = BUI.Datatext

-- importing a profile runs this again
function Datatext.Initialize()
	Datatext.PrepareBars()
	Datatext.ready = true
	for _, entry in ipairs(Datatext.entries) do
		if entry.OnLogin then entry.OnLogin() end
	end
	Datatext.Apply()
end

BUI.Events:OnLogin('Datatext', Datatext.Initialize, 'datatext')
BUI.RegisterModuleControl('datatext', Datatext.Initialize)
BUI.Events:Register('PLAYER_REGEN_DISABLED', 'Datatext.CombatHovers', Datatext.HideHoversInCombat)
BUI.Visibility.OnPetBattle('Datatext', Datatext.Apply)
