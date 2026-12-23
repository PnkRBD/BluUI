local _, BUI = ...

local Skin = BUI.Skinning

local context = Skin.Define('travel', {
	name = 'Flight Master',
	description = 'The taxi window at a flight master and the flight map.',
	icon = 'Interface/Icons/Ability_Mount_Gryphon_01',
})

context.Window('TaxiFrame', {
	skin = function(frame)
		Skin.TipFaceTree(frame, 2)
		context.Chrome(frame)
	end,
})

context.Window('FlightMapFrame', {
	skin = function(frame)
		-- blizzard keeps the title, the portrait and the close button on the border here
		local border = frame.BorderFrame
		Skin.TipFaceTree(frame, 2)
		context.Shell(frame)
		context.FadeArt(border)
		context.Fade(border.PortraitContainer.portrait)
		Skin.LeftTitle(border)
		context.Close(border.CloseButton)
	end,
})
