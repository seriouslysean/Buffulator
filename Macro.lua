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
-- the rest of a macro edited while it runs in its new text (toolkit decision 0094).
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

-- The button's text last asked for.
local wantedText
-- The spell the text casts. The text outlasts the need through a fight, so it is kept with the text.
local wantedSpell
-- The macros changed since they were last read, so they are read again; a scan runs far more often than that.
local unread = true
-- A press's cast was still in the macro when a fight began.
local leftover = false
-- The fight's list is set, and holds until the fight ends.
local fightSet = false
-- The fight list's spells by step and by name, the text Blizzard counts its steps under, and when Buff Next was last pressed
-- in the fight.
local fightSpells, fightNames, fightSequence, fightPressedAt = {}, {}, nil, nil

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

-- The game hands a macro's text back with a line break added at the end.
local function Holds(index, body)
	return GetMacroBody(index):gsub("%s+$", "") == body
end

-- Writes body into our macros where it is not there already. EditMacro fires UPDATE_MACROS inside the call, whose handler
-- stops while writing is set. True when it edited one.
local function Write(body, icon, force)
	local was, edited = writing, false
	writing = true
	-- Each index is checked before its edit, so a list gone stale never writes over a macro of the player's; a stale
	-- list is read again once and the write repeated.
	for _ = 1, 2 do
		for _, index in ipairs(Ours()) do
			if not IsOurs(index) then
				listed = false
			elseif force or not Holds(index, body) then
				edited = true
				EditMacro(index, MACRO_NAME, icon, body)
			end
		end
		if listed then
			break
		end
	end
	writing = was
	return edited
end

-- While nobody needs a buff the macro keeps your buff's icon, and its bar button is darkened as Blizzard darkens an action
-- that cannot be used (Blizzard_ActionBar/Shared/ActionButton.lua, UpdateUsable). A change of the icon itself takes the
-- game about 5 ms on the Steam Deck, whatever the two icons are; a color takes none of that.
local USABLE, NO_MANA, UNUSABLE = { 1, 1, 1 }, { 0.5, 0.5, 1 }, { 0.4, 0.4, 0.4 }
local dark = false
-- The bar buttons already followed. Nothing is written on a button of Blizzard's.
local followed = setmetatable({}, { __mode = "k" })
local function HoldsMacro(bar)
	local slot = bar.action
	if not slot then
		return false
	end
	local text = C_ActionBar.GetActionText(slot)
	return Readable(text) and text == MACRO_NAME
end
-- After Blizzard's own color, so a page turned or a macro moved while dark is right at once.
local function Darken(bar)
	if dark and HoldsMacro(bar) then
		bar.icon:SetVertexColor(unpack(UNUSABLE))
	end
end
local function Shade(on)
	if on == dark then
		return
	end
	dark = on
	local count = 0
	-- Every Blizzard bar button, mouse and gamepad, lists itself here as it loads.
	for _, bar in pairs(ActionBarButtonEventsFrame.frames) do
		-- Another addon's button may list itself without Blizzard's parts.
		local whole = bar.icon and bar.UpdateUsable
		if whole and not followed[bar] then
			followed[bar] = true
			hooksecurefunc(bar, "UpdateUsable", Darken)
		end
		if whole and HoldsMacro(bar) then
			count = count + 1
			local usable, noMana = C_ActionBar.IsUsableAction(bar.action)
			bar.icon:SetVertexColor(unpack(on and UNUSABLE or usable and USABLE or noMana and NO_MANA or UNUSABLE))
		end
	end
	ns.module.log.working("macro shade", "dark", on, "buttons", count)
end

-- What the macro's button shows, set apart from its text: SetMacroSpell only changes a macro's icon, range and cooldown
-- (warcraft.wiki.gg, API SetMacroSpell), so no edit is made for a new buff. It is given no unit: moving the same buff to or
-- from you, your target or your mouseover takes the game about 5 ms on the Steam Deck.
-- The last one stays while nobody needs a buff.
local faceSpell
-- Whether the icon was set since the macros last changed: a macro made again has none.
local faced = false
local function Face(spellID, force)
	if faced and not force and spellID == faceSpell then
		return
	end
	faced, faceSpell = true, spellID
	local name = spellID and C_Spell.GetSpellName(spellID) or ""
	local was, started = writing, debugprofilestop()
	writing = true
	for _, index in ipairs(Ours()) do
		if IsOurs(index) then
			SetMacroSpell(index, name)
		end
	end
	writing = was
	ns.toolkit:Time(ns.module, "macro icon", started)
end

-- The next buff, or with nobody to buff the last one shown, a fight's too, darkened; the first of your list before there
-- was one, or once the last one is turned off.
local function FaceNeed(need, force)
	local spellID = need and need.spellID or faceSpell
	if not need and not (spellID and ns.CanGive(spellID)) then
		spellID = select(2, ns.FightLine()) or spellID
	end
	Face(spellID, force)
	Shade(need == nil)
end

-- The time left on the buff the next press casts, on the macro's bar button where an item count goes, and beside the name
-- under your portrait. One clock for both, so they never disagree, and it reads no aura. A button's text is a string of ours,
-- kept in our own tables, made the first time the button needs one.
local times, holding = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local barText, timeEnds, timeSpell, clock = "", nil, nil, nil
local function TimeButton(bar)
	local holds = barText ~= "" and HoldsMacro(bar)
	if holds and not times[bar] and bar.CreateFontString then
		-- The font and place of Blizzard's own count (Blizzard_ActionBar/Mainline/ActionButtonTemplate.xml).
		times[bar] = bar:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		times[bar]:SetPoint("BOTTOMRIGHT", bar.Count or bar)
	end
	if times[bar] and (holds or holding[bar]) then
		times[bar]:SetText(holds and barText or "")
	end
	holding[bar] = holds or nil
end
-- A page turned or a macro moved while the time shows (Blizzard_ActionBar/Shared/ActionButton.lua, UpdateAction).
EventRegistry:RegisterCallback("ActionButton.OnActionChanged", function(_, bar)
	if barText ~= "" or holding[bar] then
		TimeButton(bar)
	end
end, times)
local function SetTimes(text)
	ns.SetLineTime(text)
	-- With the macro window open the icon can still be another buff's.
	local onBar = timeSpell == faceSpell and text or ""
	if onBar == barText then
		return
	end
	local walk = barText == ""
	barText = onBar
	-- Every button is asked only as a time first shows. After that Blizzard says which one changed.
	for bar in pairs(walk and {} or holding) do
		TimeButton(bar)
	end
	if walk then
		for _, bar in pairs(ActionBarButtonEventsFrame.frames) do
			TimeButton(bar)
		end
	end
end
-- Shows the time until ends for this spell, or none.
function ns.ShowTime(ends, spellID)
	local text = ends and not InCombatLockdown() and ns.LeftText(ends) or ""
	timeEnds, timeSpell = text ~= "" and ends or nil, spellID
	SetTimes(text)
	if timeEnds and not clock then
		clock = C_Timer.NewTicker(1, function() ns.ShowTime(timeEnds, timeSpell) end)
	elseif clock and not timeEnds then
		clock:Cancel()
		clock = nil
	end
end

-- The macro at rest: its /click line, and the fight's line, whose conditions fail out of a fight. Kept in it all the time,
-- so a fight starts with no edit unless the list has just changed.
local restBody
-- Whether a refresh has set the macro since login.
local refreshed = false
-- Whether the macro window's closing asks for a refresh. The game loads the window as it first opens.
local windowHooked = false
local function SetRest(force)
	if restBody and (force or unread or leftover) then
		unread, leftover = false, false
		local started = not writing and debugprofilestop()
		local edited = Write(restBody, EMPTY_ICON, force)
		if started and edited then
			ns.toolkit:Time(ns.module, "macro write", started)
		end
		return edited
	end
	return false
end

-- Sets the button's text, the macro's text at rest and what its button shows; nothing in combat, when the game refuses.
-- A fight about to start writes the macro even while its window is open, as nothing can until the fight ends.
function ns.UpdateMacro(need, fight)
	if InCombatLockdown() or fightSet then
		return
	end
	refreshed = true
	local text = ns.MacroBody(need)
	wantedSpell = need and need.spellID
	if text ~= wantedText then
		button:SetAttribute("macrotext", text)
		wantedText = text
	end
	-- An edit makes Blizzard's macro window put its saved text back over what the player is typing (Blizzard_MacroUI.lua,
	-- OnEvent). As it closes, a refresh writes the macro.
	if not fight and MacroFrame and MacroFrame:IsShown() then
		if not windowHooked then
			windowHooked = true
			MacroFrame:HookScript("OnHide", ns.RequestRefresh)
		end
		-- A color edits no macro.
		Shade(text == nil)
		return
	end
	local line = ns.FightLine()
	-- With every buff off the macro keeps no list. One not known yet, as at login, leaves the text saved from last time, but
	-- not for a fight: the macro serves every character, and the list may be another's.
	local none = not line and (fight or ns.KnowsBuff() and #ns.FightSpells() == 0)
	local body = line and REST_BODY .. "\n" .. line or none and REST_BODY or restBody
	if body ~= restBody then
		restBody, unread = body, true
	end
	local wrote = SetRest(leftover)
	-- The text and the icon take the game about 6 ms each on the Steam Deck. With no icon set yet, as at login, it waits for
	-- the next frame. A fight cannot wait, as the next refresh in it sets nothing.
	if wrote and not faced and not fight then
		ns.RequestRefresh()
		return
	end
	FaceNeed(text and need or nil, wrote)
end

-- Whether a press has a cast to make; not while the spell's rank text is still loading.
function ns.Armed()
	return wantedText ~= nil
end

-- UPDATE_MACROS: the game reports every macro change, ours included.
function ns.MacrosChanged(need)
	-- Our own edits and faces come back here too, inside their calls.
	if writing then
		return
	end
	unread, listed, faced = true, false, false
	-- The first refresh writes. At the first login after the game starts, the list comes about a second in, when the edit
	-- and the icon took 70 ms each on the Steam Deck. Logins that left them to the refresh took about 6 ms each.
	if refreshed then
		ns.UpdateMacro(need)
	end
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
		ns.module.log.working("fight press", "path", "macro")
		return
	end
	-- An early press edits nothing: each edit takes 3 to 6 ms (docs/design.md, "Buff Next"), and there are two a press.
	if not wantedText or TooEarly(wantedSpell) then
		return
	end
	Write(REST_BODY .. "\n" .. wantedText:gsub("^#showtooltip\n", ""), EMPTY_ICON, true)
	leftover = true
	ns.module.log.working("macro run")
	C_Timer.After(0, function()
		if not InCombatLockdown() then
			leftover = false
			Write(restBody or REST_BODY, EMPTY_ICON, true)
			FaceNeed(ns.CurrentNeed(), true)
		end
	end)
end)

-- The fight's line: the list in turn, one per press, on your friendly target or on you (toolkit decision 0134). Changing
-- target or leaving the fight starts the list over, and so does its last step (CastSequenceManager.lua).
local MACRO_CHARS = 255 -- Blizzard_MacroUI.xml, the macro text box's letters
local FIGHT_HEAD = "/castsequence [combat,@target,help,nodead][combat,@player] reset=target/combat "
function ns.FightLine()
	local names = {}
	wipe(fightSpells)
	wipe(fightNames)
	-- A spell with no name is passed over. The list stops at the first name that does not fit.
	for _, entry in ipairs(ns.FightSpells()) do
		local name = C_Spell.GetSpellName(entry.spellID)
		if name then
			local sep = #names > 0 and ", " or ""
			if #(REST_BODY .. "\n" .. FIGHT_HEAD .. table.concat(names, ", ") .. sep .. name) > MACRO_CHARS then
				break
			end
			names[#names + 1] = name
			fightSpells[#names] = entry.spellID
			fightNames[name] = true
		end
	end
	return names[1] and FIGHT_HEAD .. table.concat(names, ", ") or nil, fightSpells[1]
end

-- In a fight the icon is the buff the next press casts: the step Blizzard's own count is on. It is set with SetMacroSpell,
-- as the game refuses EditMacro in a fight.
local FightFace = ns.toolkit:Coalesce(ns.module, function()
	local step = fightSet and QueryCastSequence(fightSequence)
	local spellID = step and fightSpells[step]
	if spellID and spellID ~= faceSpell then
		Face(spellID)
		ns.module.log.working("fight face", "step", step, "spell", spellID)
	end
end, 0, "fight face")
-- What moves the list on or starts it over (CastSequenceManager.lua). Asked for only in a fight, and read a frame later,
-- once Blizzard has counted.
local fightFrame = ns.toolkit:EventFrame(ns.module,
	{ UNIT_SPELLCAST_SUCCEEDED = FightFace, PLAYER_TARGET_CHANGED = FightFace, PLAYER_DEAD = FightFace },
	{ later = { UNIT_SPELLCAST_SUCCEEDED = true, PLAYER_TARGET_CHANGED = true, PLAYER_DEAD = true } })

-- As a fight starts, the button takes the line. Set in PLAYER_REGEN_DISABLED, before lockdown. The first refresh after the
-- fight puts the normal text back.
function ns.FightCast()
	local line, first = ns.FightLine()
	ns.module.log.working("fight cast", "set", line ~= nil, "text", line)
	fightSet = false
	if not line then
		-- A fight right after another, before its refresh, keeps no list from the last one.
		ns.UpdateMacro(ns.CurrentNeed(), true)
		return
	end
	-- A press's cast still in the macro goes, and so does a list grown old since the last refresh.
	ns.UpdateMacro(ns.CurrentNeed(), true)
	fightSet, fightSequence = true, line:match("reset=.*")
	fightFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	fightFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
	fightFrame:RegisterEvent("PLAYER_DEAD")
	Face(first)
	Shade(false)
	wantedText, wantedSpell = "#showtooltip\n" .. line, first
	button:SetAttribute("macrotext", wantedText)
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
	fightFrame:UnregisterAllEvents()
end

-- Each press in a fight, by path, for the working log.
-- The button takes both a key's press and its release, so the line says which.
button:HookScript("OnClick", function(_, _, down)
	if InCombatLockdown() then
		fightPressedAt = GetTime()
		ns.module.log.working("fight press", "path", "button", "down", down == true)
	end
end)

local function Make()
	CreateMacro(MACRO_NAME, EMPTY_ICON, REST_BODY, PER_CHARACTER)
	-- Said so once made: a macro the player deletes stays deleted (ns.AutoMakeMacro).
	ns.account.macroMade = true
	ns.account.macroFullTold = nil
	restBody = nil
	listed, faced = false, false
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
	ns.toolkit:Print(L["Your general macros are full. Delete one, then press Create in Options, AddOns, Jig Boltgrip's Toolkit, Buffulator."])
end

-- Made once for you, for any character that has a buff to give; a macro you delete is never made again here.
function ns.AutoMakeMacro()
	-- Read afresh: a list taken before the game had read its macros would be empty.
	listed = false
	-- One of ours already there counts as made, so it stays deleted once you delete it.
	if #Ours() > 0 then
		ns.account.macroMade = true
	end
	if InCombatLockdown() or ns.account.macroMade or not ns.KnowsBuff() then
		return
	end
	if Full() then
		ns.module.log.beta("macro not made", "reason", "full")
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
