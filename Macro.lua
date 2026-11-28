-- GPL-3.0 with additional terms under section 7: README.md, "License".

-- Buff Next is one secure button: a key binding presses it, and a one-line /click character macro presses it from
-- any bar slot, keyboard or controller, the same way in every module (kit docs/options.md, "Order and grouping").
-- The button's macro text is set out of combat to buff the next player who needs it; the press casts it.
local addonName, ns = ...
local L = ns.L

-- The macro is found by this name and its /click line, so the name is a fixed string rather than translated text.
local MACRO_NAME = "Buff Next"
ns.BUTTON_NAME = addonName .. "BuffNext"
ns.BINDING = "CLICK " .. ns.BUTTON_NAME .. ":LeftButton"
_G["BINDING_NAME_" .. ns.BINDING] = L["Buff Next"]
local MACRO_BODY = "/click " .. ns.BUTTON_NAME
local EMPTY_ICON = 134400 -- the question mark the game gives a macro with no spell
local PER_CHARACTER = true -- the buffs and ranks belong to this character

local button = CreateFrame("Button", ns.BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
button:RegisterForClicks("AnyDown", "AnyUp")
button:SetAttribute("type", "macro")
-- /click presses with down false; acting on the release whatever ActionButtonUseKeyDown says lets /click and the
-- key binding both cast (SecureActionButton_OnClick, Blizzard_FrameXML/SecureTemplates.lua).
button:SetAttribute("useOnKeyDown", false)

-- The macro text and icon last asked for, and the macro text the game held right after. A different held text
-- later means the player changed the macro, and it is written again.
local wantedText, wantedIcon, held

-- Ours is the character macro that presses the button; an account macro or the player's own of this name is never edited.
local function Index()
	local first = Constants.MacroConsts.MAX_ACCOUNT_MACROS
	local _, characterCount = GetNumMacros()
	for index = first + 1, first + characterCount do
		local name, _, body = GetMacroInfo(index)
		if name == MACRO_NAME and body and body:find(MACRO_BODY, 1, true) then return index end
	end
end

-- Sets the button's text, and the macro's icon to the spell it casts; nothing in combat, when the game refuses.
function ns.UpdateMacro(need)
	if InCombatLockdown() then
		return
	end
	local text = ns.MacroBody(need)
	if text ~= wantedText then
		button:SetAttribute("macrotext", text)
		wantedText = text
		ns.toolkit:Trace(ns.module, "macro set", "text", text and (text:gsub("\n", " | ")))
	end
	local index = Index()
	if not index then
		return
	end
	local icon = text and C_Spell.GetSpellTexture(need.spellID) or EMPTY_ICON
	if icon == wantedIcon and GetMacroBody(index) == held then
		return
	end
	-- EditMacro fires UPDATE_MACROS inside the call, whose handler comes back here; set first, that call matches and stops.
	wantedIcon, held = icon, MACRO_BODY
	EditMacro(index, MACRO_NAME, icon, MACRO_BODY)
	held = GetMacroBody(index)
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
		CreateMacro(MACRO_NAME, EMPTY_ICON, MACRO_BODY, PER_CHARACTER)
	end
	wantedIcon, held = nil, nil
	ns.RequestRefresh()
	ns.toolkit:Print(L["Buff Next is in your character macros. Put it on any action bar."])
end
