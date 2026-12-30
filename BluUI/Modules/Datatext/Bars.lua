local _, BUI = ...

local Datatext = BUI.Datatext
local Pixel = BUI.Pixel
local Events = BUI.Events
local Scheduler = BUI.Scheduler
local Motion = BUI.BUILibClient.Motion
local LAYOUT = Datatext.LAYOUT

local BELOW_MAP = 2
-- how much of the spare room goes in front of the text
local LINE_SHARES = { LEFT = 0, RIGHT = 1 }
local MOUSEOVER = { interval = 0.1, fade = 0.2 }
local MINIMAP_ANCHORS = {
	BOTTOM = { selfPoint = 'TOP', minimapPoint = 'BOTTOM', fullWidth = true, offsetX = 0, offsetY = -1 },
	TOP = { selfPoint = 'BOTTOM', minimapPoint = 'TOP', fullWidth = true, offsetX = 0, offsetY = 1 },
	LEFT = { selfPoint = 'RIGHT', minimapPoint = 'LEFT', fullWidth = false, offsetX = -1, offsetY = 0 },
	RIGHT = { selfPoint = 'LEFT', minimapPoint = 'RIGHT', fullWidth = false, offsetX = 1, offsetY = 0 },
	INSIDE_BOTTOM = { selfPoint = 'BOTTOM', minimapPoint = 'BOTTOM', fullWidth = true, offsetX = 0, offsetY = 1 },
	INSIDE_TOP = { selfPoint = 'TOP', minimapPoint = 'TOP', fullWidth = true, offsetX = 0, offsetY = -1 },
}
Datatext.MINIMAP_ANCHORS = MINIMAP_ANCHORS

local bars = {}
local minimapBar

local function EachBar(Action)
	for _, bar in pairs(bars) do Action(bar) end
	if minimapBar then Action(minimapBar) end
end

-- nobody drags the minimap bar around
-- a mirrored panel goes where the chat goes, there's nothing to drag
local function IsUnlocked(bar)
	local config = bar.config
	if bar == minimapBar or config.lock or BUI.EditMode.isOpen then return false end
	return not (Datatext.IsPanel(config) and config.mirrorChat)
end

local function LockBar(bar)
	if not IsUnlocked(bar) then return end
	bar.config.lock = true
	BUI.NotifyModuleChange('datatext')
	Datatext.Apply()
end

-- the bar and every text on it can be the thing you grab
local function StartDrag(grabbed)
	grabbed.bar.dragging = true
	grabbed.bar.frame:StartMoving()
end

local function StopDrag(grabbed)
	local bar = grabbed.bar
	bar.dragging = false
	bar.frame:StopMovingOrSizing()
	grabbed.draggedAt = GetTime()

	local config, _ = bar.config
	config.point, _, config.relPoint, config.x, config.y = bar.frame:GetPoint()
	config.alignMinimap = false
end

local function SetDraggable(region, draggable)
	if draggable then region:RegisterForDrag('LeftButton') else region:RegisterForDrag() end
	region:SetScript('OnDragStart', draggable and StartDrag or nil)
	region:SetScript('OnDragStop', draggable and StopDrag or nil)
end

local HIT_CLICK = {
	action = function(hit)
		local entry = hit.entry
		if entry.secure then return entry.secure() end
		if entry.OnClick and not entry.passLeft then return end
		return 'click', CharacterMicroButton
	end,
}

local BAR_CLICK = {
	level = 5,
	forward = 'OnMouseUp',
	action = function(frame)
		if Datatext.IsPanel(frame.bar.config) then return end
		return 'click', CharacterMicroButton
	end,
}

local function HitClick(hit, button)
	-- letting go after a drag counts as a click too
	if hit.draggedAt and GetTime() - hit.draggedAt < 0.1 then return end
	local OnClick = hit.entry.OnClick
	if OnClick and OnClick(button) then return end
	if button == 'RightButton' then LockBar(hit.bar) end
end

local function HitEnter(hit)
	if not Datatext.HoversBlocked(hit.bar) then hit.entry.OnEnter(hit) end
end

local function HitLeave(hit)
	if GameTooltip:GetOwner() == hit then GameTooltip:Hide() end
end

local function StyleHit(hit)
	local frame = hit.bar.frame
	hit:SetFrameStrata(frame:GetFrameStrata())
	hit:SetFrameLevel(frame:GetFrameLevel() + 10)
	SetDraggable(hit, IsUnlocked(hit.bar))
end

local function GetHit(bar, entry)
	local hit = bar.hits[entry.id]
	if hit then return hit end
	hit = CreateFrame('Button', nil, bar.frame)
	hit.bar, hit.entry = bar, entry
	hit:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	hit:SetScript('OnClick', HitClick)
	hit:SetScript('OnEnter', HitEnter)
	hit:SetScript('OnLeave', HitLeave)
	BUI.SecureRelay.Attach(hit, HIT_CLICK)
	StyleHit(hit)
	bar.hits[entry.id] = hit
	return hit
end

local function HideHits(bar)
	for _, hit in pairs(bar.hits) do hit:Hide() end
end

local function HideTexts(bar, from)
	for index = from, #bar.texts do bar.texts[index]:Hide() end
	for _, text in pairs(bar.halves or {}) do text:Hide() end
end

local ruler = UIParent:CreateFontString(nil, 'ARTWORK')
ruler:SetAlpha(0)
ruler:SetPoint('TOP', UIParent, 'BOTTOM', 0, -100)

-- 8 is the widest digit, measure with that so nothing wiggles while it counts
local function TextWidth(text)
	ruler:SetText(text)
	local width = ruler:GetStringWidth()
	ruler:SetText((text:gsub('%d', '8')))
	return math.max(width, ruler:GetStringWidth())
end

local function NewText(bar)
	local text = bar.frame:CreateFontString(nil, 'ARTWORK')
	text:SetWordWrap(false)
	return text
end

local function GetText(bar, index)
	bar.texts[index] = bar.texts[index] or NewText(bar)
	return bar.texts[index]
end

-- coordinates hang on their separator. three texts, so the numbers grow away from it and nothing else moves
local function ShowHalves(bar, entry, font)
	bar.halves = bar.halves or { label = NewText(bar), left = NewText(bar), right = NewText(bar) }
	for _, text in pairs(bar.halves) do
		Pixel.ApplyFont(text, bar.config.fontSize, font)
		text:Show()
	end
	bar.halves.label:SetText(Datatext.Label(bar.config, entry))
end

local function WriteText(bar, index, entry, value)
	if not entry.Halves then return bar.texts[index]:SetText(value) end

	local left, right = entry.Halves(bar.config, Datatext.ValueColor(bar.config), 'Value')
	bar.halves.left:SetText(left)
	bar.halves.right:SetText(right)
end

-- a text is a little wider than its letters, that's a hole when another one starts right behind it
local function HoleBetween(left, right)
	ruler:SetText(left)
	local apart = ruler:GetWidth()
	ruler:SetText(right)
	apart = apart + ruler:GetWidth()
	ruler:SetText(left .. right)
	return apart - ruler:GetWidth()
end

-- measured with two digits a side wherever you stand, so the separator has no reason to move
local function MeasureHalves(bar, entry)
	local left, right = entry.Halves(bar.config, Datatext.ValueColor(bar.config), 'Sample')
	left = Datatext.Label(bar.config, entry) .. left
	bar.separatorAt = TextWidth(left)
	bar.separatorHole = HoleBetween(left, right)
	return TextWidth(left .. right)
end

local function PlaceHalves(bar, corner, left, down)
	local separator = left + bar.separatorAt
	for _, text in pairs(bar.halves) do text:ClearAllPoints() end
	bar.halves.label:SetPoint('LEFT', bar.frame, corner, left, down)
	bar.halves.left:SetPoint('RIGHT', bar.frame, corner, separator, down)
	bar.halves.right:SetPoint('LEFT', bar.frame, corner, separator - bar.separatorHole, down)
end

-- texts only get wider until the next Apply, or the bar twitches all day
local function KeepWidest(bar, widths)
	local kept = bar.keptWidths
	if kept and #kept == #widths then
		for index, width in ipairs(kept) do widths[index] = math.max(width, widths[index]) end
	end
	bar.keptWidths = widths
end

local function PlaceRow(bar, widths, entries, space, height)
	if not space.width then KeepWidest(bar, widths) end
	local cells, rowWidth = Datatext.LayoutRow(widths, space)
	for index, cell in ipairs(cells) do
		local text = bar.texts[index]
		text:ClearAllPoints()
		if space.align == 'SPREAD' then
			text:SetPoint('CENTER', bar.frame, 'LEFT', cell.hitLeft + cell.hitWidth / 2, 0)
		else
			text:SetPoint('LEFT', bar.frame, 'LEFT', cell.left, 0)
		end
		text:SetSize(0, 0)
		text:SetJustifyH('CENTER')
		if entries[index].Halves then PlaceHalves(bar, 'LEFT', cell.left + (cell.width - widths[index]) / 2, 0) end

		if entries[index].OnEnter then
			local hit = GetHit(bar, entries[index])
			hit:ClearAllPoints()
			hit:SetPoint('TOPLEFT', bar.frame, 'TOPLEFT', cell.hitLeft, 0)
			hit:SetPoint('BOTTOMLEFT', bar.frame, 'BOTTOMLEFT', cell.hitLeft, 0)
			hit:SetWidth(cell.hitWidth)
			hit:Show()
		end
	end
	return rowWidth, height or Pixel.Scale(LAYOUT.rowHeight)
end

local function PlaceColumn(bar, widths, entries, space)
	local column = Datatext.LayoutColumn(widths, space)
	for index, top in ipairs(column.tops) do
		local text = bar.texts[index]
		text:ClearAllPoints()
		text:SetPoint('TOPLEFT', bar.frame, 'TOPLEFT', column.left, -top)
		text:SetSize(column.lineWidth, space.lineHeight)
		text:SetJustifyH(space.align == 'SPREAD' and 'CENTER' or space.align)
		if entries[index].Halves then
			local spare = (column.lineWidth - widths[index]) * (LINE_SHARES[space.align] or 0.5)
			PlaceHalves(bar, 'TOPLEFT', column.left + spare, -top - space.lineHeight / 2)
		end

		if entries[index].OnEnter then
			local hit = GetHit(bar, entries[index])
			hit:ClearAllPoints()
			hit:SetPoint('TOPLEFT', bar.frame, 'TOPLEFT', 0, -top)
			hit:SetSize(column.width, space.lineHeight)
			hit:Show()
		end
	end
	return column.width, column.height
end

local function FixedSide(followed, setting)
	if followed then return followed > 0 and followed or nil end
	return setting > 0 and Pixel.Scale(setting) or nil
end

local function Arrange(bar, texts, entries)
	local config, frame, follows = bar.config, bar.frame, bar.follows
	local width = FixedSide(follows == 'width' and frame:GetWidth(), config.width)
	local height = FixedSide(follows == 'height' and frame:GetHeight(), config.height)
	HideHits(bar)
	HideTexts(bar, #texts + 1)

	if #texts == 0 then
		width, height = width or Pixel.Scale(LAYOUT.emptyWidth), height or Pixel.Scale(LAYOUT.rowHeight)
	else
		local font = BUI.GetModuleFont(config)
		local widths = {}
		Pixel.ApplyFont(ruler, config.fontSize, font)
		for index, value in ipairs(texts) do
			local text, entry = GetText(bar, index), entries[index]
			Pixel.ApplyFont(text, config.fontSize, font)
			text:SetShown(not entry.Halves)
			if entry.Halves then ShowHalves(bar, entry, font) end
			WriteText(bar, index, entry, value)
			widths[index] = entry.Halves and MeasureHalves(bar, entry) or TextWidth(value)
		end

		local space = { spacing = Pixel.Scale(config.spacing), align = config.align, width = width }
		if config.orientation == 'VERTICAL' then
			space.inset, space.height = Pixel.Scale(LAYOUT.columnInset), height
			space.lineHeight = Pixel.Scale(config.fontSize + LAYOUT.lineExtra)
			width, height = PlaceColumn(bar, widths, entries, space)
		else
			space.inset = Pixel.Scale(LAYOUT.rowInset)
			width, height = PlaceRow(bar, widths, entries, space, height)
		end
	end

	-- the minimap decides one side of its bar
	if follows ~= 'width' then frame:SetWidth(width) end
	if follows ~= 'height' then frame:SetHeight(height) end
end

-- same shape means the same number of digits everywhere, so nothing has to move
local function Shape(bar, texts, entries)
	local pieces = {}
	if bar.follows == 'width' then pieces[1] = bar.frame:GetWidth() end
	if bar.follows == 'height' then pieces[1] = bar.frame:GetHeight() end
	for index, text in ipairs(texts) do
		local entry = entries[index]
		pieces[#pieces + 1] = entry.id .. (entry.Halves and '' or text:gsub('%d', '8'))
	end
	return table.concat(pieces, '\1')
end

local function Render(bar)
	if not bar.frame:IsShown() or Datatext.IsPanel(bar.config) then return end
	local texts, entries = Datatext.BuildTexts(bar.config, 'Value')
	local shape = Shape(bar, texts, entries)
	if bar.shape ~= shape then
		bar.shape = shape
		Arrange(bar, texts, entries)
		return
	end
	for index, text in ipairs(texts) do WriteText(bar, index, entries[index], text) end
end

function Datatext.RenderChanged(changed)
	EachBar(function(bar)
		for id in pairs(changed) do
			if bar.config[Datatext.Get(id).show] then return Render(bar) end
		end
	end)
end

local function SetActive(entry, active)
	if entry.active == active then return end
	entry.active = active
	if not active then
		Events:UnregisterAll(entry.key)
		Scheduler.SetUpdateEnabled(entry.key, false)
		return
	end
	local OnEvent = entry.OnEvent or entry.Update
	for _, event in ipairs(entry.events or {}) do Events:Register(event, entry.key, OnEvent) end
	if entry.playerEvent then Events:RegisterUnit(entry.playerEvent, 'player', entry.key, OnEvent) end
	if entry.interval then Scheduler.RegisterUpdate(entry.key, entry.Update, entry.interval, true) end
	entry.Read()
	if entry.OnActivate then entry.OnActivate() end
end

local function CreateBar(name, parent)
	local frame = CreateFrame('Frame', name, parent)
	frame.fill = frame:CreateTexture(nil, 'BACKGROUND')
	frame.fill:SetAllPoints()
	frame.title = frame:CreateFontString(nil, 'OVERLAY')
	local bar = { frame = frame, hits = {}, texts = {} }
	frame.bar = bar
	return bar
end

local function PaintBar(bar, alpha)
	local config = bar.config
	local fill, border = config.bgColor, config.borderColor
	bar.frame.fill:SetColorTexture(fill.r, fill.g, fill.b, alpha)
	Pixel.ApplyBorder(bar.frame, 1, border.r, border.g, border.b, config.border and border.a or 0)
end

local function HideBar(bar)
	bar.frame:Hide()
	HideHits(bar)
end

local function CreateMovableBar(index)
	local bar = CreateBar(index == 1 and 'BUI_Datatext' or 'BUI_Datatext' .. index, UIParent)
	local frame = bar.frame
	frame:SetMovable(true)
	frame:SetScript('OnMouseUp', function(_, button)
		if button == 'RightButton' then LockBar(bar) end
	end)
	BUI.SecureRelay.Attach(frame, BAR_CLICK)

	frame.hint = frame:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(frame.hint, 10)
	frame.hint:SetPoint('BOTTOM', frame, 'TOP', 0, Pixel.Scale(5))
	frame.hint:SetText('Drag to Reposition | Right-Click to Lock')
	return bar
end

-- the chat window's spot, flipped to the right side of the screen
local function MirroredChat()
	local chat = _G.BUI_ChatPanel
	if not chat or not chat:IsShown() or not chat:GetLeft() then chat = ChatFrame1 end
	if not chat:GetLeft() then return end
	local scale = chat:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return {
		right = Pixel.Scale(chat:GetLeft() * scale),
		bottom = Pixel.Scale(chat:GetBottom() * scale),
		width = Pixel.Scale(chat:GetWidth() * scale),
		height = Pixel.Scale(chat:GetHeight() * scale),
	}
end

local function PlaceBar(frame, config, mirror)
	frame:ClearAllPoints()
	if mirror then
		frame:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', -mirror.right, mirror.bottom)
	elseif not config.alignMinimap then
		frame:SetPoint(config.point, UIParent, config.relPoint, config.x, config.y)
	elseif BUI.IsModuleEnabled('minimap') then
		frame:SetPoint('TOP', Minimap, 'BOTTOM', config.x, -BELOW_MAP)
	else
		frame:SetPoint('BOTTOM', UIParent, 'BOTTOM', config.x, 0)
	end
end

function Datatext.BarFrame(index)
	return bars[index] and bars[index].frame
end

function Datatext.PlaceBar(index)
	PlaceBar(bars[index].frame, bars[index].config)
end

local function PaintPanel(bar, mirror)
	local config, frame, title = bar.config, bar.frame, bar.frame.title
	local width = mirror and mirror.width or config.width > 0 and config.width or 200
	local height = mirror and mirror.height or config.height > 0 and config.height or 100
	frame:SetSize(Pixel.Scale(width), Pixel.Scale(height))
	HideHits(bar)
	HideTexts(bar, 1)

	Pixel.ApplyFont(title, config.titleSize, BUI.GetModuleFont(config))
	title:SetText(config.title)
	title:SetTextColor(config.titleColor.r, config.titleColor.g, config.titleColor.b)
	title:ClearAllPoints()
	title:SetPoint(config.titleAnchor, Pixel.Scale(config.titleX), Pixel.Scale(config.titleY))
end

-- the settings page has one to look at, it draws like the real one but nothing on it hovers
function Datatext.NewSample(parent)
	return CreateBar(nil, parent)
end

-- shrinks to fit the room it gets, hands back false when there is nothing to draw
function Datatext.DrawSample(bar, config, width, height)
	local isPanel, frame = Datatext.IsPanel(config), bar.frame
	bar.config, bar.keptWidths = config, nil
	frame.title:SetShown(isPanel)
	if isPanel then
		PaintPanel(bar)
	else
		local texts, silent = Datatext.BuildTexts(config, 'Sample'), {}
		if #texts == 0 then return false end
		for index in ipairs(texts) do silent[index] = {} end
		Arrange(bar, texts, silent)
	end

	-- the border has to know the scale it ends up at
	frame:SetScale(math.min(1, width / frame:GetWidth(), height / frame:GetHeight()))
	PaintBar(bar, config.bgAlpha)
	return true
end

local function ApplyBar(bar)
	local config, frame = bar.config, bar.frame
	if not config.enabled or not Datatext.ModuleEnabled() or BUI.Visibility.InPetBattle() then
		HideBar(bar)
		return
	end

	local isPanel, unlocked = Datatext.IsPanel(config), IsUnlocked(bar)
	local mirror = isPanel and config.mirrorChat and MirroredChat() or nil
	frame:SetFrameStrata(config.strata)
	frame:SetFrameLevel(config.frameLevel)
	frame:EnableMouse(unlocked)
	SetDraggable(frame, unlocked)
	PlaceBar(frame, config, mirror)

	-- you can't grab what you can't see
	PaintBar(bar, unlocked and math.max(config.bgAlpha, 0.5) or config.bgAlpha)
	frame.hint:SetShown(unlocked)
	frame.title:SetShown(isPanel)
	if isPanel then PaintPanel(bar, mirror) end
	for _, hit in pairs(bar.hits) do StyleHit(hit) end
	frame:Show()
end

local function MinimapBarShows()
	return Datatext.GetMinimapDB().enabled and Datatext.ModuleEnabled() and BUI.IsModuleEnabled('minimap')
end

local function CreateMinimapBar()
	minimapBar = CreateBar('BUI_DatatextMinimap', Minimap)
	minimapBar.frame:SetFrameStrata('LOW')
	minimapBar.frame:SetFrameLevel(Minimap:GetFrameLevel() + 6)
	minimapBar.frame:SetSize(Minimap:GetWidth(), Pixel.Scale(16))
end

local function ApplyMinimapBar()
	if not MinimapBarShows() then
		if minimapBar then HideBar(minimapBar) end
		return
	end
	if not minimapBar then CreateMinimapBar() end

	local config, frame = Datatext.GetMinimapDB(), minimapBar.frame
	local anchor = MINIMAP_ANCHORS[config.anchor] or MINIMAP_ANCHORS.BOTTOM
	local backdrop = _G.BUI_MinimapBackdrop
	local map = backdrop and backdrop:IsShown() and backdrop or Minimap
	local gap = Pixel.Scale(config.gap)
	local first, second = 'TOP%s', 'BOTTOM%s'
	if anchor.fullWidth then first, second = '%sLEFT', '%sRIGHT' end

	minimapBar.config = config
	minimapBar.follows = anchor.fullWidth and 'width' or 'height'
	minimapBar.side = anchor.selfPoint ~= anchor.minimapPoint and anchor.minimapPoint or nil
	-- the map has its own scale, the text shouldn't
	frame:SetScale(UIParent:GetEffectiveScale() / Minimap:GetEffectiveScale())
	frame:ClearAllPoints()
	for _, corner in ipairs({ first, second }) do
		frame:SetPoint(corner:format(anchor.selfPoint), map, corner:format(anchor.minimapPoint), anchor.offsetX * gap, anchor.offsetY * gap)
	end
	PaintBar(minimapBar, config.bgAlpha)
	frame:Show()
end

-- how far the bars stick out past the map
function Datatext.MapReach(side, mapBorder)
	local reach = 0
	if minimapBar and minimapBar.side == side and minimapBar.frame:IsShown() then
		local size = minimapBar.follows == 'width' and minimapBar.frame:GetHeight() or minimapBar.frame:GetWidth()
		reach = mapBorder + Pixel.Scale(minimapBar.config.gap) + size
	end
	if side ~= 'BOTTOM' then return reach end

	for _, bar in pairs(bars) do
		if bar.config.alignMinimap and bar.frame:IsShown() then reach = math.max(reach, BELOW_MAP + bar.frame:GetHeight()) end
	end
	return reach
end

function Datatext.AnchorMinimapBar()
	if not Datatext.ready then return end
	ApplyMinimapBar()
	if minimapBar then Render(minimapBar) end
end

local function TooltipOn(bar)
	local owner = GameTooltip:IsShown() and GameTooltip:GetOwner()
	return owner and owner.bar == bar
end

local function UpdateMouseover(bar)
	if not bar.onMouseover then return end
	local shows = bar.dragging or IsUnlocked(bar) or BUI.EditMode.isOpen or bar.frame:IsMouseOver() or TooltipOn(bar) or Datatext.HoverShownFor(bar)
	local alpha = shows and 1 or 0
	if bar.alpha == alpha then return end
	bar.alpha = alpha
	Motion.To(bar.frame, 'alpha', alpha, MOUSEOVER.fade)
end

Scheduler.RegisterUpdate('Datatext.Mouseover', function() EachBar(UpdateMouseover) end, MOUSEOVER.interval, false)

local function SyncMouseover()
	local wanted = false
	EachBar(function(bar)
		bar.onMouseover = bar.config.mouseover and bar.frame:IsShown()
		if bar.onMouseover then
			wanted = true
		elseif bar.alpha then
			bar.alpha = nil
			Motion.To(bar.frame, 'alpha', 1, 0)
		end
	end)
	Scheduler.SetUpdateEnabled('Datatext.Mouseover', wanted)
end

local function AnyBarShows(entry)
	if MinimapBarShows() and Datatext.GetMinimapDB()[entry.show] then return true end
	if not Datatext.ModuleEnabled() then return false end
	for _, config in ipairs(Datatext.GetBars()) do
		if config.enabled and config[entry.show] and not Datatext.IsPanel(config) then return true end
	end
	return false
end

function Datatext.Apply()
	if not Datatext.ready then return end
	for _, entry in ipairs(Datatext.entries) do SetActive(entry, AnyBarShows(entry)) end

	local configs = Datatext.GetBars()
	for index, config in ipairs(configs) do
		if config.enabled and not bars[index] then bars[index] = CreateMovableBar(index) end
		if bars[index] then
			bars[index].config = config
			ApplyBar(bars[index])
		end
	end
	for index, bar in pairs(bars) do
		if not configs[index] then HideBar(bar) end
	end
	ApplyMinimapBar()

	EachBar(function(bar)
		bar.shape, bar.keptWidths = nil, nil
		Render(bar)
	end)
	SyncMouseover()
	-- a map down low has to make room for its bar
	BUI.Minimap.ApplyPosition()
end
