local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning
local SELECTED, BODY = Skin.SELECTED_COLOR, Skin.BODY_COLOR

local MUTED = { 0.62, 0.62, 0.66, 1 }
local TICKED = { 0.5, 0.9, 0.5, 1 }
local ACCOUNT_COLORS = { done = { 0.4, 0.72, 1, 1 }, undone = { 0.25, 0.42, 0.58, 1 } }
local HOVER_ALPHA = 0.08
local METER = { inset = 1, textInset = 6, valueWidth = 72 }
local BURST_ART = { 'TitleBar', 'Glow', 'BottomLeftTsunami', 'BottomRightTsunami', 'TopLeftTsunami', 'TopRightTsunami', 'BottomTsunami1', 'TopTsunami1' }

local scrollBars = {}
local meters = {}

local context = Skin.Define('achievements', {
	name = 'Achievements',
	description = 'The achievements window: dark shell, flat category list, card rows for achievements, summary and comparison, white progress bars, statistics, search and tabs.',
	icon = 'Interface/Icons/Achievement_Level_10',
})
local Hook, Keep, Own, Once = context.Hook, context.Keep, context.Own, context.Once
local Fade, FadeRegions, Shell = context.Fade, context.FadeRegions, context.Shell
local Face, Body, Title = context.Face, context.Body, context.Title

local function Label(fontString)
	Skin.TipFont(fontString, 'label')
end

local function SetColor(fontString, color)
	if not fontString then return end
	fontString:SetVertexColor(1, 1, 1, 1)
	fontString:SetTextColor(unpack(color))
end

local function FadeBorders(panel)
	for _, child in ipairs({ panel:GetChildren() }) do Fade(child.NineSlice) end
end

local function FlatHover(button)
	local highlight = button:GetHighlightTexture()
	highlight:SetBlendMode('BLEND')
	Skin.SelectedTexture(highlight, HOVER_ALPHA)
	return highlight
end

local function HoverFill(highlight)
	if not highlight then return end
	if not highlight._buiHover then
		highlight._buiHover = Own(highlight:CreateTexture(nil, 'BACKGROUND'))
		highlight._buiHover:SetAllPoints(highlight)
	end
	Skin.SelectedTexture(highlight._buiHover, HOVER_ALPHA)
	FadeRegions(highlight)
end

local function CheckGlyph(texture)
	Keep(texture)
	BUILib.Widget.SetGlyph(texture, BUILib.GetLibMedia('check'))
	texture:SetTexCoord(0, 1, 0.1, 0.9)
	texture:SetVertexColor(SELECTED[1], SELECTED[2], SELECTED[3], 1)
end

local function FitScrollBar(scrollBar)
	scrollBar:SetAlpha(scrollBar:HasScrollableExtent() and 1 or 0)
end

local function ScrollBar(scrollBar)
	context.ScrollBar(scrollBar)
	if not scrollBar._buiAutoHide then
		scrollBar._buiAutoHide = true
		table.insert(scrollBars, scrollBar)
		Hook(scrollBar, 'Update', FitScrollBar)
	end
	FitScrollBar(scrollBar)
end

local function LayoutMeter(bar)
	local low, high = bar:GetMinMaxValues()
	local span = high - low
	local fraction = span > 0 and math.clamp((bar:GetValue() - low) / span, 0, 1) or 0
	local width = (bar:GetWidth() - bar._buiGutter - METER.inset * 2) * fraction
	bar._buiMeter:SetShown(width >= 1)
	if width >= 1 then bar._buiMeter:SetWidth(width) end
end

local function Meter(bar)
	local meter = Keep(bar:CreateTexture(nil, 'ARTWORK'))
	meter:SetPoint('TOPLEFT', bar, 'TOPLEFT', METER.inset, -METER.inset)
	meter:SetPoint('BOTTOMLEFT', bar, 'BOTTOMLEFT', METER.inset, METER.inset)
	table.insert(meters, meter)
	for _, script in ipairs({ 'OnValueChanged', 'OnMinMaxChanged', 'OnSizeChanged' }) do bar:HookScript(script, LayoutMeter) end
	return meter
end

local function MeterText(fontString)
	if not fontString then return end
	BUI.Pixel.ApplyFont(fontString, 11, BUILib.Font, 'OUTLINE')
	fontString:SetTextColor(1, 1, 1, 1)
	fontString:SetJustifyV('MIDDLE')
	fontString:SetHeight(0)
end

-- some bars keep their text on a key, the older ones only as a global
local function BarTexts(bar)
	local name = bar:GetName()
	local label = bar.Label or bar.Title or (name and _G[name .. 'Title'])
	local value = bar.Text or (name and _G[name .. 'Text'])
	return label, value
end

local function PlaceSideTexts(bar, label, value)
	local gutter = bar._buiGutter
	if label then
		label:ClearAllPoints()
		label:SetPoint('LEFT', bar, 'LEFT', METER.textInset, 0)
		if gutter > 0 then
			label:SetPoint('RIGHT', bar, 'RIGHT', -(gutter + METER.textInset), 0)
			label:SetJustifyH('LEFT')
			label:SetWordWrap(false)
		end
	end
	if not value then return end
	value:ClearAllPoints()
	value:SetPoint('RIGHT', bar, 'RIGHT', gutter > 0 and 0 or -METER.textInset, 0)
	value:SetJustifyH('RIGHT')
end

local function ProgressBar(bar, hasSideTexts, valueWidth)
	if not bar._buiMeter then
		bar._buiGutter = valueWidth or 0
		bar._buiMeter = Meter(bar)
		local label, value = BarTexts(bar)
		MeterText(label)
		MeterText(value)
		if hasSideTexts then PlaceSideTexts(bar, label, value) end
	end
	Fade(bar:GetStatusBarTexture())
	FadeRegions(bar)
	Shell(bar, valueWidth and { right = valueWidth })
	Skin.SelectedTexture(bar._buiMeter, 1)
	LayoutMeter(bar)
end

local function AchievementIcon(icon)
	if not icon._buiIcon then
		icon._buiIcon = true
		Skin.SquareIcon(icon, icon.texture)
	end
	Fade(icon.frame)
	Fade(icon.bling)
end

local function LabelColor(row, isCompleted)
	if row.accountWide then return isCompleted and ACCOUNT_COLORS.done or ACCOUNT_COLORS.undone end
	return isCompleted and BODY or MUTED
end

local function PaintRow(row, isCompleted)
	SetColor(row.Label, LabelColor(row, isCompleted))
	SetColor(row.Description, BODY)
	if row.Description then row.Description:SetShadowOffset(0, 0) end
	Fade(row.Shield.Icon)
	Title(row.Shield.Points)
	SetColor(row.Shield.Points, isCompleted and SELECTED or MUTED)
end

local function Row(row)
	FadeRegions(row)
	for _, key in ipairs(BURST_ART) do
		if row[key] then row[key]:Hide() end
	end
	Skin.TipFace(row.Label, 'title')
	Face(row.Description)
	Label(row.DateCompleted)
	HoverFill(row.Highlight)
	Shell(row)
end

local function PaintObjectiveText(objectives, objective, text)
	local color = MUTED
	if objective.Check:IsShown() then color = objectives.completed and BODY or TICKED end
	SetColor(text, color)
	text:SetShadowOffset(0, 0)
end

local function Criteria(objectives, criteria)
	if not criteria._buiObjective then
		criteria._buiObjective = true
		CheckGlyph(criteria.Check)
		Face(criteria.Name)
	end
	PaintObjectiveText(objectives, criteria, criteria.Name)
end

local function MetaCriteria(objectives, meta)
	if not meta._buiObjective then
		meta._buiObjective = true
		CheckGlyph(meta.Check)
		Skin.SquareIcon(meta, meta.Icon)
		FlatHover(meta)
		Face(meta.Label)
	end
	Fade(meta.Border)
	PaintObjectiveText(objectives, meta, meta.Label)
end

local function MiniAchievement(mini)
	if not mini._buiObjective then
		mini._buiObjective = true
		Skin.SquareIcon(mini, mini.Icon)
		MeterText(mini.Points)
		mini.Points:SetWidth(0)
		mini.Points:ClearAllPoints()
		mini.Points:SetPoint('BOTTOMRIGHT', mini.Icon, 'BOTTOMRIGHT', 2, -2)
	end
	Fade(mini.Border)
	Fade(mini.Shield)
end

-- four kinds in one pool, their keys are all that tells them apart
local function Objective(objectives, objective)
	if objective.SetStatusBarTexture then return ProgressBar(objective) end
	if objective.Shield then return MiniAchievement(objective) end
	if objective.Border then return MetaCriteria(objectives, objective) end
	if objective.Name then Criteria(objectives, objective) end
end

local function OnObjectives(row)
	local objectives = row:GetObjectiveFrame()
	for objective in objectives.pools:EnumerateActive() do Objective(objectives, objective) end
end

local function OnCategoryRow(category)
	local button = category.Button
	if not button._buiCategory then
		button._buiCategory = true
		local highlight = FlatHover(button)
		highlight:ClearAllPoints()
		highlight:SetAllPoints(button)
	end
	Face(button.Label)
	button.Label:SetJustifyV('MIDDLE')
	Fade(button.Background)
end

local function OnCategorySelection(category, isSelected)
	SetColor(category.Button.Label, isSelected and SELECTED or MUTED)
end

local function ExpandArrow(row)
	local arrow = Skin.TipArrow(row, true)
	arrow:ClearAllPoints()
	arrow:SetPoint('CENTER', row.PlusMinus, 'CENTER', 0, 0)
	arrow:SetSize(10, 10)
end

local function RefreshExpandArrow(row)
	local arrow = row._buiTipArrow
	if not arrow then return end
	arrow:SetShown(row.PlusMinus:IsShown())
	arrow:SetRotation(row.collapsed and math.pi / 2 or 0)
end

local function AchievementRow(row)
	CheckGlyph(row.Check)
	Row(row)
	Face(row.HiddenDescription)
	Face(row.Reward)
	context.CheckBox(row.Tracked, 0)
	ExpandArrow(row)
end

local function OnAchievementRow(row)
	Once(row, AchievementRow)
	Fade(row.NineSlice)
	Fade(row.Tabard)
	AchievementIcon(row.Icon)
	PaintRow(row, row.completed)
	SetColor(row.HiddenDescription, BODY)
	SetColor(row.Reward, row.completed and SELECTED or MUTED)
	RefreshExpandArrow(row)
end

local function PlaceCardDescription(card)
	local description, icon, shield = card.Description, card.Icon, card.Shield
	if not description then return end
	local _, _, _, _, iconTop = icon:GetPoint(1)
	local _, _, _, _, shieldTop = shield:GetPoint(1)
	description:ClearAllPoints()
	description:SetPoint('TOPLEFT', icon, 'TOPRIGHT', 4, -30 - iconTop)
	description:SetPoint('TOPRIGHT', shield, 'TOPLEFT', -4, -30 - shieldTop)
end

local function CardArt(card)
	Row(card)
	PlaceCardDescription(card)
	Label(card.Status)
end

local function Card(card)
	Once(card, CardArt)
	Fade(card.NineSlice)
	AchievementIcon(card.Icon)

	-- small cards don't get a completed flag, only this
	local isCompleted = card.saturatedStyle ~= nil
	PaintRow(card, isCompleted)
	SetColor(card.Status, isCompleted and BODY or MUTED)
end

local function OnSummaryUpdated()
	local previous
	for _, card in ipairs(AchievementFrameSummaryAchievements.buttons or {}) do
		Card(card)
		if card:IsShown() then
			card:ClearAllPoints()
			if previous then
				card:SetPoint('TOPLEFT', previous, 'BOTTOMLEFT', 0, 1)
				card:SetPoint('TOPRIGHT', previous, 'BOTTOMRIGHT', 0, 1)
			else
				card:SetPoint('TOPLEFT', AchievementFrameSummaryAchievementsHeader, 'BOTTOMLEFT', 16, 2)
				card:SetPoint('TOPRIGHT', AchievementFrameSummaryAchievementsHeader, 'BOTTOMRIGHT', -16, 2)
			end
			previous = card
		end
	end
end

local function StatRow(row)
	row._buiRow = true
	row._buiFill = Own(row:CreateTexture(nil, 'BACKGROUND'))
	row._buiFill:SetAllPoints(row)
	Title(row.Title)
	Face(row.Value)
	SetColor(row.Value, BODY)
	if not row.SetNormalFontObject then return Face(row.Text) end

	Skin.TipButtonFonts(row)
	local hover = Own(row:CreateTexture(nil, 'HIGHLIGHT'))
	hover:SetAllPoints(row)
	Skin.SelectedTexture(hover, HOVER_ALPHA)
end

local function OnStatRow(row, stat)
	if not row._buiRow then StatRow(row) end
	Once(row, FadeRegions)
	row.Background:SetAlpha(0)
	Face(row.FriendValue)
	SetColor(row.FriendValue, BODY)
	if stat.header then
		local red, green, blue = unpack(Skin.SELECTED_COLOR)
		row._buiFill:SetColorTexture(red, green, blue, 0.1)
	else
		row._buiFill:SetColorTexture(1, 1, 1, stat.colorIndex == 1 and 0.03 or 0)
	end
end

local function OnComparisonRow(row)
	Card(row.Player)
	Card(row.Friend)
end

local function SearchResult(row)
	Keep(row.Icon)
	Keep(FlatHover(row))
	FadeRegions(row)
	Skin.SquareIcon(row, row.Icon)
	Title(row.Name)
	Label(row.Path)
	Label(row.ResultType)
end

local function OnSearchResult(row)
	Once(row, SearchResult)
end

local function SearchPreviewButton(button)
	if not button._buiPreview then
		button._buiPreview = true
		Keep(button.Icon)
		Skin.CropIcon(button.Icon)
		Keep(button.SelectedTexture)
		button.SelectedTexture:ClearAllPoints()
		button.SelectedTexture:SetAllPoints(button)
		Skin.SelectedTexture(button.SelectedTexture, 0.12)
		Body(button.Name)
		Body(button.Text)
	end
	FadeRegions(button)
end

local function SearchPreview(preview)
	FadeRegions(preview)
	if not preview._buiBox then
		local box = CreateFrame('Frame', nil, preview)
		box:SetFrameLevel(preview:GetFrameLevel())
		box:SetPoint('TOPRIGHT', preview, 'TOPRIGHT', 0, 0)
		box:SetPoint('BOTTOMLEFT', preview.BorderAnchor, 'BOTTOMLEFT', 7, 5)
		preview._buiBox = box
	end
	Shell(preview._buiBox)
	for index = 1, 5 do SearchPreviewButton(preview['SearchPreview' .. index]) end
	SearchPreviewButton(preview.ShowAllSearchResults)
end

local function RefreshBackButton()
	local back = AchievementFrame.HeaderDetails.Back
	back:SetAlpha(back:IsEnabled() and 1 or 0)
end

local function ClearPointsTint()
	AchievementFrame.Header.Points:SetVertexColor(1, 1, 1, 1)
end

local function Header(frame)
	local points = frame.Header.Points
	FadeRegions(frame.Header)
	frame.Header.Title:Hide()
	points:ClearAllPoints()
	points:SetPoint('TOP', frame, 'TOP', 0, -5)
	Title(points)
end

local function Toolbar(details)
	local dropdown, searchBox = details.Filters.FilterDropdown, details.Filters.SearchBox
	FadeRegions(details)
	context.Button(details.Back)
	details.Back:SetPoint('TOPLEFT', details, 'TOPLEFT', -1, -10)
	details.Filters:SetPoint('TOPRIGHT', details, 'TOPRIGHT', 3, -6)
	Shell(dropdown, { top = -2, bottom = -2 })
	context.Dropdown(dropdown, true)
	context.EditBox(searchBox, { left = -5, top = 4, bottom = 4 })
	Label(searchBox.Instructions)
	SearchPreview(searchBox.SearchPreviewContainer)
	ProgressBar(searchBox.SearchProgressBar)
end

local function Categories(categories)
	FadeRegions(categories)
	Fade(categories.NineSlice)
	Shell(categories)
	ScrollBar(categories.ScrollBar)
end

local function AchievementList(list)
	FadeRegions(list)
	FadeBorders(list)
	Shell(list, { right = -26 })
	Body(AchievementFrameAchievementsFeatOfStrengthText)
	Face(AchievementFrameAchievementsObjectives.RepCriteria)
	ScrollBar(list.ScrollBar)
end

local function Statistics(stats)
	Fade(AchievementFrameStatsBG)
	FadeBorders(stats)
	Shell(stats, { right = -24 })
	ScrollBar(stats.ScrollBar)
end

local function Summary(summary)
	FadeRegions(summary)
	FadeBorders(summary)
	Shell(summary, { right = -1 })
	Fade(AchievementFrameSummaryAchievementsHeaderHeader)
	Title(AchievementFrameSummaryAchievementsHeaderTitle)
	Body(AchievementFrameSummaryAchievementsEmptyText)
	Fade(AchievementFrameSummaryCategoriesHeaderTexture)
	Title(AchievementFrameSummaryCategoriesHeaderTitle)
	ProgressBar(AchievementFrameSummaryCategoriesStatusBar, true, METER.valueWidth)
	for index = 1, 12 do
		local name = 'AchievementFrameSummaryCategoriesCategory' .. index
		ProgressBar(_G[name], true, METER.valueWidth)
		HoverFill(_G[name .. 'ButtonHighlight'])
	end
	OnSummaryUpdated()
end

local function ComparisonTotal(total)
	FadeRegions(total)
	Fade(total.NineSlice)
	Shell(total)
	ProgressBar(total.StatusBar, true)
end

local function Comparison(comparison)
	local header = AchievementFrameComparisonHeader
	FadeRegions(comparison)
	FadeBorders(comparison)
	Keep(AchievementFrameComparisonHeaderPortrait)
	FadeRegions(header)
	Shell(header, { left = 21, right = 40, top = 13 })
	Skin.TipIconFrame(header, AchievementFrameComparisonHeaderPortrait)
	Body(AchievementFrameComparisonHeaderName)
	Title(header.Points)
	ComparisonTotal(comparison.Summary.Player)
	ComparisonTotal(comparison.Summary.Friend)
	ScrollBar(comparison.AchievementContainer.ScrollBar)
	ScrollBar(comparison.StatContainer.ScrollBar)
end

local function SearchResults(results)
	FadeRegions(results)
	Shell(results)
	Title(results.TitleText)
	context.Close(results.CloseButton)
	ScrollBar(results.ScrollBar)
end

local function SkinFrame(frame)
	FadeRegions(frame)
	Shell(frame)
	context.Close(AchievementFrameCloseButton)
	Header(frame)
	Skin.RegisterTabStrip(frame, { AchievementFrameTab1, AchievementFrameTab2, AchievementFrameTab3 }, context)
	Categories(frame.Categories)
	Toolbar(frame.HeaderDetails)
	AchievementList(AchievementFrameAchievements)
	Statistics(AchievementFrameStats)
	Summary(AchievementFrameSummary)
	Comparison(AchievementFrameComparison)
	SearchResults(frame.SearchResults)
end

local function ShowFrame(frame)
	Skin.RefreshTabStrip(frame)
	OnSummaryUpdated()
	RefreshBackButton()
	ClearPointsTint()
end

local function InstallHooks(frame)
	Hook(AchievementCategoryTemplateMixin, 'Init', OnCategoryRow)
	Hook(AchievementCategoryTemplateMixin, 'UpdateSelectionState', OnCategorySelection)
	Hook(AchievementTemplateMixin, 'Init', OnAchievementRow)
	Hook(AchievementTemplateMixin, 'DisplayObjectives', OnObjectives)
	Hook(AchievementTemplateMixin, 'UpdatePlusMinusTexture', RefreshExpandArrow)
	Hook(AchievementStatTemplateMixin, 'Init', OnStatRow)
	Hook(AchievementComparisonTemplateMixin, 'Init', OnComparisonRow)
	Hook(AchivementComparisonStatMixin, 'Init', OnStatRow)
	Hook(AchievementFullSearchResultsButtonMixin, 'Init', OnSearchResult)
	Hook('AchievementFrameSummary_UpdateAchievements', OnSummaryUpdated)
	Hook('AchievementFrame_UpdateTabs', function() Skin.RefreshTabStrip(frame) end)
	Hook('AchievementFrame_RefreshBackButton', RefreshBackButton)
	Hook('AchievementFrame_RefreshView', ClearPointsTint)
end

context.Window('AchievementFrame', { install = InstallHooks, skin = SkinFrame, show = ShowFrame })

context.OnDisable(function()
	for _, scrollBar in ipairs(scrollBars) do scrollBar:SetAlpha(1) end
	for _, meter in ipairs(meters) do meter:Hide() end
	if AchievementFrame then AchievementFrame.HeaderDetails.Back:SetAlpha(1) end
end)
