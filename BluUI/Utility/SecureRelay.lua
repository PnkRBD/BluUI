local _, BUI = ...

local SecureRelay = {}
BUI.SecureRelay = SecureRelay

local CLICK_NUMBER = { LeftButton = '1', RightButton = '2' }
local VALUE_ATTRIBUTE = { macro = 'macrotext', click = 'clickbutton' }
local LEVEL_ABOVE = 20
local HIDE_IN_COMBAT = [[ if name == 'state-combat' and value == '1' then self:Hide() end ]]

-- one invisible secure button for everybody, it sits on top of whatever the mouse is over
local relay
local current
local dragged
local specs = setmetatable({}, { __mode = 'k' })

local function RunScript(host, script, ...)
	local handler = host:GetScript(script)
	if handler then handler(host, ...) end
end

local function Release()
	if not InCombatLockdown() then relay:Hide() end
end

local function ClearClicks()
	relay:SetAttribute('type1', nil)
	relay:SetAttribute('type2', nil)
end

local function SetClick(host)
	ClearClicks()
	local spec = specs[host]
	local kind, value = spec.action(host)
	if not kind or not value then return false end
	local number = CLICK_NUMBER[spec.button or 'LeftButton']
	relay:SetAttribute('type' .. number, kind)
	relay:SetAttribute(VALUE_ATTRIBUTE[kind] .. number, value)
	return true
end

local function Refresh(host)
	if current ~= host or InCombatLockdown() then return end
	if not SetClick(host) then Release() end
end

local function OnPreClick()
	if current and specs[current].fresh and not InCombatLockdown() then SetClick(current) end
end

local function OnPostClick(_, button, down)
	local host = current
	if not host or down then return end
	local spec = specs[host]
	RunScript(host, spec.forward or 'OnClick', button)
	if spec.fresh then Refresh(host) end
end

local function OnDragStart()
	if not current or not current:GetScript('OnDragStart') then return end
	ClearClicks()
	dragged = current
	RunScript(dragged, 'OnDragStart')
end

local function StopDrag()
	local host = dragged
	dragged = nil
	if host then RunScript(host, 'OnDragStop') end
end

local function OnDragStop()
	if not dragged then return end
	StopDrag()
	Release()
end

-- what you drag leaves the button behind. hide it then and nobody hears you let go
local function OnLeave()
	if not dragged then Release() end
end

-- combat can take it away in the middle of a drag
local function OnHide()
	current = nil
	StopDrag()
end

local function Build()
	relay = CreateFrame('Button', 'BUI_SecureRelay', UIParent, 'SecureActionButtonTemplate, SecureHandlerAttributeTemplate')
	relay:RegisterForClicks('AnyDown', 'AnyUp')
	relay:SetAttribute('useOnKeyDown', false)
	relay:RegisterForDrag('LeftButton')
	relay:SetPropagateMouseMotion(true)
	relay:SetAttribute('_onattributechanged', HIDE_IN_COMBAT)
	RegisterAttributeDriver(relay, 'state-combat', '[combat] 1; 0')
	relay:SetScript('OnLeave', OnLeave)
	relay:SetScript('PreClick', OnPreClick)
	relay:SetScript('PostClick', OnPostClick)
	relay:SetScript('OnDragStart', OnDragStart)
	relay:SetScript('OnDragStop', OnDragStop)
	relay:HookScript('OnHide', OnHide)
	relay:Hide()
end

local function PlaceOver(host)
	local left, bottom, width, height = host:GetRect()
	if not left or width <= 0 or height <= 0 then return false end
	local scale = host:GetEffectiveScale() / UIParent:GetEffectiveScale()
	relay:ClearAllPoints()
	relay:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', left * scale, bottom * scale)
	relay:SetSize(width * scale, height * scale)
	relay:SetFrameStrata(host:GetFrameStrata())
	relay:SetFrameLevel(host:GetFrameLevel() + (specs[host].level or LEVEL_ABOVE))
	return true
end

local function OnHostEnter(host)
	if InCombatLockdown() or dragged or current == host then return end
	if not relay then Build() end
	if not SetClick(host) or not PlaceOver(host) then return end
	current = host
	relay:Show()
end

local function OnHostHide(host)
	if current == host and not dragged then Release() end
end

function SecureRelay.Attach(host, spec)
	local isHooked = specs[host] ~= nil
	specs[host] = spec
	if isHooked then return end
	host:HookScript('OnEnter', OnHostEnter)
	host:HookScript('OnHide', OnHostHide)
end

function SecureRelay.Slash(command)
	local text = _G['SLASH_' .. command .. '1']
	if text then return 'macro', text end
end
