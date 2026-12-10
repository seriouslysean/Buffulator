# Buffulator

[![CurseForge](https://img.shields.io/badge/CurseForge-Buffulator-F16436?logo=curseforge&logoColor=white)](https://www.curseforge.com/wow/addons/buffulator)
[![Version](https://img.shields.io/github/v/tag/seriouslysean/Buffulator?label=version&sort=semver)](https://github.com/seriouslysean/Buffulator/releases)
[![GitHub stars](https://img.shields.io/github/stars/seriouslysean/Buffulator?style=social)](https://github.com/seriouslysean/Buffulator)

Ever lose a buff in a crowd, or forget who just buffed you? Buffulator finds who needs yours, buffs them one press at a time, and thanks whoever buffs you back.

> The name's Jig Boltgrip! I make gadgets to make my life easier. Why, you ask? It's simple. I may be smart, but I'm a warrior at heart. Every second saved is another for smashing!

## Features

- **Buff Next**: one press buffs the next player who needs a buff of yours, at the best rank they can take.
  - Bind a key under Keybindings, or put the Buffulator macro on any bar; it is made for you in General Macros.
  - Its icon is the buff it will cast, or a minus sign while nobody needs one.
- **Who goes first**:
  1. Someone who just buffed you, even out of sight.
  2. You, for a buff you have none of.
  3. The player already on the line, until their buff lands.
  4. Your group, then your target, then players around you.
  - A missing buff comes before a weaker rank or one about to run out.
  - Players with mana get Arcane Intellect and Divine Spirit before warriors and rogues.
  - A player your cast failed on goes to the back.
- **The line under your portrait**: the next player's name and your buff, out of combat. Tap or click it to buff them.
  - Someone who just buffed you shows their buff's icon first, dimmed, for 30 seconds.
- **Players outside your group**: seen through their nameplates, your target and your mouseover. Turn on Always Show Nameplates and Friendly Player Nameplates (Options, Nameplates) to see everyone around you.
- **Thanks**: an emote at a player when their buff lands on you, once for each buff.
- **Buffs**:
  - **Druid**: Mark of the Wild; Thorns to you and your group's tanks. Neither to another druid.
  - **Mage**: Arcane Intellect.
  - **Priest**: Fortitude, Divine Spirit, Shadow Protection.
  - **Paladin**: one blessing for each player, by class; Wisdom for your group's healer. A blessing of yours they wear stays.

## Settings

You'll find these under AddOns, in Jig Boltgrip's Toolkit.

- **Buffs**: a switch for each buff your class casts; a paladin's blessings share one.
- **Primary Blessing**: the blessing to give first.
- **Intellect (or Spirit) for Warriors and Rogues**: on by default, after players with mana; off, never.
- **Buff PvP-Flagged Players**: on by default. Buffing a stranger whose PvP is on turns yours on too; a chat line says so the first time.
- **Show Who Needs a Buff**: the line under your portrait.
- **Buffulator Macro**: Make puts the macro back in General Macros.
- **Thank Players Who Buff You**: on by default, with `/thank`. Skipped while you are away or stealthed.
  - **Thank in a Party**, **Thank in a Raid**: off until checked.
  - **Thank Delay**: Quick or Relaxed.
  - The emotes a thanks picks from at random.

## Install

Get it from [CurseForge](https://www.curseforge.com/wow/addons/buffulator), or download the latest [release](https://github.com/seriouslysean/Buffulator/releases) and put the `Buffulator` folder in the game's `Interface/AddOns` folder.

## Bugs, Suggestions?

Open an issue on [GitHub](https://github.com/seriouslysean/Buffulator/issues) and attach your log.

`_forever_\WTF\Account\<account>\SavedVariables\Buffulator.lua`

Part of [Jig Boltgrip's Toolkit](https://github.com/seriouslysean/JigBoltgripToolkit).
