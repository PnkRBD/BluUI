local _, BUI = ...

local ipairs = ipairs

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning

local SQUARE = BUI.C.MEDIA_PATH .. 'solid'
local CIRCLE = BUILib.GetLibMedia('circle_mask')
local CIRCLE_X, CIRCLE_Y = -4, 8

local context = Skin.Define('splash', {
	name = "What's New",
	description = "The seasonal What's New splash: parchment and banner art replaced by the dark shell, the feature pictures kept as framed cards and a round portrait, library fonts and buttons.",
	icon = 'Interface/Icons/INV_Misc_Note_06',
	newLook = true,
})
local Keep, Button = context.Keep, context.Button

local pictures = {}
local edges = {}

local function PictureText(fontString, kind, scale)
	Skin.TipFont(fontString, kind, scale)
	BUI.Pixel.ShadowText(fontString, 1, 1)
end

local function QuestButtonText(button)
	PictureText(button.Text, 'title', 1.3)
end

local function Mask(frame, texture)
	local mask = frame:CreateMaskTexture()
	mask:SetTexture(texture, 'CLAMPTOBLACKADDITIVE', 'CLAMPTOBLACKADDITIVE')
	return mask
end

-- any of the three pictures can reach into any card, so every card gets all of them and cuts its own part out
local function AddPictures(frame, mask)
	for _, key in ipairs({ 'LeftTexture', 'RightTexture', 'BottomTexture' }) do
		local picture = Keep(frame:CreateTexture(nil, 'ARTWORK', nil, -2))
		picture:AddMaskTexture(mask)
		picture.source = frame[key]
		table.insert(pictures, picture)
	end
end

local function FrameFeature(frame, feature)
	local mask = Mask(frame, SQUARE)
	mask:SetAllPoints(feature)
	AddPictures(frame, mask)
	Skin.TipIconFrame(frame, feature, 1)
	for _, edge in ipairs(feature._buiIconFrame) do table.insert(edges, edge) end
end

local function FramePortrait(frame, feature)
	local mask = Mask(frame, CIRCLE)
	mask:SetSize(360, 360)
	AddPictures(frame, mask)

	local ringMask = Mask(frame, CIRCLE)
	ringMask:SetSize(362, 362)
	local ring = Keep(frame:CreateTexture(nil, 'ARTWORK', nil, -3))
	ring:SetTexture(SQUARE)
	BUI.Painter.Tint(ring, 'skinBorder')
	ring:SetSize(362, 362)
	ring:AddMaskTexture(ringMask)
	table.insert(edges, ring)

	local function Place(x, y)
		mask:SetPoint('CENTER', feature, x, y)
		ringMask:SetPoint('CENTER', feature, x, y)
		ring:SetPoint('CENTER', feature, x, y)
	end
	Place(CIRCLE_X, CIRCLE_Y)

	local Widget = BUILib.Widget
	BUILib.Skin.PixelAlign(frame, feature, function(left, right, top, bottom, pixel)
		local centerX, centerY = (left + right) / 2, (top + bottom) / 2
		Place(Widget.SnapX(centerX + CIRCLE_X, pixel) - centerX, Widget.SnapY(centerY + CIRCLE_Y, pixel) - centerY)
	end)
end

local function Build(frame)
	local questButton = frame.RightFeature.StartQuestButton
	FrameFeature(frame, frame.TopLeftFeature)
	FrameFeature(frame, frame.BottomLeftFeature)
	FramePortrait(frame, frame.RightFeature)
	questButton:HookScript('OnEnter', QuestButtonText)
	questButton:HookScript('OnLeave', QuestButtonText)
end

local function RefreshTexts(frame)
	local right = frame.RightFeature
	Skin.TipFont(frame.Header, 'title', 1.6)
	Skin.TipFont(frame.Label, 'body', 1.2)
	for _, feature in ipairs({ frame.TopLeftFeature, frame.BottomLeftFeature }) do
		PictureText(feature.Title, 'title', 1.25)
		PictureText(feature.Description, 'body', 1)
	end
	PictureText(right.Title, 'title', 2.8)
	PictureText(right.Description, 'body', 1.1)
	QuestButtonText(right.StartQuestButton)
end

local function RefreshPictures()
	for _, picture in ipairs(pictures) do
		local source = picture.source
		local isShown = source:IsShown() and source:GetTexture() ~= nil
		picture:SetShown(isShown)
		if isShown then
			picture:SetTexture(source:GetTexture())
			picture:SetTexCoord(source:GetTexCoord())
			picture:SetAllPoints(source)
		end
	end
end

local function Refresh(frame)
	RefreshTexts(frame)
	RefreshPictures()
	for _, edge in ipairs(edges) do edge:Show() end
end

context.Window('SplashFrame', {
	skin = function(frame)
		if not frame._buiSplashBuilt then
			frame._buiSplashBuilt = true
			Build(frame)
		end
		context.FadeRegions(frame)
		context.Shell(frame)
		context.Close(frame.TopCloseButton)
		Button(frame.BottomCloseButton)
		Button(frame.RightFeature.StartQuestButton)
	end,
	show = Refresh,
	install = function(frame) context.Hook(frame, 'SetupFrame', Refresh) end,
})

context.OnDisable(function()
	for _, edge in ipairs(edges) do edge:Hide() end
	for _, picture in ipairs(pictures) do picture:Hide() end
end)
