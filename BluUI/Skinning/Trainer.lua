local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning
local Painter = BUI.Painter
local Pixel = BUI.Pixel

local WIDTH = 480
local ROW_HEIGHT = 40
local DIMMED = 0.45

local STATUS_TEXT = { available = '', unavailable = 'Unavailable', used = 'Already Known' }
local FILTERS = {
	{ label = 'Available', status = 'available' },
	{ label = 'All' },
	{ label = 'Unavailable', status = 'unavailable' },
	{ label = 'Already Known', status = 'used' },
}
local EVENTS = { 'PLAYER_MONEY', 'TRAINER_UPDATE', 'TRAINER_SERVICE_INFO_NAME_UPDATE', 'TRAINER_DESCRIPTION_UPDATE' }

local context = Skin.Define('trainer', {
	name = 'Trainer',
	description = 'Replaces the class trainer window with a searchable card list and a Train All button.',
	icon = 'Interface\\Icons\\INV_Misc_Book_11',
	newLook = true,
})

local window
local wantedStatus = 'available'
local searchText = ''
local services = {}
local rows = {}

local function Text(parent, size, role)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, BUILib.Font, '')
	Painter.Text(text, role)
	return text
end

local function ReadServices()
	wipe(services)
	for index = 1, GetNumTrainerServices() do
		local name, status, icon = GetTrainerServiceInfo(index)
		if name then
			table.insert(services, {
				index = index,
				name = name,
				icon = icon,
				status = STATUS_TEXT[status] and status or 'unavailable',
				cost = GetTrainerServiceCost(index) or 0,
			})
		end
	end
end

local function IsWanted(service)
	if wantedStatus and service.status ~= wantedStatus then return false end
	return service.name:lower():find(searchText, 1, true) ~= nil
end

local function Row(parent)
	local row = Skin.CreateListRow(parent, ROW_HEIGHT, 32)
	Pixel.ApplyFont(row.priceText, 11, BUILib.Font, '')
	Painter.Text(row.nameText, 'skinText')

	row.statusText = Text(row, 9, 'skinLabel')
	row.statusText:SetPoint('LEFT', row.iconBorder, 'RIGHT', Pixel.Scale(8), Pixel.Scale(-8))

	row.trainButton = Skin.SmallButton(row, 50, 34, 'Train')
	row.trainButton:SetPoint('RIGHT', Pixel.Scale(-4), 0)
	row.trainButton:SetFrameLevel(row:GetFrameLevel() + 5)
	row.trainButton:SetScript('OnClick', function() BuyTrainerService(row.serviceIndex) end)

	row:HookScript('OnEnter', function()
		GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
		GameTooltip:SetTrainerService(row.serviceIndex)
		GameTooltip:Show()
	end)
	return row
end

local function FillRow(row, service)
	local name, price, button = row.nameText, row.priceText, row.trainButton
	local isAvailable = service.status == 'available'
	local canTrain = isAvailable and GetMoney() >= service.cost
	row.serviceIndex = service.index
	row:SetAlpha(canTrain and 1 or DIMMED)
	row.icon:SetTexture(service.icon)
	row.statusText:SetText(STATUS_TEXT[service.status])
	button:SetShown(isAvailable)
	button:EnableMouse(canTrain)

	price:ClearAllPoints()
	if isAvailable then
		price:SetPoint('RIGHT', button, 'LEFT', Pixel.Scale(-6), 0)
	else
		price:SetPoint('RIGHT', Pixel.Scale(-8), 0)
	end
	price:SetShown(service.cost > 0)
	price:SetText(C_CurrencyInfo.GetCoinTextureString(service.cost))

	name:ClearAllPoints()
	name:SetPoint('LEFT', row.iconBorder, 'RIGHT', Pixel.Scale(8), Pixel.Scale(6))
	name:SetPoint('RIGHT', price, 'LEFT', Pixel.Scale(-8), 0)
	name:SetText(service.name)
end

local function FillList(list)
	local shown, height = 0, 0
	for _, service in ipairs(services) do
		if IsWanted(service) then
			shown = shown + 1
			rows[shown] = rows[shown] or Row(list)
			local row = rows[shown]
			row:ClearAllPoints()
			row:SetPoint('TOPLEFT', 0, Pixel.Scale(-height))
			row:SetPoint('RIGHT')
			FillRow(row, service)
			row:Show()
			height = height + ROW_HEIGHT + 4
		end
	end
	for index = shown + 1, #rows do rows[index]:Hide() end
	list:SetHeight(math.max(1, height))
	return shown
end

local function Trainable()
	local queue, cost = {}, 0
	for _, service in ipairs(services) do
		if service.status == 'available' then
			table.insert(queue, service.index)
			cost = cost + service.cost
		end
	end
	return queue, cost
end

-- one at a time, with a breather in between
local function TrainAll()
	local queue = Trainable()
	local function TrainNext()
		local index = table.remove(queue, 1)
		if not index then return end
		BuyTrainerService(index)
		C_Timer.After(0.3, TrainNext)
	end
	TrainNext()
end

local function CountText(shown)
	local count = shown .. '/' .. #services
	if not IsTradeskillTrainer() then return count end

	local rank, maxRank = GetTrainerTradeskillRankValues()
	if maxRank <= 0 then return count end
	return count .. '  ·  ' .. TRAINER_REQ_SKILL_RANK:format(rank, maxRank)
end

local function EmptyText()
	if searchText ~= '' then return 'No matching services.' end
	if wantedStatus == 'available' then return 'Nothing available to learn.' end
	return 'No services found.'
end

local function Refresh()
	if not window:IsShown() then return end

	window.titleText:SetText(UnitName('npc') or 'Trainer')
	window.moneyText:SetText(C_CurrencyInfo.GetCoinTextureString(GetMoney()))

	ReadServices()
	local shown = FillList(window.child)
	window.countText:SetText(CountText(shown))
	window.emptyText:SetShown(shown == 0)
	window.emptyText:SetText(EmptyText())

	local queue, cost = Trainable()
	local canAfford = GetMoney() >= cost
	window.trainAllButton:SetShown(#queue > 0)
	window.trainAllButton:SetAlpha(canAfford and 1 or DIMMED)
	window.trainAllButton:EnableMouse(canAfford)
end

local function RefreshFromTop()
	Refresh()
	window.scroll:SetVerticalScroll(0)
end

local function TrainerWindow()
	local frame = Skin.CreatePanelWindow('Trainer', CloseTrainer)
	frame:SetSize(WIDTH, 560)
	frame:SetFrameStrata('HIGH')
	Skin.MakeDraggable(frame, 'trainer', 'TOPLEFT', Pixel.Scale(16), Pixel.Scale(-116), 'ClassTrainerFrame')

	frame.filter = Skin.CreateDropdown(frame, FILTERS, function(filter)
		wantedStatus = filter.status
		RefreshFromTop()
	end, 120)
	frame.filter:SetPoint('TOPRIGHT', Pixel.Scale(-12), Pixel.Scale(-40))

	frame.search = Skin.CreateSearchBox(frame, 160, function(text)
		searchText = text
		RefreshFromTop()
	end)
	frame.search:SetPoint('RIGHT', frame.filter, 'LEFT', Pixel.Scale(-8), 0)

	frame.countText = Text(frame, 10, 'skinLabel')
	frame.countText:SetPoint('TOPLEFT', Pixel.Scale(14), Pixel.Scale(-48))

	local listArea = CreateFrame('Frame', nil, frame)
	listArea:SetPoint('TOPLEFT', 0, Pixel.Scale(-68))
	listArea:SetPoint('BOTTOMRIGHT', 0, Pixel.Scale(56))
	frame.scroll, frame.child = Skin.CreateScrollArea(listArea, ROW_HEIGHT, 8)
	frame.emptyText = Skin.CreateEmptyText(frame, listArea)

	frame.moneyText = Text(frame, 11, 'skinText')
	frame.moneyText:SetPoint('BOTTOMLEFT', Pixel.Scale(16), Pixel.Scale(20))

	frame.trainAllButton = Skin.SmallButton(frame, 90, 26, 'Train All')
	frame.trainAllButton:SetPoint('BOTTOMRIGHT', Pixel.Scale(-12), Pixel.Scale(14))
	frame.trainAllButton:SetFrameLevel(frame:GetFrameLevel() + 10)
	frame.trainAllButton:SetScript('OnClick', TrainAll)
	return frame
end

local function OnTrainerEvent()
	if not window:IsShown() then return end
	Skin.SuppressBlizzardFrame(ClassTrainerFrame)
	Refresh()
end

local function OpenTrainer(blizzard)
	window = window or TrainerWindow()
	for status in pairs(STATUS_TEXT) do SetTrainerServiceTypeFilter(status, true) end

	wantedStatus = 'available'
	searchText = ''
	window.filter.label:SetText('Available')
	window.search.editBox:SetText('')
	window.search.hint:Show()
	window:Show()
	Skin.SuppressBlizzardFrame(blizzard)

	for _, event in ipairs(EVENTS) do BUI.Events:Register(event, 'Skinning.Trainer', OnTrainerEvent) end
	C_Timer.After(0, RefreshFromTop)
end

local function CloseWindow()
	for _, event in ipairs(EVENTS) do BUI.Events:Unregister(event, 'Skinning.Trainer') end
	if window then window:Hide() end
	SetTrainerServiceTypeFilter('used', false)
	Skin.RestoreBlizzardFrame(ClassTrainerFrame)
	wipe(services)
end

context.Window('ClassTrainerFrame', {
	show = OpenTrainer,
	install = function(blizzard) blizzard:HookScript('OnHide', context.Guard(CloseWindow)) end,
	enable = function(blizzard) Skin.ReserveWidth(blizzard, WIDTH, UIParent) end,
})

context.OnDisable(function()
	if window and window:IsShown() then CloseWindow() end
	Skin.ReleaseWidth(ClassTrainerFrame)
end)
