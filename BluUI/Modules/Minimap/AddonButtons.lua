local _, BUI = ...

local AddonButtons = {}
BUI.AddonButtons = AddonButtons

local Pixel = BUI.Pixel
local WoWMinimap = _G.Minimap
local LDBIcon = LibStub('LibDBIcon-1.0')

local LDB_PREFIX = 'LibDBIcon10_'
local OWN_BUTTON = LDB_PREFIX .. BUI.ADDON_NAME
local BORDER_TEXTURE_FILEID = 136430
local BACKGROUND_TEXTURE_FILEID = 136467
local ICON_CROP = 0.08

local IGNORED_NAMES = {
	GameTimeFrame = true,
	MinimapBackdrop = true,
	TimeManagerClockButton = true,
	QueueStatusButton = true,
	ExpansionLandingPageMinimapButton = true,
	AddonCompartmentFrame = true,
}

local IGNORED_PATTERNS = {
	'^GatherMatePin%d+$',
	'^HandyNotes.*Pin$',
}

local FROZEN_METHODS = { 'SetPoint', 'ClearAllPoints', 'SetParent', 'SetScale', 'SetSize', 'SetWidth', 'SetHeight' }
local CLICK_SCRIPTS = { 'OnMouseDown', 'OnMouseUp', 'OnClick' }
local MENU_WIDTH = 64

local buttons = {}
local captured = {}

local function DoNothing() end

local parking = CreateFrame('Frame')
parking:Hide()

local function HiddenNames()
	return BUI.GetDB().interface.iconBars.hidden
end

local function ShouldIgnore(frame)
	local name = frame:GetName()
	if not name then return false end
	if IGNORED_NAMES[name] then return true end
	for patternIndex = 1, #IGNORED_PATTERNS do
		if name:match(IGNORED_PATTERNS[patternIndex]) then return true end
	end
	return false
end

local function ClassifyTexture(region)
	local path = region:GetTexture()
	if path == BORDER_TEXTURE_FILEID
		or (type(path) == 'string' and path:lower():find('minimap%-trackingborder')) then
		return 'border'
	end
	if path == BACKGROUND_TEXTURE_FILEID
		or (type(path) == 'string' and path:lower():find('ui%-minimap%-background')) then
		return 'background'
	end
	return 'content'
end

local function FindIconTexture(button)
	local icon = button.Icon or button.icon
	if icon and icon.IsObjectType and icon:IsObjectType('Texture') then return icon end

	if button.GetNormalTexture then
		local normal = button:GetNormalTexture()
		if normal and (normal:GetTexture() or normal:GetAtlas()) and ClassifyTexture(normal) == 'content' then
			return normal
		end
	end

	local best, bestArea
	for _, region in pairs({ button:GetRegions() }) do
		if region:IsObjectType('Texture') and ClassifyTexture(region) == 'content' then
			local layer = region:GetDrawLayer()
			if layer == 'BACKGROUND' or layer == 'ARTWORK' then
				local texturePath = region:GetTexture()
				if region:GetDebugName():lower():find('icon', 1, true) or (type(texturePath) == 'string' and texturePath:lower():find('icon', 1, true)) then
					return region
				end
				local width, height = region:GetSize()
				local area = width * height
				if not bestArea or area > bestArea then best, bestArea = region, area end
			end
		end
	end
	return best
end

local function HasClickHandler(frame)
	if frame:HasScript('OnClick') and frame:GetScript('OnClick') then return true end
	if frame:HasScript('OnMouseUp') and frame:GetScript('OnMouseUp') then return true end
	if frame:HasScript('OnMouseDown') and frame:GetScript('OnMouseDown') then return true end
	return false
end

local function LooksLikeButton(frame)
	if frame:IsForbidden() or not frame:IsShown() then return false end
	local width, height = frame:GetSize()
	if width < 16 or height < 16 then return false end
	if width > 60 or height > 60 then return false end
	if math.abs(width - height) > 10 then return false end
	if HasClickHandler(frame) then return true end
	for _, child in pairs({ frame:GetChildren() }) do
		if HasClickHandler(child) then return true end
	end
	return false
end

local function FreezeButton(button)
	button:SetFixedFrameStrata(false)
	button:SetFixedFrameLevel(false)

	local original = {}
	for _, method in ipairs(FROZEN_METHODS) do
		original[method] = button[method]
		button[method] = DoNothing
	end
	button._buiOriginalFuncs = original
end

local function ShowMenu(button)
	local name = button:GetName()
	local iconBars = BUI.MinimapIconBars
	local items = {}
	if iconBars.BarOf(name) then
		items[1] = { text = 'Hide', callback = function() iconBars.Pin({ name }, nil) end }
	else
		items[1] = { text = 'Add', callback = function() iconBars.Pin({ name }, iconBars.Home()) end }
	end
	BUI.Skinning.ContextMenu(items, { anchor = button, atCursor = true, width = Pixel.Scale(MENU_WIDTH), compact = true })
end

local function GuardScript(button, script)
	local own = button:GetScript(script)
	button:SetScript(script, function(self, mouseButton, ...)
		if mouseButton ~= 'RightButton' then
			if own then own(self, mouseButton, ...) end
			return
		end
		if script == 'OnMouseUp' then ShowMenu(self) end
	end)
end

local function GuardRightClick(button)
	if button:IsProtected() or not button:GetName() then return end
	for _, script in ipairs(CLICK_SCRIPTS) do
		if button:HasScript(script) then GuardScript(button, script) end
	end
end

local function Park(button)
	button._buiOnBar = nil
	button._buiOriginalFuncs.SetParent(button, parking)
	button:Hide()
end
AddonButtons.Park = Park

local function TooltipByMap(button)
	if button._buiOnBar then BUI.Minimap.TooltipByMap(button) end
end

local function KeepCrop(icon)
	local crop = icon._buiCrop
	if crop then icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop) end
end

function AddonButtons.Dress(button, parent, size, inset, level, zoom, bordered)
	local original = button._buiOriginalFuncs
	if not button._buiTooltipHooked then
		button._buiTooltipHooked = true
		button:HookScript('OnEnter', TooltipByMap)
	end
	button._buiOnBar = true
	original.SetParent(button, parent)
	original.SetScale(button, 1)
	original.SetSize(button, size, size)
	button:SetFrameStrata('MEDIUM')
	button:SetFrameLevel(level)
	button:SetAlpha(1)

	local iconSize = size - inset * 2
	local icon = button._buiIcon
	if icon then
		icon:ClearAllPoints()
		icon:SetPoint('CENTER')
		icon:SetSize(iconSize, iconSize)
		icon._buiCrop = 0.5 - (0.5 - ICON_CROP) / zoom
		KeepCrop(icon)
		if icon.UpdateCoord and not icon._buiCropHooked then
			icon._buiCropHooked = true
			hooksecurefunc(icon, 'UpdateCoord', KeepCrop)
		end
		icon:Show()
	end

	local highlight = button.GetHighlightTexture and button:GetHighlightTexture()
	if highlight then
		highlight:ClearAllPoints()
		highlight:SetPoint('CENTER')
		highlight:SetSize(iconSize, iconSize)
	end

	local border = button._buiBorder
	border:ClearAllPoints()
	border:SetPoint('CENTER')
	border:SetSize(size, size)
	Pixel.ApplyBorder(border, 1, 0, 0, 0, bordered and 1 or 0)
	border:Show()
end

local function Shown(button, hidden)
	local name = button:GetName()
	if not name then return true end
	if name == OWN_BUTTON and BUI.IsMinimapButtonHidden() then return false end
	return not hidden[name]
end

local function Relayout()
	local hidden = HiddenNames()
	local shown = {}
	for index = 1, #buttons do
		local button = buttons[index]
		if Shown(button, hidden) then shown[#shown + 1] = button else Park(button) end
	end
	BUI.MinimapIconBars.SetButtons(shown)
end
AddonButtons.Refresh = Relayout

local QueueRelayout = BUI.Dispatcher.New(Relayout)

local function CaptureButton(button)
	if captured[button] or ShouldIgnore(button) then return end
	captured[button] = true

	FreezeButton(button)
	GuardRightClick(button)

	local iconTexture = FindIconTexture(button)
	for _, region in pairs({ button:GetRegions() }) do
		if region:IsObjectType('Texture') and region ~= iconTexture and ClassifyTexture(region) ~= 'content' then
			region:Hide()
		end
	end
	button._buiIcon = iconTexture
	button._buiBorder = CreateFrame('Frame', nil, button, 'BackdropTemplate')

	Park(button)
	buttons[#buttons + 1] = button
	QueueRelayout()
end

local function ScanChildren(parent)
	for _, child in pairs({ parent:GetChildren() }) do
		if not captured[child] and LooksLikeButton(child) then
			CaptureButton(child)
		end
	end
end

local function OnIconCreated(_, button)
	CaptureButton(button)
end

function AddonButtons.Start()
	LDBIcon.RegisterCallback(AddonButtons, 'LibDBIcon_IconCreated', OnIconCreated)
	for _, name in ipairs(LDBIcon:GetButtonList()) do
		CaptureButton(LDBIcon:GetMinimapButton(name))
	end
	ScanChildren(WoWMinimap)
	ScanChildren(_G.MinimapBackdrop)
end

function AddonButtons.Entries()
	local hidden = HiddenNames()
	local entries = {}
	for index = 1, #buttons do
		local button = buttons[index]
		local name = button:GetName()
		if name then
			entries[#entries + 1] = {
				id = name,
				label = (name:gsub('^' .. LDB_PREFIX, '')),
				icon = button._buiIcon and button._buiIcon:GetTexture(),
				hidden = hidden[name] == true,
				live = Shown(button, hidden),
			}
		end
	end
	return entries
end

function AddonButtons.SetHidden(name, hide)
	HiddenNames()[name] = hide or nil
	Relayout()
end
