local _, BUI = ...

local ipairs, pairs = ipairs, pairs

local Skin = BUI.Skinning

local ART_INSET = 3
local HEADER_Y = -23

local context = Skin.Define('calendar', {
	name = 'Calendar',
	description = 'The calendar: dark month grid with card days, library style arrows and filter, and dark event dialogs.',
	icon = 'Interface/Icons/INV_Misc_Note_02',
	newLook = true,
})
local Hook = context.Hook
local Fade, FadeRegions = context.Fade, context.FadeRegions
local Shell, ScrollBar = context.Shell, context.ScrollBar
local Face, Title = context.Face, context.Title

local selectedDay, today

local function Each(names, Act)
	for _, name in ipairs(names) do Act(_G[name]) end
end

local function EachDay(Act)
	for index = 1, 42 do Act(_G['CalendarDayButton' .. index]) end
end

local function Place(region, ...)
	region:ClearAllPoints()
	region:SetPoint(...)
end

local function FitDay(region, day)
	region:ClearAllPoints()
	region:SetPoint('TOPLEFT', day, ART_INSET, -ART_INSET)
	region:SetPoint('BOTTOMRIGHT', day, -ART_INSET, ART_INSET)
end

local function MarkDay(day, isMarked)
	if day then Skin.SetActiveEdge(day, isMarked) end
end

local function RefreshMarks()
	MarkDay(selectedDay, false)
	MarkDay(today, false)
	selectedDay = CalendarWeekdaySelectedTexture:IsShown() and CalendarFrame.selectedDayButton
	today = CalendarTodayFrame:IsShown() and CalendarTodayFrame:GetParent()
	MarkDay(selectedDay, true)
	MarkDay(today, true)
end

local function SkinRow(row)
	if row._buiCalendarRow then return end
	row._buiCalendarRow = true
	Skin.RowHighlight(row)
	Skin.TipFaceTree(row, 1)
end

local function SkinEvent(event)
	local name = event:GetName()
	Face(_G[name .. 'Text1'])
	Face(_G[name .. 'Text2'])
	Skin.RowHighlight(event, 0.1)
	Skin.SelectedTexture(event.black, 0.1)
end

-- once is enough, blizzard never makes new day buttons
local function BuildDay(day)
	local name = day:GetName()
	local dim = context.Own(_G[name .. 'DarkFrame']:CreateTexture(nil, 'OVERLAY'))
	BUI.Painter.Fill(dim, 'skinBackground')
	dim:SetAlpha(0.6)

	FitDay(dim, day)
	FitDay(day:GetHighlightTexture(), day)
	FitDay(_G[name .. 'EventTexture'], day)
	FitDay(_G[name .. 'OverlayFrame'], day)
	_G[name .. 'EventBackgroundTexture']:SetWidth(day:GetWidth() - ART_INSET * 2)

	Skin.RowHighlight(day, 0.12)
	context.Body(_G[name .. 'DateFrameDate'])
	Skin.TipPageButton(_G[name .. 'MoreEventsButton'], 'down')
	for index = 1, 4 do SkinEvent(_G[name .. 'EventButton' .. index]) end
end

local function SkinDay(day)
	local name = day:GetName()
	Fade(day:GetNormalTexture())
	Fade(_G[name .. 'DarkFrameTop'])
	Fade(_G[name .. 'DarkFrameBottom'])
	context.Card(day, 2)
end

local function SkinDialog(dialog)
	local header = dialog.Header
	FadeRegions(dialog.Border)
	FadeRegions(header)
	Shell(dialog)
	Title(header.Text)
	Place(header.Text, 'TOPLEFT', dialog, 16, -10)
end

local function Panel(panel)
	Fade(panel.NineSlice)
	Shell(panel)
	ScrollBar(panel.ScrollBar)
end

local function InviteList(list)
	Panel(list)
	for _, button in pairs(list.sortButtons) do Skin.TipButtonFonts(button) end
end

local function ScrollingText(frame)
	Face(frame.ScrollingFont:GetFontString())
end

local function SkinDialogs()
	Each({
		'CalendarViewHolidayFrame', 'CalendarViewRaidFrame', 'CalendarViewEventFrame', 'CalendarCreateEventFrame',
		'CalendarMassInviteFrame', 'CalendarEventPickerFrame', 'CalendarTexturePickerFrame',
	}, SkinDialog)
	Each({
		'CalendarViewEventDivider', 'CalendarCreateEventDivider', 'CalendarCreateEventFrameButtonBackground',
		'CalendarEventPickerFrameButtonBackground', 'CalendarTexturePickerFrameButtonBackground',
	}, Fade)
	Each({ 'CalendarViewEventDescriptionContainer', 'CalendarCreateEventDescriptionContainer' }, Panel)
	Each({ 'CalendarViewEventInviteList', 'CalendarCreateEventInviteList' }, InviteList)
	ScrollBar(CalendarEventPickerFrame.ScrollBar)
	ScrollBar(CalendarTexturePickerFrame.ScrollBar)
end

local function SkinDialogTexts()
	Title(CalendarViewEventTitle)
	Each({ 'CalendarViewHolidayFrame', 'CalendarViewRaidFrame', 'CalendarViewEventDescriptionContainer' }, ScrollingText)
	Each({
		'CalendarViewEventCommunityName', 'CalendarViewEventTypeName', 'CalendarViewEventCreatorName',
		'CalendarViewEventDateLabel', 'CalendarViewEventTimeLabel', 'CalendarCreateEventCommunityName',
		'CalendarCreateEventTextureName', 'CalendarCreateEventCreatorName', 'CalendarCreateEventDateLabel',
		'CalendarMassInviteLevelText', 'CalendarMassInviteRankText',
	}, Face)
end

local function SkinDialogControls()
	Each({
		'CalendarViewEventAcceptButton', 'CalendarViewEventTentativeButton', 'CalendarViewEventDeclineButton',
		'CalendarViewEventRemoveButton', 'CalendarCreateEventCreateButton', 'CalendarCreateEventMassInviteButton',
		'CalendarCreateEventInviteButton', 'CalendarCreateEventRaidInviteButton', 'CalendarMassInviteAcceptButton',
		'CalendarEventPickerCloseButton', 'CalendarTexturePickerAcceptButton', 'CalendarTexturePickerCancelButton',
	}, context.Button)
	Each({
		'CalendarViewEventCloseButton', 'CalendarViewHolidayCloseButton', 'CalendarViewRaidCloseButton',
		'CalendarCreateEventCloseButton', 'CalendarMassInviteCloseButton',
	}, context.Close)
	Each({
		'CalendarCreateEventTitleEdit', 'CalendarCreateEventInviteEdit',
		'CalendarMassInviteMinLevelEdit', 'CalendarMassInviteMaxLevelEdit',
	}, context.EditBox)
	context.CheckBox(CalendarCreateEventAutoApproveCheck)
	context.CheckBox(CalendarCreateEventLockEventCheck)

	local create, invite = CalendarCreateEventFrame, CalendarMassInviteFrame
	for _, key in ipairs({ 'EventType', 'Hour', 'Minute', 'AMPM', 'DifficultyOption', 'Community' }) do
		context.Dropdown(create[key .. 'Dropdown'])
	end
	context.Dropdown(invite.CommunityDropdown)
	context.Dropdown(invite.RankDropdown)
end

local function PlaceHeader(frame)
	Place(CalendarMonthName, 'LEFT', frame, 'TOPLEFT', 14, HEADER_Y)
	Place(CalendarYearName, 'BOTTOMLEFT', CalendarMonthName, 'BOTTOMRIGHT', 6, 0)
	Place(CalendarCloseButton, 'RIGHT', frame, 'TOPRIGHT', -6, HEADER_Y)
	Place(frame.FilterButton, 'RIGHT', CalendarCloseButton, 'LEFT', -6, 0)
	Place(CalendarNextMonthButton, 'RIGHT', frame.FilterButton, 'LEFT', -6, 0)
	Place(CalendarPrevMonthButton, 'RIGHT', CalendarNextMonthButton, 'LEFT', 0, 0)
end

context.Window('CalendarFrame', {
	skin = function(frame)
		FadeRegions(frame)
		Fade(CalendarLastDayDarkTexture)
		Fade(CalendarTodayFrame)
		Shell(frame, { bottom = -8 })

		Skin.TipFont(CalendarMonthName, 'title', 1.3)
		Skin.TipFont(CalendarYearName, 'label')
		for weekday = 1, 7 do Skin.TipFont(_G['CalendarWeekday' .. weekday .. 'Name'], 'label') end
		context.Close(CalendarCloseButton)
		context.TextDropdown(frame.FilterButton, true)
		Skin.TipStepper(CalendarPrevMonthButton, 'previous')
		Skin.TipStepper(CalendarNextMonthButton, 'next')
		EachDay(SkinDay)

		SkinDialogs()
		SkinDialogTexts()
		SkinDialogControls()
		RefreshMarks()
	end,
	install = function(frame)
		PlaceHeader(frame)
		EachDay(BuildDay)
		Hook('CalendarFrame_Update', RefreshMarks)
		Hook('CalendarDayButton_Click', RefreshMarks)
		Hook('CalendarEventInviteList_InitButtonShared', SkinRow)
		Hook('CalendarEventPickerFrame_InitButton', SkinRow)
		Hook('CalendarTexturePicker_InitButton', SkinRow)
	end,
})
