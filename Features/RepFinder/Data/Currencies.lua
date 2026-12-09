local _, ns = ...
ns.Data = ns.Data or {}

-- Vendor and Real prices from ForeverDB.net build 1.60.1.71309, groups by wago.tools ItemSparse InventoryType (wowf 1.60.1.71309); see docs/rep-finder-rewards.md.
ns.Data.RepCurrencies = {
    { id = -3469, currency = 3469, group = "currencies", noQuests = true, name = "Tarnished Undermine Real", icon = "Interface\\Icons\\INV_Misc_Coin_16",
      home = "Booty Bay, Stranglethorn Vale", note = "Dropped by bosses of level 55+ dungeons, each boss once a day.",
      vendors = { { npc = 227853, name = "Pix Xizzix", mapID = 1434, x = 0.285, y = 0.758, zone = "Stranglethorn Vale" } },
      rewards = {
          { name = "Trinkets", items = { { 272437, 125 }, { 272438, 125 }, { 272439, 125 }, { 272440, 125 } } },
          { name = "Belts", items = { { 272393, 100 }, { 272394, 100 }, { 272395, 100 }, { 272396, 100 }, { 272397, 100 }, { 272398, 100 }, { 272399, 100 },
              { 272401, 100 }, { 272402, 100 }, { 272403, 100 }, { 272404, 100 }, { 272405, 100 }, { 272410, 100 } } },
          { name = "Rings and cloaks", items = { { 272406, 75 }, { 272407, 75 }, { 272408, 75 }, { 272409, 75 }, { 272411, 75 }, { 272413, 75 }, { 272414, 75 },
              { 272415, 75 } } },
          { name = "Relics", items = { { 272427, 50 }, { 272428, 50 }, { 272429, 50 }, { 272430, 50 }, { 272431, 50 }, { 272432, 50 }, { 272433, 50 },
              { 272434, 50 }, { 272435, 50 }, { 272436, 50 } } },
          { name = "Other", items = { { 272151, 5 } } },
      } },
}
