local _, BUI = ...

local Dragging = BUI.Dragging
local Pixel = BUI.Pixel

local Auras = {}
BUI.Auras = Auras

local FADE_SECONDS = 0.4

local TextAlert = {}

function TextAlert:Style(size, font, color)
	Pixel.ApplyFont(self.text, size, BUI.GetFontByName(font))
	self.text:SetTextColor(color.r, color.g, color.b, color.a)
end

-- some room around the text so there's something to grab
function TextAlert:Fit()
	self:SnapSize(self.text:GetStringWidth() + 40, self.text:GetStringHeight() + 20)
end

function TextAlert:Hold()
	if self.fadeTimer then self.fadeTimer:Cancel() end
	UIFrameFadeRemoveFrame(self)
	self:SetAlpha(1)
	self:Show()
end

function TextAlert:ShowFor(seconds)
	self:Hold()
	self.fadeTimer = C_Timer.NewTimer(seconds, function()
		UIFrameFade(self, { mode = 'OUT', timeToFade = FADE_SECONDS, startAlpha = 1, endAlpha = 0, finishedFunc = self.Hide, finishedArg1 = self })
	end)
end

-- plain Hide isn't enough, a fade that's still waiting brings it back
function TextAlert:Stop()
	if self.fadeTimer then self.fadeTimer:Cancel() end
	UIFrameFadeRemoveFrame(self)
	self:Hide()
end

-- health can be secret, the curve makes an alpha out of it without us looking
function TextAlert:ShowBelow(unit, threshold)
	local _, _, _, alpha = UnitHealthPercent(unit, false, BUI.Tools.ThresholdAlphaCurve(threshold)):GetRGBA()
	self:SetAlpha(alpha)
end

function Auras.CreateTextAlert(name, width, height)
	local alert = Mixin(CreateFrame('Frame', name, UIParent), TextAlert)
	alert:SnapSize(width, height)
	alert:SetFrameStrata('HIGH')
	alert:Hide()
	alert.text = alert:CreateFontString(nil, 'OVERLAY')
	-- SetText errors out when there's no font yet
	Pixel.ApplyFont(alert.text, 28)
	alert.text:SetPoint('CENTER')
	return alert
end

-- gateway and key re-roll are drawn by the buff tracking display
function Auras.CreateTextTracker(options)
	local tracker = BUI.BuffTracking.Display.CreateTracker({
		settingsKey = options.settings,
		frameName = options.frameName,
		getStacks = function() return options.IsReady() and 1 or 0 end,
		isActive = options.IsActive,
		getText = options.Text,
		selfDriven = true,
		interval = 0.5,
	})
	local Refresh = tracker.Refresh
	function tracker.Refresh()
		options.WatchEvents()
		Refresh()
	end
	tracker.Refresh()
	return tracker
end

local alerts = {}

-- lock says where the locked setting lives, leave it out if it can't be unlocked here
function Auras.Add(key, alert, lock)
	alert.lock = lock
	alerts[#alerts + 1] = alert
	BUI.Events:OnLogin('Auras.' .. key, alert.Refresh, 'auras')
	if not lock then return end

	function alert.IsPlacing()
		return Dragging.HasSample(key) or not BUI.GetDB()[lock.settings][lock.key or 'locked']
	end
	if alert.SetLocked then return end

	function alert.SetLocked(locked)
		BUI.GetDB()[lock.settings][lock.key or 'locked'] = locked
		BUI.NotifyModuleChange(key)
		alert.Refresh()
	end
end

function Auras.RefreshAll()
	local moduleOn = BUI.IsModuleEnabled('auras')
	for _, alert in ipairs(alerts) do
		if moduleOn then
			alert.Refresh()
		elseif alert.Disable then
			alert.Disable()
		end
	end
end

function Auras.LockAll()
	local profile = BUI.GetDB()
	for _, alert in ipairs(alerts) do
		local lock = alert.lock
		if lock and not profile[lock.settings][lock.key or 'locked'] then alert.SetLocked(true) end
	end
end
