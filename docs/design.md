# Design

Buffulator's own rules and choices, each with the evidence behind it. What the game does for any addon is in the toolkit's [docs](https://github.com/seriouslysean/JigBoltgripToolkit/tree/main/docs).

- Seen: in game on 1.60.1, with device, date and build where recorded.
- Source: read in [Blizzard's UI source](https://github.com/Gethe/wow-ui-source/tree/forever) at d9c22e3, build 71139, or in game data.
- Not seen: open until checked in game.

## Who needs a buff

- Offer each buff to anyone missing it whom it can land on: a rank lands on a player at most 10 levels below the level it is learned at ([warcraft.wiki.gg, World buff](https://warcraft.wiki.gg/wiki/World_buff)). Mark of the Wild's ranks are learned at 1, 10, 20, 30, 40, 50, 60 (build 71139), so a level 29 druid's rank 3 needs a target of level 10 or more (seen).
- Read each rank's learned level with `C_Spell.GetSpellLevelLearned`; ship only the rank spell IDs (`Data/Seed.lua`, [dev.md](dev.md), "Seeding").
- Skip a player wearing the group buff that covers the single one (Gift of the Wild, Arcane Brilliance, the Prayers, the Greater Blessings).
- Order in four passes, then by tier in each (`BandOf` and `TierOf`, `Buffs.lua`).
  1. A buff the player has none of.
  2. A short buff the player has none of, in the same tier order.
  3. A weaker rank or a buff about to run out.
  4. A long buff with the chosen percent of its time left or less, with Top Off Buffs on.
- Keep your target and a stranger who buffed you in pass 1 for any buff you can give, a short one or a stronger rank.
- Order the tiers your target first, then the closest to you. Tiers 2, 3 and 5 are for a buff the player has none of.
  1. Your target, in your group or not, for any buff you can give. You as your own target stay in tier 2. With a player targeted who needed a buff, a press went to you first (Steam Deck, 2026-12-23, 4c7fbcc).
  2. You.
  3. Your party or raid, whoever of them buffed you first.
  4. A stranger who buffed you, for any buff you can give.
  5. Other strangers.
  6. A weaker rank or a buff about to run out on you or your group.
  7. A weaker rank on a stranger.
- Top Off Buffs is off by default. With it on, a long buff is offered again once its time left is at the percent chosen under it, 50% by default (10%, 30%, 50%, 70% or 90%, as a choice has at most five stops), in pass 4: after every need above, including for your target and a player who buffed you. Among top-offs, you first, then your group, then strangers (`TOPOFF_YOU`, `TOPOFF_GROUP`, `TOPOFF_STRANGER`). A short buff, a group version, and a buff whose time the client hides are never topped off. The 2-minute rebuff (5 in a run) keeps its place in pass 3. A refresh is asked for when a buff reaches that percent (`WatchWindow`), so a top-off comes on with no other event. The count on the line leaves top-offs out while a real need is on it, and counts other top-offs when a top-off is. A top-off on the line gives way at once to a player who needs a buff more, with no second's wait, and to one whose failed cast is due another try. Seen on Steam Deck, 2026-12-29, build 71619: five top-offs of the player's own hour-long Blessing of Might at half, each pressed and followed by a full hour. Not seen in game: a top-off of another player.
- Count a buff as short when it lasts less than the longest buff here (`SHORT`, `Data/Seed.lua`). Build 71139 gives 10 minutes for Thorns and Shadow Protection and 60 for the rest. A short buff lapses between pulls. Ranked with the long ones, a press went to your own short buff while a stranger walked past unbuffed (play report, 2026-12-16).
- Known gap: at a busy spot outside an instance, a group member's short buff waits while strangers missing a long one keep coming. Cast it by hand. Reopen on a play report of it.
- Keep the player on the line ahead of others in their tier while they need the same buff for the same reason. A closer tier or a failed cast moves it on. With no tiers, an upgrade held the line for 4 and 5 seconds while a player with none ran past (Steam Deck, 2026-12-13, 6b21b30). The order tokens are read in changes at each refresh in a crowd (plates come and go, the mouseover moves, each press changes your target): the line moved between players at a press 59 times in 112 with no cast landing and nobody held back (Steam Deck, Stormwind, 2026-12-09, 0d47a9a).
- Keep the player on the line for a second after a stranger who would go first comes in reach. They take over once in reach for that second, or at once when the player on the line has the buff or leaves reach. A target or a group member who would go first takes over at once. A fight starts every player's second over. A player seen only by mouseover may leave reach and return unseen, and take over sooner. At the edge of range a stranger came and went: a nameplate player took the line from someone 45 times, 21 of them for a second or less (Mac, 2026-12-23, build 5719fc8). A press in that second buffs the player shown. Not seen: how many are left with this in place.
- Among players in one tier, take whoever has been in reach longest once the line is free. Start a player over who leaves reach or whose cast failed. In a simulated crowd, with a stranger every 0.5 seconds and a press every 1.5 seconds, a newest first rule reached 34% of the strangers who stood still, against all of them for longest first; it also reached more of those running past, 32% against 4%.
- Put a stranger who is away (`UnitIsAFK`) behind the others in tier 5. The game hides it in a dungeon or raid (`UnitDocumentation.lua`); count them as here then. Not seen: whether `PLAYER_FLAGS_CHANGED` comes for a nameplate's player; without it their place changes at the next scan.
- Once the line is free, take a stranger on the move (`GetUnitSpeed` above 0) before one standing still, who is easier to reach later; among each, whoever has been in reach longest. Keep the player on the line when they stop or another starts to move. The game gave the speed of every friendly stranger in 22 of 22 scans that saw one (Steam Deck, open world, up to 2 strangers, 2026-12-13, 7baf16c). Count a hidden speed as standing. Not seen: a city crowd, a dungeon.
- When your target is passed over, the working log says why once per target and reason (`target passed over ... reason=`): `out_of_range` is too far, `no_range_answer` is the game giving no range answer, `secret_identity` is a player whose GUID and name are both hidden, `level_unknown` is a level the game has not given yet, `secret_name` is a name hidden or not loaded yet, `not_allowed` is a buff they lack that an option or rule keeps from them (Thorns for a stranger, either druid buff for a druid), and `has_buffs` is every buff they may have from you worn. Target a player who is not offered to ask.
- A press whose cast fails or casts nothing sends that player behind everyone who can take a buff; when only they are left, they come back after 5, 10, 20, 40, then 60 seconds. A test build's and a beta's log show `held back ... reason=failed` or `reason=no_cast`.
  - Hold nobody back for a press during the global cooldown, or without the mana (`C_Spell.IsSpellUsable`): two players went to the back for it (Steam Deck, 2026-12-14, 8f57b07).
  - 327 of 327 casts that landed reported back within about a second, 173 of them on strangers, so `UNIT_SPELLCAST_SENT` names a stranger as the macro does (Steam Deck, working logs, 2026-12-10 to 2026-12-24).
- Arcane Intellect and Divine Spirit go to players with mana before warriors and rogues, within your group and within strangers; an option turns those two off for warriors and rogues.
- A buff whose every effect is a damage shield (`SHIELDS`, `Data/Seed.lua`) adds threat and helps only whoever is hit, so it goes only to you and your group's tanks: a member whose role is TANK (`UnitGroupRolesAssigned`), or who wears a tank's form or stance (Defensive Stance 71, Bear Form 5487, Dire Bear Form 9634, Righteous Fury 25780 and 407627: the spells players are taught under those names, SpellName and SkillLineAbility, build 71139). Targeting a player gives them no damage shield. A role is set only through the group finder (`Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua`), so most parties have none. A shield or a spec would need an inspect per player, which the server drops when flooded (`Blizzard_InspectUI/Camelot/Blizzard_InspectUI.lua`), and the inspect frame has no talents. Not seen: whether another player's form or stance reads as an aura.
- Offer no Mark of the Wild or Thorns to another druid, who casts their own. A paladin still gets a blessing they lack: their own blessing is one of the three, and another paladin's is a different one.
- Buffing a PvP-flagged stranger flags you: allowed by default, said once in chat the first time, with an option to skip them. Turning that option off is the player's answer, and the line is then never said. Pressing Defaults is not.
- Ask `C_Secrets.ShouldAurasBeSecret()` before reading anyone's buffs, and keep no answer while it is true. `GetUnitAuras` then raises an error. The game can hide buffs outside a fight in a dungeon: 4 errors in The Drowned City, two as a fight started and two in the refresh after a death (Steam Deck, 2026-12-27, 135fea7). Your buffs were hidden as a fight started in 22 of 2,128 fights (Steam Deck, 2026-12-11 to 2026-12-27).
- Read every aura and unit field through the toolkit's `Readable` before use. In a fight `UNIT_AURA`'s update info has secret fields; a boolean test on `isFullUpdate` raised a Lua error (Steam Deck, 2026-11-26, build 1126.1655). Lua stand-ins cannot make a boolean test fail, so no offline spec guards it.

### Players outside your group

- See them through friendly nameplates, your target and your mouseover; chat says once when Always Show Nameplates or Friendly Player Nameplates is off. Not seen: how far away a nameplate shows their buffs.
- Offer a player who buffed you by name even with no unit to read, as when they stand behind you with no nameplate (Steam Deck, 2026-12-09, 0d47a9a), for 30 seconds (a guess).
  - Name them as the scan last read them, or as their GUID gives (`GetPlayerInfoByGUID`, `PlayerScriptDocumentation.lua`, joined as `NameUtil.GetFullNameWithoutRealm` does); rank by the level it gives, or with none, the least level their own buff lands on. A failed cast holds them back until its retry, as for anyone.
  - Warn of their PvP flag as the scan last read it. Say nothing of a flag never read.
  - Their buffs, range and PvP flag cannot be read: offer no buff the scan last saw on them or that you gave them, and none while flagged players are skipped. Each counts until it runs out, or until a scan reads it gone. One you gave whose end no scan has read counts for an hour. The scan keeps what it saw only for a player who had already buffed you, so one who buffs you for the first time from behind can be offered a buff they wear. Not seen in game.
  - 26 offers by name, and 6 casts landed after a press on one (Steam Deck, working logs, 2026-12-11 to 2026-12-20).
  - Not seen: whether `GetPlayerInfoByGUID` gives a stranger's level and surname.
- Offer nobody while you are dead or a ghost.
- No event says when a player walks into or out of your spell's range: a stranger has none, and a group member's `UNIT_IN_RANGE_UPDATE` follows `UnitInRange`, not a spell's range (`UnitDocumentation.lua`). While a player in view needs a buff, check their range alone every `TOOLTIP_UPDATE_TIME` (0.2 s) and scan again once one comes into reach or leaves it, as Blizzard checks a quest item's range only while it is shown (`Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerShared.lua`). Check nothing with none left, in a fight, or for the mouseover. A player the game gives no range answer is not watched, as a group member far away would keep the watch running all session. They are offered at the next scan.

### Scan cost

- Keep who each token names (name, class, level, group, PvP flag) with their buffs as last read, and read both again only on a `UNIT_AURA`, `UNIT_FACTION`, `UNIT_LEVEL`, `UNIT_NAME_UPDATE` or `PLAYER_FLAGS_CHANGED` for that token, a plate, target or roster change, or the token naming another player, as Blizzard's raid frames read a unit's auras only once marked dirty (`Blizzard_UnitFrame/Shared/CompactUnitFrame.lua`, `CompactUnitFrame_CheckNeedsUpdate`). Reading every player's buffs on every scan took 4.0 ms a scan on average over 67 scans, up to 24.3 ms, with frames of 5 to 8 ms as plates came and went (Steam Deck, 2026-12-08, test builds 35bf2b0 and 594bd1e).
- Scan only for a change on a player you can buff: a mob's aura or plate starts none.
- Read no name for a mob whose GUID reads.
- Keep nothing incomplete: a hidden GUID, a class or level not known yet, or a name not loaded is read again at the next scan. So is a group token that names no friend, as no event says a member came back into view.
- Ask whether a player is dead, offline, away or in range at every scan, and only for one who needs a buff. No event says the first two for every token.
- Ask it again of a player the last scan asked when their `UNIT_AURA` names no buff the scan reads, and scan when the answer changed. Not seen: whether a `UNIT_AURA` comes as a player with no buffs dies or comes back.
- Read a player's buffs in one call (`C_UnitAuras.GetUnitAuras`), as Blizzard's nameplates do (`Blizzard_NamePlates/Blizzard_NamePlateAuras.lua`). Not seen: whether it is faster in game than one call a buff.
- Scan for a `UNIT_AURA` only when it adds, changes or removes a buff the scan reads, or hides any of that (`Blizzard_UnitFrame/Shared/PartyMemberFrame.lua` reads the same lists).
- Scan for no `UNIT_AURA` on a second token of a player, as a group member's nameplate, the mouseover over a nameplate's player, or a party token in a raid. The token the scan reads them under has its own.
- Scan for no mouseover player the last scan read under another token, unless something of theirs had not loaded, or they need a buff and could not take it then or cannot now.
- Ask again whether you can buff a player on `UNIT_FLAGS` or `UNIT_FACTION`, theirs or yours, as Blizzard does (`Blizzard_AuraContainer/Blizzard_AuraContainerUtil.lua`). Scan only when the answer changed.
- Take the two forbidden nameplate events as the ordinary ones. Such a plate uses the same tokens (`Blizzard_NamePlates/Blizzard_NamePlates.lua`).
- Draw the line again only when it was hidden, or its buff icon, return arrow, name, color or place changed. Set the count alone when only it changed.
- The scan took 0.7 ms on average and 3.0 ms at most over 1069 scans with up to 32 nameplates (Steam Deck, 2026-12-23, 4c7fbcc), and 0.4 ms on average and 1.4 ms at most over 173 with up to 3 (2026-12-24, b87f8a0).
- `UNIT_AURA` comes for a nameplate's token: of 209 casts that landed on others, 174 on a nameplate's player and 21 on a target, none was offered the same buff again in the next 5 minutes (Steam Deck, working logs, 2026-12-10 to 2026-12-24).
- A group member is read under their group token, never offered through a nameplate: 49 offers to party members, all by party token, dungeons included (same logs). The game hides a GUID only of a unit that is no player and not in your group (`SecretPredicatesDocumentation.lua`), so their nameplate reads as the same player.
- A crowd of about 40 plates took 5 to 14 ms in 33 frames (test build, Steam Deck, Stormwind, 2026-12-09, 0d47a9a). The test build's timing lines sum the scans ([dev.md](dev.md)).
- Offer no nearest first: `UnitDistanceSquared`, which Blizzard's raid frames read (`CompactUnitFrame.lua`), measured no stranger in 6890 scans (Steam Deck, working logs to 2026-12-13).

### Blessings

- Give a player one blessing from you, the first of their class's order that they do not already wear from anyone (toolkit decision 0095). Primary Blessing on the options page comes first where it suits the class.

  | Class | Order |
  |---|---|
  | Warrior, rogue | Kings, Might |
  | Mage, priest, warlock | Wisdom, Kings |
  | Hunter | Kings, Wisdom |
  | Druid, shaman | Kings, Wisdom, Might |
  | Paladin | Kings, Might, Wisdom |
  | Class hidden | Kings |
  | Your group's healer, by role | Wisdom, Kings |

  - Each order is what the class gains most outside a raid in Forever's sims at levels 20, 40 and 60, solo and in a dungeon (2026-12-01): Kings beats Might for warriors at every level; casters tie between Kings and Wisdom, and drinking favors Wisdom.
- Until you know a blessing of a player's class that lands on them, offer them any other you have, even one that does little for them. From then on their class's order counts. One that stood in stays until it would be cast again, for its rank, its last 2 minutes or a top-off, and one of theirs is cast in its place.
- Keep a blessing of yours a player already wears, or raise its rank. A blessing whose caster is hidden counts as worn, so nobody wearing it is offered another.
  - Not seen: a blessing on another player reading as yours with `GetAuraCasterGUID`; Blessing of Kings, which has no rank, casting by name on a stranger and on you.
- Camp benefits: each is "mutually exclusive with" one buff (spell text, build 71139), so a cast would wipe it: Fish Bowl 1230098 with Kings, Lodestone 1230164 with Might, Mana Well 1230587 with Wisdom, Incense Candle 1229513 with Arcane Intellect, First Aid Kit 1230124 with Fortitude, Faction Banner 1229718 with Divine Spirit, Enchanted Lute 1230653 with Mark of the Wild. The umbrella aura is Camp Benefits 1229741.
  - The umbrella aura reads by spell ID on you, a group member and strangers, and no single benefit was ever read: all 138 reads were 1229741 (Steam Deck, working logs, 2026-12-10 to 2026-12-21). It does not say which benefit a player wears, so it decides nothing.
  - Not built: if a single benefit ever reads, a blessing whose camp benefit a player wears gives way to their next one.

## Buff Next

- Make one general macro, Buffulator, shared by every character, with one fixed line, `/click BuffulatorMacro`. The gamepad bar editor places macros on controller bar slots, where the slot art shows the pad glyph (source, `Blizzard_GamepadActionBars/ActionBarEditFrame.lua`, `BindMacro`).
- Write the cast into the macro as it runs: the button's `OnClick` calls `EditMacro` to add the cast below the `/click` line, and removes it the next frame (toolkit decision 0094). A macro edited while it runs runs the rest in its new text: five presses on strangers in gamepad mode, four landed and one answered "Out of range." (Steam Deck, 2026-11-28, build 67b0c4a). The macro was back to its one line in the saved file.
  - A plain button, never one that runs macro text: since 11.0.2 a macro "may no longer /click buttons that would execute another macro" ([warcraft.wiki.gg, MACRO click](https://warcraft.wiki.gg/wiki/MACRO_click)); presses cast nothing in gamepad mode (Steam Deck, 2026-11-28, build fa2f410).
  - `EditMacro` is not in Forever's generated API docs; Blizzard's own macro window calls it (source, `Blizzard_MacroUI.lua`).
- Cast with `[@unit]` on you, your target and your group. Cast on anyone else with `/targetexact` and their full name, `/cast [help,nodead]`, then `/targetlasttarget` (or `/cleartarget`).
  - `/cleartarget` always comes first, as you may pick a target after the text is set. A `/targetexact` for a name nobody has kept a friendly target (Mac, 2026-12-23, client build 71619), so the cast would land on them. `/targetlasttarget` still gives the target back: two presses on strangers with a target held, both cast and both kept it (Steam Deck, 2026-12-23, build 4c7fbcc). Not seen: the target given back after a miss.
  - Never on a nameplate token: a `/click` on a secure spell button cast on "player" and nothing on "nameplateN" (24 presses on six strangers; builds 7eca742 and 55a283d). A nameplate token "cannot be targeted by spells" ([warcraft.wiki.gg, UnitToken](https://warcraft.wiki.gg/wiki/UnitToken)).
  - `/targetexact First Surname` finds a stranger whose name has a space: five casts landed (Mac, 2026-12-23, build 5719fc8).
  - Not seen: `/cast [@mouseover]` on a stranger.
- Find the macro by its name and `/click` line.
- Compare the macro's text without the space at its end. The game hands it back with a line break added (seen by another toolkit module, 2026-11-29, client build 71139). Compared as it was, the macro was written once in each of the 48 sessions that wrote it, 5.2 ms on average, though the fight's list read the same in every fight of theirs (Steam Deck, 2026-12-25 to 2026-12-27). Not seen in game: a login that writes nothing.
- Give a macro its first icon a frame after its text. Together they made 36 slow frames in those sessions, 14.0 ms in the middle and 16.5 at worst. Less the write they come to 8.0 and 10.1. Until then the icon is the question mark either way. Not seen in game.
- Read the macro list again after a macro change Buffulator did not make, before making the macro, and when a listed macro no longer matches.
- Check each listed macro just before its edit, so a stale list never writes over a macro of the player's.
- Change no macro on a press too early to cast: one with more of the cooldown left than the game's queue (`C_Spell.GetSpellQueueWindow`) keeps. It read 400, so milliseconds (client build 71346, Steam Deck, 2026-12-14). Each press changes it twice, and a change took 3.3 ms on average over 177 with 7 action slots holding a macro, and about 6.5 ms with 14 (Steam Deck, 2026-12-13 and 2026-12-14). 26 of 95 presses in a crowd came too early.
- Leave the macro to the first refresh at login, not to the game's `UPDATE_MACROS`. At the first login after the game starts, with a character who has buffs, an edit at that event made a frame of 70 to 141 ms, 8 logins (Steam Deck, 2026-12-11 to 2026-12-24). Left to the refresh it was 14.2 ms, one login (Steam Deck, 2026-12-25, cb17824).
- Make the macro once, 10 seconds after login, the first time you know a buff; never again after you delete it. Press Create on the options page to make it again. Full general macros say so in the error area and in chat.
- Undo a hand edit of the macro as Blizzard's macro window closes, and show the next buff's icon then. A space or an empty line added at its end stays, and an icon picked by hand stays until the next press. Not seen in game.
- Edit no macro for a new icon while that window is open: any edit puts its saved text back over what the player is typing (source, `Blizzard_MacroUI/Blizzard_MacroUI.lua`, `OnEvent`).
  - Keep the fight's line in the macro all the time, so a fight starts with no edit unless the list has just changed. A list that changes while the window is open is written as it closes.
  - Known gap: a press of the macro with the window open edits it, and so does a fight that starts before a changed list was written. Unsaved typing is then lost. Skipped, the press or the fight would cast nothing or an old list from the macro.
- The time left on the buff the press casts goes on the macro's bar button, where Blizzard puts an item count, on a font string of ours kept in our own tables. It shows whenever the player offered still wears the buff, for a top-off, a rebuff and a weaker rank. A missing buff shows none.
  - One clock ticks each second for the button and the line, reads no aura and asks no button. A page turned or a macro moved is told by Blizzard (`ActionButton.OnActionChanged`, `Blizzard_ActionBar/Shared/ActionButton.lua`).
  - Show none in a fight, with nobody to buff, while the button has no cast, and while the macro window keeps another buff's icon.
  - Not seen in game: the time on a bar button, and whether the macro's name runs into it.
  - Known gap: a macro of the player's own named Buffulator shows it too, as it takes the dark color.
- Its icon: the buff the button will cast, set with `SetMacroSpell` apart from the macro's text.
  - While nobody needs one, keep the last buff's icon, a fight's last one too, or your list's first once that buff is turned off, and darken it on the bar, the color Blizzard gives an action that cannot be used (source, `Blizzard_ActionBar/Shared/ActionButton.lua`, `UpdateUsable`). Never the question mark: the game shows it for a macro in error or with no spell. Not seen in game.
  - A change of icon took 5.3 ms on average, 12 of 12 to or from the question mark and one from no icon set; the same spell on another nameplate took 0.03 ms (Steam Deck, 2026-12-23, 4c7fbcc). A color changes no macro.
  - A refresh that changed the buff took 4.0 to 11.9 ms, 28 of 29, and 5.0 to 7.3 ms when the same buff went to or from you, your target or your mouseover, 10 of 10. The scan took 0.2 to 0.6 ms of those frames (Steam Deck, 2026-12-24, b87f8a0).
  - Give `SetMacroSpell` no unit, so the same buff for another player changes nothing. The unit only aims the icon's range check ([warcraft.wiki.gg, API SetMacroSpell](https://warcraft.wiki.gg/wiki/API_SetMacroSpell)), and the scan offers only players in range. With a nameplate as the unit it took 0.03 ms and drew the right icon. With no unit, the same buff going to or from you or your target made no slow frame, 4 of 4 (Steam Deck, 2026-12-25, cb17824). Not seen in game: how the icon's range color looks with a friendly target out of range.
  - Known gap: `SetMacroSpell` is the game's own call, 86% of the time in 18 slow frames that changed the icon (Steam Deck, 2026-12-23, 4c7fbcc), and leaving it out for a new buff leaves the wrong icon.
  - Known gap: the change from one buff to another still takes about 5 ms, and so does the start or the end of a fight when the buff shown is not the list's first. In 34 minutes of play that was 16 slow frames of 5.8 to 10.5 ms, 8 of them at a fight's start or end (Steam Deck, 2026-12-25, cb17824). An addon's own bars show the icon lit all the time. A character with no buff to give shows the question mark.
- One cast per press: the key binding, the macro, or a tap or click on the line under the portrait. Nothing casts on its own.
  - Not seen: a press leaving no blocked-action line and Interact still working; the key row under Buffs reachable by d-pad; a press on you and a group member from a mouse and keyboard bar, with a target kept.
- Set a fight's list as the fight starts, in `PLAYER_REGEN_DISABLED` (toolkit decision 0134): `/castsequence [combat,@target,help,nodead][combat,@player] reset=target/combat`, then every buff you can give.
  - Every buff in pass order, a long buff before a short one, whatever you wear. A blessing is the one of yours you wear as the fight starts, else the first for your class.
  - A press casts the next one on your friendly target, or on you. A new target, your death or the fight's end starts the list over, and so does its last step (source, `Blizzard_ChatFrameBase/Shared/CastSequenceManager.lua:44-50`).
  - A step moves on only when its cast lands. A target who cannot take a step, too low for its rank or wearing a stronger one, holds the list there until you change target. The icon stays on that step, and the game says why in red. Four presses on a friendly target each said "Target is too low level" (Steam Deck, 2026-12-19, build 130fb4d).
  - Known gap: a paladin who unlearns the blessing they still wear gets no blessing in the list until it runs out.
  - It casts on a PvP-flagged target you picked, whatever Buff PvP-Flagged Players says. No macro condition reads the flag.
  - It casts every buff on whoever you target, past the rules for who may take one: Thorns on a non-tank, a druid buff on a druid, and Intellect or Spirit on a warrior or rogue. No macro condition reads them.
  - A reload in a fight sets no list on the key, so it casts nothing until the next fight. Attributes cannot be set under lockdown. The macro still holds its list, but its icon does not follow the steps.
  - Show the buff the next press casts. After each cast that lands, each new target and your death, read the step Blizzard is on (`QueryCastSequence`, source, `CastSequenceManager.lua:205`) and set the icon with `SetMacroSpell`. An icon set to a spell stays on that spell until it is set again (Steam Deck, 2026-12-18, build 130fb4d).
    - Each change takes the game about 5 ms outside a fight on the Steam Deck. A fight has one for each cast that moves the list on, and never two in one frame.
    - Not seen in game: the icon changing in a fight, and what that costs.
    - Not used: the game's own `#showtooltip`. The icon was the question mark a second into each of 8 fights, with no press made (Mac, 2026-12-23, build 5719fc8). That build had just set the icon to no spell and had no `#showtooltip` in the macro, so the line alone is not tested.
  - With all your buffs on and no target, a press casts your buffs again.
  - The macro and the button kept a one-buff line through the fight, and the edit took 6.5 ms (Steam Deck, 2026-12-18, build de4adb8).
  - Mark and Thorns both landed on you in five fights (Steam Deck, 2026-12-21, build 59b7a5b). A press on a friendly target goes to them. Not seen: one that lands.

## The line under the portrait

- One line, out of combat only: your buff's icon and the next player's name, in class color while Use Class Color for Names is on (`nameplateUseClassColorForFriendlyPlayerUnitNames`). A tap, click or gamepad cursor press casts Buff Next once.
- Count after the name how many others in range can take a buff (`Testa Player +2`), so a player who comes in reach shows while the name holds still. A player held back by a failed cast is not counted. Every scan reads everyone in view. That took 1.0 ms on average and 2.3 ms at most with up to 16 nameplates (test build, Steam Deck, Ironforge, 2026-12-13, 6b21b30). Not measured: a release, or a bigger crowd.
- After the name, show the same time left, then the count. With no time the count follows the name. Not seen in game: the time beside the name.
- Put a small return arrow on the corner of your buff's icon on a player who buffed you, 2 minutes at most. It is `common-icon-undo`, which Blizzard lays over a merchant's buyback item (source, `Blizzard_UIPanels_Game/Mainline/MerchantFrame.xml`, `UndoFrame`). Not seen: the arrow in Forever, and whether 12 pixels reads on the Steam Deck.
- Sit below a pet frame or a druid's combo points when they show.
- Hide as a fight starts with a state driver; the specs cannot run one. Not seen: the line's placement on the Deck, its hiding in a fight with no blocked-action line, and `PlayerFrame` under the gamepad interface.

## Thanks

- Thank a player when their buff lands on you, with an emote from a timer and no key press: seen on Steam Deck, 2026-11-26, build 1126.1643.
- Name a player outside your group who buffs you with `C_UnitAuras.GetAuraCasterGUID`, which is secret when unit auras are restricted (source, `UnitAuraDocumentation.lua`). All 55 buffs from other players gave a name, none `caster_unnamed` (Steam Deck, working logs, 2026-12-11 to 2026-12-20).
- Aim a thanks at the full name, first name and surname, as two players nearby can share a first name. Take `UnitNameFromGUID`'s second return for the surname, as `NameUtil.lua` takes `UnitNameUnmodified`'s. A nod aimed at a full name was shown as "You nod at" that full name (Mac, 2026-12-23, build 5719fc8).
- Count a thanks once attempted. `C_ChatInfo.PerformEmote` returned false for a nod that went out (Mac, 2026-11-27) and for every thanks since, so its return is never read.
- A refresh from the same player is not a new aura: new ones come in `addedAuras`, refreshed ones in `updatedAuraInstanceIDs` (source, `UnitConstantsDocumentation.lua`). 21 of 21 buffs cast on yourself again before they ran out came with no new aura, and 99 of 99 that were missing came with one (Steam Deck, working logs, 2026-12-10 to 2026-12-23).
- A player outside your group counts as thanked until the buff they gave would run out, so a refresh cycle gets one thanks. Dying clears that, and drops a thanks still waiting.
- Thank a group member once until you leave the group (`GROUP_LEFT`), whatever they cast. Dying does not clear that. A warrior's Battle Shout was thanked each time it ran out and landed again, 6 minutes apart (Steam Deck, 2026-12-12, spell 11549). Set no shortest length instead: one that stops 10-minute buffs from repeating drops them all. A reload forgets who was thanked.
- Wait out a delay the player picks: Quick, 1.5 to 2.5 seconds (the default), or Relaxed, 2.5 to 3.5. Each thanks draws its own time inside the range. Quick starts at the fastest typed thanks, by the sum below (toolkit decision 0117). Not seen: whether Quick reads as typed, since 1 to 3 seconds once felt instant in play (toolkit decision 0097).
  - Two players running at each other close about 14 yards a second (7 each, not measured in Forever), so one who buffs you from 30 yards passes in about 2 seconds. Quick reaches some of them in time. Relaxed does not.
  - A simple visual reaction is about 190 to 220 ms and choosing adds 100 to 300 ms (BioNumbers 110799, after Laming 1968); typing `/ty` and Enter is five keys at an average 52 words a minute (Dhakal et al., CHI 2018), about 1.2 s. Noticing a new buff icon mid-play takes longer (an estimate).
- A second buff from the same player leaves the wait alone. A buff from another player restarts it, never past 10 seconds after the first (a guess). One player gets the emote aimed at them; two or more get one emote at nobody, with the name `none`: an emote with no name goes to your target ([warcraft.wiki.gg, API DoEmote](https://warcraft.wiki.gg/wiki/API_DoEmote)). Not seen in Forever.
- Off in a party or a raid until Thank in a Party or Thank in a Raid is checked; skipped while away or stealthed.
  - Whether you are away can be hidden in a dungeon or raid (`UnitDocumentation.lua`), and hidden counts as away. It read in two party dungeons, where a thanks went out in each (Steam Deck, 2026-12-13 and 2026-12-20). Not seen: a raid or a PvP match, where a hidden answer sends no thanks.
- Thank a buff only when it can be read within 5 seconds of landing, in your group or not. The delay comes on top, so the latest thanks to one player goes out 7.5 seconds after their buff on Quick, 8.5 on Relaxed. A nod for a buff from a 22 second fight went out 3 seconds after the fight and felt awkward (Steam Deck, 2026-12-26, build b6e7960). 14 of 53 thanks went out as a fight ended, after fights of 8 to 122 seconds (Steam Deck, working logs, 2026-12-12 to 2026-12-26). The 5 seconds are a guess: the log did not hold a buff's age then, and `buffed by` now gives it as `age_s`. The offer to buff them back keeps its own 30 seconds.
- Thank a buff that lands in a fight once it ends, inside those 5 seconds. In a fight an update's fields are hidden (`C_Secrets.ShouldAurasBeSecret`), so note when it starts (`PLAYER_REGEN_DISABLED`) and, once it is over and buffs read again, take each buff whose start, its end less its duration, is after that and whose aura instance was not worn as it began: a refresh in place moves a buff's end but keeps its instance, and out of a fight a refresh is never thanked either. Blizzard's aura frames read every aura again at both edges of a fight (`Blizzard_AuraContainer/Blizzard_CustomAuraContainer.lua`, `FullAuraRefreshEvents`). A start time holds when buffs were hidden as the fight began or an update gave them new instances, where a list of instances did not. A paladin's blessing went unthanked with no line in the log (Steam Deck, 2026-12-10, 5e1ec30). The working log lists your buffs' spell IDs as each fight starts and ends (`fight start`, `fight end`) and at each full update (`aura full update`), and counts a fight's hidden updates (`fight auras hidden`). Buffs read at `PLAYER_REGEN_ENABLED` in 1391 of 1392 fights (Steam Deck, working logs, 2026-12-11 to 2026-12-21), and the next `UNIT_AURA` tries again; a buff that lands and falls off within a fight is not thanked. A buff refreshed in a fight that began with your buffs hidden can be thanked again, and one that landed in a fight and was refreshed in it counts from the refresh.

### Emotes

The emotes offered, in options order, with what each shows at one player and at nobody and whether it animates (`EmotesText`, `EmotesTextData` and `Emotes`, build 71139). Jig is the sender.

| Emote | At one player, they see | At nobody, everyone sees | Animates |
|---|---|---|---|
| `/thank` | Jig thanks you. | Jig thanks everyone. | Yes |
| `/praise` | Jig lavishes praise upon you. | Jig praises the Light. | No |
| `/commend` | Jig commends you on a job well done. | Jig commends everyone on a job well done. | Yes |
| `/applaud` | Jig applauds at you. Bravo! | Jig applauds. Bravo! | Yes |
| `/bow` | Jig bows before you. | Jig bows down graciously. | Yes |
| `/salute` | Jig salutes you with respect. | Jig stands at attention and salutes. | Yes |
| `/curtsey` | Jig curtsies before you. | Jig curtsies. | Yes |
| `/nod` | Jig nods at you. | Jig nods. | Yes |
| `/wave` | Jig waves at you. | Jig waves. | Yes |
| `/smile` | Jig smiles at you. | Jig smiles. | No |
| `/happy` | Jig is very happy with you! | Jig is filled with happiness! | No |
| `/cheer` | Jig cheers at you. | Jig cheers! | Yes |
| `/drink` | Jig raises a drink to you. Cheers! | Jig raises a drink in the air before chugging it down. Cheers! | Yes |
| `/grin` | Jig grins at you wickedly. | Jig grins wickedly. | No |
| `/flex` | Jig flexes at you. Oooooh so strong! | Jig flexes his muscles. Oooooh so strong! | Yes |
| `/roar` | Jig roars with bestial vigor at you. So fierce! | Jig roars with bestial vigor. So fierce! | Yes |

- Say in each emote's tooltip what you read when it goes to one player and when it goes to nobody, below the sentence, in the shape of the game's own option tooltips (source, `Blizzard_Settings_Shared/Blizzard_Settings.lua`, `CreateOptionsInitTooltip`). `Target` and `No target` are the game's own words. The lines ship in `Data/EmoteText.lua`, as no game function gives them. They are English, so another language shows the sentence alone. Not seen in game.
- Start with `/thank` alone checked, the game's default thank emote.
- Pick one checked emote at random for each thanks. Skip the last one sent while another is checked.
- Send only the emotes the player checked, at one player or at several.
- Offer 16 under four plain headings straight after Thanks, four to each: Thankful, Respectful, Friendly, Playful. Each greys while Thank Players Who Buff You is off.
- Thanks and the emotes hold 19 checkboxes. A page of 18 checkboxes under three headings passed on the Steam Deck (toolkit `docs/options.md`). Not seen: gamepad moves through 16 rows whose switch is in a section above.
- Do not fold the groups. With Blizzard's folding row (`SettingsExpandableSectionTemplate`) on the page, the d-pad stayed on one checkbox above the groups for 12 presses, and opening the page took one 117.7 ms frame (Steam Deck, 2026-12-12, 0501feb). The cause is not proven: the other addons were on and `taint.log` was empty.
- Leave out `/hail` (a greeting), `/whoa` (surprise) and `/highfive`, which at nobody asks ("puts up his hand for a high five").
- Leave out copies (`/clap` of `/applaud`, `/toast` of `/drink`, whose line at nobody says "Cheres!").
- Leave out `/hug`, `/kiss`, `/love` and `/proud` (personal), `/golfclap` (unimpressed), `/kneel` (leaves you kneeling), `/wink` (a leer), `/congratulate` (an achievement) and `/yw` (says you did the helping).
- List them in the table's order, `/thank` first.
- Label each with the game's own slash command (`EMOTEnn_CMD1`), so it follows the player's language.

## TOC icon

- `Art/Icon.tga`, the logo at 128 x 128 (toolkit decision 0104). Not seen in the AddOns list.
- Rebuild both from the cleaned drawing with the toolkit's `tools/logo/logo.py`: `docs/logo-ink.png OUT --ink --open 400 600 --crop 407 520 1600`. The ring fills 0.62 of the square, as a small gadget sits (toolkit `docs/assets.md`).

## Departs from Blizzard

The row waits for the maintainer's approval.

| Blizzard | Buffulator | Reason and measurement | Approved | Returns when |
|---|---|---|---|---|
| A burst or late data is waited for with a zero-delay deferral or the event that ends the wait | Two fixed waits (`Buffs.lua`): `AUTO_MACRO_SECONDS`, 10 s after login before the macro is made, so one the game has not read yet is not made twice; `CAST_WAIT`, 1.5 s after a press before it counts as having cast nothing, since a `/targetexact` miss sends no event | Not measured: whether macros are readable at `UPDATE_MACROS` or `PLAYER_LOGIN`; how long a cast takes to report | No | An event says the macros are read; a measured cast time gives the wait, or an event reports a press that casts nothing |
