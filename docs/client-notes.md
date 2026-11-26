# Client notes

What the client does, as read in Blizzard's source (Gethe/wow-ui-source `forever`, d9c22e3) or seen in game. Nothing here is seen in game yet.

## Read in source or other addons

- A secure button with `type = "spell"` casts with `CastSpellByID(spell, unit)` and does not change your target (`Blizzard_FrameXML/SecureTemplates.lua`, `SECURE_ACTIONS.spell`).
- another addon (c641228, `CHANGELOG.md` 1.4.0) found in game that `[@nameplateN]`, `[@Name]`, `[@focus]`, `[@mouseover]` and `type=spell` with a nameplate unit all failed on another player with "You have no target"; `/target Name` then `/cast` worked. Party and raid unit tokens are the one direct form with precedent. This module casts directly on you, your target and your group, and uses `/target`, `/cast`, then `/targetlasttarget` (or `/cleartarget`) for anyone else.
- `C_UnitAuras.GetAuraCasterGUID` names who put an aura on you; it is secret when unit auras are restricted (`UnitAuraDocumentation.lua`).
- `UNIT_AURA` lists new auras in `addedAuras` and refreshed ones in `updatedAuraInstanceIDs` (`UnitConstantsDocumentation.lua`, `UnitAuraUpdateInfo`).
- Forever Thanks (831fee3) sends built-in emotes such as THANK from a timer with `C_ChatInfo.PerformEmote`; custom emote text is restricted on Forever.

## To check in game

1. A player outside your group who buffs you is named (`GetAuraCasterGUID` on a stranger).
2. The key, bound to a controller button, fires in gamepad mode.
3. A player buffing you again shows as a refresh, not a new aura, so no second thanks.
4. The thanks emote goes out from the timer.
5. Friendly nameplates show other players' buffs, and how far away they show (`/run print(GetCVar("nameplateMaxDistance"))`).
6. `UnitGroupRolesAssigned` returns TANK in an ordinary party, or Thorns never goes to a tank.
