local _, BUI = ...

local LibCustomGlow = LibStub('LibCustomGlow-1.0')

local GlowManager = {}
BUI.GlowManager = GlowManager

GlowManager.STYLES = { pixel = true, autocast = true, button = true, proc = true }

local FIELDS = { pixel = '_PixelGlow', autocast = '_AutoCastGlow', button = '_ButtonGlow', proc = '_ProcGlow' }
local POOLS = { pixel = 'GlowFramePool', autocast = 'GlowFramePool', button = 'ButtonGlowPool', proc = 'ProcGlowPool' }
local LEAST_SPEED = 0.01

local procSettings = { xOffset = 0, yOffset = 0 }

local START = {
	pixel = function(frame, color, speed, lines, thickness, key, layer, length)
		LibCustomGlow.PixelGlow_Start(frame, color, lines, speed * 0.25, length, thickness, 0, 0, false, key, layer)
	end,
	autocast = function(frame, color, speed, lines, _, key, layer)
		LibCustomGlow.AutoCastGlow_Start(frame, color, lines, speed * 0.125, 1, 0, 0, key, layer)
	end,
	button = function(frame, color, speed, _, _, _, layer)
		LibCustomGlow.ButtonGlow_Start(frame, color, speed ~= 1 and speed or nil, layer)
	end,
	proc = function(frame, color, speed, _, _, key, layer, _, startAnim)
		procSettings.color = color
		procSettings.duration = 1 / speed
		procSettings.key = key
		procSettings.frameLevel = layer
		procSettings.startAnim = startAnim or false
		LibCustomGlow.ProcGlow_Start(frame, procSettings)
	end,
}

-- by name, a newer library swaps the functions out
local STOP = { pixel = 'PixelGlow_Stop', autocast = 'AutoCastGlow_Stop', button = 'ButtonGlow_Stop', proc = 'ProcGlow_Stop' }

function GlowManager.PixelLength(width, height, lines)
	if width < 1 or height < 1 then return nil end
	return math.min(math.floor((width + height) * (2 / lines - 0.1)), width, height)
end

-- another addon can bring a newer glow library mid-session. it starts with new pools
-- and won't stop what the old one started, so we do that ourselves
local function DropOrphan(frame, style, key)
	local field = FIELDS[style]
	if style ~= 'button' then field = field .. (key or '') end
	local glow, pool = frame[field], LibCustomGlow[POOLS[style]]
	if not glow or not pool or pool:IsActive(glow) then return false end

	glow:SetScript('OnUpdate', nil)
	glow:Hide()
	frame[field] = nil
	return true
end

-- speed is in percent
function GlowManager.Start(frame, style, color, speed, lines, thickness, key, layer, length, startAnim)
	DropOrphan(frame, style, key)
	START[style](frame, color, math.max(speed / 100, LEAST_SPEED), lines, thickness, key, layer, length, startAnim)
end

function GlowManager.Stop(frame, style, key)
	if not DropOrphan(frame, style, key) then LibCustomGlow[STOP[style]](frame, key) end
end
