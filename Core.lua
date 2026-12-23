-- One macro buffs the next player who needs a buff of yours; buffs other players put on you are thanked
-- with an emote. The macro's text is rewritten out of combat; the player's press casts it.
local addonName, ns = ...
-- Set by the kit's work file, which the TOC loads before this one.
local toolkit = ns.toolkit
ns.L = LibStub("AceLocale-3.0"):GetLocale(addonName)
-- The buff tool's color in chat (kit docs/rules.md, "Delivery").
ns.module = toolkit:NewModule(addonName, "WARLOCK")
ns.module.short = "buff" -- the build line's name; the title's capitals alone would be "b"

-- No upgrade steps yet: no save from before this schema is kept.
local SCHEMA = 5

-- Saved data is read here only, once the game has loaded it; option defaults live with the options.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	-- ns.account keeps what is said once per account and the working log; ns.db is this character's options.
	ns.account, ns.db = toolkit:LoadSaved(ns.module, addonName .. "DB", { schema = SCHEMA, oldest = SCHEMA,
		defaults = {}, character = addonName .. "CharDB", characterDefaults = ns.DEFAULTS })
	ns.InitSettings()
	-- The working build's own events are set in Troubleshooting.lua, which no player's build loads.
	ns.toolkit:StartLog(ns.module, ns.account, { working = ns.workingEvents })
end)

toolkit:EventFrame(ns.module, {
	PLAYER_LOGIN = function()
		ns.InitBuffs()
		ns.InitThanks()
	end,
})
