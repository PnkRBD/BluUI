local _, BUI = ...

local Datatext = BUI.Datatext

local online = 0

Datatext.Register('friends', {
	name = 'Friends', show = 'showFriends', label = 'Friends:',
	events = {
		'FRIENDLIST_UPDATE', 'BN_FRIEND_INFO_CHANGED', 'BN_FRIEND_ACCOUNT_ONLINE', 'BN_FRIEND_ACCOUNT_OFFLINE',
		'BN_CONNECTED', 'BN_DISCONNECTED', 'GROUP_ROSTER_UPDATE', 'PLAYER_ENTERING_WORLD',
	},
	Read = function()
		local before = online
		local _, battleNet = BNGetNumFriends()
		online = C_FriendList.GetNumOnlineFriends() + battleNet
		return online ~= before
	end,
	OnEvent = function()
		Datatext.Update('friends')
		Datatext.RefreshSocial('friends')
	end,
	Value = function(_, Colored) return Colored(online) end,
	Sample = function(_, Colored) return Colored(8) end,
	OnClick = function(button)
		if button ~= 'LeftButton' then return end
		-- the secure click is gone in combat, this one still works
		if InCombatLockdown() then ToggleFriendsFrame() end
		return true
	end,
	secure = function() return 'click', QuickJoinToastButton end,
	OnEnter = function(hit) Datatext.OpenSocial(hit, 'friends') end,
	options = {
		{ label = 'Show BattleTag', key = 'socialShowBattleTag', shared = true },
	},
})
