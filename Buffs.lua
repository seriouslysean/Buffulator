-- Who needs a buff of yours, and the macro that casts it. Everything is decided by spell ID, unit
-- token and GUID; names are used only to reach a player outside your group, as /targetexact does.
local _, ns = ...
local Readable = ns.toolkit.Readable

-- The order the key offers buffs in. "tanks" means your group's tanks and your target, so Thorns is not
-- spent on every passer-by.
local BUFFS = {
	{ key = "MARK_OF_THE_WILD" },
	{ key = "THORNS", who = "tanks" },
	{ key = "ARCANE_INTELLECT" },
	{ key = "POWER_WORD_FORTITUDE" },
	{ key = "DIVINE_SPIRIT" },
	{ key = "SHADOW_PROTECTION" },
}
-- A cast lands on a player at most this many levels below the level its rank is learned at.
local RANK_REACH = 10
-- A bound on the walk over a unit's buffs; it stops at the first empty index long before this.
local MAX_BUFFS = 40
-- How long someone who buffed you stays first in line.
local BUFFED_BY_SECONDS = 120
-- The ranks a player learns are their own spells (SpellBookDocumentation.lua, IsSpellKnown).
local PLAYER_BANK = Enum.SpellBookSpellBank.Player
-- Blizzard's own name join for a player outside the group, the name /targetexact matches
-- (Blizzard_FrameXMLUtil/Camelot/NameUtil.lua, GetUnmodifiedUnitFullName).
local FullName = NameUtil.GetUnmodifiedUnitFullName

-- Any rank of a buff, or of the group buff that covers it, counts as having it: spell ID -> buff.
local coveredBy = {}
for _, buff in ipairs(BUFFS) do
	buff.ranks = ns.RANKS[buff.key]
	for _, list in ipairs({ buff.ranks, ns.GROUP_RANKS[buff.key] }) do
		for _, spellID in ipairs(list) do
			coveredBy[spellID] = buff
		end
	end
end

-- Players who put a buff on you lately: GUID -> { name, at }. Thanks.lua fills it.
ns.buffedBy = {}

-- The ranks you know of each buff, lowest first, as { spellID, learned }; rebuilt on SPELLS_CHANGED, the event
-- for a newly learned spell. Only buffs you know any rank of are listed.
local known = {}

local function LearnRanks()
	wipe(known)
	for _, buff in ipairs(BUFFS) do
		local ranks = {}
		for _, spellID in ipairs(buff.ranks) do
			if C_SpellBook.IsSpellKnown(spellID, PLAYER_BANK) then
				ranks[#ranks + 1] = { spellID = spellID, learned = C_Spell.GetSpellLevelLearned(spellID) or 0 }
				-- The rank text the macro names may not be loaded yet; the scan runs again once it is, as
				-- Blizzard's spellbook does (Blizzard_UIPanels_Game/Vanilla/SpellBookFrame.lua).
				Spell:CreateFromSpellID(spellID):ContinueOnSpellLoad(ns.RequestRefresh)
			end
		end
		if #ranks > 0 then
			known[#known + 1] = { buff = buff, ranks = ranks }
		end
	end
	ns.toolkit:Trace(ns.module, "ranks: %d of your buffs known", #known)
	return #known > 0
end

-- The game's level for a player too far above you to show (the "??" on their portrait).
local LEVEL_TOO_HIGH = -1

-- The best rank you know that lands on a player of this level; the top rank for one too far above you to
-- show. A level not known yet gives nothing: guessing the top rank is what fails on a low-level player.
local function RankFor(ranks, level)
	if level == LEVEL_TOO_HIGH then
		return ranks[#ranks].spellID
	end
	if level < 1 then
		return nil
	end
	local best
	for _, rank in ipairs(ranks) do
		if rank.learned <= level + RANK_REACH then
			best = rank.spellID
		end
	end
	return best
end

-- One pass over a unit's buffs: which of ours it has, or nil when the client hides any of them, since a
-- hidden one may be yours.
local has = {}
local function ReadBuffs(unit)
	wipe(has)
	for index = 1, MAX_BUFFS do
		local aura = C_UnitAuras.GetBuffDataByIndex(unit, index)
		if aura == nil then
			return has
		end
		if not (Readable(aura) and Readable(aura.spellId)) then
			return nil
		end
		local buff = coveredBy[aura.spellId]
		if buff then
			has[buff] = true
		end
	end
	return has
end

local function Allowed(buff, unit)
	if buff.who ~= "tanks" then
		return true
	end
	local isTarget = UnitIsUnit(unit, "target")
	if Readable(isTarget) and isTarget then
		return true
	end
	local role = (UnitInParty(unit) or UnitInRaid(unit)) and UnitGroupRolesAssigned(unit)
	return Readable(role) and role == "TANK"
end

-- Units a macro can name in a cast. Anyone else is reached by /targetexact and back
-- (docs/client-notes.md, test 7).
local function Direct(unit)
	return unit == "player" or unit == "target" or UnitInParty(unit) or UnitInRaid(unit)
end

-- Buffing a player whose PvP is on flags you when yours is off; group members are always buffed.
local function FlagsYou(unit)
	if unit == "player" or UnitInParty(unit) or UnitInRaid(unit) then
		return false
	end
	local theirs, yours = UnitIsPVP(unit), UnitIsPVP("player")
	return Readable(theirs) and Readable(yours) and theirs == true and not yours
end

-- The first buff this unit needs from you, as { unit, guid, name, buff, spellID }, or nil. The client can hide
-- who a unit is even out of combat (RestrictedActionsConstantsDocumentation.lua), so a hidden one is passed over.
local function NeedFor(unit, guid)
	if not (UnitIsPlayer(unit) and UnitCanAssist("player", unit)) then
		return nil
	end
	if UnitIsDeadOrGhost(unit) or not UnitIsConnected(unit) then
		return nil
	end
	local flagsYou = FlagsYou(unit)
	if flagsYou and not ns.db.buffFlagged then
		return nil
	end
	local wearing = ReadBuffs(unit)
	if not wearing then
		return nil
	end
	local level = UnitLevel(unit)
	if not Readable(level) then
		return nil
	end
	for _, entry in ipairs(known) do
		local buff = entry.buff
		if not wearing[buff] and Allowed(buff, unit) then
			local spellID = RankFor(entry.ranks, level)
			if spellID and C_Spell.IsSpellInRange(spellID, unit) ~= false then
				local name = Direct(unit) and GetUnitName(unit, true) or FullName(unit)
				if not Readable(name) then
					return nil
				end
				return { unit = unit, guid = guid, name = name, buff = buff, spellID = spellID, flagsYou = flagsYou }
			end
		end
	end
end

-- Friendly nameplates on screen, from the plate events; the scan reads only these.
local plates = {}

-- Units to look at, in the order they are offered: you and your group, then your target, mouseover and the
-- friendly nameplates around you. Reused each scan.
local units = {}
local function Units()
	wipe(units)
	local prefix, count = "party", GetNumSubgroupMembers()
	if IsInRaid() then
		prefix, count = "raid", GetNumGroupMembers()
	end
	units[#units + 1] = "player"
	for index = 1, count do
		units[#units + 1] = prefix .. index
	end
	units[#units + 1] = "target"
	units[#units + 1] = "mouseover"
	for unit in pairs(plates) do
		units[#units + 1] = unit
	end
	return units
end

-- The next player in range to buff. Someone who buffed you comes first while they are in sight; with nobody
-- waiting on that, the first need found is the answer. A player seen under two tokens is read once.
local seen = {}
function ns.NextNeed()
	local now = GetTime()
	for guid, entry in pairs(ns.buffedBy) do
		if now - entry.at > BUFFED_BY_SECONDS then
			ns.buffedBy[guid] = nil
		end
	end
	local lookForBuffer = next(ns.buffedBy) ~= nil
	wipe(seen)
	local fallback
	for _, unit in ipairs(Units()) do
		local guid = UnitExists(unit) and not C_Secrets.ShouldUnitIdentityBeSecret(unit) and UnitGUID(unit)
		if Readable(guid) and guid and not seen[guid] then
			seen[guid] = true
			local need = NeedFor(unit, guid)
			if need then
				if ns.buffedBy[guid] then
					need.buffedYou = true
					return need
				end
				if not lookForBuffer then
					return need
				end
				fallback = fallback or need
			end
		end
	end
	return fallback
end

-- The macro's lines for this need, or nil until the spell's name and rank text have loaded: /cast without
-- the rank casts the top rank, which a low-level player cannot take. A fight stops the macro, since its
-- text can only change out of combat and may name someone who has moved on.
function ns.MacroBody(need)
	local spell = need and C_Spell.GetSpellName(need.spellID)
	local rank = need and C_Spell.GetSpellSubtext(need.spellID)
	if not (spell and rank and rank ~= "" and need.name) then
		return nil
	end
	local cast = ("%s(%s)"):format(spell, rank)
	if Direct(need.unit) then
		return ("#showtooltip\n/stopmacro [combat]\n/cast [@%s] %s"):format(need.unit, cast)
	end
	-- /targetexact takes only that full name; [help,nodead] casts nothing on a miss with no friendly target.
	local back = UnitExists("target") and "/targetlasttarget" or "/cleartarget"
	return ("#showtooltip\n/stopmacro [combat]\n/targetexact %s\n/cast [help,nodead] %s\n%s"):format(need.name, cast,
		back)
end

-- Whether any buff of yours is known, and why there is no scan when there is none.
local anyKnown = false
local current
-- The last need traced, by its parts, so a refresh that changes nothing writes nothing and builds no line.
local tracedUnit, tracedSpell, tracedGUID, tracedWhy

local function TraceNext(need, why)
	if need then
		if need.unit == tracedUnit and need.spellID == tracedSpell and need.guid == tracedGUID then
			return
		end
		tracedUnit, tracedSpell, tracedGUID, tracedWhy = need.unit, need.spellID, need.guid, nil
		ns.toolkit:Trace(ns.module, "next: %s %s spell %d on %s%s", need.name, need.buff.key, need.spellID, need.unit,
			need.buffedYou and " (buffed you)" or "")
	elseif why ~= tracedWhy then
		tracedUnit, tracedSpell, tracedGUID, tracedWhy = nil, nil, nil, why
		ns.toolkit:Trace(ns.module, "next: none (%s)", why)
	end
end

-- The first time Buff Next would flag you, the game's own Yes/No dialog asks once, before the press: Yes keeps
-- Buff PvP-Flagged Players on, No turns it off. A player who set it on the options page is never asked.
local PVP_POPUP = "BUFFULATOR_BUFF_FLAGGED"
StaticPopupDialogs[PVP_POPUP] = {
	text = ns.L["Buffing %s would flag you for PvP. Buff PvP-flagged players?"],
	button1 = YES,
	button2 = NO,
	-- By button index, so Escape closes it without answering No (Blizzard_StaticPopup/StaticPopup.lua).
	selectCallbackByIndex = true,
	OnButton1 = function()
		ns.toolkit:Trace(ns.module, "pvp: asked, answered yes")
	end,
	OnButton2 = function()
		ns.toolkit:Trace(ns.module, "pvp: asked, answered no")
		ns.SetBuffFlagged(false)
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

local function AskAboutFlag(need)
	if ns.db.pvpAsked or InCombatLockdown() then
		return
	end
	ns.db.pvpAsked = true
	ns.toolkit:Trace(ns.module, "pvp: asking before buffing %s", need.name)
	StaticPopup_Show(PVP_POPUP, need.name)
end

-- One refresh per frame however many events arrive together.
local pending = false
local function Refresh()
	pending = false
	--@debug@
	local started = debugprofilestop()
	--@end-debug@
	local need, why
	if InCombatLockdown() then
		why = "combat"
	elseif not anyKnown then
		why = "you know no buff it casts"
	elseif C_Secrets.ShouldAurasBeSecret() then
		why = "the game hides buffs here"
	else
		need = ns.NextNeed()
		why = "nobody in range needs a buff of yours"
	end
	current = need
	if need and need.flagsYou then
		AskAboutFlag(need)
	end
	TraceNext(need, why)
	ns.ShowNeed(need)
	ns.UpdateMacro(need)
	--@debug@
	ns.toolkit:Time(ns.module, "refresh", started)
	--@end-debug@
end
function ns.RequestRefresh()
	if not pending then
		pending = true
		RunNextFrame(Refresh)
	end
end

-- Events that only matter to the scan. They are off in a fight and for a character who knows no buff of
-- ours, as Blizzard keeps costly events off while they cannot matter (Blizzard_UnitFrame/Shared/CompactUnitFrame.lua).
-- UNIT_IN_RANGE_UPDATE is a group member walking into or out of range; strangers have no such event.
local SCAN_EVENTS = { "UNIT_AURA", "UPDATE_MOUSEOVER_UNIT", "UNIT_IN_RANGE_UPDATE", "GROUP_ROSTER_UPDATE",
	"PLAYER_TARGET_CHANGED", "UNIT_LEVEL", "PLAYER_ROLES_ASSIGNED" }

local frame
local listening = false
-- The fight is passed in: InCombatLockdown is still false while PLAYER_REGEN_DISABLED is handled.
local function Listen(inFight)
	local want = anyKnown and not inFight
	if want == listening then
		return
	end
	listening = want
	for _, event in ipairs(SCAN_EVENTS) do
		if want then
			frame:RegisterEvent(event)
		else
			frame:UnregisterEvent(event)
		end
	end
end

-- A unit the scan reads: the update of any other unit (a pet, a hostile plate) cannot change who is next.
local function Scanned(unit)
	return unit == "player" or unit == "target" or unit == "mouseover" or plates[unit] ~= nil
		or unit:find("^party%d") ~= nil or unit:find("^raid%d") ~= nil
end

function ns.InitBuffs()
	ns.InitNeedFrame()
	local handlers = {}
	for _, event in ipairs(SCAN_EVENTS) do
		handlers[event] = ns.RequestRefresh
	end
	handlers.UNIT_AURA = function(unit)
		if Readable(unit) and Scanned(unit) then
			ns.RequestRefresh()
		end
	end
	-- Plates are kept in a fight too, so the set is right when the fight ends.
	handlers.NAME_PLATE_UNIT_ADDED = function(unit)
		plates[unit] = true
		if listening then
			ns.RequestRefresh()
		end
	end
	handlers.NAME_PLATE_UNIT_REMOVED = function(unit)
		plates[unit] = nil
		if listening then
			ns.RequestRefresh()
		end
	end
	handlers.SPELLS_CHANGED = function()
		anyKnown = LearnRanks()
		Listen(InCombatLockdown())
		ns.RequestRefresh()
	end
	handlers.PLAYER_REGEN_DISABLED = function()
		Listen(true)
		ns.RequestRefresh()
	end
	handlers.PLAYER_REGEN_ENABLED = function()
		Listen(false)
		ns.RequestRefresh()
	end
	-- The game reports every macro change, ours included; only the macro is checked, not the scan.
	handlers.UPDATE_MACROS = function()
		ns.UpdateMacro(current)
	end
	local later = {}
	for _, event in ipairs(SCAN_EVENTS) do
		later[event] = true
	end
	frame = ns.toolkit:EventFrame(ns.module, handlers, { later = later })
	handlers.SPELLS_CHANGED()
end
