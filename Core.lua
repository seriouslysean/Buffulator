-- One macro buffs the next player who needs a buff of yours; buffs other players put on you are thanked
-- with an emote. The macro's text is rewritten out of combat; the player's press casts it.
local addonName, ns = ...
-- Set by the kit's work file, which the TOC loads before this one.
local toolkit = ns.toolkit
ns.L = LibStub("AceLocale-3.0"):GetLocale(addonName)
-- The buff tool's color in chat (standards, "Delivery").
ns.module = toolkit:NewModule(addonName, "WARLOCK")
-- A build handed to players: its log takes few lines, so no work is done for the others.
ns.TESTER = toolkit.IsTester(ns.module)
-- What a tagged build's log answers. The kit writes a label for a player's name, and runs only the listed watch events
-- (its docs/rules.md, "Tester build"). A release: how each cast ended, why a press held a player back and why the range
-- check stopped. A beta, those too: why nobody is offered, why there is no macro, each thanks and why one was held.
ns.module.releaseKeep = { ["held back"] = true, cast = true, ["fight cast result"] = true, ["range check failed"] = true }
ns.module.releaseWatch = { UNIT_SPELLCAST_SUCCEEDED = true, UNIT_SPELLCAST_FAILED = true, UNIT_SPELLCAST_FAILED_QUIET = true }
ns.module.testerKeep = { scan = true, ["macro not made"] = true, thanks = true, ["thanks held"] = true }
ns.module.short = "buff" -- the build line's name; the title's capitals alone would be "b"

-- Saved data upgrades, one function per step, in order (toolkit docs/rules.md, "Data"); none yet, as no save from
-- before schema 5 is kept.
local SCHEMA = 5

-- Saved data is read here only, once the game has loaded it; option defaults live with the options.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	-- ns.account keeps what is said once per account and the working log; ns.db is this character's options.
	ns.account, ns.db = toolkit:LoadSaved(ns.module, addonName .. "DB", { schema = SCHEMA,
		defaults = {}, character = addonName .. "CharDB", characterDefaults = ns.DEFAULTS })
	ns.InitSettings()
end)

toolkit:EventFrame(ns.module, {
	PLAYER_LOGIN = function()
		-- Defined inside Troubleshooting.lua's debug markers, which a working build and a tester build keep (kit docs/rules.md, "Tester build").
		if ns.StartWorkingLog then ns.StartWorkingLog() end
		ns.InitBuffs()
		ns.InitThanks()
	end,
})
