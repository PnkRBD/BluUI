local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local ROW_HEIGHT = 32

local function Tab(parent, name, x)
	local tab = CreateFrame('Button', nil, parent)

	tab.text = Controls.Text(tab, name, 13, Theme.text.muted)
	tab.text:SetPoint('CENTER', 0, 2)

	tab.fullWidth = Widget.EvenSize(tab.text:GetStringWidth() + 24)
	tab:SetSize(tab.fullWidth, ROW_HEIGHT)
	tab:SetPoint('TOPLEFT', x, 0)

	tab.lineWidth = 0
	tab.line = Widget.CreateAccent(tab)
	tab.line:SetSize(1, 2)
	tab.line:SetPoint('BOTTOM')
	tab.line:Hide()

	return tab
end

function Controls.TabLineBar(parent, names, selected, onSelect, width)
	local container = CreateFrame('Frame', nil, Widget.Unwrap(parent))
	container:SetSize(width, ROW_HEIGHT)

	local tabs = {}

	local function TextColor(tab)
		if tab == tabs[selected] then return Theme.text.primary end
		if tab.hovered then return Theme.text.secondary end
		return Theme.text.muted
	end

	local function LineWidth(tab)
		if tab ~= tabs[selected] then return 0 end
		if tab.hovered then return tab.fullWidth end
		return math.max(2, tab.fullWidth - 12)
	end

	local function SlideLines(_, elapsed)
		local step = 1 - math.exp(-16 * elapsed)
		local moving = false

		for _, tab in ipairs(tabs) do
			local target = LineWidth(tab)
			tab.lineWidth = math.lerp(tab.lineWidth, target, step)
			if math.abs(target - tab.lineWidth) < 0.5 then
				tab.lineWidth = target
			else
				moving = true
			end

			tab.line:SetShown(tab.lineWidth >= 0.5)
			if tab.lineWidth >= 0.5 then tab.line:SetWidth(tab.lineWidth) end
		end

		-- all lines are where they should be, stop checking every frame
		if not moving then container:SetScript('OnUpdate', nil) end
	end

	local function Paint()
		for _, tab in ipairs(tabs) do tab.text:SetTextColor(unpack(TextColor(tab))) end
		container:SetScript('OnUpdate', SlideLines)
	end

	function container:SetSelected(index)
		selected = index
		Paint()
	end

	local x = 0
	for index, name in ipairs(names) do
		local tab = Tab(container, name, x)
		x = x + tab.fullWidth
		tabs[index] = tab

		tab:SetScript('OnClick', function()
			container:SetSelected(index)
			onSelect(index)
		end)
		tab:SetScript('OnEnter', function()
			tab.hovered = true
			Paint()
		end)
		tab:SetScript('OnLeave', function()
			tab.hovered = false
			Paint()
		end)
	end

	local baseLine = Widget.Create(container, unpack(Theme.border.default))
	Widget.HairlineHeight(baseLine)
	baseLine:SetPoint('BOTTOMLEFT')
	baseLine:SetPoint('BOTTOMRIGHT')

	Paint()
	return Widget.Wrap(container)
end
