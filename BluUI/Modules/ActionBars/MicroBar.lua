local _, BUI = ...

local ActionBars = BUI.ActionBars

local BLIZZARD_PADDING = -5
local SIZE_TOLERANCE = 0.5

local microBar
local QueueRetake
local gridButtons = {}

local function WholePixelPadding(size, padding)
	local pixel = BUI.Pixel.PixelSizeFor(MicroMenu, 1)
	return math.floor((size + padding) / pixel + 0.5) * pixel - size
end

local function CompareLayoutIndex(left, right)
	return left.layoutIndex < right.layoutIndex
end

local function CollectGridButtons()
	wipe(gridButtons)
	for _, child in ipairs({ MicroMenu:GetChildren() }) do
		if child.layoutIndex and not child.ignoreInLayout and (child:IsShown() or child.includeAsLayoutChildWhenHidden) then
			gridButtons[#gridButtons + 1] = child
		end
	end
	table.sort(gridButtons, CompareLayoutIndex)
	return gridButtons
end

local function ApplyGrid(grid)
	local buttons = CollectGridButtons()
	local NewLayout = grid.horizontal and GridLayoutUtil.CreateStandardGridLayout or GridLayoutUtil.CreateVerticalGridLayout
	local layout = NewLayout(grid.stride, grid.paddingX, grid.paddingY, grid.goingRight and 1 or -1, grid.goingUp and 1 or -1)
	local corner = (grid.goingUp and 'BOTTOM' or 'TOP') .. (grid.goingRight and 'LEFT' or 'RIGHT')
	GridLayoutUtil.ApplyGridLayout(buttons, AnchorUtil.CreateAnchor(corner, MicroMenu, corner), layout)

	local left, right, top, bottom = ActionBars.Bounds(buttons)
	if left then MicroMenu:SetSize(math.max(1, right - left), math.max(1, top - bottom)) end
	return left ~= nil
end

-- lays the buttons out our way and says how big the bar has to be
local function ApplyOurGrid()
	local barSettings = microBar:Settings()
	local padding = BLIZZARD_PADDING + barSettings.spacing
	local width, height = CharacterMicroButton:GetSize()
	local placed = ApplyGrid({
		horizontal = not barSettings.vertical,
		stride = math.clamp(barSettings.buttonsPerRow, 1, MicroMenu.numButtons),
		paddingX = WholePixelPadding(width, padding),
		paddingY = WholePixelPadding(height, padding),
		goingRight = true,
	})
	if not placed then return 1, 1 end

	local scale = MicroMenu:GetScale()
	return math.max(1, MicroMenu:GetWidth() * scale), math.max(1, MicroMenu:GetHeight() * scale)
end

local function Retake(self)
	if not self.bar or not self:Enabled() then return end

	self:Apply(function()
		self:Hold()
		self.bar.header:SetSize(ApplyOurGrid())
	end)
	ActionBars.PositionBar(self.bar)
	self:SyncHover()
end

local function Release()
	MicroMenu:SetParent(MicroMenuContainer)
	ApplyGrid({
		horizontal = MicroMenu.isHorizontal,
		stride = MicroMenu.stride,
		paddingX = MicroMenu.childXPadding,
		paddingY = MicroMenu.childYPadding,
		goingRight = MicroMenu.layoutFramesGoingRight,
		goingUp = MicroMenu.layoutFramesGoingUp,
	})
end

local function OnBlizzardLayout()
	if not microBar:Active() then return end
	if not microBar:Owned() then return QueueRetake() end

	local header = microBar.bar.header
	local width, height = ApplyOurGrid()
	if math.abs(header:GetWidth() - width) > SIZE_TOLERANCE or math.abs(header:GetHeight() - height) > SIZE_TOLERANCE then QueueRetake() end
end

local function OnBlizzardMove()
	if microBar:Active() then QueueRetake() end
end

-- vehicles and full screen frames all like to borrow the menu
local function InstallHooks()
	hooksecurefunc(MicroMenu, 'Layout', OnBlizzardLayout)
	hooksecurefunc(MicroMenu, 'ResetMicroMenuPosition', OnBlizzardMove)
	hooksecurefunc(MicroMenu, 'OverrideMicroMenuPosition', OnBlizzardMove)
	hooksecurefunc(MicroMenu, 'SetNormalScale', OnBlizzardMove)
	hooksecurefunc('MicroMenuBar_ClearFullScreenFrame', OnBlizzardMove)
end

microBar = ActionBars.NewBlizzardBar({
	key = 'micro',
	frameName = 'BUI_MicroMenuBar',
	Frame = function() return MicroMenu end,
	Retake = Retake,
	Release = Release,
	InstallHooks = InstallHooks,
})
QueueRetake = BUI.Dispatcher.New(function() Retake(microBar) end)

function ActionBars.RefreshMicroBar()
	microBar:Refresh()
end
