local _, BUI = ...

local KeySummary = BUI.KeySummary
local Motion = BUI.BUILibClient.Motion

-- laid out for a view this high, then scaled down onto the painting
local HIGH, SCALE = 4000, 0.27
-- how far the middle of all that is below the top of the window
local BELOW = 1379
local TIME = { fall = 0.16, hit = 0.5, shake = 0.3, still = 1.6 }

-- a warrior's swing on the way down, Colossus Smash when it hits
local SOUND = { swing = 20298, hit = 23738 }

-- the tip ends up halfway down the title
local WEAPON = { length = 506, tip = 1231, lean = 0.13, turn = math.rad(110), flip = -2.4, spin = 5, fromX = 90, fromY = 1200 }
-- same shape as Blizzard's artifact window. tall is how much fits in it, measured off screenshots
local VIEW = { width = 1.455 * HIGH, inset = 0.143 * HIGH, camera = 4, tall = 0.322 }
local ASHBRINGER = 22691
local LIGHT = {
	omnidirectional = false,
	point = CreateVector3D(-1, 1, -1),
	ambientIntensity = 0.75,
	ambientColor = CreateColor(1, 1, 1),
	diffuseIntensity = 0.5,
	diffuseColor = CreateColor(1, 1, 1),
}

-- the dust, and a row of four stones under it
local SHEET = { file = BUI.C.MEDIA_PATH .. 'weapon_dust.tga', size = 128 }
local PUFF = 96
local STONE = { top = 96, size = 32, kinds = 4 }
-- where the weapon goes in
local GROUND = 1348
local DUST_COUNT = 24
local STONE_COUNT = 20

local BANNERS = { 'ChallengeModeCompleteBanner', 'BossBanner' }

local view

local function Animation(group, kind, seconds)
	local animation = group:CreateAnimation(kind)
	animation:SetDuration(seconds)
	return animation
end
KeySummary.Animation = Animation

local function Cut(texture, left, top, size)
	texture:SetTexture(SHEET.file)
	texture:SetTexCoord(left / SHEET.size, (left + size) / SHEET.size, top / SHEET.size, (top + size) / SHEET.size)
end

local function Fade(group, seconds, from, to)
	local fade = Animation(group, 'Alpha', seconds)
	fade:SetFromAlpha(from)
	fade:SetToAlpha(to)
	return fade
end

local function Throw(group, seconds, x, y, smoothing)
	local flight = Animation(group, 'Translation', seconds)
	flight:SetOffset(x, y)
	flight:SetSmoothing(smoothing)
end

local function NewPuff(layer)
	local size, life = RandomFloatInRange(40, 140), RandomFloatInRange(0.7, 1.8)
	local side = math.random() < 0.5 and -1 or 1
	local puff = layer:CreateTexture()
	Cut(puff, 0, 0, PUFF)
	puff:SetVertexColor(0.56, 0.53, 0.5)
	puff:SetSize(size, size * 0.7)
	puff:SetPoint('CENTER')
	puff:SetAlpha(0)

	local flight = puff:CreateAnimationGroup()
	Throw(flight, life, side * RandomFloatInRange(42, 322), RandomFloatInRange(0, 75), 'OUT')
	Fade(flight, life, 0.34, 0)
	local grow = Animation(flight, 'Scale', life)
	grow:SetSmoothing('OUT')
	grow:SetScaleFrom(1, 1)
	grow:SetScaleTo(2.6, 2.6)
	return flight
end

local function NewStone(layer, index)
	local size, shade = RandomFloatInRange(6, 24), RandomFloatInRange(0.45, 0.85)
	local stone = layer:CreateTexture()
	Cut(stone, index % STONE.kinds * STONE.size, STONE.top, STONE.size)
	stone:SetVertexColor(shade, shade, shade)
	stone:SetSize(size, size)
	stone:SetPoint('CENTER')
	stone:SetAlpha(0)

	local flight = stone:CreateAnimationGroup()
	Throw(flight, 1.5, RandomFloatInRange(-465, 465), RandomFloatInRange(375, 1125), 'NONE')
	Throw(flight, 1.5, 0, -2360, 'IN')
	Animation(flight, 'Rotation', 1.5):SetRadians(RandomFloatInRange(-18, 18))
	Fade(flight, 1, 1, 1)
	Fade(flight, 0.5, 1, 0):SetStartDelay(1)
	return flight
end

-- your transmog if there is one, it goes by looks and not by item
local function YourWeapon()
	local slot = ItemLocation:CreateFromEquipmentSlot(INVSLOT_MAINHAND)
	if not C_Item.DoesItemExist(slot) then return end
	local look = C_Item.GetCurrentItemTransmogInfo(slot)
	-- fishing poles and such have no look of their own
	local source = C_TransmogCollection.GetSourceInfo(look.appearanceID)
	return source and source.visualID
end

local function LoadWeapon()
	local weapon = YourWeapon()
	if weapon then
		view.model:SetItemAppearance(weapon)
	else
		-- empty hands get a better one
		view.model:SetItem(ASHBRINGER)
	end
end

-- hangs the weapon by its tip. they all lie along x in their files, grip at 0
local function Pose(model, angle, spin, x, y)
	local pitch, half = math.pi / 2 + angle, model.half
	local unit = half * 2 / WEAPON.length
	local distance = HIGH * unit / VIEW.tall
	local reach = half * math.cos(pitch)
	model:SetPosition(
		VIEW.camera - distance - reach * math.cos(WEAPON.turn),
		x * unit - reach * math.sin(WEAPON.turn),
		y * unit + half * math.sin(pitch)
	)
	model:SetFacing(WEAPON.turn)
	model:SetPitch(pitch)
	model:SetRoll(spin)

	-- the camera moves along with the model, so put it back
	model:SetCameraPosition(model:TransformCameraSpaceToModelSpace(MODELFRAME_UI_CAMERA_POSITION):GetXYZ())
	model:SetCameraTarget(model:TransformCameraSpaceToModelSpace(MODELFRAME_UI_CAMERA_TARGET):GetXYZ())
end

-- Blizzard has a banner of its own for these, right on top of ours
local function QuietBanners()
	local alpha = view:IsShown() and 0 or 1
	for _, name in ipairs(BANNERS) do
		-- the keystone one isn't loaded until the first key is done
		local banner = _G[name]
		if banner then banner:SetAlpha(alpha) end
	end
end

local function Play(sound)
	PlaySound(sound, BUI.GetDB().general.soundChannel)
end

local function Land()
	Play(SOUND.hit)
	for _, flight in ipairs(view.debris) do flight:Restart() end
	view.OnLand()
end

local function Drop(stage, clock)
	local age = clock - TIME.hit
	local fallen = math.clamp((clock - TIME.fall) / (TIME.hit - TIME.fall), 0, 1)
	local above = 1 - fallen ^ 3
	local shiver = age > 0 and math.sin(age * 46) * 0.05 * math.exp(-age * 5.5) or 0
	local tip = WEAPON.tip + above * WEAPON.fromY
	Pose(view.model, WEAPON.lean + shiver + above * WEAPON.flip, above * WEAPON.spin, above * WEAPON.fromX, tip)

	local shake = age > 0 and math.max(1 - age / TIME.shake, 0) * math.sin(age * 70) * 12 or 0
	stage:SetPoint('CENTER', 0, shake)

	local isFalling = fallen > 0
	if isFalling and not stage.isFalling then Play(SOUND.swing) end
	stage.isFalling = isFalling

	local hasLanded = age > 0
	if hasLanded and not stage.hasLanded then Land() end
	stage.hasLanded = hasLanded
end

local function Steady(progress)
	return progress
end

Motion.RegisterProperty('weaponDrop', nil, Drop)

local function Clear()
	view:Hide()
	-- cut off halfway it skips to the end, that shouldn't make a sound
	view.stage.isFalling, view.stage.hasLanded = true, true
	Motion.Finish(view.stage, 'weaponDrop')
	view.model:ClearModel()
	view.ruler:ClearModel()
	QuietBanners()
end

local function OnWeaponLoaded(model)
	model:MakeCurrentCameraCustom()
	model:UseModelCenterToTransform(false)
	model:SetLight(true, LIGHT)
	model:SetModelAlpha(0)
	view.ruler:SetModelByFileID(model:GetModelFileID())
end

local function OnRulerLoaded(ruler)
	local bottomX, _, _, topX = ruler:GetActiveBoundingBox()
	view.model.half = (topX - bottomX) / 2
	Motion.To(view.stage, 'weaponDrop', TIME.still, TIME.still, { from = 0, easing = Steady })
	view.model:SetModelAlpha(1)
end

local function AddWeapon()
	local model = CreateFrame('PlayerModel', nil, view.stage)
	model:SetSize(VIEW.width, HIGH)
	model:SetPoint('CENTER')
	model:SetViewInsets(VIEW.inset, VIEW.inset, 0, 0)
	model:SetScript('OnModelLoaded', OnWeaponLoaded)
	view.model = model

	-- only a model scene can tell how long a model is
	local scene = CreateFrame('ModelScene', nil, view)
	scene:SetSize(1, 1)
	scene:SetPoint('TOPLEFT')
	view.ruler = scene:CreateActor(nil, 'ModelSceneActorTemplate')
	view.ruler:SetAlpha(0)
	view.ruler:SetOnModelLoadedCallback(OnRulerLoaded)
end

local function LayerOver(frame)
	local layer = CreateFrame('Frame', nil, view.stage)
	layer:SetSize(1, 1)
	layer:SetPoint('CENTER', 0, GROUND)
	layer:SetFrameLevel(frame:GetFrameLevel() + 1)
	return layer
end

local function NewView(hero)
	view = CreateFrame('Frame', nil, hero)
	view:SetSize(HIGH, HIGH)
	view:Hide()
	view.stage = CreateFrame('Frame', nil, view)
	view.stage:SetSize(HIGH, HIGH)
	AddWeapon()

	local dust = LayerOver(view.model)
	local stones = LayerOver(dust)
	view.debris = {}
	for _ = 1, DUST_COUNT do table.insert(view.debris, NewPuff(dust)) end
	for index = 1, STONE_COUNT do table.insert(view.debris, NewStone(stones, index)) end
	view:SetScript('OnHide', Clear)
end

-- it all waits for the model, so nothing hitches halfway down
function KeySummary.DropWeapon(hero, OnLand)
	-- photo mode, alt-z or a cutscene
	if not UIParent:IsVisible() then return end
	if not view then NewView(hero) end
	view.OnLand = OnLand
	-- the interface scale can change between two of these
	view:SetScale(SCALE * BUI.Pixel.PixelSize(1))
	view:SetPoint('CENTER', hero, 'TOP', 0, -BELOW)
	view:Show()
	LoadWeapon()
	RunNextFrame(QuietBanners)
end
