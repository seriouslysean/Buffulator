-- One macro buffs the next player who needs a buff of yours; buffs other players put on you are thanked
-- with an emote. The macro's text is rewritten out of combat; the player's press casts it.
local addonName, ns = ...
-- The libraries, looked up once: LibStub names each by its major version.
ns.toolkit = LibStub("JigBoltgripToolkit-1.0")
ns.L = LibStub("AceLocale-3.0"):GetLocale(addonName)

ns.title = C_AddOns.GetAddOnMetadata(addonName, "Title")
ns.device = { addon = addonName, title = ns.title, class = "WARLOCK" } -- the buff tool's color (standards, "Delivery")

-- Values the client may hide from addons in combat and instances (toolkit standards, "Resilience").
local issecret = issecretvalue or function()
	return false
end
function ns.Hidden(value)
	return issecret(value)
end
function ns.Readable(value)
	return value ~= nil and not issecret(value)
end

-- A line in the working build's log while it is logging, nothing in a release (toolkit lib:Trace).
function ns.Trace(line)
	if ns.module then
		ns.toolkit:Trace(ns.module, line)
	end
end

-- Saved data upgrades, one function per step, in order (toolkit docs/standards.md, "Data").
local SCHEMA = 3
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
}

-- Saved data is read here only, once the game has loaded it; option defaults live with the options.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	BuffulatorDB = BuffulatorDB or {}
	local db = BuffulatorDB
	for step = (db.schema or 0) + 1, SCHEMA do
		MIGRATIONS[step](db)
	end
	db.schema = SCHEMA
	for key, value in pairs(ns.DEFAULTS) do
		if db[key] == nil then
			db[key] = value
		end
	end
	ns.db = db
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
	ns.InitSettings()
	--@debug@
	ns.toolkit:WatchEvents(ns.module, events)
	--@end-debug@
	-- Working builds only: Troubleshooting.lua defines it inside its debug markers (docs/standards.md, "Working build").
	if ns.StartWorkingLog then ns.StartWorkingLog() end
	ns.InitBuffs()
	ns.InitThanks()
end)
