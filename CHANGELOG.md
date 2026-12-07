# Changelog

All notable changes to **Loot Pro** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [3.4.0] - 2026-12-06

### New Features
- Instance Reports, a new card on the Recap page. Loot Pro now saves a report for each dungeon and raid you run: how long it took, the bosses you killed and when, the gold you looted, how many items you looted, the XP you earned, and who in your group got what. Open them any time with Open Instance Reports, the minimap button's new Instance Reports action, or /lp report. The window keeps your last 10 runs (5 to 25 with Keep the Last), picks a run from a dropdown, and can delete one you do not want. Solo runs are recorded too, and on retail and WoW Forever you can add delves and scenarios.
- After a run, a popup near the top of your screen tells you its report is ready, and clicking it opens the report. Pick a clickable chat link instead, or turn the notice off and open reports when you like. The popup waits until you leave combat. Start Test Mode and the card's Test Notice button show a sample notice and a sample report.
- A run lasts until its last boss dies or the game marks it done, as it does for a finder dungeon, a Mythic+ key or a delve. Dying and running back never ends it, and leaving for up to 10 minutes, for a hearth or a disconnect, keeps it open. A run you leave unfinished with no boss killed is not saved.
- Boss loot is read from the boss loot banner as well as from chat, so it is still listed during encounters on retail and WoW Forever, and an item reported by chat, the banner and the roll results is counted once. Items won by a roll show the roll, such as Need 87. Group Members' Items sets the lowest quality listed for the others in your group, Uncommon and up by default, and your own items are always listed, with grays counted under Details.
- On retail and WoW Forever each report adds a Group stats table from the game's damage meter, with each player's damage, healing, interrupts and deaths. A Mythic+ run shows its key level, its time against the limit, and how many levels the key went up.

## [3.3.0] - 2026-11-30

### New Features
- Group Loot, a new page in the settings window after Notifications. Turn on Use Loot Pro Roll Windows and your group loot rolls show in Loot Pro's own style: one bar per roll in a stack you can place anywhere, each with the item, its countdown, and the Need, Greed, Transmog or Disenchant, and Pass buttons. Point at a bar for the item's tooltip, shift-click it to link it in chat, or ctrl-click it to try it on. You choose the scale, width, spacing, button size, text size, bar texture, background color, and which way the stack grows. Unlock Windows lets you drag the stack into place, and Start Test Mode shows sample rolls with pretend group members. It stays off until you turn it on. If XLoot's group loot or ElvUI's loot roll is already drawing your rolls, Loot Pro leaves them alone and says so on the page.
- Each roll can show its time left, its item level, and a mark before items you can equip and items that are an upgrade for you. Upgrades can get a green border, appearances you have not collected a blue one (retail and WoW Forever), and items on your Watch list a gold one, and the countdown can turn red as time runs out. Upgrades come from Loot Pro's own check and from Pawn when it is installed. On Classic Era, TBC Anniversary, and Mists of Pandaria Classic the green border and the upgrade mark need Pawn.
- See how each roll is going. Each button can show how many players picked it, and pointing at a button lists who picked it and what they rolled. Once you roll, the bar can stay up to show who is in the lead and then name the winner, with their role and the icon of the roll that won. Choose whether it closes, stays unless you passed, or stays until the winner, set the lowest quality that stays, and set how long rolls you won and lost stay up. The result can also be posted to the loot feed.
- Auto roll. List up to 50 items and Loot Pro rolls on them for you the moment their roll starts, with Need, Greed, Disenchant (Mists of Pandaria Classic), or Pass. Shift-click a roll button to add that item with that roll, and shift-click it again to remove it. On retail and WoW Forever a Greed or Transmog rule rolls Transmog when the item offers it and Greed when it does not. Need rules only roll once Allow Auto-Need is on, nothing is rolled under master loot, and the bind on pickup prompt is only answered for rolls Loot Pro made itself.

## [3.2.1] - 2026-11-14

### Bug Fixes
- Looting a corpse with nothing on it no longer leaves an empty loot window open until you close it. The window now closes by itself, and "No loot" shows briefly above the middle of your screen. This happened most often on WoW Forever.

## [3.2.0] - 2026-11-03

### New Features
- The settings window can now be moved out of the way and made smaller. Drag it by its title bar and it can hang partly off the left, right, or bottom edge of your screen, so you can see your feeds while you set them up. Its title bar always stays on screen, and it opens wherever you left it, even after a /reload. Reset All Settings puts it back in the middle. Scale on the General page now goes down to 50%. Thanks to Glamishi on CurseForge for the suggestion.

### Bug Fixes
- /lp whatsnew reset now always shows the latest notes again at your next login. When the newest release had only fixes, it showed nothing.

## [3.1.2] - 2026-11-02

### Improvements
- Added support for the upcoming retail patch 12.1.7, so Loot Pro is not flagged as out of date when it goes live.

## [3.1.1] - 2026-10-25

### Bug Fixes
- Turning off "Keep busy feeds up longer" now takes effect right away. Lines kept lingering for the longer busy time until you reloaded, and with "Pause fade while hovering the feed" on, they could vanish early without fading.
- Several gains of the same currency in quick succession now all count. When the amounts matched, as when AoE looting with Speedy AutoLoot, only the first gain reached the loot feed and the session recap. A gain the game reports twice still counts once.
- Bonus roll loot now counts as your own loot. It reaches the session recap and Notable Drops, and it can trigger watch and rare drop alerts. Before, it was treated as a party member's loot. (Mists of Pandaria Classic)
- Items you craft or get refunded now show as yours. They use your own minimum quality, still show with Display Party Loot turned off, show how many you own, and lose the "You create:" or "You are refunded:" text in Clean Mode. They stay out of the session recap and alerts, since they were not looted.
- With Clean Mode on and Use Coin Icons off, looted money now shows as + 12g 50s 20c instead of the full chat sentence.
- Test Mode's sample lines now follow Enable Clean Mode, Show Item Totals, and Use Coin Icons, so you can see those settings change while you tune them.
- Shift-clicking a framed loot row to link it in chat now uses the game's current chat function, so it keeps working once Blizzard removes the old one.
- Hide Blizzard's loot toasts no longer appears on Classic Era, TBC Anniversary, and Mists of Pandaria Classic, where it had nothing to hide.
- A saved setting with the wrong kind of value, such as after hand-editing the saved variables file, now goes back to its default at login instead of causing an error on every loot.
- A mistyped /lp command now says it is unknown instead of opening the settings window, and extra spaces between words no longer break a command. /lp config, /lp options, and /lp settings still open the window, and /lp help now lists /lp whatsnew reset.
- The watch list no longer accepts a shift-clicked currency, which could never trigger an alert, and says so. A full watch or block list now says an entry is already on the list instead of calling the list full.
- Automatic gray selling now credits the stack you actually sold when its size changed during the sale.
- Loot quality is now read correctly from item links written with the game's named quality colors, keeping rare drop alerts, line colors, and quality limits accurate. (Retail and WoW Forever)

### Improvements
- With Text Alignment set to Center, framed loot rows without an icon now center their text like the money and text rows beside them. Rows with an icon keep the icon on the left with the name beside it.
- The settings window now runs on the newest version of the library the Everything addons share. Loot Pro's colors no longer pick up another addon's color when that addon opens the color picker while you are choosing a Loot Pro color.
- The minimap button's tooltip now says Toggle Lock, the same as the General page.
- Under the hood, the loot and chat handling was reorganized so future updates have room to grow, and finished feed rows let go of their item details sooner.

## [3.1.0] - 2026-10-24

### New Features
- Text Alignment, Text Position, and Newest Line, three new settings on each feed's card on the Layout page, set separately for the loot feed and the combat feed. Text Alignment lines the text up with the left edge, the center, or the right edge of the feed. Text Position places the lines at the top, in the middle, or at the bottom of the feed's area when they do not fill it. Newest Line chooses whether a new line appears above the others or below them. All three work in the text feed and in framed rows, where Right also moves item icons to the right edge. Your feeds look exactly as they did before until you change them. Thanks to berserk_mcnulty62 on CurseForge for the suggestion.

### Improvements
- Match the Combat Feed now also copies the combat feed's text alignment, text position, and newest line.

## [3.0.0] - 2026-10-17

### New Features
- A brand new settings window. Loot Pro's options now open in the same window as Everything Quests, EQ Objective Tracker, Everything Delves, and Cooldown Master. A sidebar on the left holds nine pages: General, Layout, Notifications, Recap, Watch, Rare Drops, Block, Vendor, and About. Each page is laid out in cards. The window opens on the page you used last. Every setting carries over exactly as you left it, and nothing resets.
- Unlock Windows and Start Test Mode sit at the bottom of the Layout and Notifications pages, so you can drag a feed or fill both feeds with sample lines without leaving the page you are tuning. Start Test Mode turns into Stop Test Mode while the samples run, and closing the window still locks the feeds and ends the test. Unlock Windows replaces the Lock Windows button, and the minimap's Toggle Lock keeps it in step.
- Click any slider's number to type an exact value.
- Match the Combat Feed, at the bottom of the Loot Feed card on the Layout page, gives your loot feed the combat feed's font, text size, outline, fade, frame size, max lines, and frame scale in one click. It replaces Sync Combat Layout to Loot and Sync Combat Fonts to Loot.
- What's New now appears only for releases that bring new features. A release with only fixes stays quiet, and the next feature release lists it too, so nothing is missed. If you have been away for several versions, it lists everything since you last looked. Under Updates on the General page, choose a Popup window, a quiet Chat link, or Off, and Show What's New opens the notes any time.

### Improvements
- The Colors and Custom tabs are gone. Each color now sits at the right end of the switch for the line it paints, on the Notifications page, with the Quest Items color beside Color quest items. Start Test Mode shows your colors in the real feeds. Custom's feed settings joined the Layout page, which has one card for the loot feed, one for the combat feed, and one for settings that cover both. Custom's other settings are on the General page.
- Settings that do nothing while another one is off are dimmed until it is on. Show Item Totals dims while Clean Mode is off, Combine repeated drops while Framed loot rows is off, and the Rare Drops triggers until Color loot line by rarity, Flash the loot frame, or Play alert sound is on.
- Many settings that had no tooltip now have one, and three are corrected. Show Item Totals says it needs Clean Mode, Use Coin Icons explains when framed rows show coin icons anyway, and Show Combat Follower XP says it needs Display Experience.
- Clearer labels. "Inject Item Totals (e.g. 14)" is now "Show Item Totals", "Use Coin Icons (Clean Mode only)" is "Use Coin Icons", Display Combat Start, Display Combat End, Display Reputation Gain, and Display Reputation Loss are no longer in capitals, and the two combat text boxes no longer say "(Enter to Save)".
- The Watch and Block lists show each entry on its own row with an X to remove it, and a watched item shows its icon and its name in its quality color. Press Enter or Add to add an entry, or shift-click an item into the box. The count beside the box shows how full the list is, and says so when the list is full or the entry is already on it.
- The Recap page shows your session at a glance: Session time, Total gold, Gold per hour, and Items looted across the top, then where your gold came from, items per hour, and your loot by quality. Currencies and Notable Drops have their own cards, and Reset Session and Pause Timer sit at the bottom of the page.
- The About page shows your version and the game client you are on, links to Discord, CurseForge, GitHub, Report a Bug, and What's New, every slash command (now with /lp pause), the tutorials, the other addons (now with EQ Objective Tracker), and the whole changelog.
- Links open in a copy box you cannot accidentally type over.
- The Options Window scale on the General page now stops at the largest size that fits your screen.
- Escape closes the window out of combat. In combat, use its close button.

### Bug Fixes
- Hiding the interface with Alt-Z, or a cinematic playing, while the settings window is open no longer locks your feeds and stops Test Mode.

## [2.22.0] - 2026-10-08

### New Features
- Choose the sound for your alerts. A sound box under "Play Alert Sound" on the Watch tab, and another under "Play alert sound" on the Rare Drops tab, offers Default, eight built-in Blizzard sounds, and any sound your media addons such as SharedMedia, BigWigs, or ElvUI provide. Picking a sound plays it so you can hear it, and a sound from a media addon you later remove falls back to Default.
- Loot spec reminder. When you enter a dungeon, a raid, or on Retail a delve while your loot specialization is set to a different spec than the one you are playing, a banner and a chat line tell you. It is on by default and stays quiet unless something is wrong. The minimap tooltip also shows your loot spec, in red when it does not match. (Retail and Mists of Pandaria Classic)
- Hide Blizzard's loot toasts, a new option on the Notifications tab. It stops the loot popups that repeat what the feed already shows, including won rolls and item upgrades. Legendary items, new mounts, pets, and toys, achievements, and quest rewards keep their popups. (Retail)
- Hold your auto-loot key (Shift by default) as you open a merchant to skip the automatic gray sale for that visit. A chat line confirms it, and Sell Grays Now still works if you change your mind.

### Improvements
- Item totals after a loot line now count your warband bank, so ore you keep there is included in the (14).
- Alerts now play on the Master sound channel, so you hear them even with sound effects muted.
- Automatic gray selling pauses while you hold an item on your cursor and picks up once you put it down, instead of skipping that slot for the rest of the run.
- If ElvUI's own Vendor Grays option is also on, the Vendor tab and the skip message now say so, since ElvUI's seller ignores the skip key.

## [2.21.0] - 2026-10-06

### New Features
- The session recap splits your gold by where it came from: Gold looted, Quest rewards, Vendor income, Mailbox, and Trade, plus a Total gold line once more than one of them has paid out. Quest reward gold is counted for the first time and joins your gold per hour. Mailbox and trade gold, such as auction sales or gold sent from an alt, count toward the total but stay out of the hourly rate, so one big payout cannot inflate it.
- Two new Rare Drop Alert triggers. "Alert on item level" goes off when a weapon or armor piece you loot is at least the item level you set, whatever its quality. "Also alert on gear upgrades" goes off when you loot a weapon or armor piece with a higher item level than what you have equipped in that slot, whether or not the upgrade marker is turned on. (Retail)
- Show upgrade track on gear, a new gear marker. Looted weapons and armor show their upgrade track and level, as (Hero 4/6), so you can tell at a glance how far a piece can be upgraded. Tick "Include the group's loot" to tag gear other players loot too. (Retail)

### Improvements
- The Alerts tab is now two tabs. Watch holds the watch list, which now shows more items at once. Rare Drops holds the rare drop alerts, with the gear markers (item level, new appearance, upgrade, tertiary stat, and upgrade track) in their own section below. Your settings carry over unchanged.
- "Gold gained" in the session recap is now "Gold looted", since looted coin is no longer the only gold it shows.

## [2.20.1] - 2026-10-03

### Bug Fixes
- Loot Pro works properly on WoW Forever again. Forever's latest client update changed how the game identifies itself, and Loot Pro began treating it as Classic, so the gear upgrade and tertiary stat tags stopped appearing.
- On WoW Forever, the settings for gear upgrades, tertiary stats, new transmog appearances, and "already owned" tooltips are back in the options window. They disappeared after the same update, which left the new appearance marker and the "already owned" tooltip line running for anyone who had them turned on, with no way to turn them off.

## [2.20.0] - 2026-09-26

### Bug Fixes
- XP lines no longer show a double space after the plus sign. "+  1500 XP" now reads "+ 1500 XP".
- The Lock Windows button now keeps up when you lock or unlock the windows from the minimap button. It could be left describing the opposite of what it would do.
- Vendor income in the session recap is accurate again. Gold from a party loot split that arrived while a merchant window was open was counted twice, once as looted gold and once as vendor income, which inflated your gold per hour. A sale that went through just as you closed the merchant window was also lost, and now counts.
- The notable item alert no longer goes off for a mount, pet, or toy you already own when the game has not loaded that item's details yet. An uncollected one still alerts, a moment later, once its details arrive.
- Toys outside the Miscellaneous item class, such as many older toys listed as consumables, are now recognized as toys. They can set off the notable item alert, and on Retail they show "You already own this toy" on their tooltip.

### New Features
- Frame Scale sliders on the Layout tab, one for the combat readout and one for the loot readout. Each makes its whole readout bigger or smaller, text, icons, and framed rows together, from 50% to 200%. The readout stays where you placed it while it scales, and Sync Combat Layout to Loot copies the scale along with the rest.

## [2.19.0] - 2026-09-17

### New Features
- Loot Pro now runs on WoW Forever. Forever support is a work in progress, so expect some bugs while it settles in. Please report anything that looks off.

## [2.18.0] - 2026-09-13

### New Features
- Color quest items on the Colors tab. Turn it on and your own quest drops are painted in a color you pick instead of their item quality color, so they stand out in a busy feed. Framed rows take the color on the item name and the borders, plain text lines take it on the whole line. It is off by default.
- "Use my class color" paints quest items in your class color instead of the "Quest Items" swatch, for anyone whose color picker does not already offer a class color.
- Quest coloring covers both quest-type items and the ordinary items an active quest asks you to collect, such as the cloth or meat that only matters while you are on the quest. Those are shown even when they fall below your Minimum Loot Quality, since most of them are white or gray and would never reach the feed otherwise. Your loot filters and block list still hide anything they are set to hide.
- A gray quest item keeps its own framed row instead of collapsing into the combined "Junk Items" row, so it still stands out while you are AoE looting.

## [2.17.3] - 2026-09-09

### Improvements
- Updated the supported client versions so the addon is no longer flagged as out of date.

## [2.17.2] - 2026-08-26

### Bug Fixes
- Looting a caged battle pet no longer throws a Lua error. With Framed loot rows and loot icons both turned on, every caged pet drop raised an error and the drop never reached the feed.
- The session recap no longer undercounts currency. Two separate gains of the same currency arriving close together were read as one message delivered twice, so only the first counted toward the session total. This showed up most while looting a pile of mobs in quick succession.
- The running total beside a loot line is accurate again. When your bags updated before the loot message arrived, the total was inflated by the size of the drop, and a party member's pickup was added to your own total instead of being left out of it.
- Reset to Defaults now refreshes everything on screen. The Recap, Alerts, Block, and Vendor tabs kept showing your old settings until you switched tabs and back, and the Lock Windows button could be left describing the opposite of what it would do.
- Reset to Defaults no longer stops the minimap button from remembering where you drag it, and no longer re-shows the What's New popup for a version you had already seen.
- Shirts, tabards, and cosmetic armor no longer show a meaningless item level of 1 on loot lines.
- Repeat drops of the same item during AoE looting are told apart more reliably, so fewer of them go missing from the feed or from a combined row's tally.
- The gear upgrade tag no longer compares a weapon against a held off-hand item, which could tag a plain higher item level weapon as an upgrade over something it cannot actually replace. (Retail)
- The new appearance marker no longer calls an outfit new while your collection is still loading in after login, and it updates once loading finishes. (Retail)
- The Sell Grays progress bar now fills all the way when some items are skipped, and a skipped item no longer stalls the run for a moment.

### Improvements
- Item tooltips do far less work while the cursor rests on them. The loot count, sell price, stack value, and already-owned lines are reused instead of being rebuilt several times a second, and hovering something that cannot stack skips the stack-value work entirely.
- Scanning your bags for grays is much cheaper. Items already known not to be gray are ruled out before the costly check, which you will notice when opening a vendor and when hovering Sell Grays Now.
- Gear drops read their stats once per line instead of up to four times, and the item level and tertiary stat tags are reused between drops.
- The new appearance check now shares one answer across every source of the same look, so repeat drops of gear you have already seen resolve without re-checking. (Retail)
- Less work per loot line all round: icons, row fonts, and matched names are reused rather than rebuilt, and the loot feed stops running timers once it has nothing left to fade.
- Dragging a color on the Colors tab no longer rebuilds the whole test feed on every small movement.
- Your session is no longer written to disk when you log out, since only a /reload can restore it.

## [2.17.0] - 2026-08-08

### Bug Fixes
- Gear tags now appear on framed loot rows. The item level tag, and on Retail the new appearance, upgrade, and tertiary-stat tags, were being worked out for every gear drop and then thrown away before the row was drawn, so with Framed loot rows turned on none of them ever showed. Item level, new appearance, and upgrade have been missing there since 2.14.0, and the tertiary-stat tag since it shipped in 2.15.0. A combined row also picks up a tag now when a later drop resolves one the first drop was too early to know.
- Combined rows show their running tally when loot icons are turned off. The count badge sits on the icon, so with icons hidden the Junk Items row never appeared to change and every gray after the first looked like it had vanished. The tally now shows in the row name instead, alongside the item total rather than in place of it.
- Fewer repeat drops go missing during AoE looting. Two identical loot lines arriving in the same instant could cancel each other out when the feed was not showing item totals, so the second drop was discarded instead of combining into the row.
- Alert on value no longer treats a brand new item as worthless. An item the game client had not cached yet reported no sell price, which read as zero, so the first drop of something valuable never set off the alert. It now tells unknown apart from worthless, and asks the client for the price so the next drop is covered.
- Click through locked rows no longer leaves an item tooltip stuck on screen. With the option turned on and the cursor resting where rows appear, looting popped a tooltip that nothing could close.
- Items that report progress instead of a stack size, such as Companion Experience and Boon of Power, no longer show a meaningless quantity on framed rows.

### Improvements
- Combining a repeat drop no longer re-positions every visible row, trimming wasted work during heavy AoE looting.
- The What's New popup no longer describes Retail-only options to Classic players.

## [2.16.0] - 2026-07-31

### Bug Fixes
- Fixed a Lua error thrown every time you hovered a companion pet item in your bags while "Show already owned on mount, pet, and toy tooltips" was turned on. The already-owned check was reading the pet's name where the pet journal expected its species id, which also stopped the rest of that tooltip from being built. (Retail)

### New Features
- Click through locked rows on the Customization tab. While the readout is locked, clicks pass through framed loot and combat rows to whatever is behind them, instead of the row catching them. Leave it off to keep shift-clicking a row to link its item.

## [2.15.0] - 2026-07-23

### New Features
- Combine repeated drops (on by default) for framed loot rows. Repeats of the same item stack into one row with a rolling count, gray junk collapses into a single Junk Items row, and rapid money pickups merge into one running total, keeping the feed readable during AoE looting.
- Pause and resume the session timer from the Recap tab or with /lp pause, so AFK, mailbox, and loading time no longer drag down your gold-per-hour and items-per-hour. The header shows (paused) while stopped, loot is still counted, and the pause survives a /reload.
- Alert on value box on the Alerts tab. Set a gold amount and the rare-drop alert (flash, sound, and color) also fires when a single drop is worth at least that much, on top of the quality and notable triggers. Set it to 0 to turn it off.
- Mark gear with a tertiary stat on the Alerts tab tags looted weapons and armor that carry a tertiary stat (Leech, Avoidance, Speed, or Indestructible) in the loot feed, naming the stat. (Retail)
- Show "already owned" on mount, pet, and toy tooltips on the Recap tab adds a line to those tooltips when you already have it, so you know it is safe to sell or skip. (Retail)

### Improvements
- The notable-item alert now fires only for mounts, pets, and toys you have not collected yet, instead of every mount, pet, or toy. (Retail)
- The gear-upgrade tag no longer marks a higher item-level piece that has the wrong primary stat for you, such as an Intellect piece for an Agility character. (Retail)
- Option tooltips now appear when you hover the option's text, not only the small checkbox, and more options have explanatory tooltips.

## [2.14.2] - 2026-07-22

### Improvements
- Updated for Classic Era patch 1.15.9.

## [2.14.1] - 2026-07-22

### Improvements
- Updated for Burning Crusade Classic patch 2.5.6.

## [2.14.0] - 2026-07-21

### New Features
- Framed loot and combat feeds. On the Customization tab, turn on "Framed loot rows" and "Framed combat rows" to draw each line as its own bordered row instead of a plain text line. Loot rows show the item icon, name, running count, and category, with the border and name colored by item quality. Combat, skill, and reputation lines get a matching bordered row with the border in that line's color. Everything you already set carries over: font, outline, size, colors, fade timing, "keep busy feeds up longer", and hover-to-pause.
- Shift-click a framed loot row to link the item in chat. It opens a chat box for you if one is not already open. Control-click opens the dressing room, hovering shows the item tooltip, and while the feed is unlocked you can drag any row to move it.
- Masque support for the framed loot icons. With Masque installed, a "Loot Pro" group appears in its settings so you can skin the icons. Without Masque, the icons keep a clean built-in border.

## [2.13.1] - 2026-07-20

### Bug Fixes
- Warband (account-wide) reputation gains and losses appear in the combat feed again. They stopped showing when patch 11.0 changed the wording for account-wide reputation.
- Reputation lines now show even if you have turned off the Reputation category in your chat windows.
- Looting a brand-new item for the first time no longer shows a doubled count (a single drop showed as "(2)").
- Currencies that fire both a loot and a currency message no longer display the line twice.
- Looting a caged battle pet no longer triggers a Lua error that could cut off the loot feed.
- The Discord and link copy popups no longer interfere with other addons' text-entry dialogs.
- The bag tooltip's "Stack of N" sell-price line is no longer clipped.
- The busy-feed and hover-pause checkboxes update immediately after Reset to Defaults.
- Watch-list entries added by pasting a non-item link (such as a caged pet) now match and alert correctly.
- Combat and loot sliders no longer show a blank label when their value sits at the minimum.
- Layout sliders on the Customization tab render at a consistent width.
- Classic: loot icons now show for items not yet seen this session.

### Improvements
- Item lookups use the modern C_Item API path consistently, guarding against future removal of the legacy global functions.

## [2.13.0] - 2026-07-14

### New Features
- **Options window scale** — a slider on the Customization tab resizes the Loot Pro settings window from 75% to 125%, so you can shrink or enlarge it to suit your screen. It changes only this settings window, not the loot feed, combat text, or anything shown in the world.
- **Item level on gear** — loot lines for weapons and armor can now show the item level, as **[485]**. Off by default; turn on "Show item level on gear" on the Alerts tab. It applies to your own drops and the group's.
- **Vendor session totals** — the Vendor tab now shows a running "This Session" tally of the gray items auto-sold and the gold earned, cleared alongside the session recap.

### Bug Fixes
- **What's New popup could overflow** — a long update could spill over the buttons at the bottom of the popup; it now grows to fit its text.
- **Settings tabs could overlap the Reset button** — on the Alerts and Vendor tabs the lower options could collide with "Reset to Defaults"; the window is now taller so each tab fits.
- **Overlapping labels on the Notifications tab** — "Use Coin Icons" no longer runs into the right-hand combat options.
- **Reset to Defaults now asks first** — the button clears every setting, including your watch list and block list, so it now shows a confirmation prompt.
- **Font list could stay on screen** — the font-picker dropdown no longer lingers after you close the settings window.
- **Session recap could survive a crash** — a recap could wrongly carry over after a game crash instead of starting fresh; only a real /reload now keeps the session going.

### Improvements
- **Recap tab tidied** — the Enable Session Recap and tooltip options now stack cleanly at the top of the tab.
- **Lower memory use** — trimmed allocations on the loot path and in the settings window for less garbage collection during play.

## [2.12.0] - 2026-07-01

### New Features
- **Separate loot-quality thresholds for your own vs. other players' loot** — the single minimum-quality setting is now two, one for items you loot and one for items other players loot, on the Notifications tab. Show all of your own drops but only Rare+ from the group, for example. Your existing setting carries over to both.
- **More loot categories to hide** — the "Hide from loot feed" filters now include Gear (weapons and armor), Gems, Enhancements, Miscellaneous, and Glyphs alongside Trade Goods, Consumables, Quest Items, and Recipes.
- **Name block list** — a new Block tab lets you hide items from the loot feed by name or keyword. Type a word or shift-click an item into the box; any looted item whose name contains a listed word is suppressed. Blocked items are still counted in the session recap.

## [2.11.0] - 2026-06-29

### New Features
- **WoW Classic support** — Loot Pro now runs on Classic Era, Burning Crusade Classic, and Mists of Pandaria Classic alongside Retail. The loot feed, combat text, auto-vendor, item tooltips, looted-count totals, item-quality coloring, and currency tracking all work on each version where the game supports them. Transmog "new look" and gear-upgrade markers remain Retail only.

### Bug Fixes
- **First-run welcome popup on Classic** — the "Open Settings" button could overlap the message text when it wrapped to two lines; the button now anchors below the text on every game version.

## [2.10.1] - 2026-06-27

### Bug Fixes
- **Session Recap now resets when you log out** — it decided whether a load was a `/reload` from a game flag that misfires on a normal login on 12.0, so a session could survive logging out, switching characters, and even restarting, and keep counting for days until you used Reset Session. A `/reload` still preserves the current session; logging out, switching characters, or restarting now starts a fresh one.

### Improvements
- New minimap, broker, and AddOns-list icon.

## [2.10.0] - 2026-06-25

### New Features
- **Gear upgrade marker** — when you loot a weapon or armor piece with a higher item level than what you have equipped in that slot (same armor or weapon type), its loot line is tagged with a green **(upgrade)** so you can spot an upgrade at a glance. Off by default; enable it on the Alerts tab. Retail only.
- **Richer Session Recap** — the recap now tracks **vendor income** from everything you sell at a merchant (not just auto-sold grays), **gold and items per hour**, and the **zone** where the session started. All three show on the Recap tab and in `/lp recap`.

### Bug Fixes
- **Vendor sell totals could read low right after login** — the sold-gold total and the gray-value preview relied on item prices that aren't cached until the client has seen an item, so the first vendor visit after logging in could under-report. Prices are now warmed on a cache miss and re-read at sell time, so the totals are accurate.

### Improvements
- **Recap tab scrolls** — a long session (many currencies and notable drops) no longer overflows the window; the body scrolls and the "looted this session" tooltip toggle moved to the right.
- Minor memory and code cleanup across the settings window.

## [2.9.1] - 2026-06-18

### Maintenance
- Code comment cleanup across the add-on — verbose comments trimmed to clean, hand-written one-liners — plus a TOC version bump. No functional or behavioral changes.

## [2.9.0] - 2026-06-13

### New Features
- **About tab** — a new tab in the settings window showing the live version, author, and supported game versions, plus quick links (Discord, CurseForge, GitHub, Report a Bug, and a button to re-show What's New), the user-facing slash commands, sibling add-ons, credits, and the full in-game changelog. Open it directly with `/lp about`. Every link opens a copyable-URL popup, since the game can't launch a web browser.
- **Fast Loot & Speedy AutoLoot** — two looting options on the Customization tab. **Fast Loot** is the game's built-in Auto Loot (one click grabs everything from a corpse). **Speedy AutoLoot** loots every item the instant loot is available, so the loot window never opens — even with Fast Loot off. It loots one slot per tick to avoid the rapid-loot disconnect on big pulls, and holding your auto-loot key (default Shift) opens the window manually. Each option has a mouseover tooltip. Both off by default.

### Bug Fixes
- **Quick Loot wouldn't stay checked** — the old "Enable Quick Loot" toggle wrote to a CVar that doesn't exist (`enableQuickLoot`), so it silently reverted on every reload. It is now **Fast Loot**, bound to the real, persistent `autoLootDefault` CVar, and stays on across reloads and logouts.
- **Hover-pause brought back faded lines** — mousing over a loot or combat feed restored every line still in the frame's buffer, including ones that had faded out minutes earlier. Faded lines are now cleared once a feed goes idle, so a mouse-over only pauses what is still visible. Applies to both the loot and combat readouts.

### Improvements
- **Session Recap survives a UI reload** — your gold, item, currency, and notable-drop tally is now kept across `/reload` instead of being wiped. A real logout (or the Reset Session button) still starts a fresh session. The Reset Session button moved inline beneath Start Test Mode.
- **Customization tab tidied** — the loot toggles (Fast Loot, Speedy AutoLoot) sit together above the minimap-click options, while the fade-behavior toggles and "Warn on currency cap" moved to the right-hand column.

## [2.8.0] - 2026-06-12

### New Features
- **New-appearance marker** — when you loot a weapon or armor piece whose transmog appearance you have not collected from any source yet, its loot line is tagged with a cyan **(new look)** so you never vendor or disenchant a fresh appearance by mistake. Off by default; enable it on the Alerts tab. Retail only (Burning Crusade Classic has no transmog system).
- **Notable-item alerts** — the rare-drop alert can now also fire for **mounts, pets, and toys** even when they are below your quality threshold, so a blue battle pet or an uncommon mount still gets your configured flash, sound, and line coloring. Off by default; enable "Also alert on notable items" on the Alerts tab.
- **Vendor sell price in tooltips** — item tooltips can show the vendor **sell price**, plus the **full stack value** when you hover a stack in your bags. Off by default; enable it on the Vendor tab. Quest items and items with no sell value show nothing.
- **Loot feed polish** — two optional behaviors on the Customization tab: **pause fading** while your cursor is over a readout so a busy feed can be read, and **keep busy feeds up longer** by extending how long lines stay visible during a big pull. Both off by default.

### Bug Fixes
- **Duplicate loot/currency lines** — some events (notably delve coffer keys and the "...manifest upon delve completion" currency) are dispatched twice by the game, producing two identical feed lines. Identical lines shown back-to-back are now collapsed to one. The check is count-aware, so legitimately looting another of the same item (a different running count) still shows normally.

### Notes
- Every new option above is off by default and built to add no ongoing memory churn; idle memory use is unchanged.

## [2.7.0] - 2026-06-06

### New Features
- **Auto-sell gray items** — a new Vendor tab can automatically sell all your poor-quality (gray) junk whenever you open a merchant. Choose the sell speed, show an optional on-screen progress bar, and optionally print each item sold to chat. A "Sell Grays Now" button also sells on demand. The feature is **off by default**, so nothing changes unless you turn it on. Quest items and items with no sell value are never sold, and each bag slot is re-checked the instant before it sells, so an item that moved into a slot mid-sweep is never sold by mistake.

### Improvements
- **Lower memory use in the settings window** — the options widgets (sliders, color pickers, the font dropdown) now reuse shared backdrop definitions and avoid rebuilding strings and closures on every interaction, trimming allocations while you adjust settings.

## [2.6.0] - 2026-06-01

### New Features
- **Join our Discord!** — Loot Pro now has a community Discord for help, feedback, suggestions, and update news. A "Join our Discord!" link sits in the top-left of the settings window, and in the What's New popup. Since the game can't open a web browser, clicking it pops a pre-selected invite link you can copy with Ctrl+C. Come say hi!

### Improvements
- **Lower memory use while looting** — the watched-item check no longer builds a throwaway lowercased copy of each looted item's name when your watchlist is made of item IDs (the common case), trimming allocations on a hot path that runs on every self-loot.
- **Lower memory use in Session Recap** — the rarity breakdown now reuses internal scratch tables instead of rebuilding them every time the recap is printed or the Recap tab refreshes.

## [2.5.2] - 2026-05-30

### Bug Fixes
- **"Secret string value" errors during dungeons, raids, and rated PvP** — under the Midnight (12.0) client, the game now hands chat text (loot, XP, currency, money, reputation, skill, honor) to addons as a protected "secret" value while a Mythic+ key, a boss encounter, or a PvP match is in progress, and addons are not permitted to read it. Loot Pro kept trying to parse that text, which produced a stream of Lua errors during encounters. The message is now detected and safely skipped while an encounter is active, so the errors are gone. Loot and combat notifications pause during an active encounter (the text is unreadable to addons by design) and resume automatically the moment it ends.

## [2.5.1] - 2026-05-23

### Bug Fixes
- **Rare-drop alert misfiring on scaled items** — item quality was read from the base item ID, which ignores the bonus IDs that set a specific drop's quality. A bonus-downscaled item (for example, a green drop of an epic-base item) was treated as its base quality, so it could wrongly trigger the rare-drop flash and sound and show up mis-colored. Quality is now read from the looted item link's own color, which reflects the actual drop and needs no item cache. This corrects the rare-drop alert, the rare-line coloring, the recap rarity breakdown, and the minimum-quality filter all at once.

### Improvements
- **AddOns options entry** — Loot Pro now appears in the game's Options > AddOns list with a button that opens the full settings window. The window remains reachable via `/lp` and the minimap button as well.

## [2.5.0] - 2026-05-23

A loot-awareness update. Every new alert is off by default; turn on what you want in settings. A one-time "What's New" popup summarizes these for existing users.

### New Features
- **Session Recap** — a new Recap tab (and `/lp recap`) tracks gold, items by rarity, currencies earned, and notable epic-or-better drops for the current play session. Off by default. Lives entirely in memory and resets on each login or `/reload`, so it adds no SavedVariables footprint.
- **Watched-item alerts (Alerts tab)** — track specific items by name, item ID, or shift-clicked link, and get a center-screen toast plus a sound when you loot one. Off by default.
- **Rare Drop Alerts** — optionally color a looted line by its quality, flash the loot frame, and play a sound when an item meets a quality threshold (default Legendary). All off by default; configured on the Alerts tab.
- **Tooltip loot counts** — item tooltips show how many of that item you have looted this session (requires Session Recap enabled).
- **Loot feed filters** — hide Trade Goods, Consumables, Quest Items, or Recipes from the readout (Notifications tab). The recap still tallies hidden items.
- **Currency cap warnings** — a currency line is tagged when it reaches its maximum or weekly cap.
- **Configurable minimap clicks** — assign left, right, and middle click to Open Settings, Print Recap, Toggle Window Lock, or Nothing (Custom tab).
- **What's New popup** — a one-time summary of new features, shown once to upgrading users.

### Improvements
- **Locale-aware money parsing** — looted gold/silver/copper is now derived from the client's localized currency format strings, so money tallies and coin icons work on non-English clients.

## [2.4.5] - 2026-05-13

### New Features
- **Font dropdown picker** — Combat Font and Loot Font in the Custom tab are now scrollable dropdown menus. Each row renders its label in the font it would select, so the choice can be previewed before committing.

### Improvements
- **LibSharedMedia-3.0 bundled internally** — the library now ships inside the addon, so users no longer need a separate SharedMedia addon to pick fonts. The TOC's `OptionalDeps` reference to LSM has been removed accordingly.

## [2.4.4] - 2026-05-08

### Improvements
- **Multi-version interface support** — `LootPro.toc` now declares `Interface: 120001, 120005, 120007` so the addon loads cleanly across all current retail patch builds without an out-of-date warning.

## [2.4.3] - 2026-05-04

### Added
- **Quick Loot toggle** — new option in the Custom tab lets users enable or disable Quick Loot.

## [2.4.2] - 2026-05-03

### Improvements
- Added `## IconTexture` directive to both TOC files so the LootPro icon now
  appears in the in-game Addon list instead of the default question mark.

## [2.4.1] - 2026-04-30

### Improvements
- **Memory & efficiency cleanup** — full 8-phase internal audit applied:
  - Pre-localized all hot Blizzard API and Lua built-in globals (`_tonumber`,
    `_match`, `_gsub`, `_find`, `_format`, `_GetTime`, `_After`, etc.) to
    module-level locals to avoid repeated global table lookups in per-event
    paths (L-4).
  - Added a 60-second periodic sweeper (`_SweepDedup`) that removes expired
    entries from `recentLoot` and `recentCurrency`, eliminating multi-hour
    5–25 KB table drift (H-1).
  - Hoisted `PostCurrency`, `ShowLoot`, `PostDeferredLoot`, and `CountSuffix`
    to named module-level functions with a 16-slot rotating param pool,
    eliminating ~5–8 closure allocations per AoE loot event (H-2).
  - Merged the four trailing `gsub` passes in `CleanMessage` into three
    (combined trailing-count + trailing-dot strip), reducing per-event string
    allocations under AoE loot (M-1).
  - Deduplicated `LOOT_PREFIX_PATS` at build time so enUS clients do not run
    identical patterns twice on every `CleanMessage` call (M-2).
  - Released the `evts` registration table immediately after use (M-3a).
  - Hoisted the `UpdateAllVisuals` per-call config buffer to module scope for
    table reuse instead of per-call allocation (L-3).
  - Added a hard ceiling of 50 entries on the `_badFonts` cache (L-2).
  - Merged `itemID` capture and `tonumber` into a single expression (L-1).

## [2.4.0] - 2026-04-30

### New Features
- **Display Party Loot toggle** — new checkbox on the Notifications tab
  (between *Enable Clean Mode* and *Display Experience*) lets you
  suppress group members' loot lines while keeping your own. Detection
  uses the existing self-loot prefix patterns (`LOOT_ITEM_SELF`,
  `LOOT_ITEM_PUSHED_SELF`, plus English fallbacks), so any
  `CHAT_MSG_LOOT` line that doesn't start with a self-loot prefix is
  treated as party loot. Default: enabled (unchanged behavior).

### Improvements
- **New minimap icon** — replaced the generic purple-tinted bag icon
  with a custom Loot Pro chest artwork (`Media/LootProIcon.tga`).
  Removed the `iconR/G/B` color tint so the artwork displays in its
  true colors.

## [2.3.1] - 2026-04-30

### Fixed
- **Currency-vs-currency double display** — some delve / system payloads
  (e.g. *"Grand Sanctified Spoils Will Manifest Upon Delve Completion"*)
  fire `CHAT_MSG_CURRENCY` twice for the same message in the same frame,
  producing two stacked cyan lines. The 2.2.8 dedup only handled
  loot↔currency pairs, so currency↔currency duplicates slipped through.
  Added a `recentCurrency` cache (0.5 s window) checked synchronously at
  the start of the `CHAT_MSG_CURRENCY` branch — before the display timer
  is scheduled — so the second event is dropped immediately. Falls back
  to the raw message text as the dedup key when no `|h[Name]|h`
  hyperlink is present (system-style payloads).

## [2.3.0] - 2026-04-28

### New Features
- **Settings UI restyled** to match the Everything Delves visual style.
  Flat near-black background (`#0D0D0D`) with a thin 1px red border
  (`#6D0501`), red 25 pt `OUTLINE` title, custom flat "X" close button,
  and a flat tab row with red active / dark-grey inactive states plus a
  thin red accent divider. All action buttons (Lock/Unlock, Test Mode,
  Sync, Reset, Open Settings) are now flat red with gold (`#EBB706`)
  text and a lighter-red hover state.
- **Escape closes the settings window** — `LootProGUI` is registered
  with `UISpecialFrames`.
- **Version label** moved to the top-right corner, immediately left of
  the close button (ED parity).

### Improvements
- **Tabs auto-size** to fit their labels, allowing the longer
  "Notifications" name in place of the previous "Notifs".
- **Notifications tab rebalanced**: 7 left / 8 right + the centered
  Minimum Loot Quality cycler. "Display Experience" lives on the left
  under the Clean Mode description; "Show Combat Follower XP" lives on
  the right under "Display Combat END". Both columns shifted right so
  the block is centered horizontally in the page.
- **Welcome popup** now uses the same flat shell, custom close button,
  red title, and styled "Open Settings" button.

## [2.2.8] - 2026-04-26

### Fixed
- **Vendor-purchase double display** — items purchased from vendors
  (e.g. Restored Coffer Key) fired both `CHAT_MSG_LOOT` and
  `CHAT_MSG_CURRENCY`, causing the item to appear twice: once in loot
  color and once in currency color. Added deduplication logic: the
  currency event is deferred by 0.25 s, and if a matching loot event
  arrived during that window the currency line is suppressed. The loot
  version (rarity color + icon) is always the one displayed. Applies
  broadly to any item that triggers both events.
- **Embedded texture tags stripped from loot messages** — `CleanMessage`
  now strips `|T...|t` texture sequences from `CHAT_MSG_LOOT` /
  `CHAT_MSG_CURRENCY` payloads, ensuring `GetIconString` remains the
  single source of truth for item icons regardless of what the client
  embeds in the raw chat string.

## [2.2.7] - 2026-04-25

### Fixed
- **`CHAT_MSG_COMBAT_FACTION_CHANGE` taint — definitive fix.** The
  previous fallback to `arg1` (even through `tostring` / `string.format`
  laundering) was still broken because Blizzard's secure delve/reputation
  code taints the entire `OnEvent` execution *frame*, not just the value.
  The fallback has been removed entirely. The handler is now
  **filter-only**: it reads exclusively from the `ChatFrame_AddMessageEventFilter`
  cache and returns immediately if that cache is empty — `arg1` is never
  touched for this event.
- **`/lp test` Rep Gain / Rep Loss** — the regression harness now seeds
  `cleanChatMsg["CHAT_MSG_COMBAT_FACTION_CHANGE"]` directly before
  firing each synthetic faction event, mirroring what the real
  ChatFrame filter pipeline would do in-game.

## [2.2.6] - 2026-04-25

### Fixed
- **Bag count shows pre-loot total** — `GetItemCount()` frequently
  returns the bag count *before* the loot is registered because
  `CHAT_MSG_LOOT` fires ahead of the bag-update. The displayed count now
  adds the looted quantity to the `GetItemCount()` result, giving the
  correct post-loot total (e.g. `+2 Digested Human Hand (3)` instead of
  `(1)`).
- **Rep Gain / Rep Loss `/lp test` false FAILs** — the combat frame's
  `maxLines = 4` cap caused `GetNumMessages()` to return the same value
  before and after `AddMessage()` once 4 messages were already in the
  buffer. The regression harness now clears the target frame before each
  test case so the message-count delta is always reliable.
- **Cache cross-contamination on `CHAT_MSG_COMBAT_FACTION_CHANGE`** —
  Blizzard's delve/companion code paths can fire a faction event whose
  payload is unrelated companion-XP text (e.g. `"Valeera Sanguinar has
  gained 1103 experience."`), poisoning the `ChatFrame_AddMessageEventFilter`
  cache. The handler now validates the cached value against the faction
  patterns before trusting it; non-matching values fall back to `arg1`
  (laundered through `string.format`), eliminating the cross-contamination
  and restoring rep-gain/loss display in delves.

## [2.2.5] - 2026-04-23

### Fixed
- **Taint crash on `CHAT_MSG_COMBAT_FACTION_CHANGE` — final fix.** Three
  previous attempts (`tostring()`, `string.format("%s", ...)`,
  `C_Timer.After(0, ...)` re-dispatch) all failed because every launder
  step ran inside the tainted execution frame — the cleaned value was
  re-poisoned the moment the closure captured it. Blizzard's secure
  delve/faction paths taint the frame itself, not just `arg1`.
- Chat messages are now captured via
  `ChatFrame_AddMessageEventFilter` callbacks, which execute in an
  untainted Blizzard frame before `OnEvent` fires. The filter stashes the
  message text in a module-local table keyed by event name; the event
  handler reads from that table and never touches `arg1`. Applied to all
  eight `CHAT_MSG_*` events the addon listens to (`LOOT`, `CURRENCY`,
  `MONEY`, `SKILL`, `SYSTEM`, `COMBAT_FACTION_CHANGE`, `COMBAT_XP_GAIN`,
  `COMBAT_HONOR_GAIN`).
- `C_Timer.After(0, ...)` re-dispatch wrapper removed — no longer needed
  and was itself part of the broken chain.

## [2.2.4] - 2026-04-22

### Added
- **Currency display overhaul** — currencies (Undercoin, Champion Dawncrest,
  Coffer Key Shards, etc.) now match the loot-line format: `+<amt> [icon]
  <Name> (<total>)`. Amount earned, inline icon, and running total are all
  pulled from `C_CurrencyInfo`. If the currency has no icon, falls back to
  `+<amt> <Name> (<total>)`.
- **No-count item list** — items that are instant-use or XP rewards are
  detected by name and rendered as `[icon] <Name>` with no `+N` prefix and
  no `(count)` suffix. Currently: Companion XP, Companion Experience,
  Boon of Power. Adding more is a one-line change.

### Fixed
- **Companion XP** no longer displays `+1 Companion XP` — now shows as
  `[icon] Companion XP` (notification only; actual XP amounts remain in
  the combat/system window).
- **Boon of Power** no longer displays `+1 Boon of Power` — now shows as
  `[icon] Boon of Power`.
- **Taint break hardened** — `string.format("%s", tostring(arg1 or ""))`
  replaces the previous `tostring(arg1)` call. Routes the laundering
  through Lua's C-side string formatter, producing a fresh string object
  that survives both value-taint and execution-frame-taint from Blizzard's
  secure system.

## [2.2.3] - 2026-04-21

### Fixed
- **Loot count display** no longer shows `(0)` for instant-use items, currencies,
  or non-stacking items that never occupy bag space (e.g. Boon of Power, Chunk
  of Companion Experience, Voidlight Marl). If `GetItemCount()` returns 0 after
  looting, the parenthetical count is omitted entirely rather than displaying a
  misleading zero.
- Items whose bag count hasn't updated yet when the loot message fires (race
  condition between `CHAT_MSG_LOOT` and the bag-update event) also benefit from
  the same rule — a stale 0 is suppressed instead of shown.

## [2.2.2] - 2026-04-21

### Changed
- **Interface TOC updated to `120005`** for WoW patch 12.0.5.

## [2.2.1] - 2026-04-20

### Fixed
- **Lua taint crash on `CHAT_MSG_COMBAT_FACTION_CHANGE`** — "attempt to
  index local 'arg1' (a secret string value tainted by 'LootPro')" when
  reputation events originated from a secure code path. The event handler
  now copies `arg1` through `tostring()` into an untainted local (`msg`)
  before any pattern matching, breaking taint propagation.
- Same taint-break applied defensively to every other `CHAT_MSG_*` branch
  in the handler (`XP`, `SKILL`, `HONOR`, `SYSTEM`, `MONEY`, `CURRENCY`,
  `LOOT`) so the bug can't recur on a different event.

## [2.2.0] - 2026-04-20

### Added
- **Minimum Loot Quality selector** on the Notifications tab — previously
  required hand-editing SavedVariables.
- **`/lp test`** regression harness — synthesizes chat events for all 12
  code paths (money, currency, loot, combat start/end, XP, follower XP,
  delver XP, skill, honor, rep gain, rep loss) and logs pass/fail per
  category. Uses verified real in-game references (Hearthstone itemID 6948,
  Silvermoon Court, Bloodsail Buccaneers).
- **`/lp help`** subcommand listing available commands.
- Locale-agnostic pattern matching via Blizzard globals
  (`FACTION_STANDING_INCREASED`, `LOOT_ITEM_SELF`, `CURRENCY_GAINED`, etc.) —
  faction, loot, and currency filters now work on non-English clients.
- `relativePoint` saved-variable field so readout frames round-trip their
  exact drag position.
- Font-load failure reporting — previously silently swallowed by `pcall`.

### Changed

#### Performance
- `UpdateAllVisuals` is now idempotent — each expensive op (`SetBackdrop`,
  `SetMaxLines`, `SetFont`, `SetPoint`, `SetSize`) is guarded by a cache
  key and only re-applied when its inputs change. Eliminates visible
  message-buffer clearing during slider drags (**H1**).
- SharedMedia font list cached at module scope and invalidated via LSM
  callback, instead of rebuilt and sorted on every widget refresh (**H2**).
- `C_Timer.After` is skipped on retail when the looted item is already in
  the client cache, preventing closure/timer storms during AoE loot (**M5**).
- Follower-XP detection gated behind `CHAT_MSG_COMBAT_XP_GAIN` (previously
  ran `:find("experience")` on every chat/money/faction/currency event)
  (**L2**).

#### Reliability
- `ADDON_LOADED` is unregistered after self-match, so we stop receiving
  every other addon's load event for the session (**H3**).
- `PLAYER_LOGIN` now defensively calls `InitSettings()` if saved variables
  didn't initialize through the normal `ADDON_LOADED` path (**M1**).
- Font-load failures now surface via a rate-limited warning (one print per
  bad path) with automatic fallback to the default font, instead of being
  silently swallowed (**M4**).
- Drag-stop now saves both self-anchor and relative-anchor points so
  positions round-trip exactly across reloads (**M3**).

#### UX Polish
- **Welcome popup persistence hardened** — clicking "Open Settings"
  implicitly sets the "Don't show again" preference, `HookScript` replaces
  `SetScript` for OnShow so templates can't clobber it, and OnHide
  back-writes the checkbox state as a safety net (**M6**).
- Added `minQuality` UI control on the Notifications tab (**H4**).

#### Internationalization
- Faction, loot-prefix, and currency pattern matching now derive from
  Blizzard localized global strings. Addon filters work on non-enUS
  clients (**M2**).

#### Maintainability
- `/lp` slash command registered at file-load time so it's usable during
  loading screens, not only after `PLAYER_LOGIN` (**L7**).
- `InitSettings` now prunes saved-variable keys that no longer exist in
  the defaults schema, preventing bloat across versions (**L3**).
- Removed unused local `cD` from `PostTestMessages` (**L1**).
- Introduced `addon._SafeSetFont` helper shared between Core and Widgets.

### Fixed
- Test-mode and color-preview data now reference real in-game entities:
  Hearthstone (itemID 6948) replaces the non-existent "Earthen Shard";
  rep-gain preview uses Silvermoon Court (Midnight faction) instead of
  the unverified "The Midnight Council".
- Duplicate `[1.2.0]` changelog block removed (was identical to `[2.0.0]`)
  (**L5**).

## [2.1.0] - 2026-04-17

### Added
- Active tab highlighting in config UI — the current tab is now visually distinct

### Changed
- Closing the config UI now automatically deactivates Unlock Windows and
  Test Mode if either is active

### Fixed
- Reset to Defaults button now visible on all tab panels

### Removed
- Brann Bronzebeard Companion XP line removed from Test Mode preview messages

## [2.0.0] - 2026-04-15

### Added
- **Burning Crusade Classic Anniversary (2.5.5) support** via separate `LootPro_BCC.toc`
- `IS_RETAIL` and `IS_BCC` flags on the addon namespace for client-aware code paths
- BCC-compatible UI frame builder (`CreateVersionedMainFrame`) for clients without modern frame templates

### Fixed
- Loot quality filter no longer silently drops freshly-looted items whose quality isn't cached yet (fail-open behavior)
- BCC: `SetBackdrop` no longer errors on the main settings frame (added `BackdropTemplate` mixin)
- BCC: Welcome text now centers correctly within its bounding box

## [1.1.6] - 2026-04-14

### Fixed
- In-game version string now correctly displays the current version (was stuck at 1.1.3 in the GUI title and minimap tooltip).

## [1.1.5] - 2026-04-13

### Changed
- Migrated minimap button to **LibDBIcon-1.0** for better stability and compatibility with other addons.

### Added
- **LibDataBroker-1.1** launcher object — Loot Pro now appears automatically in DataBroker display addons (Titan Panel, ChocolateBar, ElvUI minimap bar, etc.).

### Embedded Libraries
- LibStub
- CallbackHandler-1.0
- LibDataBroker-1.1
- LibDBIcon-1.0

### Notes
- Existing minimap icon position and visibility settings carry over automatically — no reconfiguration needed.

## [1.1.4] - 2026-04-10

### Fixed
- **Reputation loss messages** now display correctly with proper formatting (e.g., `- 62 Rep: Gadgetzan`). The previous patterns matched legacy "You gain/lost X reputation" wording and never fired on modern WoW's "Reputation with X increased/decreased by Y." messages.
- **Loot count display** is now accurate. The `(N)` total in parentheses previously showed the pre-loot count due to a timing race with bag updates; it now uses a one-frame deferred lookup and reflects the true post-loot total.
- **TOC Interface version** updated to `120001` for WoW 12.0.1 (Midnight). Removed stale `110005` (War Within) and `120000` (Midnight pre-patch) entries.

### Changed
- **Slider labels in Layout tab** cleaned up. Removed the redundant yellow header above each slider; the value-bearing label is now yellow, normal-sized, and remains centered above the bar.

## [1.1.3] - 2026-04-10

### Changed
- Removed dead `pcall` safety check in event handler (no functional impact — the guard always succeeded).
- Removed Classic Era (`20504`) from supported interface versions until properly tested. Retail and TWW support unchanged.

No user-facing changes.
