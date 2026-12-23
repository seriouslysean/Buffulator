# Voice

Voiced lines show Buffulator at work. Each opens "Boltgrip's Buffulator", then a noise.

## Lines

Every line lives in `Voice.lua`.

- "Boltgrip's Buffulator buzzes. Danger! Kindly is a target for the Horde! Any aid makes you one too!", then in grey "Buffing flagged players will flag you for PvP.": once ever, the first time the next player to buff would flag you. The side is the one opposite yours (`FACTION_ALLIANCE`, `FACTION_HORDE`).
- "Boltgrip's Buffulator beeps twice. Scanners clouded! Only your group and your target in focus!", then in grey "Other players are only seen while their nameplates are shown.": once ever, out of combat, while those nameplates are off.

## Plain lines

Not voiced: the kit's plain line, for what a press of Create did.

- "Buffulator macro created in General Macros. Drag it to an action bar."
- "Your general macros are full. Delete one, then press Create in Options, AddOns, Jig Boltgrip's Toolkit, Buffulator.", with "Your general macros are full." in the error area: once when the macro is first made, and on every press of Create.
- "Buffulator is already in your macros."
- The game's `ERR_NOT_IN_COMBAT` for Create in a fight.

## Rules

- Speak only of the world. Put the game's side of it in the grey line after (toolkit decision 0141).
- Print the grey line only when its voiced line was said.
- The noise has no end mark; each beat of the report ends in "!".
