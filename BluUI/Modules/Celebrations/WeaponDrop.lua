local _, BUI = ...

local Animation = BUI.Confetti.Animation
local Motion = BUI.BUILibClient.Motion

local WeaponDrop = {}
BUI.WeaponDrop = WeaponDrop

-- everything is laid out for a screen this high, then scaled to yours. more makes it all smaller
local SCREEN = 4000
-- how far above the middle it sits
local LIFT = 1368
local TIME = { arrive = 0.2, fall = 0.16, hit = 0.5, shake = 0.3, still = 1.6, leave = 4.8, fade = 0.5 }

-- a warrior's swing on the way down, Colossus Smash when it hits
local SOUND = { swing = 20298, hit = 23738 }

-- the tip ends up halfway down the title
local WEAPON = { length = 506, tip = -137, lean = 0.13, turn = math.rad(110), flip = -2.4, spin = 5, fromX = 90, fromY = 1200 }
-- same shape as Blizzard's artifact window. tall is how much fits in it, measured off screenshots
local VIEW = { width = 1.455 * SCREEN, inset = 0.143 * SCREEN, camera = 4, tall = 0.322 }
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
local GROUND = -20
local DUST_COUNT = 24
local STONE_COUNT = 20

local TITLE_FONT, FONT = 'Accidental Presidency', BUI.C.WINDOW_FONT
local SIZE = { title = 145, place = 54, number = 66, gain = 47, label = 40 }
local FACTS = { y = -336, width = 230, height = 92, up = 23, line = 4, gap = 12, wait = 0.45, count = 0.7 }

-- a painting of the place behind the words, the weapon sticks out over the top. dimmed so you can read them
local BOX = { width = 2106, height = 656, top = 129, line = 4, narrow = 0.6, open = 0.35 }
local DIMMED = 0.66
local EDGE = { 0.145, 0.145, 0.176 }
-- a few old places have no picture at all
local DARK = { 0.02, 0.024, 0.035 }
local DIVIDER = 0.22

local BANNERS = { 'ChallengeModeCompleteBanner', 'BossBanner' }

local show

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
	puff:SetPoint('CENTER', 0, GROUND)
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
	stone:SetPoint('CENTER', 0, GROUND)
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

local function LoadWeapon(model)
	model:ClearModel()
	show.ruler:ClearModel()
	local weapon = YourWeapon()
	if weapon then
		model:SetItemAppearance(weapon)
	else
		-- empty hands get a better one
		model:SetItem(ASHBRINGER)
	end
end

-- hangs the weapon by its tip. they all lie along x in their files, grip at 0
local function Pose(model, angle, spin, x, y)
	local pitch, half = math.pi / 2 + angle, model.half
	local unit = half * 2 / WEAPON.length
	local distance = SCREEN * unit / VIEW.tall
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

local function WholePixels(size)
	local _, screenHeight = GetPhysicalScreenSize()
	local pixel = SCREEN / screenHeight
	return math.round(size / pixel) * pixel
end

-- half a pixel smears letters this small. it's centered, so the size has to be even
local function Text(parent, size)
	local text = parent:CreateFontString()
	BUI.SetFont(text, BUI.FetchFont(FONT), WholePixels(size / 2) * 2, '')
	return text
end

local function Arrival(region, delay)
	local arrival = region:CreateAnimationGroup()
	arrival:SetToFinalAlpha(true)
	Fade(arrival, 0.2, 0, 1):SetStartDelay(delay)
	return arrival
end

local function ShowGain(fact)
	if fact.to > fact.from then fact.pop:Play() end
end

local function CountUp(fact)
	if not fact.to then return end
	Motion.To(fact, 'dropRating', fact.to, FACTS.count, { from = fact.from, easing = Motion.Ease.outCubic, onComplete = ShowGain })
end

-- a number with its name under it
local function NewFact(index)
	local fact = CreateFrame('Frame', nil, show.words)
	fact:SetSize(FACTS.width, FACTS.height)
	fact.number = Text(fact, SIZE.number)
	fact.number:SetPoint('CENTER', 0, WholePixels(FACTS.up))
	-- your dps can be secret, and nobody gets to measure that. so the rating has its own
	fact.rating = Text(fact, SIZE.number)
	fact.label = Text(fact, SIZE.label)
	fact.label:SetPoint('CENTER', 0, WholePixels(-36))
	fact.gain = CreateFrame('Frame', nil, fact)
	fact.gain:SetSize(90, SIZE.gain)
	fact.gain.text = Text(fact.gain, SIZE.gain)
	fact.gain.text:SetPoint('LEFT')
	fact.gain.text:SetTextColor(0.29, 0.89, 0.44)
	if index > 1 then
		local divider = fact:CreateTexture()
		divider:SetColorTexture(1, 1, 1, DIVIDER)
		divider:SetSize(WholePixels(FACTS.line), FACTS.height)
		divider:SetPoint('CENTER', fact, 'LEFT')
	end

	fact.arrival = Arrival(fact, FACTS.wait)
	fact.arrival:SetScript('OnFinished', function() CountUp(fact) end)
	fact.pop = fact.gain:CreateAnimationGroup()
	fact.pop:SetToFinalAlpha(true)
	Fade(fact.pop, 0.14, 0, 1)
	local land = Animation(fact.pop, 'Scale', 0.14)
	land:SetSmoothing('IN')
	land:SetScaleFrom(1.6, 1.6)
	land:SetScaleTo(1, 1)
	return fact
end

local function SetFact(fact, info, x)
	Motion.Finish(fact, 'dropRating')
	fact.pop:Stop()
	fact.gain:SetAlpha(0)
	fact.arrival:Stop()
	fact:SetAlpha(0)
	fact:SetShown(info ~= nil)
	if not info then return end

	fact:SetPoint('CENTER', WholePixels(x), WholePixels(FACTS.y))
	fact.label:SetText(info.label)
	fact.from, fact.to = info.from, info.to
	fact.number:SetText(info.text or '')
	fact.rating:SetShown(info.to ~= nil)
	if not info.to then return end

	-- same color your score has in tooltips
	fact.rating:SetTextColor(BUI.Tools.DungeonScoreColor(info.to):GetRGB())
	-- held on its left, or it wobbles while it counts
	fact.rating:SetText(BreakUpLargeNumbers(info.to))
	local half = WholePixels(fact.rating:GetStringWidth() / 2)
	fact.rating:SetPoint('LEFT', fact, 'CENTER', -half, WholePixels(FACTS.up))
	fact.counted = info.from
	fact.rating:SetText(BreakUpLargeNumbers(info.from))
	fact.gain:SetPoint('LEFT', fact, 'CENTER', WholePixels(half + FACTS.gap), WholePixels(16))
	fact.gain.text:SetText('+' .. info.to - info.from)
end

Motion.RegisterProperty('dropRating', nil, function(fact, value)
	value = math.round(value)
	if value == fact.counted then return end
	fact.counted = value
	fact.rating:SetText(BreakUpLargeNumbers(value))
end)

-- Blizzard has a banner of its own for these, right on top of ours
local function QuietBanners()
	local alpha = show:IsShown() and 0 or 1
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
	for _, flight in ipairs(show.debris) do flight:Restart() end
	show.placeArrival:Play()
	for _, fact in ipairs(show.facts) do fact.arrival:Play() end
end

local function Drop(stage, clock)
	local age = clock - TIME.hit
	local fallen = math.clamp((clock - TIME.fall) / (TIME.hit - TIME.fall), 0, 1)
	local above = 1 - fallen ^ 3
	local shiver = age > 0 and math.sin(age * 46) * 0.05 * math.exp(-age * 5.5) or 0
	local tip = LIFT + WEAPON.tip + above * WEAPON.fromY
	Pose(show.model, WEAPON.lean + shiver + above * WEAPON.flip, above * WEAPON.spin, above * WEAPON.fromX, tip)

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

-- a cutscene after the boss hides the whole UI, don't come back after it
local function Clear()
	show:Hide()
	show.life:Stop()
	-- cut off halfway it skips to the end, that shouldn't make a sound
	show.stage.isFalling, show.stage.hasLanded = true, true
	Motion.Finish(show.stage, 'weaponDrop')
	show.model:ClearModel()
	show.ruler:ClearModel()
	QuietBanners()
end

local function Leave()
	Motion.To(show, 'alpha', 0, TIME.fade, {
		-- a model doesn't fade along with its parent
		onUpdate = function(_, alpha) show.model:SetModelAlpha(alpha) end,
		onComplete = show.Hide,
	})
end

local function Start()
	local win = show.win
	show.title:SetText(win.title)
	show.placeArrival:Stop()
	show.place:SetText(win.place)
	show.place:SetAlpha(0)
	local middle = (#win.facts + 1) / 2
	for index, fact in ipairs(show.facts) do SetFact(fact, win.facts[index], (index - middle) * FACTS.width) end

	Motion.To(show.stage, 'weaponDrop', TIME.still, TIME.still, { from = 0, easing = Steady })
	show:SetAlpha(1)
	show.model:SetModelAlpha(1)
	show.life:Restart()
	-- a scale animation shrinks every piece on its own, so the box goes wider instead
	local wide = WholePixels(BOX.width)
	Motion.To(show.box, 'width', wide, BOX.open, { from = wide * BOX.narrow, easing = Motion.Ease.outCubic })
end

local function OnWeaponLoaded(model)
	model:MakeCurrentCameraCustom()
	model:UseModelCenterToTransform(false)
	model:SetLight(true, LIGHT)
	model:SetModelAlpha(0)
	show.ruler:SetModelByFileID(model:GetModelFileID())
end

local function OnRulerLoaded(ruler)
	local bottomX, _, _, topX = ruler:GetActiveBoundingBox()
	show.model.half = (topX - bottomX) / 2
	Start()
end

local function Layer(level)
	local layer = CreateFrame('Frame', nil, show.stage)
	layer:SetSize(SCREEN, SCREEN)
	layer:SetPoint('CENTER', 0, LIFT)
	layer:SetFrameLevel(show.stage:GetFrameLevel() + level)
	return layer
end

local function AddWeapon()
	local model = CreateFrame('PlayerModel', nil, show.stage)
	model:SetSize(VIEW.width, SCREEN)
	model:SetPoint('CENTER')
	model:SetViewInsets(VIEW.inset, VIEW.inset, 0, 0)
	model:SetFrameLevel(show.stage:GetFrameLevel() + 1)
	model:SetScript('OnModelLoaded', OnWeaponLoaded)
	show.model = model

	-- only a model scene can tell how long a model is
	local scene = CreateFrame('ModelScene', nil, show)
	scene:SetSize(1, 1)
	scene:SetPoint('TOPLEFT')
	show.ruler = scene:CreateActor(nil, 'ModelSceneActorTemplate')
	show.ruler:SetAlpha(0)
	show.ruler:SetOnModelLoadedCallback(OnRulerLoaded)
end

local function AddBox()
	local box = CreateFrame('Frame', nil, show)
	box:SetHeight(WholePixels(BOX.height))
	box:SetPoint('TOP', show, 'CENTER', 0, WholePixels(LIFT + BOX.top))
	local edge = box:CreateTexture()
	edge:SetColorTexture(unpack(EDGE))
	edge:SetAllPoints()

	-- the picture stays put while the box opens over it
	local line = WholePixels(BOX.line)
	local window = CreateFrame('Frame', nil, box)
	window:SetPoint('TOPLEFT', line, -line)
	window:SetPoint('BOTTOMRIGHT', -line, line)
	window:SetClipsChildren(true)
	local dark = window:CreateTexture(nil, 'BACKGROUND')
	dark:SetColorTexture(unpack(DARK))
	dark:SetAllPoints()
	show.picture = window:CreateTexture()
	show.picture:SetSize(BOX.width, BOX.height)
	show.picture:SetPoint('CENTER')
	show.picture:SetVertexColor(DIMMED, DIMMED, DIMMED)
	show.box = box
end

local function NewShow()
	show = CreateFrame('Frame', 'BUI_WeaponDrop', UIParent)
	show:SetAllPoints()
	show:SetFrameStrata('FULLSCREEN_DIALOG')
	show:Hide()
	show.life = show:CreateAnimationGroup()
	Fade(show.life, TIME.arrive, 0, 1)
	Animation(show.life, 'Animation', TIME.leave)
	show.life:SetScript('OnFinished', Leave)
	show.stage = CreateFrame('Frame', nil, show)
	show.stage:SetSize(SCREEN, SCREEN)
	-- over the picture, that one is two levels up already
	show.stage:SetFrameLevel(show:GetFrameLevel() + 2)
	AddBox()
	AddWeapon()

	local dust, stones = Layer(2), Layer(3)
	show.words = Layer(4)
	show.debris, show.facts = {}, {}
	for _ = 1, DUST_COUNT do table.insert(show.debris, NewPuff(dust)) end
	for index = 1, STONE_COUNT do table.insert(show.debris, NewStone(stones, index)) end

	show.title = show.words:CreateFontString()
	BUI.SetFont(show.title, BUI.FetchFont(TITLE_FONT), SIZE.title, '')
	show.title:SetPoint('CENTER', 0, -120)
	show.place = Text(show.words, SIZE.place)
	show.place:SetPoint('CENTER', 0, WholePixels(-215))
	show.placeArrival = Arrival(show.place, FACTS.wait)
	for index = 1, 3 do show.facts[index] = NewFact(index) end
	show:SetScript('OnHide', Clear)
end

function WeaponDrop.IsPlaying()
	return show ~= nil and show:IsShown()
end

-- it all waits for the model, so nothing hitches halfway down
function WeaponDrop.Play(win)
	-- photo mode, alt-z or a cutscene
	if not UIParent:IsVisible() then return end
	if not show then NewShow() end
	show:Hide()
	-- the interface scale can change between two of these
	show:SetScale(UIParent:GetHeight() / SCREEN)
	show.win = win
	BUI.Auras.KeystoneCard.PaintPicture(show.picture, BOX.width / BOX.height, win.keyMap, win.instance)
	Motion.To(show, 'alpha', 0, 0)
	show:Show()
	LoadWeapon(show.model)
	RunNextFrame(QuietBanners)
end
