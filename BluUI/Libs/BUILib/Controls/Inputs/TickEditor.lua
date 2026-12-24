local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local Track = {}

function Track:PercentX(percent)
	return self:GetWidth() * percent / 100
end

function Track:CursorPercent()
	local x = GetCursorPosition() / self:GetEffectiveScale() - self:GetLeft()
	return math.clamp(math.round(x / self:GetWidth() * 100), 1, 99)
end

function Track:PlaceLine(line, percent)
	local x = self:PercentX(percent)
	line:ClearAllPoints()
	line:SetPoint('TOP', self, 'TOPLEFT', x, 0)
	line:SetPoint('BOTTOM', self, 'BOTTOMLEFT', x, 0)
end

function Track:ShowLabel(percent, red, green, blue)
	local x = self:PercentX(percent)
	self.label:SetText(percent .. '%')
	self.label:SetTextColor(red, green, blue, 1)
	self.label:ClearAllPoints()

	-- no room on the right any more
	if percent > 85 then
		self.label:SetPoint('RIGHT', self, 'LEFT', x - 6, 0)
	else
		self.label:SetPoint('LEFT', self, 'LEFT', x + 6, 0)
	end
	self.label:Show()
end

function Track:HoveredMarker()
	for _, marker in ipairs(self.markers) do
		if marker:IsShown() and marker:IsMouseOver() then return marker end
	end
end

function Track:DragTick()
	local ticks = self.options.get()
	local percent = self:CursorPercent()
	if ticks[self.dragged] ~= percent then
		ticks[self.dragged] = percent
		self:Draw()
		self.options.onChange()
	end

	self.ghost:Hide()
	self:ShowLabel(percent, Theme.GetAccent())
end

function Track:ShowGhost()
	local percent = self:CursorPercent()
	local red, green, blue = Theme.GetAccent()
	self:PlaceLine(self.ghost, percent)
	self.ghost:SetVertexColor(red, green, blue, 0.6)
	self.ghost:Show()
	self:ShowLabel(percent, red, green, blue)
end

function Track:HideGhost()
	self.ghost:Hide()
	self.label:Hide()
end

function Track:FollowCursor()
	if self.dragged then return self:DragTick() end
	if not self:IsMouseOver() then return self:HideGhost() end

	local marker = self:HoveredMarker()
	if not marker then return self:ShowGhost() end

	self.ghost:Hide()
	self:ShowLabel(self.options.get()[marker.index], 1, 1, 1)
end

function Track:StartFollowing()
	self:SetScript('OnUpdate', self.FollowCursor)
end

function Track:StopFollowing()
	if self.dragged or self.hovering then return end

	self:SetScript('OnUpdate', nil)
	self:HideGhost()
end

function Track:Commit()
	local ticks = self.options.get()
	table.sort(ticks)
	-- dropped on top of another one, keep one
	for index = #ticks, 2, -1 do
		if ticks[index] == ticks[index - 1] then table.remove(ticks, index) end
	end

	self.options.onChange()
	self:Draw()
end

function Track:AddTick()
	local ticks = self.options.get()
	local percent = self:CursorPercent()
	if tContains(ticks, percent) then return end

	table.insert(ticks, percent)
	self:Commit()
end

function Track:Draw()
	local ticks = self.options.get()
	local lineWidth = math.max(2, self.options.width())

	for index, percent in ipairs(ticks) do
		local marker = self.markers[index] or self:Marker(index)
		marker.line:SetWidth(lineWidth)
		marker.line:SetVertexColor(self.options.color())
		self:PlaceLine(marker, percent)
		marker:Show()
	end

	for index = #ticks + 1, #self.markers do self.markers[index]:Hide() end
	self.hint:SetShown(#ticks == 0)
end

local function RemoveTick(marker)
	local track = marker:GetParent()
	if track.dragged then return end

	table.remove(track.options.get(), marker.index)
	track:Commit()
end

local function StartDrag(marker)
	local track = marker:GetParent()
	track.dragged = marker.index
	track:StartFollowing()
end

local function StopDrag(marker)
	local track = marker:GetParent()
	track.dragged = nil
	track:Commit()
	track:StopFollowing()
end

local function MarkerEnter(marker)
	local track = marker:GetParent()
	track.hovering = true
	track:StartFollowing()

	local red, green, blue = Theme.GetAccent()
	marker.line:SetVertexColor(red, green, blue, 1)
	Widget.ShowTip(marker, 'Drag to move, right-click to remove')
end

local function MarkerLeave(marker)
	local track = marker:GetParent()
	track.hovering = track:IsMouseOver()
	track:StopFollowing()

	marker.line:SetVertexColor(track.options.color())
	Widget.HideTip()
end

function Track:Marker(index)
	local marker = CreateFrame('Button', nil, self)
	marker.index = index
	marker:SetWidth(12)
	marker:RegisterForClicks('RightButtonUp')
	marker:RegisterForDrag('LeftButton')

	marker.line = marker:CreateTexture(nil, 'ARTWORK')
	marker.line:SetColorTexture(1, 1, 1, 1)
	marker.line:SetPoint('TOP')
	marker.line:SetPoint('BOTTOM')

	marker:SetScript('OnClick', RemoveTick)
	marker:SetScript('OnDragStart', StartDrag)
	marker:SetScript('OnDragStop', StopDrag)
	marker:SetScript('OnEnter', MarkerEnter)
	marker:SetScript('OnLeave', MarkerLeave)

	self.markers[index] = marker
	return marker
end

function Controls.TickEditor(parent, options)
	local track = Mixin(CreateFrame('Button', nil, Widget.Unwrap(parent)), Track)
	track.options = options
	track.markers = {}
	track:SetSize(220, 24)
	track:RegisterForClicks('LeftButtonUp')

	local background = track:CreateTexture(nil, 'BACKGROUND')
	background:SetAllPoints()
	background:SetColorTexture(0.13, 0.13, 0.145, 1)

	track.hint = Controls.Text(track, 'Click to add a tick', 9, { 0.45, 0.45, 0.48, 1 })
	track.hint:SetPoint('CENTER')

	track.ghost = track:CreateTexture(nil, 'ARTWORK')
	track.ghost:SetColorTexture(1, 1, 1, 1)
	track.ghost:SetWidth(2)
	track.ghost:Hide()

	track.label = track:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(track.label, BUILib.Font, 10, 'OUTLINE')
	track.label:Hide()

	track:SetScript('OnEnter', function()
		track.hovering = true
		track:StartFollowing()
	end)
	track:SetScript('OnLeave', function()
		track.hovering = false
		track:StopFollowing()
	end)
	track:SetScript('OnClick', function() track:AddTick() end)
	track:SetScript('OnSizeChanged', track.Draw)

	function track.Refresh()
		track:Draw()
	end

	track:Draw()
	return Widget.Wrap(track)
end
