local _, BUI = ...

local BUILib = BUI.BUILibClient
local Skin = BUI.Skinning
local Readout = Skin.Readout
local IsSecret = BUI.Tools.IsSecretValue

local SLOTS = {
	{ name = 'Head', side = 'RIGHT', enchant = true },
	{ name = 'Neck', side = 'RIGHT' },
	{ name = 'Shoulder', side = 'RIGHT', enchant = true },
	{ name = 'Back', side = 'RIGHT' },
	{ name = 'Chest', side = 'RIGHT', enchant = true },
	{ name = 'Shirt', side = 'RIGHT', cosmetic = true },
	{ name = 'Tabard', side = 'RIGHT', cosmetic = true },
	{ name = 'Wrist', side = 'RIGHT' },
	{ name = 'Hands', side = 'LEFT' },
	{ name = 'Waist', side = 'LEFT' },
	{ name = 'Legs', side = 'LEFT', enchant = true },
	{ name = 'Feet', side = 'LEFT', enchant = true },
	{ name = 'Finger0', side = 'LEFT', enchant = true },
	{ name = 'Finger1', side = 'LEFT', enchant = true },
	{ name = 'Trinket0', side = 'LEFT' },
	{ name = 'Trinket1', side = 'LEFT' },
	{ name = 'MainHand', side = 'LEFT', enchant = true },
	{ name = 'SecondaryHand', side = 'RIGHT', enchant = 'weapon' },
}
local SLOT_CONTENT = { 'icon', 'IconOverlay', 'IconOverlay2', 'searchOverlay' }
-- wide enough for the text on both sides and somebody in the middle
local WIDTH = 490
local LABEL = { gap = 5, line = 13, enchantWidth = 130 }
local GEMS = { size = 14, pad = 1, inset = 2 }
local PVP_BRACKETS = { 'RatedBG', 'Arena2v2', 'Arena3v3', 'RatedSoloShuffle', 'RatedBGBlitz' }

local slotButtons = {}
local overlay, itemLevelText, ratingText
local isSkinned = false
local gameWidth

local context = Skin.Define('inspect', {
	name = 'Inspect',
	description = 'The inspect window: dark shell, library tabs, framed equipment slots with quality edges and item levels, their M+ rating, flat PvP ratings and guild panel. Preview needs an inspectable target.',
	icon = 'Interface/Icons/INV_Misc_Spyglass_03',
})
local Fade, Body = context.Fade, context.Body

local function Settings()
	return BUI.GetDB().skinning
end

local function ApplyScale()
	InspectFrame:SetScale(Settings().inspectScale / 100)
end

-- the game hangs these off the left side, the rest finds its own way
local function SetWindowWidth(width)
	local shift = (width - InspectFrame:GetWidth()) / 2
	InspectFrame:SetWidth(width)
	for _, region in ipairs({ InspectModelFrame, InspectMainHandSlot, InspectPVPFrame.BG, InspectGuildFrameBanner }) do
		region:AdjustPointsOffset(shift, 0)
	end
end

local function IsKnown(value)
	return value and not IsSecret(value) and value > 0
end

local function UpdateItemLevel()
	local unit = InspectFrame.unit
	local level = unit and C_PaperDollInfo.GetInspectItemLevel(unit)
	itemLevelText:SetText(IsKnown(level) and math.round(level) or '')
end

local function UpdateRating()
	local unit = InspectFrame.unit
	local summary = unit and C_PlayerInfo.GetPlayerMythicPlusRatingSummary(unit)
	local score = summary and summary.currentSeasonScore
	if not IsKnown(score) then
		ratingText:SetText('')
		return
	end
	ratingText:SetText(math.floor(score))
	ratingText:SetTextColor(BUI.Tools.DungeonScoreColor(score):GetRGB())
end

local function ColorEdge(button)
	if button.hasItem and InspectFrame.unit then
		-- the item number alone has no idea what it got upgraded to
		Skin.SetIconEdgeColor(button.icon, Skin.QualityColor(GetInventoryItemLink(InspectFrame.unit, button:GetID())))
	else
		Skin.SetIconEdgeColor(button.icon)
	end
end

local function PaintEnchant(labels, unit, slotID, enchant, canEnchant)
	local hover = labels.hover
	if enchant ~= '' then
		Readout.PaintEnchant(labels.enchant, hover, enchant)
		hover.unit, hover.slot = unit, slotID
		hover:Show()
	elseif canEnchant and Readout.AtEnchantLevel(unit) then
		Readout.PaintMissingEnchant(labels.enchant, hover)
		hover.unit = nil
		hover:Show()
	else
		labels.enchant:SetText('')
		hover:Hide()
	end
end

local function ClearLabels(labels)
	labels.level:SetText('')
	labels.track:SetText('')
	labels.enchant:SetText('')
	labels.hover:Hide()
	Readout.RefreshGems(labels, nil, GEMS)
end

local function UpdateLabels(button)
	local labels, slot = button._buiLabels, button._buiInfo
	local unit, slotID = InspectFrame.unit, button:GetID()
	local link = button.hasItem and unit and GetInventoryItemLink(unit, slotID)
	if not link or slot.cosmetic then return ClearLabels(labels) end

	local canEnchant = Readout.CanHaveEnchant(slot, link)
	local track, trackColor, enchant = Readout.Read(unit, slotID, link, canEnchant, slot.side == 'LEFT')
	local red, green, blue = unpack(trackColor or { Skin.QualityColor(link) })

	local level = C_Item.GetDetailedItemLevelInfo(link)
	labels.level:SetText(IsKnown(level) and level or '')
	labels.level:SetTextColor(red, green, blue, 0.9)
	labels.track:SetText(track or '')
	labels.track:SetTextColor(red, green, blue, 0.6)
	PaintEnchant(labels, unit, slotID, enchant, canEnchant)
	Readout.RefreshGems(labels, link, GEMS)
end

local function RefreshSlot(button)
	if not button._buiLabels then return end
	ColorEdge(button)
	UpdateLabels(button)
end

local function RefreshReadouts()
	for _, button in ipairs(slotButtons) do RefreshSlot(button) end
	UpdateItemLevel()
	UpdateRating()
end

local function ShowEnchantTip(hover)
	GameTooltip:SetOwner(hover, hover.anchor)
	if hover.unit and GetInventoryItemLink(hover.unit, hover.slot) then
		GameTooltip:SetInventoryItem(hover.unit, hover.slot)
	elseif hover.tooltip ~= '' then
		GameTooltip:SetText(hover.tooltip, 1, 1, 1, 1, true)
	else
		GameTooltip:Hide()
		return
	end
	GameTooltip:Show()
end

-- outer is the side of the slot the text sits on, the text itself leans back towards the slot
local function PlaceLabel(region, button, outer, y)
	local inner = outer == 'RIGHT' and 'LEFT' or 'RIGHT'
	region:SetPoint(inner, button, outer, outer == 'RIGHT' and LABEL.gap or -LABEL.gap, y)
	return inner
end

local function SlotText(button, outer, y, size)
	local text = overlay:CreateFontString(nil, 'OVERLAY')
	BUI.SetFont(text, BUILib.Font, size, '')
	text:SetJustifyH(PlaceLabel(text, button, outer, y))
	return text
end

local function EnchantHover(button, outer)
	local hover = CreateFrame('Frame', nil, overlay)
	hover:SetSize(LABEL.enchantWidth, 14)
	PlaceLabel(hover, button, outer, -LABEL.line)
	hover:EnableMouse(true)
	hover.anchor = 'ANCHOR_' .. outer
	hover:SetScript('OnEnter', ShowEnchantTip)
	hover:SetScript('OnLeave', GameTooltip_Hide)
	return hover
end

local function SlotLabels(button, outer)
	local labels = {
		button = button,
		gems = {},
		level = SlotText(button, outer, LABEL.line, 11),
		track = SlotText(button, outer, 0, 10),
		enchant = SlotText(button, outer, -LABEL.line, 9),
		hover = EnchantHover(button, outer),
	}
	labels.enchant:SetWordWrap(false)
	labels.enchant:SetWidth(LABEL.enchantWidth)
	return labels
end

local function SkinSlot(slot)
	local button = _G['Inspect' .. slot.name .. 'Slot']
	if not button._buiLabels then
		local highlight = button:GetHighlightTexture()
		highlight:SetBlendMode('BLEND')
		Skin.RowHighlight(button, 0.22)
		Skin.SquareIcon(button, button.icon)
		Skin.TipCount(button.Count)

		context.Keep(highlight)
		for _, key in ipairs(SLOT_CONTENT) do context.Keep(button[key]) end
		button._buiInfo, button._buiLabels = slot, SlotLabels(button, slot.side)
		table.insert(slotButtons, button)
	end
	context.FadeRegions(button)
	RefreshSlot(button)
end

local function CornerText(side)
	local anchor, corner = InspectPaperDollItemsFrame, 'TOP' .. side
	local sign = side == 'RIGHT' and -1 or 1
	local text = overlay:CreateFontString(nil, 'OVERLAY', nil, 7)
	BUI.SetFont(text, BUILib.Font, 24, 'OUTLINE')
	text:SetJustifyH(side)
	text:SetJustifyV('MIDDLE')
	text:SetPoint(corner, anchor, corner, sign * 8, -20)
	text:SetPoint(side == 'RIGHT' and 'BOTTOMLEFT' or 'BOTTOMRIGHT', anchor, corner, sign * 110, -67)
	return text
end

local function BuildOverlay()
	overlay = CreateFrame('Frame', nil, InspectPaperDollFrame)
	overlay:SetAllPoints()
	GEMS.parent = overlay
	itemLevelText = CornerText('RIGHT')
	itemLevelText:SetTextColor(1, 0.82, 0, 1)
	ratingText = CornerText('LEFT')
end

local function SkinPaperDoll()
	if not overlay then BuildOverlay() end
	overlay:SetFrameLevel(InspectPaperDollFrame:GetFrameLevel() + 20)
	Body(InspectLevelText)
	context.Button(InspectPaperDollFrame.ViewButton)
	context.FadeRegions(InspectModelFrame)
	for _, slot in ipairs(SLOTS) do SkinSlot(slot) end
end

-- Blizzard's talents button sits on the character, we line it up with the tabs
local function TalentsTab()
	local button = InspectPaperDollItemsFrame.InspectTalents
	button:SetParent(InspectFrame)
	button:SetHeight(InspectFrameTab1:GetHeight())
	button:SetFrameLevel(InspectFrameTab1:GetFrameLevel())
	return button
end

local function SkinBracket(bracket)
	context.Title(bracket.BGType)
	Skin.TipFont(bracket.RatingLabel, 'label')
	Skin.TipFont(bracket.RecordLabel, 'label')
	Body(bracket.Rating)
	Body(bracket.Record)
end

local function SkinPvpTalent(slot)
	Fade(slot.Shadow)
	Fade(slot.Border)
	if slot._buiPvpSlot then return end
	slot._buiPvpSlot = true
	Skin.SquareIcon(slot, slot.Texture)
end

local function SkinPvp()
	local pvp = InspectPVPFrame
	Fade(pvp.BG)
	Body(pvp.HKs)
	Skin.TipFont(pvp.HonorLevel, 'title', 1.2)
	for _, key in ipairs(PVP_BRACKETS) do SkinBracket(pvp[key]) end
	for _, slot in ipairs(pvp.Slots) do SkinPvpTalent(slot) end
end

local function SkinGuild()
	local guild = InspectGuildFrame
	Fade(InspectGuildFrameBG)
	Skin.TipFont(guild.guildName, 'title', 1.5)
	Body(guild.guildRealmName)
	Body(guild.guildLevel)
	Body(guild.guildNumMembers)
	context.FadeKeys(guild.Points, { 'LeftCap', 'RightCap' })
	context.Face(guild.Points.SumText)
end

local function SkinWindow(frame)
	isSkinned = true
	gameWidth = gameWidth or frame:GetWidth()
	SetWindowWidth(WIDTH)
	context.Chrome(frame)
	context.Shell(frame.Inset)
	Skin.RegisterTabStrip(frame, { InspectFrameTab1, InspectFrameTab2, InspectFrameTab3, TalentsTab() }, context)
	SkinPaperDoll()
	SkinPvp()
	SkinGuild()
end

local RefreshLoadedItems = BUI.Dispatcher.New(function()
	if isSkinned and InspectFrame:IsShown() then RefreshReadouts() end
end)

local function StopWaitingForItems()
	BUI.Events:Unregister('GET_ITEM_INFO_RECEIVED', 'Skin.InspectLevels')
end

local function RefreshWindow(frame)
	BUI.Events:Register('GET_ITEM_INFO_RECEIVED', 'Skin.InspectLevels', RefreshLoadedItems)
	overlay:Show()
	RefreshReadouts()
	ApplyScale()
	Skin.RefreshTabStrip(frame)
end

local function OnInspectReady()
	-- anybody inspecting anything lands here, opening the window reads it all again anyway
	if not isSkinned or not InspectFrame:IsShown() then return end
	RefreshReadouts()
	Skin.RefreshTabStrip(InspectFrame)
end

local function InstallWindow()
	context.Hook('InspectPaperDollItemSlotButton_Update', RefreshSlot)
	context.Hook('SetPaperDollBackground', function(model)
		if model == InspectModelFrame then model.BackgroundOverlay:SetAlpha(0) end
	end)
	BUI.Events:Register('INSPECT_READY', 'Skin.InspectLevels', context.Guard(OnInspectReady))
	InspectFrame:HookScript('OnHide', StopWaitingForItems)
end

context.Window('InspectFrame', { skin = SkinWindow, show = RefreshWindow, install = InstallWindow, enable = ApplyScale })

context.OnDisable(function()
	if isSkinned then SetWindowWidth(gameWidth) end
	isSkinned = false
	StopWaitingForItems()
	if overlay then overlay:Hide() end
	if InspectFrame then InspectFrame:SetScale(1) end
end)

context.info.settings = {
	{
		label = 'Scale %', min = 80, max = 150, step = 1,
		get = function() return Settings().inspectScale end,
		set = function(percent)
			Settings().inspectScale = percent
			if InspectFrame then ApplyScale() end
		end,
	},
}
