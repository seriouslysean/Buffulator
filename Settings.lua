local addonName, ns = ...
local L = ns.L

-- One table drives the chat help and the Commands rows.
ns.commands = {
	{ action = "", description = L["Open the options"], run = function() ns.toolkit:OpenOptions(ns.module) end },
}

function ns.InitSettings()
	local toolkit = ns.toolkit
	local module = toolkit:RegisterModule(addonName, ns.device.class)
	ns.module = module
	toolkit:BuildOptions(module, ns.db, {
		{ heading = GENERAL, place = "features", rows = {
			{ kind = "checkbox", key = "enabled", label = L["Enable Enhance-o-Scanner"], default = true,
				tooltip = L["Turns Enhance-o-Scanner on or off."] },
		} },
	})
	toolkit:RegisterCommands(module, "enhanceoscanner", ns.commands)
	toolkit:FinishModule(module)
end
