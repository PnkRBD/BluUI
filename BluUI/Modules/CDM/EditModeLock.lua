local _, BUI = ...

local ipairs, pairs = ipairs, pairs

local CDM = BUI.CDM
local Pixel = BUI.Pixel

local COOLDOWN_SYSTEM = Enum.EditModeSystem.CooldownViewer
local SETTING = Enum.EditModeCooldownViewerSetting
local VIEWER = Enum.EditModeCooldownViewerSystemIndices
local ALWAYS = Enum.CooldownViewerVisibleSetting.Always
local NOTICE_TIME = 2.5

-- what our skin needs these at in Edit Mode, by viewer
local WANTED = {
	[VIEWER.Essential] = { [SETTING.VisibleSetting] = ALWAYS, [SETTING.ShowTimer] = 1 },
	[VIEWER.BuffIcon] = { [SETTING.VisibleSetting] = ALWAYS, [SETTING.ShowTimer] = 1, [SETTING.HideWhenInactive] = 1 },
}
WANTED[VIEWER.Utility] = WANTED[VIEWER.Essential]
WANTED[VIEWER.BuffBar] = WANTED[VIEWER.BuffIcon]

local EditModeLock = {}
CDM.EditModeLock = EditModeLock

local covers = {}
local isEditing = false

local function AreBarsLocked()
	return BUI.GetDB().cdm.buffBars.skinEnabled == true
end

local function IsLocked(frame)
	if frame.system ~= COOLDOWN_SYSTEM then return false end
	return frame ~= BuffBarCooldownViewer or AreBarsLocked()
end

local function CoveredFrame(viewer)
	local key = CDM.ViewerNameToKey[viewer:GetName()]
	return key and CDM.IsViewerEnabled(key) and CDM.Anchors[key] or viewer
end

local function CoverText(cover, size, red, green, blue)
	local text = cover:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, BUI.C.FONT_PATH, 'OUTLINE')
	text:SetTextColor(red, green, blue, 1)
	return text
end

local function BuildCover(viewer)
	local cover = CreateFrame('Frame', nil, UIParent)
	cover:SetFrameStrata('FULLSCREEN_DIALOG')
	cover:SetFrameLevel(viewer:GetFrameLevel() + 10)
	cover:Hide()

	local title = CoverText(cover, 18, 1, 1, 1)
	title:SetPoint('CENTER')
	title:SetText('Move via |cffFD008B/bui|r > CDM')

	cover.notice = CoverText(cover, 12, 1, 0.78, 0.18)
	cover.notice:SetPoint('TOP', title, 'BOTTOM', 0, -Pixel.Scale(2))
	cover.notice:SetText('Edit Mode controls disabled')
	cover.notice:Hide()
	covers[viewer] = cover
	return cover
end

local function ShowCover(viewer)
	local cover = covers[viewer] or BuildCover(viewer)
	cover:SetAllPoints(CoveredFrame(viewer))
	cover:Show()
	return cover
end

local function HideNotice(viewer)
	local cover = covers[viewer]
	if cover then cover.notice:Hide() end
end

local function HideCover(viewer)
	HideNotice(viewer)
	if covers[viewer] then covers[viewer]:Hide() end
end

local function ShowNotice(viewer)
	if InCombatLockdown() then return end
	local cover = ShowCover(viewer)
	cover.notice:Show()
	BUI.Tools.ReplaceTimer(cover, 'noticeTimer', NOTICE_TIME, HideNotice, viewer)
end

local function OnDialogAttached(dialog, frame)
	if not IsLocked(frame) then return end
	dialog:Hide()
	ShowNotice(frame)
end

local function OnSelected(viewer)
	if isEditing and IsLocked(viewer) then ShowNotice(viewer) end
end

function EditModeLock.SyncBarsLock()
	local locked = AreBarsLocked()
	BuffBarCooldownViewer.isLocked = locked or nil
	if not isEditing then return end
	if locked then ShowCover(BuffBarCooldownViewer) else HideCover(BuffBarCooldownViewer) end
end

local function StartEditing()
	isEditing = true
	for _, key in ipairs(CDM.VIEWER_KEYS) do ShowCover(CDM.Viewer(key)) end
	EditModeLock.SyncBarsLock()
end

local function OnManagerShow()
	C_Timer.After(0, CDM.MarkAllDirty)
	StartEditing()
end

local function OnManagerHide()
	CDM.FlushPendingLayoutRefresh()
	C_Timer.After(0, CDM.MarkAllDirty)
	isEditing = false
	for viewer in pairs(covers) do HideCover(viewer) end
end

-- the active number counts the presets first, and they aren't in the list
local function ReadLayouts()
	local info = C_EditMode.GetLayouts()
	local layouts = EditModePresetLayoutManager:GetCopyOfPresetLayouts()
	tAppendAll(layouts, info.layouts)
	info.layouts = layouts
	local active = layouts[info.activeLayout]
	return info, active, active.layoutType == Enum.EditModeLayoutType.Preset
end
EditModeLock.ReadLayouts = ReadLayouts

local function FindSetting(settings, wanted)
	for _, setting in ipairs(settings) do
		if setting.setting == wanted then return setting end
	end
end

-- every setting that isn't what we want. nil when the layout has no cooldown viewers at all
local function WrongSettings(layout)
	local wrong
	for _, system in ipairs(layout.systems) do
		if system.system == COOLDOWN_SYSTEM then
			wrong = wrong or {}
			for setting, value in pairs(WANTED[system.systemIndex]) do
				local found = FindSetting(system.settings, setting)
				if not found or found.value ~= value then
					table.insert(wrong, { systemIndex = system.systemIndex, setting = setting, settings = system.settings, found = found, value = value })
				end
			end
		end
	end
	return wrong
end

function EditModeLock.GetCompliance()
	if not EditModeManagerFrame:HasAccountSettings() then return { isCompliant = true, isReady = false, mismatches = {} } end
	local _, active, isPreset = ReadLayouts()
	local wrong = WrongSettings(active)
	local mismatches = wrong or {}
	return { isCompliant = #mismatches == 0, isReady = wrong ~= nil, isPreset = isPreset, mismatches = mismatches }
end

function EditModeLock.ApplyRecommendedSettings()
	if InCombatLockdown() then return 'in_combat' end
	if not EditModeManagerFrame:HasAccountSettings() then return 'not_ready' end
	local info, active, isPreset = ReadLayouts()
	if isPreset then return 'preset' end

	local wrong = WrongSettings(active) or {}
	if #wrong == 0 then return 'noop' end
	for _, entry in ipairs(wrong) do
		if entry.found then
			entry.found.value = entry.value
		else
			table.insert(entry.settings, { setting = entry.setting, value = entry.value })
		end
	end
	C_EditMode.SaveLayouts(info)
	return 'applied'
end

local function HookViewer(viewer)
	hooksecurefunc(viewer, 'SelectSystem', OnSelected)
	hooksecurefunc(viewer, 'HighlightSystem', OnSelected)
	hooksecurefunc(viewer, 'ClearHighlight', HideNotice)
end

function EditModeLock.Initialize()
	hooksecurefunc(EditModeSystemSettingsDialog, 'AttachToSystemFrame', OnDialogAttached)
	for _, key in ipairs(CDM.VIEWER_KEYS) do
		CDM.Viewer(key).isLocked = true
		HookViewer(CDM.Viewer(key))
	end
	HookViewer(BuffBarCooldownViewer)
	EditModeLock.SyncBarsLock()

	EditModeManagerFrame:HookScript('OnShow', OnManagerShow)
	EditModeManagerFrame:HookScript('OnHide', OnManagerHide)
	if EditModeManagerFrame:IsShown() then StartEditing() end
end
