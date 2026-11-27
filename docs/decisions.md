# Decisions

Buffulator's own choices, grouped by kind, so each can be revisited with its reasons in hand. Choices that hold for every toolkit module are in the toolkit's [docs/decisions.md](https://github.com/seriouslysean/JigBoltgripToolkit/blob/main/docs/decisions.md). Each entry gives the decision, why (with its data), what was rejected and what would reopen it. The detail lives in the doc the entry points to.

## Scope

- **One job: see, buff, thank** (2026-11-26):
  - **Decision:** a line naming who needs a buff of yours, one press that buffs them at the rank they can take, and an emote for players who buff you. Nothing else.
  - **Why:** the owner's three asks: "I need a way to know who needs a buff and to buff back that fits in with wow's ui/ux"; "Can we auto rank to the highest a person is allowed to get?"; "an emote to thank is fine". Owner: "Create it, my list only".
  - **Reopen if:** the owner adds a job.
- **Anyone nearby, from the start** (2026-11-26): the need scan covers you, your group, your target, your mouseover and players with friendly nameplates. Owner: "Anyone nearby from the start".
- **Name** (2026-11-26): Buffulator. Owner: "What about just Buffulator", then "Yeah". Rejected: Enhance-o-Scanner (the first build's name), and names about anything but seeing buffs. Owner: "the goal is a device to let the user see the buffs and be aware of them".

## Buffing

- **One press, one cast, never on its own** (2026-11-26, [client-notes.md](client-notes.md)):
  - **Decision:** Buff Next casts only when the player presses it. Group members, you and your target are cast on directly; anyone else through `/targetexact`, the cast, then `/cleartarget`.
  - **Why:** casting needs a hardware press. Owner: "It isn't taking over anything, but should purely be additive and not get in the way."
  - **Rejected:** casting on a timer or an event (the game refuses it).
- **Buff Next is a secure button, a key binding and a `/click` macro** (2026-11-27, `6251afb`):
  - **Decision:** the button holds the macro text, set out of combat. A Keybindings row presses it, and the Buff Next Macro [Make] row makes a one-line `/click` character macro for any bar. The macro's icon still follows the buff.
  - **Why:** every press-to-act module offers both, the same way (toolkit decision "Actions"). Owner: "Both, the same way".
  - **Rejected:** the character macro whose whole text was rewritten (`56ee88c`; owner then: "I think the macro makes the most sense right now considering our goals"), now replaced. A raised controller key (`c1061e1`; owner: "This isn't the same as fishing").
  - **Reopen if:** [client-notes.md](client-notes.md) checks 17 to 19 fail on the Deck.
- **Rank: the best one they can take** (2026-11-26, [data.md](data.md)): the highest rank you know whose learn level is no more than 10 above theirs. A player whose level is unknown is passed over, never offered the top rank (`93cd6d2`). From the owner's report: a level 29 druid's top Mark of the Wild fails on players under 10.
- **PvP-flagged strangers: buffed by default, told once** (2026-11-27, `afaf8a7`, `cairn:5rkag`):
  - **Decision:** Buff PvP-Flagged Players is on by default. The first time the next player would flag you, one chat line says so before the press and names the setting. Turned off, flagged strangers are skipped while you are unflagged. Group members are always buffed.
  - **Why:** Owner: "PvP servers are essentially always on"; "Just make sure it allows buffing by default"; on the warning: "I think the first time it happens we log a chat message and point them to the settings maybe?", then "Plain text line".
  - **Rejected:**
    - Skipping flagged strangers by default.
    - A one-time Yes/No dialog (`7efed80`): it sets the controller's bindings tainted (toolkit decision "`StaticPopup_Show` banned").
    - A chat link that opens the options: an addon link runs addon code, and opening Settings from there is the same taint.
  - **Reopen if:** a safe way to open Settings from a link is proven on the Deck.

## Thanks

- **On by default, `/thank` alone** (2026-11-27, `bcabf00`):
  - **Decision:** Thank Players Who Buff You starts on with only `/thank` checked. Party and raid thanks start off.
  - **Why:** Owner: "Buff pvp, and thank with the default thank emote should be the default". Earlier, party: "Party should be off by default".
  - **Rejected:** thanks off by default (owner, 2026-11-26: "The thank needs to be off by default"), replaced by the decision above. The toolkit's rule that anything speaking for the player starts off; the owner's call overrides it here.
- **Emotes: checkboxes, picked at random** (2026-11-26, [emotes.md](emotes.md)):
  - **Decision:** eight game emotes, each a checkbox labeled with the game's own slash command. Each thanks picks one checked emote at random, never the same twice in a row. On the page: `/thank` first, then the game's chat-menu order.
  - **Why:** Owner: "I do like the multi select option if we could organize and design them properly and choose randomly"; "I'd rather show and allow organizing them better with in game strings". The order follows the toolkit's options standard (owner: "Collaborate with all the addon agents").
  - **Rejected:** a dropdown (it breaks the controller; toolkit decision on dropdowns). Typed emote names ("prone to error and I don't like that"). Several checkboxes across one row (no Blizzard control for it).
  - **Reopen if:** Blizzard's controls gain a several-across checkbox row, or a custom `/me` thanks is wanted (the emote test button is still open).
- **Delay: Quick 1 to 3 s, Relaxed 3 to 5 s** (2026-11-26, [emotes.md](emotes.md)):
  - **Why:** a person needs about 0.2 to 0.5 s to react and choose, and about 1.2 s to type `/ty` and Enter (sources in emotes.md). Owner: "I also want to think about a jitter in response times"; "We may only need two"; "Quick 1-3 is good, relaxed should be 3-5 probably".
  - **Rejected:** a fixed delay, and three choices.
- **Many buffs, one thanks** (2026-11-26, [emotes.md](emotes.md)):
  - **Decision:** each new buff restarts the wait, up to 10 s after the first. One player gets the emote aimed at them; two or more get one emote at nobody, with the same random pick.
  - **Why:** Owner: "If we get multiples in N time do a generic non targets emote?"; "buffs within n time reset the timer to thank, then you hit everyone with a thanks"; "We emote to a specific unit, and without a selection it just happens".
  - **Rejected:** a cap on thanks ("I don't know about a cap, that feels weird"), and preferring `/thank` for groups ("That's not for you to decide").
  - **Reopen if:** the 10 s limit is wrong in a busy hub (a guess to check).
- **Once per buff** (2026-11-26): a player counts as thanked until the buff they gave runs out; your death clears it. Owner: "once a minute is still annoying imo"; "Individuals should get a time equivalent to their buff time applied, unless the player dies or something?"
- **Not while away or stealthed** (2026-11-27, `bb440df`): a thanks is dropped while you are AFK or stealthed. Combat still thanks. Owner: "Combat seems ok to me, no afk, stealth seems ok but better to avoid it". Rejected: a setting for it.

## Open questions

The overnight review's questions still with the owner: skip a player after a failed cast, rebuff early, a voiced macro line, the macro on mouse and keyboard, full character macros, a fail-closed stranger macro.
