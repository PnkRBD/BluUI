local _, BUI = ...

local GroupFrames = BUI.GroupFrames

local active = false

function GroupFrames.IsActive()
	return active
end

local function Activate()
	if active then return end
	active = true
	GroupFrames.Setup()
	BUI.Pixel.OnScaleChange('GroupFrames', function() GroupFrames.Refresh() end)
	-- the samples have to go before the fight locks the frames
	BUI.Events:Register('PLAYER_REGEN_DISABLED', 'GroupFrames.Preview', GroupFrames.CloseAllPreviews)
end

function GroupFrames.Initialize()
	-- our old standalone addon, two sets of frames is a mess
	if C_AddOns.IsAddOnLoaded('BluFrames') then
		BUI.Print('BluFrames detected, Group Frames stays idle. Disable BluFrames and /reload.')
		return
	end
	if GroupFrames.GetDB().enabled then Activate() end
end

function GroupFrames.SetEnabledLive(enabled)
	if enabled and not active then
		BUI.Events:AfterCombat(Activate, 'GF.Activate')
		return
	end
	BUI.Events:AfterCombat(function() GroupFrames.SetFramesEnabled(enabled) end, 'GF.SetEnabled')
end

function GroupFrames.OnProfileChanged()
	BUI.AuraBlacklist.Invalidate()
	if not active then return end
	GroupFrames.RefreshRange()
	GroupFrames.RefreshClickMode()
	GroupFrames.Refresh()
end
