# Development

## Setup

- `scripts/deploy-mac` copies the test build into the Mac's game (toolkit decision 0133). It refuses a linked `AddOns/Buffulator`.
- `/reload` picks up a copied change.
- Restart the game after adding or removing a file: the client keeps an addon's file list from launch and loads `Bindings.xml` by name, so a removed file warned "Couldn't open Interface/AddOns/Buffulator/Bindings.xml" at every `/reload` until a full restart (Steam Deck, 2026-11-26).
- A pre-push hook in the machine's own git config runs `scripts/check` at each push. Run it by hand first where there is none.

## Checks

- `scripts/check` runs every check, the toolkit's shared module check.
- The specs load the addon's real files against a stand-in client.
- They cannot see protected actions, state drivers, secret values failing a boolean test, or how a frame looks. Call work not seen in the client untested in game.

## Steam Deck

- `scripts/deploy-deck` copies the test build to the Deck (toolkit `docs/rules.md`, "Working build").

## Commands

Each also works as `/boltgrip buffulator <command>`.

- `/buffulator`: options.
- `/buffulator help`: every command.

## Log

- `/boltgrip log` shows each addon's run.
- The build sets the level (toolkit `docs/rules.md`, "Working build").

| Level | Lines |
|---|---|
| Release | The toolkit's own, the options and Blizzard's nameplate settings, and that the range check stopped |
| Beta | Those, each line Buffulator says in chat without the names in it, each press out of a fight, each cast out of a fight that landed, who a press held back, a scan that found nobody (one a minute at most), why the macro was not made, and each thanks or why one was held |
| Working | All of it, a scan at most every 10 seconds, the next buff, why your target is passed over, each darkening of the macro's icon, and what `Troubleshooting.lua` watches |

- `Troubleshooting.lua` loads only in a checkout or a test copy. It names the question each of its lines answers.
- The timing lines, written at logout by a test build, sum the scans (`scan`) and the refreshes (`refresh`: the scan, the line and the macro). `macro write` times each edit of the macro for a new list of buffs or a hand edit, most of them inside `refresh`. The two edits at a press are not in it.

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

Regenerate `Data/EmoteText.lua` with `tools/emotetext.py` after a client update or a change to the emotes in `Thanks.lua`; never edit it by hand. Its docstring has the two exports to download (`EmotesText`, `EmotesTextData`).

## Release

- CI runs `scripts/check`; a tag packages the addon with `.pkgmeta`, with `CHANGELOG.md` as the players' changelog.
