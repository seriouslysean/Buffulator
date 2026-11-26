-- Who needs a buff of yours, and the secure button that casts it. Everything is decided by spell ID, unit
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

-- True, false, or nil when the client hides some of the unit's buffs and none readable is this one.
local function HasBuff(unit, buff)
	local hidden = false
	for index = 1, 40 do
		local aura = C_UnitAuras.GetBuffDataByIndex(unit, index)
		if not aura then
			break
		end
		if not ns.Readable(aura.spellId) then
			hidden = true
		elseif buff.covered[aura.spellId] then
			return true
		end
	end
	if hidden then
		return nil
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

-- Units a secure cast can name directly. Anyone else is reached by /target and back
-- (docs/client-notes.md, test 7).
local function Direct(unit)
	return unit == "player" or unit == "target" or UnitInParty(unit) or UnitInRaid(unit)
end

-- Nil until the spell's name and rank text have loaded: /cast without the rank casts the top rank, which
-- a low-level player cannot take.
local function MacroFor(need)
	local spell = C_Spell.GetSpellName(need.spellID)
	local rank = C_Spell.GetSpellSubtext(need.spellID)
	if not (spell and rank and rank ~= "" and need.name) then
		return nil
	end
	local back = UnitExists("target") and "/targetlasttarget" or "/cleartarget"
	return ("/target %s\n/cast %s(%s)\n%s"):format(need.name, spell, rank, back)
end

-- "AnyDown", "AnyUp" follows the player's Cast on Key Down setting, as Tackletron's button does.
local button = CreateFrame("Button", ns.BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
button:RegisterForClicks("AnyDown", "AnyUp")

local ATTRIBUTES = { "type", "spell", "unit", "macrotext" }
local function Clear(self)
	for _, attribute in ipairs(ATTRIBUTES) do
		self:SetAttribute(attribute, nil)
	end
end

-- Insecure code may set a secure button's attributes out of combat, so PreClick picks the player and
-- PostClick clears it: a later press never reuses an old target. In combat the key does nothing.
button:SetScript("PreClick", function(self)
	if InCombatLockdown() then
		return
	end
	Clear(self)
	local need = ns.NextNeed()
	ns.Trace(("press: %s %s %s"):format(tostring(need and need.name), tostring(need and need.unit),
		tostring(need and need.spellID)))
	if not need then
		return
	end
	if Direct(need.unit) then
		self:SetAttribute("type", "spell")
		self:SetAttribute("spell", need.spellID)
		self:SetAttribute("unit", need.unit)
	else
		local macro = MacroFor(need)
		if macro then
			self:SetAttribute("type", "macro")
			self:SetAttribute("macrotext", macro)
		end
	end
end)
button:SetScript("PostClick", function(self)
	if not InCombatLockdown() then
		Clear(self)
	end
end)

-- One refresh per frame however many events arrive together.
local pending = false
local function Refresh()
	pending = false
	ns.ShowNeed(not InCombatLockdown() and ns.NextNeed() or nil)
end
function ns.RequestRefresh()
	if not pending then
		pending = true
		RunNextFrame(Refresh)
	end
end

local EVENTS = { "UNIT_AURA", "GROUP_ROSTER_UPDATE", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
	"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	"UNIT_LEVEL", "SPELLS_CHANGED", "PLAYER_ROLES_ASSIGNED" }

function ns.InitBuffs()
	ns.InitNeedFrame()
	local events = CreateFrame("Frame")
	for _, event in ipairs(EVENTS) do
		events:RegisterEvent(event)
	end
	events:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_REGEN_ENABLED" then
			Clear(button)
		end
		ns.RequestRefresh()
	end)
	ns.RequestRefresh()
end
