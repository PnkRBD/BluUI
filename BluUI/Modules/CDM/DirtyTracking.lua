local _, BUI = ...

local ipairs, wipe = ipairs, wipe

local CDM = BUI.CDM

local dirty = {}
local flusher = CreateFrame('Frame', 'BUI_CDMDirtyFlush')
flusher:Hide()

-- not a Dispatcher, ClearDirty has to be able to call it off
flusher:SetScript('OnUpdate', function()
	flusher:Hide()
	if CDM.state.settling then return end

	local changed = false
	for _, key in ipairs(CDM.VIEWER_KEYS) do
		if dirty[key] then
			dirty[key] = nil
			changed = true
			if not CDM.ApplyIconPositions(key) and key == 'buffs' then CDM.MarkBuffCenterDirty() end
		end
	end
	if changed then CDM.NotifyDependents() end
end)

local function FlushSoon(hasBuffs)
	if not CDM.state.settling then
		flusher:Show()
	elseif hasBuffs then
		CDM.MarkBuffCenterDirty()
	end
end

function CDM.MarkDirty(key)
	dirty[key] = true
	CDM.InvalidateIconCache(key)
	FlushSoon(key == 'buffs')
end

-- same icons, only their places changed. buffs come and go, so they always get the full one
function CDM.MarkLayoutDirty(key)
	if key == 'buffs' then return CDM.MarkDirty(key) end
	dirty[key] = true
	FlushSoon()
end

function CDM.MarkAllDirty()
	for _, key in ipairs(CDM.VIEWER_KEYS) do dirty[key] = true end
	CDM.InvalidateIconCache()
	FlushSoon(true)
end

function CDM.ClearDirty()
	wipe(dirty)
	flusher:Hide()
end
