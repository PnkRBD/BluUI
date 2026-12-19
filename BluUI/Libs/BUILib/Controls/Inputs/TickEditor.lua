local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

function Controls.TickEditor(parent, options)
	local track = CreateFrame('Button', nil, Widget.Unwrap(parent))
	track:SetSize(220, 24)
	track:RegisterForClicks('LeftButtonUp')

	local background = track:CreateTexture(nil, 'BACKGROUND')
	background:SetAllPoints()
	background:SetColorTexture(0.13, 0.13, 0.145, 1)

	local hint = track:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(hint, BUILib.GetFont(), 9, '')
	hint:SetTextColor(0.45, 0.45, 0.48, 1)
	hint:SetPoint('CENTER')
	hint:SetText('Click to add a tick')

	local ghost = track:CreateTexture(nil, 'ARTWORK')
	ghost:SetColorTexture(1, 1, 1, 1)
	ghost:SetWidth(2)
	ghost:Hide()

	local label = track:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(label, BUILib.GetFont(), 10, 'OUTLINE')
	label:Hide()

	local markers = {}
	local draggedIndex
	local hovering = false
	local DrawMarkers

	local function PercentX(percent)
		return track:GetWidth() * percent / 100
	end

	local function CursorPercent()
		local x = GetCursorPosition() / track:GetEffectiveScale() - track:GetLeft()
		local percent = math.floor(x / track:GetWidth() * 100 + 0.5)
		return math.clamp(percent, 1, 99)
	end

	local function PlaceLine(region, percent)
		local x = PercentX(percent)
		region:ClearAllPoints()
		region:SetPoint('TOP', track, 'TOPLEFT', x, 0)
		region:SetPoint('BOTTOM', track, 'BOTTOMLEFT', x, 0)
	end

	local function ShowLabel(percent, red, green, blue)
		local x = PercentX(percent)
		label:SetText(percent .. '%')
		label:SetTextColor(red, green, blue, 1)
		label:ClearAllPoints()

		if percent > 85 then
			label:SetPoint('RIGHT', track, 'LEFT', x - 6, 0)
		else
			label:SetPoint('LEFT', track, 'LEFT', x + 6, 0)
		end
		label:Show()
	end

	local function HoveredMarker()
		for _, marker in ipairs(markers) do
			if marker:IsShown() and marker:IsMouseOver() then return marker end
		end
	end

	local function FollowCursor()
		if draggedIndex then
			local list = options.get()
			local percent = CursorPercent()
			if list[draggedIndex] ~= percent then
				list[draggedIndex] = percent
				DrawMarkers()
				options.onChange()
			end

			local red, green, blue = Theme.GetAccent()
			ShowLabel(percent, red, green, blue)
			ghost:Hide()
			return
		end

		if not track:IsMouseOver() then
			ghost:Hide()
			label:Hide()
			return
		end

		local marker = HoveredMarker()
		if marker then
			ghost:Hide()
			ShowLabel(options.get()[marker.index], 1, 1, 1)
			return
		end

		local percent = CursorPercent()
		local red, green, blue = Theme.GetAccent()
		PlaceLine(ghost, percent)
		ghost:SetVertexColor(red, green, blue, 0.6)
		ghost:Show()
		ShowLabel(percent, red, green, blue)
	end

	local function StartFollowing()
		track:SetScript('OnUpdate', FollowCursor)
	end

	local function StopFollowing()
		if draggedIndex or hovering then return end

		track:SetScript('OnUpdate', nil)
		ghost:Hide()
		label:Hide()
	end

	local function Commit()
		local list = options.get()
		table.sort(list)
		for index = #list, 2, -1 do
			if list[index] == list[index - 1] then table.remove(list, index) end
		end

		options.onChange()
		DrawMarkers()
	end

	local function RemoveMarker(marker)
		if draggedIndex then return end

		table.remove(options.get(), marker.index)
		Commit()
	end

	local function StartDrag(marker)
		draggedIndex = marker.index
		StartFollowing()
	end

	local function StopDrag()
		draggedIndex = nil
		Commit()
		StopFollowing()
	end

	local function MarkerEnter(marker)
		local red, green, blue = Theme.GetAccent()
		hovering = true
		StartFollowing()
		marker.line:SetVertexColor(red, green, blue, 1)
		Widget.ShowTip(marker, 'Drag to move, right-click to remove')
	end

	local function MarkerLeave(marker)
		hovering = track:IsMouseOver()
		StopFollowing()
		marker.line:SetVertexColor(options.color())
		Widget.HideTip()
	end

	local function NewMarker()
		local marker = CreateFrame('Button', nil, track)
		marker:SetWidth(12)
		marker:RegisterForClicks('RightButtonUp')
		marker:RegisterForDrag('LeftButton')

		marker.line = marker:CreateTexture(nil, 'ARTWORK')
		marker.line:SetColorTexture(1, 1, 1, 1)
		marker.line:SetPoint('TOP')
		marker.line:SetPoint('BOTTOM')

		marker:SetScript('OnClick', RemoveMarker)
		marker:SetScript('OnDragStart', StartDrag)
		marker:SetScript('OnDragStop', StopDrag)
		marker:SetScript('OnEnter', MarkerEnter)
		marker:SetScript('OnLeave', MarkerLeave)
		return marker
	end

	function DrawMarkers()
		local list = options.get()
		local lineWidth = math.max(2, options.width())
		local red, green, blue, alpha = options.color()

		for index, percent in ipairs(list) do
			local marker = markers[index] or NewMarker()
			markers[index] = marker
			marker.index = index
			marker.line:SetWidth(lineWidth)
			marker.line:SetVertexColor(red, green, blue, alpha)
			PlaceLine(marker, percent)
			marker:Show()
		end

		for index = #list + 1, #markers do markers[index]:Hide() end
		hint:SetShown(#list == 0)
	end

	track:SetScript('OnEnter', function()
		hovering = true
		StartFollowing()
	end)
	track:SetScript('OnLeave', function()
		hovering = false
		StopFollowing()
	end)
	track:SetScript('OnClick', function()
		local list = options.get()
		local percent = CursorPercent()
		if tContains(list, percent) then return end

		table.insert(list, percent)
		Commit()
	end)
	track:SetScript('OnSizeChanged', DrawMarkers)

	track.Refresh = DrawMarkers
	DrawMarkers()
	return Widget.Wrap(track)
end
