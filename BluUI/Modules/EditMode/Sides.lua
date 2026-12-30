local _, BUI = ...

local EditMode = BUI.EditMode

local MIDDLE = { value = 'CENTER', text = 'In the middle of %s', short = 'Middle' }

-- the way you read, same as the nine cells. the long one gets the name of what it hangs on
EditMode.SIDES = {
	outside = {
		{ value = 'TOPLEFT', text = 'Above %s, on the left', short = 'Above, left' },
		{ value = 'TOP', text = 'Above %s', short = 'Above' },
		{ value = 'TOPRIGHT', text = 'Above %s, on the right', short = 'Above, right' },
		{ value = 'LEFT', text = 'Left of %s', short = 'Left' },
		MIDDLE,
		{ value = 'RIGHT', text = 'Right of %s', short = 'Right' },
		{ value = 'BOTTOMLEFT', text = 'Below %s, on the left', short = 'Below, left' },
		{ value = 'BOTTOM', text = 'Below %s', short = 'Below' },
		{ value = 'BOTTOMRIGHT', text = 'Below %s, on the right', short = 'Below, right' },
	},
	inside = {
		{ value = 'INSIDE_TOPLEFT', text = 'Inside, top left', short = 'Top left' },
		{ value = 'INSIDE_TOP', text = 'Inside, at the top', short = 'Top' },
		{ value = 'INSIDE_TOPRIGHT', text = 'Inside, top right', short = 'Top right' },
		{ value = 'INSIDE_LEFT', text = 'Inside, on the left', short = 'Left' },
		MIDDLE,
		{ value = 'INSIDE_RIGHT', text = 'Inside, on the right', short = 'Right' },
		{ value = 'INSIDE_BOTTOMLEFT', text = 'Inside, bottom left', short = 'Bottom left' },
		{ value = 'INSIDE_BOTTOM', text = 'Inside, at the bottom', short = 'Bottom' },
		{ value = 'INSIDE_BOTTOMRIGHT', text = 'Inside, bottom right', short = 'Bottom right' },
	},
}

function EditMode.FindSide(value)
	local function IsIt(side) return side.value == value end
	return FindValueInTableIf(EditMode.SIDES.outside, IsIt) or FindValueInTableIf(EditMode.SIDES.inside, IsIt)
end

function EditMode.SideText(value, name)
	return EditMode.FindSide(value).text:format(name)
end
