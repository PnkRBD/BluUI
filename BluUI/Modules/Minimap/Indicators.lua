local _, BUI = ...

local Minimap = BUI.Minimap

local FOLIO_SIZE = 32

local cluster = _G.MinimapCluster
local folio = _G.ExpansionLandingPageMinimapButton

local function FitQueueEye(frame, size)
	local eye = frame.Eye
	eye:SetFrameLevel(frame:GetFrameLevel() - 1)
	eye:SetScale(size / (math.max(frame:GetWidth(), eye:GetWidth()) * frame:GetScale()))
end

-- the letter only shows once its animation has played
local function RestoreMailIcon(frame)
	if HasNewMail() and not frame.MailIcon:IsShown() then frame:TryPlayMailNotification() end
end

local indicators = {
	{
		key = 'queue',
		hide = 'minimapHideQueue',
		frame = _G.QueueStatusButton,
		atlas = 'groupfinder-eye-single',
		Fit = FitQueueEye,
	},
	{
		key = 'mail',
		hide = 'minimapHideMail',
		frame = cluster.IndicatorFrame.MailFrame,
		art = _G.MiniMapMailIcon,
		icon = 'Interface\\Icons\\INV_Letter_15',
		OnShow = RestoreMailIcon,
	},
	{
		key = 'crafting',
		hide = 'minimapHideCrafting',
		frame = cluster.IndicatorFrame.CraftingOrderFrame,
		art = _G.MiniMapCraftingOrderIcon,
		icon = 'Interface\\Icons\\Trade_BlackSmithing',
	},
	{
		key = 'missions',
		hide = 'minimapHideGarrison',
		frame = folio,
		icon = 'Interface\\Icons\\INV_Misc_Book_09',
	},
}

local byKey = {}
for _, indicator in ipairs(indicators) do byKey[indicator.key] = indicator end

local function LiveAtlas(indicator)
	if indicator.atlas then return indicator.atlas end
	-- the folio gets new art every expansion
	local art = indicator.art or folio:GetNormalTexture()
	return art:GetAtlas()
end

function Minimap.ApplyIndicatorArt(texture, key)
	local indicator = byKey[key]
	local atlas = LiveAtlas(indicator)
	if atlas then
		texture:SetAtlas(atlas)
		return texture:SetTexCoord(0, 1, 0, 1)
	end

	texture:SetTexture(indicator.icon)
	texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

-- how much of its box the picture fills, so the preview draws it the same size
function Minimap.IndicatorArtShare(key)
	local indicator = byKey[key]
	if not indicator.art or not indicator.width then return 1 end

	local artSize = math.max(indicator.art:GetSize())
	if artSize <= 0 then return 1 end
	return math.min(1, artSize / math.max(indicator.width, indicator.height))
end

local function PlaceInCell(indicator)
	local frame, cell = indicator.frame, indicator.cell
	local fitted = indicator.cellSize * BUI.MinimapIconBars.Zoom(indicator.key)
	if frame:GetParent() ~= cell.host then frame:SetParent(cell.host) end
	frame:SetSize(indicator.width, indicator.height)
	frame:SetScale(fitted / math.max(indicator.width, indicator.height))
	frame:ClearAllPoints()
	frame:SetPoint('CENTER', cell, 'CENTER')
	frame:SetFrameStrata(cell:GetFrameStrata())
	frame:SetFrameLevel(cell:GetFrameLevel() + 2)
	if indicator.Fit then indicator.Fit(frame, fitted) end
end

local function Settle(indicator)
	indicator.placing = true
	if indicator.cell then
		PlaceInCell(indicator)
	elseif indicator.frame:GetParent() ~= Minimap.attic then
		indicator.frame:SetParent(Minimap.attic)
	end
	indicator.placing = false
end

local function Place(indicator, cell, size)
	indicator.cell, indicator.cellSize = cell, size
	Settle(indicator)
end

local function Park(indicator)
	indicator.cell = nil
	Settle(indicator)
end

local function IsWanted(indicator)
	return not BUI.GetDB().interface[indicator.hide] and indicator.frame:IsShown()
end

function Minimap.RefreshIndicators()
	if not Minimap.IsLive() then return end

	local wanted = {}
	for _, indicator in ipairs(indicators) do
		indicator.onBar = IsWanted(indicator)
		if indicator.onBar then
			wanted[#wanted + 1] = indicator
		else
			indicator:Park()
		end
	end
	BUI.MinimapIconBars.SetMapIcons(wanted)
end

-- every expansion ships its own size of folio
local function LockFolioSize()
	local locking = false
	local function Lock()
		if locking then return end
		locking = true
		folio:SetSize(FOLIO_SIZE, FOLIO_SIZE)
		locking = false
	end

	Lock()
	hooksecurefunc(folio, 'SetSize', Lock)
end

local function Watch(indicator)
	local frame = indicator.frame
	indicator.width, indicator.height = frame:GetSize()
	indicator.Place, indicator.Park = Place, Park

	local function Reassert()
		if not indicator.placing then Settle(indicator) end
	end
	hooksecurefunc(frame, 'SetPoint', Reassert)
	hooksecurefunc(frame, 'SetScale', Reassert)

	local function Changed()
		if IsWanted(indicator) ~= indicator.onBar then Minimap.RefreshIndicators() end
	end
	hooksecurefunc(frame, 'Show', Changed)
	hooksecurefunc(frame, 'Hide', Changed)
	hooksecurefunc(frame, 'SetShown', Changed)

	frame:HookScript('OnEnter', Minimap.TooltipByMap)
	if indicator.OnShow then frame:HookScript('OnShow', indicator.OnShow) end
end

function Minimap.WatchIndicators()
	LockFolioSize()
	for _, indicator in ipairs(indicators) do Watch(indicator) end
end
