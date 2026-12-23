local _, BUI = ...

local MoveFrames = BUI.MoveFrames
local Events = BUI.Events
local Widget = BUI.BUILibClient.Widget
local IsSecret = BUI.Tools.IsSecretValue

local CONFLICTING_ADDONS = { 'BlizzMove', 'MoveAnything' }
local NEVER_REMEMBER = { BonusRollFrame = true, PlayerChoiceFrame = true }
-- these pop up on their own, nobody wants to drag them back every time
local ALWAYS_REMEMBER = {
	BattleNetInviteFrame = true, BNToastFrame = true, LFDRoleCheckPopup = true, LFGInvitePopup = true, LFGListInviteDialog = true,
	LFGDungeonReadyDialog = true, LFGDungeonReadyStatus = true, LossOfControlFrame = true, PVPReadyDialog = true,
	QuickJoinRoleSelectionFrame = true, ReadyCheckFrame = true, RolePollPopup = true,
}
local OFFSCREEN_MARGIN = 4

local windows = {}
-- everything you can grab, a window is usually its own handle
local handles = {}
local started = false
-- our own SetPoint calls come back through the hook
local placing = false

function MoveFrames.GetConfig()
	return BUI.GetDB().moveFrames
end

function MoveFrames.IsActive()
	return not MoveFrames.blockedBy and MoveFrames.GetConfig().enabled
end

local function Remembers(window)
	return ALWAYS_REMEMBER[window.path] or MoveFrames.GetConfig().positionMode == 'remember'
end

local function FindFrame(path)
	local found = _G
	for key in path:gmatch('[^.]+') do
		found = found[key]
		if not found then return nil end
	end
	return found
end

local function CanTouch(frame)
	return not (InCombatLockdown() and frame:IsProtected())
end

local function CanPlace(window)
	local frame = window.frame
	if window.moving or frame.IsMaximized and frame:IsMaximized() then return false end
	return CanTouch(frame)
end

local function ScreenRect(frame)
	local left, bottom, width, height = frame:GetRect()
	if not left or IsSecret(left) then return nil end
	local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return left * ratio, (left + width) * ratio, (bottom + height) * ratio, bottom * ratio, ratio
end

local function IsOffScreen(frame)
	local left, right, top, bottom = ScreenRect(frame)
	if not left then return false end
	local width, height = UIParent:GetSize()
	return right < OFFSCREEN_MARGIN or left > width - OFFSCREEN_MARGIN or top < OFFSCREEN_MARGIN or bottom > height - OFFSCREEN_MARGIN
end

local function ReadPoint(frame, index)
	local point, relativeTo, relativePoint, x, y = frame:GetPoint(index)
	if not point or IsSecret(x) then return nil end
	return { point = point, relativeTo = relativeTo, relativePoint = relativePoint, x = x, y = y }
end

local function NoteBlizzardPoints(window)
	local points = {}
	for index = 1, window.frame:GetNumPoints() do
		points[index] = ReadPoint(window.frame, index)
		if not points[index] then return end
	end
	if points[1] then window.blizzardPoints = points end
end

local function PutOnPixels(frame, spot)
	frame:SetPoint(spot.point, spot.relativeTo, spot.relativePoint, spot.x, spot.y)
	local left, top = frame:GetLeft(), frame:GetTop()
	if not left or IsSecret(left) then return end
	local pixel = BUI.Pixel.PixelSizeFor(frame, 1)
	local shiftX = Widget.SnapX(left, pixel) - left
	local shiftY = Widget.SnapY(top, pixel) - top
	if shiftX == 0 and shiftY == 0 then return end
	frame:SetPoint(spot.point, spot.relativeTo, spot.relativePoint, spot.x + shiftX, spot.y + shiftY)
end

local function Place(window, spot)
	placing = true
	window.frame:ClearAllPoints()
	PutOnPixels(window.frame, spot)
	placing = false
end

local function PlaceSaved(window)
	if not MoveFrames.IsActive() or not Remembers(window) then return false end
	local positions = MoveFrames.GetConfig().positions
	local saved = positions[window.path]
	if not saved or not CanPlace(window) then return false end

	Place(window, {
		point = saved.point,
		relativeTo = FindFrame(saved.relativeTo) or UIParent,
		relativePoint = saved.relativePoint,
		x = saved.x,
		y = saved.y,
	})
	window.wasPlaced = true
	if IsOffScreen(window.frame) then positions[window.path] = nil end
	return true
end

local function PlaceDropped(window)
	if not MoveFrames.IsActive() or not window.dropped or not CanPlace(window) then return false end
	Place(window, window.dropped)
	return true
end

local function PutBack(window)
	if not CanTouch(window.frame) then
		Events:AfterCombat(function() PutBack(window) end, 'MoveFrames:Restore:' .. window.path)
		return
	end
	window.wasDragged = false
	window.wasPlaced = false
	if not window.blizzardPoints then return end

	placing = true
	window.frame:ClearAllPoints()
	for _, spot in ipairs(window.blizzardPoints) do
		window.frame:SetPoint(spot.point, spot.relativeTo, spot.relativePoint, spot.x, spot.y)
	end
	placing = false
end

local function SavePosition(window)
	local path = window.path
	if NEVER_REMEMBER[path] or not Remembers(window) then return end
	local positions = MoveFrames.GetConfig().positions
	if IsOffScreen(window.frame) then
		positions[path] = nil
		return
	end

	local spot = ReadPoint(window.frame, 1)
	if not spot then return end
	local parent = window.frame:GetParent()
	spot.relativeTo = spot.relativeTo and spot.relativeTo:GetName() or parent and parent:GetName() or 'UIParent'
	positions[path] = spot
end

local function InPanelLayout(frame)
	local _, relativeTo = frame:GetPoint(1)
	return relativeTo == nil or relativeTo == UIParent
end

local function PanelToLeft(frame)
	local neighbour
	if frame == GetUIPanel('center') then
		neighbour = GetUIPanel('left')
	elseif frame == GetUIPanel('right') then
		neighbour = GetUIPanel('center') or GetUIPanel('doublewide') or GetUIPanel('left')
	end
	if neighbour and neighbour:IsShown() and InPanelLayout(neighbour) then return neighbour end
end

-- so a panel doesn't open on top of the one next to it
local function KeepClearOfPanel(window)
	local frame = window.frame
	if not MoveFrames.IsActive() or window.moving or not CanTouch(frame) then return end
	local neighbour = PanelToLeft(frame)
	local spot = neighbour and ReadPoint(frame, 1)
	if not spot or spot.point ~= 'TOPLEFT' then return end
	local left, right, top, bottom, ratio = ScreenRect(frame)
	local otherLeft, otherRight, otherTop, otherBottom = ScreenRect(neighbour)
	if not left or not otherLeft or bottom >= otherTop or top <= otherBottom then return end

	-- yes the typo is theirs
	local gap = GetUIPanelLayoutAttribute('PANEl_SPACING_X')
	if left >= otherRight + gap or right <= otherLeft - gap then return end
	local shift = otherRight + gap - left
	if right + shift > UIParent:GetWidth() then
		shift = otherLeft - gap - right
		if left + shift < 0 then return end
	end

	spot.x = spot.x + shift / ratio
	placing = true
	PutOnPixels(frame, spot)
	placing = false
end

local function OnSetPoint(frame)
	if placing then return end
	local window = windows[frame]
	if not window.moving then NoteBlizzardPoints(window) end
	if PlaceSaved(window) or PlaceDropped(window) then return end
	KeepClearOfPanel(window)
end

local function StopMoving(window)
	window.frame:StopMovingOrSizing()
	window.moving = false
end

local function ResetIfWanted(window)
	if MoveFrames.GetConfig().positionMode ~= 'reset' or not window.wasDragged or ALWAYS_REMEMBER[window.path] then return end
	window.dropped = nil
	PutBack(window)
end

local function OnHide(frame)
	local window = windows[frame]
	if window.moving then StopMoving(window) end
	ResetIfWanted(window)
end

local function OnShow(frame)
	local window = windows[frame]
	ResetIfWanted(window)
	PlaceDropped(window)
end

local function OnDragStart(handle, button)
	if button ~= 'LeftButton' or not MoveFrames.IsActive() then return end
	local window = handles[handle].window
	local frame = window.frame
	if not CanPlace(window) or not CanTouch(handle) then return end

	frame:SetMovable(true)
	-- StartMoving marks it as placed by you, and then the game saves the spot too
	local wasUserPlaced = frame:IsUserPlaced()
	frame:StartMoving()
	frame:SetUserPlaced(wasUserPlaced)
	window.moving = true
end

local function OnDragStop(handle)
	local window = handles[handle].window
	if not window.moving then return end
	StopMoving(window)
	window.wasDragged = true
	if not CanTouch(window.frame) then return end

	local spot = ReadPoint(window.frame, 1)
	if spot then
		spot.relativeTo = spot.relativeTo or window.frame:GetParent() or UIParent
		window.dropped = spot
	end
	SavePosition(window)
end

local DRAG_SCRIPTS = { OnDragStart = OnDragStart, OnDragStop = OnDragStop }

-- Blizzard setting its own drag script wipes our hook
local function OnSetScript(handle, script)
	if DRAG_SCRIPTS[script] then handle:HookScript(script, DRAG_SCRIPTS[script]) end
end

local function IsSuppressed(handle)
	return handle._buiSuppressActive or handles[handle].window.frame._buiSuppressActive
end

local function AddWindow(frame, path)
	local window = { frame = frame, path = path }
	windows[frame] = window
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	NoteBlizzardPoints(window)
	hooksecurefunc(frame, 'SetPoint', OnSetPoint)
	frame:HookScript('OnHide', OnHide)
	frame:HookScript('OnShow', OnShow)
	PlaceSaved(window)
	return window
end

local function AddHandle(path, windowPath)
	local handle, frame = FindFrame(path), FindFrame(windowPath)
	if not handle or not frame or handles[handle] then return end
	if not CanTouch(handle) or not CanTouch(frame) then
		Events:AfterCombat(function() AddHandle(path, windowPath) end, 'MoveFrames:' .. path)
		return
	end

	handles[handle] = { window = windows[frame] or AddWindow(frame, windowPath), hadMouse = handle:IsMouseEnabled() }
	if not IsSuppressed(handle) then handle:EnableMouse(true) end
	if not handle:GetScript('OnDragStart') then handle:RegisterForDrag('LeftButton') end
	for script, onDrag in pairs(DRAG_SCRIPTS) do handle:HookScript(script, onDrag) end
	hooksecurefunc(handle, 'SetScript', OnSetScript)
end

local function AddWindows(list)
	for _, entry in ipairs(list) do
		local paths = type(entry) == 'table' and entry or { entry }
		for _, path in ipairs(paths) do AddHandle(path, paths[1]) end
	end
end

local function Start()
	started = true
	AddWindows(MoveFrames.WINDOWS)
	for addonName, list in pairs(MoveFrames.ADDON_WINDOWS) do
		if C_AddOns.IsAddOnLoaded(addonName) then AddWindows(list) end
	end
	Events:Register('ADDON_LOADED', 'MoveFrames', function(_, addonName)
		local list = MoveFrames.ADDON_WINDOWS[addonName]
		if list then AddWindows(list) end
	end)
end

function MoveFrames.Refresh()
	local active = MoveFrames.IsActive()
	if active and not started then Start() end
	for handle, grab in pairs(handles) do
		if CanTouch(handle) and not IsSuppressed(handle) then handle:EnableMouse(active or grab.hadMouse) end
	end
end

function MoveFrames.SetEnabled(enabled)
	MoveFrames.GetConfig().enabled = enabled
	MoveFrames.Refresh()
end

-- our skins turn the mouse off while they cover a window
function MoveFrames.OnFrameRestored(frame)
	if not MoveFrames.IsActive() then return end
	for handle, grab in pairs(handles) do
		if (handle == frame or grab.window.frame == frame) and CanTouch(handle) then handle:EnableMouse(true) end
	end
end

function MoveFrames.ResetPositions()
	wipe(MoveFrames.GetConfig().positions)
	wipe(BUI.GetDB().framePositions)
	local anyShown = false
	for frame, window in pairs(windows) do
		window.dropped = nil
		if window.wasDragged or window.wasPlaced then PutBack(window) end
		anyShown = anyShown or frame:IsShown()
	end
	if anyShown and not InCombatLockdown() then UpdateUIPanelPositions() end
end

local function NameOf(frame)
	return frame and (frame:GetName() or 'unnamed')
end

local function Describe(spot)
	return ('%s to %s %s %.1f %.1f'):format(spot.point, spot.relativeTo, spot.relativePoint, spot.x, spot.y)
end

local function DescribePoint(spot)
	if not spot then return 'unknown' end
	spot = CopyTable(spot, true)
	spot.relativeTo = NameOf(spot.relativeTo) or 'parent'
	return Describe(spot)
end

local function AddToReport(lines, window)
	local frame, saved = window.frame, MoveFrames.GetConfig().positions[window.path]
	if not saved and not window.dropped and not window.wasDragged then return end
	local facts = {
		window.path .. ': ' .. DescribePoint(ReadPoint(frame, 1)),
		'shown ' .. tostring(frame:IsShown()),
		'parent ' .. (NameOf(frame:GetParent()) or 'none'),
		'user placed ' .. tostring(frame:IsUserPlaced()),
		'moving ' .. tostring(window.moving == true),
	}
	if saved then table.insert(facts, 'saved ' .. Describe(saved)) end
	if window.dropped then table.insert(facts, 'dropped ' .. DescribePoint(window.dropped)) end
	table.insert(lines, table.concat(facts, ', '))
end

-- goes in the bug report people copy from the Help page
function MoveFrames.Report()
	local config = MoveFrames.GetConfig()
	local lines, hooked = {}, {}
	for _, window in pairs(windows) do
		hooked[window.path] = true
		AddToReport(lines, window)
	end
	for path in pairs(config.positions) do
		if not hooked[path] then table.insert(lines, path .. ' (not hooked)') end
	end
	table.sort(lines)
	table.insert(lines, 1, ('Mode %s, active %s, blocked by %s'):format(config.positionMode, tostring(MoveFrames.IsActive()), tostring(MoveFrames.blockedBy)))
	return lines
end

Events:OnLogin('MoveFrames', function()
	for _, addonName in ipairs(CONFLICTING_ADDONS) do
		if C_AddOns.IsAddOnLoaded(addonName) then MoveFrames.blockedBy = addonName end
	end
	if MoveFrames.IsActive() then Start() end
end)
