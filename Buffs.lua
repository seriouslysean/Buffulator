-- Who needs a buff of yours, and the macro that casts it. Everything is decided by spell ID, unit
-- token and GUID; names are used only to reach a player outside your group, as /target does.
local _, ns = ...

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
local MAX_NAMEPLATES = 40
-- How long someone who buffed you stays first in line.
local BUFFED_BY_SECONDS = 120

for _, buff in ipairs(BUFFS) do
	buff.ranks = ns.RANKS[buff.key]
	-- Any rank of it, or of the group buff that covers it, counts as having it.
	buff.covered = {}
	for _, list in ipairs({ buff.ranks, ns.GROUP_RANKS[buff.key] }) do
		for _, spellID in ipairs(list) do
			buff.covered[spellID] = true
		end
	end
end

-- Players who put a buff on you lately: GUID -> { name, at }. Thanks.lua fills it.
ns.buffedBy = {}

-- The best rank you know that lands on a player of this level; the top rank you know when the level is hidden.
local function RankFor(buff, level)
	local best
	for _, spellID in ipairs(buff.ranks) do
		if IsPlayerSpell(spellID) then
			local learned = C_Spell.GetSpellLevelLearned(spellID)
			if not ns.Readable(level) or level < 1 or (learned or 0) <= level + RANK_REACH then
				best = spellID
			end
		end
	end
	return best
end

-- True, false, or nil when the client hides the unit's buffs: a hidden one may be yours.
local function HasBuff(unit, buff)
	for index = 1, 40 do
		local aura = C_UnitAuras.GetBuffDataByIndex(unit, index)
		if not aura then
			return false
		end
		if not ns.Readable(aura.spellId) then
			return nil
		end
		if buff.covered[aura.spellId] then
			return true
		end
	end
	return false
end

local function Allowed(buff, unit)
	if buff.who ~= "tanks" then
		return true
	end
	return UnitIsUnit(unit, "target") or ((UnitInParty(unit) or UnitInRaid(unit))
		and UnitGroupRolesAssigned(unit) == "TANK")
end

-- The first buff this unit needs from you, as { unit, guid, name, buff, spellID }, or nil.
local function NeedFor(unit)
	if not (UnitExists(unit) and UnitIsPlayer(unit) and UnitCanAssist("player", unit)) then
		return nil
	end
	if UnitIsDeadOrGhost(unit) or not UnitIsConnected(unit) then
		return nil
	end
	for _, buff in ipairs(BUFFS) do
		local spellID = RankFor(buff, UnitLevel(unit))
		if spellID and Allowed(buff, unit) and HasBuff(unit, buff) == false
			and C_Spell.IsSpellInRange(spellID, unit) ~= false then
			return { unit = unit, guid = UnitGUID(unit), name = GetUnitName(unit, true), buff = buff, spellID = spellID }
		end
	end
end

-- Units to look at, in the order they are offered: whoever buffed you, then you and your group, then
-- your target, mouseover and the friendly nameplates around you.
local function Units()
	local list = {}
	local prefix, count = "party", GetNumSubgroupMembers()
	if IsInRaid() then
		prefix, count = "raid", GetNumGroupMembers()
	end
	list[#list + 1] = "player"
	for index = 1, count do
		list[#list + 1] = prefix .. index
	end
	list[#list + 1] = "target"
	list[#list + 1] = "mouseover"
	for index = 1, MAX_NAMEPLATES do
		list[#list + 1] = "nameplate" .. index
	end
	return list
end

-- The next player in range to buff. Someone who buffed you comes first while they are in sight.
function ns.NextNeed()
	local now, units = GetTime(), Units()
	for guid, entry in pairs(ns.buffedBy) do
		if now - entry.at > BUFFED_BY_SECONDS then
			ns.buffedBy[guid] = nil
		end
	end
	local fallback
	for _, unit in ipairs(units) do
		local need = NeedFor(unit)
		if need then
			if ns.buffedBy[need.guid] then
				need.buffedYou = true
				return need
			end
			fallback = fallback or need
		end
	end
	return fallback
end

-- Units a macro can name in a cast. Anyone else is reached by /target and back
-- (docs/client-notes.md, test 7).
local function Direct(unit)
	return unit == "player" or unit == "target" or UnitInParty(unit) or UnitInRaid(unit)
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
	local back = UnitExists("target") and "/targetlasttarget" or "/cleartarget"
	return ("#showtooltip\n/stopmacro [combat]\n/target %s\n/cast %s\n%s"):format(need.name, cast, back)
end

-- One refresh per frame however many events arrive together.
local pending = false
local lastTrace
local function Refresh()
	pending = false
	--@debug@
	local started = debugprofilestop()
	--@end-debug@
	local need = not InCombatLockdown() and ns.NextNeed() or nil
	-- One line per change of who is next, with why, so the log reads as the player saw it.
	local line = InCombatLockdown() and "next: none (combat)"
		or need and ("next: %s %s spell %d on %s%s"):format(tostring(need.name), need.buff.key, need.spellID, need.unit,
			need.buffedYou and " (buffed you)" or "")
		or "next: none (nobody in range needs a buff of yours)"
	if line ~= lastTrace then
		lastTrace = line
		ns.Trace(line)
	end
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

local EVENTS = { "UNIT_AURA", "GROUP_ROSTER_UPDATE", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
	"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	"UNIT_LEVEL", "SPELLS_CHANGED", "PLAYER_ROLES_ASSIGNED", "UPDATE_MACROS" }

function ns.InitBuffs()
	ns.InitNeedFrame()
	local events = CreateFrame("Frame")
	for _, event in ipairs(EVENTS) do
		events:RegisterEvent(event)
	end
	events:SetScript("OnEvent", ns.RequestRefresh)
	--@debug@
	ns.toolkit:WatchEvents(ns.module, events)
	--@end-debug@
	ns.RequestRefresh()
end
