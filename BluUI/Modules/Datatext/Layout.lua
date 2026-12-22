local _, BUI = ...

local Datatext = BUI.Datatext

-- the option previews use these too, that's why nothing in here touches a frame

Datatext.LAYOUT = { rowInset = 6, columnInset = 6, rowHeight = 26, emptyWidth = 120, lineExtra = 4 }

local function SpreadRow(widths, space)
	local slot = (space.width - 2 * space.inset) / #widths
	local cells = {}
	for index, width in ipairs(widths) do
		local slotLeft = space.inset + (index - 1) * slot
		width = math.min(width, slot)
		cells[index] = { left = slotLeft + (slot - width) / 2, width = width, hitLeft = slotLeft, hitWidth = slot }
	end
	return cells, space.width
end

-- space is spacing, inset, align and width, leave width out to fit the text
function Datatext.LayoutRow(widths, space)
	if space.width and space.align == 'SPREAD' then return SpreadRow(widths, space) end

	local textWidth = (#widths - 1) * space.spacing
	for _, width in ipairs(widths) do textWidth = textWidth + width end
	local rowWidth = space.width or textWidth + 2 * space.inset

	local left = (rowWidth - textWidth) / 2
	if space.align == 'LEFT' then left = space.inset end
	if space.align == 'RIGHT' then left = rowWidth - space.inset - textWidth end

	-- the gaps are clickable too, half for each neighbor
	local cells, halfGap = {}, space.spacing / 2
	for index, width in ipairs(widths) do
		local hitLeft = math.max(left - halfGap, 0)
		local hitRight = math.min(left + width + halfGap, rowWidth)
		cells[index] = { left = left, width = width, hitLeft = hitLeft, hitWidth = math.max(hitRight - hitLeft, 1) }
		left = left + width + space.spacing
	end
	return cells, rowWidth
end

-- space is spacing, inset and lineHeight, plus width and height when they're fixed
function Datatext.LayoutColumn(widths, space)
	local textHeight = #widths * space.lineHeight + (#widths - 1) * space.spacing
	local column = {
		width = space.width or math.max(unpack(widths)) + 2 * space.inset,
		height = space.height or textHeight + 2 * space.inset,
		left = space.inset,
		tops = {},
	}
	column.lineWidth = math.max(column.width - 2 * space.inset, 1)
	for index = 1, #widths do
		column.tops[index] = (column.height - textHeight) / 2 + (index - 1) * (space.lineHeight + space.spacing)
	end
	return column
end
