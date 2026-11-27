# Thanks emotes

The emotes Buffulator offers for thanks, best fit first, from the text each shows aimed at a player and whether it animates (Forever 1.60.1.71139 game tables, `EmotesText` and `EmotesTextData`; not yet watched in game).

| Emote | You see | They see | Animation, voice line |
|---|---|---|---|
| `/thank` | You thank Kindly. | Jig thanks you. | Yes, yes |
| `/bow` | You bow before Kindly. | Jig bows before you. | Yes, no |
| `/salute` | You salute Kindly with respect. | Jig salutes you with respect. | Yes, no |
| `/cheer` | You cheer at Kindly. | Jig cheers at you. | Yes, yes |
| `/applaud` | You applaud at Kindly. Bravo! | Jig applauds at you. Bravo! | Yes, yes |
| `/wave` | You wave at Kindly. | Jig waves at you. | Yes, no |
| `/nod` | You nod at Kindly. | Jig nods at you. | Yes, yes |
| `/curtsey` | You curtsey before Kindly. | Jig curtsies before you. | The bow animation, no |

Left out for strangers: `/hug`, `/kiss`, `/love` and `/proud` read as personal; `/flex` ("Oooooh so strong!"), `/golfclap` (unimpressed) and `/kneel` (leaves you kneeling) read wrong; `/yw` says you did the helping.

Labels are the game's own slash commands (`EMOTEnn_CMD1`), so they follow the player's language. Every official emote can be listed from `EMOTEnn_TOKEN` and `EMOTEnn_CMD1` up to `MAXEMOTEINDEX` (`Blizzard_ChatFrameBase/Mainline/ChatEmoteConstants.lua`); no API lists them.

Each thanks picks one ticked emote at random, never the same one twice in a row. The delay is the player's choice of three ranges (Right Away 0.5 to 1.5 seconds, After a Moment 2 to 4, A Little Later 5 to 8); each thanks draws its own time inside the range, so replies vary the way a person's would.
