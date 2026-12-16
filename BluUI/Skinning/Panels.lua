local _, BUI = ...

local Skin = BUI.Skinning

local ART_KEYS = { 'Border', 'BorderFrame', 'Background', 'BackgroundTile', 'BG', 'Bg', 'NineSlice', 'Inset', 'InsetFrame', 'PortraitContainer', 'TitleBg', 'TitleContainer', 'TopTileStreaks', 'ArtFrame', 'Overlay' }
local CLOSE_KEYS = { 'CloseButton', 'ClosePanelButton', 'CloseDialogButton', 'closeButton' }
local SCROLL_KEYS = { 'ScrollBar', 'scrollBar' }
local BUTTON_KEYS = { 'OkayButton', 'OkButton', 'CancelButton', 'AcceptButton', 'DeclineButton', 'ApplyButton', 'ResetButton', 'DefaultsButton', 'SaveButton', 'DeleteButton', 'PurchaseButton', 'ContinueButton', 'StartButton', 'UnlockButton', 'LeaveButton', 'RequestButton' }
local DROPDOWN_KEYS = { 'Dropdown', 'DropDown', 'FilterDropdown', 'SelectionDropdown', 'CategoryDropdown' }
local FONT_DEPTH = 2
local MODEL_CONTROL_KEYS = { 'zoomInButton', 'zoomOutButton', 'rotateLeftButton', 'rotateRightButton', 'resetButton' }
local MODEL_CONTROL_INSET = 4

local OPTIONS_INSETS = { left = -170, right = -8, top = -8, bottom = -8 }
local CAMERA_BUTTON_INSET = 6

local customizeRows = 0

local function SkinCustomizeRow(row, context)
	Skin.TipFont(row.Label, 'label')
	if row.Button then
		context.CheckBox(row.Button)
		return
	end
	if row.Dropdown then
		local details = row.Dropdown.SelectionDetails
		context.Dropdown(row.Dropdown, true)
		context.Face(details.SelectionNumber)
		context.Face(details.SelectionName)
	else
		Skin.TipSliderTrack(row.Slider)
	end
	Skin.TipStepper(row.DecrementButton, 'previous')
	Skin.TipStepper(row.IncrementButton, 'next')
	context.FadeRegions(row.DecrementButton)
	context.FadeRegions(row.IncrementButton)
end

local function SkinCustomizeOptions(customize, context)
	local options = customize.Options
	local count = options:GetNumChildren()
	if count ~= customizeRows then
		customizeRows = count
		for _, row in ipairs({ options:GetChildren() }) do SkinCustomizeRow(row, context) end
	end
	for row in customize.dropdownPool:EnumerateActive() do
		local details = row.Dropdown.SelectionDetails
		BUI.Painter.Text(details.SelectionNumber, 'skinLabel')
		BUI.Painter.Text(details.SelectionName, 'skinText')
	end
end

local function SkinCameraButton(button, context)
	context.Fade(button.NormalTexture)
	context.Fade(button.PushedTexture)
	context.Shell(button, CAMERA_BUTTON_INSET)
	Skin.HoverEdge(button)
end

local function SkinBarberShop(_, context)
	local customize = CharCustomizeFrame
	if not customize._buiCustomizeHooked then
		customize._buiCustomizeHooked = true
		context.Hook(customize, 'UpdateOptionButtons', function() SkinCustomizeOptions(customize, context) end)
	end
	context.Shell(customize.Options, OPTIONS_INSETS)
	customizeRows = 0
	SkinCustomizeOptions(customize, context)
	for _, button in ipairs(customize.SmallButtons.ControlButtons) do SkinCameraButton(button, context) end
	SkinCameraButton(customize.RandomizeAppearanceButton, context)
end

local function SkinHousingPreview(frame, context)
	local preview = frame.ModelPreview
	if not preview then return end
	context.FadeRegions(preview)
	local controls = preview.ModelSceneControls
	for index = 1, #MODEL_CONTROL_KEYS do
		local button = controls[MODEL_CONTROL_KEYS[index]]
		context.Fade(button.NormalTexture)
		context.Fade(button.PushedTexture)
		context.Shell(button, MODEL_CONTROL_INSET)
	end
	Skin.TipPageButtons(preview.VariantLeftButton, preview.VariantRightButton)
	Skin.TipFaceTree(preview, FONT_DEPTH)
	context.Title(preview.NameContainer.Name)
end

local CHOICE_ART = { 'Background', 'NineSlice', 'BorderOverlay' }
local choiceHooked = false

local function SkinChoiceButtons(container, context)
	if not container or not container.buttonFramePool then return end
	for buttonFrame in container.buttonFramePool:EnumerateActive() do context.Button(buttonFrame.Button) end
end

local function PaintPlayerChoice(frame, context)
	for index = 1, #CHOICE_ART do context.Fade(frame[CHOICE_ART[index]]) end
	context.FadeRegions(frame.Title)
	context.Title(frame.Title.Text)
	SkinChoiceButtons(frame.OptionButtonsContainer, context)
	for option in frame.optionPools:EnumerateActive() do SkinChoiceButtons(option.OptionButtonsContainer, context) end
end

local function SkinPlayerChoice(frame, context)
	if not choiceHooked then
		choiceHooked = true
		context.Hook(frame, 'SetupOptions', function() PaintPlayerChoice(frame, context) end)
	end
	context.Shell(frame)
	context.Close(frame.CloseButton)
	PaintPlayerChoice(frame, context)
end

local TABARD_ROWS = 5
local TABARD_BOXES = { 'TabardFrameCostFrame', 'TabardFrameMoneyInset' }

local function SkinTabard(_, context)
	for index = 1, TABARD_ROWS do
		local name = 'TabardFrameCustomization' .. index
		local row = _G[name]
		context.FadeRegions(row)
		context.Card(row)
		Skin.TipFont(_G[name .. 'Text'], 'body')
		Skin.TipPageButtons(_G[name .. 'LeftButton'], _G[name .. 'RightButton'])
	end
	context.FadeRegions(_G.TabardFrameCustomizationFrame)
	for _, boxName in ipairs(TABARD_BOXES) do
		local box = _G[boxName]
		context.FadeArt(box)
		context.Shell(box)
	end
	context.FadeRegions(_G.TabardFrameMoneyBg)
	context.Button(_G.TabardFrameAcceptButton)
	context.Button(_G.TabardFrameCancelButton)
	Skin.TipPageButtons(_G.TabardCharacterModelRotateLeftButton, _G.TabardCharacterModelRotateRightButton)
	context.Title(_G.TabardFrameNameText)
	context.Body(_G.TabardFrameGreetingText)
end

local WINDOWS = {
	{
		id = 'petstable',
		name = 'Pet Stable',
		description = 'The stable master window where you swap and rename pets.',
		icon = 'Interface/Icons/Ability_Hunter_BeastCall',
		frames = { 'StableFrame', 'PetStableFrame' },
	},
	{
		id = 'playerchoice',
		name = 'Quest Choice',
		description = 'The card popup where a quest or event asks you to pick one option.',
		icon = 'Interface/Icons/INV_Misc_Book_09',
		frames = { 'PlayerChoiceFrame' },
		skin = SkinPlayerChoice,
	},
	{
		id = 'tradingpost',
		legacy = 'shop',
		name = 'Trading Post',
		description = 'The monthly trading post window.',
		icon = 'Interface/Icons/INV_Misc_Coin_01',
		frames = { 'PerksProgramFrame' },
	},
	{
		id = 'pvpmatch',
		name = 'PvP Scoreboard',
		description = 'The end-of-match results window and the in-match scoreboard.',
		icon = 'Interface/Icons/Achievement_PVP_A_01',
		frames = { 'PVPMatchResults', 'PVPMatchScoreboard' },
	},
	{
		id = 'landingpage',
		legacy = 'renown',
		name = 'Expansion Summary',
		description = 'The expansion landing page opened from the minimap.',
		icon = 'Interface/Icons/INV_Misc_Map_01',
		frames = { 'ExpansionLandingPage' },
	},
	{
		id = 'currencytransfer',
		name = 'Currency Transfer',
		description = 'The Warband currency transfer dialog.',
		icon = 'Interface/Icons/INV_Misc_Coin_02',
		frames = { 'CurrencyTransferMenu' },
		extra = function(frame, context)
			local content = frame.Content
			local amount = content.AmountSelector
			context.FadeArt(content)
			context.Button(content.ConfirmButton)
			context.Button(content.CancelButton)
			context.Dropdown(content.SourceSelector.Dropdown)
			context.Button(amount.MaxQuantityButton)
			context.EditBox(amount.InputBox)
			amount.InputBox:SetHeight(amount.MaxQuantityButton:GetHeight())
			amount.MaxQuantityButton:SetPoint('RIGHT', amount.InputBox, 'LEFT', -2, 0)
		end,
	},
	{
		id = 'housing',
		name = 'Housing',
		description = 'The housing dashboard, house finder, bulletin board, cornerstone and decor preview windows.',
		icon = 'Interface/Icons/INV_Misc_Bell_01',
		frames = { 'HousingDashboardFrame', 'HouseFinderFrame', 'HouseListFrame', 'HousingBulletinBoardFrame', 'HousingInviteResidentFrame', 'HousingCornerstoneFrame', 'HousingCornerstoneHouseInfoFrame', 'HousingCornerstonePurchaseFrame', 'HousingCornerstoneVisitorFrame', 'HousingHouseSettingsFrame', 'HousingModelPreviewFrame' },
		extra = SkinHousingPreview,
	},
	{
		id = 'barbershop',
		legacy = 'miscpanels',
		name = 'Barber Shop',
		description = 'The barber shop: appearance options on a dark panel with library dropdowns, steppers, checkboxes and camera buttons.',
		icon = 'Interface/Icons/INV_Misc_Comb_01',
		frames = { 'BarberShopFrame' },
		fullscreen = true,
		newLook = true,
		extra = SkinBarberShop,
	},
	{
		id = 'iteminteraction',
		legacy = 'miscpanels',
		name = 'Item Interaction',
		description = 'The drop-an-item-here window used by catalysts, upgrade NPCs and similar.',
		icon = 'Interface/Icons/INV_Misc_Gear_01',
		frames = { 'ItemInteractionFrame' },
	},
	{
		id = 'clock',
		legacy = 'miscpanels',
		name = 'Clock & Stopwatch',
		description = 'The clock window from the minimap and the stopwatch.',
		icon = 'Interface/Icons/INV_Misc_PocketWatch_01',
		frames = { 'TimeManagerFrame', 'StopwatchFrame' },
	},
	{
		id = 'tabard',
		legacy = 'miscpanels',
		name = 'Tabard Designer',
		description = 'The guild tabard design window: card rows with page arrows for each part of the design.',
		icon = 'Interface/Icons/INV_Shirt_GuildTabard_01',
		frames = { 'TabardFrame' },
		newLook = true,
		extra = SkinTabard,
	},
	{
		id = 'petition',
		legacy = 'miscpanels',
		name = 'Guild Charter',
		description = 'The petition window for signing a guild charter.',
		icon = 'Interface/Icons/INV_Scroll_11',
		frames = { 'PetitionFrame' },
	},
	{
		id = 'help',
		legacy = 'miscpanels',
		name = 'Help & Support',
		description = 'The customer support and help window.',
		icon = 'Interface/Icons/INV_Misc_QuestionMark',
		frames = { 'HelpFrame' },
	},
	{
		id = 'talkinghead',
		legacy = 'miscpanels',
		name = 'Talking Head',
		description = 'The NPC dialogue popup with the animated portrait.',
		icon = 'Interface/Icons/Achievement_Reputation_01',
		frames = { 'TalkingHeadFrame' },
	},
	{
		id = 'guildregistrar',
		legacy = 'miscpanels',
		name = 'Guild Registrar',
		description = 'The window where you buy a guild charter.',
		icon = 'Interface/Icons/INV_Misc_Note_02',
		frames = { 'GuildRegistrarFrame' },
	},
}

local function SkinWindow(entry, frame, context)
	if entry.fullscreen then
		Skin.HideHelpButtons(frame)
	else
		context.FadeKeys(frame, ART_KEYS)
		Skin.TipFaceTree(frame, FONT_DEPTH)
		context.Chrome(frame)
	end
	for index = 1, #CLOSE_KEYS do context.Close(frame[CLOSE_KEYS[index]]) end
	for index = 1, #SCROLL_KEYS do context.ScrollBar(frame[SCROLL_KEYS[index]]) end
	for index = 1, #BUTTON_KEYS do context.Button(frame[BUTTON_KEYS[index]]) end
	for index = 1, #DROPDOWN_KEYS do context.Dropdown(frame[DROPDOWN_KEYS[index]]) end
	if entry.extra then entry.extra(frame, context) end
end

for _, entry in ipairs(WINDOWS) do
	local context = Skin.Define(entry.id, {
		name = entry.name,
		description = entry.description,
		icon = entry.icon,
		legacy = entry.legacy,
		newLook = entry.newLook,
	})
	local function SkinFrame(frame)
		if entry.skin then
			entry.skin(frame, context)
		else
			SkinWindow(entry, frame, context)
		end
	end
	for _, frameName in ipairs(entry.frames) do context.Window(frameName, { skin = SkinFrame }) end
end
