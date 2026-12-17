local addonName, ns = ...
local L = ns.L

-- One table drives the chat help and the Commands rows.
ns.commands = {
	{ action = "macro", label = L["%s Macro"]:format(addonName), button = L["Make"], description = L["Make the %s macro"]:format(addonName), run = function() ns.MakeMacro() end },
}

-- Filled into saved data at load (Core.lua): a choice's slider leaves the saved value unset until changed.
-- Thanks start on with /thank alone: the thanks most players would send (docs/design.md, "Emotes").
local DEFAULTS = { showNeed = true, buffFlagged = true, thank = true, emoteTHANK = true, thankDelay = "quick", thankInParty = false,
	thankInRaid = false, buffNoMana = true, primaryBlessing = "class" }
ns.DEFAULTS = DEFAULTS

-- About how long a player takes to notice a buff and type a thanks, quick or unhurried (docs/design.md, "Thanks").
local DELAY_CHOICES = {
	{ value = "quick", label = L["Quick"], description = L["About two seconds after the buff lands, a little different each time."] },
	{ value = "relaxed", label = L["Relaxed"], description = L["About three seconds after the buff lands, a little different each time."] },
}

-- One checkbox per emote of a group, labeled with the game's own slash command in the player's language.
local function EmoteRows(group)
	local rows = {}
	for _, emote in ipairs(ns.EMOTES) do
		if emote.group == group then
			local key = "emote" .. emote.token
			rows[#rows + 1] = { kind = "checkbox", key = key, label = _G["EMOTE" .. emote.number .. "_CMD1"],
				default = DEFAULTS[key] or false, under = "thank",
				tooltip = L["Adds this emote to the ones a thanks picks from at random."] }
		end
	end
	return rows
end

local function ThanksRows()
	return {
		{ kind = "checkbox", key = "thank", label = L["Thank Players Who Buff You"], default = DEFAULTS.thank,
			tooltip = L["Sends a thanks emote when another player's buff lands on you."] },
		{ kind = "checkbox", key = "thankInParty", label = L["Thank in a Party"], default = DEFAULTS.thankInParty,
			under = "thank", tooltip = L["Thanks players who buff you when you are in a party."] },
		{ kind = "checkbox", key = "thankInRaid", label = L["Thank in a Raid"], default = DEFAULTS.thankInRaid,
			under = "thank", tooltip = L["Thanks players who buff you when you are in a raid."] },
		{ kind = "choice", key = "thankDelay", label = L["Thank Delay"], default = DEFAULTS.thankDelay, under = "thank",
			tooltip = L["Adjusts how long you wait before sending the emote."], values = DELAY_CHOICES },
	}
end

-- An option that changes who is offered a buff; ns.RequestRefresh is looked up when it runs, as Buffs.lua sets it.
local function Refresh()
	ns.RequestRefresh()
end

-- A paladin's blessings are one to a player, so they share one switch, with the one given first below it.
local function BlessingRows(rows)
	local values = { { value = "class", label = L["Best for Class"],
		description = L["Gives each player the blessing that suits their class."] } }
	for _, buff in ipairs(ns.BUFFS) do
		local name = buff.blessing and C_Spell.GetSpellName(ns.RANKS[buff.key][1])
		if name then
			values[#values + 1] = { value = buff.key, label = name,
				description = L["Gives %s first to players it suits."]:format(name) }
		end
	end
	rows[#rows + 1] = { kind = "checkbox", key = "buffBLESSINGS", label = L["Blessings"], default = true,
		tooltip = L["Offers one of your blessings to each player."], onChange = Refresh }
	rows[#rows + 1] = { kind = "choice", key = "primaryBlessing", label = L["Primary Blessing"],
		default = DEFAULTS.primaryBlessing, values = values, under = "buffBLESSINGS",
		tooltip = L["Controls which blessing you give first. Players it does not suit get the next best for their class."],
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
				tooltip = buff.shield and L["Offers this buff to you and your group's tanks."]
					or L["Offers this buff to players who need it."], onChange = Refresh }
			if buff.castersFirst then
				-- The stat, not the buff's name: a child repeats its parent's noun, in five words at most.
				local stat = buff.key == "ARCANE_INTELLECT" and SPELL_STAT4_NAME or SPELL_STAT5_NAME
				rows[#rows + 1] = { kind = "checkbox", key = "buffNoMana", label = L["%s for Warriors and Rogues"]:format(stat),
					default = DEFAULTS.buffNoMana, under = "buff" .. buff.key,
					tooltip = L["Offers this buff to warriors and rogues, after players with mana."],
					onChange = Refresh }
			end
		end
	end
	return rows
end

-- The section: what shows, who is buffed, then a switch for each buff.
local function BuffSectionRows()
	local rows = {
		{ kind = "checkbox", key = "showNeed", label = L["Show Who Needs a Buff"], default = DEFAULTS.showNeed,
			tooltip = L["Shows the next player to buff under your portrait. An arrow means they buffed you, and a number is how many more wait."],
			onChange = Refresh },
		{ kind = "checkbox", key = "buffFlagged", label = L["Buff PvP-Flagged Players"], default = DEFAULTS.buffFlagged,
			tooltip = L["Buffs players outside your group whose PvP is on. Buffing them turns your PvP on too."],
			onChange = function() ns.FlaggedChanged() end },
	}
	for _, row in ipairs(BuffRows()) do
		rows[#rows + 1] = row
	end
	return rows
end

-- Any change here is the player's answer, so the first-time chat line is never said (Buffs.lua).
function ns.FlaggedChanged()
	ns.account.pvpAsked = true
	ns.RequestRefresh()
end

-- Each option on the page is listed for the log's state line (Troubleshooting.lua), and each change goes to the working
-- log, after the row's own change handler.
ns.optionKeys = {}
local function Logged(rows)
	for _, row in ipairs(rows) do
		local own, key = row.onChange, row.key
		if key then
			ns.optionKeys[#ns.optionKeys + 1] = key
			row.onChange = function(value)
				if own then
					own(value)
				end
				ns.toolkit:Trace(ns.module, "setting changed", "name", key, "value", value)
			end
		end
	end
	return rows
end

-- Called once the saved data has loaded.
function ns.InitSettings()
	local toolkit = ns.toolkit
	local module = toolkit:RegisterModule(addonName)
	-- The PvP line's flag is also set by the checkbox, so it is listed for the working build's reset before any line is said.
	toolkit:RememberOnce(ns.module, ns.account, "pvpAsked")
	toolkit:RememberOnce(ns.module, ns.account, "plateSettingsTold")
	toolkit:RememberOnce(ns.module, ns.account, "macroFullTold")
	ns.settings = toolkit:BuildOptions(module, ns.db, {
		{ heading = L["Buffs"], place = "features", rows = Logged(BuffSectionRows()) },
		-- The switch, then its children, then its choice (kit docs/options.md, "Order and grouping").
		{ heading = L["Thanks"], place = "features", rows = Logged(ThanksRows()) },
		{ heading = L["Thankful"], place = "features", rows = Logged(EmoteRows("thankful")) },
		{ heading = L["Respectful"], place = "features", rows = Logged(EmoteRows("respectful")) },
		{ heading = L["Friendly"], place = "features", rows = Logged(EmoteRows("friendly")) },
		{ heading = L["Playful"], place = "features", rows = Logged(EmoteRows("playful")) },
		{ heading = SETTINGS_KEYBINDINGS_LABEL, place = "blizzard", rows = {
			{ kind = "keybinding", binding = ns.BINDING },
		} },
	})
	toolkit:RegisterCommands(module, ns.commands)
	toolkit:FinishModule(module)
end
