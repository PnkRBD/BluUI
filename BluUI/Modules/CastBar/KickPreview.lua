local _, BUI = ...

local CastBar = BUI.CastBar

local DEMO = { seconds = 4, step = 0.03, readyAt = 0.6, icon = 136243 }
local FOREVER = 1e9

local demos = {}

function CastBar.IsPreviewingInterrupt(barType)
	return demos[barType] ~= nil
end

function CastBar.StopInterruptPreview(barType)
	local demo = demos[barType]
	if not demo then return end
	demos[barType] = nil
	demo.ticker:Cancel()
	CastBar.Hide(demo.castbar)
	demo.castbar.box:SetParent(demo.frame)
	CastBar.Apply(demo.frame)
end

local function Speak(settings, ready)
	if ready and settings.interruptTTS then BUI.TTS.Speak(settings.interruptTTSText) end
	if not ready and settings.interruptTTSSoon then BUI.TTS.Speak(settings.interruptTTSSoonText) end
end

local function PaintDemo(demo)
	local castbar, settings = demo.castbar, demo.settings
	local progress = demo.elapsed / DEMO.seconds
	local ready = progress >= DEMO.readyAt
	castbar:SetValue(progress)
	castbar:SetStatusBarColor(unpack(ready and settings.interruptReadyColor or settings.interruptOnCDColor))
	castbar.Text:SetText(ready and 'Can Interrupt!' or 'Interrupt on CD')
	castbar.Time:SetFormattedText('%.1f', DEMO.seconds - demo.elapsed)
	castbar.kick.line:SetShown(not ready and settings.interruptTick)
	castbar.kick.window:SetShown(not ready and settings.interruptWindow)

	if demo.spokenReady == ready then return end
	demo.spokenReady = ready
	Speak(settings, ready)
end

local function StageDemo(castbar, settings)
	local box, kick = castbar.box, castbar.kick
	-- the unit frame is usually hidden while you're in the options
	box:SetParent(UIParent)
	box:SetFrameStrata('FULLSCREEN_DIALOG')
	box:Show()

	castbar.holdTime = FOREVER
	castbar:SetMinMaxValues(0, 1)
	castbar.Icon:SetTexture(DEMO.icon)
	castbar.Text:Show()
	castbar.Time:Show()
	castbar:Show()

	CastBar.PlaceKickMarks(castbar, settings, false)
	kick.castSoFar:SetMinMaxValues(0, 1)
	kick.castSoFar:SetValue(0)
	kick.cooldownLeft:SetMinMaxValues(0, 1)
	kick.cooldownLeft:SetValue(DEMO.readyAt)
	kick.line:SetAlpha(1)
	kick.window:SetAlpha(1)
end

function CastBar.PreviewInterrupt(barType)
	if InCombatLockdown() then return end
	CastBar.StopInterruptPreview(barType)
	local frame = BUI.UnitFrames[barType == 'boss' and 'boss1' or barType]
	if not frame then return end

	local castbar, settings = frame.Castbar, CastBar.GetSettings(barType)
	CastBar.Apply(frame)
	CastBar.Style(castbar, settings)
	CastBar.ForgetKicks(castbar)
	StageDemo(castbar, settings)

	local demo = { frame = frame, castbar = castbar, settings = settings, elapsed = 0 }
	demo.ticker = C_Timer.NewTicker(DEMO.step, function()
		demo.elapsed = demo.elapsed + DEMO.step
		if demo.elapsed >= DEMO.seconds then CastBar.StopInterruptPreview(barType) else PaintDemo(demo) end
	end)
	demos[barType] = demo
end
