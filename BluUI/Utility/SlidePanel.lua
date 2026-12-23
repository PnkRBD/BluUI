local _, BUI = ...

local SlidePanel = {}
BUI.SlidePanel = SlidePanel

local SLIDE_SECONDS = 0.22
local OPEN_X = 2
local STRATA_BELOW = { MEDIUM = 'LOW', HIGH = 'MEDIUM', DIALOG = 'HIGH', FULLSCREEN = 'DIALOG', FULLSCREEN_DIALOG = 'FULLSCREEN' }

local slides = {}

local function Sheet()
	return BUI.Skinning.GetCharacterFrame() or CharacterFrame
end

function SlidePanel.New(options)
	local slide = {}
	local isOpen = false
	local clip
	local combatKey = 'SlidePanel.' .. options.skin
	table.insert(slides, slide)

	-- the clip starts at the edge of the sheet, that's what hides the panel behind it
	local function PlaceBehind(panel)
		local sheet = Sheet()
		local strata = STRATA_BELOW[sheet:GetFrameStrata()]
		if not clip then
			clip = CreateFrame('Frame', nil, UIParent)
			clip:SetClipsChildren(true)
		end
		clip:SetFrameStrata(strata)
		clip:ClearAllPoints()
		clip:SetPoint('TOPLEFT', sheet, 'TOPRIGHT')
		clip:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT')
		if panel:GetParent() ~= clip and not InCombatLockdown() then
			local level = panel:GetFrameLevel()
			panel:SetParent(clip)
			panel:SetFrameLevel(level)
		end
		panel:SetFrameStrata(strata)
	end

	local function MoveTo(panel, x)
		local sheet = Sheet()
		local width = options.width
		if type(width) == 'function' then width = width() end
		panel:ClearAllPoints()
		panel:SetPoint('TOPLEFT', sheet, 'TOPRIGHT', x, 0)
		panel:SetSize(width, sheet:GetHeight() * sheet:GetEffectiveScale() / panel:GetEffectiveScale())
	end

	local function StopSlide(panel)
		panel:SetScript('OnUpdate', nil)
		BUI.Events:Unregister('PLAYER_REGEN_DISABLED', combatKey)
	end

	local function SlideTo(panel, targetX, OnDone)
		local _, _, _, startX = panel:GetPoint(1)
		local elapsed = 0
		local function Finish()
			StopSlide(panel)
			MoveTo(panel, targetX)
			if OnDone then OnDone() end
		end
		-- secure buttons can't move once the fight is on, so get there now
		BUI.Events:Register('PLAYER_REGEN_DISABLED', combatKey, Finish)
		panel:SetScript('OnUpdate', function(_, seconds)
			elapsed = elapsed + seconds
			local progress = math.min(1, elapsed / SLIDE_SECONDS)
			if progress == 1 then return Finish() end
			MoveTo(panel, startX + (targetX - startX) * (1 - (1 - progress) ^ 3))
		end)
	end

	function slide.Open()
		if isOpen or not BUI.Skinning.IsSkinEnabled(options.skin) then return end
		local panel = options.panel()
		-- one with secure buttons in it can't move in a fight
		if panel and InCombatLockdown() and panel:IsProtected() then
			UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT, 1, 0.1, 0.1, 1)
			return
		end
		for _, other in ipairs(slides) do
			if other.IsOpen() then other.Close() end
		end
		if not panel then
			options.build()
			panel = options.panel()
		end
		PlaceBehind(panel)
		MoveTo(panel, options.hiddenX)
		panel:Show()
		options.onOpen()
		isOpen = true
		SlideTo(panel, OPEN_X)
	end

	function slide.Close(immediate)
		if options.onClose then options.onClose() end
		isOpen = false
		local panel = options.panel()
		if not panel or not panel:IsShown() then return end
		if immediate then
			StopSlide(panel)
			panel:Hide()
			return
		end
		SlideTo(panel, options.hiddenX, function() panel:Hide() end)
	end

	function slide.Toggle()
		if isOpen then slide.Close() else slide.Open() end
	end

	function slide.IsOpen()
		return isOpen
	end

	function slide.Refit()
		local panel = options.panel()
		if not isOpen or panel:GetScript('OnUpdate') then return end
		local _, _, _, x = panel:GetPoint(1)
		PlaceBehind(panel)
		MoveTo(panel, x)
	end

	return slide
end

CharacterFrame:HookScript('OnHide', function()
	for _, slide in ipairs(slides) do slide.Close(true) end
end)
