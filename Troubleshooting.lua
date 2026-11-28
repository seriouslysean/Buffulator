-- GPL-3.0 with additional terms under section 7: README.md, "License".

local _, ns = ...

--@debug@
-- A checkout turns on the toolkit's working-build helpers and keeps a log of what the addon did: each
-- buff that landed on you, each scan, each press and what came of it (the toolkit's Trace). Stripped from releases.

-- Blizzard's settings that decide who the scan can see or how the line looks, by log key.
local CVARS = {
	always_show = "nameplateShowAll",
	friendly_plates = "nameplateShowFriendlyPlayers",
	only_names = "nameplateShowOnlyNameForFriendlyPlayerUnits",
	class_color = "nameplateUseClassColorForFriendlyPlayerUnitNames",
	plate_distance = "nameplateMaxDistance",
	friendly_names = "UnitNameFriendlyPlayerName",
}
local CVAR_KEYS = {}
for key, cvar in pairs(CVARS) do
	CVAR_KEYS[cvar] = key
end

-- A saved option's name as a log key: showNeed is show_need, emoteNOD is emote_nod.
local function LogKey(name)
	return (name:gsub("(%l)(%u)", "%1_%2"):lower())
end

-- Every Blizzard setting above and every saved option of ours, once per load, so a log says what was on.
local function TraceSettings()
	local fields = {}
	local keys = {}
	for key in pairs(CVARS) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	for _, key in ipairs(keys) do
		fields[#fields + 1] = key
		fields[#fields + 1] = C_CVar.GetCVar(CVARS[key])
	end
	ns.toolkit:Trace(ns.module, "game settings", unpack(fields))
	wipe(fields)
	wipe(keys)
	for name, value in pairs(ns.db) do
		local kind = type(value)
		if (kind == "boolean" or kind == "number" or kind == "string") and not name:find("^devLog") then
			keys[#keys + 1] = name
		end
	end
	table.sort(keys)
	for _, name in ipairs(keys) do
		fields[#fields + 1] = LogKey(name)
		fields[#fields + 1] = ns.db[name]
	end
	ns.toolkit:Trace(ns.module, "options", unpack(fields))
end

-- What a press led to: the cast's result and any red error text in the few seconds after it (out of range,
-- line of sight, a stronger buff already on them). The press is a /click, a key or a tap on the line.
local PRESS_WINDOW = 3
local pressedAt
local function Pressed()
	return pressedAt and GetTime() - pressedAt < PRESS_WINDOW
end

local function TracePress(_, _, down)
	if down then
		return
	end
	pressedAt = GetTime()
	local need = ns.CurrentNeed()
	ns.toolkit:Trace(ns.module, "press", "name", need and need.name, "buff", need and need.buff.key,
		"spell", need and need.spellID, "unit", need and need.unit, "why", need and need.why,
		"shown_s", need and need.shownAt and math.floor(GetTime() - need.shownAt))
end

local function TraceCast(result)
	return function(unit, _, spellID)
		if unit == "player" and Pressed() then
			ns.toolkit:Trace(ns.module, "cast", "result", result,
				"spell", ns.toolkit.Readable(spellID) and spellID or "hidden")
		end
	end
end

-- The bar macro casts without a press of the button, so its cast is read from the game.
local function TraceSent(unit, target, _, spellID)
	local need = ns.CurrentNeed()
	if unit ~= "player" or not need or not ns.toolkit.Readable(spellID) or spellID ~= need.spellID then
		return
	end
	if not Pressed() then
		ns.toolkit:Trace(ns.module, "bar cast", "name", need.name, "spell", spellID, "unit", need.unit, "why", need.why,
			"target", ns.toolkit.Readable(target) and target or "hidden")
	end
	pressedAt = GetTime()
end

function ns.StartWorkingLog()
	ns.toolkit:StartLog(ns.module, ns.account, {
		UNIT_SPELLCAST_SENT = TraceSent,
		CVAR_UPDATE = function(cvar, value)
			local key = CVAR_KEYS[cvar]
			if key then
				ns.toolkit:Trace(ns.module, "game setting changed", "name", key, "value", value)
			end
		end,
		UNIT_SPELLCAST_SUCCEEDED = TraceCast("succeeded"),
		UNIT_SPELLCAST_FAILED = TraceCast("failed"),
		UNIT_SPELLCAST_FAILED_QUIET = TraceCast("failed_quiet"),
		UI_ERROR_MESSAGE = function(_, message)
			if Pressed() then
				ns.toolkit:Trace(ns.module, "cast error", "message", message)
			end
		end,
	})
	TraceSettings()
	-- After Blizzard's own click handler, so the press itself is untouched.
	_G[ns.BUTTON_NAME]:HookScript("OnClick", TracePress)
end

-- Test of an open question (docs/client-notes.md): whether custom emote text may go out from a timer, with
-- no key press. Labeled as a test, since players nearby see it.
local TEST_EMOTE_DELAY = 3
table.insert(ns.commands, { action = "emotetest", troubleshooting = true, label = "Test Custom Emote", button = "Send",
	description = "Send a test custom emote in 3 seconds",
	run = function()
		C_Timer.After(TEST_EMOTE_DELAY, function()
			local ok, problem = pcall(SendChatMessage, "Test emote from Buffulator, please ignore.", "EMOTE")
			ns.toolkit:Trace(ns.module, "emote test", "ok", ok, "error", problem)
		end)
	end })
--@end-debug@
