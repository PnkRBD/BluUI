local _, BUI = ...

local KeySummary = BUI.KeySummary
local Card = BUI.Auras.KeystoneCard
local Events = BUI.Events
local Pixel = BUI.Pixel
local Fights = BUI.DamageMeter.Fights
local Controls = BUI.BUILibClient.Controls
local Widget = BUI.BUILibClient.Widget
local Color = BUI.ThemeColor
local Scale = Pixel.Scale

local WINDOW_KEY = 'KeySummary.Window'
local LINK = 'buikey'

KeySummary.WIDTH, KeySummary.PAD = 680, 12
KeySummary.GOOD, KeySummary.BAD = { 0.31, 0.83, 0.42 }, { 0.886, 0.341, 0.298 }
local WIDTH, PAD = KeySummary.WIDTH, KeySummary.PAD
local GOOD, BAD = KeySummary.GOOD, KeySummary.BAD

-- 0, 0 sits this far under the top edge
local TOP_GAP = 100
-- from the top down, the line and the table go in between
local HERO = { height = 92, title = 35, place = 59, gap = 9, dimmed = 0.66 }
local FACTS = { top = 101, height = 40, value = 13, gap = 6 }
local LINE_TOP, TABLE_TOP = 141, 210
local FOOTER = { height = 36, button = 23, bottom = 7, hint = 360 }
-- puts the small text on the same line as the bigger one before it
local DROP = 3

-- a warrior's swing, then Colossus Smash
local SOUND = { swing = 20298, hit = 23738, gap = 0.34 }
local BANNERS = { 'ChallengeModeCompleteBanner', 'BossBanner' }

local window
local shown, picked

local function Settings()
	return BUI.GetDB().keySummary
end

local function PassMouse(button)
	BUI.Dragging.PassTo(button, window)
end
KeySummary.PassMouse = PassMouse

local function Play(sound)
	PlaySound(sound, BUI.GetDB().general.soundChannel)
end

-- Blizzard has a banner of its own for these, right on top of ours
local function SetBannerAlpha(alpha)
	for _, name in ipairs(BANNERS) do
		-- the keystone one isn't loaded until the first key is done
		local banner = _G[name]
		if banner then banner:SetAlpha(alpha) end
	end
end

-- half a pixel smears letters this small, so no CENTER here. extra is what else goes in behind the text
local function Center(text, wide, top, extra)
	text:SetPoint('TOPLEFT', Pixel.Snap((wide - text:GetStringWidth() - (extra or 0)) / 2), -Scale(top))
end

-- the two count as one, or it hangs to the right
local function CenterBoth(big, small, wide, top, gap)
	Center(big, wide, top, Scale(gap) + small:GetStringWidth())
	small:SetPoint('TOPLEFT', big, Pixel.Snap(big:GetStringWidth() + Scale(gap)), -Scale(DROP))
end

local function BuildHero()
	local hero = CreateFrame('Frame', nil, window)
	hero:SetPoint('TOPLEFT')
	hero:SetPoint('TOPRIGHT')
	hero:SetHeight(Scale(HERO.height))
	Card.AddPainting(hero, HERO.height)
	hero.picture:SetVertexColor(HERO.dimmed, HERO.dimmed, HERO.dimmed)

	hero.title = hero:CreateFontString(nil, 'OVERLAY')
	Pixel.SetFont(hero.title, BUI.C.FONT_PATH, 36, '')
	hero.title:SetPoint('CENTER', hero, 'TOP', 0, -Scale(HERO.title))
	hero.place = Card.NewText(hero, 16)
	hero.time = Card.NewText(hero, 13)

	local close = Controls.Icon(hero, { preset = 'close', size = 18, idleColor = { 1, 1, 1, 0.7 }, onClick = KeySummary.Close })
	close:SetPoint('TOPRIGHT', Scale(-8), Scale(-8))
	window.hero = hero
end

local function BuildFact(index)
	local fact = CreateFrame('Frame', nil, window)
	fact:SetHeight(Scale(FACTS.height))
	fact.label = Card.NewText(fact, 11)
	fact.value = Card.NewText(fact, 17)
	fact.extra = Card.NewText(fact, 13)
	window.facts[index] = fact
	return fact
end

local function FooterButton(text, width)
	local button = BUI.Skinning.SmallButton(window, width, FOOTER.button, text)
	PassMouse(button)
	return button
end

local function TurnOff()
	Settings().enabled = false
	KeySummary.Close()
	BUI.NotifyModuleChange('keySummary')
end

local function AskTurnOff()
	BUI.Modals.Confirm({
		title = 'Are you sure?',
		message = "The summary won't open after your keys anymore. Settings > Skinning turns it back on.",
		confirmText = "Don't show again",
		fullscreen = true,
		onConfirm = TurnOff,
	})
end

local function BuildFooter()
	local quiet = FooterButton("Don't show again", 110)
	quiet:SetPoint('BOTTOMLEFT', Scale(PAD), Scale(FOOTER.bottom))
	quiet:SetScript('OnClick', AskTurnOff)
	local close = FooterButton('Close', 72)
	close:SetPoint('BOTTOMRIGHT', -Scale(PAD), Scale(FOOTER.bottom))
	close:SetScript('OnClick', KeySummary.Close)
	window.hint = Card.NewText(window, 11)
end

local function Place()
	local settings = Settings()
	window:ClearAllPoints()
	window:SetPoint('TOP', settings.offsetX, settings.offsetY - Scale(TOP_GAP))
	Widget.PinToPixels(window)
end

local function SaveSpot()
	local settings = Settings()
	local x = BUI.Dragging.GetCenterOffset(window)
	settings.offsetX = math.round(x)
	settings.offsetY = math.round(window:GetTop() - UIParent:GetTop() + Scale(TOP_GAP))
	BUI.NotifyModuleChange('keySummary')
end

-- the teleport buttons lock the whole window in a fight, so they come off before it starts
local function OnShow()
	Events:Register('PLAYER_REGEN_DISABLED', WINDOW_KEY, function() window.people:DropKeys() end)
	Events:Register('PLAYER_REGEN_ENABLED', WINDOW_KEY, function() window.people:PlaceKeys() end)
	window.people:PlaceKeys()
end

local function OnHide()
	Events:UnregisterAll(WINDOW_KEY)
	SetBannerAlpha(1)
	if not InCombatLockdown() then window.people:DropKeys() end
	Card.ForgetCast()
end

local function Build()
	window = Card.NewWindow('BUI_KeySummary')
	window:SetSize(Scale(WIDTH), Scale(TABLE_TOP + KeySummary.TABLE_HEIGHT + FOOTER.height))
	BUI.Dragging.MakeDraggable(window, {
		skipClickThrough = true,
		wholePixels = true,
		keepPlacement = true,
		onRightClick = KeySummary.Close,
		onPositionChanged = SaveSpot,
	})
	table.insert(UISpecialFrames, 'BUI_KeySummary')

	window.facts = {}
	BuildHero()
	window.line = KeySummary.NewLine(window)
	window.line:SetPoint('TOPLEFT', Scale(PAD), -Scale(LINE_TOP))
	window.people = KeySummary.NewTable(window)
	window.people:SetPoint('TOPLEFT', 0, -Scale(TABLE_TOP))
	BuildFooter()
	window:SetScript('OnShow', OnShow)
	window:SetScript('OnHide', OnHide)
	Pixel.OnScaleChange(WINDOW_KEY, Place)
end

local function PaintHero()
	local hero, place, _, limit = window.hero, C_ChallengeMode.GetMapUIInfo(shown.map)
	local left = limit - shown.seconds
	Card.PaintPicture(hero.picture, WIDTH / HERO.height, shown.map)
	local level = CreateColor(unpack(shown.isTimed and GOOD or BAD)):WrapTextInColorCode('+' .. shown.level)
	hero.title:SetText((shown.isTimed and 'KEY TIMED ' or 'KEY FAILED ') .. level)
	hero.place:SetText(place)
	hero.time:SetText(Fights.Clock(math.abs(left)) .. (left >= 0 and ' left on the timer' or ' over the timer'))
	CenterBoth(hero.place, hero.time, Scale(WIDTH), HERO.place, HERO.gap)
end

-- the key you used goes up and to another dungeon, so it's with whoever had that one before
local function KeyNow(run, level)
	local maybe
	for _, person in ipairs(run.people) do
		if person.keyLevel == level then
			if person.hadMap == run.map then return Card.DungeonName(person.keyMap) end
			-- not everybody tells us what they have
			if not person.hadMap then maybe = Card.DungeonName(person.keyMap) end
		end
	end
	return maybe
end

local function FactsOf(run)
	local best = run.best
	local facts = {
		{ label = 'Time', value = Fights.Clock(run.seconds) },
		{ label = 'Your best before', value = best and Fights.Clock(best.seconds) or 'None yet', extra = best and '+' .. best.level },
		{ label = 'Deaths', value = run.deathCount, extra = run.timeLost > 0 and 'cost ' .. Fights.Clock(run.timeLost) },
	}
	-- no rating without a season
	if run.rating then
		local gain = run.rating - (run.oldRating or run.rating)
		table.insert(facts, { label = 'Your rating', value = math.round(run.rating), extra = gain > 0 and '+' .. math.round(gain), isGain = true })
	end
	if run.isTimed then
		local level = run.level + run.upgrades
		table.insert(facts, { label = 'The key is now', value = '+' .. level, extra = KeyNow(run, level) })
	end
	return facts
end

local function PaintFact(fact, info, wide)
	fact.label:SetText(info.label)
	fact.label:SetTextColor(Color('skinLabel'))
	Center(fact.label, wide, 0)
	fact.value:SetText(info.value)
	fact.value:SetTextColor(Color('skinTitle'))
	fact.extra:SetText(info.extra or '')
	if info.isGain then
		fact.extra:SetTextColor(unpack(GOOD))
	else
		fact.extra:SetTextColor(Color('skinTitle'))
	end
	CenterBoth(fact.value, fact.extra, wide, FACTS.value, info.extra and FACTS.gap or 0)
end

local function PaintFacts()
	local facts = FactsOf(shown)
	local wide = Scale(WIDTH - PAD * 2) / #facts
	for index, info in ipairs(facts) do
		local fact = window.facts[index] or BuildFact(index)
		fact:SetWidth(wide)
		fact:SetPoint('TOPLEFT', Pixel.Snap(Scale(PAD) + (index - 1) * wide), -Scale(FACTS.top))
		PaintFact(fact, info, wide)
		fact:Show()
	end
	BUI.Tools.PoolHideFrom(window.facts, #facts + 1)
end

local function PaintHint()
	window.hint:SetText(picked and KeySummary.FightText(shown.fights, picked) or 'Click a boss or a pull to see just that one')
	window.hint:SetTextColor(Color('skinLabel'))
	Center(window.hint, Scale(WIDTH), FOOTER.hint)
end

local function PaintFight()
	window.line:Paint(shown, picked)
	window.people:Paint(shown, picked)
	PaintHint()
end

-- nothing picked is the whole key, and so is clicking the same one again
function KeySummary.Pick(fight)
	picked = fight ~= picked and fight or nil
	PaintFight()
end

local function Paint()
	Card.PaintWindow(window)
	PaintHero()
	PaintFacts()
	PaintFight()
end

local function IsOpen()
	return window and window:IsShown()
end

-- names, loot and keys come in one after the other
KeySummary.Repaint = BUI.Dispatcher.New(function()
	if IsOpen() then Paint() end
end)

local function Celebrate()
	-- photo mode, alt-z or a cutscene
	if not UIParent:IsVisible() then return end
	Play(SOUND.swing)
	C_Timer.After(SOUND.gap, function()
		if IsOpen() then Play(SOUND.hit) end
	end)
	RunNextFrame(function()
		if IsOpen() then SetBannerAlpha(0) end
	end)
end

function KeySummary.Show(run, isFresh)
	if not window then Build() end
	window:Hide()
	shown, picked = run, nil
	Paint()
	Place()
	window:Show()
	if isFresh then Celebrate() end
end

function KeySummary.Close()
	window:Hide()
end

-- the sliders need something to move
function KeySummary.OnMoved()
	if IsOpen() then Place() else KeySummary.Show(KeySummary.Sample()) end
end

-- there's always the last one, or a made up one
function KeySummary.Toggle()
	if IsOpen() then return KeySummary.Close() end
	local last = BUI.db.char.keySummary
	if last then
		KeySummary.Show(last)
	else
		BUI.Print('No key finished yet, so this one is made up.')
		KeySummary.Try()
	end
end

function KeySummary.SayInChat(run)
	local place = C_ChallengeMode.GetMapUIInfo(run.map)
	BUI.Print(('%s +%d in %s |cff71d5ff|H%s|h[Show summary]|h|r'):format(place, run.level, Fights.Clock(run.seconds), LINK))
end

LinkUtil.RegisterLinkHandler(LINK, function()
	if BUI.db.char.keySummary then KeySummary.Show(BUI.db.char.keySummary) end
end)
