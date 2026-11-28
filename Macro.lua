-- GPL-3.0 with additional terms under section 7: README.md, "License".

-- Buff Next is one secure button: a key binding, a tap on the line and a one-line /click general macro all press it.
-- It casts by spell and unit, set out of combat for the next player; it cannot run macro text, since a macro cannot
-- /click a button that does (docs/client-notes.md).
local addonName, ns = ...
local L = ns.L

-- The macro is found by this name and its body, so the name is a fixed string rather than translated text.
local MACRO_NAME = "Buff Next"
ns.BUTTON_NAME = addonName .. "BuffNext"
ns.BINDING = "CLICK " .. ns.BUTTON_NAME .. ":LeftButton"
_G["BINDING_NAME_" .. ns.BINDING] = L["Buff Next"]
local MACRO_BODY = "/click " .. ns.BUTTON_NAME
-- In the text an earlier build wrote into the macro, which is taken over.
local OLD_MARK = "/stopmacro [combat]"
local EMPTY_ICON = 134400 -- the question mark the game gives a macro with no spell
-- A general macro, so one Buff Next serves every character.
local PER_CHARACTER = false

local button = CreateFrame("Button", ns.BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
button:RegisterForClicks("AnyDown", "AnyUp")
-- /click presses with down false; acting on the release whatever ActionButtonUseKeyDown says lets /click and the
-- key binding both cast (SecureActionButton_OnClick, Blizzard_FrameXML/SecureTemplates.lua).
button:SetAttribute("useOnKeyDown", false)

-- What the button casts and the macro's icon, as last set, and per macro the text the game held right after. A
-- different held text later means the player changed the macro, and it is written again.
local armedSpell, armedUnit, wantedIcon
local held = {}

-- Ours are the macros of this name with our body, general or this character's (an earlier build made one per
-- character), each kept current since either may sit on a bar; the player's own macro of this name is never edited.
local ours = {}
local function Ours()
	wipe(ours)
	local accountCount, characterCount = GetNumMacros()
	local first = Constants.MacroConsts.MAX_ACCOUNT_MACROS
	local function Look(index)
		local name, _, body = GetMacroInfo(index)
		if name == MACRO_NAME and body and (body:find(MACRO_BODY, 1, true) or body:find(OLD_MARK, 1, true)) then
			ours[#ours + 1] = index
		end
	end
	for index = 1, accountCount do Look(index) end
	for index = first + 1, first + characterCount do Look(index) end
	return ours
end

-- Sets what a press casts, nothing when need is nil. A unit that is gone by the press casts nothing
-- (SecureTemplates.lua, GetConvertedButtonUnitAndActionType).
local function Arm(need)
	local spell, unit = need and need.spellID or nil, need and need.unit or nil
	if spell == armedSpell and unit == armedUnit then
		return
	end
	armedSpell, armedUnit = spell, unit
	button:SetAttribute("type", need and "spell" or nil)
	button:SetAttribute("spell", spell)
	button:SetAttribute("unit", unit)
	ns.toolkit:Trace(ns.module, "button set", "spell", spell, "unit", unit, "name", need and need.name)
end

-- As a fight starts, before the game locks the button, so a press in it casts nothing.
function ns.DisarmButton()
	if not InCombatLockdown() then
		Arm(nil)
	end
end

-- Sets the button, and the macro's icon to the spell it casts; nothing in combat, when the game refuses.
function ns.UpdateMacro(need)
	if InCombatLockdown() then
		return
	end
	Arm(need)
	local icon = need and C_Spell.GetSpellTexture(need.spellID) or ns.IdleIcon() or EMPTY_ICON
	local same = icon == wantedIcon
	wantedIcon = icon
	for _, index in ipairs(Ours()) do
		if not (same and GetMacroBody(index) == held[index]) then
			-- EditMacro fires UPDATE_MACROS inside the call, whose handler comes back here; set first, that call
			-- matches and stops.
			held[index] = MACRO_BODY
			EditMacro(index, MACRO_NAME, icon, MACRO_BODY)
			held[index] = GetMacroBody(index)
		end
	end
end

local function Make()
	CreateMacro(MACRO_NAME, EMPTY_ICON, MACRO_BODY, PER_CHARACTER)
	-- Said so once made: a macro the player deletes stays deleted (ns.AutoMakeMacro).
	ns.account.macroMade = true
	ns.account.macroFullTold = nil
	wantedIcon = nil
	wipe(held)
	ns.RequestRefresh()
	ns.toolkit:Print(L["Buff Next macro created in General Macros. Drag it to an action bar."])
end

local function Full()
	return GetNumMacros() >= Constants.MacroConsts.MAX_ACCOUNT_MACROS
end

-- The game's red error area, through Blizzard's door for addons (Blizzard_UIErrorsFrame/Mainline/UIErrorsFrame.lua), and
-- chat, which keeps what to do about it.
local function SayFull()
	ns.account.macroFullTold = true
	UIErrorsFrame:AddExternalErrorMessage(L["Your general macros are full."])
	ns.toolkit:Print(L["Your general macros are full. Delete one, then press Make in Options, Jig Boltgrip's Toolkit, Buffulator."])
end

-- Made once for you, for any character that has a buff to give; a macro you delete is never made again here.
function ns.AutoMakeMacro()
	if InCombatLockdown() or ns.account.macroMade or #Ours() > 0 or not ns.IdleIcon() then
		return
	end
	if Full() then
		ns.toolkit:Trace(ns.module, "macro not made", "reason", "full")
		-- Once, not at every login, until a macro is made.
		if not ns.account.macroFullTold then
			SayFull()
		end
		return
	end
	Make()
end

-- Run from the options page or chat: makes the macro when there is none, which also brings back a deleted one.
function ns.MakeMacro()
	if InCombatLockdown() then
		ns.toolkit:Print(ERR_NOT_IN_COMBAT)
		return
	end
	if #Ours() > 0 then
		ns.toolkit:Print(L["Buff Next is already in your macros."])
		return
	end
	if Full() then
		SayFull()
		return
	end
	Make()
end
