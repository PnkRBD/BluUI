local _, BUI = ...

local AddonButtons = {}
BUI.AddonButtons = AddonButtons

local LDBIcon = LibStub('LibDBIcon-1.0')

local LDB_PREFIX = 'LibDBIcon10_'
local ICON_CROP = 0.08

-- the round rim and backing every minimap button comes with
local RIM_FILES = { [136430] = true, [136467] = true }
local RIM_NAMES = { 'minimap%-trackingborder', 'ui%-minimap%-background' }

local NOT_ADDONS = { QueueStatusButton = true, ExpansionLandingPageMinimapButton = true }
local MAP_PINS = { '^GatherMatePin%d+$', '^HandyNotes.*Pin$' }

local FROZEN_METHODS = { 'SetPoint', 'ClearAllPoints', 'SetParent', 'SetScale', 'SetSize', 'SetWidth', 'SetHeight' }

local icons = {}
local captured = {}

local parking = CreateFrame('Frame')
parking:Hide()

local function HiddenNames()
	return BUI.GetDB().interface.iconBars.hidden
end

local function MatchesAny(text, patterns)
	for _, pattern in ipairs(patterns) do
		if text:find(pattern) then return true end
	end
	return false
end

local function IsRim(texture)
	local file = texture:GetTexture()
	return RIM_FILES[file] or type(file) == 'string' and MatchesAny(file:lower(), RIM_NAMES)
end

local function SaysIcon(texture)
	local file = texture:GetTexture()
	return texture:GetDebugName():lower():find('icon', 1, true) or type(file) == 'string' and file:lower():find('icon', 1, true)
end

-- no name to go by, so take what says icon, or else the biggest picture
local function GuessIcon(button)
	local best, bestArea
	for _, region in ipairs({ button:GetRegions() }) do
		local layer = region:IsObjectType('Texture') and region:GetDrawLayer()
		if (layer == 'BACKGROUND' or layer == 'ARTWORK') and not IsRim(region) then
			if SaysIcon(region) then return region end

			local width, height = region:GetSize()
			if not bestArea or width * height > bestArea then best, bestArea = region, width * height end
		end
	end
	return best
end

local function FindIcon(button)
	local named = button.Icon or button.icon
	if named and named.IsObjectType and named:IsObjectType('Texture') then return named end

	local normal = button.GetNormalTexture and button:GetNormalTexture()
	if normal and (normal:GetTexture() or normal:GetAtlas()) and not IsRim(normal) then return normal end
	return GuessIcon(button)
end

local function TakesClicks(frame)
	for _, script in ipairs({ 'OnClick', 'OnMouseUp', 'OnMouseDown' }) do
		if frame:HasScript(script) and frame:GetScript(script) then return true end
	end
	return false
end

local function LooksLikeButton(frame)
	if frame:IsForbidden() or not frame:IsShown() then return false end

	local name = frame:GetName() or ''
	if NOT_ADDONS[name] or MatchesAny(name, MAP_PINS) then return false end

	local width, height = frame:GetSize()
	if math.min(width, height) < 16 or math.max(width, height) > 60 or math.abs(width - height) > 10 then return false end

	if TakesClicks(frame) then return true end
	for _, child in ipairs({ frame:GetChildren() }) do
		if TakesClicks(child) then return true end
	end
	return false
end

-- the addon keeps trying to move its button, so its calls go nowhere now
local function Freeze(button)
	button:SetFixedFrameStrata(false)
	button:SetFixedFrameLevel(false)

	local real = {}
	for _, method in ipairs(FROZEN_METHODS) do
		real[method] = button[method]
		button[method] = nop
	end
	return real
end

local Icon = {}
Icon.__index = Icon

function Icon:Crop()
	self.art:SetTexCoord(self.crop, 1 - self.crop, self.crop, 1 - self.crop)
end

function Icon:Place(cell, artSize)
	local button, real = self.button, self.real
	real.SetParent(button, cell)
	real.SetScale(button, 1)
	real.SetSize(button, cell:GetSize())
	real.ClearAllPoints(button)
	real.SetPoint(button, 'TOPLEFT', cell, 'TOPLEFT')
	button:SetFrameStrata('MEDIUM')
	button:SetFrameLevel(cell:GetFrameLevel() + 1)
	button:SetAlpha(1)

	if self.art then
		self.crop = 0.5 - (0.5 - ICON_CROP) / BUI.MinimapIconBars.Zoom(self.key)
		self:Crop()
		self.art:Show()
	end
	for _, texture in pairs({ self.art, button.GetHighlightTexture and button:GetHighlightTexture() }) do
		texture:ClearAllPoints()
		texture:SetPoint('CENTER')
		texture:SetSize(artSize, artSize)
	end
	button:Show()
end

function Icon:Park()
	self.real.SetParent(self.button, parking)
	self.button:Hide()
end

local function IsHidden(icon)
	return icon.off or icon.key and HiddenNames()[icon.key]
end

function AddonButtons.Refresh()
	local shown = {}
	for _, icon in ipairs(icons) do
		if IsHidden(icon) then icon:Park() else shown[#shown + 1] = icon end
	end
	BUI.MinimapIconBars.SetAddonIcons(shown)
end

local QueueRefresh = BUI.Dispatcher.New(AddonButtons.Refresh)

local function Capture(button)
	local icon = setmetatable({ key = button:GetName(), button = button, art = FindIcon(button), real = Freeze(button), crop = ICON_CROP }, Icon)
	for _, region in ipairs({ button:GetRegions() }) do
		if region ~= icon.art and region:IsObjectType('Texture') and IsRim(region) then region:Hide() end
	end
	-- the library puts its own crop back on every press
	if icon.art and icon.art.UpdateCoord then
		hooksecurefunc(icon.art, 'UpdateCoord', function() icon:Crop() end)
	end
	button:HookScript('OnEnter', BUI.Minimap.TooltipByMap)

	icon:Park()
	captured[button] = icon
	icons[#icons + 1] = icon
	QueueRefresh()
end

local function ScanChildren(parent)
	for _, child in ipairs({ parent:GetChildren() }) do
		if not captured[child] and LooksLikeButton(child) then Capture(child) end
	end
end

local function CaptureFromLibrary(button)
	Capture(button)
	captured[button].off = button.db and button.db.hide
end

-- addons turn their own buttons on and off through the library
function AddonButtons.Watch()
	LDBIcon.RegisterCallback(AddonButtons, 'LibDBIcon_IconCreated', function(_, button) CaptureFromLibrary(button) end)

	local function Switched(_, name)
		local button = LDBIcon:GetMinimapButton(name)
		if not captured[button] then return end
		captured[button].off = not button:IsShown()
		QueueRefresh()
	end
	for _, method in ipairs({ 'Show', 'Hide', 'Refresh' }) do hooksecurefunc(LDBIcon, method, Switched) end
end

function AddonButtons.Start()
	for _, name in ipairs(LDBIcon:GetButtonList()) do
		local button = LDBIcon:GetMinimapButton(name)
		if not captured[button] then CaptureFromLibrary(button) end
	end
	ScanChildren(_G.Minimap)
	ScanChildren(_G.MinimapBackdrop)
	-- a new profile hides different ones
	QueueRefresh()
end

function AddonButtons.Entries()
	local hidden = HiddenNames()
	local entries = {}
	for _, icon in ipairs(icons) do
		if icon.key then
			entries[#entries + 1] = {
				key = icon.key,
				label = (icon.key:gsub('^' .. LDB_PREFIX, '')),
				icon = icon.art and icon.art:GetTexture(),
				hidden = hidden[icon.key] == true,
			}
		end
	end
	return entries
end

-- turned off in the settings of the addon it belongs to
function AddonButtons.IsOff(name)
	for _, icon in ipairs(icons) do
		if icon.key == name then return icon.off and true or false end
	end
	return false
end

function AddonButtons.SetHidden(name, hide)
	HiddenNames()[name] = hide or nil
	AddonButtons.Refresh()
end
