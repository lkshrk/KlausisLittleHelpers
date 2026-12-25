std = "lua51"
max_line_length = false
unused_args = false
exclude_files = { "Libs/**", ".release/**", ".ctxtmp/**", ".worktrees/**", ".claude/**", ".superpowers/**" }
read_globals = {
    "STANDARD_TEXT_FONT", "GameTooltip", "MenuUtil",
    "CreateFrame", "C_Timer", "InCombatLockdown", "IsInInstance", "GetInstanceInfo", "ReloadUI", "geterrorhandler", "hooksecurefunc",
    "C_RaidLocks", "RequestRaidInfo", "GetSubZoneText", "GetMinimapZoneText", "GetServerExpansionLevel", "C_EncounterJournal",
    "EJ_GetCurrentTier", "EJ_GetEncounterInfoByIndex", "EJ_GetInstanceByIndex", "EJ_GetInstanceInfo", "EJ_GetNumTiers", "EJ_SelectTier",
    "CreateMacro", "DeleteMacro", "EditMacro", "GetMacroIndexByName", "GetNumMacros",
    "print", "wipe", "CopyTable",
    "GameRulesUtil", "GetMaxLevelForPlayerExpansion", "GetTime", "UnitLevel", "UnitXP", "UnitXPMax",
    "C_QuestLog", "C_Map", "C_TaxiMap", "Enum", "UnitFactionGroup", "UIParent", "IsControlKeyDown", "IsShiftKeyDown", "TakeTaxiNode", "GetUnitSpeed", "IsMounted", "UnitOnTaxi", "GetTaxiMapID", "GetNumRoutes", "TaxiGetNodeSlot", "C_Item", "C_Container", "C_SpellBook", "GetBindLocation", "GetQuestID", "C_CurrencyInfo", "C_Reputation", "Auctionator", "time", "UiMapPoint", "C_SuperTrack",
}
globals = { "KLH", "KLH_Store", "KLH_DB", "KLH_CharDB", "SlashCmdList", "SLASH_KLH1", "SLASH_KLH2", "SLASH_KLH3",
    "KLH_OnAddonCompartmentClick", "KLH_OnAddonCompartmentEnter", "KLH_OnAddonCompartmentLeave" }
files[".tools/**"] = { std = "lua51", read_globals = {}, globals = {} }
files[".tools/tests/**"] = { read_globals = { "eq", "ok", "find", "has", "addon", "addonInto" }, globals = { "ns" } }
for _, name in ipairs({ "routeevents_fixture", "routepause_test", "routemarks_test", "routetaxi_test", "routewiring_fixture",
    "routerestore_test", "route_stop_confirm_test", "routewiring_test", "routeoptions_wiring_test", "route_time_test", "routejobs_test" }) do
    files[".tools/tests/" .. name .. ".lua"] = { read_globals = { "eq", "ok", "find", "has", "addon", "addonInto" }, globals = { "ns" }, ignore = { "11" } }
end
files[".tools/ui-sim/addons/**"] = { globals = { "Questie", "QuestieLoader", "Auctionator", "TSM_API", "TradeSkillMasterDB", "KLHSimQuests" } }
files[".tools/ui-sim/**"] = { globals = { "KLHSim", "print", "GetLooseMacroIcons", "GetLooseMacroItemIcons", "GetMacroIcons", "GetMacroItemIcons" }, read_globals = { "KLH", "KLHHubWindow", "KLHBossNotesWindow", "UIParent", "CreateFrame", "A_Admin",
    "seterrorhandler", "test", "OpenAllMail", "ShardTransferImminentFrame", "KLHConjuredTradeButton",
    "UnitName", "C_UnitAuras", "GetInboxNumItems", "GetInboxHeaderInfo", "Questie", "CreateVector2D",
    "TSM_API", "KLHSimQuests", "AuctionHouseFrame", "C_AddOns", "LibStub", "WorldMapFrame", "KLHWritCratePlannerWindow", "CreateAndInitFromMixin", "IconDataProviderMixin", "IconDataProviderExtraType" } }
files["Features/TustUIXPBar/TustUIXPBar.lua"] = { read_globals = { "EllesmereUI", "EUI_CLIENT_BLOCKED" } }
