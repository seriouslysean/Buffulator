local _, ns = ...

--@debug@
-- A checkout turns on the toolkit's working-build helpers and keeps a log of what the addon did: each
-- buff that landed on you, each scan, each press and what came of it (the toolkit's Trace). A tagged build keeps this block
-- (kit docs/rules.md, "Tester build"): its log takes only the lines Core.lua lists, a release's fewer than a beta's, so
-- the work for the others is not done there.

-- Blizzard's settings that decide who the scan can see or how the line looks; the kit logs them with our options below
-- (its docs/rules.md, "Tester build").
ns.module.stateCVars = { "nameplateShowAll", "nameplateShowFriendlyPlayers", "nameplateShowOnlyNameForFriendlyPlayerUnits",
	"nameplateUseClassColorForFriendlyPlayerUnitNames", "nameplateMaxDistance", "UnitNameFriendlyPlayerName" }
local STATE_CVARS = {}
for _, cvar in ipairs(ns.module.stateCVars) do
	STATE_CVARS[cvar] = true
end

-- A saved option's name as a log key: showNeed is show_need, emoteBOW is emote_bow.
local function LogKey(name)
	return (name:gsub("(%l)(%u)", "%1_%2"):lower())
end

-- Every option on the page and its value, in the page's order; nothing else in the saved data is an option.
function ns.module.state()
	local fields = {}
	for _, name in ipairs(ns.optionKeys) do
		fields[#fields + 1] = LogKey(name)
		fields[#fields + 1] = tostring(ns.db[name])
	end
	return unpack(fields)
end

-- What a press led to: the result of a cast of its spell and any red error text in the few seconds after it (out of
-- range, line of sight, a stronger buff already on them). The press is a /click, a key or a tap on the line. One with
-- nobody to buff casts nothing, so it has no result to look for.
local PRESS_WINDOW = 3
local pressedAt, pressedSpell
local function Pressed()
	return pressedAt and GetTime() - pressedAt < PRESS_WINDOW
end

local function TracePress(_, _, down)
	if down then
		return
	end
	local need = ns.CurrentNeed()
	if need then
		pressedAt, pressedSpell = GetTime(), need.spellID
	end
	ns.toolkit:Trace(ns.module, "press", "name", need and need.name, "buff", need and need.buff.key,
		"spell", need and need.spellID, "unit", need and need.unit, "why", need and need.why,
		"shown_s", need and need.shownAt and math.floor(GetTime() - need.shownAt))
end

local function TraceCast(result)
	return function(unit, _, spellID)
		-- In a fight, a cast of a spell on the fight's list. A press there has no spell of its own to match.
		if unit == "player" and ns.FightCastSet() and InCombatLockdown() then
			if ns.toolkit.Readable(spellID) and ns.FightSpell(spellID) then
				ns.toolkit:Trace(ns.module, "fight cast result", "result", result, "spell", spellID)
			end
			return
		end
		if unit == "player" and Pressed() and ns.toolkit.Readable(spellID) and spellID == pressedSpell then
			ns.toolkit:Trace(ns.module, "cast", "result", result, "spell", spellID)
			-- The press has its cast; the same spell cast by hand next is not its result.
			if result == "succeeded" then
				pressedAt = nil
			end
		end
	end
end

function ns.StartWorkingLog()
	ns.toolkit:StartLog(ns.module, ns.account, {
		CVAR_UPDATE = function(cvar, value)
			if STATE_CVARS[cvar] then
				ns.toolkit:Trace(ns.module, "game setting changed", "cvar", cvar, "value", value)
			end
		end,
		UNIT_SPELLCAST_SUCCEEDED = TraceCast("succeeded"),
		UNIT_SPELLCAST_FAILED = TraceCast("failed"),
		UNIT_SPELLCAST_FAILED_QUIET = TraceCast("failed_quiet"),
		-- Your own emote as chat shows it: whom the game aimed a thanks at.
		CHAT_MSG_TEXT_EMOTE = function(text, _, _, _, _, _, _, _, _, _, _, guid)
			if ns.toolkit.Readable(text) and ns.toolkit.Readable(guid) and guid == UnitGUID("player") then
				ns.toolkit:Trace(ns.module, "emote shown", "text", text)
			end
		end,
		UI_ERROR_MESSAGE = function(_, message)
			if ns.FightCastSet() and InCombatLockdown() then
				if ns.FightPressed(PRESS_WINDOW) then
					ns.toolkit:Trace(ns.module, "fight cast error", "message", message)
				end
			elseif Pressed() then
				ns.toolkit:Trace(ns.module, "cast error", "message", message)
			end
		end,
	})
	-- After Blizzard's own click handler, so the press itself is untouched.
	_G[ns.BUTTON_NAME]:HookScript("OnClick", TracePress)
	ns.macroButton:HookScript("OnClick", TracePress)
end
--@end-debug@
