local BUILib = LibStub('BUILib')
local Motion = BUILib.Motion
local Toast = BUILib.Toast
local Widget = BUILib.Widget

local TOAST = { width = 320, padding = 14, top = 11, line = 2, lineInset = 6, dot = 8, dotGap = 10, gap = 8, edge = 16, stays = 5 }

local COLORS = {
	fill = { 0.06, 0.07, 0.08, 0.96 },
	edge = { 0.2, 0.22, 0.26, 0.85 },
	title = { 0.95, 0.95, 0.97, 1 },
	text = { 0.6, 0.6, 0.65, 1 },
	track = { 1, 1, 1, 0.06 },
	success = { 0.3, 0.85, 0.45 },
	error = { 0.95, 0.3, 0.3 },
	warning = { 0.95, 0.65, 0.2 },
	info = { 0.3, 0.65, 0.95 },
}

-- oldest at the bottom
local stack = {}

local function PlaceStack()
	for index, toast in ipairs(stack) do
		local below, side, x, y = toast.host, 'BOTTOM', TOAST.edge, TOAST.edge
		if index > 1 then below, side, x, y = stack[index - 1], 'TOP', 0, TOAST.gap end
		toast:ClearAllPoints()
		toast:SetPoint('BOTTOMRIGHT', below, side .. 'RIGHT', -x, y)
		if toast.isWide then toast:SetPoint('BOTTOMLEFT', below, side .. 'LEFT', x, y) end
	end
end

local function Remove(toast)
	toast:Hide()
	toast:SetParent(nil)
	tDeleteItem(stack, toast)
	PlaceStack()
end

local function Dismiss(toast)
	if toast.isLeaving then return end
	toast.isLeaving = true
	toast:SetScript('OnUpdate', nil)
	Motion.To(toast, 'alpha', 0, 0.3, { onComplete = Remove })
end

local function ShrinkLine(toast)
	local progress = (GetTime() - toast.shownAt) / TOAST.stays
	if progress >= 1 then return Dismiss(toast) end
	toast.line:SetWidth(math.max(1, (toast:GetWidth() - TOAST.padding * 2) * (1 - progress)))
end

local function StartLine(toast)
	toast.shownAt = GetTime()
	toast:SetScript('OnUpdate', ShrinkLine)
end

local function Line(toast, subLayer, red, green, blue, alpha)
	local line = toast:CreateTexture(nil, 'ARTWORK', nil, subLayer)
	line:SetTexture(Widget.WHITE)
	line:SetVertexColor(red, green, blue, alpha)
	line:SetPoint('BOTTOMLEFT', TOAST.padding, TOAST.lineInset)
	line:SetHeight(TOAST.line)
	return line
end

local function Text(toast, text, size, color)
	local label = toast:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(label, BUILib.Font, size, '')
	label:SetJustifyH('LEFT')
	label:SetWordWrap(false)
	label:SetText(text)
	label:SetTextColor(unpack(color))
	return label
end

local function NewToast(host, title, text, color)
	local red, green, blue = unpack(color)
	local toast = CreateFrame('Button', nil, host)
	toast:SetSize(TOAST.width, TOAST.top + 12 + (text and 15 or 0) + 8 + TOAST.line + TOAST.lineInset)
	toast:SetFrameStrata(host:GetFrameStrata())
	toast:SetFrameLevel(host:GetFrameLevel() + 100)
	toast:SetScript('OnClick', Dismiss)
	Widget.DrawCardShape(toast, 8, COLORS.fill, COLORS.edge, 'BACKGROUND', 0, 0)

	local dot = toast:CreateTexture(nil, 'ARTWORK')
	dot:SetTexture(BUILib.GetLibMedia('smoothdisc'))
	dot:SetSize(TOAST.dot, TOAST.dot)
	dot:SetPoint('TOPLEFT', TOAST.padding, -(TOAST.top + 3))
	dot:SetVertexColor(red, green, blue, 1)

	local titleText = Text(toast, title, 12, COLORS.title)
	titleText:SetPoint('TOPLEFT', TOAST.padding + TOAST.dot + TOAST.dotGap, -TOAST.top)
	titleText:SetPoint('TOPRIGHT', -TOAST.padding, -TOAST.top)
	if text then
		local below = Text(toast, text, 11, COLORS.text)
		below:SetPoint('TOPLEFT', titleText, 'BOTTOMLEFT', 0, -4)
		below:SetPoint('TOPRIGHT', titleText, 'BOTTOMRIGHT', 0, -4)
	end

	Line(toast, 0, unpack(COLORS.track)):SetPoint('BOTTOMRIGHT', -TOAST.padding, TOAST.lineInset)
	toast.line = Line(toast, 1, red, green, blue, 0.9)
	toast.host = host
	return toast
end

local function Show(color, title, text, settings)
	local host = settings and settings.parent or BUILib.popupParent or UIParent
	local toast = NewToast(host, title, text, color)
	toast.isWide = settings and settings.style == 'bar'
	table.insert(stack, toast)
	PlaceStack()

	toast.line:SetWidth(toast:GetWidth() - TOAST.padding * 2)
	Motion.To(toast, 'alpha', 1, 0.2, { from = 0, onComplete = StartLine })
end

function Toast.Success(title, text, settings)
	Show(COLORS.success, title, text, settings)
end

function Toast.Error(title, text, settings)
	Show(COLORS.error, title, text, settings)
end

function Toast.Warning(title, text, settings)
	Show(COLORS.warning, title, text, settings)
end

function Toast.Info(title, text, settings)
	Show(COLORS.info, title, text, settings)
end
