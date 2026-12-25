local _, BUI = ...

local Pixel = BUI.Pixel
local DamageMeter = BUI.DamageMeter
local Window = DamageMeter.Window

local SINK_SPEED = 14

-- whole pixels only, or every line of text rounds its own way and they jiggle.
-- a new row needs a redraw, the pixels in between don't
local function StretchOne(window, stretch)
	local rows = window:VisibleRows()
	stretch = Pixel.Snap(stretch)
	window.stretch = stretch
	window:Resize()
	window.frame:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', window.stretchLeft, window.stretchBottom + window.lift * stretch)
	if window:VisibleRows() ~= rows then window:Draw() end
end

local function StretchAll(windows, stretch)
	for _, window in ipairs(windows) do StretchOne(window, stretch) end
	DamageMeter.MoveTools(DamageMeter.Rows(windows[1]))
end

local function CursorY(frame)
	local _, y = GetCursorPosition()
	return y / frame:GetEffectiveScale()
end

-- the setting, or the top of the screen if that comes first
local function Limit(windows)
	local settings = windows[1]:Settings()
	local limit = settings.stretchRows * DamageMeter.RowStep(settings)
	for _, window in ipairs(windows) do
		local room = UIParent:GetHeight() - Pixel.PixelSize(1) - (window.frame:GetTop() - (1 + window.lift) * window.stretch)
		limit = math.min(limit, room / (1 + window.lift))
	end
	-- rounded up it would touch the top
	return math.max(limit - limit % Pixel.PixelSize(1), 0)
end

local function FollowCursor(header)
	local window = header.window
	local stretch = math.clamp(CursorY(window.frame) - window.stretchFrom, 0, window.stretchLimit)
	if Pixel.Snap(stretch) ~= window.stretch then StretchAll(window.raised, stretch) end
end

local function Sink(header, elapsed)
	local window = header.window
	window.sinking = window.sinking * math.exp(-SINK_SPEED * elapsed)
	if window.sinking < 1 then
		window:DropStretch()
	elseif Pixel.Snap(window.sinking) ~= window.stretch then
		StretchAll(window.raised, window.sinking)
	end
end

-- they grow from the bottom, so pin that corner first
function Window:StartStretch()
	self.raised = DamageMeter.RaisedWith(self)
	for _, window in ipairs(self.raised) do
		local frame = window.frame
		window.header:SetScript('OnUpdate', nil)
		window.stretchLeft = frame:GetLeft()
		window.stretchBottom = frame:GetBottom() - window.lift * window.stretch
	end
	self.stretchLimit = Limit(self.raised)
	self.stretchFrom = CursorY(self.frame) - self.stretch

	for _, window in ipairs(self.raised) do
		window.frame:ClearAllPoints()
		window.frame:SetFrameStrata('MEDIUM')
	end
	StretchAll(self.raised, self.stretch)
	self.header.window = self
	self.header:SetScript('OnUpdate', FollowCursor)
end

-- the exact height lives in sinking, a rounded one would get stuck near the bottom
function Window:StopStretch()
	self.sinking = self.stretch
	self.header:SetScript('OnUpdate', Sink)
end

function Window:DropStretch()
	if not self.header:GetScript('OnUpdate') then return end
	self.header:SetScript('OnUpdate', nil)
	StretchAll(self.raised, 0)
	for _, window in ipairs(self.raised) do window.frame:SetFrameStrata('LOW') end
	DamageMeter.Place()
end
