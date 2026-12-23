local _, BUI = ...

local Skin = BUI.Skinning

local EVENT_KEY = 'Skin.QueuePopups'

local context = Skin.Define('queuepopups', {
	name = 'Queue Popups',
	description = 'Dungeon, raid and PvP ready dialogs, role checks and queue invites, with a countdown until the queue expires.',
	icon = 'Interface/Icons/INV_Misc_PocketWatch_01',
})
local Button, Close, Window = context.Button, context.Close, context.Window

local dungeonEnds, pvpEnds = 0, 0
local dungeonCountdown = Skin.Countdown(function() return dungeonEnds - GetTime() end)
local pvpCountdown = Skin.Countdown(function() return pvpEnds - GetTime() end)

local function AddCountdown(countdown, frame)
	if frame._buiCountdown then return end
	local text = frame:CreateFontString(nil, 'OVERLAY')
	Skin.TipFont(text, 'body')
	text:SetJustifyH('LEFT')
	text:SetPoint('TOPLEFT', frame, 'TOPLEFT', 10, -8)
	frame._buiCountdown = text
	countdown.Add(text)
end

local function OnProposal()
	dungeonEnds = GetTime() + 40
	dungeonCountdown.Start()
end

local function OnPvpReady(dialog)
	local index = dialog.activeIndex
	pvpEnds = GetTime() + (index and GetBattlefieldPortExpiration(index) or 0)
	pvpCountdown.Start()
end

local function SkinPopup(popup, buttons, roles)
	context.FadeArt(popup.Border)
	context.FadeRegions(popup)
	context.Shell(popup)
	for _, button in ipairs(buttons) do Button(button) end
	for _, role in ipairs(roles or {}) do Skin.TipRoleButton(context, role) end
	Skin.TipFaceTree(popup, 1)
end

local function SkinReadyDialog(dialog, countdown)
	context.FadeArt(dialog.Border)
	context.Fade(dialog.bottomArt)
	context.Shell(dialog)
	Button(dialog.enterButton)
	Button(dialog.leaveButton)
	Skin.TipFaceTree(dialog, 2)
	AddCountdown(countdown, dialog)
end

Window('LFGInvitePopup', { skin = function(popup)
	SkinPopup(popup, { LFGInvitePopupAcceptButton, LFGInvitePopupDeclineButton }, popup.RoleButtons)
end })

Window('LFDRoleCheckPopup', { skin = function(popup)
	SkinPopup(popup, { LFDRoleCheckPopupAcceptButton, LFDRoleCheckPopupDeclineButton },
		{ LFDRoleCheckPopupRoleButtonTank, LFDRoleCheckPopupRoleButtonHealer, LFDRoleCheckPopupRoleButtonDPS })
end })

Window('RolePollPopup', { skin = function(popup)
	SkinPopup(popup, { RolePollPopupAcceptButton },
		{ RolePollPopupRoleButtonTank, RolePollPopupRoleButtonHealer, RolePollPopupRoleButtonDPS })
	Close(RolePollPopupCloseButton)
end })

Window('LFGDungeonReadyStatus', { skin = function(status)
	SkinPopup(status, {})
	Close(LFGDungeonReadyStatusCloseButton)
	AddCountdown(dungeonCountdown, status)
end })

Window('LFGDungeonReadyDialog', {
	skin = function(dialog)
		SkinReadyDialog(dialog, dungeonCountdown)
		Close(LFGDungeonReadyDialogCloseButton)
	end,
	install = function()
		BUI.Events:Register('LFG_PROPOSAL_SHOW', EVENT_KEY, context.Guard(OnProposal))
		BUI.Events:Register('LFG_PROPOSAL_DONE', EVENT_KEY, dungeonCountdown.Stop)
		BUI.Events:Register('LFG_PROPOSAL_FAILED', EVENT_KEY, dungeonCountdown.Stop)
		BUI.Events:Register('LFG_PROPOSAL_SUCCEEDED', EVENT_KEY, dungeonCountdown.Stop)
	end,
})

Window('PVPReadyDialog', {
	skin = function(dialog)
		SkinReadyDialog(dialog, pvpCountdown)
		Close(PVPReadyDialogCloseButton)
	end,
	show = OnPvpReady,
	install = function(dialog) dialog:HookScript('OnHide', pvpCountdown.Stop) end,
})

Window('ReadyStatus', { skin = function(status)
	SkinPopup(status, {})
	Close(status.CloseButton)
end })

Window('LFGListApplicationDialog', { skin = function(dialog)
	SkinPopup(dialog, { dialog.SignUpButton, dialog.CancelButton }, { dialog.TankButton, dialog.HealerButton, dialog.DamagerButton })
	context.TextBox(dialog.Description)
end })

Window('LFGListInviteDialog', { skin = function(dialog)
	-- the role icon is a plain picture on the frame, it would fade with the rest
	context.Keep(dialog.RoleIcon)
	SkinPopup(dialog, { dialog.AcceptButton, dialog.DeclineButton, dialog.AcknowledgeButton })
end })

context.OnDisable(function()
	dungeonCountdown.Stop()
	pvpCountdown.Stop()
end)
