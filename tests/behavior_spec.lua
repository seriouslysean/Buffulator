-- Offline specs: the addon's real files on the toolkit's stand-in client, plus a small world of players with
-- levels, buffs and range. Each case names the bug it guards; protected casts only run in the client.
-- busted's own names are kept before this file switches to the client's real globals, which the addon
-- files read and busted's private spec environment would hide.
local describe, it, before_each, after_each, assert = describe, it, before_each, after_each, assert
setfenv(1, getfenv(0))
local repo = os.getenv("BUFFULATOR_REPO") or "."
local client = dofile(repo .. "/Libs/JigBoltgripToolkit/tests/stubs.lua")

local ADDON = "Buffulator"
local MARK, MARK_2, MARK_3, GIFT = 1126, 5232, 6756, 21849
local THORNS = 467
-- Levels the ranks are learned at (SpellLevels.BaseLevel, build 1.60.1.71139).
local LEARNED = { [1126] = 1, [5232] = 10, [6756] = 20, [5234] = 30, [467] = 6, [782] = 14, [1075] = 24 }
local SUBTEXT = { [1126] = "Rank 1", [5232] = "Rank 2", [6756] = "Rank 3", [467] = "Rank 1", [782] = "Rank 2",
	[1075] = "Rank 3" }
local NAMES = { [1126] = "Mark of the Wild", [5232] = "Mark of the Wild", [6756] = "Mark of the Wild",
	[467] = "Thorns", [782] = "Thorns", [1075] = "Thorns" }
-- A level 29 druid.
local KNOWN = { [1126] = true, [5232] = true, [6756] = true, [467] = true, [782] = true, [1075] = true }

local BASE_KNOWN = {}
for id in pairs(KNOWN) do BASE_KNOWN[id] = true end

local world
local function reset()
	-- Each case loads the addon afresh; the last load's frames must not hear this one's events.
	client.ClearFrames()
	for id in pairs(KNOWN) do KNOWN[id] = nil end
	for id in pairs(BASE_KNOWN) do KNOWN[id] = true end
	for i = #client.chat, 1, -1 do client.chat[i] = nil end
	world = {
		combat = false, raid = false, now = 100, cvars = {}, timers = {}, frames = {}, emotes = {}, subtext = SUBTEXT, macros = {}, loading = {},
		units = {
			player = { guid = "Player-1-0001", name = "Tester", level = 29, auras = { MARK_3, 1075 } },
		},
	}
end

local function U(unit)
	return world.units[unit]
end
local function same(a, b)
	return U(a) and U(b) and U(a).guid == U(b).guid
end

-- The client calls the addon reads, answered from the world (signatures from Blizzard's API docs).
UnitExists = function(unit) return U(unit) ~= nil end
UnitIsPlayer = function(unit) return U(unit) ~= nil and not U(unit).mob end
UnitCanAssist = function(_, unit) return U(unit) ~= nil and not U(unit).mob end
UnitIsDeadOrGhost = function(unit) return U(unit) ~= nil and U(unit).dead == true end
UnitIsConnected = function() return true end
UnitLevel = function(unit) return U(unit) and U(unit).level or 0 end
UnitGUID = function(unit) return U(unit) and U(unit).guid end
GetUnitName = function(unit) return U(unit) and U(unit).name end
-- You are a druid, and anyone else a priest, unless the world says otherwise.
UnitClass = function(unit)
	local class = U(unit) and U(unit).class or (same(unit, "player") and "DRUID" or "PRIEST")
	return class, class
end
UnitIsUnit = function(a, b) return same(a, b) end
UnitInParty = function(unit) return U(unit) and U(unit).party or false end
UnitInRaid = function() return nil end
UnitGroupRolesAssigned = function(unit) return U(unit) and U(unit).role or "NONE" end
IsInGroup = function() return world.units.party1 ~= nil end
IsInRaid = function() return world.raid end
C_PartyInfo = { IsGUIDInGroup = function(guid)
	return world.units.party1 ~= nil and world.units.party1.guid == guid
end }
GetNumSubgroupMembers = function() return (world.units.party1 and 1 or 0) + (world.units.party2 and 1 or 0) end
GetNumGroupMembers = function() return GetNumSubgroupMembers() + (world.units.party1 and 1 or 0) end
InCombatLockdown = function() return world.combat end
UnitIsAFK = function(unit) return unit == "player" and world.afk == true or U(unit) ~= nil and U(unit).away == true end
IsStealthed = function() return world.stealthed == true end
GetTime = function() return world.now end
GetCVarBool = function(name) return world.cvars[name] == true end
-- The game runs state drivers; the line's hiding in a fight is checked in game (docs/design.md, "The line under the portrait").
RegisterStateDriver = function() end
TargetFrameAuraContainerDefaults = { SmallAuraSize = 17 } -- Blizzard_UnitFrame/Shared/TargetFrameAuraShared.lua
UnitFactionGroup = function() return "Alliance", "Alliance" end
FACTION_ALLIANCE, FACTION_HORDE = "Alliance", "Horde"
UnitIsPVP = function(unit) return U(unit) ~= nil and U(unit).pvp == true end
-- Yards a second (UnitDocumentation.lua, GetUnitSpeed).
GetUnitSpeed = function(unit) return U(unit) and U(unit).speed or 0 end
-- No IsPlayerSpell: it is a deprecated shim, gone when loadDeprecationFallbacks is off (Deprecated_SpellBook.lua).
IsPlayerSpell = nil
Enum.SpellBookSpellBank = { Player = 0 }
C_SpellBook = { IsSpellKnown = function(id) return KNOWN[id] == true end }
C_Secrets = {
	ShouldAurasBeSecret = function() return world.aurasHidden == true end,
	ShouldUnitIdentityBeSecret = function() return false end,
}
NameUtil = { GetUnmodifiedUnitFullName = function(unit) return U(unit) and U(unit).name end,
	-- Blizzard_FrameXMLUtil/Camelot/NameUtil.lua: first name and surname joined by a space.
	GetFullNameWithoutRealm = function(first, surname)
		return surname and surname ~= "" and first .. " " .. surname or first
	end }
-- Spell text loads when the world says so; a waiting callback runs then.
Spell = { CreateFromSpellID = function(_, id)
	return { ContinueOnSpellLoad = function(_, callback)
		if world.subtext[id] then callback() else table.insert(world.loading, callback) end
	end }
end }
UNKNOWNOBJECT = "Unknown"
UnitNameFromGUID = function(guid)
	for _, unit in pairs(world.units) do
		if unit.guid == guid then return unit.name, unit.surname end
	end
	local away = world.offscreen and world.offscreen[guid]
	return away and away.name
end
-- A player the client knows by GUID with no unit to read: off screen, with no nameplate.
GetPlayerInfoByGUID = function(guid)
	local away = world.offscreen and world.offscreen[guid]
	if away then
		return away.class, away.class, "Human", "Human", 2, away.name, away.surname or "", away.level
	end
end
C_Spell = {
	GetSpellLevelLearned = function(id) return LEARNED[id] or 0 end,
	IsSpellInRange = function(_, unit)
		if U(unit) and U(unit).unchecked then return nil end
		return not (U(unit) and U(unit).far)
	end,
	GetSpellCooldown = function()
		local left = (world.gcdUntil or 0) - world.now
		return { isActive = left > 0, startTime = left > 0 and world.gcdUntil - 1.5 or 0, duration = left > 0 and 1.5 or 0 }
	end,
	GetSpellQueueWindow = function() return 400 end,
	IsSpellUsable = function() return not world.noMana, world.noMana == true end,
	GetSpellName = function(id) return NAMES[id] end,
	GetSpellSubtext = function(id) return world.subtext[id] end,
	GetSpellTexture = function(id) return id end,
}
C_UnitAuras = {
	GetBuffDataByIndex = function(unit, index)
		local aura = U(unit) and U(unit).auras[index]
		if aura == nil then return nil end
		-- In a fight every field reads secret (UnitAuraDocumentation.lua, SecretWhenUnitAuraRestricted).
		if world.aurasHidden and world.secret == "none" then return nil end
		if world.timesHidden and type(aura) == "table" then
			return { spellId = aura[1], duration = world.timesHidden, expirationTime = world.timesHidden,
				auraInstanceID = aura, isHelpful = true }
		end
		if world.aurasHidden and world.secret then
			return { auraInstanceID = world.secret, spellId = world.secret, isHelpful = world.secret }
		end
		-- A plain spell ID is a buff with no time shown; { id, expires = time, duration = seconds } runs out.
		if type(aura) ~= "table" then return { spellId = aura, isHelpful = true } end
		return { spellId = aura[1], duration = aura.duration, expirationTime = aura.expires, auraInstanceID = aura,
			isHelpful = true }
	end,
	GetUnitAuras = function(unit, _, most)
		assert(not world.aurasHidden, "GetUnitAuras(): Auras cannot be accessed when secret")
		local auras = {}
		for index = 1, most do
			auras[index] = C_UnitAuras.GetBuffDataByIndex(unit, index)
			if auras[index] == nil then break end
		end
		return auras
	end,
	GetAuraCasterGUID = function(_, auraInstanceID)
		if type(auraInstanceID) == "table" then return auraInstanceID.caster end
		return world.casters[auraInstanceID]
	end,
}
C_Timer = {
	After = function(seconds, callback) table.insert(world.timers, { at = world.now + seconds, run = callback }) end,
	NewTimer = function(seconds, callback)
		local timer = { at = world.now + seconds, run = callback }
		function timer:Cancel() self.done = true end
		table.insert(world.timers, timer)
		return timer
	end,
	-- Each run sets the next; Cancel stops the one waiting.
	NewTicker = function(seconds, callback)
		local ticker = {}
		local function arm()
			ticker.timer = { at = world.now + seconds, run = function() arm() callback() end }
			table.insert(world.timers, ticker.timer)
		end
		function ticker:Cancel() self.timer.done = true end
		arm()
		return ticker
	end,
}
-- Blizzard_SharedXML/TimeUtil.lua: a threshold at 1.5x each unit, the last unit rounded up, a format string and a number.
SecondsToTimeAbbrev = function(seconds)
	if seconds >= 86400 * 1.5 then return "%d d", math.ceil(seconds / 86400) end
	if seconds >= 3600 * 1.5 then return "%d h", math.ceil(seconds / 3600) end
	if seconds >= 60 * 1.5 then return "%d m", math.ceil(seconds / 60) end
	return "%d s", seconds
end
TOOLTIP_UPDATE_TIME = 0.2 -- Blizzard_SharedXML/SharedConstants.lua
C_PlayerInfo = { GUIDIsPlayer = function(guid) return guid:sub(1, 7) == "Player-" end }
C_ChatInfo = { PerformEmote = function(emote, name)
	table.insert(world.emotes, emote .. " " .. tostring(name))
	return not world.emoteRefusedButSent
end }

-- Macros by the game's index: account macros first, then the character's, where the addon makes and rewrites its own.
Constants = { MacroConsts = { MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 30 } } -- MacroConstantsDocumentation.lua
local function characterCount()
	local count = 0
	for index in pairs(world.macros) do count = math.max(count, index - 120) end
	return count
end
local function accountCount()
	local count = 0
	for index in pairs(world.macros) do if index <= 120 then count = math.max(count, index) end end
	return count
end
GetNumMacros = function() return accountCount(), characterCount() end
GetMacroInfo = function(index)
	local macro = world.macros[index]
	if macro then return macro.name, macro.icon, macro.body end
end
CreateMacro = function(name, icon, body, perCharacter)
	local index = perCharacter and 121 + characterCount() or 1 + accountCount()
	world.macros[index] = { name = name, icon = icon, body = body }
end
-- Nil keeps what is there; a rename re-sorts the general macros by name, as the game does.
EditMacro = function(index, name, icon, body)
	local macro = world.macros[index]
	local renamed = name and name ~= macro.name
	macro.name, macro.icon, macro.body = name or macro.name, icon or macro.icon, body or macro.body
	macro.face = nil -- an edit shows the macro's own icon until it is set again
	if renamed and index <= 120 then
		local general = {}
		for slot = 1, 120 do
			if world.macros[slot] then table.insert(general, world.macros[slot]) end
			world.macros[slot] = nil
		end
		table.sort(general, function(a, b) return a.name < b.name end)
		for slot, sorted in ipairs(general) do world.macros[slot] = sorted end
	end
end
client.unset.MacroFrame = true -- Blizzard_MacroUI loads as its window first opens.
-- The name and unit a macro's button shows, apart from its text and icon.
SetMacroSpell = function(index, name, unit)
	local face = world.macros[index].face or {}
	world.faces = (world.faces or 0) + ((face[1] ~= name or face[2] ~= unit) and 1 or 0)
	world.macros[index].face = { name, unit }
end
-- Two bar buttons: one holds the macro, one another action. Each keeps the color its icon was last given.
local function barButton(slot)
	local bar = { action = slot, icon = { SetVertexColor = function(self, ...) self.color = { ... } end } }
	function bar:UpdateUsable() self.icon:SetVertexColor(1, 1, 1) end
	function bar:CreateFontString(_, _, font)
		bar.fontStringCount = (bar.fontStringCount or 0) + 1
		bar.time = { font = font }
		-- The client refuses text on a string with no font ("Font not set").
		function bar.time.SetText(fontString, value)
			assert(rawget(fontString, "font"), "Font not set")
			fontString.text = value
		end
		return setmetatable(bar.time, { __index = function() return function() end end })
	end
	return bar
end
local BAR, OTHER_BAR = barButton(1), barButton(2)
-- What the game says as a button's action changes (Blizzard_ActionBar/Shared/ActionButton.lua, UpdateAction).
local actionChanged
EventRegistry = { RegisterCallback = function(_, event, callback)
	if event == "ActionButton.OnActionChanged" then actionChanged = callback end
end }
local function barTime(bar) return (bar or BAR).time and (bar or BAR).time.text or "" end
ActionBarButtonEventsFrame = { frames = { BAR, OTHER_BAR, barButton(nil) } }
C_ActionBar = { GetActionText = function(slot) return slot == BAR.action and "Buffulator" or "Other" end,
	GetActionTexture = function() end, IsUsableAction = function() return true, false end, IsActionInRange = function() end }
hooksecurefunc = function(object, name, after)
	if type(object) ~= "table" then return end
	local before = object[name]
	object[name] = function(...) before(...) after(...) end
end
GetMacroSpell = function() end
GetMacroBody = function(index) return world.macros[index] and world.macros[index].body end

-- Nothing shows under the portrait.
PlayerBottomManagedFrameContainer = { IsShown = function() return false end }
-- Frames keep what they show, for the line under the portrait.
local baseCreateFrame = CreateFrame
CreateFrame = function(_, name)
	local frame = baseCreateFrame()
	frame.shown = true
	table.insert(world.frames, frame)
	function frame:Show() self.shown = true end
	function frame:Hide() self.shown = false end
	function frame:CreateFontString(_, _, font)
		world.lineFrame = self
		local text = { font = font }
		-- The client refuses text on a string with no font ("Font not set").
		function text.SetText(fontString, value)
			assert(rawget(fontString, "font"), "Font not set")
			fontString.text = value
		end
		function text.SetFont(fontString, value) fontString.font = value end
		function text.SetPoint(fontString, point, relativeTo, relativePoint, x, y)
			fontString.point = { point, relativeTo, relativePoint, x, y }
		end
		function text.GetUnboundedStringWidth(fontString) return 6 * #fontString.text end
		return setmetatable(text, { __index = function() return function() end end })
	end
	function frame:CreateTexture()
		local texture = {}
		function texture.SetTexture(icon, value) icon.texture = value end
		function texture.SetShown(icon, shown) icon.shown = shown end
		return setmetatable(texture, { __index = function() return function() end end })
	end
	frame.attributes = {}
	function frame:SetAttribute(key, value) self.attributes[key] = value end
	function frame:GetAttribute(key) return self.attributes[key] end
	if name then _G[name] = frame end
	return frame
end

-- world.version is a tag's, for a beta or a release; with none this is a checkout, the only one with the development files.
local function load()
	LibStub = nil -- a login starts with no libraries; kept ones would hold the last login's module record
	local ns, development = {}, false
	client.unset[ADDON .. "DB"] = true
	for line in io.lines(repo .. "/" .. ADDON .. ".toc") do
		if line == "#@debug@" or line == "#@end-debug@" then
			development = line == "#@debug@"
		elseif line ~= "" and not line:find("^#") and not (development and world.version) then
			local chunk = assert(loadfile(repo .. "/" .. line:gsub("\\", "/")))
			chunk(ADDON, ns)
		end
	end
	client.unset[ADDON .. "DB"] = nil
	EventUtil.ContinueOnAddOnLoaded = function() end
	return ns
end

local ns
-- The toolkit's shared part, where a spec turns the log on: the module's own copy asks it.
local core
local function startWithoutMacro()
	ns = load()
	core = LibStub("JigBoltgripToolkit-2.0")
	_G[ADDON .. "DB"] = {}
	ns.account = _G[ADDON .. "DB"]
	for key, value in pairs(ns.DEFAULTS) do ns.account[key] = value end
	ns.module.characterSaved = {}
	ns.options = ns.toolkit:CharacterSettings(ns.module, ns.account)
	ns.InitSettings()
	ns.InitBuffs()
	ns.InitThanks()
end
local function start()
	startWithoutMacro()
	ns.MakeMacro()
end
-- A beta's or a release's build, by its tag.
local metadata = C_AddOns.GetAddOnMetadata
C_AddOns.GetAddOnMetadata = function(addon, field)
	return field == "Version" and world and world.version or metadata(addon, field)
end
-- The log lines written in run, as { event, text }.
local function lines(run)
	local write, found = ns.toolkit.Write, {}
	ns.toolkit.Write = function(_, _, event, ...) found[#found + 1] = { event = event, text = ns.toolkit.LogLine(event, ...) } end
	run()
	ns.toolkit.Write = write
	return found
end
local function linesOf(event, run)
	local found = {}
	for _, line in ipairs(lines(run)) do
		if line.event == event then found[#found + 1] = line.text end
	end
	return found
end

-- What the client says of each token changed since the last look: who is on it, their buffs, level and PvP flag.
local TOKEN_EVENT = { target = "PLAYER_TARGET_CHANGED", mouseover = "UPDATE_MOUSEOVER_UNIT" }
local function tell()
	local was, now = world.told, {}
	for unit, them in pairs(world.units) do
		now[unit] = { guid = them.guid, name = them.name, level = them.level, pvp = them.pvp, auras = table.concat(
			(function()
				local list = {}
				for index, worn in ipairs(them.auras or {}) do list[index] = tostring(worn) end
				return list
			end)(), ",") }
	end
	world.told = now
	-- A plate already up at login sends no event, and the scan missed everyone around you.
	if not was then return end
	local tokens = {}
	for unit in pairs(was) do tokens[unit] = true end
	for unit in pairs(now) do tokens[unit] = true end
	for unit in pairs(tokens) do
		local before, after = was[unit] or {}, now[unit] or {}
		if before.guid ~= after.guid or before.name ~= after.name then
			if TOKEN_EVENT[unit] then
				client.Fire(TOKEN_EVENT[unit])
			elseif unit:find("^nameplate") then
				if before.guid then client.Fire("NAME_PLATE_UNIT_REMOVED", unit) end
				if after.guid then client.Fire("NAME_PLATE_UNIT_ADDED", unit) end
			elseif unit ~= "player" then
				client.Fire("GROUP_ROSTER_UPDATE")
			end
		else
			if before.auras ~= after.auras then client.Fire("UNIT_AURA", unit, { isFullUpdate = true }) end
			if before.level ~= after.level then client.Fire("UNIT_LEVEL", unit) end
			if before.pvp ~= after.pvp then client.Fire("UNIT_FACTION", unit) end
		end
	end
end

-- The macro's text once the world has changed, as the player's next press would cast it.
local later
local function macro()
	tell()
	ns.RequestRefresh()
	later(0)
	-- The macro's first icon comes a frame after its text.
	later(0)
	return _G.BuffulatorBuffNext:GetAttribute("macrotext") or "none"
end
local HEAD = "#showtooltip\n/stopmacro [combat]\n"

local function aura(instance, spellId, caster)
	world.casters = world.casters or {}
	world.casters[instance] = caster
	client.Fire("UNIT_AURA", "player", { addedAuras = { { auraInstanceID = instance, spellId = spellId,
		isHelpful = true, duration = 1800 } } })
end

function later(seconds)
	world.now = world.now + seconds
	for _, timer in ipairs(world.timers) do
		if not timer.done and timer.at <= world.now then
			timer.done = true
			timer.run()
		end
	end
	-- The client draws the next frame: each shown frame's OnUpdate, after the timers.
	for _, frame in ipairs(world.frames) do
		if frame.shown and frame.scripts.OnUpdate then
			frame.scripts.OnUpdate(frame, seconds)
		end
	end
end

describe("Buff Next macro", function()
	before_each(function()
		reset()
		start()
	end)

	-- Max-rank Mark of the Wild fails on players under level 10.
	it("buffs a level 9 player outside the group at the rank they can take", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		assert.are.equal(HEAD .. "/cleartarget\n/targetexact Lowbie\n/cast [help,nodead] Mark of the Wild(Rank 2)\n/cleartarget", macro())
	end)

	-- A group buff blocks the single one; counted as missing, the macro stuck on that player.
	it("leaves a player wearing the group buff alone", function()
		world.units.party1 = { guid = "Player-1-0002", name = "Gifted", level = 40, party = true, auras = { GIFT } }
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Bare", level = 40, auras = {} }
		assert.are.equal(HEAD .. "/cleartarget\n/targetexact Bare\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget", macro())
	end)

	-- The line named an out-of-range player while the macro buffed someone else.
	it("names on the line the player the macro buffs", function()
		world.units.party1 = { guid = "Player-1-0002", name = "Faraway", level = 40, party = true, auras = {}, far = true }
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Near", level = 40, auras = {} }
		assert.are.equal(HEAD .. "/cleartarget\n/targetexact Near\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget", macro())
		assert.is_truthy(world.lineFrame.name.text:find("Near", 1, true))
	end)

	-- Players run past while another held the line were never seen on it.
	it("counts after the name the others in reach who wait", function()
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Near", level = 40, auras = {} }
		macro()
		assert.are.equal("", world.lineFrame.count.text)
		world.units.nameplate2 = { guid = "Player-1-0004", name = "Newcomer", level = 40, auras = {} }
		world.units.nameplate3 = { guid = "Player-1-0005", name = "Faraway", level = 40, auras = {}, far = true }
		macro()
		assert.is_truthy(world.lineFrame.name.text:find("Near", 1, true))
		assert.are.equal("+1", world.lineFrame.count.text)
	end)

	-- A group member too far away to see has no range answer (nil); read as in reach, they were offered.
	it("passes over a group member whose range the game could not check", function()
		world.units.party1 = { guid = "Player-1-0002", name = "Faraway", level = 40, party = true, auras = {}, unchecked = true }
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Near", level = 40, auras = {} }
		assert.are.equal(HEAD .. "/cleartarget\n/targetexact Near\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget", macro())
	end)

	-- A /targetexact miss keeps your target, and the stranger's cast landed on a friendly player you had targeted.
	it("lets your target go before it looks for a stranger, and takes them back after", function()
		world.units.target = { guid = "Player-1-0008", name = "Held", level = 40, auras = { MARK_3 } }
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		assert.are.equal(HEAD .. "/cleartarget\n/targetexact Lowbie\n/cast [help,nodead] Mark of the Wild(Rank 2)\n/targetlasttarget",
			macro())
	end)

	-- You need no range answer: a nil for yourself must not hide your own missing buff.
	it("offers you a buff whatever the range check says about you", function()
		world.units.player.auras = { 1075 }
		world.units.player.unchecked = true
		assert.is_truthy(macro():find("Mark of the Wild", 1, true))
	end)

	-- The line used class colors even with Blizzard's Use Class Color for Names off.
	for _, case in ipairs({ { on = true, text = "|cffff7c0aNear|r" }, { on = false, text = "Near" } }) do
		it("colors the name by class only when Blizzard's setting is " .. (case.on and "on" or "off"), function()
			world.cvars.nameplateUseClassColorForFriendlyPlayerUnitNames = case.on
			local stubColors = RAID_CLASS_COLORS
			RAID_CLASS_COLORS = { PRIEST = { WrapTextInColorCode = function(_, text) return "|cffff7c0a" .. text .. "|r" end } }
			world.units.nameplate1 = { guid = "Player-1-0003", name = "Near", level = 40, auras = {} }
			macro()
			RAID_CLASS_COLORS = stubColors
			assert.are.equal(case.text, world.lineFrame.name.text)
		end)
	end

	-- With friendly nameplates on, nobody showed until moused over; a nameplate player's
	-- GUID can read as secret while their name and buffs read.
	it("buffs a nameplate player whose GUID the game hides", function()
		local SECRET = {}
		local baseSecret = issecretvalue
		issecretvalue = function(value) return value == SECRET end
		world.units.nameplate1 = { guid = SECRET, name = "Hidden", level = 40, auras = {} }
		local text = macro()
		issecretvalue = baseSecret
		assert.are.equal(HEAD .. "/cleartarget\n/targetexact Hidden\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget", text)
	end)

	-- A hidden raid answer was tested as true (the game raises an error there instead).
	it("treats a player whose raid membership the game hides as outside your group", function()
		local SECRET = {}
		local baseSecret, baseInRaid = issecretvalue, UnitInRaid
		issecretvalue = function(value) return value == SECRET end
		UnitInRaid = function() return SECRET end
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Unsure", level = 40, auras = {} }
		local text = macro()
		issecretvalue, UnitInRaid = baseSecret, baseInRaid
		assert.are.equal(HEAD .. "/cleartarget\n/targetexact Unsure\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget", text)
	end)

	-- A druid in cat form still buffs themself with Thorns.
	it("offers Thorns to yourself", function()
		world.units.player.auras = { MARK_3 }
		assert.is_truthy(macro():find("Thorns", 1, true))
	end)

	-- Not everyone needs both of a druid's buffs, so each buff can be turned off.
	it("offers no buff the player turned off", function()
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Bare", level = 40, auras = {} }
		ns.settings.buffMARK_OF_THE_WILD:SetValue(false)
		assert.are.equal("none", macro())
	end)

	-- Thorns went to strangers and to any group member you targeted, though only a tank wants its threat; in a group
	-- with no roles set it reached no tank at all. And a druid was offered the buffs they cast themselves.
	local THORNS_3 = HEAD .. "/cast [@party1] Thorns(Rank 3)"
	for _, case in ipairs({
		{ what = "a group member in Defensive Stance", member = { auras = { MARK_3, 71 } }, macro = THORNS_3 },
		{ what = "a group member whose role is tank", member = { auras = { MARK_3 }, role = "TANK" }, macro = THORNS_3 },
		{ what = "a group member you target", member = { auras = { MARK_3 } }, targeted = true, macro = "none" },
		{ what = "a stranger in Bear Form you target", member = { auras = { MARK_3, 5487 }, party = false },
			targeted = true, macro = "none" },
		{ what = "a druid in your group with nothing", member = { auras = {}, class = "DRUID" }, macro = "none" },
	}) do
		it("gives " .. (case.macro == "none" and "nothing to " or "Thorns to ") .. case.what, function()
			local member = { guid = "Player-1-0002", name = "Friend", level = 40, party = true }
			for field, value in pairs(case.member) do member[field] = value end
			world.units.party1 = member.party and member or nil
			world.units.target = case.targeted and member or nil
			assert.are.equal(case.macro, macro())
		end)
	end

	-- Without the rank text, /cast named no rank and cast the top one, which a low-level player cannot take.
	it("arms nothing while the rank text is not loaded", function()
		world.subtext = {}
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		assert.are.equal("none", macro())
	end)

	-- The frame named a player while the macro stayed idle until some unrelated event, after login.
	it("arms the macro when the rank text finishes loading", function()
		reset()
		world.subtext = {}
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		start()
		assert.are.equal("none", macro())
		world.subtext = SUBTEXT
		for _, callback in ipairs(world.loading) do callback() end
		later(0)
		assert.are.equal(HEAD .. "/cleartarget\n/targetexact Lowbie\n/cast [help,nodead] Mark of the Wild(Rank 2)\n/cleartarget",
			_G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	-- A player whose level had not arrived was offered the top rank, which a low-level player cannot take.
	-- One whose name had not loaded was looked for as Unknown, so the press missed and they were held back. Your target
	-- was named Unknown on the line.
	for what, unread in pairs({ level = { "Lowbie", 0 }, name = { UNKNOWNOBJECT, 40 } }) do
		for _, unit in ipairs({ "nameplate1", "target" }) do
			it("passes over a " .. unit .. " whose " .. what .. " is not known yet", function()
				world.units[unit] = { guid = "Player-1-0009", name = unread[1], level = unread[2], auras = {} }
				assert.are.equal("none", macro())
			end)
		end
	end

	local REST = "/click BuffulatorMacro"
	local RESTED = REST .. "\n/castsequence [combat,@target,help,nodead][combat,@player] reset=target/combat Mark of the Wild, Thorns"
	local function run()
		local button = _G.BuffulatorMacro
		button.scripts.OnClick(button, "LeftButton", false)
	end

	-- The macro at rest held the next player's cast, rewritten for each, and read as a one-off for one player; with
	-- nobody to buff it kept your buff's icon and looked ready to cast.
	it("keeps one fixed line in the macro at rest, showing the next buff, darkened while nobody needs one", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		assert.are.same({ RESTED, 134400, { "Mark of the Wild" } }, { world.macros[1].body, world.macros[1].icon, world.macros[1].face })
		world.units.nameplate1 = nil
		macro()
		assert.are.same({ RESTED, 134400, { "Mark of the Wild" } }, { world.macros[1].body, world.macros[1].icon, world.macros[1].face })
		assert.are.same({ 0.4, 0.4, 0.4 }, BAR.icon.color)
		assert.are_not.same({ 0.4, 0.4, 0.4 }, OTHER_BAR.icon.color)
	end)

	-- Each change of the icon took the game about 5 ms: to or from the question mark, or the same buff for you after them.
	it("changes the icon's color, never the icon, as the last player who needs a buff leaves and one comes", function()
		local lowbie = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		world.units.nameplate1 = lowbie
		macro()
		local before = world.faces
		world.units.nameplate1 = nil
		macro()
		BAR:UpdateUsable()
		assert.are.same({ 0.4, 0.4, 0.4 }, BAR.icon.color)
		world.units.nameplate1 = lowbie
		macro()
		assert.are.same({ 1, 1, 1 }, BAR.icon.color)
		world.units.player.auras = {}
		macro()
		assert.are.equal("player", ns.CurrentNeed().unit)
		assert.are.equal(before, world.faces)
	end)

	-- The dark icon stayed on a buff that no press could cast.
	it("moves the dark icon to the first buff still on once the one shown is turned off", function()
		macro()
		assert.are.same({ "Mark of the Wild" }, world.macros[1].face)
		ns.settings.buffMARK_OF_THE_WILD:SetValue(false)
		macro()
		assert.are.same({ "Thorns" }, world.macros[1].face)
		assert.are.same({ 0.4, 0.4, 0.4 }, BAR.icon.color)
	end)

	it("shows the list's first buff in a fight that starts with another on the button", function()
		world.units.player.auras = { MARK_3 }
		macro()
		assert.are.equal("Thorns", world.macros[1].face[1])
		client.Fire("PLAYER_REGEN_DISABLED")
		assert.are.same({ "Mark of the Wild" }, world.macros[1].face)
	end)

	it("sets the icon again after a press's edits and after a new list's", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		run()
		later(0)
		assert.are.same({ "Mark of the Wild" }, world.macros[1].face)
		ns.settings.buffTHORNS:SetValue(false)
		macro()
		assert.are.same({ "Mark of the Wild" }, world.macros[1].face)
	end)

	-- Each of these left an old list in the macro for a fight to cast from.
	it("keeps no fight list in the macro once every buff is off", function()
		macro()
		assert.are.equal(RESTED, world.macros[1].body)
		ns.settings.buffMARK_OF_THE_WILD:SetValue(false)
		ns.settings.buffTHORNS:SetValue(false)
		macro()
		assert.are.equal(REST, world.macros[1].body)
	end)

	it("keeps no other character's list in the macro for a fight of one with no buff to give", function()
		macro()
		local known = {}
		for id, is in pairs(KNOWN) do known[id], KNOWN[id] = is, nil end
		client.Fire("SPELLS_CHANGED")
		macro()
		client.Fire("PLAYER_REGEN_DISABLED")
		for id, is in pairs(known) do KNOWN[id] = is end
		assert.are.equal(REST, world.macros[1].body)
	end)

	it("writes the new list over an old one put back by hand after the macro moved", function()
		macro()
		local ours = world.macros[1]
		world.macros[1], world.macros[2] = { name = "Aaa", body = "/dance" }, ours
		client.Fire("UPDATE_MACROS")
		ns.settings.buffMARK_OF_THE_WILD:SetValue(false)
		macro()
		world.macros[1], world.macros[2] = ours, nil
		client.Fire("UPDATE_MACROS")
		macro()
		local list = ours.body
		ours.body = RESTED
		client.Fire("UPDATE_MACROS")
		macro()
		assert.is_nil(list:find("Mark of the Wild", 1, true))
		assert.are.equal(list, ours.body)
	end)

	it("writes a changed list as a fight starts while the macro window is open", function()
		macro()
		MacroFrame = { IsShown = function() return true end, HookScript = function() end }
		ns.settings.buffMARK_OF_THE_WILD:SetValue(false)
		macro()
		local during = world.macros[1].body
		client.Fire("PLAYER_REGEN_DISABLED")
		MacroFrame = nil
		assert.are.equal(RESTED, during)
		assert.is_nil(world.macros[1].body:find("Mark of the Wild", 1, true))
	end)

	-- The icon was set once per spell, so a macro made again with the same text showed the question mark.
	it("sets the icon again on a macro made again by hand", function()
		macro()
		world.macros[1].face = nil
		client.Fire("UPDATE_MACROS")
		assert.are.same({ "Mark of the Wild" }, world.macros[1].face)
	end)

	-- Written as the game's list came, the macro froze the first login for 140 ms.
	it("leaves the macro to the first refresh when the game's list comes before it", function()
		world.macros[1] = { name = "Buffulator", body = REST }
		start()
		client.Fire("UPDATE_MACROS")
		local before = world.macros[1].body
		macro()
		assert.are.same({ REST, RESTED, { "Mark of the Wild" } }, { before, world.macros[1].body, world.macros[1].face })
	end)

	-- Written and given its icon in one frame, the macro made the slowest frame of a login, 14 to 15 ms.
	it("gives a macro written at login its icon a frame later", function()
		reset()
		world.macros[1] = { name = "Buffulator", body = REST }
		start()
		ns.RequestRefresh()
		later(0)
		local body, face = world.macros[1].body, world.macros[1].face
		later(0)
		assert.are.same({ RESTED, "none", { "Mark of the Wild" } }, { body, face or "none", world.macros[1].face })
	end)

	-- The game hands the text back with a line break at its end, so every session wrote the same text again.
	it("writes nothing at login when the macro holds its text already", function()
		reset()
		world.macros[1] = { name = "Buffulator", body = RESTED .. "\n" }
		start()
		local edit, edits = EditMacro, 0
		EditMacro = function(...) edits = edits + 1 edit(...) end
		macro()
		EditMacro = edit
		assert.are.same({ 0, { "Mark of the Wild" } }, { edits, world.macros[1].face })
	end)

	it("lights the icon through a fight, when a press casts from the list", function()
		macro()
		assert.are.same({ 0.4, 0.4, 0.4 }, BAR.icon.color)
		client.Fire("PLAYER_REGEN_DISABLED")
		assert.are.same({ 1, 1, 1 }, BAR.icon.color)
	end)

	it("writes the cast below the fixed line as the macro runs, and takes it out on the next frame", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		local edit = EditMacro
		-- The game reports the edit inside the call, whose handler must not put the fixed line back mid-run.
		EditMacro = function(...)
			edit(...)
			client.Fire("UPDATE_MACROS")
		end
		run()
		EditMacro = edit
		assert.are.equal(REST .. "\n/stopmacro [combat]\n/cleartarget\n/targetexact Lowbie\n/cast [help,nodead] Mark of the Wild(Rank 2)\n/cleartarget",
			world.macros[1].body)
		later(0)
		assert.are.equal(RESTED, world.macros[1].body)
	end)

	-- A press that could only fail as not ready edited the macro twice, 3 to 6 ms each.
	it("leaves the macro alone on a press too early to queue", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		world.gcdUntil = world.now + 0.5
		run()
		assert.are.equal(RESTED, world.macros[1].body)
		world.gcdUntil = world.now + 0.3
		run()
		assert.is_truthy(world.macros[1].body:find("/targetexact Lowbie", 1, true))
	end)

	-- The line is empty through a fight while the cast stays set, so a press in the frame it ends was an error.
	it("casts nothing, with no error, on a press in the frame a fight ends", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		world.combat = true
		client.Fire("PLAYER_REGEN_DISABLED")
		later(0)
		world.combat = false
		client.Fire("PLAYER_REGEN_ENABLED")
		assert.is_nil(ns.CurrentNeed())
		local edit = EditMacro
		EditMacro = function(...)
			edit(...)
			client.Fire("UPDATE_MACROS")
		end
		run()
		EditMacro = edit
		assert.are.equal(RESTED, world.macros[1].body)
	end)

	-- A fully buffed player gets the whole list in a fight, so a friend they target can take any buff.
	local FIGHT = REST .. "\n/castsequence [combat,@target,help,nodead][combat,@player] reset=target/combat "
	for _, case in ipairs({ { what = "every buff for a fully buffed player", auras = { MARK_3, 1075 },
		list = "Mark of the Wild, Thorns" },
		{ what = "every buff in pass order, whatever you lack", auras = { MARK_3 }, list = "Mark of the Wild, Thorns" } }) do
		it("sets a fight list of " .. case.what, function()
			macro()
			world.units.player.auras = case.auras
			client.Fire("UNIT_AURA", "player")
			client.Fire("PLAYER_REGEN_DISABLED")
			world.combat = true
			assert.are.equal(FIGHT .. case.list, world.macros[1].body)
			-- Left to the game, the icon was the question mark all fight, as for a macro in error.
			assert.are.same({ "Mark of the Wild" }, world.macros[1].face)
			assert.are.equal("#showtooltip\n" .. FIGHT:sub(#REST + 2) .. case.list,
				_G.BuffulatorBuffNext:GetAttribute("macrotext"))
		end)
	end

	-- Thorns was cast in a fight with the first buff's icon still on the macro.
	it("shows the buff the next press casts as the fight's list moves on, starts over or ends", function()
		local step = 1
		QueryCastSequence = function(sequence)
			return sequence == "reset=target/combat Mark of the Wild, Thorns" and step or 1
		end
		macro()
		client.Fire("PLAYER_REGEN_DISABLED")
		world.combat = true
		local shown = { world.macros[1].face[1] }
		-- Blizzard counts the step after Buffulator hears the event.
		for _, moved in ipairs({ { "UNIT_SPELLCAST_SUCCEEDED", 2 }, { "UNIT_SPELLCAST_SUCCEEDED", 1 },
			{ "UNIT_SPELLCAST_SUCCEEDED", 2 }, { "PLAYER_TARGET_CHANGED", 1 }, { "UNIT_SPELLCAST_SUCCEEDED", 2 }, { "PLAYER_DEAD", 1 } }) do
			client.Fire(moved[1], "player", "Cast-1", THORNS)
			step = moved[2]
			later(0)
			shown[#shown + 1] = world.macros[1].face[1]
		end
		assert.are.same({ "Mark of the Wild", "Thorns", "Mark of the Wild", "Thorns", "Mark of the Wild", "Thorns", "Mark of the Wild" }, shown)
		-- A cast that lands as the fight ends changes no icon, where each change takes the game about 5 ms.
		local changes = world.faces
		client.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", THORNS)
		step, world.combat = 2, false
		client.Fire("PLAYER_REGEN_ENABLED")
		later(0)
		assert.are.equal(changes, world.faces)
	end)

	-- The icon went back to the buff shown before the fight, a change that said nothing.
	it("keeps a fight's last icon, dark, until someone needs another buff or a new fight starts", function()
		local step = 1
		QueryCastSequence = function() return step end
		local function fight()
			client.Fire("PLAYER_REGEN_DISABLED")
			world.combat = true
			local first = world.macros[1].face[1]
			step = 2
			client.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", MARK_3)
			later(0)
			step, world.combat = 1, false
			client.Fire("PLAYER_REGEN_ENABLED")
			later(0)
			return { first, world.macros[1].face[1], BAR.icon.color[1] }
		end
		macro()
		assert.are.same({ "Mark of the Wild", "Thorns", 0.4 }, fight())
		assert.are.same({ "Mark of the Wild", "Thorns", 0.4 }, fight())
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		assert.are.same({ "Mark of the Wild", 1 }, { world.macros[1].face[1], BAR.icon.color[1] })
	end)

	-- In a dungeon the game can hide buffs before the fight starts. Reading them raised an error, so the key cast nothing.
	it("sets the fight's list when your buffs are hidden as it starts", function()
		macro()
		client.Fire("UNIT_AURA", "player")
		world.aurasHidden = true
		client.Fire("PLAYER_REGEN_DISABLED")
		assert.are.equal("#showtooltip\n" .. FIGHT:sub(#REST + 2) .. "Mark of the Wild, Thorns",
			_G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	-- Buffs still hidden after a death raised an error, then read as an answer, so you were offered none once back.
	it("offers you a buff once back from a death that hid your buffs", function()
		macro()
		client.Fire("PLAYER_REGEN_DISABLED")
		world.aurasHidden, world.units.player.dead, world.units.player.auras = true, true, {}
		client.Fire("PLAYER_REGEN_ENABLED")
		later(0)
		world.aurasHidden, world.units.player.dead = false, false
		client.Fire("PLAYER_UNGHOST")
		later(0)
		assert.is_truthy(_G.BuffulatorBuffNext:GetAttribute("macrotext"):find("[@player] Mark of the Wild", 1, true))
	end)

	-- A hidden cooldown cannot be compared, and is no reason to drop a press.
	it("takes a press when the cooldown is hidden", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		local SECRET, baseSecret, baseCooldown = {}, issecretvalue, C_Spell.GetSpellCooldown
		issecretvalue = function(value) return value == SECRET end
		C_Spell.GetSpellCooldown = function() return { isActive = true, startTime = SECRET, duration = SECRET } end
		run()
		issecretvalue, C_Spell.GetSpellCooldown = baseSecret, baseCooldown
		assert.is_truthy(world.macros[1].body:find("/targetexact Lowbie", 1, true))
	end)

	-- The macro list is kept between reads, so a macro the player adds ahead of ours must move ours in it.
	it("writes the cast into our macro after the player adds one ahead of it", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		world.macros[2], world.macros[1] = world.macros[1], { name = "Aaa", body = "/dance" }
		client.Fire("UPDATE_MACROS")
		run()
		assert.are.equal("/dance", world.macros[1].body)
		assert.is_truthy(world.macros[2].body:find("Lowbie", 1, true))
	end)

	-- A list kept from before the macros moved, with no report of the move, wrote the cast over the player's macro.
	it("never writes over the player's macro when ours moved unreported", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		world.macros[2], world.macros[1] = world.macros[1], { name = "Aaa", body = "/dance" }
		client.Fire("UPDATE_MACROS")
		macro()
		world.macros[1], world.macros[2] = world.macros[2], { name = "Zzz", body = "/wave" }
		run()
		assert.are.equal("/wave", world.macros[2].body)
		assert.is_truthy(world.macros[1].body:find("Lowbie", 1, true))
	end)

	-- A press as a fight ended, before the refresh, put the fixed line back inside its own edit, and cast nothing.
	it("keeps the cast for a press that comes before the refresh after a fight", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		run()
		world.combat = true
		later(0)
		world.combat = false
		local edit = EditMacro
		EditMacro = function(...)
			edit(...)
			client.Fire("UPDATE_MACROS")
		end
		run()
		EditMacro = edit
		assert.is_truthy(world.macros[1].body:find("/cast", 1, true))
		later(0)
		assert.are.equal(RESTED, world.macros[1].body)
	end)

	-- A fight starting before that frame left the cast in the macro for good: a press with nobody to buff then cast it.
	it("takes the cast out after a fight that began before the next frame", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		run()
		world.combat = true
		later(0)
		world.combat = false
		client.Fire("PLAYER_REGEN_ENABLED")
		later(0)
		assert.are.equal(RESTED, world.macros[1].body)
	end)

	for _, case in ipairs({
		{ what = "in a fight", setup = function() world.combat = true end },
		{ what = "with nobody to buff", setup = function() world.units.nameplate1 = nil macro() end },
	}) do
		it("leaves the macro at its fixed line when pressed " .. case.what, function()
			world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
			macro()
			case.setup()
			run()
			assert.are.equal(RESTED, world.macros[1].body)
		end)
	end

	it("holds back a player whose bar press casts nothing", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		run()
		later(2)
		assert.are.equal("none", macro())
	end)

	-- A press while the spell's rank text was still loading, which casts nothing, held the player back as if a cast had failed.
	it("holds no one back for a press with no cast to make yet", function()
		world.subtext = {}
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		run()
		later(2)
		world.subtext = SUBTEXT
		assert.is_truthy(macro():find("Lowbie", 1, true))
	end)

	-- A macro of the player's that mentioned the line in a message was taken for ours and written over.
	-- So was one that clicked a button whose name starts with ours.
	it("leaves a macro of the player's that only mentions its line alone", function()
		for _, body in ipairs({ "/say Use " .. REST, REST .. "Extra" }) do
			world.macros[2] = { name = "Buffulator", icon = 1, body = body }
			client.Fire("UPDATE_MACROS")
			macro()
			assert.are.equal(body, world.macros[2].body)
		end
	end)

	-- Each new icon put the macro window's saved text back over what the player was typing. Once it closed, the old icon
	-- stayed until something else moved.
	it("leaves the macro alone while Blizzard's macro window is open, and catches up once it closes", function()
		macro()
		world.units.player.auras = { MARK_3 }
		local open, closed = true, {}
		MacroFrame = { IsShown = function() return open end, HookScript = function(_, _, run) table.insert(closed, run) end }
		macro()
		macro()
		assert.are.same({ { "Mark of the Wild" }, { 1, 1, 1 }, 1 }, { world.macros[1].face, BAR.icon.color, #closed })
		open = false
		closed[1](MacroFrame)
		later(0)
		MacroFrame = nil
		assert.are.same({ "Thorns" }, world.macros[1].face)
	end)

	-- Dead, you were offered the players around you.
	it("names nobody while you are dead, and looks again once you are back", function()
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		world.units.player.dead = true
		assert.are.equal("none", macro())
		world.units.player.dead = false
		client.Fire("PLAYER_UNGHOST")
		later(0)
		assert.is_truthy(_G.BuffulatorBuffNext:GetAttribute("macrotext"):find("Lowbie", 1, true))
	end)

	it("writes the macro again after the player edits it", function()
		macro()
		for _, edit in ipairs({ "/dance\n" .. REST, REST .. " LeftButton", (REST:gsub(" ", "  ")) }) do
			world.macros[1].body = edit
			client.Fire("UPDATE_MACROS")
			assert.are.equal(RESTED, world.macros[1].body)
		end
	end)

	-- EditMacro fires UPDATE_MACROS inside the call; its handler edited again before the guard was set, until a C stack overflow.
	it("edits the macro once when the game reports the edit inside the call", function()
		local edit, edits = EditMacro, 0
		EditMacro = function(...)
			edits = edits + 1
			assert(edits < 5, "EditMacro recursed")
			edit(...)
			client.Fire("UPDATE_MACROS")
		end
		world.units.nameplate1 = { guid = "Player-1-0009", name = "Lowbie", level = 9, auras = {} }
		macro()
		EditMacro = edit
		assert.are.equal(1, edits)
	end)

	-- A routine refresh replaced an account macro of our name holding /wave with the /click line.
	it("leaves an account macro and the player's own character macro of the same name alone", function()
		world.macros[1] = { name = "Buffulator", body = "/wave" }
		world.macros[121] = { name = "Buffulator", body = "/dance" }
		world.macros[122] = { name = "Buffulator", body = "#showtooltip\n/stopmacro [combat]\n/cast Heal" }
		start()
		macro()
		client.Fire("UPDATE_MACROS")
		assert.are.equal("/wave", world.macros[1].body)
		assert.are.equal("/dance", world.macros[121].body)
		assert.are.equal("#showtooltip\n/stopmacro [combat]\n/cast Heal", world.macros[122].body)
		assert.is_truthy(world.macros[2].body:find("^/click BuffulatorMacro\n/castsequence"))
	end)
end)

-- Buff Next was made only when the player found the Make row.
describe("Buff Next macro made by itself", function()
	before_each(function()
		reset()
		startWithoutMacro()
	end)

	it("is made in General Macros 10 seconds after login, once", function()
		later(9)
		assert.is_nil(world.macros[1])
		later(1)
		assert.are.equal("Buffulator", world.macros[1].name)
		later(30)
		assert.is_nil(world.macros[2])
	end)

	for _, case in ipairs({
		{ what = "you deleted it before", setup = function() ns.account.macroMade = true end },
		{ what = "one of ours is there already", setup = function()
			world.macros[1] = { name = "Buffulator", body = "/click BuffulatorMacro" }
		end },
		{ what = "your general macros are full", setup = function()
			for index = 1, 120 do world.macros[index] = { name = "Mine", body = "/dance" } end
		end },
		{ what = "you are in combat", setup = function() world.combat = true end },
		{ what = "you know no buff", setup = function()
			for id in pairs(KNOWN) do KNOWN[id] = nil end
			client.Fire("SPELLS_CHANGED")
		end },
	}) do
		it("is not made when " .. case.what, function()
			local known = {}
			for id, value in pairs(KNOWN) do known[id] = value end
			case.setup()
			local before = 0
			for _ in pairs(world.macros) do before = before + 1 end
			later(10)
			local after = 0
			for _ in pairs(world.macros) do after = after + 1 end
			for id, value in pairs(known) do KNOWN[id] = value end
			assert.are.equal(before, after)
		end)
	end
end)

-- A macro of ours from saved data with no record that it was made came back after you deleted it.
describe("Buff Next macro found already made", function()
	before_each(function()
		reset()
		startWithoutMacro()
	end)

	it("stays deleted once you delete it", function()
		world.macros[1] = { name = "Buffulator", body = "/click BuffulatorMacro" }
		later(10)
		world.macros[1] = nil
		client.Fire("SPELLS_CHANGED")
		later(10)
		assert.is_nil(world.macros[1])
	end)
end)

-- The macro was tried for once, so a paladin learning a first buff or a fight at that moment meant none until the next login.
describe("Buff Next macro kept from being made", function()
	before_each(function()
		reset()
		startWithoutMacro()
	end)

	it("is made when the fight ends", function()
		world.combat = true
		later(10)
		world.combat = false
		client.Fire("PLAYER_REGEN_ENABLED")
		assert.are.equal("Buffulator", world.macros[1].name)
	end)

	it("is made when a first buff is learned", function()
		for id in pairs(KNOWN) do KNOWN[id] = nil end
		client.Fire("SPELLS_CHANGED")
		later(10)
		KNOWN[MARK] = true
		client.Fire("SPELLS_CHANGED")
		assert.are.equal("Buffulator", world.macros[1].name)
	end)

	it("is not made before the game has read its macros", function()
		client.Fire("SPELLS_CHANGED")
		client.Fire("PLAYER_REGEN_ENABLED")
		assert.is_nil(world.macros[1])
	end)

	it("is not made again after you delete it", function()
		later(10)
		world.macros[1] = nil
		client.Fire("SPELLS_CHANGED")
		ns.AutoMakeMacro()
		assert.is_nil(world.macros[1])
	end)
end)

-- With no room for the macro nothing said so, and the player never learned why they had none.
describe("Full general macros", function()
	local errors
	local FULL = "Your general macros are full."
	local function told()
		local count = 0
		for _, text in ipairs(client.chat) do
			if text:find(FULL, 1, true) then count = count + 1 end
		end
		return { errors = #errors, chat = count }
	end
	before_each(function()
		reset()
		errors = {}
		UIErrorsFrame = { AddExternalErrorMessage = function(_, text) errors[#errors + 1] = text end }
		for index = 1, 120 do world.macros[index] = { name = "Mine", body = "/dance" } end
		startWithoutMacro()
	end)

	it("says so once, in the error area and in chat, when Buff Next cannot make itself", function()
		later(10)
		assert.are.same({ errors = 1, chat = 1 }, told())
		assert.are.equal(FULL, errors[1])
		ns.AutoMakeMacro()
		assert.are.same({ errors = 1, chat = 1 }, told())
	end)

	it("says so on every press of Make", function()
		ns.MakeMacro()
		ns.MakeMacro()
		assert.are.same({ errors = 2, chat = 2 }, told())
	end)

	it("makes it once there is room, and may say full again after that", function()
		later(10)
		world.macros[120] = nil
		ns.AutoMakeMacro()
		assert.are.equal("Buffulator", world.macros[120].name)
		assert.is_nil(ns.account.macroFullTold)
	end)
end)

describe("Saved options", function()
	local function loadSaved(account, character)
		reset()
		local loaded
		EventUtil.ContinueOnAddOnLoaded = function(name, callback)
			if name == ADDON then loaded = callback end
		end
		_G[ADDON .. "DB"], _G[ADDON .. "CharDB"] = account, character
		ns = load()
		-- A character the game has no saved table for yet reads as nil, not a stand-in.
		client.unset[ADDON .. "CharDB"] = character == nil or nil
		loaded()
		client.unset[ADDON .. "CharDB"] = nil
		return ns
	end
	-- An emote picked on one character would change the thanks of a character that keeps its own.
	it("reads the account's options, and a character's own once it keeps its own", function()
		loadSaved({ schema = 5, emoteBOW = true }, { schema = 5 })
		assert.is_true(ns.options.emoteBOW)
		loadSaved({ schema = 5, emoteBOW = true }, { schema = 5, characterSettings = true, settings = { emoteBOW = false } })
		assert.is_false(ns.options.emoteBOW)
	end)
end)

-- A build handed to players read the whole crowd for lines its log drops.
describe("A player's build", function()
	local function build(version)
		reset()
		world.version = version
		start()
		-- The toolkit outlives each load, and its log would keep the last build's lines.
		core.logs[ADDON] = nil
	end

	it("counts a scan in a beta only when it found nobody, at most once a minute", function()
		build("v1.0.0-beta1")
		local function scans() return #linesOf("scan", macro) end
		world.units.nameplate1 = { guid = "Player-1-0005", name = "Near", level = 20, auras = {} }
		assert.are.equal(0, scans())
		world.units.nameplate1.far = true
		assert.are.equal(1, scans())
		world.units.nameplate2 = { guid = "Player-1-0006", name = "Next", level = 20, auras = {}, far = true }
		assert.are.equal(0, scans())
		world.now = world.now + 61
		assert.are.equal(1, scans())
	end)

	-- The error's own words went into the file a player sends, and they can hold a name.
	it("says the range check stopped without the error's words", function()
		build("v1.0.0")
		world.units.nameplate1 = { guid = "Player-1-0005", name = "Near", level = 20, auras = {} }
		macro()
		local inRange = C_Spell.IsSpellInRange
		C_Spell.IsSpellInRange = function() error("Kindlyname") end
		local said = linesOf("range check failed", function() later(1) end)
		C_Spell.IsSpellInRange = inRange
		assert.are.equal(1, #said)
		assert.is_nil(said[1]:find("Kindlyname", 1, true))
	end)

	-- A player's report could not say why a press did nothing. No line may hold another player's name.
	for _, case in ipairs({ { version = "v1.0.0-beta1", kept = true }, { version = "v1.0.0", kept = false } }) do
		it("keeps each press and its end in " .. case.version .. ": " .. tostring(case.kept), function()
			build(case.version)
			ns.toolkit:StartLog(ns.module, ns.account, {})
			world.units.nameplate1 = { guid = "Player-1-0005", name = "Kindlyname", level = 20, auras = {} }
			macro()
			local button = _G.BuffulatorBuffNext
			local function press(event, cast)
				button.scripts.OnClick(button, "LeftButton", false)
				client.Fire("UNIT_SPELLCAST_SENT", "player", "Kindlyname", cast, MARK_3)
				client.Fire(event, "player", cast, MARK_3)
			end
			press("UNIT_SPELLCAST_SUCCEEDED", "Cast-1")
			press("UNIT_SPELLCAST_FAILED", "Cast-2")
			macro()
			local log = table.concat(core.logs[ADDON].lines, "\n")
			for _, part in ipairs({ "press name=peer%-%d", "cast result=succeeded", "held back name=peer%-%d reason=failed" }) do
				assert.are.equal(case.kept, log:find(part) ~= nil, part)
			end
			for _, part in ipairs({ "Kindlyname", "next buff" }) do
				assert.is_nil(log:find(part, 1, true), part)
			end
		end)
	end

	-- An option whose name is no log key, or a setting left out, would leave a report without what was on.
	it("says its options and Blizzard's nameplate settings in one state line", function()
		build("v1.0.0")
		ns.toolkit:StartLog(ns.module, ns.account, {})
		local getCVar = C_CVar.GetCVar
		C_CVar.GetCVar = function() return "1" end
		-- What a repair set aside, and the character's number, went into the file a player sends.
		ns.options.setAside, ns.options.character = "junk", 7
		client.Fire("PLAYER_ENTERING_WORLD")
		C_CVar.GetCVar = getCVar
		local log = table.concat(core.logs[ADDON].lines, "\n")
		for _, part in ipairs({ "state ", "show_need=true", "emote_thank=true", "thank_delay=quick", "nameplateshowall=1" }) do
			assert.is_truthy(log:find(part, 1, true), part)
		end
		assert.is_nil(log:find("set_aside", 1, true))
		assert.is_nil(log:match("state [^\n]* character="))
		assert.is_nil(log:find("handler error", 1, true))
	end)
end)

-- A player in range went unoffered and the log could not say why: it counted the players passed over without naming them,
-- and "out of range" also held the game giving no range answer.
describe("Your target passed over", function()
	before_each(function()
		reset()
		start()
	end)

	local function said(run)
		return linesOf("target passed over", run)
	end

	for _, case in ipairs({ { what = "too far", field = "far", reason = "out_of_range" },
		{ what = "with no range answer from the game", field = "unchecked", reason = "no_range_answer" },
		-- Both were said as has_buffs, as though the player wore everything.
		{ what = "for a level not known yet", field = "level", value = 0, reason = "level_unknown" },
		{ what = "for Thorns a stranger may not have", field = "auras", value = { MARK_3 }, reason = "not_allowed" } }) do
		it("says once why, " .. case.what, function()
			world.units.target = { guid = "Player-1-0003", name = "Rogue", level = 40, auras = {} }
			world.units.target[case.field] = case.value == nil or case.value
			local lines = said(macro)
			assert.are.equal(1, #lines)
			assert.is_truthy(lines[1]:find("name=Rogue", 1, true))
			assert.is_truthy(lines[1]:find("reason=" .. case.reason, 1, true))
			assert.are.equal(0, #said(macro))
		end)
	end

	it("says nothing about a target who is offered", function()
		world.units.target = { guid = "Player-1-0003", name = "Rogue", level = 40, auras = {} }
		assert.are.equal(0, #said(macro))
	end)

	-- The log said they were passed over while Buff Next offered them again.
	it("says nothing about a target offered again after a failed cast", function()
		local rogue = { guid = "Player-1-0003", name = "Rogue", level = 40, auras = {} }
		world.units.nameplate1 = rogue
		macro()
		local button = _G.BuffulatorBuffNext
		button.scripts.OnClick(button, "LeftButton", false)
		client.Fire("UNIT_SPELLCAST_SENT", "player", "Rogue", "Cast-1", MARK_3)
		client.Fire("UNIT_SPELLCAST_FAILED", "player", "Cast-1", MARK_3)
		assert.are.equal("none", macro())
		later(5)
		world.units.target = rogue
		local lines = said(macro)
		assert.are.equal("Rogue", ns.CurrentNeed().name)
		assert.are.equal(0, #lines)
	end)

	-- A target picked inside the scan line's 10 second gap still gets its line.
	it("says why for a target picked seconds after a scan line", function()
		said(macro)
		world.units.target = { guid = "Player-1-0003", name = "Rogue", level = 40, auras = {}, far = true }
		local lines = said(macro)
		assert.are.equal(1, #lines)
		assert.is_truthy(lines[1]:find("reason=out_of_range", 1, true))
	end)
end)

-- A stranger who walked into reach was never offered: no event comes for that, so nothing scanned again.
-- And every scan read every player's buffs, a mob's aura change started one, and the Deck's scans took 4 to 8 ms.
describe("Scan work", function()
	before_each(function()
		reset()
		start()
	end)

	-- With no event for it, one who walked off stayed on the line until something else changed.
	it("drops a stranger who walks out of reach", function()
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Rogue", level = 40, auras = {} }
		assert.is_truthy(macro():find("Rogue", 1, true))
		world.units.nameplate1.far = true
		later(0.2)
		assert.is_false(world.lineFrame.shown)
	end)

	it("offers a stranger who walks into reach", function()
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Rogue", level = 40, auras = {}, far = true }
		assert.are.equal("none", macro())
		world.units.nameplate1.far = nil
		later(0.2)
		later(0)
		assert.are.equal(HEAD .. "/cleartarget\n/targetexact Rogue\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget",
			_G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	-- Buffs are read again only after the game says they changed; a stale read would never offer this player.
	it("offers a player again once their buff is gone", function()
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Worn", level = 40, auras = { MARK_3 } }
		assert.are.equal("none", macro())
		world.units.nameplate1.auras = {}
		client.Fire("UNIT_AURA", "nameplate1")
		later(0)
		assert.are.equal(HEAD .. "/cleartarget\n/targetexact Worn\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget",
			_G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)
end)

-- After one buff the line never switched: a press that cast nothing left the same
-- player first, so every later press failed on them and nobody behind them was offered.
describe("A press that does not cast", function()
	local FIRST = HEAD .. "/cleartarget\n/targetexact First\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget"
	local SECOND = HEAD .. "/cleartarget\n/targetexact Second\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget"
	local function press()
		local button = _G.BuffulatorBuffNext
		button.scripts.OnClick(button, "LeftButton", true)
		button.scripts.OnClick(button, "LeftButton", false)
	end
	local casts = 0
	local function cast(event, target)
		local need = ns.CurrentNeed()
		casts = casts + 1
		local castGUID = "Cast-" .. casts
		client.Fire("UNIT_SPELLCAST_SENT", "player", target or need.name, castGUID, need.spellID)
		client.Fire(event, "player", castGUID, need.spellID)
	end
	local function line()
		return _G.BuffulatorBuffNext:GetAttribute("macrotext") or "none"
	end
	before_each(function()
		reset()
		start()
		world.units.nameplate1 = { guid = "Player-1-0003", name = "First", level = 40, auras = {} }
		world.units.nameplate2 = { guid = "Player-1-0004", name = "Second", level = 40, auras = {} }
		assert.are.equal(FIRST, macro())
	end)

	for _, case in ipairs({
		{ what = "fails", run = function() cast("UNIT_SPELLCAST_FAILED") end, after = SECOND },
		{ what = "fails quietly", run = function() cast("UNIT_SPELLCAST_FAILED_QUIET") end, after = SECOND },
		{ what = "casts nothing", run = function() later(2) end, after = SECOND },
		{ what = "casts", run = function() cast("UNIT_SPELLCAST_SUCCEEDED"); later(2) end, after = FIRST },
	}) do
		it("offers " .. (case.after == SECOND and "the next player" or "the same player") .. " when the press "
			.. case.what, function()
			press()
			case.run()
			assert.are.equal(case.after, macro())
		end)
	end

	-- Your empty mana sent each player you pressed for to the back.
	it("keeps the player on the line when you have no mana", function()
		world.noMana = true
		press()
		later(2)
		assert.are.equal(FIRST, macro())
	end)

	-- A failed player left alone was held 15 s with an empty line; now they are tried again after a wait that
	-- doubles with each failure in a row, and the line looks again by itself when it ends.
	it("tries a lone failed player again after 5, then 10 seconds", function()
		world.units.nameplate2 = nil
		tell()
		press()
		cast("UNIT_SPELLCAST_FAILED")
		later(0)
		assert.are.equal("none", line())
		later(4)
		assert.are.equal("none", line())
		later(2)
		assert.are.equal(FIRST, line())
		press()
		cast("UNIT_SPELLCAST_FAILED")
		later(6)
		assert.are.equal("none", line())
		later(5)
		assert.are.equal(FIRST, line())
	end)

	it("tries a lone failed player at most 60 seconds later, and from 5 again once 2 minutes pass", function()
		world.units.nameplate2 = nil
		tell()
		for _, wait in ipairs({ 5, 10, 20, 40, 60, 60 }) do
			press()
			cast("UNIT_SPELLCAST_FAILED")
			later(wait - 1)
			assert.are.equal("none", line())
			later(2)
			assert.are.equal(FIRST, line())
		end
		later(130)
		macro()
		press()
		cast("UNIT_SPELLCAST_FAILED")
		later(6)
		later(0)
		assert.are.equal(FIRST, line())
	end)

	-- A player whose cast failed took the line back once forgotten, as the one longest in reach.
	it("puts a held back player behind who came into reach before their turn came", function()
		assert.are.equal(FIRST, macro())
		press()
		cast("UNIT_SPELLCAST_FAILED")
		assert.are.equal(SECOND, macro())
		later(10)
		world.units.nameplate3 = { guid = "Player-1-0005", name = "Third", level = 40, auras = {} }
		assert.are.equal(SECOND, macro())
		later(120)
		assert.are.equal(SECOND, macro())
		world.units.nameplate2 = nil
		tell()
		assert.is_truthy(macro():find("/targetexact Third", 1, true))
	end)

	-- Nothing watched their range, so the line kept them after they walked off.
	it("drops a player held back before who walks out of reach", function()
		world.units.nameplate2 = nil
		tell()
		macro()
		press()
		cast("UNIT_SPELLCAST_FAILED")
		later(6)
		later(0)
		assert.are.equal(FIRST, line())
		world.units.nameplate1.far = true
		later(0.2)
		later(0)
		assert.are.equal("none", line())
		world.units.nameplate1.far = nil
		later(0.2)
		later(0)
		assert.are.equal(FIRST, line())
	end)

	it("tries the player who failed longest ago first", function()
		assert.are.equal(FIRST, macro())
		press()
		cast("UNIT_SPELLCAST_FAILED")
		later(2)
		assert.are.equal(SECOND, macro())
		press()
		cast("UNIT_SPELLCAST_FAILED")
		world.units.nameplate1, world.units.nameplate2 = world.units.nameplate2, world.units.nameplate1
		later(20)
		assert.are.equal(FIRST, macro())
	end)

	-- One burst of presses counted as a failure each, so seven quick presses put a player on the 60 second wait.
	it("counts a burst of failed presses as one failure", function()
		world.units.nameplate2 = nil
		tell()
		for _ = 1, 7 do
			press()
		end
		later(2)
		assert.are.equal("none", line())
		later(6)
		assert.are.equal(FIRST, line())
	end)

	-- A party member who failed stayed first, ahead of a stranger who could take the buff.
	it("puts a failed party member behind a stranger who can take the buff", function()
		world.units.nameplate1 = nil
		world.units.party1 = { guid = "Player-1-0003", name = "First", level = 40, party = true, auras = {} }
		assert.are.equal(HEAD .. "/cast [@party1] Mark of the Wild(Rank 3)", macro())
		press()
		cast("UNIT_SPELLCAST_FAILED", "First")
		assert.are.equal(SECOND, macro())
	end)

	-- A player buffed at last started their next failure at the long wait their old failures had built.
	it("starts a player's wait over once a cast on them lands", function()
		world.units.nameplate2 = nil
		tell()
		press()
		cast("UNIT_SPELLCAST_FAILED")
		later(6)
		press()
		cast("UNIT_SPELLCAST_SUCCEEDED")
		world.units.nameplate1.auras = {}
		press()
		cast("UNIT_SPELLCAST_FAILED")
		later(6)
		assert.are.equal(FIRST, line())
	end)

	-- Each press replaced the last, so pressing faster than the wait never held anyone back.
	it("holds a player back when presses come faster than the wait", function()
		for _ = 1, 3 do
			press()
			later(0.5)
		end
		assert.are.equal(SECOND, line())
	end)

	-- A second press inside the global cooldown, after the first cast landed, held a player who still needed a buff.
	it("holds no one back for a press during the global cooldown", function()
		world.gcdUntil = world.now + 1.5
		press()
		later(2)
		assert.are.equal(FIRST, line())
	end)

	-- A press made too early took the next press's cast, and that next press held the player for casting nothing.
	it("holds no one back when a cast lands after an earlier press that could not cast", function()
		world.gcdUntil = world.now + 0.75
		press()
		later(0.8)
		press()
		cast("UNIT_SPELLCAST_SUCCEEDED")
		later(2)
		assert.are.equal(FIRST, line())
	end)

	-- A press as a fight began cast nothing, and the player was held back when the fight ended.
	it("holds no one back for a press as a fight begins", function()
		world.combat = true
		press()
		world.combat = false
		later(2)
		assert.are.equal(FIRST, macro())
	end)

	-- The arrow went missing once their turn came again.
	it("keeps the arrow of a player who buffed you when their turn comes again", function()
		world.units.nameplate2 = nil
		tell()
		aura(1, 1243, "Player-1-0003")
		macro()
		press()
		cast("UNIT_SPELLCAST_FAILED")
		later(6)
		later(0)
		assert.are.equal(FIRST, line())
		assert.is_true(world.lineFrame.back.shown)
	end)

	-- A slow cast reported nothing within the wait and was held while still casting.
	it("holds no one back while a sent cast has not ended", function()
		press()
		client.Fire("UNIT_SPELLCAST_SENT", "player", "First", "Cast-slow", ns.CurrentNeed().spellID)
		later(2)
		assert.are.equal(FIRST, line())
	end)

	-- The same spell cast by hand on someone else settled the press that missed.
	it("is not settled by the same spell cast on another player", function()
		press()
		cast("UNIT_SPELLCAST_SUCCEEDED", "Someone Else")
		later(2)
		assert.are.equal(SECOND, line())
	end)

	-- A player held by name was offered again once their GUID could be read.
	it("keeps holding a player whose GUID turns readable", function()
		local SECRET = {}
		local baseSecret = issecretvalue
		issecretvalue = function(value) return value == SECRET end
		world.units.nameplate1.guid = SECRET
		assert.are.equal(FIRST, macro())
		press()
		cast("UNIT_SPELLCAST_FAILED")
		world.units.nameplate1.guid = "Player-1-0003"
		local text = macro()
		issecretvalue = baseSecret
		assert.are.equal(SECOND, text)
	end)
end)

-- Arcane Intellect went to a warrior who came first on the list while a mage beside them went without.
describe("Casters first", function()
	local AI = 1459
	local function who(...)
		world.units.player.auras = { MARK_3, 1075, AI }
		for index, unit in ipairs({ ... }) do
			local token, class = unit[1], unit[2]
			world.units[token] = { guid = "Player-1-01" .. index, name = unit[3] or class, level = 40, class = class,
				party = token:find("^party") and true or nil, auras = { MARK_3, 1075 } }
		end
		return (macro():match("/targetexact (%w+)") or macro():match("@(%w+)") or "none")
	end
	before_each(function()
		reset()
		start()
		KNOWN[AI], LEARNED[AI], SUBTEXT[AI], NAMES[AI] = true, 1, "Rank 1", "Arcane Intellect"
		client.Fire("SPELLS_CHANGED")
	end)
	for _, logging in ipairs({ false, true }) do
		local with = logging and " while logging" or ""
		for _, case in ipairs({
			{ what = "a stranger mage before a warrior seen first", units = { { "nameplate1", "WARRIOR" }, { "nameplate2", "MAGE" } }, who = "MAGE" },
			{ what = "a warrior when nobody else needs it", units = { { "nameplate1", "ROGUE" } }, who = "ROGUE" },
			{ what = "a group warrior when nobody else needs it", units = { { "party1", "WARRIOR" } }, who = "party1" },
			{ what = "a group mage before a group warrior", units = { { "party1", "WARRIOR" }, { "party2", "MAGE" } }, who = "party2" },
			{ what = "a group warrior before a stranger mage", units = { { "party1", "WARRIOR" }, { "nameplate1", "MAGE" } }, who = "party1" },
			{ what = "a group warrior before a stranger rogue", units = { { "party1", "WARRIOR" }, { "nameplate1", "ROGUE" } }, who = "party1" },
			{ what = "your mage target before a group warrior", units = { { "party1", "WARRIOR" }, { "target", "MAGE" } }, who = "target" },
			{ what = "your warrior target before a stranger mage", units = { { "target", "WARRIOR" }, { "nameplate1", "MAGE" } }, who = "target" },
		}) do
			it("buffs " .. case.what .. with, function()
				local isLogging = core.IsLogging
				core.IsLogging = function() return logging end
				local got = who(unpack(case.units))
				core.IsLogging = isLogging
				assert.are.equal(case.who, got)
			end)
		end
	end

	it("skips warriors and rogues with Intellect for Warriors and Rogues off, even your target", function()
		ns.options.buffNoManaARCANE_INTELLECT = false
		assert.are.equal("none", who({ "party1", "WARRIOR" }, { "target", "ROGUE" }, { "nameplate1", "WARRIOR" }))
	end)

	it("still buffs a mage with Intellect for Warriors and Rogues off", function()
		ns.options.buffNoManaARCANE_INTELLECT = false
		assert.are.equal("MAGE", who({ "party1", "WARRIOR" }, { "nameplate1", "MAGE" }))
	end)

	-- One switch would let a priest's choice for Spirit stop a mage's Intellect, as every character shares the options.
	it("still buffs a warrior with Spirit for Warriors and Rogues off", function()
		ns.options.buffNoManaDIVINE_SPIRIT = false
		assert.are.equal("WARRIOR", who({ "nameplate1", "WARRIOR" }))
	end)

	it("still gives a warrior Mark of the Wild with Intellect for Warriors and Rogues off", function()
		ns.options.buffNoManaARCANE_INTELLECT = false
		world.units.player.auras = { MARK_3, 1075, AI }
		world.units.nameplate1 = { guid = "Player-1-0201", name = "Fighter", level = 40, class = "WARRIOR", auras = {} }
		assert.is_truthy(macro():find("Mark of the Wild", 1, true))
	end)

	it("puts the row under Arcane Intellect for a mage", function()
		world.units.player.class = "MAGE"
		ns.InitSettings()
		assert.is_truthy(ns.settings.buffNoManaARCANE_INTELLECT)
		assert.are.equal("Intellect for Warriors and Rogues", ns.settings.buffNoManaARCANE_INTELLECT.label)
	end)

	-- A wrong string number left an emote's row with no label and passed every check.
	it("labels each emote's row with its slash command", function()
		for _, emote in ipairs(ns.EMOTES) do
			assert.are.equal("/" .. emote.token:lower(), client.GlobalStrings()["EMOTE" .. emote.number .. "_CMD1"])
			assert.are.equal(_G["EMOTE" .. emote.number .. "_CMD1"], ns.settings["emote" .. emote.token].label)
		end
	end)

	-- All 16 tooltips were one sentence, so none said what its emote does. The lines are English only.
	it("says in each emote's tooltip what the game prints for it, on an English client", function()
		local SENTENCE = "Add this emote to the ones chosen at random for a thanks."
		local function tooltips()
			client.rows = {}
			ns.InitSettings()
			local found = {}
			for _, row in ipairs(client.rows) do
				if row.tooltip and row.tooltip:find(SENTENCE, 1, true) then
					found[row.checkbox] = row.tooltip
				end
			end
			return found
		end
		local shown = tooltips()
		assert.are.equal(SENTENCE .. "\n\nTarget: You thank <Target>.\n\nNo target: You thank everyone around you.", shown[_G.EMOTE98_CMD1])
		local seen = { [SENTENCE] = true }
		for _, emote in ipairs(ns.EMOTES) do
			local tooltip = shown[_G["EMOTE" .. emote.number .. "_CMD1"]]
			assert.is_nil(seen[tooltip])
			seen[tooltip] = true
		end
		local locale = GetLocale
		GetLocale = function() return "deDE" end
		shown = tooltips()
		GetLocale = locale
		assert.are.equal(SENTENCE, shown[_G.EMOTE98_CMD1])
	end)

	it("shows no such row to a druid", function()
		assert.is_nil(ns.settings.buffNoManaARCANE_INTELLECT)
	end)

	-- Only the caster buffs wait; everyone wants Mark of the Wild.
	it("does not make a warrior wait for Mark of the Wild", function()
		world.units.player.auras = { MARK_3, 1075, AI }
		world.units.nameplate1 = { guid = "Player-1-0201", name = "Fighter", level = 40, class = "WARRIOR", auras = { AI } }
		world.units.nameplate2 = { guid = "Player-1-0202", name = "Mage", level = 40, class = "MAGE", auras = { AI } }
		assert.is_truthy(macro():find("/targetexact Fighter", 1, true))
	end)
end)

-- A paladin's three blessings were counted as three buffs, each cast wiping the last.
describe("Paladin blessings", function()
	local KINGS, MIGHT, MIGHT_2, WISDOM, GREATER_KINGS = 20217, 19740, 19834, 19742, 25898
	local ME, OTHER, SECRET = "Player-1-0001", "Player-1-0077", {}
	local spells = {
		[KINGS] = { 20, "", "Blessing of Kings" }, [MIGHT] = { 4, "Rank 1", "Blessing of Might" },
		[MIGHT_2] = { 12, "Rank 2", "Blessing of Might" }, [WISDOM] = { 14, "Rank 1", "Blessing of Wisdom" },
	}
	local function know(...)
		for id in pairs(KNOWN) do KNOWN[id] = nil end
		for _, id in ipairs({ ... }) do KNOWN[id] = true end
		client.Fire("SPELLS_CHANGED")
	end
	before_each(function()
		reset()
		for id, spell in pairs(spells) do LEARNED[id], SUBTEXT[id], NAMES[id] = spell[1], spell[2], spell[3] end
		world.units.player = { guid = ME, name = "Me", level = 30, class = "PALADIN",
			auras = { { KINGS, caster = ME, duration = 0 } } }
		start()
		know(KINGS, MIGHT, MIGHT_2, WISDOM)
	end)
	-- What a press casts on a player of this class wearing these buffs: the spell as the macro names it.
	local function cast(class, ...)
		world.units.nameplate1 = { guid = "Player-1-0005", name = "Near", level = 30, class = class, auras = { ... } }
		client.Fire("UNIT_AURA", "nameplate1")
		return macro():match("%] (Blessing[^\n]+)") or "none"
	end

	-- A fight's first press cast Kings over the Wisdom you gave yourself by hand.
	it("keeps the blessing you wear from yourself in the fight's list", function()
		world.units.player.auras = { { WISDOM, caster = ME, duration = 0 } }
		client.Fire("UNIT_AURA", "player")
		client.Fire("PLAYER_REGEN_DISABLED")
		assert.is_truthy(_G.BuffulatorBuffNext:GetAttribute("macrotext"):find("reset=target/combat Blessing of Wisdom$"))
	end)

	-- The list came out empty, and a press cast nothing all fight.
	it("sets a fight list while a blessing you wear hides its caster", function()
		world.units.player.auras = { { WISDOM, caster = SECRET, duration = 0 } }
		local baseSecret = issecretvalue
		issecretvalue = function(value) return value == SECRET or baseSecret(value) end
		client.Fire("UNIT_AURA", "player")
		client.Fire("PLAYER_REGEN_DISABLED")
		issecretvalue = baseSecret
		assert.is_truthy((_G.BuffulatorBuffNext:GetAttribute("macrotext") or ""):find("reset=target/combat Blessing of Kings$"))
	end)

	for class, picks in pairs({
		WARRIOR = { "Kings", "Might", "none" }, ROGUE = { "Kings", "Might", "none" },
		MAGE = { "Wisdom", "Kings", "none" }, PRIEST = { "Wisdom", "Kings", "none" }, WARLOCK = { "Wisdom", "Kings", "none" },
		HUNTER = { "Kings", "Wisdom", "none" }, DRUID = { "Kings", "Wisdom", "Might" },
		PALADIN = { "Kings", "Might", "Wisdom" }, SHAMAN = { "Kings", "Wisdom", "Might" },
	}) do
		it("gives a " .. class:lower() .. " " .. table.concat(picks, ", then "), function()
			local ids = { Might = MIGHT_2, Kings = KINGS, Wisdom = WISDOM }
			local names = { Might = "Blessing of Might(Rank 2)", Kings = "Blessing of Kings",
				Wisdom = "Blessing of Wisdom(Rank 1)", none = "none" }
			local worn = {}
			for _, pick in ipairs(picks) do
				assert.are.equal(names[pick], cast(class, unpack(worn)))
				worn[#worn + 1] = { ids[pick], caster = OTHER }
			end
		end)
	end

	for _, case in ipairs({
		{ what = "leaves a blessing of yours of another kind alone", class = "WARRIOR", worn = { WISDOM, caster = ME }, cast = "none" },
		{ what = "raises the rank of yours", class = "WARRIOR", worn = { MIGHT, caster = ME }, cast = "Blessing of Might(Rank 2)" },
		{ what = "gives a blessing of theirs in place of raising one that stood in", class = "MAGE", worn = { MIGHT, caster = ME }, cast = "Blessing of Wisdom(Rank 1)" },
		{ what = "counts a Greater Blessing as that blessing", class = "WARRIOR", worn = { GREATER_KINGS, caster = OTHER }, cast = "Blessing of Might(Rank 2)" },
		{ what = "passes over a blessing whose caster is hidden", class = "WARRIOR", worn = { KINGS, caster = SECRET }, cast = "none" },
	}) do
		it(case.what, function()
			local baseSecret = issecretvalue
			issecretvalue = function(value) return value == SECRET end
			local text = cast(case.class, case.worn)
			issecretvalue = baseSecret
			assert.are.equal(case.cast, text)
		end)
	end

	for _, case in ipairs({
		{ primary = "BLESSING_OF_MIGHT", class = "WARRIOR", cast = "Blessing of Might(Rank 2)" },
		{ primary = "BLESSING_OF_WISDOM", class = "DRUID", cast = "Blessing of Wisdom(Rank 1)" },
		{ primary = "BLESSING_OF_WISDOM", class = "WARRIOR", cast = "Blessing of Kings" },
		{ primary = "BLESSING_OF_MIGHT", class = "MAGE", cast = "Blessing of Wisdom(Rank 1)" },
		{ primary = "BLESSING_OF_WISDOM", class = "DRUID", worn = { WISDOM, caster = OTHER }, cast = "Blessing of Kings" },
	}) do
		it("gives a " .. case.class:lower() .. (case.worn and " wearing it" or "") .. " " .. case.cast .. " with "
			.. case.primary .. " as primary", function()
			ns.options.primaryBlessing = case.primary
			assert.are.equal(case.cast, cast(case.class, case.worn))
		end)
	end

	-- Regression: a group's healer got their class's first blessing, though the game says they heal.
	for _, case in ipairs({
		{ what = "gives a healer in your group Wisdom", unit = "party1", role = "HEALER", cast = "Blessing of Wisdom(Rank 1)" },
		{ what = "gives a damage dealer in your group their class's first", unit = "party1", role = "DAMAGER", cast = "Blessing of Kings" },
		{ what = "goes by class for a player outside your group", unit = "nameplate1", role = "HEALER", cast = "Blessing of Kings" },
	}) do
		it(case.what, function()
			world.units[case.unit] = { guid = "Player-1-0005", name = "Near", level = 30, class = "DRUID", role = case.role,
				party = case.unit == "party1", auras = {} }
			assert.is_truthy(macro():find(case.cast, 1, true))
		end)
	end

	-- A player wearing a blessing who buffed you and left view stopped the scan with an error.
	it("gives a player who buffed you and left view the blessing they lack", function()
		cast("WARRIOR", { KINGS, caster = OTHER })
		aura(1, 1243, "Player-1-0005")
		macro()
		world.offscreen = { ["Player-1-0005"] = { class = "WARRIOR", name = "Near", level = 30 } }
		world.units.nameplate1 = nil
		assert.is_truthy(macro():find("Blessing of Might(Rank 2)", 1, true))
	end)

	-- Kings was picked for a player too low for any rank of it, and they got nothing.
	it("gives a low level hunter the blessing that lands", function()
		world.units.nameplate1 = { guid = "Player-1-0005", name = "Near", level = 5, class = "HUNTER", auras = {} }
		assert.is_truthy(macro():find("Blessing of Wisdom(Rank 1)", 1, true))
	end)

	it("gives Kings to a player whose class is hidden", function()
		local baseSecret = issecretvalue
		issecretvalue = function(value) return value == SECRET end
		local text = cast(SECRET)
		issecretvalue = baseSecret
		assert.are.equal("Blessing of Kings", text)
	end)

	it("offers no blessing with Blessings off", function()
		ns.options.buffBLESSINGS = false
		assert.are.equal("none", cast("WARRIOR"))
	end)

	it("shows a paladin one switch and one choice", function()
		world.units.player.class = "PALADIN"
		ns.InitSettings()
		assert.is_truthy(ns.settings.buffBLESSINGS)
		assert.is_truthy(ns.settings.primaryBlessing)
		assert.is_nil(ns.settings.buffBLESSING_OF_KINGS)
	end)

	-- A level 10 paladin, who knows Might alone, was offered no mage, priest, warlock or hunter.
	it("gives every class what you have until you know a blessing of theirs", function()
		know(MIGHT)
		world.units.player.auras = { { MIGHT, caster = ME } }
		for _, class in ipairs({ "WARRIOR", "SHAMAN", "MAGE", "HUNTER" }) do
			assert.are.equal("Blessing of Might(Rank 1)", cast(class))
		end
	end)

	it("goes by class once you know a blessing of theirs", function()
		know(MIGHT, WISDOM)
		world.units.player.auras = { { MIGHT, caster = ME } }
		assert.are.equal("Blessing of Wisdom(Rank 1)", cast("MAGE"))
		assert.are.equal("none", cast("MAGE", { WISDOM, caster = OTHER }))
	end)

	-- Might given to a mage before you knew Wisdom was renewed for good, so Wisdom never came.
	describe("one that stood in", function()
		local function might(left)
			return { MIGHT_2, caster = ME, expires = world.now + left, duration = 3600 }
		end
		before_each(function() ns.options.topOffBuffs = true end)

		it("stays until it is due, then gives way", function()
			assert.are.equal("none", cast("MAGE", might(1900)))
			assert.are.equal("Blessing of Wisdom(Rank 1)", cast("MAGE", might(1700)))
			assert.are.equal(world.now + 1700, ns.CurrentNeed().expires)
		end)

		it("gives way in its last 2 minutes on a group member with top-offs off", function()
			ns.options.topOffBuffs = false
			world.units.party1 = { guid = "Player-1-0005", name = "Near", level = 30, class = "MAGE", party = true, auras = { might(130) } }
			assert.are.equal("none", macro())
			world.units.party1.auras = { might(110) }
			client.Fire("UNIT_AURA", "party1")
			assert.is_truthy(macro():find("[@party1] Blessing of Wisdom(Rank 1)", 1, true))
		end)

		it("is renewed while you know none of theirs", function()
			know(MIGHT, MIGHT_2)
			world.units.player.auras = { { MIGHT_2, caster = ME, duration = 0 } }
			assert.are.equal("Blessing of Might(Rank 2)", cast("MAGE", might(1700)))
		end)

		it("is renewed while they wear all of theirs from others", function()
			assert.are.equal("Blessing of Might(Rank 2)",
				cast("MAGE", might(1700), { WISDOM, caster = OTHER }, { KINGS, caster = OTHER }))
		end)

		it("never changes one of their class's", function()
			assert.are.equal("Blessing of Might(Rank 2)", cast("WARRIOR", might(1700)))
		end)

		it("stays on a player who buffed you and left view until it runs out", function()
			cast("MAGE", might(20))
			ns.options.topOffBuffs = false
			aura(1, 1243, "Player-1-0005")
			macro()
			world.offscreen = { ["Player-1-0005"] = { class = "MAGE", name = "Near", level = 30 } }
			world.units.nameplate1 = nil
			assert.are.equal("none", macro())
			later(21)
			assert.is_truthy(macro():find("Blessing of Wisdom(Rank 1)", 1, true))
		end)
	end)
end)

-- A buff running out is offered to you and your group in its last
-- 2 minutes, 5 while you are already buffing; strangers only once it is gone; a weaker rank is upgraded.
-- In a crowd the line moved to another player at each press with no cast landing: the order tokens are read in
-- changes at each refresh (docs/design.md, "Who needs a buff").
describe("The player on the line", function()
	local ONE = HEAD .. "/cleartarget\n/targetexact One\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget"
	local TWO = HEAD .. "/cleartarget\n/targetexact Two\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget"
	before_each(function()
		reset()
		world.units.player = { guid = "Player-1-0001", name = "Me", level = 40, auras = { MARK_3, 1075 } }
		world.units.nameplate1 = { guid = "Player-1-0011", name = "One", level = 40, auras = {} }
		world.units.nameplate2 = { guid = "Player-1-0012", name = "Two", level = 40, auras = {} }
		start()
	end)

	it("stays while the plates are read in another order", function()
		assert.are.equal(ONE, macro())
		world.units.nameplate1, world.units.nameplate2 = world.units.nameplate2, world.units.nameplate1
		assert.are.equal(ONE, macro())
	end)

	it("gives way to your own missing buff", function()
		assert.are.equal(ONE, macro())
		world.units.player.auras = { 1075 }
		client.Fire("UNIT_AURA", "player")
		assert.are.equal(HEAD .. "/cast [@player] Mark of the Wild(Rank 3)", macro())
	end)

	-- Once on the line, your own top-up stayed ahead of a player who had no buff.
	it("leaves your own buff about to run out for a player with none who walks up", function()
		local one = world.units.nameplate1
		world.units.nameplate1, world.units.nameplate2 = nil, nil
		world.units.player.auras = { 1075, { MARK_3, expires = world.now + 60, duration = 1800 } }
		client.Fire("UNIT_AURA", "player")
		assert.are.equal(HEAD .. "/cast [@player] Mark of the Wild(Rank 3)", macro())
		world.units.nameplate1 = one
		macro()
		later(1)
		assert.are.equal(ONE, macro())
	end)

	-- At the edge of range a stranger came and went, and the line and its icon swapped with each step.
	it("keeps your own short buff until a stranger has been in reach for a second", function()
		local one = world.units.nameplate1
		world.units.nameplate1, world.units.nameplate2 = nil, nil
		world.units.player.auras = { MARK_3 }
		client.Fire("UNIT_AURA", "player")
		assert.is_truthy(macro():find("[@player] Thorns", 1, true))
		for _ = 1, 3 do
			world.units.nameplate1 = one
			assert.is_truthy(macro():find("[@player] Thorns", 1, true))
			later(0.5)
			world.units.nameplate1 = nil
			assert.is_truthy(macro():find("[@player] Thorns", 1, true))
		end
		world.units.nameplate1 = one
		macro()
		later(0.9)
		assert.is_truthy(macro():find("[@player] Thorns", 1, true))
		-- Nothing else changes: the line looks again by itself.
		later(0.2)
		later(0)
		assert.are.equal(ONE, _G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	it("leaves your own short buff at once for your target", function()
		world.units.nameplate1, world.units.nameplate2 = nil, nil
		world.units.player.auras = { MARK_3 }
		client.Fire("UNIT_AURA", "player")
		macro()
		world.units.target = { guid = "Player-1-0002", name = "Pal", level = 40, auras = {} }
		assert.are.equal(HEAD .. "/cast [@target] Mark of the Wild(Rank 3)", macro())
	end)

	-- One timer waited for the stranger who would go first, and passed over one who had stayed their second.
	it("goes to the first stranger to have stayed a second, not the one on the move who came back", function()
		local one, two = world.units.nameplate1, world.units.nameplate2
		one.speed = 7
		world.units.nameplate1, world.units.nameplate2 = nil, nil
		world.units.player.auras = { MARK_3 }
		client.Fire("UNIT_AURA", "player")
		macro()
		world.units.nameplate1 = one
		macro()
		later(0.25)
		world.units.nameplate1 = nil
		macro()
		later(0.25)
		world.units.nameplate2 = two
		macro()
		later(0.25)
		world.units.nameplate1 = one
		macro()
		for _ = 1, 7 do later(0.125) end
		later(0)
		assert.are.equal(TWO, _G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	-- The timer stood for a later stranger while one longer in reach came to lack the buff.
	it("looks again sooner for a stranger longer in reach who comes to lack the buff", function()
		local one, two = world.units.nameplate1, world.units.nameplate2
		one.auras, world.units.nameplate2 = { MARK }, nil
		client.Fire("UNIT_AURA", "nameplate1")
		assert.are.equal(ONE, macro())
		later(0.5)
		world.units.nameplate2 = two
		macro()
		later(0.25)
		world.units.player.auras = { MARK_3 }
		assert.is_truthy(macro():find("[@player] Thorns", 1, true))
		later(0.125)
		one.auras = {}
		assert.is_truthy(macro():find("[@player] Thorns", 1, true))
		later(0.125)
		later(0)
		assert.are.equal(ONE, _G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	-- In a crowd each newcomer behind you anyway set off a scan.
	it("runs no scan for a newcomer who would not go first", function()
		world.units.nameplate2, world.units.nameplate1 = nil, nil
		world.units.player.auras = { MARK_3 }
		macro()
		world.units.nameplate1 = { guid = "Player-1-0011", name = "One", level = 40, auras = { MARK } }
		macro()
		local next, scans = ns.NextNeed, 0
		ns.NextNeed = function(...) scans = scans + 1 return next(...) end
		later(1.5)
		later(0)
		assert.are.equal(0, scans)
	end)

	-- Time in reach before a fight counted after it, though they had left meanwhile.
	it("starts a stranger's second over after a fight", function()
		local one = world.units.nameplate1
		world.units.nameplate2, one.auras = nil, { MARK }
		world.units.player.auras = { MARK_3 }
		client.Fire("UNIT_AURA", "player")
		macro()
		world.combat = true
		client.Fire("PLAYER_REGEN_DISABLED")
		later(10)
		world.combat = false
		client.Fire("PLAYER_REGEN_ENABLED")
		later(0)
		assert.is_truthy(macro():find("[@player] Thorns", 1, true))
		one.auras = {}
		assert.is_truthy(macro():find("[@player] Thorns", 1, true))
	end)

	it("goes to a stranger just come in reach at once when the player on the line has the buff", function()
		world.units.nameplate2 = nil
		assert.are.equal(ONE, macro())
		world.units.nameplate2 = { guid = "Player-1-0012", name = "Two", level = 40, auras = {} }
		world.units.nameplate1.auras = { MARK_3 }
		assert.are.equal(TWO, macro())
	end)

	-- A passer-by with a weaker rank held the line for seconds while one with no buff ran past.
	it("leaves a player with a weaker rank for one with no buff, and stays on them among weaker ranks", function()
		local one, two = world.units.nameplate1, world.units.nameplate2
		one.auras, world.units.nameplate2 = { MARK }, nil
		client.Fire("UNIT_AURA", "nameplate1")
		assert.are.equal(ONE, macro())
		two.auras = { MARK }
		world.units.nameplate1, world.units.nameplate2 = two, one
		assert.are.equal(ONE, macro())
		later(1)
		two.auras = {}
		client.Fire("UNIT_AURA", "nameplate1")
		assert.are.equal(TWO, macro())
	end)

	-- The order the plates are read in changes; whoever stays could be passed over for good.
	it("goes, once free, to whoever has been in reach longest", function()
		macro()
		world.now = world.now + 1
		world.units.nameplate3 = world.units.nameplate2
		world.units.nameplate2 = { guid = "Player-1-0013", name = "Three", level = 40, auras = {} }
		assert.are.equal(ONE, macro())
		world.units.nameplate1 = nil
		assert.are.equal(TWO, macro())
	end)

	it("starts a player over who leaves reach and comes back", function()
		world.units.nameplate1 = nil
		macro()
		world.now = world.now + 1
		world.units.nameplate1 = { guid = "Player-1-0011", name = "One", level = 40, auras = {} }
		assert.are.equal(TWO, macro())
		world.units.nameplate2.far = true
		world.units.nameplate3 = { guid = "Player-1-0013", name = "Three", level = 40, auras = {} }
		assert.are.equal(ONE, macro())
		world.now = world.now + 1
		world.units.nameplate2.far = nil
		assert.are.equal(ONE, macro())
		world.units.nameplate1 = nil
		assert.is_truthy(macro():find("/targetexact Three", 1, true))
	end)

	it("goes, once free, to a stranger on the move before one standing still", function()
		macro()
		world.now = world.now + 1
		world.units.nameplate3 = { guid = "Player-1-0013", name = "Three", level = 40, auras = {}, speed = 7 }
		assert.are.equal(ONE, macro())
		world.units.nameplate1 = nil
		assert.is_truthy(macro():find("/targetexact Three", 1, true))
		-- They stop and another sets off: the name stays.
		world.units.nameplate3.speed, world.units.nameplate2.speed = 0, 7
		assert.is_truthy(macro():find("/targetexact Three", 1, true))
	end)

	-- A fight or a dungeon can hide both; comparing a hidden value is an error in the game.
	it("counts a stranger whose speed and away flag are hidden as standing and here", function()
		local SECRET = {}
		local baseSecret = issecretvalue
		issecretvalue = function(value) return value == SECRET end
		world.units.nameplate1.speed, world.units.nameplate1.away = SECRET, SECRET
		local baseAway = UnitIsAFK
		UnitIsAFK = function(unit) return U(unit) and U(unit).away or false end
		local first = macro()
		world.units.nameplate2.speed = 7
		world.units.nameplate1.far = true
		macro()
		world.units.nameplate1.far = nil
		local second = macro()
		issecretvalue, UnitIsAFK = baseSecret, baseAway
		assert.are.equal(ONE, first)
		assert.are.equal(TWO, second)
	end)

	it("offers a stranger who is away after the others", function()
		world.units.nameplate1.away = true
		assert.are.equal(TWO, macro())
		world.units.nameplate2 = nil
		assert.are.equal(ONE, macro())
	end)

	-- Nothing scanned when they went away, so the line kept them.
	it("leaves a player who goes away while on it", function()
		assert.are.equal(ONE, macro())
		later(1)
		world.units.nameplate1.away = true
		client.Fire("PLAYER_FLAGS_CHANGED", "nameplate1")
		later(0)
		assert.are.equal(TWO, _G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	it("moves on once they are gone", function()
		assert.are.equal(ONE, macro())
		world.units.nameplate1, world.units.nameplate2 = world.units.nameplate2, nil
		assert.are.equal(TWO, macro())
	end)

	-- Their plate's token, now someone else's, is read in its place in the order, not first.
	it("moves on to your group once they are gone, ahead of whoever took their plate", function()
		assert.are.equal(ONE, macro())
		world.units.nameplate1, world.units.nameplate2 = world.units.nameplate2, nil
		world.units.party1 = { guid = "Player-1-0002", name = "Pal", level = 40, party = true, auras = {} }
		assert.are.equal(HEAD .. "/cast [@party1] Mark of the Wild(Rank 3)", macro())
	end)
end)

describe("Rebuff", function()
	local HOUR = 3600
	local function wearing(left, spell, duration)
		return { spell or MARK_3, expires = world.now + left, duration = duration or HOUR }
	end
	local function party(aura)
		world.units.party1 = { guid = "Player-1-0002", name = "Pal", level = 40, party = true, auras = { aura } }
	end
	local function stranger(aura)
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Passer", level = 40, auras = { aura } }
	end
	local PAL = HEAD .. "/cast [@party1] Mark of the Wild(Rank 3)"
	local PASSER = HEAD .. "/cleartarget\n/targetexact Passer\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget"
	before_each(function()
		reset()
		world.units.player = { guid = "Player-1-0001", name = "Me", level = 40, auras = { MARK_3, 1075 } }
		start()
	end)

	for _, case in ipairs({
		{ what = "a group member with 119 s left", setup = function() party(wearing(119)) end, macro = PAL },
		{ what = "a group member with 121 s left", setup = function() party(wearing(121)) end, macro = "none" },
		{ what = "a group member wearing the group version", setup = function() party(wearing(30, GIFT)) end,
			macro = "none" },
		{ what = "a group member whose time left is hidden", setup = function() party(MARK_3) end, macro = "none" },
		{ what = "a stranger with 30 s left", setup = function() stranger(wearing(30)) end, macro = "none" },
		{ what = "a stranger wearing a weaker rank", setup = function() stranger(wearing(HOUR, MARK)) end,
			macro = PASSER },
		{ what = "a stranger wearing no buff", setup = function() stranger(nil) end, macro = PASSER },
	}) do
		it("gives " .. (case.macro == "none" and "nothing to " or "a cast to ") .. case.what, function()
			case.setup()
			assert.are.equal(case.macro, macro())
		end)
	end

	-- A stranger who buffed you came before you and your group, and one on the line stayed ahead of your group.
	it("offers you first, then your group, a stranger who buffed you, then other strangers", function()
		local function bare(guid, name, group)
			return { guid = guid, name = name, level = 40, party = group, auras = {} }
		end
		local function named(name)
			return HEAD .. "/cleartarget\n/targetexact " .. name .. "\n/cast [help,nodead] Mark of the Wild(Rank 3)\n"
		end
		world.units.nameplate1 = bare("Player-1-0003", "Passer")
		assert.are.equal(PASSER, macro())
		world.units.nameplate2 = bare("Player-1-0005", "Kindly")
		ns.buffedBy["Player-1-0005"] = { name = "Kindly", at = world.now, spellID = 1243 }
		macro()
		later(1)
		assert.are.equal(named("Kindly") .. "/cleartarget", macro())
		world.units.party1 = bare("Player-1-0002", "Pal", true)
		assert.are.equal(PAL, macro())
		world.units.player.auras = { 1075 }
		client.Fire("UNIT_AURA", "player")
		assert.are.equal(HEAD .. "/cast [@player] Mark of the Wild(Rank 3)", macro())
	end)

	-- With a player targeted who needed a buff, a press went to you first.
	for _, case in ipairs({
		{ what = "a stranger you target before you", auras = {}, macro = "/cast [@target] Mark of the Wild(Rank 3)" },
		{ what = "a stranger you target a stronger rank before you", auras = { MARK },
			macro = "/cast [@target] Mark of the Wild(Rank 3)" },
		{ what = "a group member you target before you", auras = {}, party = true,
			macro = "/cast [@party1] Mark of the Wild(Rank 3)" },
		{ what = "a short buff to a tank you target before you", auras = { MARK_3, 5487 }, party = true,
			macro = "/cast [@party1] Thorns" },
		{ what = "you first while your target needs nothing", auras = { MARK_3 },
			macro = "/cast [@player] Mark of the Wild(Rank 3)" },
	}) do
		it("gives " .. case.what, function()
			local picked = { guid = "Player-1-0004", name = "Picked", level = 40, party = case.party, auras = case.auras }
			world.units.player.auras = { 1075 }
			world.units.party1 = case.party and picked or nil
			world.units.target = picked
			assert.are.equal(HEAD .. case.macro, (macro():gsub("Thorns%b()", "Thorns")))
		end)
	end

	-- Targeting yourself would put your own short buff ahead of strangers missing a long one.
	it("keeps your own place while you target yourself", function()
		world.units.player.auras = { MARK_3 }
		world.units.target = world.units.player
		stranger(nil)
		assert.is_truthy(macro():find("/targetexact Passer", 1, true))
	end)

	it("offers the group member who buffed you before the others", function()
		world.units.party1 = { guid = "Player-1-0002", name = "Pal", level = 40, party = true, auras = {} }
		world.units.party2 = { guid = "Player-1-0006", name = "Friend", level = 40, party = true, auras = {} }
		ns.buffedBy["Player-1-0006"] = { name = "Friend", at = world.now, spellID = 1243 }
		assert.are.equal(HEAD .. "/cast [@party2] Mark of the Wild(Rank 3)", macro())
	end)

	-- A group member's top-up came before a stranger who had nothing, because they had buffed you.
	it("offers a stranger with no buff before the top-up of a member who buffed you", function()
		party(wearing(60))
		ns.buffedBy[world.units.party1.guid] = { name = "Pal", at = world.now, spellID = 1243 }
		stranger(nil)
		assert.are.equal(PASSER, macro())
	end)

	-- A weaker rank, yours or a group member's, came before a stranger who had nothing.
	it("offers a stranger with no buff before your own or a member's weaker rank", function()
		world.units.player.auras = { wearing(HOUR, MARK), 1075 }
		party(wearing(HOUR, MARK))
		stranger(nil)
		assert.are.equal(PASSER, macro())
	end)

	-- A short buff ran out on you between pulls, and its press went to you while a stranger walked off.
	it("offers a stranger with no buff before your own or a tank's short buff once it is gone", function()
		world.units.player.auras = { MARK_3 }
		world.units.party1 = { guid = "Player-1-0002", name = "Pal", level = 40, party = true, role = "TANK",
			auras = { MARK_3 } }
		stranger(nil)
		assert.are.equal(PASSER, macro())
	end)

	-- A missing short buff tied with a top-up, so your Mark about to run out could go before the tank's Thorns.
	it("offers a tank's missing short buff before your own top-up", function()
		world.units.player.auras = { wearing(60), 1075 }
		world.units.party1 = { guid = "Player-1-0002", name = "Pal", level = 40, party = true, role = "TANK",
			auras = { MARK_3 } }
		assert.are.equal(HEAD .. "/cast [@party1] Thorns(Rank 3)", macro())
	end)

	-- A priest's stranger who buffed you and lacked a short buff dropped behind everyone missing a long one.
	it("offers a stranger who buffed you, lacking a short buff and a stronger rank, before another stranger's missing buff", function()
		local FORT, FORT_2, SHADOW = 1243, 1244, 976
		LEARNED[FORT], LEARNED[FORT_2], LEARNED[SHADOW] = 1, 12, 30
		SUBTEXT[FORT], SUBTEXT[FORT_2], SUBTEXT[SHADOW] = "Rank 1", "Rank 2", "Rank 1"
		NAMES[FORT], NAMES[FORT_2], NAMES[SHADOW] = "Power Word: Fortitude", "Power Word: Fortitude", "Shadow Protection"
		for id in pairs(KNOWN) do KNOWN[id] = nil end
		KNOWN[FORT], KNOWN[FORT_2], KNOWN[SHADOW] = true, true, true
		world.units.player = { guid = "Player-1-0001", name = "Me", level = 40, class = "PRIEST", auras = { FORT_2, SHADOW } }
		client.Fire("SPELLS_CHANGED")
		world.units.nameplate1 = { guid = "Player-1-0005", name = "Kindly", level = 40, auras = { FORT } }
		world.units.nameplate2 = { guid = "Player-1-0003", name = "Passer", level = 40, auras = {} }
		ns.buffedBy["Player-1-0005"] = { name = "Kindly", at = world.now, spellID = 1243 }
		local text = macro()
		LEARNED[FORT], LEARNED[FORT_2], LEARNED[SHADOW] = nil, nil, nil
		assert.is_truthy(text:find("/targetexact Kindly\n", 1, true), text)
	end)

	-- A mage who buffed you from behind was never offered: no nameplate, so no unit to read (Steam Deck, 0d47a9a).
	describe("someone who buffed you from off screen", function()
		local AGON = HEAD .. "/cleartarget\n/targetexact Agon Eilli\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget"
		before_each(function()
			world.offscreen = { ["Player-1-0007"] = { class = "MAGE", name = "Agon", surname = "Eilli", level = 38 } }
			aura(1, 1461, "Player-1-0007")
		end)

		-- They rank with a player who buffed you in view: after your group, before other strangers.
		it("comes after your group and before a stranger in view", function()
			world.units.nameplate1 = { guid = "Player-1-0003", name = "Passer", level = 40, auras = {} }
			assert.is_truthy(macro():find("/targetexact Agon Eilli", 1, true))
			world.units.party1 = { guid = "Player-1-0002", name = "Pal", level = 40, party = true, auras = {} }
			assert.are.equal(PAL, macro())
		end)

		it("is offered by name", function()
			assert.are.equal(AGON, macro())
		end)

		it("is not offered the same buff again once it landed", function()
			macro()
			local button = _G.BuffulatorBuffNext
			button.scripts.OnClick(button, "LeftButton", false)
			client.Fire("UNIT_SPELLCAST_SENT", "player", "Agon Eilli", "Cast-1", MARK_3)
			client.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", MARK_3)
			assert.are.equal("none", macro())
		end)

		-- Only the latest was looked at: a second one took the line, and the first was lost once the second had their buff.
		it("holds the line when a second one buffs you, who comes next", function()
			assert.are.equal(AGON, macro())
			world.offscreen["Player-1-0008"] = { class = "MAGE", name = "Bryn", level = 38 }
			later(1)
			aura(2, 1461, "Player-1-0008")
			assert.are.equal(AGON, macro())
			world.offscreen["Player-1-0007"] = nil
			assert.is_truthy(macro():find("/targetexact Bryn", 1, true))
		end)

		-- They came back ahead of a player who could take the buff.
		it("stays behind a stranger in view once a cast on them failed", function()
			world.units.nameplate1 = { guid = "Player-1-0003", name = "Passer", level = 40, auras = {} }
			assert.are.equal(AGON, macro())
			local button = _G.BuffulatorBuffNext
			button.scripts.OnClick(button, "LeftButton", false)
			client.Fire("UNIT_SPELLCAST_SENT", "player", "Agon Eilli", "Cast-1", MARK_3)
			client.Fire("UNIT_SPELLCAST_FAILED", "player", "Cast-1", MARK_3)
			later(6)
			assert.are.equal(PASSER, macro())
			world.units.nameplate1 = nil
			assert.are.equal(AGON, macro())
		end)

		it("is offered for 30 seconds only", function()
			later(30)
			assert.are.equal("none", macro())
		end)

		-- You buffed a passer, they buffed you back and stepped behind you: offered the buff they already had.
		it("is not offered a buff you gave them before they buffed you", function()
			world.offscreen["Player-1-0007"] = nil
			world.units.nameplate1 = { guid = "Player-1-0007", name = "Agon Eilli", level = 38, auras = {} }
			assert.are.equal(AGON, macro())
			local button = _G.BuffulatorBuffNext
			button.scripts.OnClick(button, "LeftButton", false)
			client.Fire("UNIT_SPELLCAST_SENT", "player", "Agon Eilli", "Cast-1", MARK_3)
			client.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", MARK_3)
			world.units.nameplate1 = nil
			world.offscreen["Player-1-0007"] = { class = "MAGE", name = "Agon", surname = "Eilli", level = 38 }
			aura(2, 1461, "Player-1-0007")
			assert.are.equal("none", macro())
		end)

		-- A buff you gave them counted as worn until a reload, so it was never offered again from off screen.
		describe("after you buffed them", function()
			local function gave()
				world.units.nameplate1 = { guid = "Player-1-0007", name = "Agon Eilli", level = 38, auras = {} }
				assert.are.equal(AGON, macro())
				local button = _G.BuffulatorBuffNext
				button.scripts.OnClick(button, "LeftButton", false)
				client.Fire("UNIT_SPELLCAST_SENT", "player", "Agon Eilli", "Cast-1", MARK_3)
				client.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", MARK_3)
			end
			local function wears(...)
				world.units.nameplate1.auras = { ... }
				client.Fire("UNIT_AURA", "nameplate1", {})
				macro()
			end
			local function offered()
				return _G.BuffulatorBuffNext:GetAttribute("macrotext") == AGON
			end

			-- Nothing else changes as it runs out, so the line must look again by itself.
			for _, case in ipairs({ { what = "the end read on them", lasts = 1800, read = true }, { what = "an hour when never read", lasts = 3600 },
				{ what = "an hour when read with its end hidden", lasts = 3600, noEnd = true } }) do
				it("is offered it again after " .. case.what, function()
					gave()
					if case.read then wears({ MARK_3, expires = world.now + case.lasts, duration = case.lasts }) end
					if case.noEnd then wears(MARK_3) end
					world.units.nameplate1 = nil
					later(case.lasts - 1)
					aura(2, 1461, "Player-1-0007")
					assert.are.equal("none", macro())
					later(1)
					later(0)
					assert.is_true(offered())
				end)
			end

			-- They buffed you while still in view, so the copy the scan kept of their buffs had no end either.
			it("is offered it again after an hour when its end was hidden as they buffed you", function()
				gave()
				wears(MARK_3)
				later(3590)
				aura(2, 1461, "Player-1-0007")
				macro()
				world.units.nameplate1 = nil
				assert.are.equal("none", macro())
				later(10)
				later(0)
				assert.is_true(offered())
			end)

			-- The scan after the cast can still read the weaker rank it replaced, and took its last minute for the new one's.
			it("is not offered it again as the weaker rank it replaced would have run out", function()
				world.units.nameplate1 = { guid = "Player-1-0007", name = "Agon Eilli", level = 38,
					auras = { { MARK_2, expires = world.now + 60, duration = 1800 } } }
				assert.are.equal(AGON, macro())
				local button = _G.BuffulatorBuffNext
				button.scripts.OnClick(button, "LeftButton", false)
				client.Fire("UNIT_SPELLCAST_SENT", "player", "Agon Eilli", "Cast-1", MARK_3)
				client.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", MARK_3)
				macro()
				wears(MARK_3)
				world.units.nameplate1 = nil
				later(61)
				aura(2, 1461, "Player-1-0007")
				assert.are.equal("none", macro())
			end)

			it("is offered it again once it was read gone", function()
				gave()
				wears({ MARK_3, expires = world.now + 1800, duration = 1800 })
				wears()
				world.units.nameplate1 = nil
				aura(2, 1461, "Player-1-0007")
				assert.are.equal(AGON, macro())
			end)
		end)

		-- A buff seen on them in its last seconds kept them off the line for good once their plate was gone.
		it("is offered a buff once the one last seen on them runs out", function()
			world.units.nameplate1 = { guid = "Player-1-0007", name = "Agon Eilli", level = 38,
				auras = { { MARK_3, expires = world.now + 3, duration = 1800 } } }
			assert.are.equal("none", macro())
			world.units.nameplate1 = nil
			assert.are.equal("none", macro())
			later(3)
			assert.are.equal(AGON, macro())
		end)

		-- A dead player's token still held the last target's buffs, which were kept as theirs.
		it("is offered a buff only the player targeted before them wore", function()
			world.units.target = { guid = "Player-1-0009", name = "Other", level = 38, auras = { MARK_3 } }
			macro()
			world.units.target = { guid = "Player-1-0007", name = "Agon Eilli", level = 38, auras = {}, dead = true }
			client.Fire("PLAYER_TARGET_CHANGED")
			macro()
			world.units.target = nil
			assert.are.equal(AGON, macro())
		end)

		-- Read as flagged while in view, they were offered by name with no word that the cast flags you.
		for _, pvp in ipairs({ true, false }) do
			it("is offered with flagsYou " .. tostring(pvp) .. " when last seen with PvP " .. (pvp and "on" or "off"), function()
				world.units.target = { guid = "Player-1-0007", name = "Agon Eilli", level = 38, auras = {}, far = true, pvp = pvp }
				client.Fire("PLAYER_TARGET_CHANGED")
				macro()
				world.units.target = nil
				assert.are.equal(AGON, macro())
				assert.are.equal(pvp, ns.CurrentNeed().flagsYou)
			end)
		end

		it("is not offered while you skip PvP-flagged players, since their flag cannot be read", function()
			ns.options.buffFlagged = false
			assert.are.equal("none", macro())
		end)
	end)

	-- Ahead of the plates, the player under the cursor took the line, and the name changed as the cursor crossed a crowd.
	it("offers a player on a nameplate before one only under the cursor", function()
		stranger(nil)
		world.units.mouseover = { guid = "Player-1-0009", name = "Hovered", level = 40, auras = {} }
		assert.are.equal(PASSER, macro())
	end)

	-- The count kept the player the cursor had left for a mob.
	it("stops counting a player the cursor left", function()
		stranger(nil)
		world.units.mouseover = { guid = "Player-1-0009", name = "Hovered", level = 40, auras = {} }
		macro()
		assert.are.equal(1, ns.CurrentNeed().others)
		world.units.mouseover = { guid = "Creature-1", name = "Wolf", level = 40, auras = {}, mob = true }
		client.Fire("UPDATE_MOUSEOVER_UNIT")
		later(0)
		assert.are.equal(0, ns.CurrentNeed().others)
	end)

	-- A group member's top-up came before another member who had nothing.
	it("offers a member with no buff before another member's top-up", function()
		party(wearing(60))
		world.units.party2 = { guid = "Player-1-0004", name = "Bare", level = 40, party = true, auras = {} }
		assert.are.equal(HEAD .. "/cast [@party2] Mark of the Wild(Rank 3)", macro())
	end)

	-- Nothing else changes as a buff ages, so the line must come on by itself when the window opens.
	it("offers a group member's buff when its last 2 minutes begin", function()
		party(wearing(125))
		assert.are.equal("none", macro())
		later(6)
		-- Read without asking for a refresh: only the window's own timer can have set it.
		assert.are.equal(PAL, _G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	it("offers buffs ending within 5 minutes right after a Buff Next cast", function()
		world.units.party2 = { guid = "Player-1-0004", name = "Bare", level = 40, party = true, auras = {} }
		party(wearing(240))
		assert.are.equal(HEAD .. "/cast [@party2] Mark of the Wild(Rank 3)", macro())
		local button = _G.BuffulatorBuffNext
		button.scripts.OnClick(button, "LeftButton", false)
		client.Fire("UNIT_SPELLCAST_SENT", "player", "Bare", "Cast-1", MARK_3)
		client.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", MARK_3)
		world.units.party2.auras = { wearing(HOUR) }
		client.Fire("UNIT_AURA", "party2")
		assert.are.equal(PAL, macro())
		later(31)
		assert.are.equal("none", macro())
	end)
end)

describe("Top-offs", function()
	local HOUR = 3600
	local function wearing(left, spell, duration)
		return { spell or MARK_3, expires = world.now + left, duration = duration or HOUR }
	end
	local function party(aura)
		world.units.party1 = { guid = "Player-1-0002", name = "Pal", level = 40, party = true, auras = { aura } }
	end
	local function stranger(aura, name)
		world.units.nameplate1 = { guid = "Player-1-0003", name = name or "Passer", level = 40, auras = aura and { aura } or {} }
	end
	local PAL = HEAD .. "/cast [@party1] Mark of the Wild(Rank 3)"
	local PASSER = HEAD .. "/cleartarget\n/targetexact Passer\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget"
	before_each(function()
		reset()
		BAR.time = nil
		world.units.player = { guid = "Player-1-0001", name = "Me", level = 40, auras = { MARK_3, 1075 } }
		start()
	end)
	local function on()
		ns.options.topOffBuffs = true
	end

	it("is off by default, with its own row under Buffs", function()
		assert.is_false(ns.options.topOffBuffs)
		assert.are.equal("Top Off Buffs", ns.settings.topOffBuffs.label)
		stranger(wearing(HOUR / 2))
		assert.are.equal("none", macro())
	end)

	it("offers a stranger at half time once turned on", function()
		on()
		stranger(wearing(HOUR / 2))
		assert.are.equal(PASSER, macro())
		assert.are.equal("topoff", ns.CurrentNeed().why)
	end)

	it("offers nothing just above half", function()
		on()
		stranger(wearing(HOUR / 2 + 1))
		assert.are.equal("none", macro())
	end)

	it("follows the percent of time left you choose, half until you change it", function()
		on()
		assert.are.equal(50, ns.DEFAULTS.topOffPercent)
		stranger(wearing(HOUR * 0.7))
		assert.are.equal("none", macro())
		ns.options.topOffPercent = 70
		assert.are.equal(PASSER, macro())
		ns.options.topOffPercent = 30
		stranger(wearing(HOUR / 2))
		assert.are.equal("none", macro())
		stranger(wearing(HOUR * 0.3))
		assert.are.equal(PASSER, macro())
	end)

	it("comes on by itself at the percent you choose", function()
		on()
		ns.options.topOffPercent = 70
		party(wearing(HOUR * 0.7 + 1))
		assert.are.equal("none", macro())
		later(2)
		assert.are.equal(PAL, _G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	it("offers you before a stranger at half", function()
		on()
		world.units.player.auras = { wearing(HOUR / 2), 1075 }
		stranger(wearing(HOUR / 2))
		assert.are.equal(HEAD .. "/cast [@player] Mark of the Wild(Rank 3)", macro())
	end)

	it("offers your group before a stranger at half", function()
		on()
		party(wearing(HOUR / 2))
		stranger(wearing(HOUR / 2))
		assert.are.equal(PAL, macro())
	end)

	it("offers a missing buff before a top-off, even for your target", function()
		on()
		world.units.target = { guid = "Player-1-0004", name = "Picked", level = 40, auras = { wearing(HOUR / 2) } }
		stranger(nil)
		assert.is_truthy(macro():find("/targetexact Passer", 1, true))
	end)

	it("offers a missing buff before a top-off of a player who buffed you", function()
		on()
		party(wearing(HOUR / 2))
		ns.buffedBy[world.units.party1.guid] = { name = "Pal", at = world.now, spellID = 1243 }
		stranger(nil)
		assert.are.equal(PASSER, macro())
	end)

	it("never tops off a short buff", function()
		on()
		world.units.player.auras = { MARK_3, wearing(300, 1075, 600) }
		assert.are.equal("none", macro())
	end)

	it("never tops off a group version", function()
		on()
		party(wearing(HOUR / 2, GIFT))
		assert.are.equal("none", macro())
	end)

	it("never tops off a buff whose time is hidden", function()
		on()
		party(MARK_3)
		assert.are.equal("none", macro())
		local SECRET, baseSecret = {}, issecretvalue
		issecretvalue = function(value) return value == SECRET end
		world.timesHidden = SECRET
		party(wearing(HOUR / 2))
		local offered = macro()
		issecretvalue = baseSecret
		assert.are.equal("none", offered)
		world.timesHidden = nil
		party(MARK_3)
		assert.are.equal("none", macro())
	end)

	it("keeps the 2-minute rebuff ahead of a top-off", function()
		on()
		party(wearing(60))
		stranger(wearing(HOUR / 2))
		assert.are.equal(PAL, macro())
		assert.are.equal("expiring", ns.CurrentNeed().why)
	end)

	it("comes on by itself when half its time is gone", function()
		on()
		party(wearing(HOUR / 2 + 1))
		assert.are.equal("none", macro())
		later(2)
		assert.are.equal(PAL, _G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	it("leaves top-offs out of the count while a real need is on the line", function()
		on()
		stranger(nil)
		party(wearing(HOUR / 2))
		assert.are.equal(PASSER, macro())
		assert.are.equal(0, ns.CurrentNeed().others)
		assert.are.equal("", world.lineFrame.count.text)
	end)

	it("counts other top-offs when a top-off is on the line", function()
		on()
		party(wearing(HOUR / 2))
		stranger(wearing(HOUR / 2))
		assert.are.equal(PAL, macro())
		assert.are.equal(1, ns.CurrentNeed().others)
		assert.are.equal("+1", world.lineFrame.count.text)
	end)

	it("shows the time left beside the name, and counts it down with no scan", function()
		on()
		stranger(wearing(HOUR / 2))
		macro()
		assert.are.equal("30m", world.lineFrame.time.text)
		local next, scans = ns.NextNeed, 0
		ns.NextNeed = function(...) scans = scans + 1 return next(...) end
		later(60)
		ns.NextNeed = next
		assert.are.equal(0, scans)
		assert.are.equal("29m", world.lineFrame.time.text)
	end)

	it("shows no time for a missing buff", function()
		on()
		stranger(wearing(HOUR / 2))
		macro()
		assert.are.equal("30m", world.lineFrame.time.text)
		world.units.nameplate1.auras = {}
		client.Fire("UNIT_AURA", "nameplate1", { isFullUpdate = true })
		macro()
		assert.are.equal("", world.lineFrame.time.text)
	end)

	it("shows the time in the corner of the macro's icon, and counts it down with no scan", function()
		on()
		stranger(wearing(HOUR / 2))
		macro()
		assert.are.equal("30m", barTime())
		local next, scans = ns.NextNeed, 0
		ns.NextNeed = function(...) scans = scans + 1 return next(...) end
		later(60)
		ns.NextNeed = next
		assert.are.equal(0, scans)
		assert.are.equal("29m", barTime())
	end)

	it("drops the corner time in a fight and with nobody to buff", function()
		on()
		stranger(wearing(HOUR / 2))
		macro()
		assert.are.equal("30m", barTime())
		client.Fire("PLAYER_REGEN_DISABLED")
		assert.are.equal("", barTime())
		client.Fire("PLAYER_REGEN_ENABLED")
		world.units.nameplate1 = nil
		macro()
		assert.are.equal("", barTime())
	end)

	it("moves the corner time at once with the macro, to a button not seen before too", function()
		on()
		stranger(wearing(HOUR / 2))
		macro()
		assert.are.equal("30m", barTime())
		local late = barButton(BAR.action)
		BAR.action = 9
		C_ActionBar.GetActionText = function(slot) return slot == late.action and "Buffulator" or "Other" end
		actionChanged(nil, BAR)
		actionChanged(nil, late)
		local shown = { barTime(), barTime(late) }
		BAR.action = 1
		C_ActionBar.GetActionText = function(slot) return slot == BAR.action and "Buffulator" or "Other" end
		assert.are.same({ "", "30m" }, shown)
	end)

	it("asks no bar button for its action as the time counts down", function()
		on()
		stranger(wearing(HOUR / 2))
		macro()
		local real, asked = C_ActionBar.GetActionText, 0
		C_ActionBar.GetActionText = function(...) asked = asked + 1 return real(...) end
		for _ = 1, 30 do later(1) end
		C_ActionBar.GetActionText = real
		assert.are.equal(0, asked)
	end)

	it("shows no time on the bar while the spell's rank has not loaded", function()
		on()
		world.subtext = {}
		stranger(wearing(HOUR / 2))
		macro()
		assert.are.equal("", barTime())
	end)

	it("shows no time beside another buff's icon while the macro window is open", function()
		on()
		stranger(wearing(HOUR / 2))
		macro()
		_G.MacroFrame = { IsShown = function() return true end, HookScript = function() end }
		world.units.nameplate1 = nil
		world.units.player.auras = { MARK_3, wearing(50, 1075, 600) }
		macro()
		local shown = { barTime(), world.lineFrame.time.text }
		_G.MacroFrame = nil
		assert.are.same({ "", "50s" }, shown)
	end)

	it("clears both times together once the buff has run out", function()
		on()
		party(wearing(3))
		macro()
		for _ = 1, 4 do later(1) end
		assert.are.same({ "", "" }, { barTime(), world.lineFrame.time.text })
	end)

	it("keeps the two times the same when the player changes between seconds", function()
		on()
		party(wearing(60))
		macro()
		later(0.4)
		party(wearing(40.5))
		world.units.party1.guid = "Player-1-0009"
		macro()
		for _ = 1, 5 do
			later(0.7)
			assert.are.equal(barTime(), world.lineFrame.time.text)
		end
	end)

	it("shows the time again after a fight", function()
		on()
		stranger(wearing(HOUR / 2))
		macro()
		client.Fire("PLAYER_REGEN_DISABLED")
		world.combat = true
		later(1)
		assert.are.equal("", barTime())
		world.combat = false
		client.Fire("PLAYER_REGEN_ENABLED")
		macro()
		assert.are.same({ "30m", "30m" }, { barTime(), world.lineFrame.time.text })
	end)

	it("offers you before your group at half", function()
		on()
		world.units.player.auras = { wearing(HOUR / 2), 1075 }
		party(wearing(HOUR / 2))
		assert.are.equal(HEAD .. "/cast [@player] Mark of the Wild(Rank 3)", macro())
	end)

	it("gives the line at once to a stranger who walks up with no buff", function()
		on()
		world.units.player.auras = { wearing(HOUR / 2), 1075 }
		assert.are.equal(HEAD .. "/cast [@player] Mark of the Wild(Rank 3)", macro())
		stranger(nil)
		assert.are.equal(PASSER, macro())
	end)

	it("tries a failed missing buff again before a top-off", function()
		on()
		stranger(nil)
		assert.are.equal(PASSER, macro())
		local button = _G.BuffulatorBuffNext
		button.scripts.OnClick(button, "LeftButton", false)
		later(1.5) -- nothing cast: held back
		world.units.player.auras = { wearing(HOUR / 2), 1075 }
		assert.are.equal(HEAD .. "/cast [@player] Mark of the Wild(Rank 3)", macro())
		later(6)
		assert.are.equal(PASSER, macro())
	end)

	it("does not offer a stranger who buffed you the same buff again after a top-off", function()
		on()
		stranger(wearing(3))
		world.offscreen = { ["Player-1-0003"] = { name = "Passer", class = "PRIEST", level = 40 } }
		ns.buffedBy["Player-1-0003"] = { name = "Passer", at = world.now, spellID = 1243 }
		macro()
		local button = _G.BuffulatorBuffNext
		button.scripts.OnClick(button, "LeftButton", false)
		client.Fire("UNIT_SPELLCAST_SENT", "player", "Passer", "cast-1", MARK_3)
		client.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", MARK_3)
		macro() -- the old one still reads
		world.units.nameplate1 = nil
		macro()
		later(5)
		assert.are.equal("none", macro())
	end)

	it("shows the time for a 2-minute rebuff and a weaker rank too", function()
		party(wearing(45))
		macro()
		assert.are.equal("expiring", ns.CurrentNeed().why)
		assert.are.equal("45s", world.lineFrame.time.text)
		assert.are.equal("45s", barTime())
		party(wearing(HOUR, MARK_2))
		macro()
		assert.are.equal("60m", world.lineFrame.time.text)
		assert.are.equal("60m", barTime())
	end)

	it("does not rewrite the corner time while the minute is the same", function()
		on()
		stranger(wearing(HOUR / 2))
		macro()
		local overlay = BAR.time
		local real, calls = overlay.SetText, 0
		overlay.SetText = function(...) calls = calls + 1 return real(...) end
		later(30)
		assert.are.equal(0, calls)
		later(30)
		assert.are.equal(1, calls)
		assert.are.equal("29m", overlay.text)
	end)

	it("keeps 30m a second after half", function()
		on()
		stranger(wearing(HOUR / 2))
		macro()
		assert.are.equal("30m", world.lineFrame.time.text)
		later(1)
		assert.are.equal("30m", world.lineFrame.time.text)
		assert.are.equal("30m", barTime())
	end)

	it("logs a top-off with its own why", function()
		on()
		stranger(wearing(HOUR / 2))
		local found = linesOf("next buff", macro)
		assert.are.equal(1, #found)
		assert.is_truthy(found[1]:find("why=topoff", 1, true), found[1])
		assert.is_truthy(found[1]:find("left_s=1800", 1, true), found[1])
	end)

	it("logs a press with the seconds left and the buff's full length", function()
		on()
		stranger(wearing(HOUR / 2))
		macro()
		local button = _G.BuffulatorBuffNext
		local found = linesOf("press", function() button.scripts.OnClick(button, "LeftButton", false) end)
		assert.are.equal(1, #found)
		assert.is_truthy(found[1]:find("why=topoff", 1, true), found[1])
		assert.is_truthy(found[1]:find("left_s=1800", 1, true), found[1])
		assert.is_truthy(found[1]:find("duration_s=3600", 1, true), found[1])
	end)
end)

describe("Time left", function()
	before_each(function()
		reset()
		world.units.player = { guid = "Player-1-0001", name = "Me", level = 40, auras = { MARK_3, 1075 } }
		start()
	end)

	it("formats the time the game's way, rounding up", function()
		assert.are.equal("89s", ns.LeftText(world.now + 89))
		assert.are.equal("2m", ns.LeftText(world.now + 90))
		assert.are.equal("30m", ns.LeftText(world.now + 1799))
		assert.are.equal("30m", ns.LeftText(world.now + 1800))
		assert.are.equal("", ns.LeftText(world.now))
	end)

	it("keeps the count against the name when no time is shown", function()
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Passer", level = 40, auras = {} }
		macro()
		assert.are.equal(world.lineFrame.name, world.lineFrame.count.point[2])
		assert.are.equal(4, world.lineFrame.count.point[4])
	end)

	it("puts the count after the time when a time is shown", function()
		ns.options.topOffBuffs = true
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Passer", level = 40,
			auras = { { MARK_3, expires = world.now + 1800, duration = 3600 } } }
		macro()
		assert.are.equal(world.lineFrame.time, world.lineFrame.count.point[2])
		assert.are.equal("30m", world.lineFrame.time.text)
	end)

	it("does not rewrite the line's time while the minute is the same", function()
		ns.options.topOffBuffs = true
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Passer", level = 40,
			auras = { { MARK_3, expires = world.now + 1800, duration = 3600 } } }
		macro()
		local time = world.lineFrame.time
		local real, calls = time.SetText, 0
		time.SetText = function(...) calls = calls + 1 return real(...) end
		later(30)
		assert.are.equal(0, calls)
		later(30)
		assert.are.equal(1, calls)
		assert.are.equal("29m", time.text)
	end)
end)

describe("PvP-flagged strangers", function()
	before_each(function()
		reset()
		start()
		world.units.nameplate1 = { guid = "Player-1-0005", name = "Flagged", level = 40, auras = {}, pvp = true }
	end)
	local BUFF_FLAGGED = HEAD .. "/cleartarget\n/targetexact Flagged\n/cast [help,nodead] Mark of the Wild(Rank 3)\n/cleartarget"

	-- Buffing is allowed by default, and the first time it would flag you a chat line says so once. The side is the
	-- one opposite yours, and the notice ends the line.
	local WARNING = "Danger! Flagged is a target for the Horde! Any aid makes you one too!"
	local function warnings()
		local n = 0
		for _, line in ipairs(client.chat) do
			if line:find(WARNING, 1, true) then n = n + 1 end
		end
		return n
	end

	it("buffs a flagged stranger by default and says so once before the press", function()
		assert.are.equal(BUFF_FLAGGED, macro())
		macro()
		assert.are.equal(1, warnings())
		assert.is_truthy(client.chat[#client.chat]:find(WARNING .. ".*%(Buffing flagged players will flag you for PvP%.%)"))
	end)

	it("passes over flagged strangers once the setting is turned off", function()
		ns.settings.buffFlagged:SetValue(false)
		assert.are.equal("none", macro())
	end)

	it("never warns a player who chose on the options page", function()
		ns.settings.buffFlagged:SetValue(false)
		ns.settings.buffFlagged:SetValue(true)
		assert.are.equal(BUFF_FLAGGED, macro())
		assert.are.equal(0, warnings())
	end)

	-- Defaults used up the warning, so every character of the account was flagged with none.
	it("still warns a player who pressed Defaults without choosing", function()
		for _, setting in pairs(ns.settings) do
			setting:SetValueToDefault()
		end
		macro()
		assert.are.equal(1, warnings())
	end)
end)

-- Nobody outside the group showed, with Friendly Player Nameplates off and nothing said why.
describe("Friendly nameplates line", function()
	local LINE = "Scanners clouded! Only your group and your target in focus!"
	local function told(text)
		local n = 0
		for _, line in ipairs(client.chat) do
			if line:find(text, 1, true) then n = n + 1 end
		end
		return n
	end
	before_each(reset)

	-- With Always Show Nameplates off, only your target had a plate out of combat, and the line never said so.
	for _, case in ipairs({
		{ always = true, friendly = false, times = 1 },
		{ always = false, friendly = true, times = 1 },
		{ always = true, friendly = true, times = 0 },
	}) do
		it("says the line " .. case.times .. " time(s) with Always Show " .. tostring(case.always)
			.. " and Friendly Player " .. tostring(case.friendly), function()
			world.cvars.nameplateShowAll = case.always
			world.cvars.nameplateShowFriendlyPlayers = case.friendly
			start()
			macro()
			macro()
			assert.are.equal(case.times, told(LINE))
			assert.are.equal(case.times, told(ns.voice.plates.notice))
		end)
	end
end)

describe("Thanks", function()
	before_each(function()
		reset()
		world.units.nameplate1 = { guid = "Player-1-0005", name = "Kindly", level = 20, auras = {} }
		start()
	end)

	it("thanks a player once when their buff lands, after the delay", function()
		aura(1, 1243, "Player-1-0005")
		later(1)
		assert.are.same({}, world.emotes)
		later(10)
		assert.are.same({ "THANK Kindly" }, world.emotes)
	end)

	for roll, wait in pairs({ [0] = 1.5, [1] = 2.5 }) do
		it("waits " .. wait .. " seconds on Quick at the random draw " .. roll, function()
			local random = math.random
			math.random = function(most) return most or roll end
			aura(1, 1243, "Player-1-0005")
			later(wait - 0.1)
			local early = #world.emotes
			later(0.2)
			math.random = random
			assert.are.same({ 0, 1 }, { early, #world.emotes })
		end)
	end

	-- A second buff from the same player restarted the wait, and the thanks went out after they had run past.
	for _, case in ipairs({
		{ second = "the same player", caster = "Player-1-0005", sent = { "THANK Kindly" } },
		{ second = "another player", caster = "Player-1-0006", sent = {} },
	}) do
		it("has sent " .. #case.sent .. " thanks by the first buff's wait when a second comes from " .. case.second, function()
			world.units.nameplate2 = { guid = "Player-1-0006", name = "Generous", level = 20, auras = {} }
			-- The shortest Quick wait each time: 1.5 seconds from the first buff, 2.5 when the second restarts it.
			local random = math.random
			math.random = function(most) return most or 0 end
			aura(1, 1243, "Player-1-0005")
			later(1)
			aura(2, 1244, case.caster)
			later(1)
			math.random = random
			assert.are.same(case.sent, world.emotes)
		end)
	end

	-- A player who buffed you came first for two minutes, and for most of it nothing on the line said why.
	it("marks a player who buffed you for as long as they come first", function()
		macro()
		assert.is_false(world.lineFrame.back.shown)
		aura(1, 1243, "Player-1-0005")
		macro()
		assert.is_true(world.lineFrame.back.shown)
		later(119)
		assert.is_true(world.lineFrame.back.shown)
		later(3)
		assert.is_false(world.lineFrame.back.shown)
	end)

	-- A warrior's shout ran out and landed again every few minutes, and each one was thanked.
	it("thanks a group member once until you leave the group", function()
		ns.options.thankInParty = true
		world.units.party1 = { guid = "Player-1-0005", name = "Kindly", level = 20, party = true, auras = {} }
		local function lands(instance)
			aura(instance, 1243, "Player-1-0005")
			later(1801)
			return #world.emotes
		end
		assert.are.equal(1, lands(1))
		client.Fire("PLAYER_DEAD")
		assert.are.equal(1, lands(2))
		client.Fire("GROUP_LEFT", 1, "Party-1")
		assert.are.equal(2, lands(3))
		-- They leave while you stay: a player outside your group again.
		world.units.party1 = nil
		assert.are.equal(3, lands(4))
	end)

	-- A group member thanked, then met again after you left, stayed thanked until their first buff ran out.
	it("thanks a former group member's next buff right after you leave", function()
		ns.options.thankInParty = true
		world.units.party1 = { guid = "Player-1-0005", name = "Kindly", level = 20, party = true, auras = {} }
		aura(1, 1243, "Player-1-0005")
		later(5)
		assert.are.equal(1, #world.emotes)
		client.Fire("GROUP_LEFT", 1, "Party-1")
		aura(2, 1459, "Player-1-0005")
		later(5)
		assert.are.equal(2, #world.emotes)
	end)

	-- A player who left the group was thanked as a stranger, then thanked again for the same buff when you left.
	it("thanks a stranger once per buff after they left your group and then you leave", function()
		ns.options.thankInParty = true
		world.units.party1 = { guid = "Player-1-0005", name = "Kindly", level = 20, party = true, auras = {} }
		aura(1, 1243, "Player-1-0005")
		later(1801)
		world.units.party1 = nil
		aura(2, 1459, "Player-1-0005")
		later(5)
		assert.are.equal(2, #world.emotes)
		client.Fire("GROUP_LEFT", 1, "Party-1")
		aura(3, 1459, "Player-1-0005")
		later(5)
		assert.are.equal(2, #world.emotes)
	end)

	-- A thanks waiting as you died marked its player thanked, so their next buff got none.
	it("thanks a player for their next buff when you die before the first thanks", function()
		aura(1, 1243, "Player-1-0005")
		client.Fire("PLAYER_DEAD")
		later(11)
		assert.are.same({}, world.emotes)
		aura(2, 1243, "Player-1-0005")
		later(11)
		assert.are.same({ "THANK Kindly" }, world.emotes)
	end)

	-- A thanks waiting out its delay still went out after joining a raid with raid thanks off.
	it("holds a waiting thanks when you join a raid", function()
		aura(1, 1243, "Player-1-0005")
		world.raid = true
		later(10)
		assert.are.same({}, world.emotes)
	end)

	-- A thanks went out while the player was away, or gave a stealthed druid away; it is dropped, not queued.
	it("drops a waiting thanks when you go away or stealth", function()
		aura(1, 1243, "Player-1-0005")
		world.afk = true
		later(11)
		world.afk = false
		later(11)
		assert.are.same({}, world.emotes)
		aura(2, 1244, "Player-1-0006")
		world.stealthed = true
		later(11)
		assert.are.same({}, world.emotes)
	end)

	-- A paladin's blessing landed in a fight on the Steam Deck and was never thanked: the game hides an update's fields then.
	describe("for a buff that lands in a fight", function()
		local SECRET, baseSecret = {}, nil
		before_each(function()
			baseSecret = issecretvalue
			issecretvalue = function(value) return value == SECRET or baseSecret(value) end
			world.secret = SECRET
		end)
		after_each(function() issecretvalue = baseSecret end)

		-- Kindly's blessing, put on you `ago` seconds back.
		local function blessing(ago, duration)
			duration = duration or 1800
			local aura = { 1243, expires = world.now - (ago or 0) + duration, duration = duration, caster = "Player-1-0005" }
			table.insert(world.units.player.auras, aura)
			return aura
		end
		local function hiddenUpdate()
			client.Fire("UNIT_AURA", "player", { isFullUpdate = SECRET, addedAuras = SECRET })
		end
		local function landsHidden()
			blessing()
			hiddenUpdate()
		end
		-- hiddenFirst: buffs already read hidden as the fight starts.
		local function fight(during, hiddenFirst)
			world.combat, world.aurasHidden = true, hiddenFirst == true
			client.Fire("PLAYER_REGEN_DISABLED")
			world.aurasHidden = true
			later(1)
			during()
			later(2)
			world.combat, world.aurasHidden = false, false
			client.Fire("PLAYER_REGEN_ENABLED")
			later(11)
		end

		it("thanks them once the fight ends", function()
			fight(function()
				landsHidden()
				assert.are.same({}, world.emotes)
			end)
			assert.are.same({ "THANK Kindly" }, world.emotes)
		end)

		-- The two minutes counted from the fight's end, so the arrow outlasted them by the fight's length.
		it("marks them for two minutes from when it landed", function()
			fight(landsHidden)
			macro()
			assert.is_true(world.lineFrame.back.shown)
			-- Past the off-screen limit first, whose own look would hide a late one.
			later(20)
			later(88)
			later(0)
			assert.is_false(world.lineFrame.back.shown)
		end)

		-- Each worn a second only, or the limit on a late thanks would hide it.
		it("thanks no buff worn before the fight", function()
			blessing(1)
			fight(function() end)
			assert.are.same({}, world.emotes)
		end)

		it("thanks them when buffs read hidden as the fight starts", function()
			fight(landsHidden, true)
			assert.are.same({ "THANK Kindly" }, world.emotes)
		end)

		-- Hidden buffs may read as none at all, which would take every buff worn for new.
		it("thanks nothing worn before a fight when hidden buffs read as none as it starts", function()
			blessing(1)
			world.secret = "none"
			fight(function() end, true)
			assert.are.same({}, world.emotes)
		end)

		-- An update may give every aura a new instance, so one worn before was taken as new.
		it("thanks nothing worn before the fight when an update in it gives buffs new instances", function()
			local worn = blessing(1)
			fight(function()
				local auras = world.units.player.auras
				auras[#auras] = { 1243, expires = worn.expires, duration = 1800, caster = "Player-1-0005" }
				hiddenUpdate()
			end)
			assert.are.same({}, world.emotes)
		end)

		-- A refresh moves a buff's end but keeps its instance; out of a fight it is never thanked either.
		it("thanks no buff worn before the fight and refreshed in it", function()
			local worn = blessing(600)
			fight(function()
				worn.expires = world.now + 1800
				hiddenUpdate()
			end)
			assert.are.same({}, world.emotes)
		end)

		-- With buffs readable again but their times still hidden, the catch-up waits for the next update.
		it("thanks them once their times read after the fight", function()
			world.combat = true
			client.Fire("PLAYER_REGEN_DISABLED")
			landsHidden()
			world.combat, world.timesHidden = false, SECRET
			client.Fire("PLAYER_REGEN_ENABLED")
			later(4)
			assert.are.same({}, world.emotes)
			world.timesHidden = nil
			client.Fire("UNIT_AURA", "player", { addedAuras = {} })
			later(11)
			assert.are.same({ "THANK Kindly" }, world.emotes)
		end)

		it("thanks them when they land after a full update in the fight", function()
			fight(function()
				world.aurasHidden = false
				client.Fire("UNIT_AURA", "player", { isFullUpdate = true })
				world.aurasHidden = true
				landsHidden()
			end)
			assert.are.same({ "THANK Kindly" }, world.emotes)
		end)

		it("thanks them after a second fight that starts before buffs read again", function()
			world.combat = true
			client.Fire("PLAYER_REGEN_DISABLED")
			world.aurasHidden = true
			later(1)
			landsHidden()
			world.combat = false
			client.Fire("PLAYER_REGEN_ENABLED")
			later(1)
			fight(function() end)
			assert.are.same({ "THANK Kindly" }, world.emotes)
		end)

		it("thanks them at the next update when buffs still read hidden as the fight ends", function()
			world.combat = true
			client.Fire("PLAYER_REGEN_DISABLED")
			world.aurasHidden = true
			later(1)
			landsHidden()
			world.combat = false
			client.Fire("PLAYER_REGEN_ENABLED")
			world.aurasHidden = false
			client.Fire("UNIT_AURA", "player", { addedAuras = {} })
			later(11)
			assert.are.same({ "THANK Kindly" }, world.emotes)
		end)

		it("thanks once a buff read as it landed in the fight", function()
			fight(function()
				local aura = blessing()
				world.aurasHidden = false
				client.Fire("UNIT_AURA", "player", { addedAuras = { { auraInstanceID = aura, spellId = 1243,
					isHelpful = true, duration = 1800, expirationTime = aura.expires } } })
				world.aurasHidden = true
				-- Past the longest Quick wait, so the thanks is out before the fight ends.
				later(2.6)
				assert.are.same({ "THANK Kindly" }, world.emotes)
			end)
			later(60)
			assert.are.same({ "THANK Kindly" }, world.emotes)
		end)

		-- Counted as thanked from the catch-up for the buff's whole length, their next buff went unthanked.
		it("thanks them again for a buff after the one caught up runs out", function()
			fight(function()
				blessing(0, 60)
				hiddenUpdate()
			end)
			table.remove(world.units.player.auras)
			later(48)
			aura(9, 1243, "Player-1-0005")
			later(11)
			assert.are.same({ "THANK Kindly", "THANK Kindly" }, world.emotes)
		end)

		-- A nod went out up to 25 seconds after its buff, once the fight was over.
		for _, case in ipairs({
			{ who = "a stranger", age = 5, sent = {} },
			{ who = "a group member", age = 5, sent = {}, party = true },
			{ who = "a group member", age = 4, sent = { "THANK Kindly" }, party = true },
		}) do
			it("thanks " .. case.who .. " " .. #case.sent .. " time(s) when the fight ends " .. case.age .. " seconds after their buff", function()
				if case.party then
					ns.options.thankInParty = true
					world.units.party1 = world.units.nameplate1
				end
				fight(function()
					landsHidden()
					later(case.age - 2)
				end)
				assert.are.same(case.sent, world.emotes)
			end)
		end

		it("lists your buffs in the log as the fight starts and ends", function()
			local said = {}
			local function fightLines(run)
				for _, line in ipairs(lines(run)) do
					if line.event == "fight start" or line.event == "fight end" then said[#said + 1] = line.text end
				end
			end
			fightLines(function()
				client.Fire("PLAYER_REGEN_DISABLED")
				blessing()
				client.Fire("PLAYER_REGEN_ENABLED")
			end)
			assert.are.same({ "fight start buffs=" .. MARK_3 .. ",1075", "fight end buffs=" .. MARK_3 .. ",1075,1243" }, said)
		end)
	end)

	it("still thanks in combat", function()
		aura(1, 1243, "Player-1-0005")
		world.combat = true
		later(11)
		assert.are.same({ "THANK Kindly" }, world.emotes)
	end)

	-- Thanked by first name alone, which another player nearby may share.
	it("thanks a player by their full name", function()
		world.units.nameplate1.surname = "Heart"
		aura(1, 1243, "Player-1-0005")
		later(11)
		assert.are.same({ "THANK Kindly Heart" }, world.emotes)
	end)

	-- With only /praise checked, a thanks to two players sent nothing: the player's own pick goes out at one or at several.
	for _, case in ipairs({
		{ what = "one player", checked = { "PRAISE" }, players = 1, sent = { "PRAISE Kindly" } },
		{ what = "two players", checked = { "PRAISE" }, players = 2, sent = { "PRAISE none" } },
	}) do
		it("thanks " .. case.what .. " with /praise checked as " .. case.sent[1],
			function()
				ns.options.emoteTHANK = false
				for _, token in ipairs(case.checked) do ns.options["emote" .. token] = true end
				aura(1, 1243, "Player-1-0005")
				if case.players == 2 then
					world.units.nameplate2 = { guid = "Player-1-0006", name = "Generous", level = 20, auras = {} }
					aura(2, 1244, "Player-1-0006")
				end
				later(11)
				assert.are.same(case.sent, world.emotes)
			end)
	end

	-- PerformEmote returned false for a nod that went out, so a second buff from the same player was nodded at again.
	it("thanks a player once for two buffs even when the game reports the emote refused", function()
		world.emoteRefusedButSent = true
		aura(1, 1243, "Player-1-0005")
		later(11)
		aura(2, 1244, "Player-1-0005")
		later(11)
		assert.are.same({ "THANK Kindly" }, world.emotes)
	end)
end)

-- Each found by a whole-addon review (2026-12-20).
describe("Review findings", function()
	-- A stranger who buffed you, seen only by mouseover, was offered Mark they wore once they left view.
	it("offers no buff a hovered player was seen wearing after they leave view", function()
		reset()
		start()
		world.offscreen = { ["Player-1-0007"] = { class = "MAGE", name = "Agon", surname = "Eilli", level = 38 } }
		world.units.mouseover = { guid = "Player-1-0007", name = "Agon Eilli", level = 38, class = "MAGE",
			auras = { MARK_3 } }
		aura(1, 1461, "Player-1-0007")
		assert.are.equal("none", macro())
		world.units.mouseover = nil
		client.Fire("UPDATE_MOUSEOVER_UNIT")
		assert.are.equal("none", macro())
	end)

	-- Two buffs from one player read after a fight kept the older one's time.
	it("keeps the latest buff time from a player whose buffs are read after a fight", function()
		local SECRET = {}
		local baseSecret = issecretvalue
		issecretvalue = function(value) return value == SECRET or baseSecret(value) end
		reset()
		world.units.nameplate1 = { guid = "Player-1-0005", name = "Kindly", level = 20, auras = {} }
		start()
		world.secret = SECRET
		world.combat, world.aurasHidden = true, false
		client.Fire("PLAYER_REGEN_DISABLED")
		world.aurasHidden = true
		later(1)
		local older = { 1243, expires = world.now + 1800, duration = 1800, caster = "Player-1-0005" }
		later(5)
		local newer = { 1244, expires = world.now + 1800, duration = 1800, caster = "Player-1-0005" }
		table.insert(world.units.player.auras, newer)
		table.insert(world.units.player.auras, older)
		client.Fire("UNIT_AURA", "player", { isFullUpdate = SECRET, addedAuras = SECRET })
		later(5)
		world.combat, world.aurasHidden = false, false
		client.Fire("PLAYER_REGEN_ENABLED")
		issecretvalue = baseSecret
		assert.are.equal(newer.expires - 1800, ns.buffedBy["Player-1-0005"].at)
	end)

	-- A stranger who turned PvP on stayed offered with Buff PvP-Flagged Players off.
	it("stops offering a stranger who turns PvP on, with flagged players off", function()
		reset()
		start()
		ns.settings.buffFlagged:SetValue(false)
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Bare", level = 40, auras = {} }
		assert.is_truthy(macro():find("Bare", 1, true))
		world.units.nameplate1.pvp = true
		client.Fire("UNIT_FACTION", "nameplate1")
		later(1)
		assert.are.equal("none", _G.BuffulatorBuffNext:GetAttribute("macrotext") or "none")
	end)

	-- The line named a player while the rank text had not loaded and the button had no cast.
	it("names nobody on the line while the button has no cast", function()
		reset()
		world.subtext = {}
		start()
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Bare", level = 40, auras = {} }
		assert.are.equal("none", macro())
		assert.is_false(world.lineFrame ~= nil and world.lineFrame.shown == true
			and world.lineFrame.name.text == "Bare")
	end)

	-- In a crowd each aura of a player started a scan of everyone.
	for _, case in ipairs({
		{ what = "none for a buff that is not yours to give", info = { addedAuras = { { spellId = 774, auraInstanceID = 5 } } }, scans = 0 },
		{ what = "one for a buff of yours", info = { addedAuras = { { spellId = MARK, auraInstanceID = 5 } } }, scans = 1 },
		{ what = "one for a full update", info = { isFullUpdate = true }, scans = 1 },
	}) do
		it("runs scans for a player's aura: " .. case.what, function()
			reset()
			start()
			world.units.nameplate1 = { guid = "Player-1-0003", name = "Bare", level = 40, auras = {} }
			macro()
			local next, scans = ns.NextNeed, 0
			ns.NextNeed = function(...) scans = scans + 1 return next(...) end
			client.Fire("UNIT_AURA", "nameplate1", case.info)
			later(0)
			assert.are.equal(case.scans, scans)
		end)
	end

	-- An aura update that names no buff of yours started no scan, so a death or a return went unseen.
	it("offers a group member with no buffs as they come back to life", function()
		reset()
		start()
		world.units.party1 = { guid = "Player-1-0002", name = "Friend", level = 40, auras = {}, party = true, dead = true }
		client.Fire("GROUP_ROSTER_UPDATE")
		assert.are.equal("none", macro())
		world.units.party1.dead = false
		client.Fire("UNIT_AURA", "party1", { removedAuraInstanceIDs = { 99 } })
		later(0)
		assert.is_truthy((_G.BuffulatorBuffNext:GetAttribute("macrotext") or ""):find("@party1", 1, true))
	end)

	it("drops the player on the line who dies wearing no buff of yours", function()
		reset()
		start()
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Bare", level = 40, auras = {} }
		assert.is_truthy(macro():find("Bare", 1, true))
		world.units.nameplate1.dead = true
		client.Fire("UNIT_AURA", "nameplate1", { removedAuraInstanceIDs = { 99 } })
		later(0)
		assert.is_nil(_G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	-- A group member's nameplate is never read, so each of its auras started a scan.
	it("runs no scan for an aura on a group member's nameplate, and reads that plate afresh once it is used", function()
		reset()
		start()
		local friend = { guid = "Player-1-0002", name = "Friend", level = 40, auras = {} }
		world.units.nameplate1 = friend
		macro()
		world.units.target = friend
		client.Fire("PLAYER_TARGET_CHANGED")
		later(0)
		local next, scans = ns.NextNeed, 0
		ns.NextNeed = function(...) scans = scans + 1 return next(...) end
		friend.auras = { MARK_3 }
		client.Fire("UNIT_AURA", "nameplate1", { addedAuras = { { spellId = MARK_3, auraInstanceID = 5 } } })
		later(0)
		assert.are.equal(0, scans)
		world.units.target = nil
		client.Fire("PLAYER_TARGET_CHANGED")
		later(0)
		assert.is_nil(_G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	-- Each of these names a player the scan reads under another token, and started a scan at every aura.
	for _, case in ipairs({ { second = "mouseover", first = "nameplate1" }, { second = "party1", first = "raid1", raid = true } }) do
		it("runs no scan for an aura on " .. case.second .. " while " .. case.first .. " is the one read", function()
			reset()
			start()
			local friend = { guid = "Player-1-0002", name = "Friend", level = 40, auras = {}, party = case.raid }
			world.raid = case.raid == true
			world.units[case.first], world.units[case.second] = friend, friend
			macro()
			local next, scans = ns.NextNeed, 0
			ns.NextNeed = function(...) scans = scans + 1 return next(...) end
			local info = { addedAuras = { { spellId = MARK, auraInstanceID = 5 } } }
			client.Fire("UNIT_AURA", case.second, info)
			later(0)
			assert.are.equal(0, scans)
			client.Fire("UNIT_AURA", case.first, info)
			later(0)
			assert.are.equal(1, scans)
		end)
	end

	-- Kept from the last scan, a death or a return stayed unseen as the cursor crossed the player.
	for _, dead in ipairs({ true, false }) do
		it("looks again at a hovered group member who " .. (dead and "died" or "came back") .. " since the last scan", function()
			reset()
			start()
			local friend = { guid = "Player-1-0002", name = "Friend", level = 40, auras = {}, party = true, dead = not dead }
			world.units.party1 = friend
			client.Fire("GROUP_ROSTER_UPDATE")
			macro()
			friend.dead = dead
			world.units.mouseover = friend
			client.Fire("UPDATE_MOUSEOVER_UNIT")
			later(0)
			local text = _G.BuffulatorBuffNext:GetAttribute("macrotext") or ""
			assert.are.equal(not dead, text:find("@party1", 1, true) ~= nil)
		end)
	end

	-- A class that loaded late started no scan, so a druid stayed offered Mark.
	it("reads a player again as their class loads", function()
		reset()
		start()
		local friend = { guid = "Player-1-0002", name = "Friend", level = 40, auras = {}, party = true, class = "DRUID" }
		world.units.party1 = friend
		local baseClass = UnitClass
		UnitClass = function(unit) if world.units[unit] == friend and not friend.loaded then return nil end return baseClass(unit) end
		local before = macro()
		friend.loaded = true
		client.Fire("UNIT_NAME_UPDATE", "party1")
		later(0)
		UnitClass = baseClass
		assert.is_truthy(before:find("@party1", 1, true))
		assert.is_nil(_G.BuffulatorBuffNext:GetAttribute("macrotext"))
	end)

	-- Read as no friend for a moment, a group member stayed off the line once you could buff them again.
	it("offers a group member again as their flags say you can buff them again", function()
		reset()
		start()
		world.units.party1 = { guid = "Player-1-0002", name = "Friend", level = 40, auras = {}, party = true }
		local baseAssist, able = UnitCanAssist, true
		UnitCanAssist = function(from, unit)
			if unit == "party1" then return able end
			return baseAssist(from, unit)
		end
		macro()
		able = false
		client.Fire("UNIT_FLAGS", "party1")
		later(0)
		local between = _G.BuffulatorBuffNext:GetAttribute("macrotext")
		able = true
		client.Fire("UNIT_FLAGS", "party1")
		later(0)
		UnitCanAssist = baseAssist
		assert.is_nil(between)
		assert.is_truthy((_G.BuffulatorBuffNext:GetAttribute("macrotext") or ""):find("@party1", 1, true))
	end)

	-- The token of a member who left kept its last answer, so each change of your flags started a scan.
	it("runs no scan for your flags after a group member left", function()
		reset()
		start()
		world.units.party1 = { guid = "Player-1-0002", name = "Friend", level = 40, auras = {}, party = true }
		macro()
		world.units.party1 = nil
		client.Fire("GROUP_ROSTER_UPDATE")
		later(0)
		local next, scans = ns.NextNeed, 0
		ns.NextNeed = function(...) scans = scans + 1 return next(...) end
		client.Fire("UNIT_FLAGS", "player")
		later(0)
		assert.are.equal(0, scans)
	end)

	-- Kept as first read, whom you can buff stood through a change of your flags or theirs.
	for _, case in ipairs({
		{ event = "UNIT_FLAGS", unit = "player" }, { event = "UNIT_FLAGS", unit = "nameplate1" },
		{ event = "UNIT_FACTION", unit = "player" },
	}) do
		for _, can in ipairs({ true, false }) do
			it(("%s a player as %s on %s says you %s buff them"):format(can and "offers" or "drops", case.event, case.unit,
				can and "can" or "cannot"), function()
				reset()
				start()
				local them = { guid = "Player-1-0003", name = "Bare", level = 40, auras = {} }
				world.units.nameplate1 = them
				local baseAssist, able = UnitCanAssist, not can
				UnitCanAssist = function(from, unit)
					if world.units[unit] == them then return able end
					return baseAssist(from, unit)
				end
				macro()
				able = can
				client.Fire(case.event, case.unit)
				later(0)
				UnitCanAssist = baseAssist
				local text = _G.BuffulatorBuffNext:GetAttribute("macrotext") or ""
				assert.are.equal(can, text:find("Bare", 1, true) ~= nil)
			end)
		end
	end

	-- Hovered after the scan, the player's mouseover auras started a scan each.
	it("runs no scan for a mouseover aura of a player hovered since the last scan", function()
		reset()
		start()
		local friend = { guid = "Player-1-0002", name = "Friend", level = 40, auras = {} }
		world.units.nameplate1 = friend
		macro()
		world.units.mouseover = friend
		client.Fire("UPDATE_MOUSEOVER_UNIT")
		local next, scans = ns.NextNeed, 0
		ns.NextNeed = function(...) scans = scans + 1 return next(...) end
		client.Fire("UNIT_AURA", "mouseover", { addedAuras = { { spellId = MARK, auraInstanceID = 5 } } })
		later(0)
		assert.are.equal(0, scans)
	end)

	-- A plate addons may not touch has its own events, and its token kept the answer of the last plate.
	it("reads a plate that comes as a forbidden one", function()
		reset()
		start()
		macro()
		world.units.nameplate1 = { guid = "Player-1-0003", name = "Bare", level = 40, auras = {} }
		client.Fire("FORBIDDEN_NAME_PLATE_UNIT_ADDED", "nameplate1")
		later(0)
		assert.is_truthy((_G.BuffulatorBuffNext:GetAttribute("macrotext") or ""):find("Bare", 1, true))
	end)

	-- Their buff is none of yours to give, so its aura update alone starts no scan.
	it("looks at once for a player who buffs you from off screen", function()
		reset()
		start()
		macro()
		world.offscreen = { ["Player-1-0007"] = { class = "MAGE", name = "Agon", surname = "Eilli", level = 38 } }
		aura(1, 774, "Player-1-0007")
		later(0)
		assert.is_truthy((_G.BuffulatorBuffNext:GetAttribute("macrotext") or ""):find("Agon Eilli", 1, true))
	end)

	-- Kept as first read, a player whose name had not loaded could never be targeted.
	it("reads a player again whose name had not loaded", function()
		reset()
		start()
		world.units.nameplate1 = { guid = "Player-1-0003", name = UNKNOWNOBJECT, level = 40, auras = {} }
		macro()
		world.units.nameplate1.name = "Bare"
		ns.RequestRefresh()
		later(0)
		assert.is_truthy(_G.BuffulatorBuffNext:GetAttribute("macrotext"):find("/targetexact Bare\n", 1, true))
	end)
end)
