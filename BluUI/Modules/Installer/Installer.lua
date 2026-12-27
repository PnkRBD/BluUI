local _, BUI = ...

local Installer = {}
BUI.Installer = Installer

-- dark is a black bar on white, so the missing health is what lights up
Installer.FRAME_STYLES = {
	{ key = 'classglass', name = 'Class Glass', glass = true, uf = {
		transparentHealth = true,
		healthBarAlpha = 0.35,
		classColorHealth = true,
		classColorPower = true,
		bgColor = { 0.05, 0.05, 0.06, 0.55 },
	} },
	{ key = 'classsolid', name = 'Class Solid', uf = {
		transparentHealth = false,
		healthBarAlpha = 1,
		classColorHealth = true,
		classColorPower = true,
		bgColor = { 0.1, 0.1, 0.1, 0.8 },
	} },
	{ key = 'darkglass', name = 'Dark Glass', dark = true, glass = true, uf = {
		transparentHealth = true,
		healthBarAlpha = 0.85,
		classColorHealth = false,
		classColorPower = false,
		healthColor = { 0, 0, 0, 1 },
		bgColor = { 1, 1, 1, 1 },
	} },
	{ key = 'darksolid', name = 'Dark Solid', dark = true, uf = {
		transparentHealth = false,
		healthBarAlpha = 1,
		classColorHealth = false,
		classColorPower = false,
		healthColor = { 0, 0, 0, 1 },
		bgColor = { 1, 1, 1, 1 },
	} },
}

local function LooksLike(settings, look)
	for key, value in pairs(look) do
		local mine = settings[key]
		local isSame = mine == value or type(value) == 'table' and tCompare(mine, value)
		-- everybody drags the opacity around, it's still the same look
		if not isSame and key ~= 'healthBarAlpha' then return false end
	end
	return true
end

-- a profile that never picked one can still look like one, nil if it doesn't
function Installer.AppliedStyle()
	local settings = BUI.GetDB().unitFrames
	local _, style = FindInTableIf(Installer.FRAME_STYLES, function(style)
		if settings.frameStyle then return style.key == settings.frameStyle end
		return LooksLike(settings, style.uf)
	end)
	return style
end

-- used to be one switch for the whole account, that still counts until a profile has its own
function Installer.MatchesGroupFrames()
	local matches = BUI.GetDB().unitFrames.matchGroups
	if matches == nil then return BUI.db.global.installerMatchGroups end
	return matches
end

function Installer.SetMatchGroupFrames(enabled)
	BUI.GetDB().unitFrames.matchGroups = enabled
end

function Installer.SyncGroupFrames()
	if not Installer.MatchesGroupFrames() then return end
	local profile = BUI.GetDB()
	local look = profile.unitFrames
	for _, group in ipairs({ 'party', 'raid' }) do
		local settings = profile.groupFrames[group]
		settings.transparentHealth = look.transparentHealth
		settings.healthOpacity = math.round(look.healthBarAlpha * 100)
		settings.useClassColor = look.classColorHealth
		settings.healthColor = CopyTable(look.healthColor)
		settings.bgColor = CopyTable(look.bgColor)
		settings.absorb.color = CopyTable(look.shieldColor)
		settings.healAbsorb.color = CopyTable(look.healAbsorbColor)
	end
	BUI.GroupFrames.Refresh()
end

function Installer.ApplyFrameStyle(style)
	-- a copy, or changing a color later changes the style too
	local settings = BUI.GetDB().unitFrames
	MergeTable(settings, CopyTable(style.uf))
	settings.frameStyle = style.key
	Installer.SyncGroupFrames()
	BUI.ExportImport.RefreshAllModules()
end

function Installer.Open()
	BUI.Events:AfterCombat(function()
		if BUI.PageEngine.EnsureLoaded() then BUI.OptionsWindow.Open('setup') end
	end, 'Installer.Open')
end
