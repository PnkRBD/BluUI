local _, BUI = ...

local CastBar = BUI.CastBar
local Pixel = BUI.Pixel
local IsSecret = BUI.Tools.IsSecretValue

local TINT_ALPHA = 0.45
local GLOW_ALPHA = 0.15
-- spell = parts to cut the bar into, its length / time between ticks in the game's spell data
local CHANNEL_TICKS = {
	[234153] = 5, [755] = 5, [198590] = 5, [417537] = 3, [1257052] = 3, [1261153] = 4, [196447] = 15,
	[5143] = 4, [12051] = 6, [205021] = 8, [314791] = 4,
	[15407] = 6, [391403] = 4, [263165] = 3, [64843] = 4, [64901] = 4,
	[47757] = 2, [47758] = 2, [373129] = 2, [400171] = 2,
	[113656] = 4, [101546] = 3, [322729] = 3, [115175] = 8, [117952] = 4, [443028] = 4,
	[257044] = 6, [120360] = 15, [203415] = 6, [1261193] = 3,
	[198013] = 10, [212084] = 10,
	[356995] = 3, [370960] = 5,
	[740] = 6, [206931] = 3, [305485] = 5, [1223268] = 6,
	[291944] = 6, [20578] = 5,
}

local function PlaceLine(line, castbar, x)
	line:ClearAllPoints()
	line:SetPoint('TOP', castbar, 'TOPLEFT', x, 0)
	line:SetPoint('BOTTOM', castbar, 'BOTTOMLEFT', x, 0)
	line:Show()
end

function CastBar.PlaceChannelTicks(castbar)
	local count = castbar.tickCount
	if not count then return end
	for index = 1, count - 1 do
		PlaceLine(castbar.channelTicks[index], castbar, castbar:GetWidth() * index / count)
	end
end

function CastBar.HideChannelTicks(castbar)
	castbar.tickCount = nil
	for _, tick in ipairs(castbar.channelTicks) do tick:Hide() end
end

function CastBar.ShowChannelTicks(castbar, settings)
	CastBar.HideChannelTicks(castbar)
	if not settings.channelTicks or not castbar.channeling or IsSecret(castbar.spellID) then return end
	local count = CHANNEL_TICKS[castbar.spellID]
	if not count then return end

	for index = 1, count - 1 do
		local tick = castbar.channelTicks[index] or castbar:CreateTexture(nil, 'OVERLAY', nil, 3)
		castbar.channelTicks[index] = tick
		tick:SetColorTexture(unpack(settings.channelTickColor))
		tick:SetWidth(Pixel.PixelSize(settings.channelTickWidth))
	end
	castbar.tickCount = count
	CastBar.PlaceChannelTicks(castbar)
end

local function StageColor(settings, stage)
	return settings.stageColors[stage] or settings.barColor
end

local function CreatePip(castbar)
	local pip = CreateFrame('Frame', nil, castbar)
	pip:SetFrameLevel(castbar:GetFrameLevel() + 5)
	pip.line = pip:CreateTexture(nil, 'OVERLAY')
	pip.line:SetAllPoints()
	pip.glow = pip:CreateTexture(nil, 'OVERLAY', nil, -1)
	return pip
end

local function PlacePip(castbar, index, x, settings)
	local pip = castbar.Pips[index] or CreatePip(castbar)
	castbar.Pips[index] = pip
	PlaceLine(pip, castbar, x)

	local width = settings.pipWidth
	local red, green, blue, alpha = unpack(settings.pipColor)
	pip:SetWidth(width)
	pip.line:SetColorTexture(red, green, blue, alpha)
	pip.glow:SetColorTexture(red, green, blue, GLOW_ALPHA)
	pip.glow:SetPoint('TOPLEFT', -(width + 1), 0)
	pip.glow:SetPoint('BOTTOMRIGHT', width + 1, 0)
	pip.glow:SetShown(settings.pipGlow)
end

local function PlaceTint(castbar, stage, x, width, settings)
	local tint = castbar.stageTints[stage] or castbar:CreateTexture(nil, 'BACKGROUND', nil, 1)
	castbar.stageTints[stage] = tint
	local red, green, blue, alpha = unpack(StageColor(settings, stage))
	tint:SetTexture(castbar:GetStatusBarTexture():GetTexture())
	tint:SetVertexColor(red, green, blue, (alpha or 1) * TINT_ALPHA)
	tint:SetPoint('TOPLEFT', castbar, 'TOPLEFT', x, 0)
	tint:SetSize(width, castbar:GetHeight())
	tint:Show()
end

-- oUF calls this when an empowered cast starts
-- shares are parts of the whole cast, the last one is the hold after the final stage
local function PlaceStages(castbar, shares)
	CastBar.HideStages(castbar)
	local settings = CastBar.GetSettings('player')
	local width = castbar:GetWidth()
	local seconds = castbar.endTime - castbar.startTime
	local stages = #shares - 1
	local share = 0
	for stage = 1, stages do
		local x = share * width
		share = share + shares[stage]
		castbar.stageEnds[stage] = castbar.startTime + share * seconds
		if stage < stages then PlacePip(castbar, stage, share * width, settings) end
		if settings.stageColorsEnabled and settings.stageColorBackground then
			PlaceTint(castbar, stage, x, shares[stage] * width, settings)
		end
	end
end

function CastBar.AddStages(castbar)
	castbar.Pips = {}
	castbar.stageTints = {}
	castbar.stageEnds = {}
	castbar.UpdatePips = PlaceStages
end

function CastBar.HideStages(castbar)
	if not castbar.stageTints then return end
	wipe(castbar.stageEnds)
	for _, tint in ipairs(castbar.stageTints) do tint:Hide() end
end

local function PaintStage(castbar, stage)
	castbar:SetStatusBarColor(unpack(StageColor(CastBar.GetSettings('player'), stage)))
	if stage == #castbar.stageEnds then return end
	local wait = math.max(0, castbar.stageEnds[stage] - GetTime())
	castbar.stageTimer = C_Timer.NewTimer(wait, function() PaintStage(castbar, stage + 1) end)
end

function CastBar.StopStageColors(castbar)
	if castbar.stageTimer then castbar.stageTimer:Cancel() end
end

function CastBar.StartStageColors(castbar, settings)
	CastBar.StopStageColors(castbar)
	if castbar.empowering and settings.stageColorsEnabled and not settings.stageColorBackground then PaintStage(castbar, 1) end
end
