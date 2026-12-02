# Client notes

What the client does, as read in Blizzard's source (Gethe/wow-ui-source `forever`, d9c22e3) or seen in game.

## Read in source

- The gamepad bar editor places macros on controller bar slots (`Blizzard_GamepadActionBars/ActionBarEditFrame.lua`, `BindMacro`), where the slot art shows the pad glyph.
- `EditMacro` is not in Forever's generated API docs; Blizzard's own macro window calls it (`Blizzard_MacroUI.lua`).
- The Buff Next macro casts with `[@unit]` on you, your target and your group, and uses `/targetexact` with the full name, `/cast [help,nodead]`, then `/targetlasttarget` (or `/cleartarget`) for anyone else.
- `C_UnitAuras.GetAuraCasterGUID` names who put an aura on you; it is secret when unit auras are restricted (`UnitAuraDocumentation.lua`).
- `UNIT_AURA` lists new auras in `addedAuras` and refreshed ones in `updatedAuraInstanceIDs` (`UnitConstantsDocumentation.lua`, `UnitAuraUpdateInfo`).
- `C_ChatInfo.PerformEmote` has restrictions (`ChatInfoDocumentation.lua`); which ones apply to a built-in emote from a timer is test 4.

## Seen in game

- In a fight, `UNIT_AURA`'s update info has secret fields (`isFullUpdate` a secret boolean, `removedAuraInstanceIDs` a secret table); testing one raised "attempt to perform boolean test on field 'isFullUpdate' (a secret boolean value)" (Steam Deck, 2026-11-26, build 1126.1655). Every field goes through the kit's `Readable` before use. Lua stand-ins cannot make a boolean test fail, so no offline spec guards it.
- Another player's buff landing on you was thanked by the emote after the delay, with no key press (Steam Deck, 2026-11-26, build 1126.1643). The timer path for a built-in emote works on Forever.
- The client keeps an addon's file list from launch and loads `Bindings.xml` by name: after the file was removed with the game running, every `/reload` warned "Couldn't open Interface/AddOns/Buffulator/Bindings.xml" until a full restart (Steam Deck, 2026-11-26). Adding or removing addon files needs a full restart, not `/reload`.

- A macro edited while it runs runs the rest in its new text: the macro's one line `/click`s a plain button whose `OnClick` calls `EditMacro` to add the cast below that line, and the cast goes out on the same press ([warcraft.wiki.gg, EditMacro](https://warcraft.wiki.gg/wiki/API_EditMacro) says it of `/run`). Five presses on strangers in gamepad mode: four landed (Mark of the Wild rank 2 once, rank 3 three times), one answered "Out of range." (Steam Deck, 2026-11-28, build 67b0c4a). The macro was back to its one line in the saved file.
- A bar macro's `/click` on a button that runs macro text casts nothing: since 11.0.2 macros "may no longer /click buttons that would execute another macro" ([warcraft.wiki.gg, MACRO click](https://warcraft.wiki.gg/wiki/MACRO_click)); seen as presses with no cast in gamepad mode (Steam Deck, 2026-11-28, build fa2f410).
- A bar macro's `/click` on a secure "spell" button casts on "player" and casts nothing on "nameplateN" (24 presses on six strangers, by spell ID and by name and rank, all at a lower rank; builds 7eca742 and 55a283d). A nameplate token "cannot be targeted by spells" ([warcraft.wiki.gg, UnitToken](https://warcraft.wiki.gg/wiki/UnitToken)); a lower rank is not the cause by itself, as build 67b0c4a cast ranks 2 and 3.

- `C_ChatInfo.PerformEmote` returned false for a nod that went out: one player's two buffs each got "You nod at" in chat while the working log showed `result=refused` for thanks (Mac, 2026-11-27). Its return is logged (`returned=`), never trusted; a thanks counts once attempted.

## Departs from Blizzard

Where the addon does not use Blizzard's form for a job (kit `docs/standards.md`, Part 1 rule 8 and Part 3, "Blizzard's form"). A departure is built on only once it is approved; until then it is pending, and the entry says what would settle it.

| # | Blizzard's form | What the addon does | Reason and measurement | Would return to Blizzard's form if | Approval |
|---|---|---|---|---|---|
| 1 | A burst or late data is waited for with a zero-delay deferral or the event that ends the wait | Two fixed waits (`Buffs.lua`): `AUTO_MACRO_SECONDS`, 10 s after login before the macro is made, so one the game has not read yet is not made twice; `CAST_WAIT`, 1.5 s after a press before it counts as having cast nothing, since a `/targetexact` miss sends no event | Unmeasured: whether macros are readable at `UPDATE_MACROS` or `PLAYER_LOGIN`; how long a cast takes to report (check 23) | an event is found that says the macros are read; check 23 gives the wait, or an event for a press that casts nothing | pending |
| 2 | An addon declares `AddonCompartmentFunc` in its TOC for the game's addon menu | No entry | None recorded. Unmeasured: the addon menu on Forever under the Gamepad UI, and what a press may open there (kit clean-paths D14) | the entry is in the TOC | pending |

## To check in game

1. A player outside your group who buffs you is named (`GetAuraCasterGUID` on a stranger).
2. The addon can set the Buff Next button's text and the macro's icon out of combat (`SetAttribute`, `EditMacro`).
3. A player buffing you again shows as a refresh, not a new aura, so no second thanks.
4. Seen: the thanks emote goes out from the timer (above). Kept so the numbers others cite stay the same.
5. Friendly nameplates show other players' buffs, and how far away they show (`/run print(GetCVar("nameplateMaxDistance"))`).
6. `UnitGroupRolesAssigned` returns TANK in an ordinary party, or Thorns never goes to a tank.
7. Answered: a nameplate token cannot be cast on (above). Kept so the numbers others cite stay the same. Open: `/cast [@mouseover]` on a player outside your group, with no `/targetexact`.
8. A player outside your group at the edge of reach: if `/targetexact` misses them, `/cast [help,nodead]` lands on a friendly player you already had targeted, and casts nothing when you had no target or a hostile one. Check how often the first happens before guarding against it, and whether `/targetlasttarget` after a miss changes your target.
9. The slot's icon follows the buff the button will cast (the macro's icon, set by `EditMacro`), and shows Spell_Nature_Sleep (136090) while nobody needs one.
10. `/targetexact First Surname` finds a player outside your group (Forever names have a surname; how `TargetUnit` reads a name with a space is not in Blizzard's source).
11. The need frame sits below a pet frame or a druid's combo points when they show, and in its old place when nothing shows under the portrait. Whether the gamepad interface shows `PlayerFrame` at all.
12. Editing the Buffulator macro by hand is undone as it is saved, and the working log shows one `macro set` line per change, not a stream.
13. Seen: `PerformEmote` returns false for an emote that went out (below). Kept so the numbers others cite stay the same.
14. A group member walking into range shows on the need frame without anything else happening (`UNIT_IN_RANGE_UPDATE`). A player outside the group has no such event, so they show only when something else changes.
15. Whether `UnitNameFromGUID`'s second return on Forever is the surname or the realm. The thanks emote targets the first name only until this is known.
16. A player outside your group buffs you the first time you see them: the working log shows `buffed by`, not `aura skipped ... reason=caster_unnamed`. If it is the second, the name was not cached yet and the thanks needs a retry.
17. Seen on strangers from a gamepad bar slot (above). Left: on you and a group member, a mouse and keyboard bar, a mouse click and a tap on the slot, with a target selected (it comes back), and in a fight (nothing happens).
18. Pressing Buff Next, by key binding, bar macro or a tap, leaves no blocked-action line and Interact still works after it.
19. The Buff Next key binding row shows under Keybindings on the options page, a key set there casts, and the d-pad reaches the row.
20. A player who buffs you and needs your buff shows with their buff's icon first, dimmed, for 30 seconds, then with yours alone; the dimmed icon reads apart from yours on the Deck's screen.
21. A tap on the Deck's touchscreen, a mouse click and the gamepad cursor on the line under the portrait each cast Buff Next once, with Action Button Use Key Down on and off; the line hides as a fight starts with no blocked-action line, comes back after it, and Interact still works.
22. The name on the line is in class color only while Options, Nameplates, Use Class Color for Names is on (`nameplateUseClassColorForFriendlyPlayerUnitNames`).
23. A press whose cast fails or casts nothing (a player behind a wall, a stronger buff, a /targetexact miss) sends that player behind everyone who can take a buff, and when only they are left, offers them again after 5, 10, 20, then 60 seconds: the working log shows `held back ... reason=failed failures=1 retry_s=5` or `reason=no_cast`. Whether 1.5 seconds is long enough for the cast to report back.
24. `UNIT_SPELLCAST_SENT`'s target name for a Buff Next cast matches the name the macro used (with or without the realm), or every press reads as `held back ... reason=no_cast` though the cast landed.
25. The AddOns list shows the TOC's icon, `Interface\Icons\Spell_Holy_WordFortitude` (docs/data.md, "TOC icon").
26. A paladin: a blessing on another player reads as yours (`GetAuraCasterGUID` on their unit); if it is hidden, nobody wearing a blessing is offered one. Might on a warrior, nothing on a mage at level 6; another paladin's blessing is worked around; one of yours given by hand stays.
27. Blessing of Kings, a spell with no rank, casts by name from the line and the macro, on a stranger and on you.
28. A camp benefit reads by spell ID on you and on a player outside your group: the working log shows `camp benefit read` with the Fish Bowl, Lodestone or Mana Well spell (1230098, 1230164, 1230587), not only Camp Benefits (1229741). Each one is "mutually exclusive with" one of our buffs (spell text, client 1.60.1.71139). If they read, a blessing whose camp benefit a player wears gives way to their next blessing.
