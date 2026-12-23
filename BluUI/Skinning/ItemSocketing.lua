local _, BUI = ...

local ipairs = ipairs

local Skin = BUI.Skinning

local context = Skin.Define('itemsocketing', {
	name = 'Item Socketing',
	description = 'The gem socketing window: the parchment and gold filigree stripped back to the dark shell, framed socket icons and a library-styled Apply button.',
	icon = 'Interface/Icons/INV_Misc_Gem_Variety_01',
})
local FadeRegions, Once = context.FadeRegions, context.Once

local function SkinSocket(socket)
	context.Keep(socket.Icon)
	FadeRegions(socket)
	FadeRegions(socket.BracketFrame)
	Skin.SquareIcon(socket, socket.Icon, 1)
end

-- a tooltip dressed up as a text box
local function SkinDescription(description)
	description:DisableDrawLayer('BORDER')
	description:DisableDrawLayer('BACKGROUND')
	FadeRegions(description)
	context.Fade(description.NineSlice)
end

local function Refresh()
	Once(ItemSocketingDescription, SkinDescription)
	for _, socket in ipairs(ItemSocketingFrame.SocketingContainer.SocketFrames) do Once(socket, SkinSocket) end
end

context.Window('ItemSocketingFrame', {
	skin = function(frame)
		local apply = frame.SocketingContainer.ApplySocketsButton
		context.Chrome(frame)
		context.FadeArt(frame.Inset)
		for _, region in ipairs({ frame:GetRegions() }) do
			if region:IsObjectType('FontString') then context.Title(region) end
		end

		context.Shell(ItemSocketingScrollFrame)
		context.ScrollBar(ItemSocketingScrollFrame.ScrollBar)
		FadeRegions(frame.SocketingContainer)
		context.Button(apply)
		apply:ClearAllPoints()
		apply:SetPoint('BOTTOM', frame, 0, 4)
	end,
	show = Refresh,
	install = function() context.Hook('ItemSocketingFrame_Update', Refresh) end,
})

context.OnDisable(function()
	if not ItemSocketingDescription then return end
	ItemSocketingDescription:EnableDrawLayer('BORDER')
	ItemSocketingDescription:EnableDrawLayer('BACKGROUND')
end)
