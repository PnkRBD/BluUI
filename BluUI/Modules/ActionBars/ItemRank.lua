local _, BUI = ...

local ActionBars = BUI.ActionBars

local function RankAtlas(button)
	if not ActionBars.GetSettings().showItemRank then return nil end
	if button._state_type ~= 'action' or not button._state_action then return nil end

	local actionType, itemID = GetActionInfo(button._state_action)
	local info = actionType == 'item' and BUI.Lookup.CraftedQualityInfo(itemID)
	return info and info.iconInventory or nil
end

local function PlaceBadge(button, badge, atlas)
	local settings = ActionBars.GetSettings()
	local height = BUI.Pixel.Scale(settings.itemRankSize)
	local art = C_Texture.GetAtlasInfo(atlas)
	badge:SetSize(art and height * art.width / art.height or height, height)
	badge:ClearAllPoints()
	badge:SetPoint(settings.itemRankAnchor, button, settings.itemRankAnchor, settings.itemRankOffsetX, settings.itemRankOffsetY)
end

function ActionBars.SyncItemRank(button)
	local atlas = RankAtlas(button)
	if button._buiItemRankAtlas == atlas then return end
	button._buiItemRankAtlas = atlas

	local badge = button._buiItemRank
	if not atlas then
		if badge then badge:Hide() end
		return
	end

	if not badge then
		-- this one sits above the cooldown swipe
		badge = (button.TextOverlayContainer or button):CreateTexture(nil, 'OVERLAY', nil, 6)
		button._buiItemRank = badge
	end
	badge:SetAtlas(atlas)
	PlaceBadge(button, badge, atlas)
	badge:Show()
end

function ActionBars.RefreshItemRank()
	ActionBars.ForEachButton(function(button)
		-- forget the last one, size or spot may have changed
		button._buiItemRankAtlas = nil
		ActionBars.SyncItemRank(button)
	end)
end
