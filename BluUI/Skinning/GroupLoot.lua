local _, BUI = ...
local IsSecret = BUI.Tools.IsSecretValue

local ipairs = ipairs

local Skin = BUI.Skinning
local SELECTED_COLOR = Skin.SELECTED_COLOR

local WIDTH, HEIGHT = 300, 48
local ROLL_STEP = HEIGHT + 1
local EXAMPLES = {
	{ name = 'Example Epic Sword', icon = 'Interface/Icons/INV_Sword_04', quality = 4, need = true, timeLeft = 0.8 },
	{ name = 'Example Rare Helm', icon = 'Interface/Icons/INV_Helmet_25', quality = 3, need = true, transmog = true, timeLeft = 0.55 },
	{ name = 'Example Rare Trinket', icon = 'Interface/Icons/INV_Misc_Gem_01', quality = 3, need = false, timeLeft = 0.3 },
}

local context = Skin.Define('grouploot', {
	name = 'Loot Rolls',
	description = 'Need, greed and pass roll popups drawn like the BluUI tooltip, with a quality border on the item.',
	icon = 'Interface/Buttons/UI-GroupLoot-Dice-Up',
	settings = {
		{
			label = 'Stack new rolls below the first one',
			get = function() return BUI.GetDB().skinning.grouplootGrowDown == true end,
			set = function(value)
				BUI.GetDB().skinning.grouplootGrowDown = value
				Skin.ToastAnchors.Refresh('lootrolls')
			end,
		},
	},
	unlock = {
		tooltip = 'Unlock position. Drag the roll popup window, then click again to lock.',
		get = function() return Skin.ToastAnchors.IsUnlocked('lootrolls') end,
		set = function(value) Skin.ToastAnchors.SetUnlocked('lootrolls', value) end,
	},
})
local Enabled, Fade = context.Enabled, context.Fade

local skinned = {}
-- the container also holds bonus rolls and what they won, those are not ours to touch
local isLootRoll = {}

local function Place(region, ...)
	region:ClearAllPoints()
	region:SetPoint(...)
end

local function RaiseTimer(frame)
	if Enabled() then frame.Timer:SetFrameLevel(frame:GetFrameLevel() + 1) end
end

local function LayoutRoll(frame)
	local iconFrame, name, timer, buttons = frame.IconFrame, frame.Name, frame.Timer, frame.LootButtonContainer
	frame:SetSize(WIDTH, HEIGHT)

	iconFrame:SetSize(32, 32)
	Place(iconFrame, 'LEFT', 8, 2)
	iconFrame.Icon:SetAllPoints(iconFrame)

	for _, button in ipairs(buttons.LootButtons) do button:SetSize(26, 26) end
	Place(buttons.PassButton, 'RIGHT', frame, -8, 2)
	Place(buttons.GreedButton, 'RIGHT', buttons.PassButton, 'LEFT', -4, 0)
	Place(buttons.NeedButton, 'RIGHT', buttons.GreedButton, 'LEFT', -4, 0)

	Place(name, 'LEFT', iconFrame, 'RIGHT', 8, 0)
	name:SetPoint('RIGHT', buttons.NeedButton, 'LEFT', -8, 0)
	name:SetWordWrap(false)

	Place(timer, 'BOTTOMLEFT', 1, 1)
	timer:SetPoint('BOTTOMRIGHT', -1, 1)
	timer:SetHeight(3)
end

local function SkinRoll(frame)
	local iconFrame, timer = frame.IconFrame, frame.Timer
	Fade(frame.Background)
	Fade(frame.Border)
	Fade(iconFrame.Border)
	LayoutRoll(frame)
	context.Shell(frame)
	Skin.TipFace(frame.Name, 'body')
	Skin.SquareIcon(iconFrame, iconFrame.Icon)
	timer:SetStatusBarTexture(BUI.GetGlobalTexture())
	BUI.Tools.SetColorTex(timer.Background, 0, 0, 0, 0.5)
	RaiseTimer(frame)
end

local function ColorRoll(frame, quality)
	local r, g, b = 0, 0, 0
	local color = quality and not IsSecret(quality) and quality >= 2 and ITEM_QUALITY_COLORS[quality]
	if color then r, g, b = color.r, color.g, color.b end
	Skin.SetIconEdgeColor(frame.IconFrame.Icon, r, g, b)
	frame.Timer:SetStatusBarColor(SELECTED_COLOR[1], SELECTED_COLOR[2], SELECTED_COLOR[3], 1)
end

local RefreshRolls = BUI.Dispatcher.New(function()
	if not Enabled() then return end

	for _, frame in pairs(GroupLootContainer.rollFrames) do
		if isLootRoll[frame] then
			if not skinned[frame] then
				skinned[frame] = true
				SkinRoll(frame)
			end
			ColorRoll(frame, (select(4, GetLootRollItemInfo(frame.rollID))))
		end
	end
end)

local function Example(parent, roll)
	local frame = CreateFrame('Frame', nil, parent, 'MKBGroupLootFrameTemplate')
	frame:SetParent(parent)
	-- the template sits higher than the edit mode, and jumps to the front when it shows
	frame:SetFrameStrata(parent:GetFrameStrata())
	frame:SetToplevel(false)
	EventRegistry:UnregisterFrameEventAndCallback('OPEN_MASTER_LOOT_LIST', frame)
	frame:UnregisterAllEvents()
	for _, script in ipairs({ 'OnShow', 'OnHide', 'OnEvent', 'OnUpdate' }) do frame:SetScript(script, nil) end

	local buttons = frame.LootButtonContainer
	frame.IconFrame:EnableMouse(false)
	for _, button in ipairs(buttons.LootButtons) do button:EnableMouse(false) end
	SkinRoll(frame)
	ColorRoll(frame, roll.quality)

	local color = ITEM_QUALITY_COLORS[roll.quality]
	frame.IconFrame.Icon:SetTexture(roll.icon)
	frame.Name:SetText(roll.name)
	frame.Name:SetVertexColor(color.r, color.g, color.b)

	local SetNeed = roll.need and GroupLootFrame_EnableLootButton or GroupLootFrame_DisableLootButton
	SetNeed(buttons.NeedButton)
	buttons.TransmogButton:SetShown(roll.transmog == true)
	buttons.GreedButton:SetShown(not roll.transmog)
	frame.Timer:SetMinMaxValues(0, 1)
	frame.Timer:SetValue(roll.timeLeft)
	frame:Show()
	return frame
end

local function ExampleStack(anchor)
	local holder = CreateFrame('Frame', nil, anchor)
	holder:SetSize(WIDTH, #EXAMPLES * ROLL_STEP - 1)
	for index, roll in ipairs(EXAMPLES) do
		Place(Example(holder, roll), 'TOP', 0, (1 - index) * ROLL_STEP)
	end
	return holder
end

local function GrowPoint()
	return BUI.GetDB().skinning.grouplootGrowDown and 'TOP' or 'BOTTOM'
end

local function StackRolls(container, anchor)
	local point = GrowPoint()
	local direction = point == 'TOP' and -1 or 1
	local offset = 0
	for index = 1, container.maxIndex do
		local frame = container.rollFrames[index]
		if not frame or not Skin.ToastAnchors.Places(frame) then
			local isOurs = Enabled() and (not frame or isLootRoll[frame])
			local size = isOurs and ROLL_STEP or container.reservedSize
			if frame then Place(frame, 'CENTER', anchor, point, 0, direction * (offset + size / 2)) end
			offset = offset + size
		end
	end
end

context.Window('GroupLootContainer', {
	install = function()
		for index = 1, 4 do
			local frame = _G['GroupLootFrame' .. index]
			isLootRoll[frame] = true
			frame:HookScript('OnShow', RaiseTimer)
		end
		context.Hook('GroupLootContainer_Update', RefreshRolls)
	end,
	enable = RefreshRolls,
})

context.OnDisable(function() wipe(skinned) end)

Skin.ToastAnchors.Register({
	key = 'lootrolls',
	label = 'LOOT ROLLS',
	point = GrowPoint,
	sample = ExampleStack,
	pinned = true,
	defaultY = 260,
	frame = function() return GroupLootContainer end,
	apply = function(container, anchor)
		if not container:IsShown() then return end
		local point = GrowPoint()
		Place(container, point, anchor, point, 0, 0)
		StackRolls(container, anchor)
	end,
	hooks = function(reapply, anchor)
		hooksecurefunc(BottomManagedFrameContainer, 'Layout', reapply)
		hooksecurefunc('GroupLootContainer_Update', function(container) StackRolls(container, anchor) end)
	end,
})
