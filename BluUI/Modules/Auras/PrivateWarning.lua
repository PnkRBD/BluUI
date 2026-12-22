local _, BUI = ...

local Auras = BUI.Auras
local Pixel = BUI.Pixel

local PrivateWarning = {}
Auras.PrivateWarning = PrivateWarning

local holder

local function GetDB() return BUI.GetDB().privateWarning end

-- Blizzard draws the text, all we get to pick is where
local function MoveTo(parent)
	C_UnitAuras.SetPrivateWarningTextAnchor(parent, { point = 'TOP', relativeTo = parent, relativePoint = 'TOP', offsetX = 0, offsetY = 0 })
end

local function Build()
	if holder then return end
	holder = CreateFrame('Frame', 'BUI_PrivateWarning', UIParent)
	holder:SetSize(800, 80)
	holder:SetFrameStrata('HIGH')
	holder.sample = holder:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(holder.sample, 22, BUI.BUILibClient.Font, 'OUTLINE')
	holder.sample:SetPoint('TOP', 0, -Pixel.Scale(8))
	holder.sample:SetText('Private raid warning')
	BUI.Dragging.MakeAnchoredAlert(holder, {
		settings = GetDB,
		onRightClick = function() PrivateWarning.SetLocked(true) end,
	})
end

function PrivateWarning.Disable()
	if not holder then return end
	MoveTo(PrivateRaidBossEmoteFrameAnchor)
	holder:Hide()
end

function PrivateWarning.Refresh()
	local db = GetDB()
	if not db.enabled then return PrivateWarning.Disable() end

	Build()
	holder:Show()
	BUI.Anchor.ApplyPosition(holder, db)
	holder:SetScale(db.scale / 100)
	MoveTo(holder)
	BUI.Dragging.SetLocked(holder, db.locked)
	holder.sample:SetShown(not db.locked)
end

Auras.Add('privateWarning', PrivateWarning, { settings = 'privateWarning' })
