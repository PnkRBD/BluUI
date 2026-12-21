local _, BUI = ...
local IsSecret = BUI.Tools.IsSecretValue

local pairs = pairs
local ipairs = ipairs

local BUILib = BluUI.BUILibClient or LibStub('BUILib')
local LibSkin = BUILib.Skin
local LibWidget = BUILib.Widget
local FONT = BUILib.Font or STANDARD_TEXT_FONT
local Skin = BUI.Skinning
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local sharedMedia = LibStub('LibSharedMedia-3.0')

local LIBRARY_FONT_OPTION = 'LIBRARY'
local FLAT_TEXTURE_OPTION = 'FLAT'
local ROLE_SIZE_DELTA     = { caption = -1, line = 0, title = 1, header = 2, timer = 8 }
local TRACKER_STASH_SCALE = 0.01
local TIP_TEXT_MAX_LENGTH = 46
local CARD_TEXTURE_TINT   = { 0.18, 0.19, 0.21 }
local READY_COUNT_HEX     = 'ffd140'
local FLASH_SECONDS       = 0.7

local GLYPH_SIZE          = 10
local BAR_LABEL_SIZE      = 11
local HEADER_TEXT_INSET   = 11
local MINIMIZE_SIZE       = 15
local KEY_TOOL_WIDTH      = 120
local MODIFIER_KEYS       = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true, RMETA = true }
local BAR_ICON_SIZE       = 20
local CARD_PAD_LEFT       = 22
local CARD_PAD_RIGHT      = 10
local CARD_PAD_Y          = 6
local QUEST_ICON_SIZE     = 22
local POI_ART_SIZE        = 32
local POI_ANCHOR_OFFSET_X = -10
local FLAT_TEXTURE        = 'Interface\\Buttons\\WHITE8X8'
local CHECK_ATLAS         = 'ui-questtracker-tracker-check'

local HEADER_TITLE = 'Objectives'
local COUNT_GAP = 6
local SECTION_COUNT_ALPHA = 0.7
local GLYPH_ICON_SIZE = 12
local GLYPH_TEXT_GAP = 7
local PROGRESS_BAR_HEIGHT = 4
local PROGRESS_LABEL_GAP = 3

local QUEST_GLYPHS = {
	campaign = { texture = BUI.C.MEDIA_PATH .. 'tracker_campaign', color = { 0.96, 0.65, 0.14 } },
	recipe = { texture = BUI.C.MEDIA_PATH .. 'tracker_recipe', color = { 0.71, 0.55, 1 } },
}

local GLYPH_KIND_BY_TRACKER = {
	CampaignQuestObjectiveTracker = 'campaign',
	ProfessionsRecipeTracker = 'recipe',
}

local QUEST_ICONS = {
	shapes = {
		Recurring = 'UI-QuestPoiRecurring-QuestNumber',
		Important = 'UI-QuestPoiImportant-QuestNumber',
		Meta = 'UI-QuestPoiWrapper-QuestNumber',
		Legendary = 'UI-QuestPoiLegendary-QuestNumber',
	},
	turnIn = {
		Recurring = 'UI-QuestPoiRecurring-QuestBangTurnIn',
		Important = 'UI-QuestPoiImportant-QuestBangTurnIn',
		Meta = 'UI-QuestPoiWrapper-QuestBangTurnIn',
		Legendary = 'UI-QuestPoiLegendary-QuestBangTurnIn',
	},
	normalShape = 'UI-QuestPoi-QuestNumber',
	normalTurnIn = 'UI-QuestIcon-TurnIn-Normal',
	inProgress = 'Quest-In-Progress-Icon-yellow',
	inProgressFollowed = 'Quest-In-Progress-Icon-Brown',
	bonusShape = 'worldquest-questmarker-epic',
	bonusFollowedShape = 'worldquest-questmarker-epic-supertracked',
	bonusMark = 'Bonus-Objective-Star',
	followedSuffix = '-SuperTracked',
	names = {},
}

local UNCOUNTED_TRACKERS = {
	ScenarioObjectiveTracker = true,
	UIWidgetObjectiveTracker = true,
}

local TRACKER_NAMES = {
	'ScenarioObjectiveTracker',
	'UIWidgetObjectiveTracker',
	'CampaignQuestObjectiveTracker',
	'QuestObjectiveTracker',
	'AdventureObjectiveTracker',
	'AchievementObjectiveTracker',
	'MonthlyActivitiesObjectiveTracker',
	'ProfessionsRecipeTracker',
	'BonusObjectiveTracker',
	'WorldQuestObjectiveTracker',
	'InitiativeTasksObjectiveTracker',
}

local QUEST_CACHE_EVENTS = {
	'QUEST_LOG_UPDATE', 'QUEST_WATCH_LIST_CHANGED', 'QUEST_ACCEPTED', 'QUEST_REMOVED', 'QUEST_TURNED_IN', 'PLAYER_ENTERING_WORLD',
}

local addedElements = {}
local restoreHeaders = {}
local moduleHeaders = {}
local headerRoles = {}
local chevrons = {}
local rules = {}
local skinnedBars = {}
local hiddenTextures = {}
local restoreFonts = {}
local hiddenPoiButtons = {}
local dashFontStrings = {}
local checkIcons = {}
local wrapAdjustedText = { titles = {}, objectives = {} }
local readyQuestIDs = {}
local readyByQuest, nextReadyByQuest = {}, {}
local trackerCard, topStrip, trackerCog
local trackerSkinned = false
local trackerStashScale, trackerFadedOut, writingTrackerAlpha
local ReskinSkippedBlocks

local function TrackerOffScreen()
	return trackerStashScale ~= nil or trackerFadedOut == true
end
local fontGeneration = 1
local pendingMenuQuestID
local questClassificationLabels
local styleColorKeys
local Scenario = {}
local QuestItem = { POSITION_KEY = 'trackerquestitem', SIZE = 40 }
local QuestInfo = { WOWHEAD_URL = 'https://www.wowhead.com/%s=%d', previousObjectives = {}, TIP_GAP = 8 }
local NO_OBJECTIVES = {}
local LineCounts = { lines = {}, aligned = {} }
local QuestGlyphs = { glyphs = {} }
local Sections = { counts = {}, thinBars = {} }
local Placement = { home = {} }
local Dock = {
	blockerLevel = 50,
	listLevel = 60,
	hidden = {
		'CampaignQuestObjectiveTracker', 'QuestObjectiveTracker', 'AdventureObjectiveTracker', 'AchievementObjectiveTracker',
		'MonthlyActivitiesObjectiveTracker', 'InitiativeTasksObjectiveTracker', 'ProfessionsRecipeTracker', 'BonusObjectiveTracker',
		'WorldQuestObjectiveTracker',
	},
}

local context = Skin.Define('objectivetracker', {
	name = 'Objective Tracker',
	description = 'A dark panel behind the tracker, flat bars and square quest items.',
	icon = 'Interface\\Icons\\INV_Misc_Book_07',
	page = 'objectivetracker',
	newLook = true,
})
local Enabled, Hook, Guard = context.Enabled, context.Hook, context.Guard

local function GetSettings()
	return BUI.GetDB().skinning.objectivetrackerSettings
end

local function GetSkinFont()
	local fontName = GetSettings().font
	if fontName == BUI.C.GLOBAL_OPTION then return BUI.GetGlobalFont() or FONT end
	if fontName ~= LIBRARY_FONT_OPTION then
		return sharedMedia:Fetch('font', fontName, true) or FONT
	end
	return BUI.WindowFont() or FONT
end

local function ApplySkinFont(fontString, role)
	local entry = restoreFonts[fontString]
	if not entry then
		local font, size, flags = fontString:GetFont()
		local shadowX, shadowY = fontString:GetShadowOffset()
		entry = { font = font, size = size, flags = flags, shadowX = shadowX, shadowY = shadowY }
		restoreFonts[fontString] = entry
	elseif entry.role == role and entry.generation == fontGeneration then
		return
	end
	entry.role, entry.generation = role, fontGeneration
	local settings = GetSettings()
	Pixel.ApplyFont(fontString, settings.fontSize + ROLE_SIZE_DELTA[role], GetSkinFont(), settings.fontOutline and 'OUTLINE' or '')
	fontString:SetShadowOffset(0, 0)
end

local function SetRawText(fontString, value)
	getmetatable(fontString).__index.SetText(fontString, value)
end

local function RoleColor(role)
	local red, green, blue = Painter.Color(role)
	return { red, green, blue }
end

local function PanelColor(key, role)
	local color = GetSettings()[key]
	if color then return color[1], color[2], color[3], color[4] or 1 end
	return Painter.Color(role)
end

local function CardTint(settings, flat)
	local tint = settings.cardTextureColor
	if tint then return tint[1], tint[2], tint[3] end
	if flat then
		local red, green, blue = BUI.Premade.Look.DefaultBackground()
		return red, green, blue
	end
	return CARD_TEXTURE_TINT[1], CARD_TEXTURE_TINT[2], CARD_TEXTURE_TINT[3]
end

local function ApplyPanelStyle(panel)
	local settings = GetSettings()
	local opacity = settings.cardOpacity / 100
	local borderRed, borderGreen, borderBlue, borderAlpha = PanelColor('cardBorderColor', 'skinBorder')
	if settings.cardBorder == false then borderAlpha = 0 end
	local texturePath = settings.cardTexture ~= FLAT_TEXTURE_OPTION and sharedMedia:Fetch('statusbar', settings.cardTexture, true)
	local overlay = panel.__buiCardTexture
	if texturePath then
		if not overlay then
			overlay = panel:CreateTexture(nil, 'BACKGROUND', nil, 1)
			local inset = Pixel.PixelSize(1)
			overlay:SetPoint('TOPLEFT', panel, 'TOPLEFT', inset, -inset)
			overlay:SetPoint('BOTTOMRIGHT', panel, 'BOTTOMRIGHT', -inset, inset)
			panel.__buiCardTexture = overlay
		end
		local red, green, blue = CardTint(settings, false)
		overlay:SetTexture(texturePath)
		overlay:SetVertexColor(red, green, blue, opacity)
		overlay:Show()
		opacity = 0
	elseif overlay then
		overlay:Hide()
	end
	local red, green, blue = CardTint(settings, true)
	panel:SetBackdropColor(red, green, blue, opacity)
	panel:SetBackdropBorderColor(borderRed, borderGreen, borderBlue, borderAlpha)
end

local function ListPanel()
	local list = Skin.TrackerList
	if list and list.Active() then return list.panel end
	return nil
end

local function ListChosen()
	return Enabled() and GetSettings().questList ~= false
end

local function SyncQuestList()
	if Skin.TrackerList then Skin.TrackerList.Sync() end
end

local function RefreshQuestList()
	if Skin.TrackerList then Skin.TrackerList.Refresh() end
end

local function RepaintQuestList()
	if Skin.TrackerList then Skin.TrackerList.Repaint() end
end

local function ApplyCardStyle()
	if trackerCard then ApplyPanelStyle(trackerCard) end
	RepaintQuestList()
end

local function PaintRule(rule)
	rule:SetColorTexture(PanelColor('separatorColor', 'skinLine'))
end

local function PaintRules()
	for rule in pairs(rules) do PaintRule(rule) end
end

local function PaintGlyph(glyph, bright)
	glyph:SetVertexColor(Painter.Color(bright and 'skinText' or 'skinLabel'))
end

local function IsFiniteNumber(value)
	if type(value) ~= 'number' or IsSecret(value) then return false end
	return value == value and value ~= math.huge and value ~= -math.huge
end

function Dock.Hides(module)
	if not Dock.active then return false end
	for _, name in ipairs(Dock.hidden) do
		if _G[name] == module then return true end
	end
	return false
end

function Dock.HiddenHeight(trackerFrame)
	local total = 0
	for _, module in ipairs(trackerFrame.modules) do
		local contentsHeight = module:GetContentsHeight()
		if contentsHeight > 0 and Dock.Hides(module) then
			total = total + contentsHeight + module.bottomSpacing + trackerFrame.moduleSpacing
		end
	end
	return total
end

local function GetLaidOutTrackerHeight(trackerFrame)
	local total, shownModules = 0, 0
	for _, module in ipairs(trackerFrame.modules) do
		local contentsHeight = module:GetContentsHeight()
		if contentsHeight > 0 and not Dock.Hides(module) then
			if shownModules > 0 then total = total + trackerFrame.moduleSpacing end
			total = total + contentsHeight + module.bottomSpacing
			shownModules = shownModules + 1
		end
	end
	if shownModules == 0 then return Dock.active and trackerFrame.topModulePadding or 0 end
	return trackerFrame.topModulePadding + total + trackerFrame.bottomModulePadding
end

local function UpdateCardAnchors()
	if not trackerCard then return end
	local trackerFrame = ObjectiveTrackerFrame
	local padLeft = Pixel.PixelSize(CARD_PAD_LEFT)
	local padRight = Pixel.PixelSize(CARD_PAD_RIGHT)
	local padY = Pixel.PixelSize(CARD_PAD_Y)
	trackerCard:ClearAllPoints()
	trackerCard:SetPoint('TOPLEFT', trackerFrame, 'TOPLEFT', -padLeft, padY)
	trackerCard:SetPoint('TOPRIGHT', trackerFrame, 'TOPRIGHT', padRight, padY)
	if trackerFrame:IsCollapsed() then
		trackerCard:SetPoint('BOTTOM', trackerFrame.Header, 'BOTTOM', 0, -padY)
	else
		trackerCard:SetHeight(GetLaidOutTrackerHeight(trackerFrame) + padY * 2)
	end
	Dock.Fit()
end

function Dock.Blocker()
	if Dock.blocker then return Dock.blocker end
	local blocker = CreateFrame('Frame', nil, UIParent)
	blocker:EnableMouse(true)
	blocker:Hide()
	Dock.blocker = blocker
	return blocker
end

function Dock.Fit()
	if not trackerCard then return end
	local trackerFrame = ObjectiveTrackerFrame
	local list = Skin.TrackerList
	if Dock.active and list then list.RefreshSoon() end
	local height = 0
	if Dock.active and trackerCard:IsShown() and not trackerFrame:IsCollapsed() then height = Dock.HiddenHeight(trackerFrame) end
	if height <= 0 then
		if Dock.blocker then Dock.blocker:Hide() end
		return
	end
	local blocker = Dock.Blocker()
	blocker:SetFrameStrata(trackerFrame:GetFrameStrata())
	blocker:SetFrameLevel(trackerFrame:GetFrameLevel() + Dock.blockerLevel)
	blocker:ClearAllPoints()
	blocker:SetPoint('TOPLEFT', trackerCard, 'BOTTOMLEFT')
	blocker:SetPoint('TOPRIGHT', trackerCard, 'BOTTOMRIGHT')
	blocker:SetHeight(height)
	blocker:Show()
end

function Dock.Set(docked)
	docked = docked == true
	if docked == (Dock.active == true) then return Dock.Fit() end
	Dock.active = docked
	for _, name in ipairs(Dock.hidden) do
		local module = _G[name]
		if module then module:SetAlpha(docked and 0 or 1) end
	end
	UpdateCardAnchors()
	local list = Skin.TrackerList
	if list then list.Dock() end
end

local function PlaceTopStrip()
	if trackerCog then trackerCog:SetShown(Enabled()) end
	if not topStrip then return end
	local shown = Skin.IsSkinEnabled('questoverlay') and not Enabled()
	topStrip:SetShown(shown)
	if not shown then return end
	local trackerFrame = ObjectiveTrackerFrame
	local offsetY = Pixel.PixelSize(CARD_PAD_Y) + Pixel.PixelSize(1)
	topStrip:ClearAllPoints()
	topStrip:SetPoint('BOTTOMLEFT', trackerFrame, 'TOPLEFT', -Pixel.PixelSize(CARD_PAD_LEFT), offsetY)
	topStrip:SetPoint('BOTTOMRIGHT', trackerFrame, 'TOPRIGHT', Pixel.PixelSize(CARD_PAD_RIGHT), offsetY)
	ApplyPanelStyle(topStrip)
end

local function SyncTrackerCardShown()
	if not trackerCard then return end
	local trackerFrame = ObjectiveTrackerFrame
	local shown = Enabled() and not trackerStashScale and not trackerFadedOut and trackerFrame:IsVisible()
	trackerCard:SetShown(shown and true or false)
end

local function TrackerClamp()
	if not trackerCard or not Enabled() or trackerStashScale then return end
	if InCombatLockdown() then
		BUI.Events:AfterCombat(TrackerClamp, 'Skinning.TrackerClamp')
		return
	end
	local trackerFrame = ObjectiveTrackerFrame
	local left, right, top, bottom = trackerCard:GetLeft(), trackerCard:GetRight(), trackerCard:GetTop(), trackerCard:GetBottom()
	local frameLeft, frameRight, frameTop, frameBottom = trackerFrame:GetLeft(), trackerFrame:GetRight(), trackerFrame:GetTop(), trackerFrame:GetBottom()
	if not IsFiniteNumber(left) or not IsFiniteNumber(bottom) or not IsFiniteNumber(frameLeft) or not IsFiniteNumber(frameBottom) then return end
	local ratio = trackerCard:GetEffectiveScale() / trackerFrame:GetEffectiveScale()
	local insetLeft, insetRight = left * ratio - frameLeft, right * ratio - frameRight
	local insetTop, insetBottom = top * ratio - frameTop, bottom * ratio - frameBottom
	local applied = trackerCard._buiClamp
	if applied and applied[1] == insetLeft and applied[2] == insetRight and applied[3] == insetTop and applied[4] == insetBottom then return end
	trackerCard._buiClamp = { insetLeft, insetRight, insetTop, insetBottom }
	trackerFrame:SetClampRectInsets(insetLeft, insetRight, insetTop, insetBottom)
end

local function SetOwnTrackerAlpha(alpha)
	writingTrackerAlpha = true
	ObjectiveTrackerFrame:SetAlpha(alpha)
	writingTrackerAlpha = nil
end

function Placement.Position()
	if not Enabled() then return nil end
	local settings = GetSettings()
	if ListChosen() then settings.sharedSpot = true end
	if not settings.sharedSpot then return nil end
	return settings.listPosition
end

function Placement.MoveTo(position)
	local trackerFrame = ObjectiveTrackerFrame
	local parent = trackerFrame:GetParent()
	local parentRight, parentTop = parent:GetRight(), parent:GetTop()
	if not IsFiniteNumber(parentRight) or not IsFiniteNumber(parentTop) then return end
	local screenScale = UIParent:GetEffectiveScale()
	local parentScale = parent:GetEffectiveScale()
	local trackerScale = trackerFrame:GetEffectiveScale()
	local right = (UIParent:GetRight() + position.x - Pixel.PixelSize(CARD_PAD_RIGHT)) * screenScale
	local top = (UIParent:GetTop() + position.y - Pixel.PixelSize(CARD_PAD_Y)) * screenScale
	local offsetX = (right - parentRight * parentScale) / trackerScale
	local offsetY = (top - parentTop * parentScale) / trackerScale
	trackerFrame:ClearAllPointsBase()
	trackerFrame:SetPointBase('TOPRIGHT', parent, 'TOPRIGHT', offsetX, offsetY)
	Placement.moved = true
end

function Placement.Restore()
	local home = Placement.home
	if not home.point then return end
	local trackerFrame = ObjectiveTrackerFrame
	local scale = trackerFrame:GetScale()
	trackerFrame:ClearAllPointsBase()
	trackerFrame:SetPointBase(home.point, home.relativeTo, home.relativePoint, home.x / scale, home.y / scale)
	Placement.moved = nil
end

function Placement.Apply()
	local position = Placement.Position()
	if trackerStashScale or Placement.editing then return end
	if not position and not Placement.moved then return end
	if not ObjectiveTrackerFrame:CanChangeProtectedState() then
		BUI.Events:AfterCombat(Placement.Apply, 'Skinning.TrackerPlacement')
		return
	end
	if position then
		Placement.MoveTo(position)
	else
		Placement.Restore()
	end
end

function Placement.DragStep(handle)
	local position = Placement.Position()
	if not position or not ObjectiveTrackerFrame:CanChangeProtectedState() then
		Placement.StopDrag(handle)
		return
	end
	local scale = UIParent:GetEffectiveScale()
	local cursorX, cursorY = GetCursorPosition()
	position.x = handle.startX + (cursorX - handle.cursorX) / scale
	position.y = handle.startY + (cursorY - handle.cursorY) / scale
	Placement.MoveTo(position)
end

function Placement.SaveSpot()
	if not Enabled() or trackerStashScale then return nil end
	local right, top, width = Skin.Tracker.CardBounds()
	if not right then return nil end
	local settings = GetSettings()
	local position = settings.listPosition or { width = width }
	position.x, position.y = right - UIParent:GetRight(), top - UIParent:GetTop()
	settings.listPosition = position
	settings.sharedSpot = true
	return position
end

function Placement.StartDrag(handle)
	if InCombatLockdown() then return end
	local position = Placement.Position() or Placement.SaveSpot()
	if not position then return end
	handle.cursorX, handle.cursorY = GetCursorPosition()
	handle.startX, handle.startY = position.x, position.y
	handle:SetScript('OnUpdate', Placement.DragStep)
end

function Placement.StopDrag(handle)
	handle:SetScript('OnUpdate', nil)
	local list = Skin.TrackerList
	if ListChosen() and list and list.panel then list.Place() end
end

function Placement.OnEditModeDrag(trackerFrame)
	if trackerStashScale or not trackerFrame.isDragging then return end
	Placement.editing = true
end

function Placement.OnEditModeDrop()
	if not Placement.editing then return end
	Placement.editing = nil
	Placement.SaveSpot()
	Placement.Apply()
end

function Placement.OnEditModeReset()
	if trackerStashScale then return end
	GetSettings().listPosition = nil
	Placement.Apply()
end

function Placement.DragHandle(header)
	local handle = CreateFrame('Frame', nil, header)
	handle:SetAllPoints()
	handle:SetFrameLevel(header:GetFrameLevel())
	handle:EnableMouse(true)
	handle:RegisterForDrag('LeftButton')
	handle:SetScript('OnDragStart', Placement.StartDrag)
	handle:SetScript('OnDragStop', Placement.StopDrag)
end

function Placement.OnBlizzardPoint(trackerFrame)
	local point, relativeTo, relativePoint, offsetX, offsetY = trackerFrame:GetPoint(1)
	if not IsFiniteNumber(offsetX) or not IsFiniteNumber(offsetY) then return end
	local scale = trackerFrame:GetScale()
	local home = Placement.home
	home.point, home.relativeTo, home.relativePoint = point, relativeTo, relativePoint
	home.x, home.y = offsetX * scale, offsetY * scale
	Placement.moved = nil
	Placement.Apply()
end

local function StashTracker(stashed)
	if stashed == (trackerStashScale ~= nil) then return end
	local trackerFrame = ObjectiveTrackerFrame
	if stashed then
		trackerStashScale = trackerFrame:GetScale()
		trackerFrame:SetScaleBase(TRACKER_STASH_SCALE)
		SetOwnTrackerAlpha(0)
	else
		trackerFrame:SetScaleBase(trackerStashScale)
		Placement.moved = true
		SetOwnTrackerAlpha((trackerFadedOut or BUI.Visibility.InPetBattle()) and 0 or 1)
		trackerStashScale = nil
		LibWidget.RefreshHairlines()
		ReskinSkippedBlocks()
		Scenario.FitStageText(ScenarioObjectiveTracker.StageBlock.Stage)
	end
	SyncTrackerCardShown()
	TrackerClamp()
end

local function ApplyTrackerHidden()
	if InCombatLockdown() then
		PlaceTopStrip()
		BUI.Events:AfterCombat(ApplyTrackerHidden, 'Skinning.TrackerHidden')
		return
	end
	local hidden = GetSettings().trackerHidden == true
	local listUp = ListPanel() ~= nil
	local docked = trackerCard ~= nil and Enabled() and listUp and not hidden and C_Scenario.IsInScenario()
	StashTracker(Enabled() and (hidden or (listUp and not docked)))
	Dock.Set(docked)
	Placement.Apply()
	PlaceTopStrip()
end

local function FadeTrackerForPetBattle(active)
	if trackerStashScale or not Enabled() then return end
	ObjectiveTrackerFrame:SetAlpha(active and 0 or 1)
end

BUI.Visibility.OnPetBattle('ObjectiveTracker', FadeTrackerForPetBattle)

local function OnTrackerAlpha(_, alpha)
	if writingTrackerAlpha or IsSecret(alpha) then return end
	local fadedOut = alpha == 0
	if trackerStashScale and not fadedOut then SetOwnTrackerAlpha(0) end
	if fadedOut == (trackerFadedOut or false) then return end
	trackerFadedOut = fadedOut or nil
	SyncTrackerCardShown()
	if not fadedOut and not trackerStashScale then ReskinSkippedBlocks() end
	if Skin.TrackerList then Skin.TrackerList.SetFaded(fadedOut) end
end

local function CreateTrackerCard(trackerFrame)
	trackerCard = CreateFrame('Frame', 'BUI_TrackerPanel', UIParent, 'BackdropTemplate')
	trackerCard:SetFrameStrata('LOW')
	trackerCard:SetFrameLevel(0)
	Pixel.SetTemplate(trackerCard, 0, 0, 0, 0, 0, 0, 0, 0, 1)
	trackerCard:Hide()
	trackerCard:HookScript('OnSizeChanged', TrackerClamp)

	local nineSlice = trackerFrame.NineSlice
	Hook(trackerFrame, 'SetCollapsed', UpdateCardAnchors)
	Hook(trackerFrame, 'SetAlpha', OnTrackerAlpha)
	Hook(trackerFrame, 'SetPoint', Placement.OnBlizzardPoint)
	Hook(trackerFrame, 'OnDragStart', Placement.OnEditModeDrag)
	Hook(trackerFrame, 'OnDragStop', Placement.OnEditModeDrop)
	Hook(trackerFrame, 'ResetToDefaultPosition', Placement.OnEditModeReset)
	Hook(nineSlice, 'SetPoint', UpdateCardAnchors)
	Hook(nineSlice, 'SetAlpha', function(self, alpha)
		if alpha ~= 0 then self:SetAlpha(0) end
	end)
	trackerFrame:HookScript('OnShow', SyncTrackerCardShown)
	trackerFrame:HookScript('OnHide', SyncTrackerCardShown)
	trackerFrame.Header:HookScript('OnShow', Guard(function(header)
		if GetSettings().showHeaderRow == false then header:Hide() end
	end))
end

Skin.PlaceTrackerStrip = PlaceTopStrip

function Skin.AttachTrackerStrip(frame)
	topStrip = frame
	Pixel.SetTemplate(frame, 0, 0, 0, 0, 0, 0, 0, 0, 1)
	PlaceTopStrip()
	return Pixel.PixelSize(CARD_PAD_LEFT) - Pixel.Scale(HEADER_TEXT_INSET) - Pixel.PixelSize(1)
end

local function TrackerColorRGB(key)
	local color = GetSettings().colors[key]
	return color[1], color[2], color[3], 1
end

local STYLE_COLOR_KEYS = {
	Header            = 'title',
	HeaderHighlight   = 'hover',
	Normal            = 'objective',
	NormalHighlight   = 'hover',
	Complete          = 'completed',
	CompleteHighlight = 'completed',
	TimeLeft          = 'timeLeft',
	TimeLeftHighlight = 'hover',
}

local function StyleColorKey(style)
	if not styleColorKeys then
		styleColorKeys = {}
		for name, key in pairs(STYLE_COLOR_KEYS) do
			local blizzardStyle = OBJECTIVE_TRACKER_COLOR[name]
			if blizzardStyle then styleColorKeys[blizzardStyle] = key end
		end
	end
	return styleColorKeys[style]
end

local function PaintFromStyle(fontString, style)
	local key = style and StyleColorKey(style)
	if key then fontString:SetTextColor(TrackerColorRGB(key)) end
end

local function IsReadyBlock(block)
	local questID = block.poiQuestID
	return questID and readyQuestIDs[questID] == true
end

function LineCounts.Split(text)
	if type(text) ~= 'string' or IsSecret(text) then return nil end
	local count, rest = text:match('^(%d+/%d+)%s+(.+)$')
	if count then return count, rest end
	return text:match('^(%d+%%)%s+(.+)$')
end

function LineCounts.Paint(count, colorStyle)
	local key = colorStyle and StyleColorKey(colorStyle)
	if key ~= 'completed' then
		count:SetTextColor(Painter.Color('skinLabel'))
	elseif GetSettings().customColors == false then
		count:SetTextColor(colorStyle.r, colorStyle.g, colorStyle.b)
	else
		count:SetTextColor(TrackerColorRGB('completed'))
	end
end

function LineCounts.Ensure(line)
	local count = line.__buiCount
	if count then return count end
	count = line:CreateFontString(nil, 'ARTWORK')
	count:SetJustifyH('RIGHT')
	count:SetPoint('TOPRIGHT', line, 'TOPRIGHT', 0, 0)
	Pixel.NeverSlug(count)
	ApplySkinFont(count, 'line')
	line.__buiCount = count
	return count
end

function LineCounts.Clear(line)
	line.__buiCountRest = nil
	local count = line.__buiCount
	if not count then return end
	count:Hide()
	line.Text:SetPoint('RIGHT', line, 'RIGHT', 0, 0)
	LineCounts.lines[line] = nil
end

function LineCounts.Apply(line, text, colorStyle)
	local countText, rest = LineCounts.Split(text)
	if not countText then
		LineCounts.Clear(line)
		return
	end

	local fontString = line.Text
	local heightBefore = fontString:GetHeight()
	local count = LineCounts.Ensure(line)
	count:SetText(countText)
	LineCounts.Paint(count, colorStyle)
	count:Show()
	fontString:SetPoint('RIGHT', count, 'LEFT', -Pixel.Scale(COUNT_GAP), 0)
	SetRawText(fontString, rest)

	if fontString:GetHeight() > heightBefore + 0.5 then
		SetRawText(fontString, text)
		LineCounts.Clear(line)
		return
	end

	LineCounts.lines[line] = text
	line.__buiCountRest = rest
end

function LineCounts.Sync(line)
	local text = line.Text:GetText()
	if text == nil or IsSecret(text) or text == line.__buiCountRest then return end
	LineCounts.Apply(line, text, line.Text.colorStyle)
end

function LineCounts.AlignUnderTitle(line)
	if not line.Dash or line.Icon or LineCounts.aligned[line] then return end
	LineCounts.aligned[line] = true
	line.Text:SetPoint('LEFT', line, 'LEFT', 0, 0)
end

function LineCounts.RestoreAll()
	for line, fullText in pairs(LineCounts.lines) do
		SetRawText(line.Text, fullText)
		LineCounts.Clear(line)
	end
	for line in pairs(LineCounts.aligned) do
		line.Text:SetPoint('LEFT', line.Dash, 'RIGHT', 0, 0)
		LineCounts.aligned[line] = nil
	end
end

local function OnSetStringText(block, fontString, text, _, colorStyle, useHighlight)
	if TrackerOffScreen() then return end
	if fontString ~= block.HeaderText then
		local line = fontString:GetParent()
		if line and line.Text == fontString then LineCounts.Apply(line, text, colorStyle) end
	end
	if GetSettings().customColors == false then return end
	if fontString == block.HeaderText and IsReadyBlock(block) then
		fontString:SetTextColor(TrackerColorRGB(useHighlight and 'hover' or 'ready'))
		return
	end
	local effective = colorStyle or OBJECTIVE_TRACKER_COLOR.Normal
	if useHighlight and effective.reverse then effective = effective.reverse end
	PaintFromStyle(fontString, effective)
end

local function OnUpdateHighlight(block)
	if TrackerOffScreen() then return end
	if GetSettings().customColors == false then return end
	local headerText = block.HeaderText
	if headerText then
		local key = IsReadyBlock(block) and 'ready' or 'title'
		headerText:SetTextColor(TrackerColorRGB(block.isHighlighted and 'hover' or key))
	end
	if block.usedLines then
		for _, line in pairs(block.usedLines) do PaintFromStyle(line.Text, line.Text.colorStyle) end
	end
end

local function EachTracker(callback)
	for _, trackerName in ipairs(TRACKER_NAMES) do callback(_G[trackerName]) end
end

local function ForEachTrackedBlock(callback)
	EachTracker(function(tracker)
		for _, blocks in pairs(tracker.usedBlocks) do
			for _, block in pairs(blocks) do callback(block) end
		end
	end)
end

local function RepaintSkinColors()
	ForEachTrackedBlock(OnUpdateHighlight)
end

local function RepaintBlizzardColors()
	ForEachTrackedBlock(function(block)
		local headerText = block.HeaderText
		local headerStyle = headerText and headerText.colorStyle
		if headerStyle then headerText:SetTextColor(headerStyle.r, headerStyle.g, headerStyle.b) end
		if block.usedLines then
			for _, line in pairs(block.usedLines) do
				local style = line.Text.colorStyle
				if style then line.Text:SetTextColor(style.r, style.g, style.b) end
			end
		end
	end)
end

local function ApplyTrackerColors()
	if GetSettings().customColors == false then
		RepaintBlizzardColors()
	else
		RepaintSkinColors()
	end
	RepaintQuestList()
end

local function CropIcon(icon)
	if icon:GetAtlas() then return end
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

local function PaintItemBorder(button)
	local red, green, blue = Painter.Color('skinBorder')
	Pixel.ApplyBorder(button, 1, red, green, blue, 1)
end

local function SquareItemButton(button, icon, highlight)
	CropIcon(icon)
	highlight:SetColorTexture(1, 1, 1, 0.22)
	Painter.Custom(button, PaintItemBorder)
end

function QuestItem.UpdateCooldown()
	local button = QuestItem.button
	if not button or not button.questLogIndex or not button:IsShown() then return end
	local start, duration, enable = GetQuestLogSpecialItemCooldown(button.questLogIndex)
	if start then CooldownFrame_Set(button.cooldown, start, duration, enable) end
end

function QuestItem.OnEnter(self)
	if not self.questLogIndex then return end
	GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
	GameTooltip:SetQuestLogSpecialItem(self.questLogIndex)
	local red, green, blue = Painter.Color('skinLabel')
	GameTooltip:AddLine('Ctrl+drag to move', red, green, blue)
	GameTooltip:Show()
end

function QuestItem.OnDragStart(self)
	if IsControlKeyDown() and not InCombatLockdown() then self:StartMoving() end
end

function QuestItem.OnDragStop(self)
	self:StopMovingOrSizing()
	Skin.SavePosition(self, QuestItem.POSITION_KEY)
end

function QuestItem.Ensure()
	if QuestItem.button then return end
	local button = CreateFrame('Button', 'BUI_TrackerQuestItemButton', UIParent, 'SecureActionButtonTemplate')
	button:SetAttribute('type', 'item')
	button:RegisterForClicks('AnyUp', 'AnyDown')
	button:RegisterForDrag('LeftButton')
	button:SetMovable(true)
	button:SetClampedToScreen(true)

	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetAllPoints(button)
	button.icon = icon

	local cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
	cooldown:SetAllPoints(button)
	button.cooldown = cooldown

	local hotkey = button:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(hotkey, BAR_LABEL_SIZE, FONT, 'OUTLINE')
	hotkey:SetPoint('TOPRIGHT', button, 'TOPRIGHT', -Pixel.Scale(2), -Pixel.Scale(3))
	button.hotkey = hotkey

	local count = button:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(count, BAR_LABEL_SIZE, FONT, 'OUTLINE')
	count:SetPoint('BOTTOMRIGHT', button, 'BOTTOMRIGHT', -Pixel.Scale(2), Pixel.Scale(3))
	button.count = count

	local highlight = button:CreateTexture(nil, 'HIGHLIGHT')
	highlight:SetAllPoints(button)
	SquareItemButton(button, icon, highlight)

	button:SetScript('OnEnter', QuestItem.OnEnter)
	button:SetScript('OnLeave', GameTooltip_Hide)
	button:SetScript('OnDragStart', QuestItem.OnDragStart)
	button:SetScript('OnDragStop', QuestItem.OnDragStop)
	QuestItem.button = button
end

function QuestItem.Place(visible)
	local button = QuestItem.button
	if button.placedVisible == visible then return end
	button.placedVisible = visible
	button:ClearAllPoints()
	if not visible then
		button:SetSize(1, 1)
		button:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', -50, -50)
		button:SetAlpha(0)
		button:EnableMouse(false)
		return
	end
	button:SetSize(Pixel.Scale(QuestItem.SIZE), Pixel.Scale(QuestItem.SIZE))
	if not Skin.RestorePosition(button, QuestItem.POSITION_KEY) then
		button:SetPoint('CENTER', UIParent, 'CENTER', 0, -200)
	end
	button:SetAlpha(1)
	button:EnableMouse(true)
end

function QuestItem.FindClosest()
	local bestLink, bestLogIndex
	local bestDistance = math.huge
	for watchIndex = 1, C_QuestLog.GetNumQuestWatches() do
		local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(watchIndex)
		local logIndex = questID and C_QuestLog.GetLogIndexForQuestID(questID)
		if logIndex then
			local link, _, _, showWhenComplete = GetQuestLogSpecialItemInfo(logIndex)
			if link and (showWhenComplete or not C_QuestLog.IsComplete(questID)) then
				local distanceSq = C_QuestLog.GetDistanceSqToQuest(questID)
				if type(distanceSq) ~= 'number' then distanceSq = math.huge - 1 end
				if distanceSq < bestDistance then
					bestDistance = distanceSq
					bestLink = link
					bestLogIndex = logIndex
				end
			end
		end
	end
	return bestLink, bestLogIndex
end

function QuestItem.Update()
	local settings = GetSettings()
	local key = settings.questItemKey
	local wantBinding = Enabled() and key and key ~= 'NONE'
	local wantButton = Enabled() and settings.showQuestItemButton == true
	if not QuestItem.button and not wantBinding and not wantButton then return end
	if InCombatLockdown() then
		BUI.Events:AfterCombat(QuestItem.Update, 'Skinning.TrackerItemKey')
		return
	end
	QuestItem.Ensure()
	local button = QuestItem.button
	ClearOverrideBindings(button)
	local link, logIndex
	if wantBinding or wantButton then link, logIndex = QuestItem.FindClosest() end
	button:SetAttribute('item', link)
	button.questLogIndex = logIndex
	QuestItem.Place(wantButton)
	button:SetShown(not wantButton or link ~= nil)
	if link and wantBinding then
		SetOverrideBindingClick(button, true, key, 'BUI_TrackerQuestItemButton')
	end
	if not link then return end
	local _, texture, charges = GetQuestLogSpecialItemInfo(logIndex)
	button.icon:SetTexture(texture)
	button.count:SetText(charges and charges > 1 and charges or '')
	button.hotkey:SetText(wantBinding and BUI.Keybinds.Format(key) or '')
	QuestItem.UpdateCooldown()
end

local function PressedKey(key)
	return (IsAltKeyDown() and 'ALT-' or '') .. (IsControlKeyDown() and 'CTRL-' or '') .. (IsShiftKeyDown() and 'SHIFT-' or '') .. key
end

function QuestItem.KeyTool(ui)
	return { kind = 'custom', build = function(row)
		local settings = GetSettings()
		local holder = CreateFrame('Frame', nil, row)
		local listening = false
		local button
		local function Label()
			if listening then return 'Press a key' end
			local key = settings.questItemKey
			if not key or key == 'NONE' then return 'Set key' end
			return BUI.Keybinds.Format(key)
		end
		local function Listen(on)
			listening = on
			holder:EnableKeyboard(on)
			button:SetText(Label())
		end
		button = ui.Button(holder, Label(), 'secondary', function()
			if InCombatLockdown() then return end
			Listen(not listening)
		end)
		button:SetPoint('RIGHT')
		button:HookScript('OnEnter', function(self) LibWidget.ShowTip(self, 'Click, then press a key. Escape clears it.') end)
		button:HookScript('OnLeave', LibWidget.HideTip)
		holder:SetSize(KEY_TOOL_WIDTH, button:GetHeight())
		holder:SetScript('OnKeyDown', function(_, key)
			if MODIFIER_KEYS[key] then return end
			settings.questItemKey = key == 'ESCAPE' and 'NONE' or PressedKey(key)
			Listen(false)
			QuestItem.Update()
		end)
		holder:SetScript('OnHide', function()
			if listening then Listen(false) end
		end)
		return holder
	end }
end

function QuestInfo.AddWowheadButton(rootDescription, kind, id)
	if not id then return end
	rootDescription:CreateButton('Copy Wowhead Link', function()
		BUI.Modals.Input({
			title = 'Wowhead Link',
			message = 'Press Ctrl+C to copy.',
			defaultText = QuestInfo.WOWHEAD_URL:format(kind, id),
			confirmText = 'Done',
		})
	end)
end

function QuestInfo.FindWaypoint(questID)
	local mapID, waypointX, waypointY = C_QuestLog.GetNextWaypoint(questID)
	if mapID then return mapID, waypointX, waypointY end
	local uiMapID = GetQuestUiMapID(questID)
	if not uiMapID or uiMapID == 0 then uiMapID = C_Map.GetBestMapForUnit('player') end
	if not uiMapID or uiMapID == 0 then return end
	waypointX, waypointY = C_QuestLog.GetNextWaypointForMap(questID, uiMapID)
	if waypointX then return uiMapID, waypointX, waypointY end
	for _, questPOI in ipairs(C_QuestLog.GetQuestsOnMap(uiMapID) or {}) do
		if questPOI.questID == questID and questPOI.x and questPOI.y then return uiMapID, questPOI.x, questPOI.y end
	end
	local taskX, taskY = C_TaskQuest.GetQuestLocation(questID, uiMapID)
	if taskX and taskY then return uiMapID, taskX, taskY end
end

function QuestInfo.AddTomTomButton(rootDescription)
	local TomTom = _G.TomTom
	local questID = pendingMenuQuestID
	if not TomTom or not TomTom.AddWaypoint or not questID then return end
	rootDescription:CreateButton('TomTom Waypoint', function()
		local mapID, waypointX, waypointY = QuestInfo.FindWaypoint(questID)
		if not mapID then
			BUI.Print('No map location available for that quest.')
			return
		end
		local title = C_QuestLog.GetTitleForQuestID(questID) or ('Quest ' .. questID)
		TomTom:AddWaypoint(mapID, waypointX, waypointY, { title = title, persistent = false, minimap = true, world = true })
	end)
end

local function InstallMenuHook()
	Menu.ModifyMenu('MENU_QUEST_OBJECTIVE_TRACKER', Guard(function(_, rootDescription)
		QuestInfo.AddTomTomButton(rootDescription)
		QuestInfo.AddWowheadButton(rootDescription, 'quest', pendingMenuQuestID)
	end))
	Menu.ModifyMenu('MENU_BONUS_OBJECTIVE_TRACKER', Guard(function(_, rootDescription, block)
		QuestInfo.AddWowheadButton(rootDescription, 'quest', block and block.id)
	end))
	Menu.ModifyMenu('MENU_ACHIEVEMENT_TRACKER', Guard(function(_, rootDescription, block)
		QuestInfo.AddWowheadButton(rootDescription, 'achievement', block and block.id)
	end))
end

local function SingleLineTitlesEnabled()
	return GetSettings().singleLineTitles == true
end

local function ApplyWrap(fontStrings, wrap)
	for fontString in pairs(fontStrings) do
		fontString.__buiWordWrap = wrap
		fontString:SetWordWrap(wrap)
	end
end

function wrapAdjustedText.Set(fontString, wrap)
	if fontString.__buiWordWrap == wrap then return end
	fontString.__buiWordWrap = wrap
	fontString:SetWordWrap(wrap)
end

function wrapAdjustedText.BeforeTitle(block)
	local headerText = block.HeaderText
	if not headerText or not wrapAdjustedText.titles[headerText] then return end
	ApplySkinFont(headerText, 'title')
	wrapAdjustedText.Set(headerText, not SingleLineTitlesEnabled())
end

function wrapAdjustedText.BeforeLine(block, objectiveKey)
	local line = block.usedLines[objectiveKey]
	local text = line and line.Text
	if not text or not wrapAdjustedText.objectives[text] then return end
	ApplySkinFont(text, 'line')
	wrapAdjustedText.Set(text, GetSettings().singleLineObjectives ~= true)
end

local function ApplyTitleWrap()
	local enabled = Enabled()
	if not enabled or SingleLineTitlesEnabled() then ApplyWrap(wrapAdjustedText.titles, not enabled) end
	if not enabled or GetSettings().singleLineObjectives == true then ApplyWrap(wrapAdjustedText.objectives, not enabled) end
	RefreshQuestList()
end

local function TruncateTipText(text)
	if #text > TIP_TEXT_MAX_LENGTH then return text:sub(1, TIP_TEXT_MAX_LENGTH) .. '...' end
	return text
end

local function GetQuestClassificationLabel(questID)
	if not questClassificationLabels then
		local labelByMemberName = {
			Normal = { 'Standard', 'e8e8f0' },
			Questline = { 'Questline', '4fd0c0' },
			Campaign = { 'Campaign', 'ffd140' },
			Calling = { 'Calling', 'ffd140' },
			Important = { 'Important', 'ff6060' },
			Legendary = { 'Legendary', 'ff9b33' },
			Meta = { 'Meta', 'c07fff' },
			Recurring = { 'Recurring', '5fb0ff' },
			WorldQuest = { 'World Quest', '5fb0ff' },
			BonusObjective = { 'Bonus Objective', '5fb0ff' },
			Threat = { 'Threat', 'ff6060' },
		}
		questClassificationLabels = {}
		for memberName, entry in pairs(labelByMemberName) do
			local value = Enum.QuestClassification[memberName]
			if value then questClassificationLabels[value] = entry end
		end
	end
	local classification = C_QuestInfoSystem.GetQuestClassification(questID)
	local entry = classification and questClassificationLabels[classification]
	if not entry then return nil end
	return entry[1], entry[2]
end

function QuestInfo.RewardRow(texture, name, amount, quality)
	local red, green, blue = C_Item.GetItemQualityColor(quality or 1)
	return {
		left = ('|T%s:14:14:0:0:64:64:5:59:5:59|t %s'):format(texture, name),
		right = amount and amount > 1 and BreakUpLargeNumbers(amount) or nil,
		leftColor = { red, green, blue },
	}
end

function QuestInfo.AddRewardRows(rows, questID)
	local rewardRows = {}
	local _, baseXP = GetQuestLogRewardXP(questID)
	if baseXP and baseXP > 0 then
		rewardRows[#rewardRows + 1] = { left = BreakUpLargeNumbers(baseXP) .. ' XP' }
	end
	local money = GetQuestLogRewardMoney(questID)
	if money and money > 0 then
		rewardRows[#rewardRows + 1] = { left = GetMoneyString(money, true) }
	end
	for rewardIndex = 1, GetNumQuestLogRewards(questID) do
		local name, texture, amount, quality = GetQuestLogRewardInfo(rewardIndex, questID)
		if name then rewardRows[#rewardRows + 1] = QuestInfo.RewardRow(texture, name, amount, quality) end
	end
	for _, currency in ipairs(C_QuestLog.GetQuestRewardCurrencies(questID)) do
		local currencyInfo = C_CurrencyInfo.GetCurrencyInfo(currency.currencyID)
		rewardRows[#rewardRows + 1] = QuestInfo.RewardRow(currency.texture, currency.name, currency.totalRewardAmount, currencyInfo and currencyInfo.quality)
	end
	local choiceCount = GetNumQuestLogChoices(questID)
	if choiceCount > 0 then
		rewardRows[#rewardRows + 1] = { left = 'Choose one:', leftColor = RoleColor('skinLabel') }
		for choiceIndex = 1, choiceCount do
			local name, texture, amount, quality = GetQuestLogChoiceInfo(choiceIndex, questID)
			if name then rewardRows[#rewardRows + 1] = QuestInfo.RewardRow(texture, name, amount, quality) end
		end
	end
	if #rewardRows == 0 then return end
	rows[#rows + 1] = { space = true }
	rows[#rows + 1] = { left = 'Rewards', leftColor = RoleColor('skinLabel') }
	for _, row in ipairs(rewardRows) do rows[#rows + 1] = row end
end

function QuestInfo.MetaLine(questID)
	local parts = {}
	local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
	local info = logIndex and C_QuestLog.GetInfo(logIndex)
	if info and info.level then parts[#parts + 1] = '|cffe8e8f0' .. info.level .. '|r' end
	local typeLabel, typeHex = GetQuestClassificationLabel(questID)
	if typeLabel then parts[#parts + 1] = '|cff' .. typeHex .. typeLabel .. '|r' end
	if info then
		if info.frequency == Enum.QuestFrequency.Daily then
			parts[#parts + 1] = '|cff5fb0ffDaily|r'
		elseif info.frequency == Enum.QuestFrequency.Weekly then
			parts[#parts + 1] = '|cff5fb0ffWeekly|r'
		end
		if info.suggestedGroup and info.suggestedGroup > 0 then parts[#parts + 1] = ('Group %d'):format(info.suggestedGroup) end
	end
	local uiMapID = GetQuestUiMapID(questID)
	local mapInfo = uiMapID and uiMapID ~= 0 and C_Map.GetMapInfo(uiMapID)
	if mapInfo and mapInfo.name then parts[#parts + 1] = '|cff7fb0ff' .. mapInfo.name .. '|r' end
	if #parts == 0 then return nil end
	return table.concat(parts, ' \194\183 ')
end

local function OnQuestBlockHeaderEnter(_, block, questID, isInGroup, edgeInset)
	if GetSettings().questTooltip == false or isInGroup or not block or not questID then return end
	local title = C_QuestLog.GetTitleForQuestID(questID)
	if not title then return end

	local rows = {}
	local meta = QuestInfo.MetaLine(questID)
	if meta then
		rows[#rows + 1] = { left = meta, right = tostring(questID), rightColor = RoleColor('skinLabel') }
		rows[#rows + 1] = { space = true }
	end
	local colors = GetSettings().colors
	for _, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do
		if objective.text and objective.text ~= '' then
			local objectiveText = TruncateTipText(objective.text)
			if not objective.finished then
				objectiveText = objectiveText:gsub('^(%d+/%d+)', '|cff' .. READY_COUNT_HEX .. '%1|r')
			end
			rows[#rows + 1] = { left = objectiveText, leftColor = objective.finished and colors.completed or colors.objective }
		end
	end
	if readyQuestIDs[questID] then
		rows[#rows + 1] = { left = '|A:UI-QuestIcon-TurnIn-Normal:14:14|a Ready to turn in', leftColor = colors.ready }
	end
	QuestInfo.AddRewardRows(rows, questID)
	if #rows == 0 then return end

	local anchorSide = block:GetCenter() < UIParent:GetWidth() / 2 and 'RIGHT' or 'LEFT'
	local cardPad = anchorSide == 'LEFT' and CARD_PAD_LEFT or CARD_PAD_RIGHT
	local inset = edgeInset or Pixel.PixelSize(cardPad)
	LibWidget.ShowTipRows(block, title, rows, { anchor = anchorSide, gap = inset + QuestInfo.TIP_GAP })
end

local function HideQuestTip()
	LibWidget.HideTip()
end

function QuestInfo.AnnounceObjectives(questID, previousFinished)
	local finished = {}
	for objectiveIndex, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do
		finished[objectiveIndex] = objective.finished
		if objective.finished and previousFinished and previousFinished[objectiveIndex] == false and objective.text and objective.text ~= '' then
			UIErrorsFrame:AddMessage('Objective complete: ' .. objective.text, TrackerColorRGB('completed'))
		end
	end
	return finished
end

function QuestInfo.AnnounceReady(questID)
	local title = C_QuestLog.GetTitleForQuestID(questID)
	if title then UIErrorsFrame:AddMessage(title .. ' complete', TrackerColorRGB('ready')) end
end

local function RefreshQuestCache()
	if not Enabled() then return end
	local announce = GetSettings().completionMessage == true
	local objectivesByQuest = announce and {} or nil
	local chime, readyChanged = false, false
	wipe(readyQuestIDs)
	wipe(nextReadyByQuest)
	for watchIndex = 1, C_QuestLog.GetNumQuestWatches() do
		local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(watchIndex)
		if questID then
			local ready = C_QuestLog.IsComplete(questID)
			if ready then
				readyQuestIDs[questID] = true
				if readyByQuest[questID] == false then
					chime = true
					if announce then QuestInfo.AnnounceReady(questID) end
				end
			elseif announce then
				objectivesByQuest[questID] = QuestInfo.AnnounceObjectives(questID, QuestInfo.previousObjectives[questID])
			end
			if readyByQuest[questID] ~= ready then readyChanged = true end
			nextReadyByQuest[questID] = ready
		end
	end
	readyByQuest, nextReadyByQuest = nextReadyByQuest, readyByQuest
	QuestInfo.previousObjectives = objectivesByQuest or NO_OBJECTIVES
	if readyChanged then RepaintSkinColors() end
	QuestItem.Update()
	if chime then BUI.PlaySoundByName(GetSettings().completionSound) end
end

local RefreshQuestCacheSoon = BUI.Dispatcher.New(RefreshQuestCache)

local flashQuestID

local function FlashProgressBlock()
	local questID = flashQuestID
	flashQuestID = nil
	if not questID or not Enabled() then return end
	local targetBlock
	ForEachTrackedBlock(function(block)
		if block.poiQuestID == questID then targetBlock = block end
	end)
	if not targetBlock or not targetBlock.usedLines then return end
	local red, green, blue = Painter.Color('skinTitle')
	for _, line in pairs(targetBlock.usedLines) do line.Text:SetTextColor(red, green, blue, 1) end
	C_Timer.After(FLASH_SECONDS, function()
		if Enabled() then OnUpdateHighlight(targetBlock) end
	end)
end

local FlashProgressSoon = BUI.Dispatcher.NewDelayed(FlashProgressBlock, 0.15)

local function OnQuestProgress(_, questID)
	if not questID then return end
	flashQuestID = questID
	FlashProgressSoon()
end

local function DashesVisible()
	return not Enabled()
end

local function QuestGlyphsWanted()
	return Enabled() and GetSettings().showQuestIcons ~= false
end

function QuestGlyphs.ClassificationName(questID)
	local names = QUEST_ICONS.names
	if not next(names) then
		for name in pairs(QUEST_ICONS.shapes) do
			local value = Enum.QuestClassification[name]
			if value then names[value] = name end
		end
	end
	return names[C_QuestInfoSystem.GetQuestClassification(questID)]
end

function QuestGlyphs.IconAtlases(questID, isComplete, followed)
	if C_QuestLog.IsWorldQuest(questID) then
		local tagInfo = C_QuestLog.GetQuestTagInfo(questID)
		if tagInfo then return nil, QuestUtil.GetWorldQuestAtlasInfo(questID, tagInfo, false) end
	end
	if C_QuestLog.IsQuestTask(questID) then
		return followed and QUEST_ICONS.bonusFollowedShape or QUEST_ICONS.bonusShape, QUEST_ICONS.bonusMark
	end

	local name = QuestGlyphs.ClassificationName(questID)
	local shape = name and QUEST_ICONS.shapes[name] or QUEST_ICONS.normalShape
	if followed then shape = shape .. QUEST_ICONS.followedSuffix end

	if isComplete then
		return shape, name and QUEST_ICONS.turnIn[name] or QUEST_ICONS.normalTurnIn
	end
	return shape, followed and QUEST_ICONS.inProgressFollowed or QUEST_ICONS.inProgress
end

function QuestGlyphs.ButtonScale(button)
	local artWidth = button.NormalTexture:GetWidth()
	if artWidth <= 0 then artWidth = POI_ART_SIZE end
	return Pixel.Scale(QUEST_ICON_SIZE) / artWidth
end

function QuestGlyphs.Kind(block)
	local tracker = block.parentModule
	local trackerName = tracker and tracker:GetName()
	if not trackerName then return nil end
	return GLYPH_KIND_BY_TRACKER[trackerName]
end

function QuestGlyphs.Ensure(block)
	local glyph = block.__buiGlyph
	if glyph then return glyph end
	local size = Pixel.Scale(GLYPH_ICON_SIZE)
	glyph = block:CreateTexture(nil, 'ARTWORK')
	glyph:SetSize(size, size)
	glyph:SetPoint('TOPRIGHT', block.HeaderText, 'TOPLEFT', -Pixel.Scale(GLYPH_TEXT_GAP), 0)
	block.__buiGlyph = glyph
	QuestGlyphs.glyphs[glyph] = true
	return glyph
end

function QuestGlyphs.Apply(block)
	if not block.HeaderText then return end
	local wanted = QuestGlyphsWanted()
	local kind = wanted and QuestGlyphs.Kind(block)
	local poiButton = block.poiButton
	if poiButton and hiddenPoiButtons[poiButton] and Enabled() then
		poiButton:SetAlpha(wanted and not kind and 1 or 0)
	end
	if not kind then
		if block.__buiGlyph then block.__buiGlyph:Hide() end
		return
	end

	local look = QUEST_GLYPHS[kind]
	local glyph = QuestGlyphs.Ensure(block)
	glyph:SetTexture(look.texture)
	glyph:SetVertexColor(look.color[1], look.color[2], look.color[3])
	glyph:Show()
end

function QuestGlyphs.Refresh()
	if not Enabled() then
		for glyph in pairs(QuestGlyphs.glyphs) do glyph:Hide() end
		return
	end
	ForEachTrackedBlock(QuestGlyphs.Apply)
end

function Sections.CountBlocks(tracker)
	local count = 0
	for _, blocks in pairs(tracker.usedBlocks) do
		for _ in pairs(blocks) do count = count + 1 end
	end
	return count
end

function Sections.PlaceCount(header)
	local count = Sections.counts[header]
	if not count then return end
	local text = header.Text
	count:ClearAllPoints()
	count:SetPoint('LEFT', text, 'LEFT', text:GetUnboundedStringWidth() + Pixel.Scale(COUNT_GAP), 0)
end

function Sections.PaintCount(count)
	local red, green, blue = Painter.Color('skinLabel')
	count:SetTextColor(red, green, blue, SECTION_COUNT_ALPHA)
end

function Sections.Update()
	if TrackerOffScreen() then return end
	local firstShown = true
	for _, tracker in ipairs(ObjectiveTrackerFrame.modules) do
		local header = tracker.Header
		local shown = tracker:GetContentsHeight() > 0
		local rule = header and header.__buiRule
		if rule then rule:SetShown(shown and not firstShown) end

		local count = header and Sections.counts[header]
		if count then
			local counted = not UNCOUNTED_TRACKERS[tracker:GetName()]
			local blockCount = counted and Sections.CountBlocks(tracker) or 0
			count:SetText(blockCount > 0 and blockCount or '')
			Sections.PlaceCount(header)
		end

		if shown then firstShown = false end
	end
end

local function ApplyDashAlpha()
	local alpha = DashesVisible() and 1 or 0
	for dash in pairs(dashFontStrings) do dash:SetAlpha(alpha) end
end

local function ApplyPoiButton(button)
	local skinned = Enabled()
	button:SetAlpha(skinned and 0 or 1)
	button:EnableMouse(not skinned or QuestGlyphsWanted())
end

local function ApplyPoiVisibility()
	for button in pairs(hiddenPoiButtons) do ApplyPoiButton(button) end
	QuestGlyphs.Refresh()
	RefreshQuestList()
end

local function DecorateHeader(trackerFrame)
	SetRawText(trackerFrame.Header.Text, Enabled() and HEADER_TITLE or trackerFrame.headerText)
end

local function ApplyHeaderRowVisibility()
	local trackerFrame = ObjectiveTrackerFrame
	trackerFrame.Header:SetShown(not Enabled() or GetSettings().showHeaderRow ~= false)
	DecorateHeader(trackerFrame)
	RefreshQuestList()
end

local function Track(element)
	addedElements[#addedElements + 1] = element
	return element
end

local function ReassertHidden(texture)
	if texture.__buiReasserting or not texture.__buiHidden then return end
	texture.__buiReasserting = true
	texture:SetTexture(nil)
	texture:SetAlpha(0)
	texture.__buiReasserting = nil
end

local function HideBlizzardTexture(texture)
	if not texture or texture.__buiHidden then return end
	texture.__buiHidden = true
	texture.__buiOldAlpha = texture:GetAlpha()
	texture.__buiOldAtlas = texture:GetAtlas()
	if not texture.__buiOldAtlas then texture.__buiOldTexture = texture:GetTexture() end
	hiddenTextures[#hiddenTextures + 1] = texture
	ReassertHidden(texture)
	Hook(texture, 'SetAtlas', ReassertHidden)
	Hook(texture, 'SetTexture', ReassertHidden)
end

local function HideFrameTextures(frame)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType('Texture') then HideBlizzardTexture(region) end
	end
end

local function SetCollapsedGlyph(header, collapsed)
	header.MinimizeButton.__buiChevron:SetRotation(collapsed and 0 or math.pi)
end

local function SkinMinimizeButton(header)
	local button = header.MinimizeButton
	HideBlizzardTexture(button:GetNormalTexture())
	HideBlizzardTexture(button:GetPushedTexture())
	HideBlizzardTexture(button:GetDisabledTexture())
	HideBlizzardTexture(button:GetHighlightTexture())
	HideFrameTextures(button)
	button:SetSize(Pixel.PixelSize(MINIMIZE_SIZE), Pixel.PixelSize(MINIMIZE_SIZE))

	local chevron = Track(button:CreateTexture(nil, 'OVERLAY'))
	chevron:SetTexture(BUILib.GetLibMedia('dropdown'))
	chevron:SetPoint('CENTER', 0, 0)
	chevron:SetSize(Pixel.Scale(GLYPH_SIZE), Pixel.Scale(GLYPH_SIZE))
	button.__buiChevron = chevron
	chevrons[chevron] = true
	PaintGlyph(chevron, false)

	button:HookScript('OnEnter', function()
		if Enabled() then PaintGlyph(chevron, true) end
	end)
	button:HookScript('OnLeave', function()
		PaintGlyph(chevron, false)
	end)

	SetCollapsedGlyph(header, header.isCollapsed)
	Hook(header, 'SetCollapsed', SetCollapsedGlyph)
end

local function OnSetHeader(module)
	local header = module.Header
	if header and header.__buiSkinned then Sections.PlaceCount(header) end
end

local function AddSectionParts(header, inset)
	local rule = Track(header:CreateTexture(nil, 'ARTWORK'))
	rule:SetHeight(Pixel.PixelSize(1))
	rule:SetPoint('TOPLEFT', header, 'TOPLEFT', inset, 0)
	rule:SetPoint('TOPRIGHT', header, 'TOPRIGHT', 0, 0)
	header.__buiRule = rule
	rules[rule] = true
	PaintRule(rule)

	local count = Track(header:CreateFontString(nil, 'ARTWORK'))
	ApplySkinFont(count, 'line')
	count:SetJustifyH('LEFT')
	Sections.PaintCount(count)
	Sections.counts[header] = count
end

local function SkinHeader(header, isContainer)
	if header.__buiSkinned then return end
	header.__buiSkinned = true

	local text = header.Text
	restoreHeaders[header] = { text:GetTextColor() }
	HideFrameTextures(header)
	HideBlizzardTexture(header.Background)

	local inset = -Pixel.Scale(HEADER_TEXT_INSET)
	text:ClearAllPoints()
	text:SetPoint('LEFT', header, 'LEFT', inset, 0)

	if isContainer then
		headerRoles[text] = 'skinTitle'
		ApplySkinFont(text, 'header')
		if Skin.TrackerList then
			text:SetWidth(0)
			trackerCog = Skin.TrackerList.NewCog(header, text)
			PlaceTopStrip()
		end
		Placement.DragHandle(header)
	else
		AddSectionParts(header, inset)
		headerRoles[text] = 'skinLabel'
		moduleHeaders[header] = true
		ApplySkinFont(text, 'line')
		Sections.PlaceCount(header)
	end
	text:SetTextColor(Painter.Color(headerRoles[text]))
	SkinMinimizeButton(header)
end

local function CardBackdrop(frame)
	return LibSkin.ChildBackdrop(frame, { bg = Skin.PALETTE.card, border = Skin.PALETTE.edge })
end

local function PaintBar(bar)
	bar:SetStatusBarColor(Painter.Color('skinLabel'))
end

local function PaintProgressBar(bar)
	bar:SetStatusBarColor(Painter.Color('accent'))
end

local function ProgressTrack(bar)
	local track = bar:CreateTexture(nil, 'BACKGROUND', nil, -8)
	track:SetAllPoints(bar)
	Painter.Fill(track, 'skinBorder')
	return track
end

function Sections.ThinBar(bar)
	if not Sections.thinBars[bar] then Sections.thinBars[bar] = bar:GetHeight() end
	bar:SetHeight(Pixel.Scale(PROGRESS_BAR_HEIGHT))

	local label = bar.Label
	if not label then return end
	ApplySkinFont(label, 'line')
	label:ClearAllPoints()
	label:SetPoint('BOTTOMRIGHT', bar, 'TOPRIGHT', 0, Pixel.Scale(PROGRESS_LABEL_GAP))
	label:SetJustifyH('RIGHT')
	label:SetTextColor(Painter.Color('skinLabel'))
end

function Sections.RestoreBars()
	for bar, height in pairs(Sections.thinBars) do
		bar:SetHeight(height)
		local label = bar.Label
		if label then
			label:ClearAllPoints()
			label:SetPoint('CENTER', bar, 'CENTER', 0, -1)
			label:SetJustifyH('LEFT')
			label:SetTextColor(1, 1, 1)
		end
	end
end

local function SkinBar(bar, thin)
	if not bar or bar.__buiSkinned then return end
	bar.__buiSkinned = true

	LibSkin.StripTextures(bar)
	bar:SetStatusBarTexture(FLAT_TEXTURE)
	Painter.Custom(bar, thin and PaintProgressBar or PaintBar)
	local backdrop = thin and ProgressTrack(bar) or CardBackdrop(bar)
	skinnedBars[bar] = backdrop
	bar:HookScript('OnShow', function(self)
		backdrop:SetShown(Enabled() and self:IsShown())
	end)
	backdrop:SetShown(Enabled() and bar:IsShown())

	local label = bar.Label
	if thin then
		Sections.ThinBar(bar)
	elseif label then
		Pixel.ApplyFont(label, BAR_LABEL_SIZE, FONT, 'OUTLINE')
		label:ClearAllPoints()
		label:SetPoint('CENTER', bar, 'CENTER', 0, 0)
	end

	local icon = bar.Icon
	if icon then
		icon:SetMask('')
		CropIcon(icon)
		icon:SetSize(Pixel.Scale(BAR_ICON_SIZE), Pixel.Scale(BAR_ICON_SIZE))
		icon:ClearAllPoints()
		icon:SetPoint('LEFT', bar, 'RIGHT', Pixel.Scale(6), 0)
	end
end

local function SkinStageBlock()
	local stageBlock = ScenarioObjectiveTracker.StageBlock
	if stageBlock.__buiSkinned then return end
	stageBlock.__buiSkinned = true

	HideBlizzardTexture(stageBlock.NormalBG)
	HideBlizzardTexture(stageBlock.ThemeOverlay)
	HideBlizzardTexture(stageBlock.FinalBG)
	HideBlizzardTexture(stageBlock.GlowTexture)

	skinnedBars[stageBlock] = CardBackdrop(stageBlock)
	stageBlock:HookScript('OnShow', Scenario.SyncStageBackdrop)
	stageBlock:HookScript('OnHide', Scenario.SyncStageBackdrop)
	Hook(stageBlock, 'UpdateWidgetRegistration', Scenario.SyncStageBackdrop)
	Hook(stageBlock, 'SetupStageTransition', Scenario.SyncStageBackdrop)
	Scenario.SyncStageBackdrop(stageBlock)

	ApplySkinFont(stageBlock.Stage, 'header')
	ApplySkinFont(stageBlock.Name, 'title')
	ApplySkinFont(stageBlock.CompleteLabel, 'header')
	stageBlock.Stage:SetTextColor(TrackerColorRGB('title'))
	stageBlock.Name:SetTextColor(TrackerColorRGB('title'))
	Hook(stageBlock.Stage, 'ScaleTextToFit', Scenario.FitStageText)
	Scenario.FitStageText(stageBlock.Stage)
end

local function IsItemButton(region)
	return region.SetUp == QuestObjectiveItemButtonMixin.SetUp
end

local function SkinItemButton(button)
	if button.__buiSkinned then return end
	button.__buiSkinned = true

	HideBlizzardTexture(button:GetNormalTexture())
	HideBlizzardTexture(button:GetPushedTexture())

	local icon = button.icon
	icon:ClearAllPoints()
	icon:SetAllPoints(button)
	SquareItemButton(button, icon, button:GetHighlightTexture())

	local glow = button.Glow
	local outset = Pixel.PixelSize(2)
	Painter.Fill(glow, 'skinTitle')
	glow:ClearAllPoints()
	glow:SetPoint('TOPLEFT', button, 'TOPLEFT', -outset, outset)
	glow:SetPoint('BOTTOMRIGHT', button, 'BOTTOMRIGHT', outset, -outset)

	Pixel.ApplyFont(button.Count, BAR_LABEL_SIZE, FONT, 'OUTLINE')
end

local function PaintCheck(icon)
	if icon.__buiCheck then icon:SetVertexColor(TrackerColorRGB('completed')) end
end

local function ShowCheck(icon, atlas)
	icon.__buiCheck = atlas ~= nil and atlas:lower() == CHECK_ATLAS
	if icon.__buiCheck then
		LibWidget.SetGlyph(icon, BUILib.GetLibMedia('check'))
		PaintCheck(icon)
	else
		icon:SetVertexColor(1, 1, 1)
	end
end

local function RestoreCheck(icon)
	if not icon.__buiCheck then return end
	icon.__buiCheck = false
	icon:SetAtlas(CHECK_ATLAS, false)
	icon:SetVertexColor(1, 1, 1)
end

local function SkinCheck(line)
	local icon = line.Icon
	if not icon or checkIcons[icon] then return end
	checkIcons[icon] = true
	HideBlizzardTexture(line.CheckGlow)
	ShowCheck(icon, icon:GetAtlas())
	Painter.Custom(icon, PaintCheck)
	Hook(icon, 'SetAtlas', ShowCheck)
end

local function SkinBlockText(fontString, role, wrapSet, wantWrap)
	if wrapSet[fontString] then return end
	wrapSet[fontString] = true
	Pixel.NeverSlug(fontString)
	ApplySkinFont(fontString, role)
	wrapAdjustedText.Set(fontString, wantWrap)
end

local function SkinLine(line, wantWrap)
	SkinCheck(line)
	SkinBlockText(line.Text, 'line', wrapAdjustedText.objectives, wantWrap)
	LineCounts.AlignUnderTitle(line)
	LineCounts.Sync(line)
	local dash = line.Dash
	if dash and not dashFontStrings[dash] then
		dashFontStrings[dash] = true
		dash:SetAlpha(DashesVisible() and 1 or 0)
	end
end

local function OnAddPOIButton(block)
	local button = block.poiButton
	if button and block.HeaderText then
		button:ClearAllPoints()
		button:SetPoint('RIGHT', block.HeaderText, 'LEFT', POI_ANCHOR_OFFSET_X, 0)
	end
end

local OnBlockMouseDown = function(block)
	pendingMenuQuestID = block.poiQuestID or block.id
end

local function HookBlock(block)
	block.__buiHooked = true
	if block.AddPOIButton then Hook(block, 'AddPOIButton', OnAddPOIButton) end
	if block.SetStringText then Hook(block, 'SetStringText', OnSetStringText) end
	if block.UpdateHighlight then Hook(block, 'UpdateHighlight', OnUpdateHighlight) end
	if block.Reset then Hook(block, 'Reset', wrapAdjustedText.BeforeTitle) end
	if block.GetLine then Hook(block, 'GetLine', wrapAdjustedText.BeforeLine) end
	block:HookScript('OnMouseDown', OnBlockMouseDown)
	OnUpdateHighlight(block)
end

local function SkinBlockFonts(block)
	if block.HeaderText then SkinBlockText(block.HeaderText, 'title', wrapAdjustedText.titles, not SingleLineTitlesEnabled()) end
	if not block.usedLines then return end
	local objectiveWrap = GetSettings().singleLineObjectives ~= true
	for _, line in pairs(block.usedLines) do SkinBlockText(line.Text, 'line', wrapAdjustedText.objectives, objectiveWrap) end
end

local function OnAddBlock(_, block)
	if TrackerOffScreen() then
		SkinBlockFonts(block)
		if not block.__buiHooked then HookBlock(block) end
		return
	end
	if block.addedRegions then
		local raise = not InCombatLockdown()
		local raisedLevel = block:GetFrameLevel() + 5
		for region in pairs(block.addedRegions) do
			if IsItemButton(region) then SkinItemButton(region) end
			if raise and region.SetFrameLevel and region:GetFrameLevel() ~= raisedLevel then region:SetFrameLevel(raisedLevel) end
		end
	end
	HideBlizzardTexture(block.HeaderGlow)
	if block.HeaderText then SkinBlockText(block.HeaderText, 'title', wrapAdjustedText.titles, not SingleLineTitlesEnabled()) end
	if block.usedLines then
		local objectiveWrap = GetSettings().singleLineObjectives ~= true
		for _, line in pairs(block.usedLines) do SkinLine(line, objectiveWrap) end
	end
	local poiButton = block.poiButton
	if poiButton and not hiddenPoiButtons[poiButton] then
		hiddenPoiButtons[poiButton] = true
		poiButton:SetScale(QuestGlyphs.ButtonScale(poiButton))
		ApplyPoiButton(poiButton)
	end
	QuestGlyphs.Apply(block)
	if not block.__buiHooked then HookBlock(block) end
end

function ReskinSkippedBlocks()
	if not Enabled() then return end
	ForEachTrackedBlock(function(block) OnAddBlock(nil, block) end)
	RepaintSkinColors()
	Sections.Update()
end

local function OnGetProgressBar(tracker, key)
	local progressBar = tracker.usedProgressBars[key]
	if progressBar then SkinBar(progressBar.Bar, true) end
end

local function OnGetTimerBar(tracker, key)
	local timerBar = tracker.usedTimerBars[key]
	if timerBar then SkinBar(timerBar.Bar) end
end

Scenario.headers = {}
Scenario.headerMixins = { 'UIWidgetTemplateScenarioHeaderDelvesMixin', 'UIWidgetTemplateScenarioHeaderTimerMixin', 'UIWidgetTemplateScenarioHeaderCurrenciesAndBackgroundMixin' }
Scenario.headerOverhangKeys = { 'SpellContainer', 'CurrencyContainer', 'RewardFrame' }
Scenario.stageTextKeys = { 'Stage', 'Name', 'CompleteLabel' }
Scenario.backdropInset = 1
Scenario.headerBackdropPad = 4
Scenario.stageBackdropPad = 8
Scenario.stageTextFloor = 70
Scenario.stageTextStep = 5

function Scenario.FitStageText(stage)
	if trackerStashScale then return end
	local percent = 100
	stage:SetTextScale(percent / 100)
	while stage:IsTruncated() and percent > Scenario.stageTextFloor do
		percent = percent - Scenario.stageTextStep
		stage:SetTextScale(percent / 100)
	end
end

function Scenario.FitHeaderBackdrop(widget, backdrop)
	local bottom = widget:GetBottom()
	if not bottom then return false end
	local lowest = bottom
	for _, key in ipairs(Scenario.headerOverhangKeys) do
		local child = widget[key]
		if child and child:IsShown() then
			local childBottom = child:GetBottom()
			if childBottom and childBottom < lowest then lowest = childBottom end
		end
	end
	local inset = Scenario.backdropInset
	local drop = bottom - lowest
	if drop > 0 then drop = drop + Scenario.headerBackdropPad end
	if backdrop._buiHeaderDrop == drop then return true end
	backdrop._buiHeaderDrop = drop
	backdrop:ClearAllPoints()
	backdrop:SetPoint('TOPLEFT', widget, 'TOPLEFT', inset, -inset)
	backdrop:SetPoint('BOTTOMRIGHT', widget, 'BOTTOMRIGHT', -inset, inset - drop)
	return true
end

function Scenario.ApplyHeader(widget)
	Scenario.headers[widget] = true
	local enabled = Enabled()
	local alpha = enabled and 0 or 1
	widget.Frame:SetAlpha(alpha)
	widget.ThemeOverlay:SetAlpha(alpha)
	widget.DecorationBottomLeft:SetAlpha(alpha)
	local backdrop = skinnedBars[widget]
	if enabled then
		if not backdrop then
			backdrop = CardBackdrop(widget)
			skinnedBars[widget] = backdrop
		end
		if not Scenario.FitHeaderBackdrop(widget, backdrop) then
			C_Timer.After(0, function() Scenario.FitHeaderBackdrop(widget, backdrop) end)
		end
		ApplySkinFont(widget.HeaderText, 'title')
		widget.HeaderText:SetTextColor(TrackerColorRGB('title'))
		local timerBar = widget.TimerBar
		if timerBar then
			SkinBar(timerBar)
			timerBar:SetStatusBarTexture(FLAT_TEXTURE)
			PaintBar(timerBar)
			ApplySkinFont(widget.Timer.Text, 'timer')
		end
	end
	if backdrop then backdrop:SetShown(enabled and widget:IsShown()) end
end

function Scenario.ScanHeaders()
	local frames = ScenarioObjectiveTracker.StageBlock.WidgetContainer.widgetFrames
	if not frames then return end
	for _, widget in pairs(frames) do
		if not Scenario.headers[widget] and widget.Frame and widget.HeaderText then
			Hook(widget, 'Setup', Scenario.ApplyHeader)
			Scenario.headers[widget] = true
		end
	end
	for widget in pairs(Scenario.headers) do Scenario.ApplyHeader(widget) end
end

function Scenario.InstallHeaderHooks()
	for _, mixinName in ipairs(Scenario.headerMixins) do Hook(_G[mixinName], 'Setup', Scenario.ApplyHeader) end
end

function Scenario.FitStageBackdrop(stageBlock, backdrop)
	local top = stageBlock:GetTop()
	if not top then return false end
	local lowest
	for _, key in ipairs(Scenario.stageTextKeys) do
		local text = stageBlock[key]
		if text and text:IsShown() and (text:GetText() or '') ~= '' then
			local bottom = text:GetBottom()
			if bottom and (not lowest or bottom < lowest) then lowest = bottom end
		end
	end
	local height = stageBlock:GetHeight()
	if lowest then height = math.min(height, top - lowest + Scenario.stageBackdropPad) end
	height = math.floor(height + 0.5)
	if backdrop._buiStageHeight == height then return true end
	backdrop._buiStageHeight = height
	local inset = Scenario.backdropInset
	backdrop:ClearAllPoints()
	backdrop:SetPoint('TOPLEFT', stageBlock, 'TOPLEFT', inset, -inset)
	backdrop:SetPoint('TOPRIGHT', stageBlock, 'TOPRIGHT', -inset, -inset)
	backdrop:SetHeight(math.max(1, height - inset * 2))
	return true
end

function Scenario.SyncStageBackdrop(stageBlock)
	local backdrop = skinnedBars[stageBlock]
	if not backdrop then return end
	local blockParent = stageBlock:GetParent()
	if backdrop:GetParent() ~= blockParent then
		backdrop:SetParent(blockParent)
		backdrop:SetFrameLevel(math.max(0, stageBlock:GetFrameLevel() - 1))
	end
	local shown = Enabled() and stageBlock:IsShown() and not stageBlock.widgetSetID
	backdrop:SetShown(shown)
	if shown and not Scenario.FitStageBackdrop(stageBlock, backdrop) then
		C_Timer.After(0, function()
			if backdrop:IsShown() then Scenario.FitStageBackdrop(stageBlock, backdrop) end
		end)
	end
end

local function PaintHeaders()
	for text, role in pairs(headerRoles) do text:SetTextColor(Painter.Color(role)) end
	for chevron in pairs(chevrons) do PaintGlyph(chevron, false) end
	for _, count in pairs(Sections.counts) do Sections.PaintCount(count) end
end

local function ApplyTextSettings()
	fontGeneration = fontGeneration + 1
	for fontString, entry in pairs(restoreFonts) do
		local waitsForLayout = trackerStashScale and (wrapAdjustedText.titles[fontString] or wrapAdjustedText.objectives[fontString])
		if not waitsForLayout then ApplySkinFont(fontString, entry.role) end
	end
	for header in pairs(moduleHeaders) do Sections.PlaceCount(header) end
	ApplyCardStyle()
	RefreshQuestList()
end

local function HookTracker(tracker)
	Hook(tracker, 'AddBlock', OnAddBlock)
	Hook(tracker, 'GetProgressBar', OnGetProgressBar)
	Hook(tracker, 'GetTimerBar', OnGetTimerBar)
	Hook(tracker, 'OnBlockHeaderLeave', HideQuestTip)
	Hook(tracker, 'SetHeader', OnSetHeader)
end

local function SkinModuleHeader(tracker)
	SkinHeader(tracker.Header, false)
end

local function InstallTracker(trackerFrame)
	Scenario.InstallHeaderHooks()
	InstallMenuHook()
	EventRegistry:RegisterCallback('OnQuestBlockHeader.OnEnter', Guard(OnQuestBlockHeaderEnter), context)
	Hook(trackerFrame, 'UpdateClampOffsets', TrackerClamp)
	Hook(trackerFrame, 'Init', DecorateHeader)
	Hook(trackerFrame, 'Update', Sections.Update)
	CreateTrackerCard(trackerFrame)
	EachTracker(HookTracker)

	local refresh = Guard(RefreshQuestCacheSoon)
	for _, event in ipairs(QUEST_CACHE_EVENTS) do BUI.Events:Register(event, 'Skinning.TrackerQuestCache', refresh) end
	BUI.Events:Register('QUEST_WATCH_UPDATE', 'Skinning.TrackerProgress', Guard(OnQuestProgress))
	BUI.Events:Register('ZONE_CHANGED_NEW_AREA', 'Skinning.TrackerItemKey', Guard(QuestItem.Update))
	BUI.Events:Register('BAG_UPDATE_COOLDOWN', 'Skinning.TrackerItemCooldown', Guard(QuestItem.UpdateCooldown))
	Painter.OnRepaint('Skin.ObjectiveTracker', Guard(function()
		ApplyCardStyle()
		PaintRules()
		PaintHeaders()
		RefreshQuestList()
	end))
end

local function SkinTracker(trackerFrame)
	trackerSkinned = true
	Scenario.ScanHeaders()
	SkinStageBlock()
	SkinHeader(trackerFrame.Header, true)
	EachTracker(SkinModuleHeader)
	trackerFrame.NineSlice:SetAlpha(0)
	HideFrameTextures(trackerFrame.NineSlice)

	for _, element in ipairs(addedElements) do element:Show() end
	for bar, backdrop in pairs(skinnedBars) do backdrop:SetShown(bar:IsShown()) end
	for button in pairs(hiddenPoiButtons) do button:SetScale(QuestGlyphs.ButtonScale(button)) end
	for _, texture in ipairs(hiddenTextures) do ReassertHidden(texture) end
	for icon in pairs(checkIcons) do ShowCheck(icon, icon:GetAtlas()) end
	for bar in pairs(Sections.thinBars) do Sections.ThinBar(bar) end
	Scenario.SyncStageBackdrop(ScenarioObjectiveTracker.StageBlock)

	ApplyPoiVisibility()
	ApplyDashAlpha()
	ApplyTitleWrap()
	ApplyTextSettings()
	Sections.Update()
	PaintRules()
	PaintHeaders()
	ApplyTrackerColors()
	UpdateCardAnchors()
	SyncTrackerCardShown()
	ApplyHeaderRowVisibility()
	ApplyTrackerHidden()
	RefreshQuestCacheSoon()
	SyncQuestList()
end

local function RestoreTracker()
	if not trackerSkinned then return end
	trackerSkinned = false
	local trackerFrame = ObjectiveTrackerFrame

	for _, element in ipairs(addedElements) do element:Hide() end
	for _, backdrop in pairs(skinnedBars) do backdrop:Hide() end
	trackerCard:Hide()
	trackerCard._buiClamp = nil
	for button in pairs(hiddenPoiButtons) do
		button:SetScale(1)
		button:ClearAllPoints()
	end
	for _, texture in ipairs(hiddenTextures) do
		if texture.__buiOldAtlas then
			texture:SetAtlas(texture.__buiOldAtlas)
		elseif texture.__buiOldTexture then
			texture:SetTexture(texture.__buiOldTexture)
		end
		texture:SetAlpha(texture.__buiOldAlpha)
	end
	for icon in pairs(checkIcons) do RestoreCheck(icon) end
	for fontString, entry in pairs(restoreFonts) do
		if entry.font then fontString:SetFont(entry.font, entry.size, entry.flags) end
		if entry.shadowX then fontString:SetShadowOffset(entry.shadowX, entry.shadowY) end
		entry.generation = nil
	end
	for header, color in pairs(restoreHeaders) do
		header.Text:SetTextColor(color[1], color[2], color[3], color[4])
	end
	LineCounts.RestoreAll()
	Sections.RestoreBars()

	trackerFrame.NineSlice:SetAlpha(ObjectiveTrackerManager.backgroundAlpha)
	trackerFrame:UpdateClampOffsets()
	ApplyTitleWrap()
	ApplyHeaderRowVisibility()
	HideQuestTip()
	for widget in pairs(Scenario.headers) do Scenario.ApplyHeader(widget) end
	ApplyPoiVisibility()
	ApplyDashAlpha()
	ApplyTrackerHidden()
	RepaintBlizzardColors()
	QuestItem.Update()
	SyncQuestList()
end

Skin.Tracker = {
	Settings = GetSettings,
	Enabled = Enabled,
	FontPath = GetSkinFont,
	Glyphs = QUEST_GLYPHS,
	QuestIconAtlases = QuestGlyphs.IconAtlases,
	QuestIconScale = QUEST_ICON_SIZE / POI_ART_SIZE,
	SplitCount = LineCounts.Split,
	Color = TrackerColorRGB,
	HideTip = HideQuestTip,
	ApplyPanelStyle = ApplyPanelStyle,
	PanelColor = PanelColor,
	Sync = ApplyTrackerHidden,
	Docked = function() return Dock.active == true end,
	Card = function() return trackerCard end,
	DOCK_LIST_LEVEL = Dock.listLevel,
}

local BLIZZARD_TEXT_STYLES = { title = 'Header', hover = 'HeaderHighlight', objective = 'Normal', completed = 'Complete', ready = 'Complete', timeLeft = 'TimeLeft' }

function Skin.Tracker.TextColor(key)
	if GetSettings().customColors ~= false then return TrackerColorRGB(key) end
	local style = OBJECTIVE_TRACKER_COLOR[BLIZZARD_TEXT_STYLES[key]]
	return style.r, style.g, style.b, 1
end

function Skin.Tracker.FontSize(role)
	return GetSettings().fontSize + ROLE_SIZE_DELTA[role]
end

function Skin.Tracker.FontFlags()
	return GetSettings().fontOutline and 'OUTLINE' or ''
end

function Skin.Tracker.ShowQuestTip(owner, questID, edgeInset)
	OnQuestBlockHeaderEnter(nil, owner, questID, false, edgeInset)
end

function Skin.Tracker.CardBounds()
	if not trackerCard or not trackerCard:IsShown() then return nil end
	return trackerCard:GetRight(), trackerCard:GetTop(), trackerCard:GetWidth()
end

context.Window('ObjectiveTrackerFrame', { install = InstallTracker, skin = SkinTracker })
context.OnDisable(RestoreTracker)

local function BuildBoards(ui, parent, width)
	local settings = GetSettings()

	local function OnByDefault(key)
		return function() return settings[key] ~= false end
	end
	local function OffByDefault(key)
		return function() return settings[key] == true end
	end
	local function Store(key, apply)
		return function(value)
			settings[key] = value
			if apply then apply() end
		end
	end
	local factory = BUI.FactoryOf(settings)
	local function Shipped(read)
		if factory then return read end
	end
	local function ShippedValue(key, fallback)
		return Shipped(function()
			local value = factory[key]
			if value == nil then return fallback end
			return value
		end)
	end
	local function ShippedOn(key)
		return Shipped(function() return factory[key] ~= false end)
	end
	local function ShippedOff(key)
		return Shipped(function() return factory[key] == true end)
	end
	local function ShippedPanelColor(key, role)
		return Shipped(function()
			local color = factory[key]
			if color then return color[1], color[2], color[3], color[4] or 1 end
			return Painter.Color(role)
		end)
	end
	local function TrackerSwatch(label, key)
		return { kind = 'swatch', label = label, get = function() return TrackerColorRGB(key) end, set = function(red, green, blue)
			settings.colors[key] = { red, green, blue }
		end, default = Shipped(function()
			local color = factory.colors[key]
			return color[1], color[2], color[3], 1
		end) }
	end
	local function TextureTint()
		local red, green, blue = CardTint(settings, settings.cardTexture == FLAT_TEXTURE_OPTION)
		return red, green, blue, 1
	end
	local function ApplyLines()
		ApplyCardStyle()
		PaintRules()
	end
	local function ResetItemButton()
		local positions = BUI.GetDB().framePositions
		if positions then positions[QuestItem.POSITION_KEY] = nil end
		if QuestItem.button then QuestItem.button.placedVisible = nil end
		QuestItem.Update()
	end

	local fontItems = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	table.insert(fontItems, 1, { value = LIBRARY_FONT_OPTION, text = 'Window font' })
	local textureItems = BUI.BuildTextureDropdownItems()
	table.insert(textureItems, 1, { value = FLAT_TEXTURE_OPTION, text = 'Flat' })

	local text = BUI.ResetLinkBoard(ui, ui.Board(parent, width, { stacked = true, title = 'Text', description = 'The font on quest titles and objectives, and the colors they use.' }), 'Reset all')
	text:AddTools('Font', 'Typeface, size, outline and line wrapping', {
		{ entries = fontItems, get = function() return settings.font end, set = Store('font'), default = ShippedValue('font') },
		{ icon = 'text', tooltip = 'Size, outline and wrapping', title = 'Font', options = {
			{ label = 'Size', min = 8, max = 16, step = 1, get = function() return settings.fontSize end, set = Store('fontSize'), default = ShippedValue('fontSize') },
			{ label = 'Outlined text', get = OffByDefault('fontOutline'), set = Store('fontOutline'), default = ShippedOff('fontOutline') },
			{ label = 'Single-line titles', separator = true, get = OffByDefault('singleLineTitles'), set = Store('singleLineTitles', ApplyTitleWrap), default = ShippedOff('singleLineTitles') },
			{ label = 'Single-line objectives', get = OffByDefault('singleLineObjectives'), set = Store('singleLineObjectives', ApplyTitleWrap), default = ShippedOff('singleLineObjectives') },
		} },
	}, Guard(ApplyTextSettings))
	text:AddTools('Colors', "Your own colors for quests and objectives, off keeps Blizzard's", {
		{ icon = 'palette', tooltip = 'Pick the colors', title = 'Colors', options = {
			TrackerSwatch('Quest title', 'title'),
			TrackerSwatch('Title on hover', 'hover'),
			TrackerSwatch('Objective', 'objective'),
			TrackerSwatch('Completed objective', 'completed'),
			TrackerSwatch('Ready to turn in', 'ready'),
			TrackerSwatch('Time left', 'timeLeft'),
		} },
		{ get = OnByDefault('customColors'), set = Store('customColors'), default = ShippedOn('customColors') },
	}, Guard(ApplyTrackerColors))

	local panel = BUI.ResetLinkBoard(ui, ui.Board(parent, width, { stacked = true, title = 'Panel', description = 'The dark card behind the tracker and the lines inside it.' }), 'Reset all')
	panel:AddTools('Background', 'Texture, tint and opacity', {
		{ kind = 'swatch', tooltip = 'Background color', get = TextureTint, set = function(red, green, blue)
			settings.cardTextureColor = { red, green, blue }
		end, default = Shipped(function()
			local red, green, blue = CardTint(factory, settings.cardTexture == FLAT_TEXTURE_OPTION)
			return red, green, blue, 1
		end) },
		{ entries = textureItems, get = function() return settings.cardTexture end, set = Store('cardTexture'), default = ShippedValue('cardTexture') },
		{ tooltip = 'Opacity', title = 'Background', options = {
			{ label = 'Opacity', min = 0, max = 100, step = 1, get = function() return settings.cardOpacity end, set = Store('cardOpacity'), default = ShippedValue('cardOpacity') },
		} },
	}, ApplyCardStyle)
	panel:AddTools('Lines', 'Border and separator colors, the switch shows the border', {
		{ kind = 'swatch', tooltip = 'Border color', opacity = true, get = function() return PanelColor('cardBorderColor', 'skinBorder') end, set = function(red, green, blue, alpha)
			settings.cardBorderColor = { red, green, blue, alpha }
		end, default = ShippedPanelColor('cardBorderColor', 'skinBorder') },
		{ kind = 'swatch', tooltip = 'Separator color', opacity = true, get = function() return PanelColor('separatorColor', 'skinLine') end, set = function(red, green, blue, alpha)
			settings.separatorColor = { red, green, blue, alpha }
		end, default = ShippedPanelColor('separatorColor', 'skinLine') },
		{ get = OnByDefault('cardBorder'), set = Store('cardBorder'), default = ShippedOn('cardBorder') },
	}, ApplyLines)

	local quests = BUI.ResetLinkBoard(ui, ui.Board(parent, width, { stacked = true, title = 'Quests', description = 'What the tracker shows and how it tells you about progress.' }), 'Reset all')
	quests:AddSwitch('Objectives header', OnByDefault('showHeaderRow'), Store('showHeaderRow', ApplyHeaderRowVisibility), 'The Objectives title row above the list')
	quests:AddSwitch('Compact list', OnByDefault('questList'), Store('questList', function()
		SyncQuestList()
		ApplyTrackerHidden()
	end), 'One line per quest, the quest you follow on top')
	quests:AddSwitch('Quest type icons', OnByDefault('showQuestIcons'), Store('showQuestIcons', ApplyPoiVisibility), 'A small mark for campaign, repeating and crafting')
	quests:AddSwitch('Quest tooltips', OnByDefault('questTooltip'), Store('questTooltip'), 'Quest details when you hover a quest')
	quests:AddSwitch('Completion messages', OffByDefault('completionMessage'), Store('completionMessage'), 'Say on screen when an objective or quest is done')
	quests:AddSwitch('Hide the tracker', OffByDefault('trackerHidden'), Store('trackerHidden', function()
		ApplyTrackerHidden()
		SyncQuestList()
	end), 'Hide the objective tracker completely')
	quests:AddTools('Completion sound', 'Plays when a quest is ready to turn in', {
		{ entries = BUI.BuildSoundDropdownItems(), get = function() return settings.completionSound or 'None' end, set = Store('completionSound'), default = ShippedValue('completionSound', 'None') },
		{ icon = 'play', tooltip = 'Hear it', onClick = function() BUI.PlaySoundByName(settings.completionSound) end },
	})
	quests:AddTools('Quest item', "A key for your closest quest's item, the switch adds a button you can drag", {
		QuestItem.KeyTool(ui),
		{ icon = 'reset', tooltip = 'Put the button back where it started', onClick = ResetItemButton },
		{ get = OffByDefault('showQuestItemButton'), set = Store('showQuestItemButton') },
	}, QuestItem.Update)

	return { text, panel, quests }
end

context.info.buildBoards = BuildBoards

