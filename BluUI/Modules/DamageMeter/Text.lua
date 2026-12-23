local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Pixel = BUI.Pixel

local GLOBAL = BUI.C.GLOBAL_OPTION

-- the game's own outline is always black, so a colored one is the same words again behind the text
local THIN = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }
local THICK = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 } }
local SHIFTS = { [GLOBAL] = THIN, OUTLINE = THIN, THICKOUTLINE = THICK }
local NO_COPIES = {}

local function Shifts(settings)
	local color = settings.outlineColor
	local isBlack = color[1] + color[2] + color[3] == 0
	return not isBlack and SHIFTS[settings.outline] or NO_COPIES
end

local function PlaceCopy(text, index, shift)
	local copy = text.copies[index]
	if not copy then
		copy = text:GetParent():CreateFontString(nil, 'ARTWORK')
		copy:SetWordWrap(false)
		text.copies[index] = copy
	end
	local x, y = Pixel.Scale(shift[1]), Pixel.Scale(shift[2])
	copy:SetJustifyH(text:GetJustifyH())
	copy:SetPoint('TOPLEFT', text, x, y)
	copy:SetPoint('BOTTOMRIGHT', text, x, y)
	return copy
end

function DamageMeter.ShowText(text, isShown)
	text:SetShown(isShown)
	for index, copy in ipairs(text.copies) do copy:SetShown(isShown and index <= #text.shifts) end
end

function DamageMeter.Write(text, words)
	text:SetText(words)
	for index = 1, #text.shifts do text.copies[index]:SetText(words) end
end

function DamageMeter.ApplyFont(text, size, settings)
	local font = settings.font ~= GLOBAL and BUI.FetchFont(settings.font) or nil
	local outline = settings.outline ~= GLOBAL and settings.outline or nil
	local shifts = Shifts(settings)
	local isColored = #shifts > 0
	if isColored then outline = '' end
	Pixel.ApplyFont(text, size, font, outline)
	if outline == '' then Pixel.ShadowText(text, 1, settings.shadow and not isColored and 0.9 or 0) end

	text.copies, text.shifts = text.copies or {}, shifts
	for index, shift in ipairs(shifts) do
		local copy = PlaceCopy(text, index, shift)
		Pixel.ApplyFont(copy, size, font, '')
		copy:SetTextColor(unpack(settings.outlineColor))
		copy:SetText(text:GetText())
	end
	DamageMeter.ShowText(text, text:IsShown())
end
