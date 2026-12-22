local _, BUI = ...

local GroupFrames = {}
BUI.GroupFrames = GroupFrames

GroupFrames.STYLE_NAME = 'BluUI-Group'
GroupFrames.FRAME_PREFIX = 'BUI_Group'
GroupFrames.AURA_KINDS = { 'buffs', 'debuffs', 'bigDef', 'crowdControl' }

-- how far above the frame each thing sits
GroupFrames.Layers = {
	auras = 10,
	aggro = 18,
	selection = 20,
	indicators = 25,
}

GroupFrames.headers = {}

local IsSecret = BUI.Tools.IsSecretValue

function GroupFrames.GetDB()
	return BUI.GetDB().groupFrames
end

function GroupFrames.ClassColor(unit, frame)
	if not frame.decoy then return BUI.Tools.GetUnitClassColor(unit) end
	local color = RAID_CLASS_COLORS[frame.decoy.class]
	return color.r, color.g, color.b
end

function GroupFrames.PlayerRole()
	local spec = C_SpecializationInfo.GetSpecialization()
	if not spec then return nil end
	return (select(5, C_SpecializationInfo.GetSpecializationInfo(spec)))
end

local function UnitRole(unit)
	local role = UnitGroupRolesAssigned(unit)
	if IsSecret(role) then return nil end
	if role ~= 'NONE' then return role end
	-- nobody assigns you a role when you're solo
	if UnitIsUnit(unit, 'player') then return GroupFrames.PlayerRole() end
end

function GroupFrames.FrameRole(frame)
	if frame.decoy then return frame.decoy.role end
	return frame.unit and UnitRole(frame.unit)
end

-- healers show mana even in cat form
function GroupFrames.DisplayPowerType(unit)
	if UnitRole(unit) == 'HEALER' then return Enum.PowerType.Mana end
end

function GroupFrames.ResolveGrowth(anchorPoint, growDirection)
	local horizontal = anchorPoint:find('RIGHT') and 'LEFT' or 'RIGHT'
	local vertical = anchorPoint:find('BOTTOM') and 'UP' or 'DOWN'
	if growDirection == 'LEFT' or growDirection == 'RIGHT' then return growDirection, vertical end
	return horizontal, growDirection or vertical
end

local pending

local function RunRefresh()
	local section, aurasOnly = pending.section, pending.aurasOnly
	pending = nil
	GroupFrames.InvalidateLargeRaidSettings()

	local Work = aurasOnly and GroupFrames.RefreshAuras or GroupFrames.RefreshAll
	local key = (aurasOnly and 'GF.RefreshAuras:' or 'GF.RefreshAll:') .. (section or 'all')
	BUI.Events:AfterCombat(function() Work(section) end, key)
end

-- a slider calls this all day, so it runs once per frame
function GroupFrames.Refresh(section, aurasOnly)
	if not pending then
		pending = { section = section, aurasOnly = aurasOnly }
		C_Timer.After(0, RunRefresh)
		return
	end
	if pending.section ~= section then pending.section = nil end
	if not aurasOnly then pending.aurasOnly = false end
end
