-- GPL-3.0 with additional terms under section 7: README.md, "License".

local _, ns = ...
local L = ns.L

-- Every chat line as a noise and a report; the library prints "Boltgrip's Buffulator <noise>. <report>".
-- The noise has no end mark; each beat of the report ends in "!".
ns.voice = {
	-- Said once ever, the first time the next player to buff would flag you for PvP; argument: their name.
	flagged = { noise = L["clicks and whirs"],
		report = L["Caution! Buffing %s will flag you for PvP! To skip flagged players, clear Buff PvP-Flagged Players in Options, Jig Boltgrip's Toolkit, Buffulator!"] },
	-- Said once ever, out of combat, while Friendly Player Nameplates are off: players outside your group are
	-- read only through their nameplates, your target or your mouseover.
	plates = { noise = L["beeps twice"],
		report = L["Scanner range limited to your group and target! Turn on Always Show Nameplates and Friendly Player Nameplates, with Only Show Names, in Options, Nameplates, to scan everyone near you!"] },
}
