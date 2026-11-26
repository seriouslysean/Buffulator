-- One key buffs the next player who needs a buff of yours; buffs other players put on you are thanked with
-- an emote. Casting is a secure button pressed by the player's key, set up just before each press.
local addonName, ns = ...
-- The libraries, looked up once: LibStub names each by its major version.
ns.toolkit = LibStub("JigBoltgripToolkit-1.0")
ns.L = LibStub("AceLocale-3.0"):GetLocale(addonName)
local L = ns.L

ns.title = C_AddOns.GetAddOnMetadata(addonName, "Title")
ns.device = { addon = addonName, title = ns.title, class = "WARLOCK" } -- the buff tool's color (standards, "Delivery")

ns.BUTTON_NAME = addonName .. "Button"
ns.BINDING = "CLICK " .. ns.BUTTON_NAME .. ":LeftButton"
_G["BINDING_NAME_" .. ns.BINDING] = L["Buff Next Player"]

-- Values the client may hide from addons in combat and instances (toolkit standards, "Resilience").
local issecret = issecretvalue or function()
	return false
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
local SCHEMA = 0
local MIGRATIONS = {}

-- Saved data is read here only, once the game has loaded it; option defaults live with the options.
EventUtil.ContinueOnAddOnLoaded(addonName, function()
	EnhanceOScannerDB = EnhanceOScannerDB or {}
	local db = EnhanceOScannerDB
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
	ns.InitBuffs()
	ns.InitThanks()
end)
