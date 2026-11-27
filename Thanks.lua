-- Thanks a player with an emote when a buff of theirs lands on you. Only a buff that is new counts: one
-- already on you when you log in or change zones, or one refreshed in place, is not thanked.
local _, ns = ...

-- Short auras (procs, auras from standing near someone) are not buffs a player chose to give.
local MIN_DURATION = 60
-- One thanks per player in this time, however often they buff you.
local COOLDOWN = 60
local PLAYER_GUID_PREFIX = "Player-"

-- The emotes offered, best fit for thanks first (docs/emotes.md), each with the number of its game strings
-- (EMOTEnn_CMD1 is its slash command in the player's language).
ns.EMOTES = {
	{ token = "THANK", number = 98 }, { token = "BOW", number = 17 }, { token = "SALUTE", number = 79 },
	{ token = "CHEER", number = 21 }, { token = "APPLAUD", number = 5 }, { token = "WAVE", number = 102 },
	{ token = "NOD", number = 68 }, { token = "CURTSEY", number = 34 },
}
-- Seconds to wait, as a range, so the thanks does not land on the same beat every time.
ns.DELAYS = {
	now = { 0.5, 1.5 },
	moment = { 2, 4 },
	later = { 5, 8 },
}

local lastThanked = {}
local lastEmote

local function Quiet()
	local db = ns.db
	if not db.thank then
		return true
	end
	if IsInRaid() then
		return not db.thankInRaid
	end
	return IsInGroup() and not db.thankInParty
end

-- One of the ticked emotes at random, never the same one twice in a row when there is a choice.
local function PickEmote()
	local ticked = {}
	for _, emote in ipairs(ns.EMOTES) do
		if ns.db["emote" .. emote.token] and emote.token ~= lastEmote then
			ticked[#ticked + 1] = emote.token
		end
	end
	if #ticked == 0 then
		-- Only the last one is ticked, or none is.
		return lastEmote and ns.db["emote" .. lastEmote] and lastEmote or nil
	end
	return ticked[math.random(#ticked)]
end

local function Emote(name, token)
	lastEmote = token
	-- The game's own emote, at the player by name.
	local perform = C_ChatInfo.PerformEmote or DoEmote
	perform(token, name)
end

local function Delay()
	local range = ns.DELAYS[ns.db.thankDelay] or ns.DELAYS.moment
	return range[1] + math.random() * (range[2] - range[1])
end

local function Skip(aura, why)
	ns.Trace(("aura %s: not thanked, %s"):format(tostring(ns.Readable(aura.spellId) and aura.spellId or "hidden"), why))
end

local function Landed(aura)
	if not (ns.Readable(aura.isHelpful) and aura.isHelpful) then
		return
	end
	if not ns.Readable(aura.duration) or aura.duration < MIN_DURATION then
		return Skip(aura, "shorter than a minute or hidden")
	end
	local guid = C_UnitAuras.GetAuraCasterGUID("player", aura.auraInstanceID)
	if not ns.Readable(guid) then
		return Skip(aura, "caster hidden")
	end
	if guid == UnitGUID("player") or guid:sub(1, #PLAYER_GUID_PREFIX) ~= PLAYER_GUID_PREFIX then
		return Skip(aura, "not from another player")
	end
	local name = UnitNameFromGUID(guid)
	if not ns.Readable(name) then
		return Skip(aura, "caster not named yet")
	end
	local now = GetTime()
	ns.buffedBy[guid] = { name = name, at = now }
	ns.Trace(("buffed by %s: %s"):format(name, tostring(aura.spellId)))
	if Quiet() then
		return Skip(aura, "thanks off here")
	end
	if lastThanked[guid] and now - lastThanked[guid] < COOLDOWN then
		return Skip(aura, "thanked them under a minute ago")
	end
	lastThanked[guid] = now
	-- Settings and the group can change during the delay.
	C_Timer.After(Delay(), function()
		local token = not Quiet() and PickEmote()
		if not token then
			ns.Trace("thanks held: thanks off here now, or no emote ticked")
			return
		end
		ns.Trace(("thanks: %s at %s"):format(token, name))
		Emote(name, token)
	end)
end

function ns.InitThanks()
	local events = CreateFrame("Frame")
	events:RegisterUnitEvent("UNIT_AURA", "player")
	--@debug@
	ns.toolkit:WatchEvents(ns.module, events)
	--@end-debug@
	events:SetScript("OnEvent", function(_, _, _, info)
		-- A full update is the client listing every aura again (login, zoning), not a buff landing. In a fight
		-- the client hides the update's fields: nothing can be read, so nothing is thanked.
		if not info or ns.Hidden(info.isFullUpdate) or ns.Hidden(info.addedAuras) then
			return
		end
		if info.isFullUpdate or not info.addedAuras then
			return
		end
		for _, aura in ipairs(info.addedAuras) do
			Landed(aura)
		end
	end)
end
