# 5.27.0

Edit mode: type /edit to move, size and anchor everything BluUI puts on your screen. Also five new themes, more tags and a danger zone.

**Edit mode**

Type /edit, right-click the minimap icon, or use the Edit mode button in the settings window. Every frame gets a dark box with its name. Drag a box to move it, drag an edge to resize it, and right-click it for its settings. The arrow keys nudge it one pixel, ten with Shift. Ctrl+Z and Ctrl+Y undo and redo. Esc backs out, and asks before saving what you changed.

Frames snap to each other and to a grid. You can anchor a frame to another one so it follows, match its width or height, and center it. Teal boxes are anchored to something.

Test fight plays a short made up fight, so you see what comes up and where: alerts, cast bars, party and raid frames, buffs and debuffs. Ready layouts set up a Healer, Damage or Tank screen in one click.

Frames stacked on each other get a number. Click it to spread them out, then put them back or hide them all while you work. Frames saved outside your screen are listed so you can bring them in.

Hover the logo on the bar for hints and keybinds, and click it to open BluUI.

**Themes**

Five new themes that color the whole window: Tokyo Night, Dracula, Ayu Dark, Synthwave '84 and Rosé Pine.

**Unit frames**

The unit frame settings are on fewer pages, with two settings on a line.

New tags: [perhp:1] shows 84.3, and there are tags for missing health, heal absorbs, incoming heals, health and level colors, your class resource and time away.

**Tooltips**

A rule for combat: show tooltips, hide them, or only show them while a key is held.

**Settings**

The minimized settings window is a slim bar. A new Danger zone can clear your action bars, the Cooldown Manager, keybinds and Edit Mode layouts, and makes a backup first.

**Other changes**

Holy paladins with Beacon of Virtue get a reminder while it is ready. Mana on the second power bar is always a percent. The Mythic+ group card is a bit smaller. A cooldown bar of your own keeps its first icon in place when icons come and go, so Grow left really grows to the left.

New installs fit the screen at 1080p. They start with one power stack for every spec with the cast bar on top, even rows of cooldowns, and a damage meter that is locked in place.

**Fixes**

Cooldown icons no longer throw errors after a profile switch or a scale change. The damage meter no longer errors after importing or switching a profile. See-through rows stay see-through after a theme or profile change. Hovering a datatext no longer errors. Empty sample bars no longer show under the player frame. Chat messages are kept after a reload again when another addon also writes chat lines.

**Under the hood**

The damage meter copies a finished pull over a few frames instead of all at once, and asks who got hit once when you hover a row. Party and raid frames no longer ask the game to hide debuffs it can't hide on friends.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.26.1

Fixes the settings window.

**Fixes**

After switching, importing or copying a profile, the settings window could stop opening and show an error every time you tried. It opens again.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.26.0

Backups for your macros, keybinds, bars, Edit Mode and settings, one tooltip spot for every profile, and a party preview that shows everything.

**Please check these after updating**

Auto repair, repairing with guild money, selling junk, putting your key in and accepting invites are back on for existing profiles. Only new profiles start with them off. If you had switched any of them off yourself, switch them off again under Settings.

**Backups**

A new Backups page under Profiles. BluUI saves your macros, keybinds, action bars, Edit Mode layouts and settings the first time you log in each day, if anything changed. Weekly backups can be switched on, and the disk icon saves one right away. Open a backup to see what's different and restore the parts you want. What you have now is saved first, so you can always go back.

**Tooltips**

The tooltip spot can be the same on every profile, and a profile that wants its own can opt out. Tooltip settings can be copied from another profile. Tooltips now use the same spot in and out of combat.

**Party and raid frames**

The preview on the Party and Raid pages now shows the power bar, absorbs, borders, texts, icons and dispel colors, so you can see what each setting does.

**Setup**

Setup shows your party and raid frames next to the player and target, and has a switch for portraits.

**Other changes**

The key level in the group list is gold so it stands out. The summary after a key no longer shows the weapon, the sound stays. A distance of 0 touches the edge of the screen for the chat, the damage meter and tooltips too. The minimap icon, addon list and settings window have a new logo.

**Fixes**

The looks in Setup apply again, and the screen no longer stays dark after closing it. The objective tracker can be dragged all the way down. Item icons on the character panel and bag bar stay zoomed in. The Warband icon no longer covers the score in tooltips.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.25.0

BluUI gets its own damage meter, a summary after every Mythic+ key, portraits, a new Setup and settings pages with live previews.

**Please check these after updating**

Auto repair, repairing with guild money, selling junk, putting your key in and accepting invites are off by default now. If you never changed them yourself they turn off with this update, so switch the ones you want back on under Settings, Automation.

Celebrations, the confetti and the Help page are gone.

**Damage meter**

A new damage meter that you switch on from the Modules page. It comes in four looks: Thin lines, Full bars, See-through and Ember. Open more windows, link them together, or let them match your chat. Click a player to see their spells, look back at earlier fights and keys, and see what killed someone in the deaths list. You can copy the whole setup from another profile.

**Mythic+**

When a key ends, a window shows how the run went. Bring it back any time with /bui key.

The group card has dungeon art, scores and a teleport button with a cast bar. The key re-roll alert shows your new key when a run ends, and teleports are found in every game language.

**Setup**

Setup offers ready-made hunter and paladin profiles, importing your own, and steps for action bars and nameplates. Opening it no longer deletes profiles nobody uses, and trying a scale no longer sticks to your old profile.

**Unit, party and raid frames**

The player and target frames can show a portrait, inside the frame or behind the bar.

Pick which buffs and debuffs show with plain switches, and see the result on the party and raid pages. The new Filters page has a live preview, can pin or hide single buffs and debuffs, and can hide buffs over 2 hours.

**Tooltips**

Player tooltips show class and spec icons, Mythic+ score, faction colour, away tags, and the mount with where it comes from. Item level of other players can be turned on. Items show how many fit in a stack.

Pick which IDs show, the text sizes, the colour of guild names and titles, and where tooltips go by default. They can wait for Shift, Ctrl or Alt, and hide instantly instead of fading.

**Minimap**

Pick a spot on the screen for the minimap, and a distance of 0 touches the edge. Each icon bar has its own page, the difficulty icon has its own size and position, and the right-click menu is smaller. The flyout button turns red when BugSack catches an error.

**Chat**

Your last 100 messages are back after a reload. Chat buttons can sit in the tab line or on any side of the chat, and you pick which ones show.

**Power, cast bar and alerts**

The Power page has a live preview, and Automatic skips mana on specs that never look at it. The secondary bar has the same options as the primary one.

The tick marks on channelled spells were redone from the game's own spell timings.

Holy Paladins get beacon reminders and an Empyrean Legacy alert, and Mages get stack bars for Arcane Salvo and Freezing. Buff alerts keep working after a reload inside a key.

Cursor rings come in new shapes, with a thickness setting and a dot.

**Auction house, professions and the Great Vault**

Restock is a list of things you want to keep in your bags. Make it under Settings, then buy what's missing from the panel beside the auction house. Saved recipes have a bookmark in the recipe list, and recrafts can be saved too. The Great Vault shows how many bonus rolls you have.

**Objective tracker**

The tracker has a position setting, drags up and down in keys again, and its lines no longer overlap. You can turn the camera next to the dungeon objectives again.

**Settings window**

The Dashboard is new, with paintings for the week and your characters. Datatext, Appearance, Theme, Visibility, Modules, Skinning and Profiles have new pages, most with a live preview. Profiles lists every character with its profile, and export and import fit on one page. Quality of life and Markers moved into Settings. All pop-ups share one look, the minimized window is one small bar, and /bui photo hides everything but the settings window.

**Fixes**

Fixed bugs in the Cooldown Manager, power bars, minimap, tooltips, tracker, character and inspect windows, auction house, quest windows and profile imports. Macros are no longer deleted in combat. Hidden Blizzard windows behind ours no longer react to the mouse.

**Under the hood**

Most of the code was cleaned up and a lot of unused code is gone. Settings last saved before version 5.5 are no longer converted.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.
# 5.24.0

The main power bar can be see-through, and power bars no longer snap back when the Cooldown Manager is off.

**Power**

The primary bar has a new Transparent bar option, like unit frames. The filled part is see-through at the fill opacity you pick, and the empty part keeps the background colour.

Power bars anchored to the Cooldown Manager can be dragged anywhere, and moved with the Horizontal and Vertical settings, while the Cooldown Manager is off. Before, they snapped back to the middle of the screen. Turn it back on and they sit under it again.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.
# 5.23.0

BluUI now dresses the game's tooltips, adds a Mythic+ loot window, saved recipes for the auction house, its own quest list for the tracker, and minimap icon bars you build yourself.

**Tooltips**

Game tooltips get BluUI's look and a Tooltips page in the sidebar. Pick the font, size and scale, the background colour and opacity, and the border. Item tooltips can take a border in the item's quality colour and player tooltips in their class colour.

Anchors sets where each kind of tooltip shows and whether it shows at all, separately out of combat and in combat: things in the world (players, creatures and objects like feasts), unit frames, action bars, and bags and bank. Each can show, show only while you hold Shift, or hide, and sit at the game's spot, at the cursor, to either side of the cursor, or next to what you point at. Gap sets how far from the cursor.

Health shows as a percent next to the name or on its own line instead of a bar. Unit info adds class colour names, what the unit is targeting, who in your group is targeting it, group role, guild rank, and whether player titles show. Coloured lines paints creature names by friend or foe, the guild line, the spec line in class colour, and the level by difficulty. IDs adds the item, spell, NPC, quest, currency, mount or achievement ID.

Compared items sit a little apart instead of touching.

**Mythic+ loot**

A new window lists this season's dungeon loot at the key level you pick, and raid loot by difficulty, and lets you mark what you want. Open it from the crown in Premade Groups, from the minimap bar, or with /bui ml.

**Professions and the auction house**

Save a recipe with the plus at the end of a crafting order row, the button on the order page, or the control on a profession recipe. Saved recipes opens a panel beside the auction house with the materials and their prices; buy them one at a time, or press Buy all and click (or scroll the mouse wheel) once per purchase to walk every saved recipe.

The auction house and the crafting order window list their categories as one flat list with a bar on the picked one, and the order window's gold box matches the auction house.

**Objective tracker**

The tracker gets its own quest list, with a cog beside the title for Auto-accept, Auto-complete and folding. It stays off during Mythic+ keys so it never covers the key timer, and in scenarios it sits under the scenario block. The scenario tracker sits where the quest list does, drags by its header and lost its big box. Quest icons are sharper, quest tooltips sit a little away from the tracker, and buttons other addons put on the Professions heading show on the Crafting heading. Your tracker colours, font and opacity are no longer reset.

**Minimap**

Minimap icons go on bars you build, inside the map's corner or outside along its border, with their own look and spacing. Bars can be linked to move together, one bar can be a flyout, right-click an icon to hide it in the flyout, and bars that run into each other back up instead of overlapping. The flyout opens toward the side with room. The unread mail icon no longer turns black.

**Character sheet**

The header shows your level big and your name in class colour. The currency panel lists warband currencies from your other characters, moves them with one click and folds its headings, and the sheet makes room for the currency transfer window. The Sets tab keeps the set you last equipped marked.

**Cursor**

The Cursor page puts its live preview across the top, each ring has its own reset, and the cast ring no longer drops mid-cast.

**Custom bars**

Custom bars are rebuilt. They can anchor to the mouse cursor, hide spells you don't know and trinkets you aren't wearing, and sit flush with the frame they anchor to.

**Premade Groups**

Search leads the bar with auto search, filters and sort sit on the left, and the window counts your applications and shows declined and expired totals. Group notes are grey and the main buttons are no longer pink.

**Party and raid frames**

Group auras sit inside the frame, raid debuffs are on and raid buff timers are off by default. The large raid layout scales its aura icons, and frames re-read auras when someone else takes a slot.

**Alerts**

Alert text takes [stacks] for a count. Holy Paladins get Infusion of Light and Hand of Divinity alerts. Loot toasts stack downward when their anchor is in the top half of the screen.

**Friends and guild**

The Friends popup has a filter funnel at the right of the title: in game only, favorites only, hide app and mobile, and favorites first. It lights up while a filter is on.

**Settings window**

The settings window matches the Premade Groups look. Side menus are narrower and tighter, changed rows get a Reset link, rows alternate stripes, and toolbar icons are all the same size. The Shrink button is gone; Minimize does the job. Lines stay one pixel at any window size and text stays sharp while you resize. Pop-up prompts use the window colours.

**Look**

Every window uses the character window's background. Datatext popups and the minimap menu match Premade Groups. The dashboard's cards are square and lighter. Chat ships with Expressway. Slug rendering on the Appearance page sharpens outlined text.

**Nameplates**

The nameplate profile BluUI offers is updated; you'll be asked once to import it.

**Under the hood**

oUF updated to 14.3.2 and the other libraries updated, with unused ones dropped. Large clean-up of BluUI's own library. Group frames and custom bars do less work. Glows stop cleanly when a newer glow library loads mid-session. Dropdowns no longer error with Font not set, lists no longer go blank when their content shrinks while scrolled down, and imported profile names are capped at 50 letters.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.
# 5.22.1

Premade Groups gets a Back button.

**Premade Groups**

The window now has a Back button next to Start a group. It takes you to the group finder's category list, so you can switch to raids, custom groups or anything else without reloading.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.
# 5.22.0

Premade Groups now covers raids, with a cleaner window and a rebuilt Start a Group page, and party and raid frames get new aura options.

**Premade Groups**

The window now opens for this expansion's raids as well as Mythic+ dungeons. Raids have their own filters (difficulty, playstyle, has a tank, has a healer, fits my group) and their own sort (newest, open slots, most members), and each group shows its tanks, healers and damage dealers and how full it is.

The list is one wide column with the leader's name and server on every row. Filters is one button with a header over each part, and anything you change shows as a tag beside it; click a tag to clear it. Damage type and Damage dealers (melee or ranged) are new filters.

Languages, regions and hidden servers sit on tabs in one list. Type a server's name to hide or flag it.

The dungeon squares across the top are bigger and show only this season's dungeons. The new Top icons option lines them up on the left, in the middle, or stretched across the window with the dungeon's art. Raids show their full names.

Sign up is a small word on each row, and it turns into Signed up · Cancel once you apply. Groups you can't join move to the bottom of the list.

Start a Group is rebuilt: the dungeon squares across the top with your keystone marked, difficulty and playstyle as buttons down the left, title and description on the right, and Back and List group at the foot. Back takes you to the group list you came from.

The window follows your accent colour as soon as you change it, and it closes when combat starts so it can't get stuck open.

The Classic layout and Show group comp options, the footer buttons and the Blizzard group finder button are gone.

**Portals**

The portal column beside Premade Groups is always there, and its options moved to the window's cog. The docked portal list and the minimap Portals panel close when combat starts.

**Party and raid frames**

The new Raid Frame Debuffs rule shows the debuffs Blizzard's own raid frames show in combat. The new Hide longer than option hides auras that last longer than the time you pick, and auras with no duration.

Party buffs now start on My Healing Buffs, for new setups and for setups still on the old default.

**Under the hood**

- Aura frames on party, raid and unit frames no longer rebuild when combat starts or ends.
- The dispel highlight and aura lists skip built-in hidden debuffs they could never show.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.
# 5.21.6

Fixes for the cooldown manager, group finder, loot rolls, quests and the objectives tracker, and less background work for features that are switched off.

**Cooldown manager**

Turning a cooldown row off removes its custom icons and stops the cooldown and charge checks that belonged to it.

Glows from BluUI's own alerts are no longer cut short when the game ends a proc alert on the same icon.

Centered buff icons stay hidden while the cooldown manager is faded to zero. Custom bars coming back from zero opacity are rebuilt instead of shown as they were left.

Buff bars anchored to the inside of another frame land in the right place, a border size of 0 removes the border from the bars and their icons, and the bars apply your settings after a profile switch or import.

In the options, Alert settings on an icon's right-click menu opens the alert for the icon you clicked. Text size sliders start at 1. Hide icons past the last row applies to both rows when their settings are linked. Resetting the buff bar Bars row moves the bars right away, and the Horizontal slider is locked while a free frame is centered.

**Unit frames**

With shields set to Fill the empty area, the shield bar follows your health as it changes.

Role icons on party and raid frames update again on game versions before 12.1.5.

**Group finder**

Role filters saved by another character no longer stay switched on for a character that cannot fill that role. They are cleared when the group finder opens, so the list is not filtered without you knowing.

**Combat res tracker**

The tracker no longer flashes when a charge comes back, and the Glow when a charge returns option is gone. The timer stays on screen between recharges and sits in the top left of the icon by default. The tracker keeps listening for charges inside instances, so it shows up when the fight or key starts.

**Loot, quests and objectives**

Loot roll frames stay on their own anchor when another roll arrives.

Automatic quest turn-in keeps working after a quest that asks for currency.

The objectives header stays hidden when it is switched off, and the quest filter checkboxes line up with the tracker text.

**Minimap**

Minimap buttons that their own addon hides are collected into the button drawer again. The BluUI button still follows its own show or hide setting.

**Class trackers**

Class trackers run only for the spec they belong to and only while switched on. A tracker that found nothing to track looks again on the next two pulls.

**Combat logging**

The combat log indicator updates as soon as logging is switched on or off instead of checking every two seconds.

**Less work**

- Pet warnings react to changes instead of every pet health update.
- The Bloodlust tracker, assist highlight, cursor click ring and combat logging only listen to the game while they are switched on.
- Threat, experience, title, guild, loot spec and spec changes are only listened for on your own character.
- Icons set to hide at zero are rechecked once a frame instead of once per event.
- The dashboard stops listening while it is closed.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.21.5

A cleaner chat tab, chat settings that apply, and settings that work without a toggle or reload.

**Chat**

The selected chat tab has a plain underline the width of its name. The soft glow behind the name is gone.

Changing the chat font size now applies to every chat window and is kept after a reload. Renamed tabs keep the BluUI look. With the copy chat button turned off, the lock button moves up into its place. Hidden chat stays hidden when the chat skin is turned back on, and Reset to defaults brings it back.

Scrolling and channel name abbreviations do less work.

**Settings**

These now take effect right away, or after a profile switch or import, without turning them off and on or reloading:

- The BluUI minimap button follows the show or hide setting of your spec profile at login.
- Minimap buttons hidden in their own addon's settings stay hidden instead of showing up in the drawer.
- Cast bars stay off while the cast bar module is off, and the Kill Command overlay stays off while Buff tracking is off.
- Party frames set to match their anchor's width keep that width when other settings change.
- Power bars, the combat timer and combat res apply your settings after a profile switch or import.
- Skins follow your spec profile at login, and skinned window tabs pick up the theme colours after a profile switch or import.
- Always Show on a custom cooldown icon takes effect as soon as you click it.
- The Buff time on cooldowns switch is no longer ignored after a reload.

**Cooldown manager**

The Move icons individually row is gone from the options. It no longer did anything.

**Profiles**

Profile exports no longer include your chat history.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.21.4

Unit frames that stay put through a reload in combat, and a green glow for Cobra Shot.

**Unit frames**

Reloading in combat no longer leaves the player and target frames out of place until the fight ends. Frames attached to a cooldown row were placed before the row had all its icons, and could not be moved again in combat. They now come back exactly where they were, and follow the row again once you are out of combat.

**Hunter**

Beast Mastery: when Cobra Shot lights up at 4 Cobra Fang stacks, its glow in the cooldown manager is green. The colour and an on/off switch are on the Cobra Fang alert in Class alerts. A glow colour you set for Cobra Shot in icon management still wins.

**Cooldown manager**

Hidden icons skip one more piece of work when their cooldown updates.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.21.3

Fixes for the professions window, the applicant list and the keystone card, and less work when you press a cooldown or leave combat.

**Professions**

Opening a profession no longer raises an error. The error stopped the skin partway, so the recipe details, rank bar, specialisations and crafting orders kept the default look. The whole window is skinned again.

**Premade Groups**

The applicant list no longer raises an error when the game has no colour for an applicant's score. The score shows in white instead. The same goes for every other place BluUI shows a Mythic+ score.

**Keystone reminder**

The card keeps up when someone joins or leaves. It refreshes again a moment later, once the game knows the new player's role and key, and when the leader or the roles change.

The card says FILLING only while your group is listed for Mythic+. A party that is not listed shows PARTY and its size instead.

**Cooldown manager**

Pressing a cooldown does less work. When an icon that shows only on cooldown appears or hides, or the buff row re-centres, BluUI used to re-place everything attached to the cooldown rows. It now does that only for a row that has something attached, and only when the change affects it.

**Auras**

Aura icons that first appear during a fight are no longer styled a second time when the fight ends.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.21.2

A fix for custom cooldown manager icons that stopped updating, a healthstone icon that stayed hidden, and item cooldowns that show sooner.

**Cooldown manager**

Custom spell and item icons in the viewers update again. Since 5.21.0 they could freeze after they were first drawn, so a potion kept its old count and never showed its cooldown.

An item icon that hides when you have none, such as a healthstone, appears when you get the item. Since 5.21.0 it could stay hidden if you logged in without one.

Item icons show their cooldown as soon as the game reports it. A healthstone could take a moment to grey out after you used it. Custom bars got the same change.

**Premade Groups**

Hovering an applicant also shows their profile from your Mythic+ score addon.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.21.1

A fix for potion icons that stayed dim while you had plenty in your bags.

**Cooldown manager**

A potion icon no longer dims when you carry a different quality than the one you added. BluUI counts every quality on one icon, but it checked whether you could use the exact one from your list, so the icon looked unusable while you carried another. It now checks the one in your bags, for the dim and for the cooldown. Custom bars got the same fix.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.21.0

A new minimap menu, inviting past a pending invite in Premade Groups, reload buttons that work again, and a lighter cooldown manager.

**Minimap**

The Tracking & Tools menu is now a plain list. Your zone sits at the top, each tracking section is a row that opens its checklist beside the menu, and Settings, Calendar and Reload follow. Calendar shows how many invites are waiting.

**Reload buttons**

Reload buttons in the minimap menu and in BluUI's dialogs work again. Since patch 12.1.7 the game could refuse them with a blocked action error. If the game still refuses one, BluUI says so in chat and you can type /reload.

**Premade Groups**

When someone you invited has not answered yet, you can invite another applicant instead of waiting or delisting. The Invite button turns red in that case. Clicking it shows a warning first, because the invite turns your group into a raid. Turn it back into a party before you start.

**Cooldown manager**

Item and potion counts are asked from the game directly. BluUI no longer reads through your bags every time they change.

Quality and fleeting versions of a potion are still counted together. A variant BluUI does not know is no longer merged on its own; add it in the potion's priority list.

The icon management page opens faster. It builds only the viewer list you are looking at, and the others when you pick them.

**Cast bars**

The interrupt ready line is placed once per cast and ignores the global cooldown.

**Unit frames**

Aura rows that are switched off stop tracking auras.

**Look**

Square corners on the minimap menu, the keystone card and the datatext hover panels.

**Fonts**

With Slug rendering on, text now scales smoothly instead of snapping to whole sizes.

**Under the hood**

/bui perf cdm runs a one second benchmark of the cooldown manager and prints the time and garbage of each piece of work.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.20.1

A Sound switch on class alerts that really mutes them, and lighter unit frames, group frames and cooldown manager.

**Class alerts**

The switch on a class alert's Sound row now mutes the row. Before, it only turned the spoken text on, so a picked sound kept playing with the switch off. Speaking the text has its own Say it switch under What to say.

The switch starts on. If you picked a sound and want it quiet, turn the switch off.

**Unit frames**

Health bars, shield bars and boss frames do less work per event. Shield bars only refill the part that changed, and a boss frame is only rebuilt when the boss in its slot changes. The target of target frame no longer runs its own aura timer.

**Party and raid frames**

Hidden party and raid frames stop tracking auras until they show again.

**Cooldown manager**

Custom bars only refresh the spells whose cooldown changed.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.20.0

Ready for patch 12.1.7, a settings window that shrinks to a card, and party and raid frames you drag into place.

**Patch 12.1.7**

Blizzard rebuilt several windows in this patch. The mailbox, loot roll popups, professions book and recipe list, collections tabs and toy box, the minimap and the group listing form are skinned again without errors. The new voice chat choice when you list a group is skinned too.

**Settings window**

The settings window has a minimize button. Minimized, it turns into a small card you can drag anywhere, with shortcuts to the pages you pick. The minimize and close buttons have bigger hover boxes.

**Party and raid frames**

The eye on the Party frames and Raid frames pages now unlocks the frames. Drag them into place, then right-click to lock.

Raid health does less work per update. Heal prediction sizing is skipped when no prediction bars are shown, and dead or offline state is only reapplied when it changes.

**Chat**

Chat lines stay off the right edge of the frame. Copied chat no longer keeps a stray space where an icon was.

**Fixes**

Buff bars resize when the row they are anchored to changes width.

The cache toast background stays hidden every time the toast shows.

The minimap menu drops the tracking count, and the zone line stays inside its box.

The add datatext dropdown no longer starts on a Pick one placeholder.

**Under the hood**

Pixel snapping is switched off on every widget type. The perf report covers more of the party and raid frames.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.19.3

A lighter cooldown manager in combat, and two fixes for where its icons sit and when they show.

**Cooldown manager**

Trinket and item icons do far less work on every key press. An item's cooldown is only read again when a cast could have changed it, and equipped trinkets are read from their slot. Potion and item counts are only redrawn when the number changes.

Always show now works on the trinket and racial slot icons.

Moving a viewer is saved to your Edit Mode layout whenever it changes, not only in the first seconds after login.

**Under the hood**

The perf report says how many rows fell below each cut, marks scripts shared with frames outside BluUI, and counts real item cooldown reads.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.19.2

Chat wraps the way it used to, and a crash in the skinned windows is gone.

**Chat**

Long messages continue under the time again. The Align wrapped lines switch is gone, and a profile that had it on is reset the first time this version loads.

**Fixes**

Skinned windows no longer throw an error while a guarded hook is being named. The character sheet hit it on every refresh.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.19.1

Two small follow-ups to 5.19.0.

**Power text**

The primary power type is worked out once per form, spec or display-power change instead of on every power tick.

**Under the hood**

The perf report lists every guarded skin hook under its own call site, so a busy hook in a skinned window can be named instead of counted.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.19.0

Chat lines that wrap under the name, a cooldown manager that reacts in the frame an event lands, and a profiler that names what called what.

**Chat**

Long messages continue under the name instead of under the time. Turn it off under Messages, Align wrapped lines, if you prefer the old flow. Timestamps are drawn plain.

**Cooldown manager**

Custom icons and custom bars update in the frame their event arrives. The old code held cooldown, usable, aura and bag changes back by up to a tenth of a second and rescanned bags on a delay. The same clean-up went through the rest of the addon: secondary stats, the dispel callout, the objective tracker, the merchant and trainer windows, the currency, reputation and portal panels, and the dashboard all refresh on the next frame instead of on a timer.

Ctrl-click to detach single icons is gone. Positions saved for detached icons are cleared the first time this version loads.

**Character sheet**

The vault icon is cropped to a centred square and zoomed to fill its slot. Stat sections can be dragged into the order you want.

**Premade Groups**

The servers summary sits clear of its label and reads shorter. Category buttons the game never created no longer throw an error.

**Under the hood**

/bui perf lists the most called BluUI functions with who called them and how often, counts BluUI's own secret-value checks exactly, names glow frames and Blizzard template code running on BluUI frames, and reports its own overhead. Every secret-value check in the addon goes through one function so that count is BluUI's alone.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.18.0

Portals docked beside the group finder, stat tooltips kept off the character sheet, and windows that move the moment you drag them.

**Portals in Premade Groups**

Press Portals in the Premade Groups window to dock your portals beside it, as a rail of icons or as the list. The rail names each dungeon by its initials, shows your best key on the icon, and ends in a cog that switches between the rail and the list.

**Character sheet**

Stat tooltips sit outside the sheet, to the right of the panel or of the settings panel when that is open, so they no longer cover your character. Hovering a stat shows how much of it each piece of gear gives, the same way pinning one does.

**Windows and menus**

Every BluUI window starts moving after the first few pixels of a drag instead of waiting on the game to notice one. Clicking outside a Premade Groups menu closes it and the click still lands where you aimed it. Dropdown menus stay solid and on top.

**Under the hood**

Work that waits for combat to end is spread across frames so leaving combat does not hitch. Player aura changes are read once through a shared helper, group frames and proc alerts take their events from the shared bus instead of frames of their own, and the pixel snapping hooks are brought up to date. The perf report names the file and line behind every dispatcher.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.

# 5.17.0

Range fading for target, focus and boss frames, text placement for every aura icon, and three small fixes.

**Range fade**

Target, focus and boss frames can fade while the unit is out of your range. Turn it on from the frame's board under Range fade, with separate opacity for in and out of range. Enemies fade past your longest ranged ability, up to 40 yards. Players you can neither attack nor heal fade past 28 yards out of combat, which is all the game reports for them.

**Aura text**

Buffs and debuffs on unit frames, party frames and raid frames now have a position and pixel offsets for the stack count and the cooldown text, the same as the buff frames. They live under the text tool on each aura row.

**Fixes**

The keystone reminder card waits for combat to end before it resizes or moves. The durability tooltip no longer says nothing is equipped. Venomforged gear shows its track whatever wording the tooltip uses.

Updating by hand: delete the old BluUI and BluUI_Options folders, then extract the new ones. Your settings are kept. Restart the game rather than /reload.
