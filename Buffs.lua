-- Who needs a buff of yours, and the macro that casts it. Everything is decided by spell ID, unit
-- token and GUID; names are used only to reach a player outside your group, as /targetexact does.
local _, ns = ...
local Readable = ns.toolkit.Readable

-- The order the key offers buffs in, each with the class that casts it (its options row shows for that class).
-- A druid casts their own Mark of the Wild and Thorns, so neither is offered to another druid.
-- castersFirst goes to everyone, players with mana first: it does less for a warrior or a rogue.
local BUFFS = {
	{ key = "MARK_OF_THE_WILD", class = "DRUID" },
	{ key = "THORNS", class = "DRUID" },
	{ key = "ARCANE_INTELLECT", class = "MAGE", castersFirst = true },
	{ key = "POWER_WORD_FORTITUDE", class = "PRIEST" },
	{ key = "DIVINE_SPIRIT", class = "PRIEST", castersFirst = true },
	{ key = "SHADOW_PROTECTION", class = "PRIEST" },
	{ key = "BLESSING_OF_KINGS", class = "PALADIN", blessing = true },
	{ key = "BLESSING_OF_MIGHT", class = "PALADIN", blessing = true },
	{ key = "BLESSING_OF_WISDOM", class = "PALADIN", blessing = true },
}
ns.BUFFS = BUFFS
-- Classes without mana; a druid in bear or cat form still has it.
local NO_MANA = { WARRIOR = true, ROGUE = true }
-- A player keeps one blessing from each paladin, so one is picked for them, the first that can be given (toolkit decision
-- 0095): your primary where it suits them, else their class's order, and Kings for a class that cannot be seen. Until
-- you know one of theirs that lands on them, they get any other you have.
-- Each order is what the class gains most outside a raid in Forever's sims; casters tie, and drinking favors Wisdom.
local KINGS, MIGHT, WISDOM = "BLESSING_OF_KINGS", "BLESSING_OF_MIGHT", "BLESSING_OF_WISDOM"
local BLESSINGS = {
	WARRIOR = { KINGS, MIGHT }, ROGUE = { KINGS, MIGHT },
	MAGE = { WISDOM, KINGS }, PRIEST = { WISDOM, KINGS }, WARLOCK = { WISDOM, KINGS },
	HUNTER = { KINGS, WISDOM },
	DRUID = { KINGS, WISDOM, MIGHT }, SHAMAN = { KINGS, WISDOM, MIGHT }, PALADIN = { KINGS, MIGHT, WISDOM },
}
local BLESSINGS_CLASS_HIDDEN = { KINGS }
-- A group member whose role is healer: the one case where what a player does can be read, and healing gains most from Wisdom.
local BLESSINGS_HEALER = { WISDOM, KINGS }
-- A cast lands on a player at most this many levels below the level its rank is learned at.
local RANK_REACH = 10
-- A bound on the walk over a unit's buffs; it stops at the first empty index long before this.
local MAX_BUFFS = 40
ns.MAX_BUFFS = MAX_BUFFS
-- How long someone who buffed you stays first in line.
local BUFFED_BY_SECONDS = 120
ns.BUFFED_BY_SECONDS = BUFFED_BY_SECONDS
-- How long they are offered with no unit to read, since they may have left; a guess.
local OFF_SCREEN_SECONDS = 30
ns.OFF_SCREEN_SECONDS = OFF_SCREEN_SECONDS
-- The ranks a player learns are their own spells (SpellBookDocumentation.lua, IsSpellKnown).
local PLAYER_BANK = Enum.SpellBookSpellBank.Player
-- Blizzard's own name join for a player outside the group, the name /targetexact matches
-- (Blizzard_FrameXMLUtil/Camelot/NameUtil.lua, GetUnmodifiedUnitFullName).
local FullName = NameUtil.GetUnmodifiedUnitFullName

-- Any rank of a buff, or of the group buff that covers it, counts as having it: spell ID -> buff. A single
-- rank's number is kept so a weaker one can be upgraded; a group version is never cast over.
local coveredBy, rankOf = {}, {}
local GROUP = math.huge
for _, buff in ipairs(BUFFS) do
	buff.ranks = ns.RANKS[buff.key]
	-- A short buff lapses between pulls, so a missing one waits behind every missing longer one.
	buff.short = ns.SHORT[buff.key] ~= nil
	-- A damage shield adds threat and helps only whoever is hit, so it goes to you and your group's tanks.
	buff.shield = ns.SHIELDS[buff.key] ~= nil
	-- Its checkbox on the options page; the blessings share one.
	buff.option = "buff" .. (buff.blessing and "BLESSINGS" or buff.key)
	for index, spellID in ipairs(buff.ranks) do
		coveredBy[spellID], rankOf[spellID] = buff, index
	end
	for _, spellID in ipairs(ns.GROUP_RANKS[buff.key]) do
		coveredBy[spellID], rankOf[spellID] = buff, GROUP
	end
end

-- You and your group are offered a buff again in its last 2 minutes, or 5 while you are already buffing, so
-- top-ups come in one run; strangers only once it is gone. Late and few prompts work best (toolkit decision 0080).
local REBUFF_LEAD = 120
local RUN_LEAD = 300
local RUN_SECONDS = 30
local lastCastAt
local function Lead()
	return lastCastAt and GetTime() - lastCastAt < RUN_SECONDS and RUN_LEAD or REBUFF_LEAD
end

-- Players who put a buff on you lately: GUID -> { name, at, spellID }. Thanks.lua fills it.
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
				ranks[#ranks + 1] = { spellID = spellID, learned = C_Spell.GetSpellLevelLearned(spellID) }
				-- The rank text the macro names may not be loaded yet; the scan runs again once it is, as
				-- Blizzard's spellbook does (Blizzard_UIPanels_Game/Vanilla/SpellBookFrame.lua).
				Spell:CreateFromSpellID(spellID):ContinueOnSpellLoad(ns.RequestRefresh)
			end
		end
		if #ranks > 0 then
			known[#known + 1] = { buff = buff, ranks = ranks }
		end
	end
	return #known > 0
end

-- Whether you know any buff to give.
function ns.KnowsBuff()
	return known[1] ~= nil
end

-- Whether a spell is a rank you know of a buff that is on.
function ns.CanGive(spellID)
	for _, entry in ipairs(known) do
		for _, rank in ipairs(entry.ranks) do
			if rank.spellID == spellID then
				return ns.options[entry.buff.option] ~= false
			end
		end
	end
	return false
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

-- Whether you cast this aura; nil when the client hides who did.
local function Mine(unit, aura)
	if not Readable(aura.auraInstanceID) then
		return nil
	end
	local caster = C_UnitAuras.GetAuraCasterGUID(unit, aura.auraInstanceID)
	if not Readable(caster) then
		return nil
	end
	return caster == UnitGUID("player")
end

-- One pass over a unit's buffs, read in one call as Blizzard's nameplates read them (Blizzard_NamePlateAuras.lua), into
-- ids, the instances of ours and of a tank's stance, and has: which of ours it wears, each as its strongest rank (GROUP for a group version)
-- and when it runs out (nil when it never does or the time is hidden, which counts as plenty left). False when the
-- client hides any of them, since a hidden one may be yours; else true, and how many had their time left hidden.
local pool = {}
-- How many of our buffs in the last scan had their time left hidden, for the working log: if the client hides
-- it, no top-up is ever offered (counted as plenty left), and the log is how that shows.
local timeHidden = 0
-- A group member wearing a tank's form or stance is a tank to a damage shield: the only sign another player gives without an
-- inspect, which the server drops when flooded (Blizzard_InspectUI/Camelot/Blizzard_InspectUI.lua). The spells taught to
-- players under these names (SpellName and SkillLineAbility, build 1.60.1.71139).
local TANK_AURAS = { [71] = true, [5487] = true, [9634] = true, [25780] = true, [407627] = true }
local function ReadBuffs(unit, has, ids)
	wipe(ids)
	for buff, worn in pairs(has) do
		pool[#pool + 1] = worn
		has[buff] = nil
	end
	local hidden, tank = 0, false
	for _, aura in ipairs(C_UnitAuras.GetUnitAuras(unit, "HELPFUL", MAX_BUFFS)) do
		if not (Readable(aura) and Readable(aura.spellId)) then
			return false, 0, false
		end
		tank = tank or TANK_AURAS[aura.spellId] == true
		local buff = coveredBy[aura.spellId]
		if (buff or TANK_AURAS[aura.spellId]) and Readable(aura.auraInstanceID) then
			ids[aura.auraInstanceID] = true
		end
		if buff then
			local worn = has[buff]
			if not worn then
				worn = table.remove(pool) or {}
				worn.rank, worn.expires, worn.duration, worn.mine, worn.casterHidden = 0, nil, nil, nil, nil
				has[buff] = worn
			end
			worn.rank = math.max(worn.rank, rankOf[aura.spellId])
			if buff.blessing then
				local mine = Mine(unit, aura)
				worn.mine = worn.mine or mine
				worn.casterHidden = worn.casterHidden or mine == nil
			end
			local expires, duration = aura.expirationTime, aura.duration
			if Readable(expires) and Readable(duration) and duration > 0 and expires > 0 then
				-- The one that lasts longest decides, so a fresh buff over an old one is not offered again.
				if worn.expires == nil or expires > worn.expires then
					worn.expires, worn.duration = expires, duration
				end
			elseif worn.expires ~= nil or worn.duration == nil then
				worn.expires, worn.duration = nil, 0
				if not (Readable(expires) and Readable(duration)) then
					hidden = hidden + 1
				end
			end
		end
	end
	return true, hidden, tank
end

-- Each unit's buffs as last read, by token, kept until the game says they changed: a UNIT_AURA for that token, a
-- plate, target or roster change, or the token now naming another player. Blizzard's raid frames read a unit's auras
-- the same way, only once marked dirty (Blizzard_UnitFrame/Shared/CompactUnitFrame.lua, CompactUnitFrame_CheckNeedsUpdate);
-- reading every player's buffs on every scan cost 4 ms a scan on the Deck, often 5 to 8 as plates came and went.
-- The mouseover is read each time and kept apart: it names whoever the cursor crosses.
local wearingOf, hovered = {}, { has = {}, ids = {} }
local function Wearing(unit, key)
	local entry = unit == "mouseover" and hovered or wearingOf[unit]
	if not entry or entry.key ~= key or entry == hovered then
		-- Reading buffs while the game hides them raises an error (SecretPredicatesDocumentation.lua, RequiresUnitAuraAccess),
		-- and a dungeon can hide them outside a fight. Nothing is kept, so the next look reads them.
		if C_Secrets.ShouldAurasBeSecret() then
			return nil
		end
		entry = entry or { has = {}, ids = {} }
		entry.key = key
		entry.readable, entry.hidden, entry.tank = ReadBuffs(unit, entry.has, entry.ids)
		wearingOf[unit] = entry ~= hovered and entry or nil
	end
	timeHidden = timeHidden + entry.hidden
	return entry.readable and entry.has or nil, entry.tank
end

-- Who each token names, as last read (Facts).
local factsOf = {}
-- A token's player and buffs are read again at its next scan; its tables are kept for that read. True if it held a player's.
local function Forget(unit)
	local entry = unit == "mouseover" and hovered or wearingOf[unit]
	local held = entry ~= nil and entry.key ~= nil
	if factsOf[unit] then
		factsOf[unit].kept = false
	end
	if entry then
		entry.key = nil
	end
	return held
end

local function ForgetAll()
	for unit in pairs(wearingOf) do
		Forget(unit)
	end
	-- The next scan asks who is there again. A token your group no longer fills is not read, so it names nobody.
	for _, facts in pairs(factsOf) do
		facts.kept, facts.exists = false, false
	end
end

-- The soonest a worn buff of you or your group enters its window: nothing else changes then, so a refresh is
-- asked for at that time (one timer, the earliest).
local windowTimer, windowAt
local function WatchWindow(at)
	if windowAt and windowAt <= at and windowAt > GetTime() then
		return
	end
	if windowTimer then
		windowTimer:Cancel()
	end
	windowAt = at
	windowTimer = C_Timer.NewTimer(math.max(at - GetTime(), 0), function()
		windowTimer, windowAt = nil, nil
		ns.RequestRefresh()
	end)
end

-- Why this unit should get this buff from you now: "missing", "upgrade" (a weaker single rank than the one you
-- would cast), "expiring" (you or your group, in its window) or "topoff" (a long buff with the percent of its time
-- you chose left or less, when the option is on); nil when not.
local function Wants(worn, myRank, close, buff)
	if not worn then
		return "missing"
	end
	if worn.rank ~= GROUP and myRank > worn.rank then
		return "upgrade"
	end
	if close and worn.expires and worn.rank ~= GROUP and myRank >= worn.rank then
		local opens = worn.expires - Lead()
		if GetTime() >= opens then
			return "expiring"
		end
		WatchWindow(opens)
	end
	-- A top-off never waits on a short buff, a group version or a time the client hides, and keeps behind every
	-- need above, including the expiring window.
	if ns.options.topOffBuffs and not buff.short and worn.rank ~= GROUP and myRank >= worn.rank
		and worn.expires and worn.duration and worn.duration > 0 then
		local opens = worn.expires - worn.duration * (ns.options.topOffPercent or ns.DEFAULTS.topOffPercent) / 100
		if GetTime() >= opens then
			return "topoff"
		end
		WatchWindow(opens)
	end
	return nil
end

-- Whether the unit is in your party or raid. The raid answer is hidden when the game restricts who a unit is
-- (UnitInRaid, SecretWhenUnitIdentityRestricted, UnitDocumentation.lua); a hidden answer counts as not in your
-- group, since testing it raises an error, and a stranger's /targetexact still reaches a group member.
local function InGroup(unit)
	local party, raid = UnitInParty(unit), UnitInRaid(unit)
	return (Readable(party) and party) or (Readable(raid) and raid ~= nil) or false
end

-- The nameplate tokens the game hands out (nameplate1 to nameplate40, UnitTokenRestrictedForAddOns in
-- Blizzard_APIDocumentationGenerated).
local MAX_PLATES = 40
-- Blizzard's MAX_PARTY_MEMBERS (Blizzard_UnitFrame/Shared/PartyFrame.lua) and MAX_RAID_MEMBERS
-- (Blizzard_FrameXMLBase/Shared/Constants.lua).
local MAX_PARTY, MAX_RAID = 4, 40
-- Every token the scan reads, built once: true, "party" for a party member's, or "plate" for a nameplate.
local PARTY_UNITS, RAID_UNITS, PLATE_UNITS = {}, {}, {}
local SCANNED = { player = true, target = true, mouseover = true }
local function Tokens(list, prefix, count, kind)
	for index = 1, count do
		list[index] = prefix .. index
		SCANNED[list[index]] = kind
	end
end
Tokens(PARTY_UNITS, "party", MAX_PARTY, "party")
Tokens(RAID_UNITS, "raid", MAX_RAID, true)
Tokens(PLATE_UNITS, "nameplate", MAX_PLATES, "plate")

-- Who a token names, kept with their buffs until the same events clear both (Forget): unit, exists, guid, name, key,
-- friend (a player you can buff), why not, and for one: class (nil when hidden), grouped, pvp, level. tank is set as their
-- buffs are read. In a crowd most tokens have not changed since the last scan. Each scan sets three more: gone, whether a
-- player who needs a buff was dead or offline (nil when not asked), needs, whether they can take one now, and second,
-- whether an earlier token named them.
local function Facts(unit)
	local facts = factsOf[unit]
	if facts and facts.kept then
		return facts
	end
	facts = facts or { unit = unit }
	factsOf[unit] = facts
	facts.guid, facts.name, facts.key, facts.friend, facts.why, facts.kept, facts.isYou, facts.tank =
		nil, nil, nil, false, nil, false, false, false
	local plate = SCANNED[unit] == "plate"
	local exists = UnitExists(unit)
	facts.exists = Readable(exists) and exists
	if not facts.exists then
		-- A plate event comes as one is filled; a group token can fill with none.
		facts.kept = plate
		return facts
	end
	-- A nameplate player's GUID can be hidden from addons while their name, buffs and range are not, so a player is told
	-- apart by GUID when it reads and by name when it does not. The name also finds a failed cast; a mob's is never needed.
	local guid = UnitGUID(unit)
	facts.guid = Readable(guid) and guid or nil
	local isPlayer, canAssist = UnitIsPlayer(unit), UnitCanAssist("player", unit)
	local told = Readable(isPlayer) and Readable(canAssist)
	facts.friend = told and isPlayer and canAssist or false
	facts.why = not told and "secret_unit" or not facts.friend and "not_friendly_player" or nil
	if not facts.guid or not told or facts.friend then
		local ok, read = pcall(FullName, unit)
		-- A name not loaded yet reads as Unknown, which /targetexact would look for.
		facts.name = ok and Readable(read) and read ~= UNKNOWNOBJECT and read or nil
	end
	facts.key = facts.guid or facts.name
	if unit == "target" then
		local isYou = UnitIsUnit("target", "player")
		facts.isYou = Readable(isYou) and isYou
	end
	if not facts.friend then
		-- A group member out of view can read as no friend, and no event says they came back.
		facts.kept = told and facts.guid ~= nil and (plate or unit == "target")
		return facts
	end
	local class, pvp, level = select(2, UnitClass(unit)), UnitIsPVP(unit), UnitLevel(unit)
	facts.class, facts.grouped = Readable(class) and class or nil, InGroup(unit)
	facts.pvp, facts.level = nil, Readable(level) and level or nil
	if Readable(pvp) then
		facts.pvp = pvp
	end
	-- Kept once complete: what the client has not told yet is asked for again at the next scan.
	facts.kept = unit ~= "mouseover" and facts.guid ~= nil and facts.name ~= nil
		and facts.class ~= nil and facts.level ~= nil and facts.level ~= 0
	return facts
end

-- The parts of Facts a buff is chosen by, for you as a fight starts and for a player off screen.
local learned = {}
local function Learn(unit)
	local class = select(2, UnitClass(unit))
	learned.unit, learned.class, learned.grouped, learned.tank = unit, Readable(class) and class or nil, InGroup(unit), false
	return learned
end

local function NoMana(class)
	return class ~= nil and NO_MANA[class] or false
end

local function Allowed(buff, them)
	if ns.options[buff.option] == false then
		return false
	end
	if buff.castersFirst and ns.options["buffNoMana" .. buff.key] == false and NoMana(them.class) then
		return false
	end
	if them.unit == "player" then
		return true
	end
	if buff.class == "DRUID" and them.class == "DRUID" then
		return false
	end
	if not buff.shield then
		return true
	end
	if not them.grouped then
		return false
	end
	local role = UnitGroupRolesAssigned(them.unit)
	return them.tank or (Readable(role) and role == "TANK")
end

-- The blessing that is this player's from you: the one they already wear from you, since another would wipe it; none when
-- a blessing's caster is hidden, as it may be yours; else the first of their class's they lack. One you gave for want of a
-- better comes back second, with the first of their class's you know now, which takes its place once it is due.
local function BlessingFor(them, level, wearing)
	if not known[1].buff.blessing then
		return nil
	end
	local mine, hidden
	for buff, worn in pairs(wearing) do
		if buff.blessing then
			mine = worn.mine and buff or mine
			hidden = hidden or worn.casterHidden
		end
	end
	if hidden or mine and not them.class then
		return mine
	end
	local order = them.class and BLESSINGS[them.class] or BLESSINGS_CLASS_HIDDEN
	local role = them.grouped and UnitGroupRolesAssigned(them.unit)
	if Readable(role) and role == "HEALER" then
		order = BLESSINGS_HEALER
	end
	if mine and tContains(order, mine.key) then
		return mine
	end
	local primary, fallback, suited = ns.options.primaryBlessing, nil, false
	for _, key in ipairs(order) do
		for _, entry in ipairs(known) do
			local buff = entry.buff
			if buff.key == key and RankFor(entry.ranks, level) then
				suited = true
				if not wearing[buff] and Allowed(buff, them) then
					-- Your primary comes first where the class's order has it; the "class" choice is no blessing's key.
					if key == primary then
						return buff, mine
					end
					fallback = fallback or buff
				end
			end
		end
	end
	if mine then
		return fallback or mine, fallback and mine
	elseif suited then
		return fallback
	end
	for _, entry in ipairs(known) do
		local buff = entry.buff
		if not wearing[buff] and Allowed(buff, them) and RankFor(entry.ranks, level) then
			return buff
		end
	end
end

-- Whether others of this need's group, or of the strangers, come before it: a warrior or rogue for a buff that goes to
-- casters first.
local function CanWait(need)
	return need.buff.castersFirst and NoMana(need.class)
end

-- Why a blessing of yours would be cast again now, nil when not.
local function OldWants(old, worn, level, close)
	for _, entry in ipairs(known) do
		local spellID = entry.buff == old and RankFor(entry.ranks, level)
		if spellID then
			return Wants(worn, rankOf[spellID], close, old)
		end
	end
end

-- Who comes first: the player you target, for any buff you can give, then the closest to you before the rest
-- (docs/design.md, "Who needs a buff"). A buff someone has none of comes before an upgrade or a top-up, except for your
-- target and a stranger who buffed you.
local TARGET, YOU, GROUP_BUFFED_YOU, GROUPED, GROUP_WAITS, BUFFED_YOU, STRANGER, STRANGER_WAITS, STRANGER_AWAY, TOP_UP,
	STRANGER_TOP_UP, TOPOFF_YOU, TOPOFF_GROUP, TOPOFF_STRANGER = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14
local function TierOf(need)
	-- A top-off comes after every need that exists without it, your target and a player who buffed you included;
	-- among top-offs, you first, then your group, then strangers.
	if need.why == "topoff" then
		return need.unit == "player" and TOPOFF_YOU or need.grouped and TOPOFF_GROUP or TOPOFF_STRANGER
	end
	if need.targeted then
		return TARGET
	end
	local close = need.unit == "player" or need.grouped
	if need.why == "missing" and close then
		return need.unit == "player" and YOU or need.buffedYou and GROUP_BUFFED_YOU or CanWait(need) and GROUP_WAITS or GROUPED
	elseif need.buffedYou and not close then
		return BUFFED_YOU
	elseif need.why ~= "missing" then
		return close and TOP_UP or STRANGER_TOP_UP
	end
	-- Hidden in a dungeon or raid, where they count as here (UnitIsAFK, UnitDocumentation.lua).
	local away = UnitIsAFK(need.unit)
	return Readable(away) and away and STRANGER_AWAY or CanWait(need) and STRANGER_WAITS or STRANGER
end

-- Which pass a need comes in: a buff they have none of (0), then a short buff they have none of (1), then a weaker
-- rank or a top-up (2), then a top-off (3). Tiers order each pass (docs/design.md, "Who needs a buff").
local function BandOf(need)
	if need.why == "topoff" then
		return 3
	end
	if need.tier >= TOP_UP then
		return 2
	end
	-- Your target and a stranger who buffed you come in the first pass for any buff you can give.
	return need.tier ~= TARGET and need.tier ~= BUFFED_YOU and need.why == "missing" and need.buff.short and 1 or 0
end

-- Which of one player's needs comes first: a missing buff, a missing short one, then a top-up, then a top-off.
local function PickRank(buff, why)
	if why == "topoff" then
		return 3
	end
	return why ~= "missing" and 2 or buff.short and 1 or 0
end

local function Gone(unit)
	return UnitIsDeadOrGhost(unit) or not UnitIsConnected(unit)
end

-- The first buff this unit needs from you, as { unit, guid, name, buff, spellID }, or nil and why not, with the spell
-- for a player out of its range. The client can hide who a unit is even out of combat
-- (RestrictedActionsConstantsDocumentation.lua), so a hidden one is passed over.
local function NeedFor(facts)
	if not facts.friend then
		return nil, facts.why
	end
	local unit = facts.unit
	-- Buffing a player whose PvP is on flags you when yours is off; group members are always buffed.
	local flagsYou = unit ~= "player" and not facts.grouped and facts.pvp == true and factsOf.player.pvp == false
	if flagsYou and not ns.options.buffFlagged then
		return nil, "flagged"
	end
	local wearing
	wearing, facts.tank = Wearing(unit, facts.key)
	if not wearing then
		return nil, "secret_auras"
	end
	local level = facts.level
	if not level then
		return nil, "secret_level"
	end
	local close = unit == "player" or facts.grouped
	-- On one player a missing buff comes before a missing short one, and both before a top-up.
	local pick, pickSpell, pickWhy, refused
	local blessing, old = BlessingFor(facts, level, wearing)
	local due = old and OldWants(old, wearing[old], level, close)
	for _, entry in ipairs(known) do
		local buff = entry.buff
		local offered = not buff.blessing or buff == blessing
		local allowed = offered and Allowed(buff, facts)
		refused = refused or (offered and not allowed and not wearing[buff])
		local spellID = allowed and RankFor(entry.ranks, level)
		local why
		if spellID and old and buff == blessing then
			why = due
		elseif spellID then
			why = Wants(wearing[buff], rankOf[spellID], close, buff)
		end
		if why and (not pick or PickRank(buff, why) < PickRank(pick, pickWhy)) then
			pick, pickSpell, pickWhy = buff, spellID, why
		end
	end
	-- The log says which: a level not known yet, a buff they lack that an option or rule keeps from them, or all worn.
	if not pick then
		return nil, level ~= LEVEL_TOO_HIGH and level < 1 and "level_unknown" or refused and "not_allowed" or "has_buffs"
	end
	-- No event says these for every token, so they are asked each scan, only of a player who needs a buff.
	facts.gone = Gone(unit)
	if facts.gone then
		return nil, "dead_or_offline"
	end
	-- Nil means the game could not check (Blizzard's API docs), as for a group member too far away to see, so only
	-- you count as in reach without an answer.
	-- Its answer is never hidden (IsSpellInRange, SpellDocumentation.lua: no secret return).
	local inRange = unit == "player" or C_Spell.IsSpellInRange(pickSpell, unit)
	if inRange == nil then
		return nil, "no_range_answer"
	end
	if inRange == false then
		return nil, "out_of_range", pickSpell
	end
	-- A macro names you, your target and your group in the cast; anyone else is reached by /targetexact and back
	-- (docs/design.md, "Buff Next").
	local direct = unit == "player" or unit == "target" or facts.grouped
	local name = direct and GetUnitName(unit, true) or facts.name
	-- Your target's or group member's name not loaded yet would put Unknown on the line.
	if not Readable(name) or name == UNKNOWNOBJECT then
		return nil, "secret_name"
	end
	local worn = wearing[pick == blessing and old or pick]
	local left = worn and worn.expires and math.floor(worn.expires - GetTime())
	return { unit = unit, guid = facts.guid, name = name, buff = pick, spellID = pickSpell, flagsYou = flagsYou, why = pickWhy,
		left = left, expires = worn and worn.expires, duration = worn and worn.duration,
		class = facts.class, grouped = facts.grouped, direct = direct }
end

-- The fight's list, set as a fight starts: every buff you can give, by pass (a long buff before a short one), then in
-- the order you know them. Restricted code reads no aura in a fight (RestrictedEnvironment.lua), so a press casts the
-- next one whatever is worn. A blessing is the one of yours you wear as the fight starts, else the first for your class.
local WORN_NOTHING = {}
function ns.FightSpells()
	local list = {}
	if not known[1] then
		return list
	end
	local level = UnitLevel("player")
	if not Readable(level) then
		return list
	end
	local them = Learn("player")
	-- One whose caster is hidden gives no answer, and a fight with no list casts nothing, so the class decides then.
	local blessing = BlessingFor(them, level, Wearing("player", UnitGUID("player")) or WORN_NOTHING)
		or BlessingFor(them, level, WORN_NOTHING)
	for index, entry in ipairs(known) do
		local buff = entry.buff
		local spellID = RankFor(entry.ranks, level)
		if spellID and (not buff.blessing or buff == blessing) and Allowed(buff, them) then
			list[#list + 1] = { spellID = spellID, order = PickRank(buff, "missing"), index = index }
		end
	end
	table.sort(list, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.index < b.index
	end)
	return list
end

-- Whether a unit may be a player you can buff; a hidden answer may be.
local function MaybeFriend(unit)
	local isPlayer, canAssist = UnitIsPlayer(unit), UnitCanAssist("player", unit)
	return not (Readable(isPlayer) and Readable(canAssist)) or (isPlayer and canAssist)
end

-- Units to look at: you and your group, your target, the friendly nameplates around you, then mouseover, last so
-- the name holds still as the cursor crosses a crowd. Reused each scan.
local units = {}
local function Units()
	wipe(units)
	local group, count = PARTY_UNITS, GetNumSubgroupMembers()
	if IsInRaid() then
		group, count = RAID_UNITS, GetNumGroupMembers()
	end
	units[#units + 1] = "player"
	for index = 1, count do
		units[#units + 1] = group[index]
	end
	units[#units + 1] = "target"
	-- Every nameplate token, read each scan: no plate event comes for a plate already up when the addon loads,
	-- so a set kept from the events would miss the players standing around you after a login or reload.
	for index = 1, MAX_PLATES do
		units[#units + 1] = PLATE_UNITS[index]
	end
	units[#units + 1] = "mouseover"
	return units
end

-- The next player in range to buff, by tier. A player seen under two tokens is read once. The order tokens are read in
-- changes at each refresh in a crowd, so the player on the line stays within their tier.
local seen = {}
-- Players whose cast failed (out of sight, a stronger buff, a /targetexact miss), by GUID, name and key: they go
-- behind everyone who can take a buff, and when only they are left, are tried again after a wait that doubles with
-- each failure in a row. Without it one such player stayed first and every press failed on them.
local RETRY_FIRST, RETRY_MOST = 5, 60
-- With no failure for this long, a player is taken as gone from the scan and starts over.
local FORGET_SECONDS = 120
local failures = {}
-- When each player who needs a buff came into reach, by key. One who leaves reach, or whose cast failed, starts over.
local reachedAt = {}
-- A stranger takes the line from a player still on it only once they have been in reach this long. At the edge of range one
-- comes and goes: 21 of 45 takeovers were over within a second (docs/design.md, "Who needs a buff").
local STAY_SECONDS = 1
-- The strangers a scan holds back.
local newcomers = {}
-- Nothing else may change as a stranger's second ends, so the line looks again then (one timer, the earliest).
local stayTimer, stayAt
local function WatchStay(at)
	if stayTimer and stayAt <= at then
		return
	end
	if stayTimer then
		stayTimer:Cancel()
	end
	stayAt = at
	stayTimer = C_Timer.NewTimer(math.max(at - GetTime(), 0), function()
		stayTimer = nil
		ns.RequestRefresh()
	end)
end
local function OnLine(need, shown)
	return shown ~= nil and need.key == shown.key and need.buff == shown.buff and need.why == shown.why
end
-- Whether a stranger is on the move. Hidden, they count as standing (GetUnitSpeed, UnitDocumentation.lua).
local function OnTheMove(need)
	if need.tier ~= STRANGER and need.tier ~= STRANGER_WAITS then
		return false
	end
	local speed = GetUnitSpeed(need.unit)
	return Readable(speed) and speed > 0
end
-- Whether a need comes before the best one so far. In one tier, the player on the line (shown) stays, even once they
-- stop; then strangers on the move come before those standing still, who are easier to reach later; then whoever has been
-- in reach longest.
local function Before(need, best, shown)
	if not best then
		return true
	elseif need.band ~= best.band then
		return need.band < best.band
	elseif need.tier ~= best.tier then
		return need.tier < best.tier
	elseif OnLine(need, shown) or OnLine(best, shown) then
		return OnLine(need, shown)
	elseif need.moving ~= best.moving then
		return need.moving
	end
	return reachedAt[need.key] < reachedAt[best.key]
end
local function Failure(guid, name)
	return (guid and failures[guid]) or (name and failures[name])
end
-- The last scan for the working log, one line when it changes and the gap has passed: how many units and friendly
-- players it read, how many nameplates the game gave, how many players need a buff, and why the others were passed over.
local skipped, lastScan, lastScanAt = {}, nil, nil
-- Why each player read this scan was passed over, by key, and the last line said about your target: the working log
-- says once per target and reason why the player you target is not offered, so a missed player can be asked about.
local whyByKey, tracedTarget = {}, nil
-- A crowd walking by changes the counts all the time: 381 lines in one minute in Stormwind on the test build.
-- A beta's log takes them a minute apart, a test build's 10 seconds.
local SCAN_SECONDS = ns.module.log.WORKING and 10 or 60
-- Whether this scan's line could be written, so nothing is counted for one that is dropped; a release drops them all.
local function Counting()
	return ns.module.log.BETA and (lastScanAt == nil or GetTime() - lastScanAt >= SCAN_SECONDS)
end
local function TraceScan(counts)
	local reasons = {}
	for reason in pairs(skipped) do
		reasons[#reasons + 1] = reason
	end
	table.sort(reasons)
	local fields = { "units", counts.units, "friendly", counts.friendly, "plates", counts.plates, "needs", counts.needs,
		"time_hidden", timeHidden }
	for _, reason in ipairs(reasons) do
		fields[#fields + 1] = reason
		fields[#fields + 1] = skipped[reason]
	end
	local summary = table.concat(fields, " ")
	if summary ~= lastScan then
		lastScan, lastScanAt = summary, GetTime()
		ns.module.log.beta("scan", unpack(fields))
	end
end

-- Players passed over only for range, and players in reach who need a buff, by token, with the spell to check: nothing
-- says when one walks into or out of reach (strangers have no range event, and a group member's UNIT_IN_RANGE_UPDATE
-- follows UnitInRange, not a spell's range; UnitDocumentation.lua). While there are any, their range alone is checked
-- every TOOLTIP_UPDATE_TIME, as Blizzard checks a quest item's range only while it is shown
-- (Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerShared.lua), and the scan runs again once one crosses. Nothing is
-- checked with none left, or in a fight.
local far, near, rangeTicker = {}, {}, nil
local function AnyCrossed()
	for unit, spellID in pairs(far) do
		if C_Spell.IsSpellInRange(spellID, unit) then
			return true
		end
	end
	for unit, spellID in pairs(near) do
		if not C_Spell.IsSpellInRange(spellID, unit) then
			return true
		end
	end
	return false
end
-- A ticker's step runs in pcall, so an error ends the watch until the next scan (toolkit docs/rules.md, "Resilience").
local function CheckRange()
	local ok, crossed = pcall(AnyCrossed)
	if not ok then
		rangeTicker:Cancel()
		rangeTicker = nil
		wipe(far)
		wipe(near)
		-- A player's log takes no free error text (toolkit docs/rules.md, "Builds for players").
		ns.module.log.release("range check failed", "error", ns.module.log.WORKING and crossed or nil)
	elseif crossed then
		ns.RequestRefresh()
	end
end
local function WatchRange()
	local any = next(far) or next(near)
	if any and not rangeTicker then
		rangeTicker = C_Timer.NewTicker(TOOLTIP_UPDATE_TIME, CheckRange)
	elseif not any and rangeTicker then
		rangeTicker:Cancel()
		rangeTicker = nil
	end
end

-- A player who just buffed you but has no unit to read: off screen, with no nameplate. For
-- OFF_SCREEN_SECONDS they are offered by name, the one the scan last read for them or the one their GUID gives
-- (GetPlayerInfoByGUID, PlayerScriptDocumentation.lua; its second name is the surname, as Blizzard_FrameXMLUtil/Camelot/
-- NameUtil.lua reads UnitNameUnmodified's), at the level it gives or, with none, the least level their own buff lands on. Their buffs, range and PvP flag cannot be read: a buff
-- the scan last saw on them or that you gave them is not offered, none is while flagged players are skipped, and a
-- cast that fails holds them back until its retry.
local NOTHING_WORN = {}
-- By GUID, for a player who buffed you: their name and buffs as the scan last read them.
local lastSeen = {}
-- By GUID: the buffs your presses landed on each player, each as { rank, expires, read }: when it runs out, and whether
-- a scan has read it on them since. Until its end is read, it counts for an hour, the longest any of these lasts (toolkit decision 0080).
local gaveTo = {}
local LONGEST_BUFF = 3600
local function UpdateGiven(given, has)
	for buff, gave in pairs(given) do
		local worn = has[buff]
		-- The weaker rank your cast replaced can still be read just after it lands.
		if worn and gave.was and worn.expires == gave.was then
			-- The one your cast renewed can still be read just after it lands, and says nothing of the new one.
			gave.read = false
		elseif worn and worn.rank >= gave.rank then
			gave.expires, gave.read = worn.expires or gave.expires, true
		elseif not worn and gave.read then
			-- Read on them before and not now: it is gone. Never read, it may not have shown on them yet.
			given[buff] = nil
		end
	end
end
-- Whether a buff last read on a player, or given to them, is on them yet; the scan runs again when it ends.
local function StillWorn(worn)
	if worn and worn.expires then
		if GetTime() >= worn.expires then
			return false
		end
		WatchWindow(worn.expires)
	end
	return worn ~= nil
end
local function OffScreenNeed(guid, buffer)
	if ns.options.buffFlagged == false or GetTime() - buffer.at >= OFF_SCREEN_SECONDS then
		return nil
	end
	local _, class, _, _, _, name, surname, level = GetPlayerInfoByGUID(guid)
	if not (Readable(class) and Readable(name)) then
		return nil
	end
	if not (Readable(level) and level > 0) then
		-- Their buff lands up to RANK_REACH levels below the level it is learned at.
		local castAt = buffer.spellID and C_Spell.GetSpellLevelLearned(buffer.spellID) or 0
		level = castAt > 0 and math.max(castAt - RANK_REACH, 1) or 0
	end
	local last = lastSeen[guid]
	name = last and last.name or NameUtil.GetFullNameWithoutRealm(name, Readable(surname) and surname or nil)
	-- A failed cast holds them back until its retry is due, as for any other player.
	local failure = Failure(guid, name)
	if level < 1 or seen[name] or (failure and failure.retryAt > GetTime()) then
		return nil
	end
	local worn, gave = last and last.worn or NOTHING_WORN, gaveTo[guid] or NOTHING_WORN
	-- The flag the scan last read. One never read is not warned about, as the line would claim what is not known.
	local yours = UnitIsPVP("player")
	local flagsYou = last ~= nil and last.flagged and Readable(yours) and not yours or false
	learned.unit, learned.class, learned.grouped, learned.tank = nil, class, false, false
	local blessing, old = BlessingFor(learned, level, worn)
	if old and StillWorn(worn[old]) then
		blessing = old
	end
	for _, entry in ipairs(known) do
		local buff = entry.buff
		local spellID = not (StillWorn(worn[buff]) or StillWorn(gave[buff])) and (not buff.blessing or buff == blessing)
			and Allowed(buff, learned) and RankFor(entry.ranks, level)
		if spellID then
			return { guid = guid, key = guid, name = name, scanName = name, buff = buff, spellID = spellID, why = "missing",
				class = class, grouped = false, direct = false, buffedYou = true, flagsYou = flagsYou }, failure
		end
	end
	return nil
end

function ns.NextNeed(shown)
	local now = GetTime()
	for guid, entry in pairs(ns.buffedBy) do
		if now - entry.at > BUFFED_BY_SECONDS then
			ns.buffedBy[guid] = nil
			lastSeen[guid] = nil
		end
	end
	-- The target line reads every scan's reasons, so only the counts wait out the gap.
	local logging = ns.module.log.WORKING
	local counts = Counting() and { units = 0, friendly = 0, plates = 0, needs = 0 }
	wipe(seen)
	wipe(skipped)
	wipe(whyByKey)
	local targetKey, targetName, targetHidden
	timeHidden = 0
	for key, entry in pairs(failures) do
		if now - entry.at > FORGET_SECONDS then
			failures[key] = nil
		end
	end
	-- The best need by tier, and a player whose cast failed for when there is none. The count on the line is who can take a
	-- buff now.
	-- A stranger just come in reach is kept apart, and takes no one's place while the player on the line still needs the buff.
	local best, onLine, retry, retryAt
	wipe(newcomers)
	local waiting, waitingTop = 0, 0
	-- Your target may be read under an earlier token, as a group member. You as your own target keep your place.
	local picked = Facts("target")
	local pickedKey = not picked.isYou and picked.key or nil
	for _, unit in ipairs(Units()) do
		local facts = unit == "target" and picked or Facts(unit)
		local exists, guid, name, key = facts.exists, facts.guid, facts.name, facts.key
		local plate = SCANNED[unit] == "plate"
		if unit == "target" and not facts.isYou then
			targetKey, targetName, targetHidden = key, name, exists and not key
		end
		if counts and exists then
			counts.units = counts.units + 1
			counts.plates = counts.plates + (plate and 1 or 0)
			if not key then
				skipped.secret_identity = (skipped.secret_identity or 0) + 1
			end
		end
		facts.gone, facts.needs, facts.second = nil, false, key ~= nil and seen[key] ~= nil
		if key and not facts.second then
			seen[key] = facts
			local failure = Failure(guid, name)
			local need, why, farSpell = NeedFor(facts)
			if unit ~= "player" and unit ~= "mouseover" then
				near[unit], far[unit] = need and need.spellID, farSpell
			end
			if need then
				-- Held back by GUID and by name, so a GUID that turns readable or hidden meanwhile still finds it.
				need.key, need.scanName = key, name
				need.targeted = key == pickedKey
				need.buffedYou = guid ~= nil and ns.buffedBy[guid] ~= nil
			end
			-- Only this player's own read: a token keeps its last player's until they are read.
			local read = unit == "mouseover" and hovered or wearingOf[unit]
			read = guid and read and read.key == key and read.readable and read
			local given = guid and gaveTo[guid] or NOTHING_WORN
			if read then
				UpdateGiven(given, read.has)
			end
			if read and ns.buffedBy[guid] and name then
				local last = lastSeen[guid] or { worn = {} }
				local flagged = UnitIsPVP(unit)
				last.name, last.flagged = name, Readable(flagged) and flagged
				wipe(last.worn)
				-- Copied, as the scan reuses its own tables; whose a blessing is decides which one they get (BlessingFor).
				for buff, worn in pairs(read.has) do
					last.worn[buff] = { mine = worn.mine, casterHidden = worn.casterHidden,
						expires = worn.expires or given[buff] and given[buff].expires }
				end
				lastSeen[guid] = last
			end
			if failure then
				local top, retryTop = need and need.why == "topoff", retry and retry.why == "topoff"
				if need and failure.retryAt <= now and (not retry or retryTop and not top
					or retryTop == top and failure.at < retryAt) then
					retry, retryAt = need, failure.at
				end
				why = "failed_before"
			end
			if logging and (failure or not need) then
				whyByKey[key] = why
			end
			if counts and failure then
				skipped[why] = (skipped[why] or 0) + 1
			elseif counts then
				local friendly = why ~= "not_friendly_player" and why ~= "secret_unit"
				counts.friendly = counts.friendly + (friendly and 1 or 0)
				if need then
					counts.needs = counts.needs + 1
				else
					skipped[why] = (skipped[why] or 0) + 1
				end
			end
			if need and not failure then
				need.counted = true
				-- The count leaves top-offs out while a real need is on the line; a top-off on the line counts its own.
				if need.why == "topoff" then
					waitingTop = waitingTop + 1
				else
					waiting = waiting + 1
				end
				facts.needs = true
				reachedAt[key] = reachedAt[key] or now
				need.tier = TierOf(need)
				need.band = BandOf(need)
				need.moving = OnTheMove(need)
				onLine = onLine or OnLine(need, shown)
				local stranger = unit ~= "player" and not need.grouped and not need.targeted
				if stranger and now - reachedAt[key] < STAY_SECONDS and not OnLine(need, shown) then
					newcomers[#newcomers + 1] = need
				elseif Before(need, best, shown) then
					best = need
				end
			end
		end
	end
	if not best or best.band > 0 or best.tier >= BUFFED_YOU then
		for guid, buffer in pairs(ns.buffedBy) do
			local need, failure
			if not seen[guid] then
				need, failure = OffScreenNeed(guid, buffer)
			end
			if need and failure then
				if not retry or retry.why == "topoff" or failure.at < retryAt then
					retry, retryAt = need, failure.at
				end
			elseif need then
				need.tier, need.moving, reachedAt[guid] = BUFFED_YOU, false, buffer.at
				need.band = BandOf(need)
				onLine = onLine or OnLine(need, shown)
				if Before(need, best, shown) then
					best = need
				end
			end
		end
	end
	for _, need in ipairs(newcomers) do
		-- One who would not go first anyway is not waited for.
		if Before(need, best, shown) then
			-- A top-off holds the line against no one who needs a buff more.
			if onLine and (shown.why ~= "topoff" or need.why == "topoff") then
				WatchStay(reachedAt[need.key] + STAY_SECONDS)
			else
				best = need
			end
		end
	end
	for key in pairs(reachedAt) do
		if not (seen[key] and seen[key].needs) then
			reachedAt[key] = nil
		end
	end
	local answer = best or retry
	if best and best.why == "topoff" and retry and retry.why ~= "topoff" then
		answer = retry
	end
	if answer then
		answer.others = (answer.why == "topoff" and waitingTop or waiting) - (answer.counted and 1 or 0)
	end
	-- A beta asks only why nobody was found.
	if counts and (logging or not answer) then
		TraceScan(counts)
	end
	if logging then
		-- One whose failed cast is tried again is offered, not passed over.
		local offered = answer and answer.key == targetKey
		local why = targetHidden and "secret_identity" or (targetKey and not offered and whyByKey[targetKey])
		local said = why and (targetKey or "?") .. why
		if why and why ~= "not_friendly_player" and said ~= tracedTarget then
			ns.module.log.working("target passed over", "name", targetName or "-", "reason", why)
		end
		tracedTarget = said
	end
	return answer
end
ns.NextNeed = ns.toolkit:Timed(ns.module, "scan", ns.NextNeed)

-- The macro's lines for this need, or nil until the spell's name and rank text have loaded: /cast without
-- the rank casts the top rank, which a low-level player cannot take. A fight stops the macro, since its
-- text can only change out of combat and may name someone who has moved on.
function ns.MacroBody(need)
	local spell = need and C_Spell.GetSpellName(need.spellID)
	local rank = need and C_Spell.GetSpellSubtext(need.spellID)
	-- A spell with one rank has no rank text.
	local ranked = need and #need.buff.ranks > 1
	if not (spell and need.name and (not ranked or (rank and rank ~= ""))) then
		return nil
	end
	local cast = ranked and ("%s(%s)"):format(spell, rank) or spell
	if need.direct then
		return ("#showtooltip\n/stopmacro [combat]\n/cast [@%s] %s"):format(need.unit, cast)
	end
	-- /targetexact takes only that full name; [help,nodead] casts nothing on a miss with no friendly target.
	-- A miss keeps the target you have, and the cast would land on them, so they are let go first: always, as you may
	-- pick one after this text is set.
	local back = UnitExists("target") and "/targetlasttarget" or "/cleartarget"
	return ("#showtooltip\n/stopmacro [combat]\n/cleartarget\n/targetexact %s\n/cast [help,nodead] %s\n%s"):format(
		need.name, cast, back)
end

-- Whether any buff of yours is known, and why there is no scan when there is none.
local anyKnown = false
local current
local AUTO_MACRO_SECONDS = 10
-- The need the macro holds, for the working log's line on each press.
function ns.CurrentNeed()
	return current
end
-- The last need traced, by its parts, so a refresh that changes nothing writes nothing and builds no line.
local tracedUnit, tracedSpell, tracedGUID, tracedWhy

local function TraceNext(need, why)
	if need then
		if need.unit == tracedUnit and need.spellID == tracedSpell and need.guid == tracedGUID and need.why == tracedWhy then
			return
		end
		tracedUnit, tracedSpell, tracedGUID, tracedWhy = need.unit, need.spellID, need.guid, need.why
		ns.module.log.working("next buff", "name", need.name, "buff", need.buff.key, "spell", need.spellID,
			"unit", need.unit, "why", need.why, "left_s", need.left, "buffed_you", need.buffedYou == true)
	elseif why ~= tracedWhy then
		tracedUnit, tracedSpell, tracedGUID, tracedWhy = nil, nil, nil, why
		ns.module.log.working("next buff", "none", true, "reason", why)
	end
end

-- The first time Buff Next would flag you, chat says so before the press. Not
-- the game's Yes/No dialog: opened from addon code it sets the controller's bindings tainted, which can
-- break Interact (Blizzard_StaticPopup/StaticPopupGamepad.lua). A player who set it on the options page is never told.
local function WarnFlag(need)
	local enemies = UnitFactionGroup("player") == "Horde" and FACTION_ALLIANCE or FACTION_HORDE
	ns.toolkit:SayOnce(ns.module, ns.account, "pvpAsked", ns.voice.flagged, need.name, enemies)
end

-- Blizzard's Always Show Nameplates and Friendly Player Nameplates (Options, Nameplates). Without both, out of
-- combat the only plate is your target's ("Nameplates by default are only shown in combat",
-- OPTION_TOOLTIP_UNIT_NAMEPLATES_AUTOMODE), so players outside your group are seen only as your target or mouseover.
local PLATE_CVARS = { "nameplateShowAll", "nameplateShowFriendlyPlayers" }

local function PlatesShown()
	for _, cvar in ipairs(PLATE_CVARS) do
		if not GetCVarBool(cvar) then
			return false
		end
	end
	return true
end

-- One refresh per frame however many events arrive together.
local function Refresh()
	local need, why
	wipe(far)
	wipe(near)
	if InCombatLockdown() then
		why = "combat"
	elseif not anyKnown then
		why = "no_buff_known"
	elseif UnitIsDeadOrGhost("player") then
		why = "you_are_dead"
	elseif C_Secrets.ShouldAurasBeSecret() then
		why = "auras_secret"
	else
		need = ns.NextNeed(current)
		why = "nobody_needs"
		if not PlatesShown() then
			ns.toolkit:SayOnce(ns.module, ns.account, "plateSettingsTold", ns.voice.plates)
		end
	end
	-- When the line began to name this player and buff, so the working log can tell how long a prompt waited
	-- for its press: the data for tuning the rebuff lead.
	if need and ns.options.showNeed then
		local same = current and need.key == current.key and need.spellID == current.spellID
		need.shownAt = same and current.shownAt or GetTime()
	end
	current = need
	if need and need.flagsYou then
		WarnFlag(need)
	end
	WatchRange()
	TraceNext(need, why)
	ns.UpdateMacro(need)
	-- The line names nobody while the button has no cast, as when the rank text has not loaded.
	need = need and ns.Armed() and need or nil
	local started = debugprofilestop()
	ns.ShowNeed(need)
	ns.toolkit:Time(ns.module, "line", started)
	started = debugprofilestop()
	ns.ShowTime(need and need.expires, need and need.spellID)
	ns.toolkit:Time(ns.module, "time left", started)
end
-- A burst of events (a crowd's auras, a roster change) shares one scan on the next frame.
ns.RequestRefresh = ns.toolkit:Coalesce(ns.module, Refresh, 0, "refresh")

-- A press is checked against what the game did with it: its own cast (matched by the cast's GUID, from
-- UNIT_SPELLCAST_SENT) landing clears it; a failure, or nothing at all (a /targetexact miss casts nothing and
-- says nothing), sends that player to the back. Each press is checked on its own, so quick repeats cannot hide a miss.
local CAST_WAIT = 1.5
local presses = {}

local function Settle(press)
	press.done = true
	for index = #presses, 1, -1 do
		if presses[index].done then
			table.remove(presses, index)
		end
	end
end

-- Any of the three may be missing; a list with a hole would stop at it.
local function PressKeys(press)
	return pairs({ guid = press.guid, name = press.scanName, key = press.key })
end

local function Hold(press, why)
	if press.done then
		return
	end
	Settle(press)
	local now = GetTime()
	local before = Failure(press.guid, press.scanName) or Failure(press.key)
	-- Pressed again before the wait ends, it is one burst on the same try, and one failure.
	local count = before and (now < before.retryAt and before.count or before.count + 1) or 1
	local wait = math.min(RETRY_FIRST * 2 ^ (count - 1), RETRY_MOST)
	local entry = { count = count, at = now, retryAt = now + wait }
	for _, key in PressKeys(press) do
		failures[key] = entry
	end
	ns.module.log.beta("held back", "name", press.name, "reason", why, "failures", count, "retry_s", wait)
	ns.RequestRefresh()
	-- Nothing else may change when the wait ends, so the line is asked to look again then.
	C_Timer.After(wait, ns.RequestRefresh)
end

-- After the secure click, on the release only: a key press sends a down and an up.
local function OnPress(_, _, down)
	-- In a fight a press casts from the fight's list, and the line still names someone until the next frame.
	if down or InCombatLockdown() then
		return
	end
	if ns.module.log.BETA then
		ns.module.log.beta("press", "name", current and current.name, "buff", current and current.buff.key,
			"spell", current and current.spellID, "unit", current and current.unit, "why", current and current.why,
			"left_s", current and current.expires and math.floor(current.expires - GetTime()),
			"duration_s", current and current.duration,
			"shown_s", current and current.shownAt and math.floor(GetTime() - current.shownAt),
			"nobody", not current and tracedWhy or nil)
	end
	if not current or not current.key or not ns.Armed() then
		return
	end
	-- A press during the global cooldown, or without the mana, casts nothing through no fault of the player, so it holds no
	-- one back.
	local cooldown = C_Spell.GetSpellCooldown(current.spellID)
	local _, noMana = C_Spell.IsSpellUsable(current.spellID)
	local press = { key = current.key, guid = current.guid, scanName = current.scanName, name = current.name,
		spellID = current.spellID, buff = current.buff, expires = current.expires,
		waiting = (cooldown and cooldown.isActive) or noMana }
	presses[#presses + 1] = press
	C_Timer.After(CAST_WAIT, function()
		-- A sent cast is settled by its own result, however long it takes.
		if press.castGUID then
			return
		end
		if press.waiting then
			Settle(press)
		else
			Hold(press, "no_cast")
		end
	end)
end

-- A name without its realm, as the cast's target may be written either way.
local function Bare(name)
	return name and name:match("^[^%-]+")
end

-- The game names the cast and its target as it is sent; the oldest press of that spell on that player still
-- waiting takes it, so the same spell cast by hand on someone else cannot settle a press.
local function CastSent(unit, target, castGUID, spellID)
	if unit ~= "player" or not (Readable(castGUID) and Readable(spellID)) then
		return
	end
	local targetName = Readable(target) and target ~= "" and Bare(target) or nil
	for _, press in ipairs(presses) do
		if not press.done and not press.castGUID and press.spellID == spellID
			and (not targetName or targetName == Bare(press.name)) then
			press.castGUID = castGUID
			return
		end
	end
end

local function CastEnded(failed)
	return function(unit, castGUID)
		if unit ~= "player" or not Readable(castGUID) then
			return
		end
		for _, press in ipairs(presses) do
			if press.castGUID == castGUID and not press.done then
				if failed then
					Hold(press, "failed")
				else
					ns.module.log.beta("cast", "result", "succeeded", "spell", press.spellID)
					-- The cast answers every press for it: an earlier one, made too soon to cast, may have taken its GUID.
					for _, other in ipairs(presses) do
						other.done = other.done or (other.key == press.key and other.spellID == press.spellID)
					end
					Settle(press)
					for _, key in PressKeys(press) do
						failures[key] = nil
					end
					if press.guid then
						gaveTo[press.guid] = gaveTo[press.guid] or {}
						gaveTo[press.guid][press.buff] = { rank = rankOf[press.spellID], expires = GetTime() + LONGEST_BUFF,
							was = press.expires }
					end
					lastCastAt = GetTime()
					-- The run's wider window opens now, and closes RUN_SECONDS later with nothing else changing.
					ns.RequestRefresh()
					C_Timer.After(RUN_SECONDS, ns.RequestRefresh)
				end
				return
			end
		end
	end
end

-- Events that only matter to the scan. They are off in a fight and for a character who knows no buff of
-- ours, as Blizzard keeps costly events off while they cannot matter (Blizzard_UnitFrame/Shared/CompactUnitFrame.lua).
-- UNIT_IN_RANGE_UPDATE is a group member walking into or out of range; strangers have no such event.
-- PLAYER_FLAGS_CHANGED is a player going away or coming back.
-- UNIT_FACTION is a player's PvP flag changing. It and UNIT_FLAGS, yours or theirs, can change whom you can buff
-- (Blizzard_AuraContainer/Blizzard_AuraContainerUtil.lua, AppendCandidateFilterUnitEvents).
-- UNIT_NAME_UPDATE brings a class or name not loaded before (Blizzard_UnitFrame/Shared/CompactUnitFrame.lua).
-- A plate addons may not touch has its own two events (Blizzard_NamePlates/Blizzard_NamePlates.lua).
-- PLAYER_ALIVE comes at a release or a resurrection, PLAYER_UNGHOST as a ghost takes its body back.
local SCAN_EVENTS = { "UNIT_AURA", "UPDATE_MOUSEOVER_UNIT", "UNIT_IN_RANGE_UPDATE", "GROUP_ROSTER_UPDATE",
	"PLAYER_TARGET_CHANGED", "UNIT_LEVEL", "PLAYER_ROLES_ASSIGNED", "NAME_PLATE_UNIT_ADDED",
	"NAME_PLATE_UNIT_REMOVED", "FORBIDDEN_NAME_PLATE_UNIT_ADDED", "FORBIDDEN_NAME_PLATE_UNIT_REMOVED",
	"UNIT_NAME_UPDATE", "PLAYER_FLAGS_CHANGED", "UNIT_FACTION", "UNIT_FLAGS", "PLAYER_DEAD", "PLAYER_ALIVE",
	"PLAYER_UNGHOST" }

local frame
local listening = false
-- The fight is passed in: InCombatLockdown is still false while PLAYER_REGEN_DISABLED is handled.
local function Listen(inFight)
	local want = anyKnown and not inFight
	if want == listening then
		return
	end
	listening = want
	-- Auras changed and players came and went unheard while the events were off.
	ForgetAll()
	wipe(reachedAt)
	for _, event in ipairs(SCAN_EVENTS) do
		if want then
			frame:RegisterEvent(event)
		else
			frame:UnregisterEvent(event)
		end
	end
end

-- A change on a token: its buffs are read again, and the scan runs only if a player you can buff is or was on it, so a
-- crowd of hostile plates and their auras starts none.
local function Changed(unit)
	-- The update of any other unit (a pet, a hostile plate's target) cannot change who is next.
	if not (Readable(unit) and SCANNED[unit]) then
		return
	end
	if Forget(unit) or MaybeFriend(unit) or (current and current.unit == unit) then
		ns.RequestRefresh()
	end
end

-- Flags change often, so only a changed answer to whether you can buff them starts a scan.
local function AssistChanged(unit)
	if not (Readable(unit) and SCANNED[unit]) then
		return
	end
	local changed = false
	-- Yours count for everyone. A group member who reads as no friend is not kept, so the last answer is asked of all.
	for token, facts in pairs(unit == "player" and factsOf or { [unit] = factsOf[unit] }) do
		if facts.exists and MaybeFriend(token) ~= facts.friend then
			Forget(token)
			changed = true
		end
	end
	if changed then
		ns.RequestRefresh()
	end
end

-- A value the client keeps from addons; nil is none.
local function Hidden(value)
	return value ~= nil and not Readable(value)
end

-- Whether a list of aura instances names one of these, or hides one.
local function NamesOurs(list, ids)
	for _, id in ipairs(list or {}) do
		if not Readable(id) or ids[id] then
			return true
		end
	end
	return false
end

-- Whether an aura update can change what a player wears of ours: Blizzard reads the same three lists
-- (Blizzard_UnitFrame/Shared/PartyMemberFrame.lua, UpdateAurasInternal).
local function TouchesOurs(unit, info)
	local entry = wearingOf[unit]
	if not (Readable(info) and entry and entry.key and entry.readable) then
		return true
	end
	-- In a fight, or as one starts, the fields are hidden.
	if Hidden(info.isFullUpdate) or Hidden(info.addedAuras) or Hidden(info.removedAuraInstanceIDs)
		or Hidden(info.updatedAuraInstanceIDs) then
		return true
	end
	-- An update that names no aura says nothing about them.
	if info.addedAuras == nil and info.removedAuraInstanceIDs == nil and info.updatedAuraInstanceIDs == nil then
		return true
	end
	if info.isFullUpdate then
		return true
	end
	if NamesOurs(info.removedAuraInstanceIDs, entry.ids) or NamesOurs(info.updatedAuraInstanceIDs, entry.ids) then
		return true
	end
	for _, aura in ipairs(info.addedAuras or {}) do
		if not Readable(aura.spellId) or coveredBy[aura.spellId] or TANK_AURAS[aura.spellId] then
			return true
		end
	end
	return false
end

function ns.InitBuffs()
	ns.InitNeedFrame()
	local handlers, later = {}, {}
	for _, event in ipairs(SCAN_EVENTS) do
		handlers[event], later[event] = ns.RequestRefresh, true
	end
	handlers.UNIT_AURA = function(unit, info)
		if not (Readable(unit) and SCANNED[unit]) then
			return
		end
		-- An aura on a mob or a hostile player says nothing of who they are.
		local facts = factsOf[unit]
		if facts and facts.kept and facts.exists and not facts.friend then
			return
		end
		-- The token the scan reads this player under has its own update. This one's buffs are read again if it is used.
		-- The mouseover is never kept, and in a raid a party token is never read.
		if SCANNED[unit] == "party" and IsInRaid() then
			return
		end
		if facts and facts.second and (facts.kept or unit == "mouseover") then
			if wearingOf[unit] then
				wearingOf[unit].key = nil
			end
			return
		end
		if TouchesOurs(unit, info) then
			Changed(unit)
		-- Who they are and what they wear stand, but a death or a return changes who is next.
		elseif facts and facts.gone ~= nil and Gone(unit) ~= facts.gone then
			ns.RequestRefresh()
		end
	end
	handlers.UNIT_LEVEL = Changed
	handlers.UNIT_NAME_UPDATE = Changed
	handlers.PLAYER_FLAGS_CHANGED = Changed
	-- A player's PvP flag (Blizzard_NamePlateUnitFrame.lua).
	handlers.UNIT_FACTION = function(unit)
		AssistChanged(unit)
		Changed(unit)
	end
	handlers.UNIT_FLAGS = AssistChanged
	handlers.UPDATE_MOUSEOVER_UNIT = function()
		local guid = UnitGUID("mouseover")
		local first = Readable(guid) and seen[guid]
		-- The last scan read this player whole under another token, they lack nothing or can still take it, and no scan
		-- stands on the cursor.
		if first and first.kept and hovered.key == nil and not (current and current.unit == "mouseover")
			and (first.gone == nil or first.needs and not Gone(first.unit)) then
			factsOf.mouseover.second = true
			return
		end
		Changed("mouseover")
	end
	handlers.PLAYER_TARGET_CHANGED = function()
		Forget("target")
		ns.RequestRefresh()
	end
	-- Party and raid tokens move to other players.
	handlers.GROUP_ROSTER_UPDATE = function()
		ForgetAll()
		ns.RequestRefresh()
	end
	-- A plate coming or going can change who is next.
	handlers.NAME_PLATE_UNIT_ADDED = Changed
	handlers.NAME_PLATE_UNIT_REMOVED = Changed
	handlers.FORBIDDEN_NAME_PLATE_UNIT_ADDED = Changed
	handlers.FORBIDDEN_NAME_PLATE_UNIT_REMOVED = Changed
	-- Well after login, so the game has read its macros and a duplicate is not made. From then on, whatever kept the macro
	-- from being made (a fight, no buff known yet) is asked about again as it ends.
	local macrosRead = false
	local function AutoMake()
		if macrosRead then
			ns.AutoMakeMacro()
		end
	end
	handlers.SPELLS_CHANGED = function()
		anyKnown = LearnRanks()
		Listen(InCombatLockdown())
		ns.RequestRefresh()
		AutoMake()
	end
	handlers.PLAYER_REGEN_DISABLED = function()
		-- While lockdown has not started (toolkit docs/game.md).
		ns.FightCast()
		Listen(true)
		ns.RequestRefresh()
		ns.ShowTime(nil)
	end
	handlers.PLAYER_REGEN_ENABLED = function()
		ns.FightOver()
		Listen(false)
		ns.RequestRefresh()
		AutoMake()
	end
	-- Only the macro is checked, not the scan.
	handlers.UPDATE_MACROS = function()
		ns.MacrosChanged(current)
	end
	handlers.UNIT_SPELLCAST_SENT = CastSent
	handlers.UNIT_SPELLCAST_SUCCEEDED = CastEnded(false)
	handlers.UNIT_SPELLCAST_FAILED = CastEnded(true)
	handlers.UNIT_SPELLCAST_FAILED_QUIET = CastEnded(true)
	frame = ns.toolkit:EventFrame(ns.module, handlers, { later = later, unit = {
		UNIT_SPELLCAST_SENT = "player", UNIT_SPELLCAST_SUCCEEDED = "player", UNIT_SPELLCAST_FAILED = "player", UNIT_SPELLCAST_FAILED_QUIET = "player" } })
	_G[ns.BUTTON_NAME]:HookScript("OnClick", OnPress)
	ns.macroButton:HookScript("OnClick", OnPress)
	handlers.SPELLS_CHANGED()
	C_Timer.After(AUTO_MACRO_SECONDS, function()
		macrosRead = true
		AutoMake()
	end)
end
