# Buffulator overnight fixes, 2026-11-27

Fable reviewed Buffulator at `d04b09f` (`JigBoltgripToolkit/reports/overnight-fable-buffulator-sparklescope.md`). Each finding was checked against the code and Blizzard's Forever source (Gethe/wow-ui-source `forever`, `d9c22e3`, 1.60.1 build 71139). The real ones are fixed in one local commit, **`8e8afdc`**. Nothing is pushed and nothing is on the Deck yet. The Deck still has `b674d34`.

Grok's review of the same code hasn't arrived yet. It gets the same treatment when it does.

## Checks

`scripts/check`: every line ok (syntax, ShellCheck, luacheck, conformance, release build, specs, release-build specs). There are 10 specs: 7 old and 3 new. Each new spec fails when its fix is taken out (mutation-checked). The kit moved to **MINOR 60** overnight. That covers Fable's finding 17 (save file shapes) and a new check that fails any deprecated call. Buffulator takes it and passes.

## What was wrong, what you'd notice, what changed

| # | What was wrong | What a player would notice | What changed |
|---|---|---|---|
| 1 | Every buff change on anyone nearby re-checked every player for every buff. That's about 30 spell lookups per player, and up to 40 buff reads per player for each of your 6 buffs, every frame. A warrior paid the same cost to learn nothing. | Possible hitches in cities and raids, worst on the Deck. Not measured yet. | Your known ranks are worked out once, when your spells change. Each player's buffs are read once, not once per buff. The check stops at the first player who needs a buff. Only nameplates actually on screen are read. A player seen twice (party member and nameplate) is read once. Updates for units that don't matter (pets, enemies) are ignored. The checking events are switched off in a fight. A class with none of these buffs (only thanks) never runs the check at all. |
| 2 | Which ranks you know came from `IsPlayerSpell`. That's a deprecated stand-in that exists only while a game setting keeps old functions loaded. | If that setting is off, or a patch removes it, the frame and macro stop working and every refresh errors. | It now uses `C_SpellBook.IsSpellKnown`, the call Blizzard's stand-in wraps. The specs no longer define `IsPlayerSpell`, so any use of it fails the check. |
| 3 | Only combat was treated as "the game hides values". The client has other restriction types too. | A Lua error popup in some dungeon or PvP situations. That could break gamepad Interact again, as on 2026-11-26. | Before the check, it asks the game directly, as Blizzard's own unit frames do: `C_Secrets.ShouldAurasBeSecret()`, and `ShouldUnitIdentityBeSecret` for each player. Hidden tank roles and target comparisons are also checked before use. The class color is guarded too. The working log says "the game hides buffs here" when this happens. |
| 4 | Players outside your group were reached with `/target Name`. That matches names that only start the same way. | Your buff could go to the wrong player, at a rank picked for someone else. With nobody targeted, a miss could leave the targeting cursor up, which a controller can't dismiss. | The macro uses `/targetexact` with the player's full name, built the same way Blizzard's own chat code builds it. The cast line is now `/cast [help,nodead]`, so a miss with no friendly target casts nothing. |
| 6 | Sometimes the rank text ("Rank 2") hasn't loaded when the macro is first armed. The macro then stayed empty until something unrelated happened. | The frame names a player, but pressing Buff Next does nothing until you move or retarget. | Each known rank asks the game to say when its text has loaded, as Blizzard's spellbook does. The macro is armed then. |
| 7 | Group members walking into or out of range didn't update anything. | A party member who walks up isn't offered until something else happens. | It now listens for the game's group range event (`UNIT_IN_RANGE_UPDATE`), only out of combat. Players outside the group have no such event. That is now a known limit (client-notes test 14). |
| 8 | A player was marked thanked before the emote went out. The emote's result was thrown away. | If the thanks was held (you joined a group with thanks off there) or the game refused it, that player's next buff went unthanked for the whole buff duration. | A player counts as thanked only after the game says the emote went out. The working log line now ends "sent" or "refused by the game". Two buffs from the same player in one wait still give one thanks. |
| 9 | The need frame sat on top of the space where Blizzard draws the pet frame, the druid combo points and totems. | A cat-form druid or a player with a pet out could see it overlap those frames. Not seen in game yet. | When Blizzard shows something under your portrait, the frame sits below it. Otherwise it stays in its old place. Nothing is written onto Blizzard's frames. |
| 10 | The macro was compared with our memory of its text, not the macro itself. Every macro change by anything also re-ran the whole player check. | If you edited Buff Next by hand, it stayed that way until the next need. Other addons' macro edits cost a full check. | The macro's real text is read back from the game, so a hand edit is rewritten on the next change. A macro change now only re-checks the macro, never all the players. |
| 15 | "Leave combat first." was our own text. | Nothing. | It now uses the game's own error line, "You can't do that while in combat" (`ERR_NOT_IN_COMBAT`). It's translated for free. |
| 15 | The options page was built at login. The kit and Sparklescope build it when saved data loads. | Nothing. | It's now built when saved data loads, the same as the other modules. |
| 16 | The README said thanks went out "once a minute at most", and the client notes listed a test that was already done. | Nothing. | The README now says "once for each buff a player gives you". The client notes are corrected and six new Deck checks are added (10 to 15). |

### New specs, one per bug

- **Rank text loading:** the macro arms when the rank text finishes loading.
- **Hand edits:** the macro is written again after the player edits it.
- **Refused thanks:** a player's next buff is thanked when the game refused the last thanks.

The existing specs now expect `/targetexact` and `[help,nodead]`, and they run without `IsPlayerSpell`.

## What the Deck should show after deploying `8e8afdc`

The working build logs all of this. Read the log after each one.

1. **Login:** a line like "ranks: 1 of your buffs known" (druid), then "next: …" lines as before. On the warrior: "ranks: 0 …" and "next: none (you know no buff it casts)". Thanks still works there.
2. **Need frame:** nothing changes in ordinary play. On the druid in cat form, or with a pet, the frame sits below the combo points or pet frame instead of on top of them (test 11).
3. **Stranger macro:** for a player outside your group, the macro reads `/targetexact First Surname`, then `/cast [help,nodead] Mark of the Wild(Rank N)`. Press it and see if it lands (test 10). **This is the riskiest change:** whether `/targetexact` accepts a name with a space is not in Blizzard's source. The old macro already passed the same "First Surname" text to `/target`, so this only adds the exact match. If it misses, tell me and I'll change it.
4. **Hand edit:** open your macros, change Buff Next, close the window. It should go back to the buff on the next change around you (test 12).
5. **Thanks:** the line now ends "sent" (test 13).
6. **Busy city:** the `PERF refresh` "slowest" figure. This is the number that says whether finding 1 was a real cost. It should be well under 5 ms.

## Rejected or left as is, and why

| Finding | Why |
|---|---|
| 8, full name in the thanks | Blizzard documents the second value of `UnitNameFromGUID` as the realm, not the surname. Blizzard's own callers treat it as the realm. Joining it to the first name could send the emote at "Name Realm", which matches nobody. The first-name emote was seen working on the Deck (2026-11-26), so it stays until test 15 settles it. |
| 7, a range check of "unknown" counted as in range | The game answers "unknown" when it can't check, for example for a player it can't see yet. Treating that as out of range would hide players with no data that it helps. Left as is. |
| 16, remove the `emotetest` command | The review says the question is answered. It isn't. Seeing the timer send a built-in emote doesn't answer whether custom `/me` text can go out from a timer. Your press of that button is still the open test, so the command stays until then. |
| 10, a fixed macro that clicks a hidden secure button | This is a different design, not a fix, and it needs three Deck tests first: whether `SetMacroSpell` exists on Forever (it isn't in the source), `/click` from a gamepad slot, and gamepad taint. The read-back fix above removes the waste inside the current design. Kept as an idea. |
| 15, a voiced `Voice.lua` line for "Buff Next is in your character macros…" | It's a new flavor line, and those are your call (the gnome voice is chosen by you, line by line). It stays a plain line. See question 5. |
| 17, kit save file shapes | This belongs to the kit, and the kit fixed it in MINOR 59. It's in Buffulator with MINOR 60. |
| Kit ideas (a deprecated-call check, a "can auras be read" helper) | Kit work. The deprecated-call check landed in MINOR 60. The helper is the kit session's call. |

## Questions for you

These are changes to what the addon does, so they wait for your word.

1. **PvP-flagged strangers:** buffing a flagged player outside your group flags you for PvP, and nothing warns you. Should Buff Next skip a flagged stranger while you're not flagged? (Recommended: yes, skip them. A press should never flag you by surprise.)
2. **Hold thanks while AFK, stealthed or in combat:** right now the thanks emote can go out while you're AFK, while you're prowling (it gives away a stealthed druid), or when a delay ends mid-fight. Should it hold in those cases? (Recommended: hold while stealthed and in combat; AFK too, since a person away from the keys wouldn't emote.)
3. **Skip after a failed cast:** a player you can't actually buff (line of sight, phased) stays "next" forever and blocks the macro. Should a player whose cast just failed be passed over for a few seconds? (Recommended: yes, cleared when any cast lands.)
4. **Rebuff before it runs out:** should a group member whose buff from you has only a little time left count as needing it?
5. **Voiced line when the macro is made:** should "Buff Next is in your character macros. Put it on any action bar." become a gnome-voice line like the other modules?
6. **Mouse and keyboard extra:** after making the macro, put it on the cursor so it can be dropped straight onto a bar, as Blizzard's macro window does. The controller path stays as it is.
7. **Macros full:** when character macros are full, make Buff Next as a general macro if there's room, instead of only saying they're full.
