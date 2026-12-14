# Voice

Voiced lines show Buffulator at work. Each opens "Boltgrip's Buffulator", then a noise.

## Lines

Every line lives in `Voice.lua`.

- "Boltgrip's Buffulator buzzes. Caution! Buffing Kindly will flag you for PvP! Disable the "Buff PvP-Flagged Players" setting to skip flagged players!": once ever, the first time the next player to buff would flag you.
- "Boltgrip's Buffulator beeps twice. Scanning range limited to your group, target and mouseover! Please enable the "Always Show Nameplates" and "Friendly Player Nameplates" settings!": once ever, out of combat, while those nameplates are off.

## Plain lines

Not voiced: the kit's plain line, for what a press of Make did.

- "Buffulator macro created in General Macros. Drag it to an action bar."
- "Your general macros are full. Delete one, then press Make in Options, Jig Boltgrip's Toolkit, Buffulator.", with "Your general macros are full." in the error area: once when the macro is first made, and on every press of Make.
- "Buffulator is already in your macros."
- The game's `ERR_NOT_IN_COMBAT` for Make in a fight.

## Rules

- Name a setting by its options label, the game's own where it is Blizzard's (`UNIT_NAMEPLATES_AUTOMODE`, `UNIT_NAMEPLATES_SHOW_FRIENDS`).
- The noise has no end mark; each beat of the report ends in "!".
