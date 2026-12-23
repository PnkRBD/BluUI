local _, BUI = ...

local ipairs = ipairs

local CDM = BUI.CDM

local function OnAnchorsMoved()
	for _, key in ipairs(CDM.VIEWER_KEYS) do
		if CDM.GetSettings(key).anchorFrame ~= '' then
			CDM.ApplyAnchorPosition(key)
			if key == 'buffs' then CDM.CenterBuffsNow() end
		end
	end
end

local function OnScaleChanged()
	CDM.InvalidateSkinCache()
	CDM.MarkAllDirty()
	for _, key in ipairs(CDM.VIEWER_KEYS) do CDM.Keybinds.StyleViewer(key) end
end

local function OnSettled()
	CDM.state.settling = nil
	CDM.MarkAllDirty()
end

local function LayOutFirstTime()
	CDM.LayoutAllViewers()
	CDM.ClearDirty()
	CDM.Custom.Refresh()
	CDM.NotifyDependents()
	CDM.UpdateShowOnlyOnCDWatcher()
	CDM.UpdateHideWhenZeroWatcher()
	CDM.NotifyAnchoredFrames()
	-- and all of it once more next frame
	C_Timer.After(0, OnSettled)
end

local function StartExtras()
	CDM.SetupGlowHooks()
	CDM.RefreshProcMsgWatcher()
	CDM.InitAssistHighlight()
	CDM.PressHighlight.Initialize()
	CDM.CenterBuffsNow()
	CDM.InitBuffBarSkin()
	CDM.EditModeLock.Initialize()
	CDM.SetupBlizzardOverlay()
end

function CDM.Initialize()
	if CDM.state.initialized then return end
	CDM.state.initialized, CDM.state.settling = true, true

	CDM.InvalidateSkinCache()
	CDM.RefreshBuffOverrideCache()
	for _, key in ipairs(CDM.VIEWER_KEYS) do CDM.CreateAnchor(key) end
	CDM.RegisterEvents()
	CDM.HookViewers()
	for _, key in ipairs(CDM.VIEWER_KEYS) do
		if CDM.IsViewerEnabled(key) then CDM.SaveToEditModeLayout(key) end
	end

	LayOutFirstTime()
	StartExtras()
	BUI.Anchor.RegisterCallback('CDM_viewer_reanchor', OnAnchorsMoved)
	BUI.Pixel.OnScaleChange('CDM', OnScaleChanged)
	BUI.Visibility.Register('CDM', CDM.UpdateOpacity)
end
