local _, BUI = ...
local IsSecret = BUI.Tools.IsSecretValue

local Skin = BUI.Skinning

local WIDTH, HEIGHT = 300, 20
local SAMPLE_ICON = 'Interface/Icons/INV_Misc_Bag_10'

local entries = {}
local order = {}

local ToastAnchors = {}
Skin.ToastAnchors = ToastAnchors

local function Saved(entry)
	if entry.config then return entry.config() end

	local skinning = BUI.GetDB().skinning
	skinning.toastAnchors = skinning.toastAnchors or {}
	local all = skinning.toastAnchors
	all[entry.key] = all[entry.key] or {}
	return all[entry.key]
end

local function EntryPoint(entry)
	local point = entry.point
	if type(point) == 'function' then return point() end
	return point
end

-- blizzard hides frame positions from us now and then, so nil means "no idea where it is"
local function ScreenOffset(frame, point)
	local x, y = frame:GetCenter()
	if not x or IsSecret(x) or IsSecret(y) then return end

	if point == 'BOTTOM' then
		local bottom = frame:GetBottom()
		if IsSecret(bottom) then return end
		y = bottom + HEIGHT / 2
	elseif point == 'TOP' then
		local top = frame:GetTop()
		if IsSecret(top) then return end
		y = top - HEIGHT / 2
	end

	local parentX, parentY = UIParent:GetCenter()
	local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return x * ratio - parentX, y * ratio - parentY
end

local function SavePoints(entry)
	local frame = entry.target
	entry.points = {}
	for index = 1, frame:GetNumPoints() do
		local point, relativeTo, relativePoint, x, y = frame:GetPoint(index)
		entry.points[index] = { point, relativeTo or UIParent, relativePoint, x, y }
	end
end

local function RestorePoints(entry)
	local frame = entry.target
	frame:ClearAllPoints()
	if #entry.points == 0 then
		frame:SetAllPoints(UIParent)
		return
	end
	for _, point in ipairs(entry.points) do frame:SetPoint(unpack(point)) end
end

local function PlaceAnchor(entry)
	local anchor, saved = entry.anchor, Saved(entry)
	local x, y
	if saved.positioned then
		x, y = saved.posX, saved.posY
	elseif entry.followFrame then
		x, y = ScreenOffset(entry.target, EntryPoint(entry))
	end

	anchor:ClearAllPoints()
	if x or saved.positioned then
		anchor:SetPoint('CENTER', UIParent, 'CENTER', x, y)
	else
		anchor:SetPoint('BOTTOM', UIParent, 'BOTTOM', 0, entry.defaultY)
	end
end

local function PlaceFrame(entry)
	if not entry.pinned and not Saved(entry).positioned then return end

	local frame, anchor = entry.target, entry.anchor
	if InCombatLockdown() and frame:IsProtected() then return end

	if entry.apply then
		entry.apply(frame, anchor)
		return
	end
	local point = EntryPoint(entry)
	frame:ClearAllPoints()
	frame:SetPoint(point, anchor, point, 0, 0)
end

local function Place(entry)
	PlaceAnchor(entry)
	PlaceFrame(entry)
end

local function SaveDrag(entry)
	local anchor, saved = entry.anchor, Saved(entry)
	anchor:StopMovingOrSizing()
	saved.posX, saved.posY = ScreenOffset(anchor, 'CENTER')
	saved.positioned = true
	Place(entry)
end

local function Reset(entry)
	Saved(entry).positioned = false
	if not entry.pinned then RestorePoints(entry) end
	Place(entry)
end

local function Center(entry)
	local saved = Saved(entry)
	if not saved.positioned then
		local _, y = ScreenOffset(entry.anchor, 'CENTER')
		saved.posY = y
	end
	saved.posX = 0
	saved.positioned = true
	Place(entry)
end

local function Lock(entry)
	ToastAnchors.SetUnlocked(entry.key, false)
	local window = BUI.PageEngine.window
	if window then window:Repaint() end
end

local function SampleShell(parent, width, height)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetSize(width, height)
	Skin.TipShell(frame)

	local icon = frame:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(44, 44)
	icon:SetPoint('LEFT', 10, 0)
	icon:SetTexture(SAMPLE_ICON)
	Skin.SquareIcon(frame, icon)
	return frame, icon
end

local function SampleText(frame, kind, text)
	local fontString = frame:CreateFontString(nil, 'OVERLAY')
	Skin.TipFont(fontString, kind)
	fontString:SetText(text)
	return fontString
end

local SAMPLES = {}

function SAMPLES.toast(parent)
	local frame, icon = SampleShell(parent, 280, 64)
	local title = SampleText(frame, 'title', 'You received')
	title:SetPoint('TOPLEFT', icon, 'TOPRIGHT', 12, -4)
	SampleText(frame, 'body', 'Sample Item'):SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -4)
	return frame
end

function SAMPLES.bonus(parent)
	local frame, icon = SampleShell(parent, 300, 72)

	local roll = CreateFrame('Button', nil, frame)
	roll:SetSize(60, 22)
	roll:SetPoint('RIGHT', -10, 0)
	Skin.TipButton(roll)
	roll:SetText('Roll')
	roll:EnableMouse(false)

	local title = SampleText(frame, 'title', 'Bonus Roll')
	title:SetPoint('TOPLEFT', icon, 'TOPRIGHT', 12, -6)

	local body = SampleText(frame, 'body', 'Spend a seal to roll again')
	body:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -4)
	body:SetPoint('RIGHT', roll, 'LEFT', -8, 0)
	body:SetJustifyH('LEFT')
	body:SetWordWrap(false)

	local timer = BUI.Painter.Fill(frame:CreateTexture(nil, 'OVERLAY'), 'skinTitle')
	timer:SetPoint('BOTTOMLEFT', 1, 1)
	timer:SetSize(150, 2)
	return frame
end

local function DragAnchor(frame, entry)
	frame:RegisterForDrag('LeftButton')
	frame:SetScript('OnDragStart', function() entry.anchor:StartMoving() end)
	frame:SetScript('OnDragStop', function() SaveDrag(entry) end)
end

local function PointSample(entry)
	local point = EntryPoint(entry)
	entry.sampleFrame:ClearAllPoints()
	entry.sampleFrame:SetPoint(point, entry.anchor, entry.sampleRelativePoint or point, 0, 0)
end

local function Sample(entry)
	local anchor, caption = entry.anchor, entry.caption
	local build = SAMPLES[entry.sample] or entry.sample
	local sample = build(anchor)
	sample:SetFrameLevel(anchor:GetFrameLevel() + 1)
	sample:EnableMouse(true)
	DragAnchor(sample, entry)
	entry.sampleFrame = sample
	PointSample(entry)

	caption:ClearAllPoints()
	caption:SetSize(WIDTH, HEIGHT)
	caption:SetPoint('TOP', sample, 'BOTTOM', 0, -2)
end

local function CaptionButton(caption, text, rightOf, onClick)
	local button = CreateFrame('Button', nil, caption)
	button:SetSize(58, HEIGHT)
	button:SetPoint('RIGHT', rightOf, 'LEFT', -2, 0)

	local label = button:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	label:SetPoint('CENTER')
	label:SetText(text)

	button:SetScript('OnClick', onClick)
	button:SetScript('OnEnter', function() label:SetTextColor(1, 0.82, 0) end)
	button:SetScript('OnLeave', function() label:SetTextColor(1, 1, 1) end)
	return button
end

local function Caption(entry)
	local anchor = entry.anchor
	local caption = CreateFrame('Frame', nil, anchor)
	caption:SetAllPoints(anchor)
	caption:SetFrameLevel(anchor:GetFrameLevel() + 8)

	local fill = caption:CreateTexture(nil, 'BACKGROUND')
	fill:SetAllPoints(caption)
	fill:SetColorTexture(0, 0, 0, 0.7)

	local label = caption:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
	label:SetPoint('LEFT', 8, 0)
	label:SetText(entry.label)

	local close = CreateFrame('Button', nil, caption)
	close:SetSize(HEIGHT, HEIGHT)
	close:SetPoint('RIGHT', -2, 0)
	Skin.TipClose(close)
	close:SetScript('OnClick', function() Lock(entry) end)

	local reset = CaptionButton(caption, 'RESET', close, function() Reset(entry) end)
	CaptionButton(caption, 'CENTER', reset, function() Center(entry) end)
	return caption
end

local function Anchor(entry)
	local anchor = CreateFrame('Frame', 'BluUIToastAnchor_' .. entry.key, UIParent)
	anchor:SetSize(WIDTH, HEIGHT)
	anchor:SetFrameStrata('HIGH')
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	anchor:EnableMouse(false)
	DragAnchor(anchor, entry)
	anchor:Hide()
	return anchor
end

local function Install(entry)
	local frame = entry.frame()
	if not frame then return end

	entry.target = frame
	if not entry.pinned then SavePoints(entry) end
	entry.anchor = Anchor(entry)
	entry.caption = Caption(entry)
	PlaceAnchor(entry)

	local function Reapply() PlaceFrame(entry) end
	frame:HookScript('OnShow', Reapply)
	entry.hooks(Reapply, entry.anchor)
	PlaceFrame(entry)
end

function ToastAnchors.Register(entry)
	entries[entry.key] = entry
	table.insert(order, entry)
end

function ToastAnchors.SetUnlocked(key, value)
	local entry = entries[key]
	local anchor = entry.anchor
	if not anchor then return end

	entry.unlocked = value
	if value then PlaceAnchor(entry) end
	anchor:SetFrameStrata(value and 'TOOLTIP' or 'HIGH')
	anchor:EnableMouse(value)
	anchor:SetShown(value)
	if not entry.sampleFrame then Sample(entry) end
	entry.sampleFrame:SetShown(value)
end

function ToastAnchors.IsUnlocked(key)
	return entries[key].unlocked == true
end

function ToastAnchors.Places(frame)
	for _, entry in ipairs(order) do
		if entry.target == frame and (entry.pinned or Saved(entry).positioned) then return true end
	end
	return false
end

function ToastAnchors.Refresh(key)
	local entry = entries[key]
	if not entry.anchor then return end

	if entry.sampleFrame then PointSample(entry) end
	Place(entry)
end

BUI.Events:Once('PLAYER_LOGIN', 'Skin.ToastAnchors', function()
	for _, entry in ipairs(order) do Install(entry) end
end)
