-- Thanks a player with an emote when a buff of theirs lands on you. Only a buff that is new counts: one
-- already on you when you log in or change zones, or one refreshed in place, is not thanked.
local _, ns = ...

-- Short auras (procs, auras from standing near someone) are not buffs a player chose to give.
local MIN_DURATION = 60
-- In a stream of buffs each one restarts the wait, but a thanks never waits longer than this.
local MAX_WAIT = 10

-- The emotes offered, the default first, then in the order of the game's chat menu (docs/design.md, "Emotes"), each with the
-- number of its game strings (EMOTEnn_CMD1 is its slash command in the player's language). aimedOnly: its line at
-- nobody is not thanks (/praise: "praises the Light."), so it is left out when several players are thanked at once.
ns.EMOTES = {
	{ token = "THANK", number = 98 }, { token = "WAVE", number = 102 }, { token = "BOW", number = 17 },
	{ token = "APPLAUD", number = 5 }, { token = "FLEX", number = 42 }, { token = "ROAR", number = 76 },
	{ token = "SALUTE", number = 79 }, { token = "CHEER", number = 21 }, { token = "NOD", number = 68 },
	{ token = "CURTSEY", number = 34 }, { token = "COMMEND", number = 154 }, { token = "HIGHFIVE", number = 380 },
	{ token = "PRAISE", number = 123, aimedOnly = true }, { token = "SMILE", number = 145 },
}
-- Seconds to wait, as a range, so the thanks does not land on the same beat every time.
ns.DELAYS = {
	quick = { 2, 4 },
	relaxed = { 3, 5 },
}

-- GUID -> the time their buff runs out: a player is thanked again only after that, so once per buff.
local thankedUntil = {}
-- The thanks waiting out its delay: the names it is for, each player's GUID with when their buff runs out,
-- when it began, and its timer.
local waiting
local lastEmote

-- Away or stealthed, an emote speaks for someone not at the keys, or gives a hidden player away. A hidden answer
-- (UnitIsAFK is secret in a chat lockdown, UnitDocumentation.lua) counts as away: the game refuses the emote then too.
local function Away()
	local afk = UnitIsAFK("player")
	return IsStealthed() or not ns.toolkit.Readable(afk) or afk
end

local function Quiet()
	local db = ns.db
	if not db.thank then
		return true
	end
	if Away() then
		return true
	end
	if IsInRaid() then
		return not db.thankInRaid
	end
	return IsInGroup() and not db.thankInParty
end

-- One of the checked emotes at random, never the same one twice in a row when there is a choice; aimed is false
-- when the emote goes out at nobody.
local function PickEmote(aimed)
	local checked, last = {}, nil
	for _, emote in ipairs(ns.EMOTES) do
		if ns.db["emote" .. emote.token] and (aimed or not emote.aimedOnly) then
			if emote.token == lastEmote then
				last = emote.token
			else
				checked[#checked + 1] = emote.token
			end
		end
	end
	-- Only the last one is left, or none is.
	return #checked > 0 and checked[math.random(#checked)] or last
end

-- The game's own emote, at the player by name, or at nobody when name is nil. Its result is
-- for the working log only: PerformEmote also returns false for an emote that went out (docs/design.md, "Thanks").
local function Emote(name, token)
	lastEmote = token
	return C_ChatInfo.PerformEmote(token, name) ~= false
end

local function Delay()
	local range = ns.DELAYS[ns.db.thankDelay] or ns.DELAYS.quick
	return range[1] + math.random() * (range[2] - range[1])
end

-- Settings and the group can change during the wait, so they are checked again when it ends.
local function SendThanks()
	local names, buffs = waiting.names, waiting.buffs
	waiting = nil
	if Quiet() then
		ns.toolkit:Trace(ns.module, "thanks held", "reason", "quiet")
		return
	end
	local target = #names == 1 and names[1] or nil
	local token = PickEmote(target ~= nil)
	if not token then
		ns.toolkit:Trace(ns.module, "thanks held", "reason", "no_emote")
		return
	end
	local sent = Emote(target, token)
	ns.toolkit:Trace(ns.module, "thanks", "emote", token, "target", target, "players", #names,
		"returned", sent)
	-- Counted as thanked whatever PerformEmote returns, or a player is thanked again for their next buff.
	local now = GetTime()
	for guid, ends in pairs(thankedUntil) do
		if ends <= now then
			thankedUntil[guid] = nil
		end
	end
	for guid, ends in pairs(buffs) do
		thankedUntil[guid] = ends
	end
end

local function Skip(aura, why)
	ns.toolkit:Trace(ns.module, "aura skipped", "spell",
		ns.toolkit.Readable(aura.spellId) and aura.spellId or "hidden", "reason", why)
end

local function Landed(aura)
	if not (ns.toolkit.Readable(aura.isHelpful) and aura.isHelpful) then
		return
	end
	if not ns.toolkit.Readable(aura.duration) or aura.duration < MIN_DURATION then
		return Skip(aura, "short")
	end
	if not ns.toolkit.Readable(aura.auraInstanceID) then
		return Skip(aura, "caster_hidden")
	end
	local guid = C_UnitAuras.GetAuraCasterGUID("player", aura.auraInstanceID)
	if not ns.toolkit.Readable(guid) then
		return Skip(aura, "caster_hidden")
	end
	if guid == UnitGUID("player") or not C_PlayerInfo.GUIDIsPlayer(guid) then
		return Skip(aura, "not_player")
	end
	local name = UnitNameFromGUID(guid)
	if not ns.toolkit.Readable(name) then
		return Skip(aura, "caster_unnamed")
	end
	local now = GetTime()
	-- Read after a fight, a buff landed earlier: it ran from its end less its duration.
	local ends = ns.toolkit.Readable(aura.expirationTime) and aura.expirationTime > 0 and aura.expirationTime
		or now + aura.duration
	ns.buffedBy[guid] = { name = name, at = math.min(now, ends - aura.duration),
		spellID = ns.toolkit.Readable(aura.spellId) and aura.spellId or nil }
	ns.IncomingLanded()
	ns.toolkit:Trace(ns.module, "buffed by", "name", name, "spell", aura.spellId)
	if Quiet() then
		return Skip(aura, "quiet")
	end
	if thankedUntil[guid] and now < thankedUntil[guid] then
		return Skip(aura, "thanked")
	end
	-- Buffs that keep landing restart the wait, so one emote covers them all: at the player when there is one,
	-- at nobody when there are several. A second buff from the same player adds no second name.
	if waiting then
		if not waiting.buffs[guid] then
			table.insert(waiting.names, name)
		end
		waiting.timer:Cancel()
	else
		waiting = { names = { name }, buffs = {}, began = now }
	end
	waiting.buffs[guid] = math.max(waiting.buffs[guid] or 0, ends)
	local wait = math.min(Delay(), waiting.began + MAX_WAIT - now)
	waiting.timer = C_Timer.NewTimer(math.max(wait, 0), SendThanks)
end

-- In a fight the client hides an update's fields (C_Secrets.ShouldAurasBeSecret), so a buff that lands then cannot be
-- read as it lands (docs/design.md, "Thanks").
local function Hidden(value)
	return value ~= nil and not ns.toolkit.Readable(value)
end

-- Your buffs' spell IDs for the log, or "hidden".
local function BuffList()
	if C_Secrets.ShouldAurasBeSecret() then
		return "hidden"
	end
	local spells = {}
	for index = 1, ns.MAX_BUFFS do
		local aura = C_UnitAuras.GetBuffDataByIndex("player", index)
		if aura == nil then
			break
		end
		if not ns.toolkit.Readable(aura) or Hidden(aura.spellId) then
			return "hidden"
		end
		spells[#spells + 1] = aura.spellId
	end
	return table.concat(spells, ",")
end

-- When the fight not yet caught up began, and the aura instances worn then. Blizzard's aura frames read every aura again
-- as a fight starts and ends (Blizzard_AuraContainer/Blizzard_CustomAuraContainer.lua, FullAuraRefreshEvents). Once buffs
-- read again, a buff that began after this, by its end less its duration, landed in the fight and is thanked then, unless
-- its instance was worn as it began: a refresh in place moves its end but keeps its instance. The start alone decides
-- when the instances could not be read as it began.
local fightAt, wornAtFight
local hiddenInFight = 0

-- The aura instances on you now, or nil while they read hidden.
local function Instances()
	if C_Secrets.ShouldAurasBeSecret() then
		return nil
	end
	local ids = {}
	for index = 1, ns.MAX_BUFFS do
		local aura = C_UnitAuras.GetBuffDataByIndex("player", index)
		if aura == nil then
			return ids
		end
		if not ns.toolkit.Readable(aura) or Hidden(aura.auraInstanceID) then
			return nil
		end
		if aura.auraInstanceID ~= nil then
			ids[aura.auraInstanceID] = true
		end
	end
	return ids
end

-- The log lists your buffs at a fight's edges and a full update, so a buff that came then shows; the walk is skipped
-- while nothing is logged.
local function Logging()
	return ns.toolkit:IsLogging(ns.module)
end

-- After a fight, once buffs read again: each buff that began in it goes through Landed as if it had just. One already
-- read as it landed is not thanked twice: its player counts as thanked, or is already in the waiting thanks.
local function CatchUp()
	-- In the fight a buff that reads goes through Landed as it lands; one hidden waits for the fight's end.
	if not fightAt or InCombatLockdown() or C_Secrets.ShouldAurasBeSecret() then
		return
	end
	local auras = {}
	for index = 1, ns.MAX_BUFFS do
		local aura = C_UnitAuras.GetBuffDataByIndex("player", index)
		if aura == nil then
			break
		end
		if not ns.toolkit.Readable(aura) or Hidden(aura.duration) or Hidden(aura.expirationTime) then
			return
		end
		auras[#auras + 1] = aura
	end
	local began, worn = fightAt, wornAtFight
	fightAt, wornAtFight = nil, nil
	if hiddenInFight > 0 then
		ns.toolkit:Trace(ns.module, "fight auras hidden", "updates", hiddenInFight)
	end
	hiddenInFight = 0
	for _, aura in ipairs(auras) do
		local duration, ends = aura.duration, aura.expirationTime
		local kept = worn and ns.toolkit.Readable(aura.auraInstanceID) and worn[aura.auraInstanceID]
		if duration and ends and duration > 0 and ends > 0 and ends - duration >= began and not kept then
			Landed(aura)
		end
	end
end

function ns.InitThanks()
	ns.toolkit:EventFrame(ns.module, {
		UNIT_AURA = function(_, info)
			if not info or Hidden(info.isFullUpdate) or Hidden(info.addedAuras) then
				hiddenInFight = hiddenInFight + 1
				return CatchUp()
			end
			-- Every buff that began in a fight, the ones this update adds too.
			if fightAt then
				CatchUp()
				if not fightAt then
					return
				end
			end
			-- A full update is the client listing every aura again (login, zoning), not a buff landing. The log lists your
			-- buffs then, so a buff that came in one shows.
			if info.isFullUpdate then
				if Logging() then
					ns.toolkit:Trace(ns.module, "aura full update", "buffs", (BuffList()))
				end
				return
			end
			for _, aura in ipairs(info.addedAuras or {}) do
				Landed(aura)
			end
		end,
		PLAYER_REGEN_DISABLED = function()
			if not fightAt then
				fightAt, wornAtFight, hiddenInFight = GetTime(), Instances(), 0
			end
			if Logging() then
				ns.toolkit:Trace(ns.module, "fight start", "buffs", (BuffList()))
			end
		end,
		PLAYER_REGEN_ENABLED = function()
			if Logging() then
				ns.toolkit:Trace(ns.module, "fight end", "buffs", (BuffList()))
			end
			CatchUp()
		end,
		-- Dying takes every buff off: the players who buff you again are thanked again.
		PLAYER_DEAD = function()
			wipe(thankedUntil)
		end,
	}, { unit = { UNIT_AURA = "player" } })
end
