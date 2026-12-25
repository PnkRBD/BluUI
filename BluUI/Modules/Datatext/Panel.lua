local _, BUI = ...

local Datatext = BUI.Datatext
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local Widget = BUI.BUILibClient.Widget
local Controls = BUI.BUILibClient.Controls

local CHECK_SECONDS, LINGER_SECONDS = 0.1, 0.5
local GAP = { bar = 6, cursor = 14 }

local function MinimapMenuOpen()
	local menu = _G.BUI_MinimapMenu
	return menu and menu:IsShown()
end

function Datatext.HoversBlocked(bar)
	return InCombatLockdown() and bar.config.hideHoversInCombat or MinimapMenuOpen()
end

local function IsOnMap(bar)
	return bar.config == Datatext.GetMinimapDB()
end

-- the plain tooltips
local Tip = {}
Datatext.Tip = Tip

function Tip.Open(hit, title)
	if IsOnMap(hit.bar) then
		GameTooltip:SetOwner(hit, 'ANCHOR_NONE')
		BUI.Minimap.PlaceTip(GameTooltip)
	else
		local _, middle = hit:GetCenter()
		GameTooltip:SetOwner(hit, middle > UIParent:GetHeight() / 2 and 'ANCHOR_BOTTOM' or 'ANCHOR_TOP')
	end
	GameTooltip:ClearLines()
	GameTooltip:AddLine(title, 1, 1, 1)
end

function Tip.Heading(text)
	GameTooltip:AddLine(' ')
	GameTooltip:AddLine(text, 1, 1, 1)
end

function Tip.Row(label, value, color)
	local red, green, blue = 1, 1, 1
	if color then red, green, blue = unpack(color) end
	GameTooltip:AddDoubleLine(label, value, 0.7, 0.7, 0.7, red, green, blue)
end

function Tip.Note(text)
	GameTooltip:AddLine(text, 0.5, 0.5, 0.5)
end

function Tip.Hints(...)
	GameTooltip:AddLine(' ')
	for index = 1, select('#', ...), 2 do
		local button, action = select(index, ...)
		GameTooltip:AddLine(button .. '  ' .. Datatext.Tint('ffffff', action), 1, 0.82, 0)
	end
	GameTooltip:Show()
end

-- the bigger panels, they stay while the mouse is on them
local panels = {}

local HoverPanel = {}

function HoverPanel:StopFades()
	self.fading = false
	self.fadeIn:Stop()
	self.fadeOut:Stop()
	self:SetAlpha(1)
end

function HoverPanel:FadeAway()
	if self.fading then return end
	self:StopFades()
	self.fading = true
	self.fadeOut:Play()
end

function HoverPanel:HideNow()
	self:StopFades()
	self:Hide()
end

function HoverPanel:Reveal()
	self.idle = 0
	self:StopFades()
	self:Show()
	self.fadeIn:Play()
end

-- false when it's already up, then it only follows the new spot
function HoverPanel:Claim(anchor)
	self.anchor = anchor
	return not self:IsShown() or self.fading
end

-- same spot as the tooltips around the map, unless that's across the map from the text you're on
function HoverPanel:PlaceByMap(bar)
	if not IsOnMap(bar) or not bar.config.anchor:find(BUI.Minimap.TipSide()) then return false end
	BUI.Minimap.PlaceTip(self)
	return true
end

function HoverPanel:PlaceAtCursor()
	if self:PlaceByMap(self.anchor.bar) then return end
	local scale = UIParent:GetEffectiveScale()
	local x, y = GetCursorPosition()
	x, y = x / scale, y / scale
	local gap = Pixel.Scale(GAP.cursor)
	self:ClearAllPoints()
	if y - self:GetHeight() < 40 then
		self:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', x + gap, y + gap)
	else
		self:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', x + gap, y - gap)
	end
end

function HoverPanel:PlaceAtBar()
	if self:PlaceByMap(self.anchor.bar) then return end
	local anchor, bar = self.anchor, self.anchor.bar.frame
	local scale = self:GetEffectiveScale()
	local barScale = bar:GetEffectiveScale() / scale
	local middle = anchor:GetCenter() * anchor:GetEffectiveScale() / scale
	local top, bottom = bar:GetTop() * barScale, bar:GetBottom() * barScale
	local gap = Pixel.Scale(GAP.bar)
	self:ClearAllPoints()
	if top + bottom > UIParent:GetHeight() then
		self:SetPoint('TOP', UIParent, 'BOTTOMLEFT', middle, bottom - gap)
	else
		self:SetPoint('BOTTOM', UIParent, 'BOTTOMLEFT', middle, top + gap)
	end
end

function HoverPanel:InUse()
	return self:IsMouseOver() or self.anchor:IsMouseOver() or Controls.ContextMenuIsMouseOver()
end

function HoverPanel:Check()
	if MinimapMenuOpen() then
		self:HideNow()
	elseif self:InUse() then
		self.idle = 0
		if self.fading then self:StopFades() end
	elseif not self.fading then
		self.idle = self.idle + CHECK_SECONDS
		if self.idle > LINGER_SECONDS then self:FadeAway() end
	end
end

local function OnUpdate(panel, elapsed)
	panel.sinceCheck = panel.sinceCheck + elapsed
	if panel.sinceCheck < CHECK_SECONDS then return end
	panel.sinceCheck = 0
	panel:Check()
end

local function CreateFade(panel, from, to, seconds, smoothing)
	local group = panel:CreateAnimationGroup()
	local fade = group:CreateAnimation('Alpha')
	fade:SetFromAlpha(from)
	fade:SetToAlpha(to)
	fade:SetDuration(seconds)
	fade:SetSmoothing(smoothing)
	return group
end

function Datatext.PanelText(parent, size, role)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, BUI.BUILibClient.Font, '')
	if role then Painter.Text(text, role) end
	return text
end

function Datatext.RoleTint(role, text)
	return Datatext.Tint(BUI.Hex(BUI.ThemeColor(role)), text)
end

function Datatext.CreateHoverPanel(name, width)
	local panel = Mixin(CreateFrame('Frame', name, UIParent), HoverPanel)
	panel:SetWidth(Pixel.Scale(width))
	panel:SetFrameStrata('DIALOG')
	panel:SetFrameLevel(200)
	panel:SetClampedToScreen(true)
	panel:EnableMouse(true)
	panel:Hide()

	local fill, edge = Widget.DrawSquareShape(panel, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, 'BACKGROUND', 0, Pixel.PixelSize(1))
	Painter.Custom(fill, function() fill:SetVertexColor(BUI.Premade.Look.DefaultBackground()) end)
	Painter.Tint(edge, 'skinBorder')

	panel.title = Datatext.PanelText(panel, 12, 'skinTitle')
	panel.title:SetPoint('TOPLEFT', Pixel.Scale(10), Pixel.Scale(-8))

	panel.fadeIn = CreateFade(panel, 0, 1, 0.12, 'OUT')
	panel.fadeOut = CreateFade(panel, 1, 0, 0.22, 'IN')
	panel.fadeOut:SetScript('OnFinished', function() panel:HideNow() end)

	panel.sinceCheck = 0
	panel:SetScript('OnUpdate', OnUpdate)
	panels[#panels + 1] = panel
	return panel
end

-- the "Left-Click Whisper" line at the bottom, buttons and actions in turn
function Datatext.PanelHints(panel, ...)
	local hints = { ... }
	local text = Datatext.PanelText(panel, 10)
	text:SetPoint('BOTTOMLEFT', Pixel.Scale(10), Pixel.Scale(7))
	Painter.Custom(text, function()
		local words = {}
		for index = 1, #hints, 2 do words[#words + 1] = Datatext.RoleTint('skinText', hints[index]) .. ' ' .. hints[index + 1] end
		text:SetTextColor(BUI.ThemeColor('skinLabel'))
		text:SetText(table.concat(words, '   '))
	end)
	return text
end

function Datatext.HoverShownFor(bar)
	for _, panel in ipairs(panels) do
		if panel:IsShown() and panel.anchor.bar == bar then return true end
	end
	return false
end

function Datatext.HideHoversInCombat()
	for _, panel in ipairs(panels) do
		if panel:IsShown() and panel.anchor.bar.config.hideHoversInCombat then panel:HideNow() end
	end
end
