local _, BUI = ...

local EditMode = BUI.EditMode

-- these and everything hanging on them, and on that, and so on
function EditMode.WithFollowers(things)
	local found, seen = { unpack(things) }, {}
	for _, thing in ipairs(things) do seen[thing] = true end
	local index = 1
	while found[index] do
		for _, other in ipairs(EditMode.things) do
			if not seen[other] and other:IsOn() and other:Parent() == found[index] then
				seen[other] = true
				table.insert(found, other)
			end
		end
		index = index + 1
	end
	return found
end

function EditMode.Followers(things)
	return { unpack(EditMode.WithFollowers(things), #things + 1) }
end

function EditMode.CatchUp(thing, isSizing)
	if isSizing then
		if thing:Matches('width') or thing:Matches('height') then thing:Apply() end
		thing:FitParent()
	end
	if thing:IsLinked() then
		thing:FollowLink()
	else
		thing:Place()
	end
end

function EditMode.BringAlong(followers, isSizing)
	for _, thing in ipairs(followers) do EditMode.CatchUp(thing, isSizing) end
end
