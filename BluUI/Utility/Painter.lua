local _, BUI = ...

local Painter = {}
BUI.Painter = Painter
Painter.Color = BUI.ThemeColor

-- everything painted so far, so a theme change can go over it again
local brushes, roles = {}, {}
local listeners = {}

local function Paint(region, brush, role)
	brushes[region], roles[region] = brush, role
	brush(region, role)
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
	for region, brush in pairs(brushes) do brush(region, roles[region]) end
end
