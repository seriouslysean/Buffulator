local addonName, ns = ...
local L = ns.L

-- One table drives the chat help and the Commands rows.
ns.commands = {
	{ action = "", description = L["Open the options"], run = function() ns.toolkit:OpenOptions(ns.module) end },
	{ action = "macro", description = L["Make the Buff Next macro"], run = function() ns.MakeMacro() end },
}

-- Filled into saved data at load (Core.lua): a choice's slider leaves the saved value unset until changed.
-- Thanks start off: it speaks for the player, so they turn it on.
local DEFAULTS = { showNeed = true, thank = false, emoteTHANK = true, thankDelay = "moment", thankInParty = false,
	thankInRaid = false }
ns.DEFAULTS = DEFAULTS

local DELAY_CHOICES = {
	{ value = "now", label = L["Right Away"], description = L["Half a second to a second and a half after the buff lands."] },
	{ value = "moment", label = L["After a Moment"], description = L["Two to four seconds after the buff lands."] },
	{ value = "later", label = L["A Little Later"], description = L["Five to eight seconds after the buff lands."] },
}

-- One checkbox per emote, labeled with the game's own slash command in the player's language.
local function EmoteRows()
	local rows = {}
	for _, emote in ipairs(ns.EMOTES) do
		local key = "emote" .. emote.token
		rows[#rows + 1] = { kind = "checkbox", key = key, label = _G["EMOTE" .. emote.number .. "_CMD1"],
			default = DEFAULTS[key] or false, under = "thank" }
	end
	return rows
end

-- Called at login.
function ns.InitSettings()
	local toolkit = ns.toolkit
	local module = toolkit:RegisterModule(addonName, ns.device.class)
	ns.module = module
	module.short = "buff" -- the build line's name; the title's capitals alone would be "b"
	toolkit:BuildOptions(module, ns.db, {
		{ heading = L["Buffs"], place = "features", rows = {
			{ kind = "checkbox", key = "showNeed", label = L["Show Who Needs a Buff"], default = DEFAULTS.showNeed,
				tooltip = L["Shows the next player to buff under your portrait."], onChange = ns.RequestRefresh },
		} },
		{ heading = L["Thanks"], place = "features", rows = {
			{ kind = "checkbox", key = "thank", label = L["Thank Players Who Buff You"], default = DEFAULTS.thank,
				tooltip = L["Does an emote at a player when their buff lands on you."] },
			{ kind = "choice", key = "thankDelay", label = L["Thank Delay"], default = DEFAULTS.thankDelay,
				tooltip = L["How long to wait before the emote, a little different each time."], values = DELAY_CHOICES },
			{ kind = "checkbox", key = "thankInParty", label = L["Thank in a Party"], default = DEFAULTS.thankInParty, under = "thank",
				tooltip = L["Thanks players while you are in a party."] },
			{ kind = "checkbox", key = "thankInRaid", label = L["Thank in a Raid"], default = DEFAULTS.thankInRaid, under = "thank",
				tooltip = L["Thanks players while you are in a raid."] },
		} },
		{ heading = L["Thank Emotes"], place = "features",
			tooltip = L["Each thanks uses one of the emotes you tick, picked at random."], rows = EmoteRows() },
	})
	toolkit:RegisterCommands(module, addonName:lower(), ns.commands)
	toolkit:FinishModule(module)
end
