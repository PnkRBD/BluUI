local _, BUI = ...

local Painter = BUI.Painter
local Skin = BUI.Skinning

-- whatever a window has out of these gets skinned
local ART_KEYS = { 'Border', 'BorderFrame', 'Background', 'BackgroundTile', 'BG', 'Bg', 'NineSlice', 'Inset', 'PortraitContainer', 'TitleContainer', 'TopTileStreaks', 'Overlay' }
local SCROLL_KEYS = { 'ScrollBar', 'scrollBar' }
local BUTTON_KEYS = { 'CancelButton', 'AcceptButton', 'ResetButton', 'SaveButton' }
local DROPDOWN_KEYS = { 'Dropdown', 'FilterDropdown' }
local FONT_DEPTH = 2

local function SkinPictureButton(button, context, inset)
	context.Fade(button.NormalTexture)
	context.Fade(button.PushedTexture)
	context.Shell(button, inset)
end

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

local skinnedRows = 0

local function SkinCustomizeOptions(customize, context)
	local rows = customize.Options:GetNumChildren()
	if rows ~= skinnedRows then
		skinnedRows = rows
		for _, row in ipairs({ customize.Options:GetChildren() }) do SkinCustomizeRow(row, context) end
	end

	-- Blizzard puts its own colors back on every pick
	for row in customize.dropdownPool:EnumerateActive() do
		local details = row.Dropdown.SelectionDetails
		Painter.Text(details.SelectionNumber, 'skinLabel')
		Painter.Text(details.SelectionName, 'skinText')
	end
end

local function SkinCameraButton(button, context)
	SkinPictureButton(button, context, 6)
	Skin.HoverEdge(button)
end

local function SkinBarberShop(_, context)
	local customize = CharCustomizeFrame
	if not customize._buiCustomizeHooked then
		customize._buiCustomizeHooked = true
		context.Hook(customize, 'UpdateOptionButtons', function() SkinCustomizeOptions(customize, context) end)
	end

	context.Shell(customize.Options, { left = -170, right = -8, top = -8, bottom = -8 })
	skinnedRows = 0
	SkinCustomizeOptions(customize, context)
	for _, button in ipairs(customize.SmallButtons.ControlButtons) do SkinCameraButton(button, context) end
	SkinCameraButton(customize.RandomizeAppearanceButton, context)
end

local MODEL_BUTTON_KEYS = { 'zoomInButton', 'zoomOutButton', 'rotateLeftButton', 'rotateRightButton', 'resetButton' }

local function SkinHousingPreview(frame, context)
	local preview = frame.ModelPreview
	if not preview then return end
	context.FadeRegions(preview)
	for _, key in ipairs(MODEL_BUTTON_KEYS) do SkinPictureButton(preview.ModelSceneControls[key], context, 4) end
	Skin.TipPageButtons(preview.VariantLeftButton, preview.VariantRightButton)
	Skin.TipFaceTree(preview, FONT_DEPTH)
	context.Title(preview.NameContainer.Name)
end

local function SkinCurrencyTransfer(frame, context)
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
end

local function SkinTabard(_, context)
	for index = 1, 5 do
		local name = 'TabardFrameCustomization' .. index
		context.FadeRegions(_G[name])
		context.Card(_G[name])
		Skin.TipFont(_G[name .. 'Text'], 'body')
		Skin.TipPageButtons(_G[name .. 'LeftButton'], _G[name .. 'RightButton'])
	end
	context.FadeRegions(TabardFrameCustomizationFrame)
	context.FadeArt(TabardFrameCostFrame)
	context.Shell(TabardFrameCostFrame)
	context.FadeArt(TabardFrameMoneyInset)
	context.Shell(TabardFrameMoneyInset)
	context.FadeRegions(TabardFrameMoneyBg)
	context.Button(TabardFrameAcceptButton)
	context.Button(TabardFrameCancelButton)
	Skin.TipPageButtons(TabardCharacterModelRotateLeftButton, TabardCharacterModelRotateRightButton)
	context.Title(TabardFrameNameText)
	context.Body(TabardFrameGreetingText)
end

local CHOICE_ART = { 'Background', 'NineSlice', 'BorderOverlay' }

local function SkinChoiceButtons(holder, context)
	if not holder or not holder.buttonFramePool then return end
	for buttonFrame in holder.buttonFramePool:EnumerateActive() do context.Button(buttonFrame.Button) end
end

local function PaintPlayerChoice(frame, context)
	for _, key in ipairs(CHOICE_ART) do context.Fade(frame[key]) end
	context.FadeRegions(frame.Title)
	context.Title(frame.Title.Text)
	SkinChoiceButtons(frame.OptionButtonsContainer, context)
	for option in frame.optionPools:EnumerateActive() do SkinChoiceButtons(option.OptionButtonsContainer, context) end
end

local isChoiceHooked = false

local function SkinPlayerChoice(frame, context)
	if not isChoiceHooked then
		isChoiceHooked = true
		context.Hook(frame, 'SetupOptions', function() PaintPlayerChoice(frame, context) end)
	end
	context.Shell(frame)
	context.Close(frame.CloseButton)
	PaintPlayerChoice(frame, context)
end

-- skin does the whole window, extra comes after the usual pieces
local WINDOWS = {
	{
		id = 'petstable',
		name = 'Pet Stable',
		description = 'The stable master window where you swap and rename pets.',
		icon = 'Interface/Icons/Ability_Hunter_BeastCall',
		frames = { 'StableFrame' },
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
		extra = SkinCurrencyTransfer,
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

local function SkinPieces(frame, keys, SkinPiece)
	for _, key in ipairs(keys) do SkinPiece(frame[key]) end
end

local function SkinWindow(window, frame, context)
	if window.fullscreen then
		Skin.HideHelpButtons(frame)
	else
		context.FadeKeys(frame, ART_KEYS)
		Skin.TipFaceTree(frame, FONT_DEPTH)
		context.Chrome(frame)
	end
	context.Close(frame.CloseButton)
	SkinPieces(frame, SCROLL_KEYS, context.ScrollBar)
	SkinPieces(frame, BUTTON_KEYS, context.Button)
	SkinPieces(frame, DROPDOWN_KEYS, context.Dropdown)
	if window.extra then window.extra(frame, context) end
end

for _, window in ipairs(WINDOWS) do
	local context = Skin.Define(window.id, window)
	local function SkinFrame(frame)
		if window.skin then
			window.skin(frame, context)
		else
			SkinWindow(window, frame, context)
		end
	end
	for _, name in ipairs(window.frames) do context.Window(name, { skin = SkinFrame }) end
end
