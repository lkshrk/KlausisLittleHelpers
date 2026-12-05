local _, ns = ...
ns.Data = ns.Data or {}

-- start: standing before the faction is discovered; non-zero only where a guide states it
ns.Data.RepFactions = {
    { id = 2765, name = "Guardians of Hyjal", icon = "Interface\\Icons\\Spell_Nature_ProtectionformNature", home = "Mount Hyjal", start = 0,
      rewards = { Revered = { "Rousing Seed Pod" }, Exalted = { "Guardians of Hyjal Tabard" } } },
    { id = 2747, name = "Barkskin Burrow", icon = "Interface\\Icons\\INV_Misc_Pelt_Bear_01", home = "Barkskin Burrow, Mount Hyjal", start = -3400,
      rewards = { Honored = { "Barkskin bag" } } },
    { id = 2819, name = "The Watchers", icon = "Interface\\Icons\\INV_Misc_Eye_01", home = "The Barrow Deeps", start = 0,
      rewards = {
          Friendly = { "Initiate's Signet of Brilliance" },
          Honored = { "Tracker's Signet of Brilliance", "Nelanna's Enchanted Jewel" },
          Revered = { "Watcher's Signet of Brilliance" },
          Exalted = { "Warden's Signet of Brilliance" },
      } },
    { id = 2799, name = "Theramore Expeditionary Force", side = "Alliance", icon = "Interface\\Icons\\INV_BannerPVP_02", home = "Darkspear Islands", start = 0,
      rewards = {
          Friendly = { "Enriched Seal", "Volunteer's Lucky Seal" },
          Honored = { "Militant's Band", "Seal of the Expedition", "Expeditionary's Cape" },
          Revered = { "Clever Expeditionary's Spellblade" },
          Exalted = { "Level 60 epic gloves and shoulders" },
      } },
    { id = 2798, name = "Darkspear Raiders", side = "Horde", icon = "Interface\\Icons\\INV_BannerPVP_01", home = "Darkspear Islands", start = 0,
      rewards = {
          Friendly = { "Darkspear Voodoo Seal", "Relentless Raider's Seal" },
          Honored = { "Darkspear Raider's Cloak", "Darkspear Signet", "Darkspear Warding Pendant", "Insurgent's Band" },
          Revered = { "Darkspear Insurgent's Spellblade" },
          Exalted = { "Level 60 epic gloves and shoulders" },
      } },
    { id = 576, name = "Timbermaw Hold", icon = "Interface\\Icons\\Ability_Hunter_Pet_Bear", home = "Timbermaw Hold, Felwood and Winterspring", start = -42000,
      rewards = {
          Friendly = { "Formula: Enchant 2H Weapon - Agility", "Pattern: Warbear Harness" },
          Honored = { "Formula: Enchant Weapon - Agility", "Pattern: Heavy Timbermaw Belt" },
          Revered = { "Formula: Enchant Shield - Law of Nature", "Plans: Bagh Nakh" },
          Exalted = { "Defender of the Timbermaw" },
      } },
    { id = 809, name = "Shen'dralar", icon = "Interface\\Icons\\INV_Misc_Book_11", home = "The Athenaeum, Dire Maul", start = 0,
      rewards = {}, note = "Libram turn-ins give the Arcanum of Focus, Rapidity and Protection." },
    { id = 529, name = "Argent Dawn", icon = "Interface\\Icons\\INV_Jewelry_Talisman_07", home = "Light's Hope Chapel, Eastern Plaguelands", start = 0,
      notLive = { { 8859, 8859 }, { 9033, 9378 } },
      rewards = {
          Honored = { "Formula: Enchant Bracer - Mana Regeneration", "Pattern: Argent Boots" },
          Revered = { "Formula: Enchant Bracer - Healing", "Pattern: Argent Shoulders" },
      } },
}
