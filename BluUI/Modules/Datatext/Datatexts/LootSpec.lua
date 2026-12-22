local _, BUI = ...

local Datatext = BUI.Datatext
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local BUILib = BUI.BUILibClient

local CURRENT_SPEC_ICON = 132222
local PANEL = { width = 230, inset = 10, bottom = 10, noteHeight = 16 }
local ICON = { top = 30, size = 30, gap = 6 }
local ROW = { top = 70, height = 22, gap = 2, inset = 4 }
local MENU = { width = 220, gap = 6 }
local MAX_SPECS = 4
local INACTIVE_ALPHA = 0.5

local GetSpecialization = C_SpecializationInfo.GetSpecialization
local GetSpecializationInfo = C_SpecializationInfo.GetSpecializationInfo

local panel
local lootSpecName = ''
-- a loadout switch is a cast, this one is still on its way
local pending

-- low level characters have no spec yet
local function CurrentSpec()
	local index = GetSpecialization()
	if not index then return nil, 'None' end
	local id, name = GetSpecializationInfo(index)
	return id, name or '?'
end

local function Read()
	local before = lootSpecName
	local id = GetLootSpecialization()
	if id == 0 then
		_, lootSpecName = CurrentSpec()
	else
		_, lootSpecName = GetSpecializationInfoByID(id)
	end
	return lootSpecName ~= before
end

local function ShowError(message)
	if message and message ~= '' then UIErrorsFrame:AddExternalErrorMessage(message) end
end

-- opens on the side that has room for it
local function OpenMenu(row, items)
	local scale = UIParent:GetEffectiveScale() / row:GetEffectiveScale()
	local opensLeft = row:GetRight() + MENU.gap + MENU.width > UIParent:GetRight() * scale
	local _, middle = row:GetCenter()
	local side = middle < UIParent:GetTop() * scale / 2 and 'BOTTOM' or 'TOP'
	BUI.Skinning.ContextMenu(items, {
		anchor = row, width = MENU.width, offsetY = 0,
		point = side .. (opensLeft and 'RIGHT' or 'LEFT'),
		relPt = side .. (opensLeft and 'LEFT' or 'RIGHT'),
		offsetX = opensLeft and -MENU.gap or MENU.gap,
	})
end

local function OpenLootMenu(row)
	if InCombatLockdown() then return end
	local lootSpec = GetLootSpecialization()
	local _, currentName = CurrentSpec()
	local items = {
		{ title = 'Loot Specialization' },
		{
			text = 'Current Specialization (' .. currentName .. ')', icon = CURRENT_SPEC_ICON,
			checked = lootSpec == 0, callback = function() SetLootSpecialization(0) end,
		},
		{ separator = true },
	}
	for index = 1, GetNumSpecializations() do
		local id, name, _, icon = GetSpecializationInfo(index)
		items[#items + 1] = { text = name, icon = icon, checked = lootSpec == id, callback = function() SetLootSpecialization(id) end }
	end
	OpenMenu(row, items)
end

-- the talent window keeps its own idea of what's selected
local function SelectInTalentWindow(loadout)
	if PlayerSpellsFrame then PlayerSpellsFrame.TalentsFrame:SetSelectedSavedConfigID(loadout, false, true) end
end

local function FinishLoadout(switch)
	C_ClassTalents.UpdateLastSelectedSavedConfigID(switch.spec, switch.loadout)
	if switch.wasStarter then C_ClassTalents.SetStarterBuildActive(false) end
	SelectInTalentWindow(switch.loadout)
end

local function LoadLoadout(spec, loadout)
	local switch = { spec = spec, loadout = loadout, wasStarter = C_ClassTalents.GetStarterBuildActive() }
	local result, problem = C_ClassTalents.LoadConfig(loadout, true)
	if result == Enum.LoadConfigResult.Error then
		ShowError(problem)
	elseif result == Enum.LoadConfigResult.NoChangesNecessary then
		FinishLoadout(switch)
	else
		pending = switch
	end
end

local function LoadStarterBuild()
	if not C_ClassTalents.GetStarterBuildActive() then C_ClassTalents.SetStarterBuildActive(true) end
	SelectInTalentWindow(Constants.TraitConsts.STARTER_BUILD_TRAIT_CONFIG_ID)
end

local function OpenLoadoutMenu(row)
	local spec = CurrentSpec()
	if InCombatLockdown() or not spec then return end
	local onStarter = C_ClassTalents.GetStarterBuildActive()
	local current = not onStarter and C_ClassTalents.GetLastSelectedSavedConfigID(spec)
	local items = { { title = 'Loadouts' } }
	if C_ClassTalents.GetHasStarterBuild() then
		items[2] = { text = BUI.Tools.STARTER_BUILD, checked = onStarter, callback = LoadStarterBuild }
	end
	for _, loadout in ipairs(C_ClassTalents.GetConfigIDsBySpecID(spec)) do
		local info = C_Traits.GetConfigInfo(loadout)
		if info then
			items[#items + 1] = { text = info.name, checked = loadout == current, callback = function() LoadLoadout(spec, loadout) end }
		end
	end
	if #items == 1 then items[2] = { text = 'No saved loadouts', disabled = true } end
	OpenMenu(row, items)
end

local function SwitchSpec(index)
	if index == GetSpecialization() then return end
	if InCombatLockdown() then return ShowError(ERR_NOT_IN_COMBAT) end
	local canSwitch, problem = C_SpecializationInfo.CanPlayerUseTalentSpecUI()
	if not canSwitch then return ShowError(problem) end
	C_SpecializationInfo.SetSpecialization(index)
end

local function CreateSpecButton(index)
	local button = CreateFrame('Button', nil, panel)
	button:SetSize(Pixel.Scale(ICON.size), Pixel.Scale(ICON.size))
	button:SetPoint('TOPLEFT', Pixel.Scale(PANEL.inset + (index - 1) * (ICON.size + ICON.gap)), Pixel.Scale(-ICON.top))
	Pixel.ApplyBorder(button, 1)
	local edge = Pixel.GetBorderSize(button)
	button.icon = button:CreateTexture(nil, 'ARTWORK')
	button.icon:SetPoint('TOPLEFT', edge, -edge)
	button.icon:SetPoint('BOTTOMRIGHT', -edge, edge)
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	button:SetScript('OnEnter', function()
		button:SetAlpha(1)
		GameTooltip:SetOwner(button, 'ANCHOR_TOP')
		GameTooltip:SetText(button.specName, 1, 1, 1)
		if button.isActive then
			GameTooltip:AddLine('Active specialization', 0.7, 0.7, 0.7)
		else
			GameTooltip:AddLine('Click to switch', 1, 0.82, 0)
		end
		GameTooltip:Show()
	end)
	button:SetScript('OnLeave', function()
		button:SetAlpha(button.isActive and 1 or INACTIVE_ALPHA)
		GameTooltip:Hide()
	end)
	button:SetScript('OnClick', function() SwitchSpec(index) end)
	return button
end

local function CreateRow(index, label, Open)
	local row = CreateFrame('Button', nil, panel)
	local top = Pixel.Scale(-(ROW.top + (index - 1) * (ROW.height + ROW.gap)))
	local side = Pixel.Scale(PANEL.inset - ROW.inset)
	row:SetHeight(Pixel.Scale(ROW.height))
	row:SetPoint('TOPLEFT', side, top)
	row:SetPoint('TOPRIGHT', -side, top)

	local hover = row:CreateTexture(nil, 'BACKGROUND')
	hover:SetAllPoints()
	hover:Hide()
	Painter.Fill(hover, 'skinLine')

	local name = Datatext.PanelText(row, 11, 'skinLabel')
	name:SetPoint('LEFT', Pixel.Scale(ROW.inset), 0)
	name:SetText(label)

	local arrow = row:CreateTexture(nil, 'OVERLAY')
	arrow:SetTexture(BUILib.GetLibMedia('dropdown'))
	arrow:SetSize(Pixel.Scale(9), Pixel.Scale(9))
	arrow:SetRotation(math.pi / 2)
	arrow:SetPoint('RIGHT', -Pixel.Scale(ROW.inset), 0)
	Painter.Tint(arrow, 'skinLabel')

	row.value = Datatext.PanelText(row, 11, 'skinText')
	row.value:SetJustifyH('RIGHT')
	row.value:SetWordWrap(false)
	row.value:SetPoint('LEFT', name, 'RIGHT', Pixel.Scale(8), 0)
	row.value:SetPoint('RIGHT', arrow, 'LEFT', -Pixel.Scale(6), 0)

	row:SetScript('OnEnter', function() hover:Show() end)
	row:SetScript('OnLeave', function() hover:Hide() end)
	row:SetScript('OnClick', Open)
	return row
end

local function CreatePanel()
	panel = Datatext.CreateHoverPanel('BUI_DatatextLootSpec', PANEL.width)
	panel.title:SetText('Specialization')
	panel.current = Datatext.PanelText(panel, 12, 'skinText')
	panel.current:SetPoint('TOPRIGHT', -Pixel.Scale(PANEL.inset), Pixel.Scale(-8))

	panel.specButtons = {}
	for index = 1, MAX_SPECS do panel.specButtons[index] = CreateSpecButton(index) end
	panel.loadout = CreateRow(1, 'Loadout', OpenLoadoutMenu)
	panel.loot = CreateRow(2, 'Loot', OpenLootMenu)

	panel.note = Datatext.PanelText(panel, 10, 'skinLabel')
	panel.note:SetPoint('TOPLEFT', panel.loot, 'BOTTOMLEFT', Pixel.Scale(ROW.inset), Pixel.Scale(-ROW.gap - 2))
	panel.note:SetText('Loot follows your current specialization')
end

local function RenderPanel()
	local spec, specName = CurrentSpec()
	local activeIndex, specCount = GetSpecialization(), GetNumSpecializations()
	for index, button in ipairs(panel.specButtons) do
		button:SetShown(index <= specCount)
		if index <= specCount then
			local _, name, _, icon = GetSpecializationInfo(index)
			button.specName, button.isActive = name, index == activeIndex
			button.icon:SetTexture(icon)
			button:SetAlpha(button.isActive and 1 or INACTIVE_ALPHA)
			Pixel.SetBorderColor(button, BUI.ThemeColor(button.isActive and 'skinText' or 'skinBorder'))
		end
	end
	panel.current:SetText(specName)
	panel.loadout.value:SetText(spec and BUI.Tools.ActiveLoadoutName(spec) or 'None')
	panel.loot.value:SetText(lootSpecName)

	local followsSpec = GetLootSpecialization() == 0
	panel.note:SetShown(followsSpec)
	panel:SetHeight(Pixel.Scale(ROW.top + 2 * (ROW.height + ROW.gap) + (followsSpec and PANEL.noteHeight or 0) + PANEL.bottom))
end

Datatext.Register('lootSpec', {
	name = 'Loot & Spec', show = 'showLootSpec', label = 'Loot:',
	events = {
		'PLAYER_LOOT_SPEC_UPDATED', 'PLAYER_ENTERING_WORLD', 'TRAIT_CONFIG_UPDATED', 'TRAIT_CONFIG_LIST_UPDATED',
		'CONFIG_COMMIT_FAILED', 'SELECTED_LOADOUT_CHANGED',
	},
	playerEvent = 'PLAYER_SPECIALIZATION_CHANGED',
	Read = Read,
	OnEvent = function(event)
		if pending and event == 'TRAIT_CONFIG_UPDATED' then FinishLoadout(pending) end
		if event == 'TRAIT_CONFIG_UPDATED' or event == 'CONFIG_COMMIT_FAILED' then pending = nil end
		Datatext.Update('lootSpec')
		if panel and panel:IsShown() then RenderPanel() end
	end,
	Value = function(_, Colored) return Colored(lootSpecName) end,
	Sample = function(_, Colored) return Colored('Spec') end,
	OnClick = function(button) return button == 'LeftButton' end,
	OnEnter = function(hit)
		if not panel then CreatePanel() end
		if not panel:Claim(hit) then return end
		RenderPanel()
		panel:PlaceAtBar()
		panel:Reveal()
	end,
})
