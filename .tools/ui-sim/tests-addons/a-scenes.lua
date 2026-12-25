local K = KLHSim

local SHOWS = {
    features = { "Boss Notes", "Turn on", "Library Books" },
    route = { "Grazle", "Pick up: Speak to Nafien", "Winterspring" },
    reputation = { "Favourites", "Barkskin Burrow", "Honored", "21 quests to pick up now" },
    faction = { "Timbermaw Hold", "4,200 / 12,000", "Speak to Nafien", "Travel north along the main road" },
    books = { "17/38 handed in", "A Mind of Metal", "Inside a tent with a Dark Iron dwarf" },
    crafting = { "Flask of the Titans", "410g", "All professions" },
    helpers = { "2,400/h", "42 items", "Deadwood Headdress Feather" },
    writs = { "Friendly 2,700 / 6,000", "Cheapest", "Craftsman's Writ" },
    icons = { "Icon Search", " icons" },
    bossnotes = { "Boss Notes" },
    rewards = { "Vendors", "Meilosh", "Catalog may be incomplete" },
    ["bossnotes-window"] = { "Tanks: turn him to the wall" },
}

for _, page in ipairs(K.SCENES) do
    K.Test("the " .. page .. " picture shows its sample content", function()
        local shown = K.Prepare(page)
        K.True(shown and shown:IsShown(), "nothing is open")
        for _, text in ipairs(SHOWS[page]) do K.Sees(shown, text, page) end
    end)
end
