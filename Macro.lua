-- GPL-3.0 with additional terms under section 7: README.md, "License".

-- Buff Next is a secure button (key binding, a tap on the line) and a general macro for any bar slot. The button holds
-- the cast for the next player, set out of combat; the macro gets it as it is pressed, since a macro cannot /click a
-- button that runs macro text (docs/design.md, "Buff Next").
local addonName, ns = ...
local L = ns.L

-- The macro is found by this name and its text, so the name is a fixed string rather than translated text.
local MACRO_NAME = addonName
local OLD_NAME = "Buff Next" -- an earlier build's, renamed where it is found
ns.BUTTON_NAME = addonName .. "BuffNext"
ns.BINDING = "CLICK " .. ns.BUTTON_NAME .. ":LeftButton"
_G["BINDING_NAME_" .. ns.BINDING] = L["Buff Next"]
-- The macro's one line at rest. It clicks a plain button of ours, whose code writes the cast below it; the game runs
-- the rest of a macro edited while it runs in its new text (warcraft.wiki.gg, API EditMacro).
local REST_BODY = "/click " .. addonName .. "Macro"
-- The texts earlier builds wrote, which are taken over: whole at rest, or how one with a cast began.
local OLD_CLICK, OLD_REST = "/click " .. ns.BUTTON_NAME, "/stopmacro [combat]"
local OLD_HEAD = "#showtooltip\n" .. OLD_REST
local OLD_CASTS = { OLD_HEAD .. "\n/cast [@", OLD_HEAD .. "\n/target" }
local EMPTY_ICON = 134400 -- the question mark the game gives a macro with no spell
-- A general macro, so one serves every character.
local PER_CHARACTER = false

local button = CreateFrame("Button", ns.BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
button:RegisterForClicks("AnyDown", "AnyUp")
button:SetAttribute("type", "macro")
-- /click presses with down false; acting on the release whatever ActionButtonUseKeyDown says lets /click and the
-- key binding both cast (SecureActionButton_OnClick, Blizzard_FrameXML/SecureTemplates.lua).
button:SetAttribute("useOnKeyDown", false)

-- The macro text and icon last asked for, and per macro the text the game held right after. A different held text
-- later means the player changed the macro, and it is written again.
local wantedText, wantedIcon
local held = {}
-- The macros changed since they were last read, so they are read again; a scan runs far more often than that.
local unread = true
-- A press's cast was still in the macro when a fight began.
local leftover = false

-- Ours are the macros of this name holding one of our texts, general or this character's (an earlier build made one per
-- character), each kept current since either may sit on a bar; the player's own macro of this name is never edited.
local ours = {}
local function OursText(body)
	if body:find(REST_BODY, 1, true) or body:find(OLD_CLICK, 1, true) or body == OLD_REST or body == OLD_HEAD then
		return true
	end
	for _, start in ipairs(OLD_CASTS) do
		if body:sub(1, #start) == start then
			return true
		end
	end
	return false
end

local function Ours()
	wipe(ours)
	local accountCount, characterCount = GetNumMacros()
	local first = Constants.MacroConsts.MAX_ACCOUNT_MACROS
	local function Look(index)
		local name, _, body = GetMacroInfo(index)
		if (name == MACRO_NAME or name == OLD_NAME) and body and OursText(body) then
			ours[#ours + 1] = index
		end
	end
	for index = 1, accountCount do Look(index) end
	for index = first + 1, first + characterCount do Look(index) end
	return ours
end

-- A rename re-sorts the macros, so their indexes are read again after each one: an old index may by then be a macro of
-- the player's. UPDATE_MACROS, fired inside the call, may already have done the rest.
local function Rename()
	-- One pass per macro at most: a rename the game refuses must not be asked for again and again.
	for _ = 1, #Ours() do
		local old
		for _, index in ipairs(Ours()) do
			if GetMacroInfo(index) ~= MACRO_NAME then
				old = index
				break
			end
		end
		if not old then
			return
		end
		wipe(held)
		EditMacro(old, MACRO_NAME)
	end
end

-- Writes body into our macros where it is not there already. EditMacro fires UPDATE_MACROS inside the call, whose handler
-- comes back to UpdateMacro; held is set first, so that call matches and stops.
local function Write(body, icon, force)
	Rename()
	for _, index in ipairs(Ours()) do
		if force or GetMacroBody(index) ~= held[index] then
			held[index] = body
			EditMacro(index, MACRO_NAME, icon, body)
			held[index] = GetMacroBody(index)
		end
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
	local icon = text and C_Spell.GetSpellTexture(need.spellID) or ns.IdleIcon() or EMPTY_ICON
	local changed = icon ~= wantedIcon or leftover
	wantedIcon = icon
	if changed or unread then
		unread, leftover = false, false
		Write(REST_BODY, icon, changed)
	end
end

-- Whether a press has a cast to make; not while the spell's rank text is still loading.
function ns.Armed()
	return wantedText ~= nil
end

-- UPDATE_MACROS: the game reports every macro change, ours included.
function ns.MacrosChanged(need)
	unread = true
	ns.UpdateMacro(need)
end

-- The macro's first line presses this one. The cast is taken out again on the next frame, after the macro has run.
local pressed = CreateFrame("Button", addonName .. "Macro", UIParent)
ns.macroButton = pressed
pressed:SetScript("OnClick", function()
	if InCombatLockdown() or not wantedText then
		return
	end
	-- This press takes a fight's leftover cast out itself; left to UpdateMacro, the edit's UPDATE_MACROS would, mid-run.
	leftover = false
	Write(REST_BODY .. "\n" .. wantedText:gsub("^#showtooltip\n", ""), wantedIcon, true)
	ns.toolkit:Trace(ns.module, "macro run")
	C_Timer.After(0, function()
		leftover = InCombatLockdown()
		if not leftover then
			Write(REST_BODY, wantedIcon, true)
		end
	end)
end)

local function Make()
	CreateMacro(MACRO_NAME, EMPTY_ICON, REST_BODY, PER_CHARACTER)
	-- Said so once made: a macro the player deletes stays deleted (ns.AutoMakeMacro).
	ns.account.macroMade = true
	ns.account.macroFullTold = nil
	wantedIcon = nil
	wipe(held)
	ns.RequestRefresh()
	ns.toolkit:Print(L["%s macro created in General Macros. Drag it to an action bar."]:format(addonName))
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
		ns.toolkit:Print(L["%s is already in your macros."]:format(addonName))
		return
	end
	if Full() then
		SayFull()
		return
	end
	Make()
end
