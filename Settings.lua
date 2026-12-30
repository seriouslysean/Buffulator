local addonName, ns = ...
local L = ns.L

-- One table drives the chat help and the Commands rows.
ns.commands = {
	{ action = "macro", label = L["%s Macro"]:format(addonName), button = L["Create"], description = L["Create the %s macro in General Macros"]:format(addonName), run = function() ns.MakeMacro() end },
}

-- Filled into saved data at load (Core.lua): a choice's slider leaves the saved value unset until changed.
-- Thanks start on with /thank alone: the thanks most players would send (docs/design.md, "Emotes").
local DEFAULTS = { showNeed = true, buffFlagged = true, topOffBuffs = false, topOffPercent = 50, thank = true, emoteTHANK = true, thankDelay = "quick",
	thankInParty = false, thankInRaid = false, primaryBlessing = "class" }
ns.DEFAULTS = DEFAULTS

-- How much of a long buff's time is left when it is offered again: the long ones here all last an hour.
local PERCENTS = {}
for percent = 10, 90, 10 do PERCENTS[#PERCENTS + 1] = { value = percent, label = PERCENTAGE_STRING:format(percent) } end

-- About how long a player takes to notice a buff and type a thanks, quick or unhurried (docs/design.md, "Thanks").
local DELAY_CHOICES = {
	{ value = "quick", label = L["Quick"], description = L["Send the emote about two seconds after the buff."] },
	{ value = "relaxed", label = L["Relaxed"], description = L["Send the emote about three seconds after the buff."] },
}

-- What the game prints for the emote at one player and at nobody. The shipped lines are English, so another language shows
-- none.
local function EmoteLines(token)
	local text = GetLocale() == "enUS" and ns.EMOTE_TEXT[token]
	return text and {
		{ label = TARGET, description = text.target:format("<" .. TARGET .. ">") },
		{ label = RADIAL_LABEL_NO_TARGET, description = text.alone },
	} or nil
end

-- One checkbox per emote of a group, labeled with the game's own slash command in the player's language.
local function EmoteRows(group)
	local rows = {}
	for _, emote in ipairs(ns.EMOTES) do
		if emote.group == group then
			local key = "emote" .. emote.token
			rows[#rows + 1] = { kind = "checkbox", key = key, label = _G["EMOTE" .. emote.number .. "_CMD1"],
				default = DEFAULTS[key] or false, under = "thank",
				tooltip = L["Add this emote to the ones chosen at random for a thanks."], lines = EmoteLines(emote.token) }
		end
	end
	return rows
end

local function ThanksRows()
	return {
		{ kind = "checkbox", key = "thank", label = L["Thank Players Who Buff You"], default = DEFAULTS.thank,
			tooltip = L["Automatically send a thanks emote when another player buffs you."] },
		{ kind = "checkbox", key = "thankInParty", label = L["Thank in a Party"], default = DEFAULTS.thankInParty,
			under = "thank", tooltip = L["Also send a thanks emote while in a party."] },
		{ kind = "checkbox", key = "thankInRaid", label = L["Thank in a Raid"], default = DEFAULTS.thankInRaid,
			under = "thank", tooltip = L["Also send a thanks emote while in a raid."] },
		{ kind = "choice", key = "thankDelay", label = L["Thank Delay"], default = DEFAULTS.thankDelay, under = "thank",
			tooltip = L["Adjusts the delay before the emote is sent."], values = DELAY_CHOICES },
	}
end

-- An option that changes who is offered a buff; ns.RequestRefresh is looked up when it runs, as Buffs.lua sets it.
local function Refresh()
	ns.RequestRefresh()
end

-- A paladin's blessings are one to a player, so they share one switch, with the one given first below it.
local function BlessingRows(rows)
	local values = { { value = "class", label = L["Best for Class"],
		description = L["Cast the best blessing for each player's class."] } }
	for _, buff in ipairs(ns.BUFFS) do
		local name = buff.blessing and C_Spell.GetSpellName(ns.RANKS[buff.key][1])
		if name then
			values[#values + 1] = { value = buff.key, label = name,
				description = L["Cast %s first on players who can use it."]:format(name) }
		end
	end
	rows[#rows + 1] = { kind = "checkbox", key = "buffBLESSINGS", label = L["Blessings"], default = true,
		tooltip = L["Offer each player one of your blessings."], onChange = Refresh }
	rows[#rows + 1] = { kind = "choice", key = "primaryBlessing", label = L["Primary Blessing"],
		default = DEFAULTS.primaryBlessing, values = values, under = "buffBLESSINGS",
		tooltip = L["Controls which blessing you cast first. Players who can't use it get the next best for their class."],
		onChange = Refresh }
end

-- One checkbox per buff your class casts, all on: each buff goes to anyone missing it, a damage shield to you and your
-- group's tanks (Buffs.lua). Built at load, once the class is known.
local function BuffRows()
	local rows = {}
	local class = select(2, UnitClass("player"))
	if class == "PALADIN" then
		BlessingRows(rows)
		return rows
	end
	for _, buff in ipairs(ns.BUFFS) do
		local name = buff.class == class and C_Spell.GetSpellName(ns.RANKS[buff.key][1])
		if name then
			rows[#rows + 1] = { kind = "checkbox", key = "buff" .. buff.key, label = name, default = true,
				tooltip = buff.shield and L["Offer this buff to yourself and your group's tanks."]
					or L["Offer this buff to players who need it."], onChange = Refresh }
			if buff.castersFirst then
				-- The stat, not the buff's name: a child repeats its parent's noun, in five words at most.
				local stat = buff.key == "ARCANE_INTELLECT" and SPELL_STAT4_NAME or SPELL_STAT5_NAME
				rows[#rows + 1] = { kind = "checkbox", key = "buffNoMana" .. buff.key, label = L["%s for Warriors and Rogues"]:format(stat),
					default = true, under = "buff" .. buff.key,
					tooltip = L["Offer this buff to Warriors and Rogues, after players with mana."],
					onChange = Refresh }
			end
		end
	end
	return rows
end

-- The section: Buff Next's key, what shows, who is buffed, then a switch for each buff.
local function BuffSectionRows()
	local rows = {
		{ kind = "keybinding", binding = ns.BINDING },
		{ kind = "checkbox", key = "showNeed", label = L["Show Who Needs a Buff"], default = DEFAULTS.showNeed,
			tooltip = L["Display the next player to buff under your portrait."],
			note = L["An arrow indicates they buffed you, and a number shows how many more are waiting."],
			onChange = Refresh },
		{ kind = "checkbox", key = "buffFlagged", label = L["Buff PvP-Flagged Players"], default = DEFAULTS.buffFlagged,
			tooltip = L["Buff players outside your group who are flagged for PvP. Buffing them will flag you for PvP."],
			onChange = function(on) ns.FlaggedChanged(on) end },
		{ kind = "checkbox", key = "topOffBuffs", label = L["Top Off Buffs"], default = DEFAULTS.topOffBuffs,
			tooltip = L["Offer long buffs again before they run out, after everyone who needs one."],
			onChange = Refresh },
		{ kind = "choice", key = "topOffPercent", under = "topOffBuffs", label = L["Time Left"], values = PERCENTS,
			default = DEFAULTS.topOffPercent, tooltip = L["Offer a long buff again when this percent of its time is left."],
			onChange = Refresh },
	}
	for _, row in ipairs(BuffRows()) do
		rows[#rows + 1] = row
	end
	return rows
end

-- Turning it off is the player's answer, so the first-time chat line is never said (Buffs.lua). It starts on, and the page's
-- Defaults calls this with on for a player who never touched it (Blizzard_Setting.lua, ApplyValue).
function ns.FlaggedChanged(on)
	if not on then
		ns.account.pvpAsked = true
	end
	ns.RequestRefresh()
end

-- Each option on the page is listed for the log's state line (ns.module.state).
ns.optionKeys = {}
local function Listed(rows)
	for _, row in ipairs(rows) do
		if row.key then
			ns.optionKeys[#ns.optionKeys + 1] = row.key
		end
	end
	return rows
end

-- Blizzard's settings that decide who the scan can see or how the line looks; the toolkit's state line gives them with every
-- option on the page, in its order. Nothing else in the saved data is an option.
ns.module.stateCVars = { "nameplateShowAll", "nameplateShowFriendlyPlayers", "nameplateShowOnlyNameForFriendlyPlayerUnits",
	"nameplateUseClassColorForFriendlyPlayerUnitNames", "nameplateMaxDistance", "UnitNameFriendlyPlayerName" }
-- A saved option's name as a log key: showNeed is show_need, emoteBOW is emote_bow.
local function LogKey(name)
	return (name:gsub("(%l)(%u)", "%1_%2"):lower())
end
function ns.module.state()
	local fields = {}
	for _, name in ipairs(ns.optionKeys) do
		fields[#fields + 1] = LogKey(name)
		fields[#fields + 1] = tostring(ns.options[name])
	end
	return unpack(fields)
end

-- Called once the saved data has loaded.
function ns.InitSettings()
	local toolkit = ns.toolkit
	local module = toolkit:RegisterModule(addonName)
	-- The PvP line's flag is also set by the checkbox, so it is listed for the test build's reset before any line is said.
	toolkit:RememberOnce(ns.module, ns.account, "pvpAsked")
	toolkit:RememberOnce(ns.module, ns.account, "plateSettingsTold")
	toolkit:RememberOnce(ns.module, ns.account, "macroFullTold")
	ns.settings = toolkit:BuildOptions(module, ns.options, {
		{ heading = L["Buffs"], place = "features", rows = Listed(BuffSectionRows()) },
		-- The switch, then its children, then its choice (toolkit docs/options.md, "Order and grouping").
		{ heading = L["Thanks"], place = "features", rows = Listed(ThanksRows()) },
		{ heading = L["Thankful"], place = "features", rows = Listed(EmoteRows("thankful")) },
		{ heading = L["Respectful"], place = "features", rows = Listed(EmoteRows("respectful")) },
		{ heading = L["Friendly"], place = "features", rows = Listed(EmoteRows("friendly")) },
		{ heading = L["Playful"], place = "features", rows = Listed(EmoteRows("playful")) },
	})
	toolkit:RegisterCommands(module, ns.commands)
	toolkit:FinishModule(module)
end
