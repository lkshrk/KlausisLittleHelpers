local _, ns = ...
ns.Data = ns.Data or {}

local matriarch = { text = "Held in the Barkskin Cage deep inside the Deadwood Den cave. The marker shows the cage, not the cave entrance. Loot a Deadwood Key from a Deadwood Warden in the den first." }
local direMaul = { mapID = 1444, x = 0.590, y = 0.450, name = "Dire Maul entrance", instanceID = 429 }
local faire = { text = "Only while the Darkmoon Faire is in town, at its site in Elwynn Forest or in Mulgore." }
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
    [276170] = { text = "In the Sky Enclave in Dalaran, in the Alterac Mountains." },
    [252085] = { text = "In the Violet Citadel in Dalaran, in the Alterac Mountains." },
    [268425] = { text = "In the inn in Dalaran, in the Alterac Mountains." },
    [264265] = { text = "In the Silver Enclave in Dalaran, in the Alterac Mountains." },
    [29049] = { text = "In the Runeweaver Lounge, the inn of Dalaran, in the Alterac Mountains." },
    [31439] = { text = "At the Violet Hold in Dalaran, in the Alterac Mountains." },
    [20735] = { text = "At the Violet Hold in Dalaran, in the Alterac Mountains." },
    [269127] = { text = "At the sewer gate into the City of Dalaran dungeon in Silverpine Forest." },
    [14829] = faire,
    [14832] = faire,
    [14833] = faire,
    [14841] = faire,
    [14338] = { text = "In the Gordok Commons of Dire Maul North. Free Knot Thimblejack with a Gordok Shackle Key.", entrance = direMaul },
    [4508] = { text = "Inside Razorfen Kraul.",
        entrance = { mapID = 1413, x = 0.423, y = 0.899, name = "Razorfen Kraul entrance", instanceID = 47 } },
    [12238] = { text = "Inside Maraudon. Zaetar's Spirit appears once Princess Theradras is slain.",
        entrance = { mapID = 1443, x = 0.293, y = 0.625, name = "Maraudon entrance", instanceID = 349 } },
    [278025] = { text = "Inside Hyjal Summit. Jereman lands near the Rootspire once Bandalar is defeated.",
        entrance = { mapID = 2482, x = 0.890, y = 0.320, name = "Hyjal Summit entrance", instanceID = 2981 } },
}
