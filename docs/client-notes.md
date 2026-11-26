# Client notes

What the client does, as read in Blizzard's source (Gethe/wow-ui-source `forever`, d9c22e3) or seen in game. Nothing here is seen in game yet.

## Read in source

- A secure button with `type = "spell"` casts with `CastSpellByID(spell, unit)` and does not change your target (`Blizzard_FrameXML/SecureTemplates.lua`, `SECURE_ACTIONS.spell`).
- A party or raid unit token, `player` and `target` name a player a secure cast can reach. This module casts directly on those, and uses `/target`, `/cast`, then `/targetlasttarget` (or `/cleartarget`) for anyone else.
- `C_UnitAuras.GetAuraCasterGUID` names who put an aura on you; it is secret when unit auras are restricted (`UnitAuraDocumentation.lua`).
- `UNIT_AURA` lists new auras in `addedAuras` and refreshed ones in `updatedAuraInstanceIDs` (`UnitConstantsDocumentation.lua`, `UnitAuraUpdateInfo`).
- `C_ChatInfo.PerformEmote` has restrictions (`ChatInfoDocumentation.lua`); which ones apply to a built-in emote from a timer is test 4.

## To check in game

1. A player outside your group who buffs you is named (`GetAuraCasterGUID` on a stranger).
2. The key, bound to a controller button, fires in gamepad mode.
3. A player buffing you again shows as a refresh, not a new aura, so no second thanks.
4. The thanks emote goes out from the timer.
5. Friendly nameplates show other players' buffs, and how far away they show (`/run print(GetCVar("nameplateMaxDistance"))`).
6. `UnitGroupRolesAssigned` returns TANK in an ordinary party, or Thorns never goes to a tank.
7. A cast on a player outside your group through a nameplate or mouseover unit, with no `/target`. If it lands, `/target` and back is not needed for them.
8. A player outside your group at the edge of reach: if `/target` misses them, `/cast` lands on whoever you already have targeted. Check how often that happens before guarding against it.
