local _, BUI = ...

local Portals = BUI.PortalManager
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local Scale = Pixel.Scale

local EVENT_KEY = 'PortalManager.Strip'
local ICON = 44

local strip
local buttons = {}

local function Pitch()
	return Scale(ICON) + Pixel.PixelSize(1)
end

local function ByName(first, second)
	return first.name < second.name
end

local function ButtonEnter(button)
	local run = button.run
	GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
	GameTooltip:SetText(button.entry.name, 1, 1, 1)
	if run then
		GameTooltip:AddLine(('+%d  %s'):format(run.level, Portals.RunTime(run)), Portals.RunColor(run))
	elseif Portals.HasKey(button.entry) then
		GameTooltip:AddLine('No run this season', 0.6, 0.6, 0.6)
	end
	if not button.known then GameTooltip:AddLine('Teleport not learned', 0.6, 0.6, 0.6) end
	GameTooltip:Show()
end

local function AddButton()
	local edge = Pixel.PixelSize(1)
	local button = Portals.SpellButton(strip)
	button:SetSize(Scale(ICON), Scale(ICON))
	button:SetPoint('TOP', 0, -#buttons * Pitch())
	button:SetScript('OnEnter', ButtonEnter)
	button.icon:SetPoint('TOPLEFT', edge, -edge)
	button.icon:SetPoint('BOTTOMRIGHT', -edge, edge)

	-- text has to sit over the cooldown swipe
	local plate = CreateFrame('Frame', nil, button)
	plate:SetAllPoints(button.icon)
	plate:SetFrameLevel(button.cooldown:GetFrameLevel() + 1)
	button.level = plate:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(button.level, 14, BUI.BUILibClient.Font, 'OUTLINE')
	button.level:SetPoint('BOTTOMRIGHT', Scale(-2), Scale(1))
	button.name = plate:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(button.name, 10, BUI.BUILibClient.Font, 'OUTLINE')
	button.name:SetPoint('TOPLEFT', Scale(2), Scale(-1))
	Painter.Text(button.name, 'skinTitle')
	buttons[#buttons + 1] = button
end

local function FillButton(button, entry)
	local run = Portals.BestRun(entry)
	button.entry, button.run = entry, run
	Portals.SetPortal(button, entry)
	button.name:SetText(Portals.ShortName(entry.name))
	button.level:SetText(run and strip.options.levels() and '+' .. run.level or '')
	if run then button.level:SetTextColor(Portals.RunColor(run)) end
end

-- no combat checks, the Premade Groups window is always shut in a fight
function Portals.RefreshStrip()
	if not strip or not strip:IsShown() then return end
	local entries = strip.options.icons() and Portals.SeasonEntries(Portals.CurrentSeason()) or {}
	table.sort(entries, ByName)

	while #buttons < #entries do AddButton() end
	for index, button in ipairs(buttons) do
		if entries[index] then FillButton(button, entries[index]) else button:Hide() end
	end
	strip:SetSize(Scale(ICON), math.max(1, #entries * Pitch() - Pixel.PixelSize(1)))
	Portals.ShowCooldowns(buttons)
end

local QueueRefresh = BUI.Dispatcher.New(Portals.RefreshStrip)

local EVENTS = {
	SPELL_UPDATE_COOLDOWN = BUI.Dispatcher.New(function() Portals.ShowCooldowns(buttons) end),
	SPELLS_CHANGED = QueueRefresh,
	CHALLENGE_MODE_MAPS_UPDATE = function()
		Portals.ReadMaps()
		QueueRefresh()
	end,
}

function Portals.ShowStrip(parent, options)
	if not BUI.Skinning.IsSkinEnabled('portalManager') then return end
	if not strip then
		strip = CreateFrame('Frame', nil, parent)
		strip:SetPoint('TOPLEFT', parent, 'TOPRIGHT', -Pixel.PixelSize(1), 0)
		strip.options = options
	end
	strip:Show()
	for event, handler in pairs(EVENTS) do BUI.Events:Register(event, EVENT_KEY, handler) end
	C_MythicPlus.RequestMapInfo()
	Portals.ReadMaps()
	Portals.RefreshStrip()
end

function Portals.HideStrip()
	if not strip then return end
	BUI.Events:UnregisterAll(EVENT_KEY)
	strip:Hide()
end
