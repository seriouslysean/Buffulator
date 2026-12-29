local _, ns = ...

-- Loaded by a checkout or a test copy only (toolkit docs/rules.md, "Working build").
-- question fight cast result: does a press in a fight buff a friendly target?
-- question fight cast error: what stops a step of the fight's list?
-- question emote shown: whom does the game aim a thanks at, by full name and at nobody?
-- question cast error: why did a press out of a fight not cast?
-- question picture bf-top-off: does the time left read on the macro's button and under the portrait?

ns.toolkit:PictureWhen(ns.module, { { "bf-top-off", "next buff", why = "topoff" } })

local STATE_CVARS = {}
for _, cvar in ipairs(ns.module.stateCVars) do
	STATE_CVARS[cvar] = true
end

-- Red error text counts as a press's for the few seconds after it (out of range, line of sight, a stronger buff already on
-- them). One with nobody to buff casts nothing, so it has no error to look for.
local PRESS_WINDOW = 3
local pressedAt, pressedSpell
local function Pressed(_, _, down)
	local need = ns.CurrentNeed()
	if not down and need then
		pressedAt, pressedSpell = GetTime(), need.spellID
	end
end
-- After Blizzard's own click handler, so the press itself is untouched.
_G[ns.BUTTON_NAME]:HookScript("OnClick", Pressed)
ns.macroButton:HookScript("OnClick", Pressed)

-- In a fight, a cast of a spell on the fight's list. A press there has no spell of its own to match.
local function FightCastResult(result)
	return function(unit, _, spellID)
		if unit == "player" and ns.FightCastSet() and InCombatLockdown() and ns.toolkit.Readable(spellID)
			and ns.FightSpell(spellID) then
			ns.module.log.working("fight cast result", "result", result, "spell", spellID)
		end
	end
end

local fightSucceeded = FightCastResult("succeeded")
ns.workingEvents = {
	CVAR_UPDATE = function(cvar, value)
		if STATE_CVARS[cvar] then
			ns.module.log.working("game setting changed", "cvar", cvar, "value", value)
		end
	end,
	UNIT_SPELLCAST_SUCCEEDED = function(unit, castGUID, spellID)
		-- The press has its answer, so a later error is not its own.
		if unit == "player" and ns.toolkit.Readable(spellID) and spellID == pressedSpell then
			pressedAt = nil
		end
		fightSucceeded(unit, castGUID, spellID)
	end,
	UNIT_SPELLCAST_FAILED = FightCastResult("failed"),
	UNIT_SPELLCAST_FAILED_QUIET = FightCastResult("failed_quiet"),
	-- Your own emote as chat shows it: whom the game aimed a thanks at.
	CHAT_MSG_TEXT_EMOTE = function(text, _, _, _, _, _, _, _, _, _, _, guid)
		if ns.toolkit.Readable(text) and ns.toolkit.Readable(guid) and guid == UnitGUID("player") then
			ns.module.log.working("emote shown", "text", text)
		end
	end,
	UI_ERROR_MESSAGE = function(_, message)
		if ns.FightCastSet() and InCombatLockdown() then
			if ns.FightPressed(PRESS_WINDOW) then
				ns.module.log.working("fight cast error", "message", message)
			end
		elseif pressedAt and GetTime() - pressedAt < PRESS_WINDOW then
			ns.module.log.working("cast error", "message", message)
		end
	end,
}
