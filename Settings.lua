local addonName, ns = ...
local L = ns.L

-- One table drives the chat help and the Commands rows.
ns.commands = {
	{ action = "", description = L["Open the options"], run = function() ns.toolkit:OpenOptions(ns.module) end },
}

-- Filled into saved data at load (Core.lua): a choice's slider leaves the saved value unset until changed.
local DEFAULTS = { showNeed = true, thank = true, emote = "THANK", thankDelay = 2, thankInParty = true,
	thankInRaid = false }
ns.DEFAULTS = DEFAULTS

local EMOTE_LABELS = { THANK = L["Thank"], BOW = L["Bow"], SALUTE = L["Salute"], CHEER = L["Cheer"], WAVE = L["Wave"] }

local function Choices(list, label)
	local values = {}
	for _, value in ipairs(list) do
		values[#values + 1] = { value = value, label = label(value) }
	end
	return values
end

-- Called at login, once the client has read Bindings.xml.
function ns.InitSettings()
	local toolkit = ns.toolkit
	local module = toolkit:RegisterModule(addonName, ns.device.class)
	ns.module = module
	toolkit:BuildOptions(module, ns.db, {
		{ heading = L["Buffs"], place = "features", rows = {
			{ kind = "checkbox", key = "showNeed", label = L["Show Who Needs a Buff"], default = DEFAULTS.showNeed,
				tooltip = L["Shows the next player to buff under your portrait."], onChange = ns.RequestRefresh },
		} },
		{ heading = L["Thanks"], place = "features", rows = {
			{ kind = "checkbox", key = "thank", label = L["Thank Players Who Buff You"], default = DEFAULTS.thank,
				tooltip = L["Does an emote at a player when their buff lands on you."] },
			{ kind = "choice", key = "emote", label = L["Thank Emote"], default = DEFAULTS.emote,
				tooltip = L["The emote you do at them."],
				values = Choices(ns.EMOTES, function(token) return EMOTE_LABELS[token] end) },
			{ kind = "choice", key = "thankDelay", label = L["Thank Delay"], default = DEFAULTS.thankDelay,
				tooltip = L["Seconds to wait before the emote."],
				values = Choices(ns.DELAYS, function(seconds) return L["%d sec"]:format(seconds) end) },
			{ kind = "checkbox", key = "thankInParty", label = L["Thank in a Party"], default = DEFAULTS.thankInParty, under = "thank",
				tooltip = L["Thanks players while you are in a party."] },
			{ kind = "checkbox", key = "thankInRaid", label = L["Thank in a Raid"], default = DEFAULTS.thankInRaid, under = "thank",
				tooltip = L["Thanks players while you are in a raid."] },
		} },
		{ heading = SETTINGS_KEYBINDINGS_LABEL, place = "blizzard", rows = {
			{ kind = "keybinding", binding = ns.BINDING,
				note = L["Buffs the next player who needs a buff of yours, one buff per press."] },
		} },
	})
	toolkit:RegisterCommands(module, addonName:lower(), ns.commands)
	toolkit:FinishModule(module)
end
