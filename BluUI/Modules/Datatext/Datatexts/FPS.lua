local _, BUI = ...

local Datatext = BUI.Datatext

local fps = 0

Datatext.Register('fps', {
	name = 'FPS', show = 'showFPS', label = 'FPS:',
	interval = 1,
	Read = function()
		local before = fps
		fps = BUI.Round(GetFramerate())
		return fps ~= before
	end,
	Value = function(_, Colored)
		-- 30 and under is worth noticing
		if fps <= 30 then return Datatext.Tint(Datatext.RED, fps) end
		return Colored(fps)
	end,
	Sample = function(_, Colored) return Colored(60) end,
})
