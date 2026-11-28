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

- A secure button of type "spell" pressed by a bar macro's `/click` cast on "player" (two presses, two casts, both the top rank known) and cast nothing on a stranger as "nameplateN" (11 presses on three players, no `UNIT_SPELLCAST_SENT`; Steam Deck, 2026-11-28, build 7eca742). Every one of those strangers was sent a lower rank by spell ID, so whether the nameplate unit or the lower rank stopped the cast is not known. By spell name and rank instead of ID it was the same: 13 presses on three strangers, all "Mark of the Wild(Rank 2)" on "nameplateN", no `UNIT_SPELLCAST_SENT` (build 55a283d). No press tried the top rank on a nameplate. It matches the documented rule: a nameplate token "cannot be targeted by spells or commands such as /target nameplate1 or /cast [target=nameplate1]" ([warcraft.wiki.gg, UnitToken](https://warcraft.wiki.gg/wiki/UnitToken), `nameplateN`). Strangers need `/targetexact`, which only macro text has, so the macro holds the cast text.
- A bar macro holding `/click BuffulatorBuffNext` cast nothing: ten presses in two seconds wrote `press` lines and no cast was sent, while taps on the line cast (Steam Deck, 2026-11-28, build fa2f410). The presses that cast nothing came while the input was the gamepad, and casting began as it changed to touch, so the cause is inferred from a documented rule: since 11.0.2 macros and macro text "may no longer /click buttons that would execute another macro" ([warcraft.wiki.gg, MACRO click](https://warcraft.wiki.gg/wiki/MACRO_click); players' reports: [Blizzard forums, "/click macros 11.0.0"](https://us.forums.blizzard.com/en/wow/t/click-macros-1100/1910312)). The macro now holds the cast text itself, rewritten out of combat; a bar press that casts is counted from `UNIT_SPELLCAST_SENT`, and a bar press that casts nothing (a `/targetexact` miss) is not seen.

- `C_ChatInfo.PerformEmote` returned false for a nod that went out: one player's two buffs each got "You nod at" in chat while the working log showed `result=refused` for thanks (Mac, 2026-11-27). Its return is logged, never trusted; a thanks counts once attempted.

## To check in game

1. A player outside your group who buffs you is named (`GetAuraCasterGUID` on a stranger).
2. The addon can set the Buff Next button's text and the macro's icon out of combat (`SetAttribute`, `EditMacro`).
3. A player buffing you again shows as a refresh, not a new aura, so no second thanks.
4. Seen: the thanks emote goes out from the timer (above). Kept so the numbers others cite stay the same.
5. Friendly nameplates show other players' buffs, and how far away they show (`/run print(GetCVar("nameplateMaxDistance"))`).
6. `UnitGroupRolesAssigned` returns TANK in an ordinary party, or Thorns never goes to a tank.
7. Answered: a nameplate token cannot be cast on (above). Kept so the numbers others cite stay the same. Open: `/cast [@mouseover]` on a player outside your group, with no `/targetexact`.
8. A player outside your group at the edge of reach: if `/targetexact` misses them, `/cast [help,nodead]` lands on a friendly player you already had targeted, and casts nothing when you had no target or a hostile one. Check how often the first happens before guarding against it.
9. The slot's icon follows the buff the button will cast (the macro's icon, set by `EditMacro`).
10. `/targetexact First Surname` finds a player outside your group (Forever names have a surname; how `TargetUnit` reads a name with a space is not in Blizzard's source).
11. The need frame sits below a pet frame or a druid's combo points when they show, and in its old place when nothing shows under the portrait. Whether the gamepad interface shows `PlayerFrame` at all.
12. Editing Buff Next by hand is undone on the next change around you, and the working log shows one `macro set` line per change, not a stream.
13. Seen: `PerformEmote` returns false for an emote that went out (below). Kept so the numbers others cite stay the same.
14. A group member walking into range shows on the need frame without anything else happening (`UNIT_IN_RANGE_UPDATE`). A player outside the group has no such event, so they show only when something else changes.
15. Whether `UnitNameFromGUID`'s second return on Forever is the surname or the realm. The thanks emote targets the first name only until this is known.
16. A player outside your group buffs you the first time you see them: the working log shows `buffed by`, not `aura skipped ... reason=caster_unnamed`. If it is the second, the name was not cached yet and the thanks needs a retry.
17. The Buff Next macro casts from a gamepad bar slot and a mouse and keyboard bar, holding the cast text itself.
18. Pressing Buff Next, by key binding, bar macro or a tap, leaves no blocked-action line and Interact still works after it.
19. The Buff Next key binding row shows under Keybindings on the options page, a key set there casts, and the d-pad reaches the row.
20. A player who buffs you and needs your buff shows with their buff's icon first, dimmed, for 30 seconds, then with yours alone; the dimmed icon reads apart from yours on the Deck's screen.
21. A tap on the Deck's touchscreen, a mouse click and the gamepad cursor on the line under the portrait each cast Buff Next once, with Action Button Use Key Down on and off; the line hides as a fight starts with no blocked-action line, comes back after it, and Interact still works.
22. The name on the line is in class color only while Options, Nameplates, Use Class Color for Names is on (`nameplateUseClassColorForFriendlyPlayerUnitNames`).
23. A press whose cast fails or casts nothing (a player behind a wall, a stronger buff, a /targetexact miss) sends that player behind everyone who can take a buff, and when only they are left, offers them again after 5, 10, 20, then 60 seconds: the working log shows `held back ... reason=failed failures=1 retry_s=5` or `reason=no_cast`. Whether 1.5 seconds is long enough for the cast to report back.
24. `UNIT_SPELLCAST_SENT`'s target name for a Buff Next cast matches the name the macro used (with or without the realm), or every press reads as `held back ... reason=no_cast` though the cast landed.
25. The AddOns list shows the TOC's icon, `Interface\Icons\Spell_Holy_WordFortitude` (docs/data.md, "TOC icon").
