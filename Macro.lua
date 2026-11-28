-- GPL-3.0 with additional terms under section 7: README.md, "License".

-- Buff Next is a secure button (key binding, a tap on the line) and a general macro for any bar slot, both holding
-- the cast for the next player, set out of combat. The macro holds the cast itself: a macro cannot /click a button
-- that runs macro text (docs/client-notes.md).
local addonName, ns = ...
local L = ns.L

-- The macro is found by this name and its mark line, so the name is a fixed string rather than translated text.
local MACRO_NAME = "Buff Next"
ns.BUTTON_NAME = addonName .. "BuffNext"
ns.BINDING = "CLICK " .. ns.BUTTON_NAME .. ":LeftButton"
_G["BINDING_NAME_" .. ns.BINDING] = L["Buff Next"]
-- Every text the macro holds has this line (ns.MacroBody), which also keeps it from casting in a fight; the old
-- /click body is still found, so a macro made by an earlier build is taken over.
local MARK = "/stopmacro [combat]"
local OLD_BODY = "/click " .. ns.BUTTON_NAME
-- No #showtooltip while idle, which would show the question mark over the icon set here.
local IDLE_BODY = MARK
local EMPTY_ICON = 134400 -- the question mark the game gives a macro with no spell
-- A general macro, so one Buff Next serves every character; each one rewrites it for its own buffs at login.
local PER_CHARACTER = false

local button = CreateFrame("Button", ns.BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
button:RegisterForClicks("AnyDown", "AnyUp")
button:SetAttribute("type", "macro")
-- /click presses with down false; acting on the release whatever ActionButtonUseKeyDown says lets /click and the
-- key binding both cast (SecureActionButton_OnClick, Blizzard_FrameXML/SecureTemplates.lua).
button:SetAttribute("useOnKeyDown", false)

-- The macro text and icon last asked for, and per macro the text the game held right after. A different held text
-- later means the player changed the macro, and it is written again.
local wantedText, wantedIcon, wantedBody
local held = {}

-- Ours are the macros of this name holding the mark, general or this character's (an earlier build made one per
-- character), each kept current since either may sit on a bar; the player's own macro of this name is never edited.
local ours = {}
local function Ours()
	wipe(ours)
	local accountCount, characterCount = GetNumMacros()
	local first = Constants.MacroConsts.MAX_ACCOUNT_MACROS
	local function Look(index)
		local name, _, body = GetMacroInfo(index)
		if name == MACRO_NAME and body and (body:find(MARK, 1, true) or body:find(OLD_BODY, 1, true)) then
			ours[#ours + 1] = index
		end
	end
	for index = 1, accountCount do Look(index) end
	for index = first + 1, first + characterCount do Look(index) end
	return ours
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
	local icon = text and C_Spell.GetSpellTexture(need.spellID) or ns.IdleIcon() or EMPTY_ICON
	local body = text or IDLE_BODY
	local same = icon == wantedIcon and body == wantedBody
	wantedIcon, wantedBody = icon, body
	for _, index in ipairs(Ours()) do
		if not (same and GetMacroBody(index) == held[index]) then
			-- EditMacro fires UPDATE_MACROS inside the call, whose handler comes back here; set first, that call
			-- matches and stops.
			held[index] = body
			EditMacro(index, MACRO_NAME, icon, body)
			held[index] = GetMacroBody(index)
		end
	end
end

local function Make()
	CreateMacro(MACRO_NAME, EMPTY_ICON, IDLE_BODY, PER_CHARACTER)
	-- Said so once made: a macro the player deletes stays deleted (ns.AutoMakeMacro).
	ns.account.macroMade = true
	ns.account.macroFullTold = nil
	wantedIcon, wantedBody = nil, nil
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
