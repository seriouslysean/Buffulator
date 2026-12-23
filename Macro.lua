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
-- The line as a hand edit may leave it: more spaces or words after it, never a button with a longer name.
local REST_PATTERN = "\n" .. REST_BODY:gsub(" ", " +") .. "%s"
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
-- The fight's list is set, and holds until the fight ends.
local fightSet = false
-- The fight list's spell names, and when Buff Next was last pressed in the fight.
local fightNames, fightPressedAt = {}, nil

-- Ours are the general macros of this name holding our line; the player's own macro of this name is never edited.
-- The list is read again only after a change Buffulator did not make: its own edit keeps the name, so no index moves.
local ours, listed, writing = {}, false, false
local function IsOurs(index)
	local name, _, body = GetMacroInfo(index)
	-- At the start of a line, so a macro of the player's that only mentions it stays theirs.
	return name == MACRO_NAME and body ~= nil and ("\n" .. body .. "\n"):find(REST_PATTERN) ~= nil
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
				EditMacro(index, MACRO_NAME, icon, body)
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
	if InCombatLockdown() or fightSet then
		return
	end
	local text = ns.MacroBody(need)
	wantedSpell = need and need.spellID
	if text ~= wantedText then
		button:SetAttribute("macrotext", text)
		wantedText = text
		if ns.toolkit:Keeps(ns.module, "macro set") then
			ns.toolkit:Trace(ns.module, "macro set", "text", text and (text:gsub("\n", " | ")))
		end
	end
	local icon = text and C_Spell.GetSpellTexture(need.spellID) or ns.IdleIcon() or EMPTY_ICON
	-- An edit makes Blizzard's macro window put its saved text back over what the player is typing (Blizzard_MacroUI.lua,
	-- OnEvent). The first refresh after it closes writes the macro.
	if MacroFrame and MacroFrame:IsShown() then
		return
	end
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

-- Whether a cast now would only fail as not ready: the cooldown left is longer than the game's queue, which keeps a press
-- made just before the spell is ready.
local function TooEarly(spellID)
	local cooldown = C_Spell.GetSpellCooldown(spellID)
	if not (cooldown and cooldown.isActive and Readable(cooldown.startTime) and Readable(cooldown.duration)) then
		return false
	end
	-- The queue is in milliseconds: it read 400 in game (docs/design.md, "Buff Next").
	return cooldown.startTime + cooldown.duration - GetTime() > C_Spell.GetSpellQueueWindow() / 1000
end

-- The macro's first line presses this one. The cast is taken out again on the next frame, after the macro has run.
local pressed = CreateFrame("Button", addonName .. "Macro", UIParent)
ns.macroButton = pressed
pressed:SetScript("OnClick", function()
	if InCombatLockdown() then
		fightPressedAt = GetTime()
		ns.toolkit:Trace(ns.module, "fight press", "path", "macro")
		return
	end
	-- An early press edits nothing: each edit takes 3 to 6 ms (docs/design.md, "Buff Next"), and there are two a press.
	if not wantedText or TooEarly(wantedSpell) then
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

-- As a fight starts, the button and our macros cast the fight's list in turn, one per press, on your friendly target or
-- on you. Set in PLAYER_REGEN_DISABLED, before lockdown (toolkit decision 0134). Changing target or leaving the fight
-- starts the list over, and so does its last step (CastSequenceManager.lua). The first refresh after the fight puts the
-- normal text back.
local MACRO_CHARS = 255 -- Blizzard_MacroUI.xml, the macro text box's letters
local FIGHT_HEAD = "/castsequence [combat,@target,help,nodead][combat,@player] reset=target/combat "
function ns.FightCast(list)
	local names, first = {}, nil
	wipe(fightNames)
	-- A spell with no name is passed over. The list stops at the first name that does not fit.
	for _, entry in ipairs(list) do
		local name = C_Spell.GetSpellName(entry.spellID)
		if name then
			local sep = #names > 0 and ", " or ""
			if #(REST_BODY .. "\n" .. FIGHT_HEAD .. table.concat(names, ", ") .. sep .. name) > MACRO_CHARS then
				break
			end
			names[#names + 1] = name
			fightNames[name] = true
			first = first or entry.spellID
		end
	end
	if #names == 0 then
		ns.toolkit:Trace(ns.module, "fight cast", "set", false)
		-- A fight right after another, before its refresh, keeps no list from the last one.
		fightSet = false
		ns.UpdateMacro(ns.CurrentNeed())
		return
	end
	local line = FIGHT_HEAD .. table.concat(names, ", ")
	-- Our edit's UPDATE_MACROS comes back to UpdateMacro inside the call, before lockdown.
	fightSet = true
	wantedText, wantedSpell = "#showtooltip\n" .. line, first
	button:SetAttribute("macrotext", wantedText)
	-- A spell's icon stays put all fight. The question mark may let the game draw the step the sequence is on.
	local started = debugprofilestop()
	Write(REST_BODY .. "\n" .. line, EMPTY_ICON, true)
	wantedIcon, leftover = EMPTY_ICON, true
	local ms = ("%.1f"):format(debugprofilestop() - started)
	ns.toolkit:Trace(ns.module, "fight cast", "set", true, "text", line, "edit_ms", ms)
end

-- Whether the fight's list is set.
function ns.FightCastSet()
	return fightSet
end

-- Whether a spell is on the fight's list. The sequence casts by name, so any rank counts.
function ns.FightSpell(spellID)
	local name = spellID and C_Spell.GetSpellName(spellID)
	return name ~= nil and fightNames[name] == true
end

-- Whether Buff Next was pressed in the fight in the last few seconds.
function ns.FightPressed(window)
	return fightPressedAt ~= nil and GetTime() - fightPressedAt < window
end

-- The fight is over, so the next refresh puts the normal text back.
function ns.FightOver()
	fightSet = false
	fightPressedAt = nil
end

-- Each press in a fight, by path, for the working log.
-- The button takes both a key's press and its release, so the line says which.
button:HookScript("OnClick", function(_, _, down)
	if InCombatLockdown() then
		fightPressedAt = GetTime()
		ns.toolkit:Trace(ns.module, "fight press", "path", "button", "down", down == true)
	end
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
	-- One of ours already there counts as made, so it stays deleted once you delete it.
	if #Ours() > 0 then
		ns.account.macroMade = true
	end
	if InCombatLockdown() or ns.account.macroMade or not ns.IdleIcon() then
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
