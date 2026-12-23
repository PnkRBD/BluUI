local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Window = DamageMeter.Window

local SCREEN_SHAPE = 16 / 9
-- a bit above the middle, that's where the nice part usually is
local FOCUS = 0.4
local COTTAGE = 'housing-dashboard-bg-empty'

local function CottageArt()
	local atlas = C_Texture.GetAtlasInfo(COTTAGE)
	return {
		file = atlas.file, shape = atlas.width / atlas.height,
		left = atlas.leftTexCoord, right = atlas.rightTexCoord, top = atlas.topTexCoord, bottom = atlas.bottomTexCoord,
	}
end

-- last season's dungeons lose their painting, then there's just no picture
local function ArtFor(picture)
	if picture == 'cottage' then return CottageArt() end
	local painting = BUI.PortalData.paintings[picture]
	if not painting then return end
	return {
		file = painting.file, shape = SCREEN_SHAPE / (painting.bottom - painting.top),
		left = 0, right = 1, top = painting.top, bottom = painting.bottom,
	}
end

-- for the drop-down on the options page
function DamageMeter.PictureEntries()
	local entries = {}
	for mapID in pairs(BUI.PortalData.paintings) do
		table.insert(entries, { value = mapID, text = (C_ChallengeMode.GetMapUIInfo(mapID)) })
	end
	table.sort(entries, function(left, right) return left.text < right.text end)
	table.insert(entries, 1, { value = 'none', text = 'None' })
	table.insert(entries, 2, { value = 'cottage', text = 'Night cottage' })
	return entries
end

function Window:StylePicture()
	local settings = self:Settings()
	self.art = ArtFor(settings.picture)
	self.picture:SetShown(self.art ~= nil)
	if not self.art then return end
	self.picture:SetTexture(self.art.file)
	self.picture:SetAlpha(settings.pictureOpacity / 100)
	self:FitPicture()
end

-- cut to the window's shape, never squeezed
function Window:FitPicture()
	local art = self.art
	if not art then return end
	local across, down = self.frame:GetWidth() / self.frame:GetHeight() / art.shape, 1
	if across > 1 then across, down = 1, 1 / across end
	local wide, tall = art.right - art.left, art.bottom - art.top
	local left = art.left + (1 - across) / 2 * wide
	local top = art.top + (1 - down) * FOCUS * tall
	self.picture:SetTexCoord(left, left + across * wide, top, top + down * tall)
end
