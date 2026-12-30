local _, BUI = ...

local ActionBars = BUI.ActionBars
local Pixel = BUI.Pixel
local LibActionButton = LibStub('LibActionButton-1.0-BluUI')

-- bar 1 stays up in vehicles, it's the one that pages to them
local MAIN_BAR_VISIBILITY = '[petbattle] hide; show'
local SIDE_BAR_VISIBILITY = '[petbattle][vehicleui][overridebar] hide; show'

local function CreateButton(bar, buttonIndex)
	local page = ActionBars.PAGE_FOR_BAR[bar.key]
	local button = LibActionButton:CreateButton(buttonIndex, bar.frameName .. 'Button' .. buttonIndex, bar.header, ActionBars.BuildButtonConfig(bar.key, buttonIndex))
	button:SetState(0, 'action', (page - 1) * ActionBars.BUTTONS_PER_PAGE + buttonIndex)
	ActionBars.SetPagingStates(button, buttonIndex)
	button._buiBar = bar.key
	ActionBars.StyleTexts(button)
	ActionBars.ApplyButtonLock(button)
	ActionBars.SkinButton(button)
	ActionBars.ApplyHotkeyText(button)
	ActionBars.TrackKeyPresses(button)
	return button
end

local function CreateBar(barIndex)
	local bar = ActionBars.NewBar({
		key = barIndex,
		frameName = 'BUI_ActionBar' .. barIndex,
		command = ActionBars.COMMAND_FOR_BAR[barIndex],
		clickButton = 'Keybind',
		visibility = barIndex == 1 and MAIN_BAR_VISIBILITY or SIDE_BAR_VISIBILITY,
	})
	for buttonIndex = 1, ActionBars.BUTTONS_PER_PAGE do
		bar.buttons[buttonIndex] = CreateButton(bar, buttonIndex)
	end
	return bar
end

local function SetFlyoutSize(button, width, height, gap)
	if button:GetAttribute('buiFlyoutWidth') ~= width then button:SetAttribute('buiFlyoutWidth', width) end
	if button:GetAttribute('buiFlyoutHeight') ~= height then button:SetAttribute('buiFlyoutHeight', height) end
	if button:GetAttribute('buiFlyoutGap') ~= gap then button:SetAttribute('buiFlyoutGap', gap) end
end

local function SizeHeader(header, count, perRow, width, height, spacing)
	local columns, rows = math.min(perRow, count), math.ceil(count / perRow)
	header:SetSize(columns * width + (columns - 1) * spacing, rows * height + (rows - 1) * spacing)
end

-- shownCount is for the stance bar, it has as many buttons as you have stances
function ActionBars.LayoutBar(bar, shownCount)
	local barSettings = ActionBars.GetBarSettings(bar.key)
	local width = Pixel.Scale(barSettings.buttonSize)
	local height = barSettings.buttonHeight > 0 and Pixel.Scale(barSettings.buttonHeight) or width
	local spacing = Pixel.Scale(barSettings.spacing)

	local wantedCount = math.clamp(barSettings.buttonCount, 1, #bar.buttons)
	local perRow = math.clamp(barSettings.buttonsPerRow, 1, wantedCount)
	shownCount = math.min(shownCount or wantedCount, #bar.buttons)

	local fromRight = barSettings.growth:find('RIGHT') ~= nil
	local fromBottom = barSettings.growth:find('BOTTOM') ~= nil
	local corner = (fromBottom and 'BOTTOM' or 'TOP') .. (fromRight and 'RIGHT' or 'LEFT')
	local stepX = (fromRight and -1 or 1) * (width + spacing)
	local stepY = (fromBottom and 1 or -1) * (height + spacing)

	for buttonIndex, button in ipairs(bar.buttons) do
		button:SetShown(buttonIndex <= shownCount)
		if buttonIndex <= shownCount then
			local column, row = (buttonIndex - 1) % perRow, math.floor((buttonIndex - 1) / perRow)
			button:SetSize(width, height)
			button:ClearAllPoints()
			button:SetPoint(corner, bar.header, corner, column * stepX, row * stepY)
			SetFlyoutSize(button, width, height, spacing)
			ActionBars.ApplyIconCrop(button)
		end
	end

	-- an empty bar keeps its full size so there's something to drag
	SizeHeader(bar.header, shownCount == 0 and wantedCount or shownCount, perRow, width, height, spacing)
	Pixel.SetScale(bar.header, barSettings.scale / 100)
end

function ActionBars.PositionBar(bar)
	local barSettings = ActionBars.GetBarSettings(bar.key)
	bar.header:SetFrameStrata(barSettings.frameStrata)
	BUI.Anchor.ApplyPosition(bar.header, barSettings)
end

function ActionBars.SetBarActive(bar, active)
	if active and not bar.forcedShown then return RegisterStateDriver(bar.header, 'visibility', bar.visibility) end
	if active then return bar.header:Show() end

	UnregisterStateDriver(bar.header, 'visibility')
	bar.header:Hide()
end

-- the edit mode shows them all, stances or not
function ActionBars.SetBarForced(bar, isForced)
	bar.forcedShown = isForced
	if isForced then
		if bar.visibility then UnregisterStateDriver(bar.header, 'visibility') end
		bar.header:Show()
	elseif bar.visibility then
		ActionBars.SetBarActive(bar, ActionBars.GetBarSettings(bar.key).enabled)
	end
	ActionBars.RefreshBarFade(bar.key)
end

local function RefreshOneBar(barIndex)
	local bar = ActionBars.bars[barIndex]
	if not ActionBars.GetBarSettings(barIndex).enabled then
		if bar then ActionBars.SetBarActive(bar, false) end
		return
	end

	if bar then
		ActionBars.ApplyButtonConfig(bar)
	else
		bar = CreateBar(barIndex)
	end
	ActionBars.LayoutBar(bar)
	ActionBars.PositionBar(bar)
	ActionBars.ApplyBarMouse(bar)
	ActionBars.SetBarActive(bar, true)
end

function ActionBars.RefreshBar(barIndex)
	RefreshOneBar(barIndex)
	ActionBars.RefreshFlyoutButtons()
	BUI.Anchor.OnAnchorSizeChanged()
end

function ActionBars.RefreshAllBars()
	ActionBars.ApplyPickupKey()
	for barIndex = 1, ActionBars.BAR_COUNT do RefreshOneBar(barIndex) end
	ActionBars.RefreshFlyoutButtons()
	BUI.Anchor.OnAnchorSizeChanged()
end
