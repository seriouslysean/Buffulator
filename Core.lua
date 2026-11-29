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
-- A build handed to players: its log takes few lines, so no work is done for the others.
ns.TESTER = toolkit.IsTester(ns.module)
-- What a tester build's log answers: why a press did nothing, why nobody is offered, why there is no macro. The kit
-- writes a label for a player's name, and runs only the listed watch events (its docs/standards.md, "Tester build").
ns.module.testerKeep = { ["held back"] = true, cast = true, scan = true, ["macro not made"] = true }
ns.module.testerWatch = { UNIT_SPELLCAST_SUCCEEDED = true, UNIT_SPELLCAST_FAILED = true, UNIT_SPELLCAST_FAILED_QUIET = true }
ns.module.short = "buff" -- the build line's name; the title's capitals alone would be "b"

-- Saved data upgrades, one function per step, in order (toolkit docs/standards.md, "Data").
local SCHEMA = 5

-- An option of the page: the defaults' keys and one checkbox per buff and per emote (Settings.lua).
local function IsOption(key)
	return ns.DEFAULTS[key] ~= nil or key:find("^buff%u") ~= nil or key:find("^emote%u") ~= nil
end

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
	-- Options moved to each character, as characters thank and buff differently; the account's options become
	-- the start for every character's first load.
	function(db)
		db.newCharacter = db.newCharacter or {}
		for key, value in pairs(db) do
			if type(key) == "string" and IsOption(key) then
				db.newCharacter[key] = value
			end
		end
		for key in pairs(db.newCharacter) do
			db[key] = nil
		end
	end,
}

-- Saved data is read here only, once the game has loaded it; option defaults live with the options.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	local firstLoad = _G[addonName .. "CharDB"] == nil
	-- ns.account keeps what is said once per account and the working log; ns.db is this character's options.
	ns.account, ns.db = toolkit:LoadSaved(ns.module, addonName .. "DB", { schema = SCHEMA, migrations = MIGRATIONS,
		defaults = {}, character = addonName .. "CharDB", characterDefaults = ns.DEFAULTS })
	if firstLoad then
		for key, value in pairs(ns.account.newCharacter or {}) do
			ns.db[key] = value
		end
	end
	ns.InitSettings()
end)

toolkit:EventFrame(ns.module, {
	PLAYER_LOGIN = function()
		-- Defined inside Troubleshooting.lua's debug markers, which a working build and a tester build keep (kit docs/standards.md).
		if ns.StartWorkingLog then ns.StartWorkingLog() end
		ns.InitBuffs()
		ns.InitThanks()
	end,
})
