local _, ns = ...
local L = ns.L

-- Every voiced line as a noise and a report; the library prints "Boltgrip's Buffulator <noise>. <report>".
-- The noise has no end mark; each beat of the report ends in "!". The notice, the
-- game's side of it, ends the line in gray parentheses (toolkit decision 0146).
ns.voice = {
	-- Said once ever, the first time the next player to buff would flag you for PvP; arguments: their name and your enemies'
	-- side.
	flagged = { noise = L["buzzes"], report = L["Danger! %s is a target for the %s! Any aid makes you one too!"],
		notice = L["Buffing flagged players will flag you for PvP."] },
	-- Said once ever, out of combat, while Friendly Player Nameplates are off: players outside your group are
	-- read only through their nameplates, your target or your mouseover.
	plates = { noise = L["beeps twice"], report = L["Scanners clouded! Only your group and your target in focus!"],
		notice = L["Turn on Always Show Nameplates and Friendly Player Nameplates to see players outside your group."] },
}
