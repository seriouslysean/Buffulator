# Data

Both tables keep `schema`, the saved data's version.

## Account, `BuffulatorDB`

- The options, shared by every character.
- `pvpAsked`, `plateSettingsTold`, `macroMade`, `macroFullTold`: what has been said or made once.
- `characters`: how many characters were numbered for the log.
- `log`, `logLevel`: the log and the level it was kept at.

## Character, `BuffulatorCharDB`

- `characterSettings`: whether this character keeps its own options.
- `settings`: its own options, kept while that is off (toolkit decision 0144).
- `character`: the character's number in the log.

A working build's log names characters and players. A beta's and a release's write labels in place of them ([dev.md](dev.md), "Log").

## Wire

Buffulator sends nothing to other players' addons.
