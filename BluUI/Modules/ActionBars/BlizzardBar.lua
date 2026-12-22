local _, BUI = ...

local ActionBars = BUI.ActionBars

-- Blizzard's own micro menu, bags and extra button, sat inside one of our bars
local BlizzardBar = {}
BlizzardBar.__index = BlizzardBar

-- needs key, frameName, Frame, Retake, Release and InstallHooks
function ActionBars.NewBlizzardBar(blizzardBar)
	return setmetatable(blizzardBar, BlizzardBar)
end

function ActionBars.Bounds(frames)
	local left, right, top, bottom = math.huge, -math.huge, -math.huge, math.huge
	for _, frame in ipairs(frames) do
		local frameLeft, frameBottom, width, height = frame:GetRect()
		if frameLeft then
			left, right = math.min(left, frameLeft), math.max(right, frameLeft + width)
			bottom, top = math.min(bottom, frameBottom), math.max(top, frameBottom + height)
		end
	end
	if left == math.huge then return nil end
	return left, right, top, bottom
end

function BlizzardBar:Settings()
	return ActionBars.GetBarSettings(self.key)
end

function BlizzardBar:Hidden()
	return self:Settings().hidden and BUI.IsModuleEnabled('actionBars')
end

function BlizzardBar:Enabled()
	local barSettings = self:Settings()
	return barSettings.enabled and not barSettings.hidden and BUI.IsModuleEnabled('actionBars')
end

function BlizzardBar:Owned()
	return self.bar ~= nil and self.Frame():GetParent() == self.bar.header
end

function BlizzardBar:Active()
	return self.bar ~= nil and not self.applying and self:Enabled()
end

-- our own moves fire the hooks too, this keeps them from chasing their tail
function BlizzardBar:Apply(task)
	self.applying = true
	task()
	self.applying = false
end

function BlizzardBar:Hold()
	local frame, header = self.Frame(), self.bar.header
	frame:SetParent(header)
	frame:ClearAllPoints()
	frame:SetPoint('TOPLEFT', header)
	frame:SetFrameLevel(header:GetFrameLevel() + 1)
	frame:SetAlpha(1)
	frame:Show()

	BUI.Pixel.SetScale(header, self:Settings().scale / 100)
	header:Show()
end

function BlizzardBar:SyncHover()
	local frames = { self.Frame():GetChildren() }
	frames[#frames + 1] = self.Frame()
	ActionBars.HookFadeFrames(self.bar, frames)
end

-- the Edit Mode box around it
function BlizzardBar:MuteSelection(muted)
	local selection = self.Frame().Selection
	if not selection then return end

	selection:SetAlpha(muted and 0 or 1)
	selection:EnableMouse(not muted)
end

-- everything click through has to reach
function BlizzardBar:MouseFrames()
	return { self.Frame():GetChildren() }
end

function BlizzardBar:GiveBack()
	if not self:Owned() then return end

	self:Release()
	self:MuteSelection(false)
	self.bar.header:Hide()
	if self.bar.mouse == 'hover' then
		for _, frame in ipairs(self:MouseFrames()) do frame:EnableMouse(true) end
	end
	self.bar.mouse = nil
end

function BlizzardBar:Hide()
	local frame = self.Frame()
	self:GiveBack()
	if not self.hideHooked then
		self.hideHooked = true
		frame:HookScript('OnShow', function()
			if self:Hidden() then frame:Hide() end
		end)
	end
	frame:Hide()
end

function BlizzardBar:Build()
	self.bar = ActionBars.NewBar({
		key = self.key,
		frameName = self.frameName,
		MouseFrames = function() return self:MouseFrames() end,
	})
	self:InstallHooks()
end

function BlizzardBar:Refresh()
	if self:Hidden() then return self:Hide() end
	if self.hideHooked and not self.Frame():IsShown() then self.Frame():Show() end
	if not self:Enabled() then return self:GiveBack() end

	if not self.bar then self:Build() end
	self:Retake()
	self:MuteSelection(true)
	self:SyncHover()
	ActionBars.ApplyBarMouse(self.bar)
end
