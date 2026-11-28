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
| `/commend` | You commend Kindly on a job well done. | Jig commends you on a job well done. | Not in the chat menu lists |
| `/smile` | You smile at Kindly. | Jig smiles at you. | No, no |
| `/highfive` | You give Kindly a high five! | Jig gives you a high five! | No, no |
| `/flex` | You flex at Kindly. Oooooh so strong! | Jig flexes at you. Oooooh so strong! | Yes, no |
| `/roar` | You roar with bestial vigor at Kindly. So fierce! | Jig roars with bestial vigor at you. So fierce! | Yes, yes |
| `/praise` | You lavish praise upon Kindly. | Jig lavishes praise upon you. | No, no |

The last four are playful: no thanks addon or player thread found offers them for buff thanks, so they come unchecked, for the characters whose players want them. Their "They see" lines are from the game's `EmotesTextData` for build 1.60.1.71139; the "You see" lines follow the same rows.

`/praise` at nobody reads "Jig praises the Light.", which thanks no one, so when several players are thanked at once it is left out and another checked emote goes instead; with none left, no thanks goes out.

Left out for strangers: `/hug`, `/kiss`, `/love` and `/proud` read as personal; `/golfclap` (unimpressed) and `/kneel` (leaves you kneeling) read wrong; `/grin` ("wickedly") and `/wink` read as a leer; `/yw` says you did the helping.

On the options page, `/thank` comes first as the default, then the rest in the order of the game's own chat menu: its Emote list (`/wave`, `/bow`, `/applaud`, `/flex`, `/roar`, `/salute`), then its Voice Emote list (`/cheer`, `/nod`), then `/curtsey`, `/commend`, `/highfive`, `/praise` and `/smile`, which are in neither (`EmoteList` and `TextEmoteSpeechList`, `Blizzard_ChatFrameBase/Mainline/ChatEmoteConstants.lua`; kit `docs/options.md`, "Order and grouping"). The table above stays in best-fit order.

Labels are the game's own slash commands (`EMOTEnn_CMD1`), so they follow the player's language. Every official emote can be listed from `EMOTEnn_TOKEN` and `EMOTEnn_CMD1` up to `MAXEMOTEINDEX` (`Blizzard_ChatFrameBase/Mainline/ChatEmoteConstants.lua`); no API lists them.

Thanks are on by default with `/thank` alone checked, the game's default thank emote. Each thanks picks one checked emote at random, never the same one twice in a row. The delay is the player's choice of two ranges, Quick (2 to 4 seconds, the default; 1 to 3 felt instant in play) and Relaxed (3 to 5); each thanks draws its own time inside the range, so replies vary the way a person's would. The ranges follow how long a person takes: a simple visual reaction is about 190 to 220 ms and choosing adds 100 to 300 ms (BioNumbers 110799, after Laming 1968), noticing a new buff icon mid-play takes longer than a lab signal (an estimate), and typing `/ty` and Enter is five keys at an average 52 words a minute (Dhakal et al., CHI 2018), about 1.2 s.

When a buff lands, the thanks waits out the delay. Each further buff from another player restarts the wait, so a stream of buffs gets one thanks once it pauses, never more than 10 seconds after the first. One player gets the emote aimed at them; two or more get one emote at nobody, the game's own untargeted text ("Jig thanks everyone.", "Jig bows down graciously."). Each player counts as thanked until the buff they gave would run out (a 30-minute Fortitude means 30 minutes), so a refresh cycle gets one thanks. Dying clears that, since it takes every buff off. The 10-second limit is a guess to check in a busy hub.
