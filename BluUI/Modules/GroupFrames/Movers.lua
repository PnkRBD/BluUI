local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local Dragging = BUI.Dragging
local Snap = BUI.Pixel.Snap

local sections = {
	party = {
		Headers = function() return { GroupFrames.headers.party } end,
		Place = function() GroupFrames.RefreshPartyAnchor() end,
		PreviewShown = GroupFrames.IsPartyPreviewShown,
		SetPreview = GroupFrames.SetPartyPreview,
	},
	raid = {
		Headers = GroupFrames.PreviewRaidHeaders,
		Place = GroupFrames.PlaceRaidHeaders,
		PreviewShown = GroupFrames.IsRaidPreviewShown,
		SetPreview = GroupFrames.SetRaidPreview,
	},
}

local function Measure(section)
	local left, bottom, right, top = math.huge, math.huge, -math.huge, -math.huge
	local screenScale = UIParent:GetEffectiveScale()
	local function Grow(child)
		if not child:IsVisible() then return end
		local x, y, width, height = child:GetRect()
		if not x then return end
		local scale = child:GetEffectiveScale() / screenScale
		left, bottom = math.min(left, x * scale), math.min(bottom, y * scale)
		right, top = math.max(right, (x + width) * scale), math.max(top, (y + height) * scale)
	end
	for _, header in ipairs(section.Headers()) do GroupFrames.ForEachHeaderChild(header, Grow) end
	if left == math.huge then return nil end
	return left, bottom, right - left, top - bottom
end

-- anchored party frames move their offset, free ones move their spot
local function OffsetKeys(key)
	local settings = GroupFrames.GetDB()[key]
	if key == 'party' and BUI.ResolveAnchorFrame(settings.anchorFrame, settings.anchorPoint) then return 'anchorOffsetX', 'anchorOffsetY' end
	return 'x', 'y'
end

function GroupFrames.RefitMover(key)
	local section = sections[key]
	local mover = section.mover
	if not mover or mover.dragActive then return end

	local left, bottom, width, height
	if section.unlocked then left, bottom, width, height = Measure(section) end
	mover:SetShown(left ~= nil)
	if not left then return end

	local settings = GroupFrames.GetDB()[key]
	mover:ClearAllPoints()
	mover:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', left, bottom)
	mover:SetSize(width, height)
	mover.keyX, mover.keyY = OffsetKeys(key)
	mover.startX, mover.startY = settings[mover.keyX], settings[mover.keyY]
	mover.centerX, mover.centerY = Dragging.GetCenterOffset(mover)
end

local function CreateMover(key)
	local mover = CreateFrame('Frame', nil, UIParent)
	mover:SetFrameStrata('MEDIUM')
	mover:SetFrameLevel(200)
	mover:Hide()

	local function Follow(x, y)
		local settings = GroupFrames.GetDB()[key]
		settings[mover.keyX] = Snap(mover.startX + x - mover.centerX)
		settings[mover.keyY] = Snap(mover.startY + y - mover.centerY)
		-- combat started mid-drag, the frames catch up after
		if InCombatLockdown() then
			GroupFrames.Refresh(key)
		else
			sections[key].Place()
		end
	end

	Dragging.MakeDraggable(mover, {
		clamp = true,
		showHint = true,
		showUnlockedBg = true,
		isLocked = InCombatLockdown,
		onDragging = Follow,
		onPositionChanged = function(x, y)
			Follow(x, y)
			GroupFrames.RefitMover(key)
		end,
		onRightClick = function() GroupFrames.SetMoverUnlocked(key, false) end,
	})
	sections[key].mover = mover
end

function GroupFrames.IsMoverUnlocked(key)
	return sections[key].unlocked == true
end

function GroupFrames.SetMoverUnlocked(key, unlock)
	local section = sections[key]
	if unlock == GroupFrames.IsMoverUnlocked(key) then return end
	if unlock and (InCombatLockdown() or not GroupFrames.headers[key]) then return end

	section.unlocked = unlock
	if unlock then
		if not section.mover then CreateMover(key) end
		section.ownPreview = not section.PreviewShown()
		if section.ownPreview then section.SetPreview(true) end
		-- new frames have no size until the next frame
		C_Timer.After(0, function() GroupFrames.RefitMover(key) end)
	end
	GroupFrames.RefitMover(key)
	if not unlock and section.ownPreview then
		section.ownPreview = false
		section.SetPreview(false)
	end
	BUI.NotifyModuleChange('unitFramePreview')
end

function GroupFrames.LockMovers()
	GroupFrames.SetMoverUnlocked('party', false)
	GroupFrames.SetMoverUnlocked('raid', false)
end
