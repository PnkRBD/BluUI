local _, BUI = ...

local Auras = BUI.Auras
local Pixel = BUI.Pixel

local PrivateWarning = {}
Auras.PrivateWarning = PrivateWarning

local SAMPLE = 'Private raid warning'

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
	holder.sample:SetText(SAMPLE)
	BUI.Dragging.MakeAnchoredAlert(holder, {
		settings = GetDB,
		onRightClick = function() PrivateWarning.SetLocked(true) end,
	})
end

-- without a text it's the usual one again
function PrivateWarning.SetSample(text)
	holder.sample:SetText(text or SAMPLE)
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
	holder:SetScale(db.scale / 100)
	BUI.Anchor.ApplyPosition(holder, db)
	MoveTo(holder)
	BUI.Dragging.SetLocked(holder, db.locked)
	holder.sample:SetShown(PrivateWarning.IsPlacing())
end

Auras.Add('privateWarning', PrivateWarning, { settings = 'privateWarning' })

BUI.Anchor.Follow('PrivateWarning', function() return GetDB().enabled and holder end, GetDB)
