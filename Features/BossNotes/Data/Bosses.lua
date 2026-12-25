local _, ns = ...

ns.Data = ns.Data or {}

local function B(id, name, wing, area, room)
    return { id = id, name = name, wing = wing, area = area, room = room }
end

-- Sources: docs/boss-notes.md
ns.Data.RaidBosses = {
    {
        map = 2981, name = "Hyjal Summit",
        wings = {
            { "entrance", "The Rootspire" }, { "verdant", "Verdant Labyrinth" }, { "undergrove", "The Undergrove" },
            { "peaks", "Southern Peaks" }, { "summit", "After the wings" },
        },
        rooms = { ["The Sunken Monolith"] = 16805, ["Burial Chamber"] = 16805, ["Hyjal Caverns"] = 16805 },
        bosses = {
            B(3337, "Bandalar, Summit Guardian", "entrance"),
            B(3344, "Ancient of Decay", "verdant", 16590),
            B(3339, "Time-Lost Battalion", "verdant", 16590),
            B(3340, "Sylvestris and Stormwraith", "verdant", 16590),
            B(3338, "Old Gloomlurker", "undergrove", 16805),
            B(3345, "Gharalis the Abyssal", "undergrove", 16805),
            B(3346, "Kathris the Haunted", "undergrove", 16805),
            B(3341, "Priestess of the Eclipse", "peaks", 16587),
            B(3342, "The Restoration of Ala'ro", "peaks", 16587),
            B(3343, "Tracker Stillwind", "peaks", 16587),
            B(3347, "Council of Thorns", "summit"),
            B(3348, "Nythus the Dreambound", "summit"),
            B(3349, "The Wild King", "summit"),
        },
    },
    {
        map = 3052, name = "The Barrow Deeps",
        wings = { { "open", "Open bosses" }, { "prison", "Behind the door" }, { "hidden", "Hidden boss" } },
        bosses = {
            B(3491, "Chillhowl", "open", 17179),
            B(3484, "Amethrax", "open", 17179),
            B(3486, "Elder Tangleclaw", "open", 17188),
            B(3489, "Khalith the Dreadspinner", "open", 17187),
            B(3483, "Well of Sorrow", "open", 17185),
            B(3485, "Ravus and Darlissa", "prison", 17181, "Prison of Desire"),
            B(3487, "Del'lynar Songwood", "prison", 17181, "Enfeeblement Chamber"),
            B(3490, "Sonya Darkhallow", "prison", 17184),
            B(3488, "Umbrinoth", "hidden", 17182),
        },
    },
    {
        map = 249, name = "Onyxia's Lair",
        wings = { { "lair", "Onyxia's Lair" } },
        bosses = { B(1084, "Onyxia", "lair") },
    },
}
