-- Buff Next is a secure button (key binding, a tap on the line) and a general macro for any bar slot. The button holds
-- the cast for the next player, set out of combat; the macro gets it as it is pressed, since a macro cannot /click a
-- button that runs macro text (docs/design.md, "Buff Next").
local addonName, ns = ...
local L = ns.L
local Readable = ns.toolkit.Readable

-- The macro is found by this name and its text, so the name is a fixed string rather than translated text.
local MACRO_NAME = addonName
ns.BUTTON_NAME = addonName .. "BuffNext"
ns.BINDING = "CLICK " .. ns.BUTTON_NAME .. ":LeftButton"
_G["BINDING_NAME_" .. ns.BINDING] = L["Buff Next"]
-- The macro's one line at rest. It clicks a plain button of ours, whose code writes the cast below it; the game runs
-- the rest of a macro edited while it runs in its new text (kit decision 0094).
local REST_BODY = "/click " .. addonName .. "Macro"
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
-- The spell the text casts. The text outlasts the need through a fight, so it is kept with the text.
local wantedSpell
local held = {}
-- The macros changed since they were last read, so they are read again; a scan runs far more often than that.
local unread = true
-- A press's cast was still in the macro when a fight began.
local leftover = false

-- Ours are the general macros of this name holding our line; the player's own macro of this name is never edited.
-- The list is read again only after a change we did not make: our own edit keeps the name, so no index moves.
local ours, listed, writing = {}, false, false
local function IsOurs(index)
	local name, _, body = GetMacroInfo(index)
	return name == MACRO_NAME and body ~= nil and body:find(REST_BODY, 1, true) ~= nil
end

local function Ours()
	if not listed then
		wipe(ours)
		for index = 1, (GetNumMacros()) do
			if IsOurs(index) then
				ours[#ours + 1] = index
			end
		end
		listed = true
	end
	return ours
end

--@debug@
-- What each edit costs, beside what it changed and what could listen to it: the macros, and the action slots that hold
-- one. The same edit takes 0.3 ms on one character and 6 ms on another (Steam Deck, 2026-12-13).
local ACTION_SLOTS = 180 -- 15 pages of 12 (Blizzard_ActionBar/Shared/MultiActionBars.lua, MULTIBAR_7_ACTIONBAR_PAGE)
local function TraceEdit(ms, iconChanged, bodyChanged)
	local account, character = GetNumMacros()
	local slots = 0
	for slot = 1, ACTION_SLOTS do
		slots = slots + (GetActionInfo(slot) == "macro" and 1 or 0)
	end
	ns.toolkit:Trace(ns.module, "macro edit", "ms", math.floor(ms * 10 + 0.5) / 10, "icon", iconChanged, "body", bodyChanged,
		"macros", account + character, "slots", slots)
end
--@end-debug@

-- Writes body into our macros where it is not there already. EditMacro fires UPDATE_MACROS inside the call, whose handler
-- comes back to UpdateMacro; held is set first, so that call matches and stops.
local function Write(body, icon, force)
	local was = writing
	writing = true
	-- Each index is checked before its edit, so a list gone stale never writes over a macro of the player's; a stale
	-- list is read again once and the write repeated.
	for _ = 1, 2 do
		for _, index in ipairs(Ours()) do
			if not IsOurs(index) then
				listed = false
			elseif force or GetMacroBody(index) ~= held[index] then
				held[index] = body
				--@debug@
				local _, iconWas, bodyWas = GetMacroInfo(index)
				local started = debugprofilestop()
				--@end-debug@
				EditMacro(index, MACRO_NAME, icon, body)
				--@debug@
				TraceEdit(debugprofilestop() - started, icon ~= iconWas, body ~= bodyWas)
				--@end-debug@
				held[index] = GetMacroBody(index)
			end
		end
		if listed then
			break
		end
	end
	writing = was
end

-- Sets the button's text, and the macro's icon to the spell it casts; nothing in combat, when the game refuses.
function ns.UpdateMacro(need)
	if InCombatLockdown() then
		return
	end
	local text = ns.MacroBody(need)
	wantedSpell = need and need.spellID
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
		--@debug@
		-- Whether the macro edit is what makes a refresh slow (docs/dev.md, "Development commands").
		-- An edit fires UPDATE_MACROS, which comes back here: only the outer one counts.
		local started = changed and not writing and debugprofilestop()
		--@end-debug@
		Write(REST_BODY, icon, changed)
		--@debug@
		if started then
			ns.toolkit:Time(ns.module, "macro write", started)
		end
		--@end-debug@
	end
end

-- Whether a press has a cast to make; not while the spell's rank text is still loading.
function ns.Armed()
	return wantedText ~= nil
end

-- UPDATE_MACROS: the game reports every macro change, ours included.
function ns.MacrosChanged(need)
	unread = true
	listed = listed and writing
	ns.UpdateMacro(need)
end

-- The game's queue in seconds. Its unit is not documented (SpellDocumentation.lua), and no queue is 10 seconds long, so a
-- larger number is milliseconds.
--@debug@
local tracedQueue
--@end-debug@
local function QueueSeconds()
	local window = C_Spell.GetSpellQueueWindow()
	--@debug@
	if window ~= tracedQueue then
		tracedQueue = window
		ns.toolkit:Trace(ns.module, "spell queue", "window", window)
	end
	--@end-debug@
	return window > 10 and window / 1000 or window
end

-- Whether a cast now would only fail as not ready: the cooldown left is longer than the game's queue, which keeps a press
-- made just before the spell is ready.
local function TooEarly(spellID)
	local cooldown = C_Spell.GetSpellCooldown(spellID)
	if not (cooldown and cooldown.isActive and Readable(cooldown.startTime) and Readable(cooldown.duration)) then
		return false
	end
	return cooldown.startTime + cooldown.duration - GetTime() > QueueSeconds()
end

-- The macro's first line presses this one. The cast is taken out again on the next frame, after the macro has run.
local pressed = CreateFrame("Button", addonName .. "Macro", UIParent)
ns.macroButton = pressed
pressed:SetScript("OnClick", function()
	-- An early press edits nothing: each edit takes 3 to 6 ms (docs/design.md, "Buff Next"), and there are two a press.
	if InCombatLockdown() or not wantedText or TooEarly(wantedSpell) then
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
	listed = false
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
	-- Read afresh: a list taken before the game had read its macros would be empty.
	listed = false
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
