local _, BUI = ...

local ipairs = ipairs

local Skin = BUI.Skinning

local recap = Skin.Define('deathrecap', {
	name = 'Death Recap',
	description = 'The window listing the blows that killed you.',
	icon = 'Interface/Icons/Ability_Rogue_FeignDeath',
	legacy = 'combatalerts',
})

recap.Window('DeathRecapFrame', {
	skin = function(frame)
		recap.FadeArt(frame)
		recap.Shell(frame)
		recap.Close(frame.CloseXButton)
		recap.Button(frame.CloseButton)
		Skin.TipFaceTree(frame, 2)
	end,
})

local timers = Skin.Define('mirrortimers', {
	name = 'Breath & Fatigue Timers',
	description = 'The breath, fatigue and feign death bars below the minimap.',
	icon = 'Interface/Icons/Spell_Shadow_DemonBreath',
	legacy = 'combatalerts',
})

local function PaintBar(bar)
	if not timers.Enabled() then return end
	bar:SetStatusBarTexture(BUI.GetGlobalTexture())
	bar:SetStatusBarColor(BUI.Painter.Color('skinTitle'))
end

timers.Window('MirrorTimerContainer', {
	skin = function(container)
		for _, timer in ipairs(container.mirrorTimers) do
			timers.FadeArt(timer)
			timers.Shell(timer.StatusBar)
			Skin.TipCount(timer.Text)
			BUI.Painter.Custom(timer.StatusBar, PaintBar)
		end
	end,
	install = function(container)
		for _, timer in ipairs(container.mirrorTimers) do
			timers.Hook(timer, 'Setup', function() PaintBar(timer.StatusBar) end)
		end
	end,
})

timers.OnDisable(function()
	for _, timer in ipairs(MirrorTimerContainer.mirrorTimers) do
		timer.StatusBar:SetStatusBarColor(1, 1, 1)
		-- nothing running, nothing to put back, blizzard sets the bar when it starts
		if timer.timer then timer.StatusBar:SetStatusBarTexture(MirrorTimerAtlas[timer.timer]) end
	end
end)
