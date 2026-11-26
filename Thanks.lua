-- Thanks a player with an emote when a buff of theirs lands on you. Only a buff that is new counts: one
-- already on you when you log in or change zones, or one refreshed in place, is not thanked.
local _, ns = ...

-- Short auras (procs, auras from standing near someone) are not buffs a player chose to give.
local MIN_DURATION = 60
-- One thanks per player in this time, however often they buff you.
local COOLDOWN = 60
local PLAYER_GUID_PREFIX = "Player-"

ns.EMOTES = { "THANK", "BOW", "SALUTE", "CHEER", "WAVE" }
ns.DELAYS = { 0, 2, 5, 10 }

local lastThanked = {}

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

local function Emote(name)
	-- The game's own emote, at the player by name; Forever restricts custom emote text, not these.
	local perform = C_ChatInfo.PerformEmote or DoEmote
	perform(ns.db.emote, name)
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
	C_Timer.After(ns.db.thankDelay, function()
		if Quiet() then
			ns.Trace("thanks held: thanks off here now")
			return
		end
		ns.Trace(("thanks: %s at %s"):format(ns.db.emote, name))
		Emote(name)
	end)
end

function ns.InitThanks()
	local events = CreateFrame("Frame")
	events:RegisterUnitEvent("UNIT_AURA", "player")
	--@debug@
	ns.toolkit:WatchEvents(ns.module, events)
	--@end-debug@
	events:SetScript("OnEvent", function(_, _, _, info)
		-- A full update is the client listing every aura again (login, zoning), not a buff landing.
		if not info or info.isFullUpdate or not info.addedAuras then
			return
		end
		for _, aura in ipairs(info.addedAuras) do
			Landed(aura)
		end
	end)
end
