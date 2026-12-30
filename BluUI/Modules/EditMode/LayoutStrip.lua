local _, BUI = ...

local EditMode = BUI.EditMode
local Kit = BUI.Skinning.Kit
local Panel = EditMode.Panel
local Pixel = BUI.Pixel

local STRIP = { pad = 14, gap = 6 }
local CARD = { pad = 8, screen = 224, name = 30 }
local SCREEN = { 0.09, 0.094, 0.114 }
local HOVER = { 0.106, 0.196, 0.314, 0.9 }
-- yours stand out, then the group and the boss. the rest is just there
local TONES = {
	rest = { layer = 0, color = { 0.173, 0.184, 0.216 } },
	group = { layer = 1, color = { 0.29, 0.388, 0.522 } },
	yours = { layer = 2, color = { 0.875, 0.902, 0.937 } },
}
local TONE_OF = {
	['unitFrame.player'] = 'yours', ['unitFrame.target'] = 'yours', ['cooldowns.essential'] = 'yours',
	['unitFrame.party'] = 'group', ['unitFrame.raid'] = 'group', ['unitFrame.boss'] = 'group',
}

local strip
local cards = {}

local function EnterCard(card)
	card.hover:Show()
	EditMode.TryLayout(card.plan)
end

-- in between two of them you keep looking at the same one
local function LeaveStrip()
	if not strip:IsMouseOver() then EditMode.TryYours() end
end

local function NewCard()
	local card = CreateFrame('Button', nil, strip)
	card.boxes = {}
	card.hover = card:CreateTexture(nil, 'BACKGROUND')
	card.hover:SetAllPoints()
	card.hover:SetColorTexture(unpack(HOVER))
	card.hover:Hide()
	card.screen = CreateFrame('Frame', nil, card)
	card.screen:SetPoint('TOP', 0, -CARD.pad)
	card.screen:SetClipsChildren(true)
	local back = card.screen:CreateTexture(nil, 'BACKGROUND')
	back:SetAllPoints()
	back:SetColorTexture(unpack(SCREEN))
	card.name = Kit.Text(card, '', Panel.TEXT.label, 'text')
	card.name:SetPoint('CENTER', card, 'BOTTOM', 0, CARD.name / 2)
	card:SetScript('OnClick', function() EditMode.KeepLayout(card.plan) end)
	card:SetScript('OnEnter', EnterCard)
	card:SetScript('OnLeave', function()
		card.hover:Hide()
		LeaveStrip()
	end)
	return card
end

-- a pixel smaller than it is, or two that touch look like one
local function DrawBox(card, index, thing, rect, scale)
	local box = BUI.Tools.PoolGet(card.boxes, index, function() return card.screen:CreateTexture() end)
	local tone = TONES[TONE_OF[thing.key] or thing.group == 'Power' and 'yours' or 'rest']
	box:SetDrawLayer('ARTWORK', tone.layer)
	box:SetColorTexture(unpack(tone.color))
	box:SetPoint('BOTTOMLEFT', rect.left * scale, rect.bottom * scale)
	box:SetSize(math.max(1, rect.width * scale - 1), math.max(1, rect.height * scale - 1))
	box:Show()
end

local function DrawPlan(card, plan, scale)
	card.plan = plan
	card.name:SetText(plan.name)
	local count = 0
	for thing, rect in pairs(plan.rects) do
		count = count + 1
		DrawBox(card, count, thing, rect, scale)
	end
	BUI.Tools.PoolHideFrom(card.boxes, count + 1)
end

local function Build()
	strip = Panel.Bare(0)
	Panel.DarkBack(strip)
	strip:SetScript('OnLeave', LeaveStrip)
	strip:SetPoint('TOP', 0, -EditMode.UnderTopBar())
end

function EditMode.ShowLayoutStrip(plans)
	if not strip then Build() end
	local screenWidth, screenHeight = UIParent:GetSize()
	local scale = CARD.screen / screenWidth
	local width, height = CARD.screen + CARD.pad * 2, Pixel.Scale(screenHeight * scale) + CARD.pad + CARD.name
	for index, plan in ipairs(plans) do
		local card = BUI.Tools.PoolGet(cards, index, NewCard)
		card:SetSize(width, height)
		card.hover:Hide()
		card.screen:SetSize(CARD.screen, height - CARD.pad - CARD.name)
		card:SetPoint('TOPLEFT', STRIP.pad + (width + STRIP.gap) * (index - 1), -STRIP.pad)
		DrawPlan(card, plan, scale)
	end
	strip:SetSize(STRIP.pad * 2 + (width + STRIP.gap) * #plans - STRIP.gap, height + STRIP.pad * 2)
	strip:Show()
end

function EditMode.HideLayoutStrip()
	strip:Hide()
end
