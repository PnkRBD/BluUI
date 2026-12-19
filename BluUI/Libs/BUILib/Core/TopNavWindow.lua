local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Layout = BUILib.Layout
local Widget = BUILib.Widget
local Theme = BUILib.Theme

local BAR_HEIGHT = Layout.TITLE_BAR_HEIGHT
local FOOTER_HEIGHT = Layout.FOOTER_HEIGHT
local INSET = 16
local FOOTER_GAP = 8
local INDICATOR_SIZE = 8
local BAR_ROLES = { bar = true, barText = true, barIcon = true }

local function FlatButton(window, parent, spec)
	local kit = Layout.TableKit(window)
	local button = CreateFrame('Button', nil, parent)
	window:Fill(button, 'secondary'):SetAllPoints()
	kit.Hover(button)

	local textX = 14
	local dot
	if spec.indicator then
		dot = kit.Fill(button, 'faint', 'OVERLAY')
		dot:SetSize(INDICATOR_SIZE, INDICATOR_SIZE)
		dot:SetPoint('LEFT', 12, 0)
		textX = 26
	end

	local label = kit.Text(button, spec.text, 12, 'secondaryText')
	label:SetPoint('LEFT', textX, 0)
	button:SetSize(Widget.EvenSize(textX + label:GetStringWidth() + 14), 30)

	if spec.callback then
		button:SetScript('OnClick', function() spec.callback() end)
	end

	function button:SetActive(active)
		if dot then window:Paint(dot, active and 'accent' or 'faint') end
		window:Paint(label, active and 'text' or 'secondaryText')
	end

	return button
end

local function BuildFooter(window, footerConfig, sidebarWidth, version)
	local footer = CreateFrame('Frame', nil, window.frame)
	footer:SetPoint('BOTTOMLEFT', sidebarWidth + 1, 1)
	Widget.PixelPoint(footer, 'BOTTOMRIGHT', nil, nil, -1, 1)
	footer:SetHeight(FOOTER_HEIGHT)

	local rule = window:Fill(footer, 'rule', 'ARTWORK')
	rule:SetPoint('TOPLEFT', INSET, 0)
	rule:SetPoint('TOPRIGHT', -INSET, 0)
	Widget.HairlineHeight(rule)

	window.footerVersion = window:Text(footer, 'v' .. version, 12, 'faint')
	window.footerVersion:SetPoint('LEFT', INSET, 0)

	window.footerButtons = {}
	local anchor
	for index = #footerConfig, 1, -1 do
		local spec = footerConfig[index]
		local button = FlatButton(window, footer, spec)
		if anchor then
			button:SetPoint('RIGHT', anchor, 'LEFT', -FOOTER_GAP, 0)
		else
			button:SetPoint('RIGHT', -INSET, 0)
		end
		window.footerButtons[spec.key] = button
		anchor = button
	end
	window.footerLeftmost = anchor
end

function Layout.TopNavWindow(config)
	local window = Layout.WindowFrame(config)
	local frame = window.frame
	local sidebarWidth = config.sidebarWidth or 0
	local footerConfig = config.footerButtons or {}
	local footerHeight = #footerConfig > 0 and FOOTER_HEIGHT or 0

	local BaseChromeColor = window.ChromeColor
	function window:ChromeColor(role, mode)
		if BAR_ROLES[role] and not self:Override(role, mode) then return Theme.palettes[mode][role] end
		return BaseChromeColor(self, role, mode)
	end

	Layout.TitleBar(window, config)

	if sidebarWidth > 0 then
		local sidebar = CreateFrame('Frame', nil, frame)
		sidebar:SetPoint('TOPLEFT', 1, -(BAR_HEIGHT + 1))
		Widget.PixelPoint(sidebar, 'BOTTOMLEFT', nil, nil, 1, 1)
		sidebar:SetWidth(sidebarWidth)
		window:Fill(sidebar, 'sidebar'):SetAllPoints()
		window.sidebar = sidebar

		local edge = window:Fill(sidebar, 'sidebarEdge', 'ARTWORK')
		edge:SetPoint('TOPRIGHT', 0, -INSET)
		edge:SetPoint('BOTTOMRIGHT', 0, footerHeight + INSET)
		Widget.HairlineWidth(edge)

		function window:SetNavStyle(navConfig)
			self:ReleaseNav()
			local buttons, navHeight = Layout.SidebarRail(self, sidebar, sidebarWidth, navConfig)
			self:SetMinimum('nav', 0, navHeight + BAR_HEIGHT + FOOTER_HEIGHT)
			return buttons
		end
	end

	if footerHeight > 0 then BuildFooter(window, footerConfig, sidebarWidth, config.version) end

	local content = CreateFrame('Frame', nil, frame)
	content:SetPoint('TOPLEFT', sidebarWidth + 1, -(BAR_HEIGHT + 1))
	content:SetPoint('BOTTOMRIGHT', -1, footerHeight + 1)
	window.content = content

	Layout.ReservePage(window, config.pageWidth, sidebarWidth, footerHeight)
	function window:SetContentMinSize(width, height)
		self:SetMinimum('content', width + 2 + sidebarWidth, height + BAR_HEIGHT + footerHeight + 2)
	end

	window:ApplyTheme(config.theme)
	return window
end
