-- Lint for the client's Lua 5.1; embedded libraries are linted by their own authors.
-- `globals` lists the only globals the addon sets; add each game global it reads to `read_globals`.
std = "lua51"
exclude_files = { "Libs/JigBoltgripToolkit", "Libs/AceLocale-3.0", "Libs/LibStub", ".claude" }
globals = { "BuffulatorDB", "BuffulatorCharDB", "BuffulatorBuffNext", "BuffulatorBuffNextLine", "BuffulatorMacro", "SlashCmdList", "SLASH_BOLTGRIP1", "BINDING_HEADER_JIGBOLTGRIPTOOLKIT" }
max_line_length = false
ignore = { "21./self", "212" }
read_globals = {
	"C_AddOns", "C_Secrets", "C_SpellBook", "Enum", "ERR_NOT_IN_COMBAT", "GetMacroBody", "NameUtil", "PlayerBottomManagedFrameContainer", "Spell", "wipe", "CreateMacro", "EditMacro", "SetMacroSpell", "QueryCastSequence", "C_ActionBar", "ActionBarButtonEventsFrame", "hooksecurefunc", "MacroFrame", "GetMacroInfo", "GetNumMacros", "Constants", "C_ChatInfo", "C_Spell", "C_Timer", "C_UnitAuras", "C_PartyInfo", "C_PlayerInfo", "GetUnitSpeed", "CreateFrame", "EventUtil",
	"GetNumGroupMembers", "GetNumSubgroupMembers", "GetTime", "GetUnitName",
	"InCombatLockdown", "RegisterStateDriver", "TargetFrameAuraContainerDefaults", "GetCVarBool", "C_CVar", "UIErrorsFrame", "SPELL_STAT4_NAME", "SPELL_STAT5_NAME", "IsStealthed", "UnitIsAFK", "IsInGroup", "IsInRaid", "issecretvalue", "LibStub", "PlayerFrame",
	"RAID_CLASS_COLORS", "UIParent", "UnitCanAssist", "UnitClass",
	"tContains", "UnitExists", "UnitGroupRolesAssigned", "UnitGUID", "UnitFactionGroup", "FACTION_ALLIANCE", "FACTION_HORDE", "UnitInParty", "UnitInRaid", "UnitIsConnected",
	"TOOLTIP_UPDATE_TIME", "SecondsToTimeAbbrev", "EventRegistry", "UnitIsDeadOrGhost", "UnitIsPlayer", "UnitIsPVP", "UnitIsUnit", "UnitLevel", "UnitNameFromGUID", "UNKNOWNOBJECT", "GetLocale", "TARGET", "RADIAL_LABEL_NO_TARGET", "GetPlayerInfoByGUID", "debugprofilestop", "PERCENTAGE_STRING",
}
files["tests"] = { std = "+busted", ignore = { "111", "112", "121", "122", "211", "212", "213", "431", "542" } }

-- Natives the client's documentation and Blizzard's own code do not name (toolkit rules, "Tests").
-- undocumented: SetMacroSpell, it sets the macro's icon in play on the Steam Deck and the Mac (Macro.lua, Face)
-- undocumented: GetMacroBody, a written macro's text is read back from it in play (Macro.lua, Write)
