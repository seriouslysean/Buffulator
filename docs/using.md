# Using Buffulator

- **Buff Next**: set a key under Keybindings on the options page, or put the Buffulator macro on any action bar or controller bar.
  - Buffulator makes it for you in General Macros, shared by every character, the first time you have a buff to give, out of combat; if you delete it, or your general macros were full, press Make on the Buffulator Macro row.
  - Each press buffs the next player who needs a buff of yours, at the best rank they can take. Its icon is that buff, or a minus sign while nobody needs one.
  - You come first for a buff you have none of, then someone who just buffed you, then your group, your target, then players around you; after those, a missing buff comes before a weaker rank or one about to run out, yours included; a player whose cast failed goes to the back of the line.
  - Arcane Intellect and Divine Spirit go to players with mana before warriors and rogues; Intellect (or Spirit) for Warriors and Rogues on the options page turns those two off.
  - Buffing a stranger whose PvP is on turns yours on too: it is allowed by default, a chat line says so once the first time, and Buff PvP-Flagged Players in the options turns it off.
- **Who needs a buff**: one line under your portrait, out of combat only: your buff's icon and that player's name, in class color when Blizzard's Use Class Color for Names is on. If they just buffed you, their buff's icon shows first, dimmed, for 30 seconds. Tap or click the line to buff them, the same as Buff Next.
- **Players outside your group** are seen through their nameplates, your target or your mouseover: turn on Always Show Nameplates and Friendly Player Nameplates (Options, Nameplates) to see everyone around you. Without Always Show Nameplates, the game shows plates only in combat, so out of combat only your target has one.
- **Thanks**: on by default with `/thank`, an emote of your choice at a player when their buff lands on you, after a short delay, once for each buff a player gives you. In a party or a raid it is off until you check Thank in a Party or Thank in a Raid, and it is skipped while you are away or stealthed.

Druid (Mark of the Wild, and Thorns to you and your group's tanks; neither to another druid, who casts their own), mage (Arcane Intellect), priest (Fortitude, Divine Spirit, Shadow Protection) and paladin (one of Blessing of Kings, Might or Wisdom for each player, by class, and Wisdom for your group's healer; a blessing of yours they already wear stays; Primary Blessing on the options page picks the one to give first). Each goes to anyone missing it; the options page has a switch for each buff your class casts, all on; a paladin's blessings share one.

## Bugs, Suggestions?

Found a weird bug, or just want to contribute? A log is saved while you play that contains information on the buffs that can help!

`_forever_\WTF\Account\<account>\SavedVariables\Buffulator.lua`

Send it through GitHub by [opening an issue](https://github.com/seriouslysean/Buffulator/issues), thanks!
