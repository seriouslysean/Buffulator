# Data

## Saved data

| Table | Holds |
|---|---|
| `BuffulatorDB` (account) | Schema, options a new character starts from (`newCharacter`), what has been said or made once (`pvpAsked`, `plateSettingsTold`, `macroMade`, `macroFullTold`), how many characters were numbered (`characters`), and the log (`devLog`, `watch`) |
| `BuffulatorCharDB` (per character) | Schema, options, and the character's number in the log (`character`) |

A working build's log names characters and players. A tester build's log writes labels in place of them ([dev.md](dev.md), "Working build"); none of its lines names a player.

## Wire

Buffulator sends nothing to other players' addons.
