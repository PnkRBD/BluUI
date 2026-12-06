local _, BUI = ...

local CDM = BUI.CDM
local Perf = BUI.Perf
local Pixel = BUI.Pixel
local GlowManager = BUI.GlowManager
local FrameData = CDM.FrameData

local GLOW_KEY = 'BUI_CDMBench'
local FRAME_SECONDS = 1 / 60

local glowHost

local function Handler(wantedEvent, wantedKey)
	local found
	BUI.Events:EachHandler(function(event, key, callback)
		if event == wantedEvent and key == wantedKey then found = callback end
	end)
	return found
end

local function EventCase(name, event, key, flushName, unit)
	local handler = Handler(event, key)
	if not handler then return end
	local flush = Perf.Callback(flushName)
	return { name = name, run = function()
		handler(event, unit)
		flush()
	end }
end

local function GlowCase()
	local config = BUI.GetDB().cdm.glow
	if not config.enabled then return end
	local style = config.type
	local name = ('one %s glow'):format(style)
	if style == 'proc' then return { name = name, text = 'animated by the client, no Lua each frame' } end

	local settings = CDM.GetSettings('essential')
	local width, height = Pixel.Scale(settings.iconWidth), Pixel.Scale(settings.iconHeight)
	if not glowHost then
		glowHost = CreateFrame('Frame', nil, UIParent)
		glowHost:SetPoint('CENTER')
		glowHost:SetAlpha(0)
	end
	glowHost:SetSize(width, height)
	glowHost:Show()
	local length = style == 'pixel' and GlowManager.PixelLength(width, height, config.lines) or nil
	GlowManager.Start(glowHost, style, config.color, config.speed, config.lines, config.thickness, GLOW_KEY, CDM.GLOW_LAYER, length)
	local glow = GlowManager.Frame(glowHost, style, GLOW_KEY)
	local tick = glow:GetScript('OnUpdate')
	return {
		name = name,
		everyFrame = true,
		run = function() tick(glow, FRAME_SECONDS) end,
		finish = function()
			GlowManager.Stop(glowHost, style, GLOW_KEY)
			glowHost:Hide()
		end,
	}
end

function CDM.Benchmark()
	if CDM.state.settling then
		BUI.Print('The cooldown manager is still settling after login. Try again in a moment.')
		return
	end

	local viewerIcons, customIcons = 0, 0
	CDM.ForAllIcons(function(icon)
		if FrameData[icon].customIcon then customIcons = customIcons + 1 else viewerIcons = viewerIcons + 1 end
	end)
	local iconCount = viewerIcons + customIcons
	if iconCount == 0 then
		BUI.Print('The cooldown manager has no icons to measure.')
		return
	end

	local onCooldownApplied = Perf.Callback('CDM.OnCooldownApplied')
	local reapplyDesaturation = Perf.Callback('CDM.ReapplyDesaturation')
	local onTextureChanged = Perf.Callback('CDM.OnIconTextureChanged')
	local flushFrame = BUI_CDMDirtyFlush
	local flushDirty = flushFrame:GetScript('OnUpdate')

	local function SetCooldown(icon) onCooldownApplied(icon.Cooldown) end
	local function SetDesaturation(icon) reapplyDesaturation(icon.Icon) end
	local function SetTexture(icon) onTextureChanged(icon.Icon) end

	local cases = {
		{ name = 'cooldown set on every icon', count = iconCount, unit = 'icon', run = function() CDM.ForAllIcons(SetCooldown) end },
		{ name = 'desaturation set on every icon', count = iconCount, unit = 'icon', run = function() CDM.ForAllIcons(SetDesaturation) end },
		{ name = 'texture set on every icon', count = iconCount, unit = 'icon', run = function() CDM.ForAllIcons(SetTexture) end },
		{ name = 'layout pass, nothing moved', run = function()
			for index = 1, CDM.VIEWER_KEYS_COUNT do CDM.MarkLayoutDirty(CDM.VIEWER_KEYS[index]) end
			flushDirty(flushFrame)
		end },
		{ name = 'layout pass, icon lists rebuilt', run = function()
			CDM.MarkAllDirty()
			flushDirty(flushFrame)
		end },
		{ name = 'buff row centering check', run = Perf.Callback('CDM.CenterNow') },
	}
	local pressRuns = {}
	local function OnPress(case)
		if case then pressRuns[#pressRuns + 1] = case.run end
		return case
	end

	cases[#cases + 1] = OnPress(EventCase('custom icons, cooldown event', 'SPELL_UPDATE_COOLDOWN', 'CDM.Custom.Hot', 'CDM.Custom.Flush'))
	cases[#cases + 1] = OnPress(EventCase('custom icons, item cooldown event', 'SPELL_UPDATE_COOLDOWN', 'CDM.Custom.ItemCD', 'CDM.Custom.Flush'))
	cases[#cases + 1] = OnPress(EventCase('custom icons, usable event', 'SPELL_UPDATE_USABLE', 'CDM.Custom.Usable', 'CDM.Custom.Flush'))
	cases[#cases + 1] = OnPress(EventCase('custom icons, full aura rescan', 'UNIT_AURA', 'CDM.Custom.Aura', 'CDM.Custom.Flush', 'player'))
	if Handler('BAG_UPDATE_DELAYED', 'CDM.Custom.BagDelayed') then
		local itemsChanged = Handler('BAG_UPDATE_DELAYED', 'CDM.Custom.ItemsChanged')
		local flushItems = Perf.Callback('CDM.Custom.FlushBagUpdate')
		cases[#cases + 1] = { name = 'custom icons, bags settled', run = function()
			itemsChanged('BAG_UPDATE_DELAYED')
			flushItems()
		end }
	end
	cases[#cases + 1] = OnPress(EventCase('custom bars, cooldown event', 'SPELL_UPDATE_COOLDOWN', 'CustomBars.Hot', 'CustomBars.Flush'))
	cases[#cases + 1] = OnPress(EventCase('custom bars, item cooldown event', 'SPELL_UPDATE_COOLDOWN', 'CustomBars.ItemCD', 'CustomBars.Flush'))
	cases[#cases + 1] = OnPress(EventCase('show only on cooldown check', 'SPELL_UPDATE_COOLDOWN', 'CDM.ShowOnlyOnCD', 'CDM.CheckCDWatchList'))
	if pressRuns[1] then
		cases[#cases + 1] = { name = 'one button press, every reaction above plus a layout pass', run = function()
			for index = 1, #pressRuns do pressRuns[index]() end
			CDM.MarkLayoutDirty('essential')
			CDM.MarkLayoutDirty('utility')
			flushDirty(flushFrame)
		end }
	end
	cases[#cases + 1] = GlowCase()

	Perf.Bench(('Cooldown manager benchmark, %d viewer icons and %d custom icons'):format(viewerIcons, customIcons), cases)
end
