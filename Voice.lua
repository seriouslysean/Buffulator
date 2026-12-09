-- GPL-3.0 with additional terms under section 7: README.md, "License".

local _, ns = ...
local L = ns.L

-- Every chat line as a noise and a report; the library prints "Boltgrip's Buffulator <noise>. <report>".
-- The noise has no end mark; each beat of the report ends in "!".
ns.voice = {
	-- Said once ever, the first time the next player to buff would flag you for PvP; argument: their name. The setting is
	-- its own options label.
	flagged = { noise = L["buzzes"],
		report = L["Caution! Buffing %s will flag you for PvP! Disable the \"%s\" setting to skip flagged players!"]
			:format("%s", L["Buff PvP-Flagged Players"]) },
	-- Said once ever, out of combat, while Friendly Player Nameplates are off: players outside your group are
	-- read only through their nameplates, your target or your mouseover.
	plates = { noise = L["beeps twice"],
		report = L["Scanning range limited to your group, target and mouseover! Please enable the \"%s\" and \"%s\" settings!"]
			:format(UNIT_NAMEPLATES_AUTOMODE, UNIT_NAMEPLATES_SHOW_FRIENDS) },
}
