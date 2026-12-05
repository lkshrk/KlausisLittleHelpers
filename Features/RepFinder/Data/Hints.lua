local _, ns = ...
ns.Data = ns.Data or {}

local matriarch = { text = "Held in the Barkskin Cage deep inside the Deadwood Den cave. The marker shows the cage, not the cave entrance. Loot a Deadwood Key from a Deadwood Warden in the den first." }
local direMaul = { mapID = 1444, x = 0.590, y = 0.450, name = "Dire Maul entrance", instanceID = 429 }
local rageroar = { text = "At Ursolan, the Timbermaw camp in Azshara." }

ns.Data.RepHints = {
    [244425] = matriarch,
    [249722] = matriarch,
    [256627] = { text = "Inside Barkskin Burrow in the south-west corner of Mount Hyjal, at the campfire next to Elder Pinespeaker." },
    [256650] = { text = "Inside Barkskin Burrow, at the campfire beside Elder Mistpaw." },
    [256626] = { text = "Inside Barkskin Burrow, near the entrance tunnel." },
    [14368] = { text = "In the Athenaeum, the library of Dire Maul West, beside Prince Tortheldrin's court. The door needs the Crescent Key.", entrance = direMaul },
    [14382] = { text = "In the Athenaeum, the library of Dire Maul West. The door needs the Crescent Key.", entrance = direMaul },
    [235903] = { text = "At the Ruins of Eldarath in Azshara. The pouches are inside Blackmaw Hold." },
    [6651] = rageroar,
    [236573] = rageroar,
}
