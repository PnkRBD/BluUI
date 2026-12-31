local _, BUI = ...

local Painter = {}
BUI.Painter = Painter
Painter.Color = BUI.ThemeColor

-- everything painted so far, so a theme change can go over it again
local brushes, roles, painted = {}, {}, {}
local listeners = {}

-- a brush puts the theme's alpha on it as well. one that got its own after the last time keeps that
local function Brush(region)
	-- an edge is four lines in one, it can't tell what it has
	if not region.GetAlpha then return brushes[region](region, roles[region]) end

	local alpha = region:GetAlpha()
	local hasOwn = painted[region] ~= nil and alpha ~= painted[region]
	brushes[region](region, roles[region])
	if hasOwn then region:SetAlpha(alpha) else painted[region] = region:GetAlpha() end
end

local function Paint(region, brush, role)
	brushes[region], roles[region] = brush, role
	Brush(region)
	return region
end

local function FillBrush(texture, role) texture:SetColorTexture(BUI.ThemeColor(role)) end
local function TintBrush(region, role) region:SetVertexColor(BUI.ThemeColor(role)) end
local function TextBrush(region, role) region:SetTextColor(BUI.ThemeColor(role)) end

function Painter.Fill(texture, role) return Paint(texture, FillBrush, role) end
function Painter.Tint(region, role) return Paint(region, TintBrush, role) end
function Painter.Text(region, role) return Paint(region, TextBrush, role) end
function Painter.Custom(region, brush, role) return Paint(region, brush, role) end

function Painter.OnRepaint(name, callback)
	listeners[name] = callback
end

function Painter.Repaint()
	for _, callback in pairs(listeners) do callback() end
	for region in pairs(brushes) do Brush(region) end
end
