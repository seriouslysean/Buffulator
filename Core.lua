-- GPL-3.0 with additional terms under section 7: README.md, "License".

-- One macro buffs the next player who needs a buff of yours; buffs other players put on you are thanked
-- with an emote. The macro's text is rewritten out of combat; the player's press casts it.
local addonName, ns = ...
-- The libraries, looked up once: LibStub names each by its major version.
local toolkit = LibStub("JigBoltgripToolkit-1.0")
ns.toolkit = toolkit
ns.L = LibStub("AceLocale-3.0"):GetLocale(addonName)
-- The buff tool's color in chat (standards, "Delivery").
ns.module = toolkit:NewModule(addonName, "WARLOCK")
ns.module.short = "buff" -- the build line's name; the title's capitals alone would be "b"

-- Saved data upgrades, one function per step, in order (toolkit docs/standards.md, "Data").
local SCHEMA = 4
local MIGRATIONS = {
	-- Thanks became opt-in and the one emote became a set: earlier builds saved the old defaults.
	function(db)
		db.thank = nil
		if type(db.emote) == "string" then
			db["emote" .. db.emote] = true
		end
		db.emote = nil
		if type(db.thankDelay) ~= "string" then
			db.thankDelay = nil
		end
	end,
	-- Thanks in a party became opt-in: earlier builds saved the old default.
	function(db)
		db.thankInParty = nil
	end,
	-- The three delay choices became two.
	function(db)
		db.thankDelay = nil
	end,
	-- Thanks became on by default: earlier builds saved the old default.
	function(db)
		db.thank = nil
	end,
}

-- Saved data is read here only, once the game has loaded it; option defaults live with the options.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	ns.db = toolkit:LoadSaved(ns.module, addonName .. "DB", { schema = SCHEMA, migrations = MIGRATIONS,
		defaults = ns.DEFAULTS })
	ns.InitSettings()
end)

toolkit:EventFrame(ns.module, {
	PLAYER_LOGIN = function()
		-- Working builds only: Troubleshooting.lua defines it inside its debug markers (docs/standards.md, "Working build").
		if ns.StartWorkingLog then ns.StartWorkingLog() end
		ns.InitBuffs()
		ns.InitThanks()
	end,
})
