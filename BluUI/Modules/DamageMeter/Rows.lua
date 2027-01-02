local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Fights = DamageMeter.Fights
local Themes = DamageMeter.Themes
local Window = DamageMeter.Window
local ClassColor = DamageMeter.ClassColor
local ApplyFont, Write, ShowText = DamageMeter.ApplyFont, DamageMeter.Write, DamageMeter.ShowText
local Pixel = BUI.Pixel
local BUILib = BUI.BUILibClient
local Widget = BUILib.Widget
local IsSecret = BUI.Tools.IsSecretValue

local INSET = 7
local ICON_CROP = 0.08
local TIP_WIDTH = 20

-- right to left, widths follow the text size
local COLUMNS = {
	{ name = 'share', width = 3.8 },
	{ name = 'rate', width = 4.2 },
	{ name = 'amount', width = 4.6 },
}

-- how long a bar is stays secret in a fight, so everything on it hangs off its texture
function DamageMeter.BuildBar(row)
	row.line = CreateFrame('StatusBar', nil, row)
	row.track = row.line:CreateTexture(nil, 'BACKGROUND')
	row.track:SetAllPoints()
	row.art = row.line:CreateTexture(nil, 'ARTWORK', nil, 1)
	row.tip = row.line:CreateTexture(nil, 'OVERLAY')
	row.tip:SetWidth(TIP_WIDTH)
	row.tip:SetBlendMode('ADD')
end

function Window:BuildRow(position)
	local row = CreateFrame('Button', nil, self.frame)
	row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	DamageMeter.AddHover(row)
	self:LetDrag(row)
	row:SetScript('OnClick', function(_, button) self:ClickRow(row, button) end)
	row:SetScript('OnEnter', function() self:ShowBreakdown(row) end)
	row:SetScript('OnLeave', function()
		GameTooltip:Hide()
		self:HideBreakdown()
	end)
	self:WatchMouse(row)
	row:EnableMouse(not self.clickThrough)

	DamageMeter.BuildBar(row)
	-- full bars would cover anything sitting on the row itself
	local words = CreateFrame('Frame', nil, row)
	words:SetFrameLevel(row.line:GetFrameLevel() + 2)
	row.words = words
	row.icon = words:CreateTexture(nil, 'ARTWORK')
	row.name = words:CreateFontString(nil, 'OVERLAY')
	row.name:SetJustifyH('LEFT')
	row.name:SetWordWrap(false)
	for _, column in ipairs(COLUMNS) do
		local text = words:CreateFontString(nil, 'OVERLAY')
		text:SetJustifyH('RIGHT')
		text:SetWordWrap(false)
		row[column.name] = text
	end
	row.barEdge = DamageMeter.BuildLines(words, row.line, 'ARTWORK')
	row.iconEdge = DamageMeter.BuildLines(words, row.icon, 'OVERLAY')

	self.rows[position] = row
	self:StyleRow(row, position)
	self:PlaceRowColumns(row, self:Kind())
end

function Window:Row(position)
	for missing = #self.rows + 1, position do self:BuildRow(missing) end
	return self.rows[position]
end

local function IconSize(settings, behind)
	local room = settings.rowHeight - (behind and 2 or 8)
	return math.min(Pixel.Snap(room * settings.iconSize / 100), settings.rowHeight)
end

local function PlaceIconAndBar(row, settings, hasIcon)
	local theme = Themes.Of(settings)
	local behind = theme.behind
	local iconSize = IconSize(settings, behind)
	-- full bars go all the way to the window's border
	local inset = behind and 0 or INSET
	local side = settings.iconsRight and 'RIGHT' or 'LEFT'
	row.icon:SetShown(hasIcon)
	row.icon:SetSize(iconSize, iconSize)
	row.icon:ClearAllPoints()
	row.icon:SetPoint(side, row, settings.iconsRight and -inset or inset, 0)

	local iconRoom = hasIcon and iconSize + (behind and 1 or INSET) or 0
	local left = inset + (settings.iconsRight and 0 or iconRoom)
	local right = inset + (settings.iconsRight and iconRoom or 0)
	row.words:SetPoint('TOPLEFT', left, 0)
	row.words:SetPoint('BOTTOMRIGHT', -right, 0)

	local tipRoom, fromRight = theme.tipRoom or 0, settings.fillFromRight
	row.line:ClearAllPoints()
	row.line:SetPoint('LEFT', left + (fromRight and tipRoom or 0), 0)
	row.line:SetPoint('RIGHT', -right - (fromRight and 0 or tipRoom), 0)
	row.line:SetPoint('BOTTOM', 0, behind and 1 or 4)
	row.line:SetHeight(behind and settings.rowHeight - 2 or Pixel.Scale(settings.lineHeight))
	row.line:SetReverseFill(fromRight)
end

local function StyleEdge(lines, settings, isShown)
	DamageMeter.SizeLines(lines, settings.edgeSize)
	for _, line in ipairs(lines) do
		line:SetShown(isShown)
		line:SetColorTexture(unpack(settings.edgeColor))
	end
end

-- the tip sits on whichever end the bar grows to
local function StyleArt(row, theme, fromRight)
	row.art:SetShown(theme.art ~= nil)
	row.tip:SetShown(theme.art ~= nil)
	if not theme.art then return end

	local fill = row.line:GetStatusBarTexture()
	local left, right, side = 0, 1, 'RIGHT'
	if fromRight then left, right, side = 1, 0, 'LEFT' end
	row.art:SetTexture(theme.art)
	row.art:SetTexCoord(left, right, 0, 1)
	row.art:SetAllPoints(fill)
	row.tip:SetTexture(theme.tip)
	row.tip:SetTexCoord(left, right, 0, 1)
	row.tip:SetPoint('TOP', fill, 'TOP' .. side)
	row.tip:SetPoint('BOTTOM', fill, 'BOTTOM' .. side)
end

function DamageMeter.StyleFill(row, settings, texture)
	row.line:SetStatusBarTexture(texture)
	row.track:SetColorTexture(unpack(settings.trackColor))
	StyleArt(row, Themes.Of(settings), settings.fillFromRight)
end

local function StyleBar(row, settings, hasIcon)
	PlaceIconAndBar(row, settings, hasIcon)
	StyleEdge(row.barEdge, settings, settings.edges)
	StyleEdge(row.iconEdge, settings, settings.edges and settings.edgeIcons and hasIcon)
	local behind = Themes.Of(settings).behind
	DamageMeter.StyleFill(row, settings, behind and BUI.Tools.ResolveBarTexture(settings.texture) or Widget.WHITE)
end

-- the total bar is everyone, so that one has no icon. it moves to another row when somebody joins
local function ShowIcon(row, settings, isShown)
	if row.hasIcon == isShown then return end
	row.hasIcon, row.isPainted = isShown, false
	StyleBar(row, settings, isShown)
end

-- the same as the names until you pick another one
local function NumberSize(settings)
	return settings.numberSize or settings.textSize
end

function DamageMeter.RowOffset(position, settings)
	local down = (position - 1) * DamageMeter.RowStep(settings)
	return settings.growUp and down or -down
end

local function PlaceRow(row, position, settings, body)
	local side = settings.growUp and 'BOTTOM' or 'TOP'
	local offset = DamageMeter.RowOffset(position, settings)
	row:ClearAllPoints()
	row:SetPoint(side .. 'LEFT', body, 0, offset)
	row:SetPoint(side .. 'RIGHT', body, 0, offset)
	row:SetHeight(settings.rowHeight)
end

function Window:StyleRow(row, position)
	local settings = self:Settings()
	-- the bar itself gets its look once we know what goes on it
	row.hasIcon = nil
	PlaceRow(row, position, settings, self.body)
	ApplyFont(row.name, settings.textSize, settings)
	local numberSize = NumberSize(settings)
	for _, column in ipairs(COLUMNS) do
		row[column.name]:SetWidth(numberSize * column.width)
		ApplyFont(row[column.name], numberSize, settings)
	end
end

local function ShownColumns(kind, settings, span)
	-- what killed them, and when. overall has no times
	if kind.times then return { amount = true, rate = span ~= 'overall' } end
	-- a count has nothing per second, so its number always shows
	if not kind.rates then return { amount = true, share = settings.showShare } end
	return { amount = settings.showAmount, rate = settings.showRate, share = settings.showShare }
end

-- text on a bar stays 6 inside it. the icon touches its border, so on the other side the text goes out to the border too
local function TextGap(settings, side)
	if not Themes.Of(settings).behind then return end
	local iconSide = settings.iconsRight and 'RIGHT' or 'LEFT'
	if settings.icons and side ~= iconSide then return 1 end
	return 6
end

local function PlaceText(row, text, side, offset, gap)
	if gap then
		text:SetPoint(side, row.words, side, offset + (side == 'LEFT' and gap or -gap), 0)
	else
		text:SetPoint('BOTTOM' .. side, row.line, 'TOP' .. side, offset, 3)
	end
end

-- a spell needs more room than a number, so with deaths it gets half the row
local function SplitRow(row, middle, behind)
	if behind then
		row.name:SetPoint('RIGHT', row.words, 'CENTER', middle - 4, 0)
		row.amount:SetPoint('LEFT', row.words, 'CENTER', middle, 0)
	else
		row.name:SetPoint('BOTTOMRIGHT', row.line, 'TOP', middle - 4, 3)
		row.amount:SetPoint('BOTTOMLEFT', row.line, 'TOP', middle, 3)
	end
end

function Window:PlaceRowColumns(row, kindName)
	local settings = self:Settings()
	local kind, behind = Fights.KINDS[kindName], Themes.Of(settings).behind
	local shown = ShownColumns(kind, settings, self:Span())
	row.columns = shown
	local leftGap, rightGap = TextGap(settings, 'LEFT'), TextGap(settings, 'RIGHT')
	local used, numberSize = 0, NumberSize(settings)
	for _, column in ipairs(COLUMNS) do
		local text = row[column.name]
		ShowText(text, shown[column.name] == true)
		if shown[column.name] then
			text:ClearAllPoints()
			PlaceText(row, text, 'RIGHT', -used, rightGap)
			used = used + numberSize * column.width
		end
	end

	row.name:ClearAllPoints()
	PlaceText(row, row.name, 'LEFT', 0, leftGap)
	PlaceText(row, row.name, 'RIGHT', -used - 4, rightGap)
	if kind.times then SplitRow(row, -numberSize * 2, behind) end

	-- the number it sorts by is the main one, unless it's the only one
	row.main, row.other = row.amount, row.rate
	if (kind.byRate and shown.rate) or not shown.amount then row.main, row.other = row.rate, row.amount end
	row.isPainted = false
end

function Window:PlaceColumns(kind)
	self.placedKind, self.placedSpan = kind, self:Span()
	for _, row in ipairs(self.rows) do self:PlaceRowColumns(row, kind) end
end

local function PaintPicture(icon, picture)
	icon:SetTexture(picture)
	icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
end
DamageMeter.PaintPicture = PaintPicture

local function PaintClass(icon, class)
	local atlas = class and GetClassAtlas(class)
	if atlas and C_Texture.GetAtlasInfo(atlas) then
		icon:SetAtlas(atlas)
		return
	end
	-- no class means it's a monster
	icon:SetTexture(BUILib.GetLibMedia('skull'))
	icon:SetTexCoord(0, 1, 0, 1)
end

local function PaintSpec(icon, spec, class)
	-- can't look inside a secret one, just show it
	if IsSecret(spec) or (spec and spec ~= 0) then
		PaintPicture(icon, spec)
	else
		PaintClass(icon, class)
	end
end

DamageMeter.PaintSpec = PaintSpec

function DamageMeter.PaintEntry(icon, kind, spell)
	if kind.units then
		local unit = spell.combatSpellDetails
		PaintSpec(icon, unit.specIconID, unit.unitClassFilename)
	else
		PaintPicture(icon, C_Spell.GetSpellTexture(spell.spellID))
	end
end

local function PaintBar(row, settings, opacity, red, green, blue)
	local alpha = (opacity or settings.barOpacity) / 100
	row.line:SetStatusBarColor(red, green, blue, Themes.Of(settings).art and 0 or alpha)
	row.art:SetVertexColor(red, green, blue, alpha)
	row.tip:SetVertexColor(red, green, blue, alpha)
end

function DamageMeter.PaintFill(row, settings, class, isMe)
	if isMe and settings.ownBar then return PaintBar(row, settings, settings.ownOpacity, unpack(settings.ownColor, 1, 3)) end
	if settings.classBars then return PaintBar(row, settings, nil, ClassColor(class):GetRGB()) end
	PaintBar(row, settings, nil, unpack(settings.barColor, 1, 3))
end

local function ColorText(text, classColor, own)
	if classColor then
		text:SetTextColor(classColor:GetRGB())
	else
		text:SetTextColor(unpack(own))
	end
end

-- the total bar is everyone, so it has no class color
local function PaintWords(row, settings, color)
	ColorText(row.name, settings.classNames and color, settings.nameColor)
	ColorText(row.main, settings.classNumber and color, settings.numberColor)
	ColorText(row.other, settings.classSmallNumbers and color, settings.smallNumberColor)
	ColorText(row.share, settings.classSmallNumbers and color, settings.smallNumberColor)
end

-- mostly the same class as last time, so there's nothing to paint
local function PaintRow(row, settings, class, isMe)
	if row.isPainted and row.paintedClass == class and row.paintedMe == isMe then return end
	row.isPainted, row.paintedClass, row.paintedMe = true, class, isMe
	DamageMeter.PaintFill(row, settings, class, isMe)
	PaintWords(row, settings, ClassColor(class))
end

local function ShowName(row, settings, rank, name)
	Write(row.name, settings.ranks and ('%d. %s'):format(rank, name) or name)
end

local function FillPlayer(row, settings, source, rank)
	row.source = source
	if settings.icons then
		local icon = source.isSaved and DamageMeter.Runs.SpecIcon(source) or source.specIconID
		PaintSpec(row.icon, icon, source.classFilename)
	end
	ShowName(row, settings, rank, settings.realms and source.name or Ambiguate(source.name, 'short'))
	PaintRow(row, settings, source.classFilename, source.isLocalPlayer)
end

local function FillSpell(row, settings, kind, spell, rank, class)
	if settings.icons then DamageMeter.PaintEntry(row.icon, kind, spell) end
	ShowName(row, settings, rank, Fights.SpellName(spell))
	PaintRow(row, settings, kind.units and spell.combatSpellDetails.unitClassFilename or class)
end

function Window:FillRow(row, entry, rank, most, total)
	local settings, kind = self:Settings(), self:Kind()
	ShowIcon(row, settings, settings.icons)
	if self.player then
		FillSpell(row, settings, Fights.KINDS[kind], entry, rank, self.player.class)
	else
		FillPlayer(row, settings, entry, rank)
	end

	local measure, isLonger, columns = Fights.Measure(kind, entry), settings.longNumbers, row.columns
	if columns.amount then Write(row.amount, Fights.Amount(kind, entry, isLonger)) end
	if columns.rate then Write(row.rate, Fights.Rate(kind, entry, isLonger)) end
	if columns.share then Write(row.share, Fights.Share(measure, total)) end

	local smoothing = Enum.StatusBarInterpolation
	row.line:SetMinMaxValues(0, most)
	row.line:SetValue(measure, settings.smooth and smoothing.ExponentialEaseOut or smoothing.Immediate)
	row:Show()
end

-- no rate mid-fight, the game won't let us add those up
function Window:FillTotal(row, amount, rate)
	local settings = self:Settings()
	ShowIcon(row, settings, false)
	row.source, row.isPainted = nil, false
	Write(row.name, 'Total')
	Write(row.amount, Fights.Short(amount, settings.longNumbers))
	Write(row.rate, rate and Fights.PerSecond(amount, rate, settings.longNumbers) or '')
	Write(row.share, '')
	PaintBar(row, settings, settings.totalOpacity, unpack(settings.totalColor, 1, 3))
	PaintWords(row, settings)
	row.line:SetMinMaxValues(0, 1)
	row.line:SetValue(1)
	row:Show()
end
