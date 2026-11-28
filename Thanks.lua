-- GPL-3.0 with additional terms under section 7: README.md, "License".

-- Thanks a player with an emote when a buff of theirs lands on you. Only a buff that is new counts: one
-- already on you when you log in or change zones, or one refreshed in place, is not thanked.
local _, ns = ...

-- Short auras (procs, auras from standing near someone) are not buffs a player chose to give.
local MIN_DURATION = 60
-- In a stream of buffs each one restarts the wait, but a thanks never waits longer than this.
local MAX_WAIT = 10
local PLAYER_GUID_PREFIX = "Player-"

-- The emotes offered, the default first, then in the order of the game's chat menu (docs/emotes.md), each with the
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
	quick = { 1, 3 },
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

-- The game's own emote, at the player by name, or at nobody when name is nil. PerformEmote says whether it went
-- out (ChatInfoDocumentation.lua); a refusal, in a fight or a chat lockdown, is false.
local function Emote(name, token)
	lastEmote = token
	local perform = C_ChatInfo.PerformEmote or DoEmote
	return perform(token, name) ~= false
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
		"result", sent and "sent" or "refused")
	-- Counted as thanked whatever PerformEmote returns: it returns false for an emote that went out
	-- (docs/client-notes.md), and trusting it thanked the same player again for their next buff.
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
	local guid = C_UnitAuras.GetAuraCasterGUID("player", aura.auraInstanceID)
	if not ns.toolkit.Readable(guid) then
		return Skip(aura, "caster_hidden")
	end
	if guid == UnitGUID("player") or guid:sub(1, #PLAYER_GUID_PREFIX) ~= PLAYER_GUID_PREFIX then
		return Skip(aura, "not_player")
	end
	local name = UnitNameFromGUID(guid)
	if not ns.toolkit.Readable(name) then
		return Skip(aura, "caster_unnamed")
	end
	local now = GetTime()
	ns.buffedBy[guid] = { name = name, at = now, spellID = ns.toolkit.Readable(aura.spellId) and aura.spellId or nil }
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
	local ends = now + aura.duration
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

-- In a fight the client hides an update's fields; a hidden one cannot be read, so nothing is thanked.
local function Hidden(value)
	return value ~= nil and not ns.toolkit.Readable(value)
end

function ns.InitThanks()
	ns.toolkit:EventFrame(ns.module, {
		UNIT_AURA = function(_, info)
			-- A full update is the client listing every aura again (login, zoning), not a buff landing.
			if not info or Hidden(info.isFullUpdate) or Hidden(info.addedAuras) or info.isFullUpdate
				or not info.addedAuras then
				return
			end
			for _, aura in ipairs(info.addedAuras) do
				Landed(aura)
			end
		end,
		-- Dying takes every buff off: the players who buff you again are thanked again.
		PLAYER_DEAD = function()
			thankedUntil = {}
		end,
	}, { unit = { UNIT_AURA = "player" } })
end
