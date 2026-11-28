# Buffulator

Buff players who need it and thank those who buff you. A module of [Jig Boltgrip's Toolkit](https://github.com/seriouslysean/JigBoltgripToolkit).

## What it does

- **Buff Next**: set a key under Keybindings on the options page, or press Make on the Buff Next Macro row and put the macro on any action bar or controller bar. Each press buffs the next player who needs a buff of yours, at the best rank they can take. Someone who just buffed you comes first, then you and your group, then players around you. Buffing a stranger whose PvP is on turns yours on too: it is allowed by default, a chat line says so once the first time, and Buff PvP-Flagged Players in the options turns it off.
- **Who needs a buff**: one line under your portrait, out of combat only: your buff's icon and that player's name, in class color when Blizzard's Use Class Color for Names is on. If they just buffed you, their buff's icon shows first, dimmed, for 30 seconds. Tap or click the line to buff them, the same as Buff Next.
- **Players outside your group** are seen through their nameplates, your target or your mouseover: turn on Always Show Nameplates and Friendly Player Nameplates (Options, Nameplates) to see everyone around you. Without Always Show Nameplates, the game shows plates only in combat, so out of combat only your target has one.
- **Thanks**: on by default with `/thank`, an emote of your choice at a player when their buff lands on you, after a short delay, once for each buff a player gives you. It can be turned off in a party or a raid, and is skipped while you are away or stealthed.

Druid (Mark of the Wild, Thorns to you, your target or your group's tank), mage (Arcane Intellect) and priest (Fortitude, Divine Spirit, Shadow Protection). Each goes to anyone missing it; the options page has a switch for each buff your class casts, all on.

## Get started

```sh
git config core.hooksPath .githooks
scripts/check
```

## License

GPL-3.0.
