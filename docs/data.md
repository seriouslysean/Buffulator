# Data

## Account, `BuffulatorDB`

- `schema`: the saved data's version.
- `pvpAsked`, `plateSettingsTold`, `macroMade`, `macroFullTold`: what has been said or made once.
- `characters`: how many characters were numbered for the log.
- `devLog`, `watch`: the log.

## Character, `BuffulatorCharDB`

- `schema`: the saved data's version.
- The options.
- `character`: the character's number in the log.

A working build's log names characters and players. A tester build's log writes labels in place of them ([dev.md](dev.md), "Working build"); none of its lines names a player.

## Wire

Buffulator sends nothing to other players' addons.
