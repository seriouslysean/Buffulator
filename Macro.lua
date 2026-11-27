-- One character macro the player puts on any bar slot, keyboard or controller, so the game shows it with
-- its own icon and key glyph. Its text is rewritten out of combat to buff the next player who needs it.
local _, ns = ...
local L = ns.L

-- The macro is found by this name, so it is a fixed string rather than translated text.
local MACRO_NAME = "Buff Next"
local EMPTY_ICON = 134400 -- the question mark the game gives a macro with no spell
local IDLE_BODY = "#showtooltip"
local PER_CHARACTER = true -- the buffs and ranks belong to this character

-- The text last asked for, and the text the game held right after. A different held text later means the
-- player changed the macro, and it is written again; the game's own spelling of our text is left alone.
local wanted, held

local function Index()
	local index = GetMacroIndexByName(MACRO_NAME)
	return index and index > 0 and index or nil
end

-- Rewrites the macro only when its text differs from what it should be; nothing in combat, when the game refuses.
function ns.UpdateMacro(need)
	local index = Index()
	if not index or InCombatLockdown() then
		return
	end
	local body = ns.MacroBody(need)
	local icon = body and C_Spell.GetSpellTexture(need.spellID) or EMPTY_ICON
	body = body or IDLE_BODY
	if body == wanted and GetMacroBody(index) == held then
		return
	end
	EditMacro(index, MACRO_NAME, icon, body)
	wanted, held = body, GetMacroBody(index)
	ns.toolkit:Trace(ns.module, "macro: %s", (body:gsub("\n", " | ")))
end

-- Run from the options page or chat: makes the macro once, then the player places it on a bar.
function ns.MakeMacro()
	if InCombatLockdown() then
		ns.toolkit:Print(ERR_NOT_IN_COMBAT)
		return
	end
	if not Index() then
		local _, characterCount = GetNumMacros()
		if characterCount >= Constants.MacroConsts.MAX_CHARACTER_MACROS then
			ns.toolkit:Print(L["Your character macros are full."])
			return
		end
		CreateMacro(MACRO_NAME, EMPTY_ICON, IDLE_BODY, PER_CHARACTER)
	end
	wanted, held = nil, nil
	ns.RequestRefresh()
	ns.toolkit:Print(L["Buff Next is in your character macros. Put it on any action bar."])
end
