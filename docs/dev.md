# Development

## Setup

- `scripts/deploy-mac` copies the working build into the Mac's game (toolkit decision 0133). It refuses a linked `AddOns/Buffulator`.
- `/reload` picks up a copied change.
- Restart the game after adding or removing a file: the client keeps an addon's file list from launch and loads `Bindings.xml` by name, so a removed file warned "Couldn't open Interface/AddOns/Buffulator/Bindings.xml" at every `/reload` until a full restart (Steam Deck, 2026-11-26).
- Turn the hook on: `git config core.hooksPath .githooks`.

## Checks

- `scripts/check` runs every check, the toolkit's shared module check.
- The specs load the addon's real files against a stand-in client.
- They cannot see protected actions, state drivers, secret values failing a boolean test, or how a frame looks. Call work not seen in the client untested in game.

## Steam Deck

- `scripts/deploy-deck` copies the working build to the Deck (toolkit `docs/rules.md`, "Working build").

## Commands

Each also works as `/boltgrip buffulator <command>`.

- `/buffulator`: options.
- `/buffulator help`: every command.

## Development commands

- Type them in chat. `/buffulator help` lists them in a checkout. A beta or release has none.
- `/boltgrip log` shows each addon's run.
- The log records Blizzard's settings and the options at load, a scan at most every 10 seconds, each press with its cast result or error, each thanks, each camp benefit read, and why your target is passed over.
- The working build's timing lines, written at logout, sum the scans: `scan`, and its parts `scan auras`, `scan range` and `scan names`. The rest of `scan` is the other reads of each unit; the rest of `refresh`, the line and the macro. `macro write` times each edit of the macro for a new icon, most of them inside `refresh`. The two edits at a press are not in it.

## Working build

- Code between `--@debug@` and `--@end-debug@` runs in a checkout and in every beta and release, which are tester builds (toolkit `docs/rules.md`, "Tester build").
- A beta's log keeps the kit's own lines and only those `Core.lua` lists (`testerKeep` and the release's), and writes labels in place of names: why a press did nothing, how its cast ended, counts from a scan that found nobody (at most one a minute), why the macro was not made, and each thanks or why one was held.
- A release's log keeps the kit's own lines, how each cast ended, who a press held back and why the range check stopped (`releaseKeep`, `releaseWatch`; toolkit `docs/rules.md`, "Tester build").

## Seeding

Regenerate `Data/Seed.lua` with `tools/seed.py`; never edit it by hand. Its first line names the build.

1. Download the build's `SpellName`, `SpellLevels`, `SkillLineAbility`, `SpellMisc`, `SpellDuration` and `SpellEffect` CSV exports from wago.tools, as the script's docstring shows; never commit them.
2. Run `python3 -I tools/seed.py <folder> <build>`.
3. It refuses to drop or change an entry, or to add a `SHORT` or `SHIELDS` entry: check it, then add `--allow-changes`.

| Table | Source | Rule |
|---|---|---|
| `RANKS` | `SkillLineAbility`, `SpellName`, `SpellLevels` | For each buff's rank 1 (listed in `tools/seed.py`), every spell taught on the same skill line under the same name, ordered by `SpellLevels.BaseLevel` |
| `GROUP_RANKS` | the same tables | The same, from the rank 1 of the group buff that covers each buff |
| `SHORT` | `SpellMisc`, `SpellDuration` | Each buff that lasts less than the longest one. It refuses a buff whose ranks last different times or grow with level |
| `SHIELDS` | `SpellEffect` | Each buff whose every effect applies a damage shield (`Effect` 6, `EffectAura` 15). It refuses a rank with no effects |

## Release

- CI runs `scripts/check`; a tag packages the addon with `.pkgmeta`, with `CHANGELOG.md` as the players' changelog.
