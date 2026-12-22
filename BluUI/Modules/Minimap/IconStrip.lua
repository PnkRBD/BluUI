local _, BUI = ...

local Pixel = BUI.Pixel

-- a row of boxes, one icon in each. the bars and the flyout are both made of these
local IconStrip = {}
IconStrip.__index = IconStrip
BUI.MinimapIconStrip = IconStrip

function IconStrip.New(name, parent, level)
	local frame = CreateFrame('Frame', name, parent)
	frame:SetFrameStrata('MEDIUM')
	frame:SetFrameLevel(level)
	frame:Hide()
	return setmetatable({ frame = frame, cells = {} }, IconStrip)
end

local function NewCell(parent)
	local cell = CreateFrame('Frame', nil, parent)
	cell.tile = cell:CreateTexture(nil, 'BACKGROUND')

	cell.clip = CreateFrame('Frame', nil, cell)
	cell.clip:SetClipsChildren(true)
	-- Blizzard's icons tell their parent to lay itself out, a plain frame can't
	cell.host = CreateFrame('Frame', nil, cell.clip, 'ResizeLayoutFrame')
	cell.host:SetPoint('CENTER', cell)
	cell.host:SetSize(1, 1)

	-- over the button, so its art can't cover the line
	cell.border = CreateFrame('Frame', nil, cell, 'BackdropTemplate')
	cell.border:SetAllPoints()
	cell.border:SetFrameLevel(cell:GetFrameLevel() + 2)
	return cell
end

local function PaintCell(cell, edge, bar)
	for _, region in ipairs({ cell.tile, cell.clip }) do
		region:SetPoint('TOPLEFT', edge, -edge)
		region:SetPoint('BOTTOMRIGHT', -edge, edge)
	end
	cell.tile:SetColorTexture(unpack(bar.tileColor))
	cell.tile:SetShown(bar.background)
	Pixel.ApplyBorder(cell.border, 1, 0, 0, 0, bar.background and 1 or 0)
end

function IconStrip:Fill(icons, layout, bar)
	local edge = Pixel.PixelSize(1)
	for index, icon in ipairs(icons) do
		local cell = self.cells[index] or NewCell(self.frame)
		self.cells[index] = cell
		cell:SetSize(layout.size, layout.size)
		cell:ClearAllPoints()
		cell:SetPoint(layout.corner, unpack(layout.slots[index]))
		PaintCell(cell, edge, bar)
		cell:Show()
		icon:Place(cell, layout.size - edge * 2)
	end
	for index = #icons + 1, #self.cells do self.cells[index]:Hide() end

	self.frame:SetSize(layout.width, layout.height)
	self.frame:SetShown(#icons > 0)
end
