local function Flight(a, b, passed) return { kind = "flight", from = { name = a }, to = { name = b }, passed = passed } end
local function Boat(a, b) return { kind = "boat", from = { name = a }, to = { name = b } } end

local TYPICAL = {
    { "Meilosh", "Felwood", { "Sacred Cloth" }, "quests", 120 },
    { "Nafien", "Felwood", { "Deadwood Ritual Totem", "Feathers for Nafien" }, "repitems", 180 },
    { "Grazle", "Felwood", { "Deadwood Headdress Feathers", "Feathers for Grazle" }, "repitems", 240,
        { Flight("Everlook", "Talonbranch Glade", true), Flight("Talonbranch Glade", "Talrendis Point") } },
    { "Salfa", "Winterspring", { "Winterfall Spirit Beads" }, "repitems", 360 },
    { "Legends of the Earth", "Winterspring", { "Legends of the Earth" }, "books-here", 180 },
    { "Donova Snowden", "Winterspring", { "Threat of the Winterfall", "Falling to Corruption" }, "quests", 300,
        { Flight("Everlook", "Talonbranch Glade") } },
    { "Quartermaster Ni", "Everlook", { "Writ 1", "Writ 2", "Writ 3", "Writ 4" }, "writs", 60 },
    { "Rabine Saturna", "Moonglade", { "Rabine's Request" }, "quests", 240 },
    { "Ashlam Valorfist", "Western Plaguelands", { "A Call to Arms" }, "quests", 360,
        { Boat("Auberdine", "Menethil Harbor"), Flight("Menethil Harbor", "Chillwind Camp") } },
}

local function Full()
    local legs = {}
    for i = 1, 25 do
        local t = TYPICAL[(i - 1) % #TYPICAL + 1]
        legs[i] = { i <= #TYPICAL and t[1] or ("Stop keeper " .. i), t[2], t[3], t[4], 300 }
    end
    return legs
end

local function Long()
    local legs = Full()
    for i, t in ipairs(legs) do
        local steps = {}
        if i > 1 then steps[1] = Flight("Everlook", "Talonbranch Glade") end
        if i > 1 and i <= 11 then steps[2] = Boat("Auberdine", "Menethil Harbor") end
        legs[i] = { t[1], t[2], t[3], t[4], 1800, steps }
    end
    local many = {}
    for i = 1, 12 do many[i] = "Bundle " .. i end
    legs[2] = { "Gaxim Rustfizzle", "Stonetalon Mountains", many, "quests", 1800, legs[2][6] }
    return legs
end

local function Untimed()
    local legs = {}
    for i, t in ipairs(TYPICAL) do legs[i] = { t[1], t[2], t[3], t[4], nil, t[6] } end
    return legs
end

local COUNTS_NONE = { quests = 5, writs = 0, repgivers = 4, repitems = 2, ["books-here"] = 3, ["books-all"] = 12 }
local COUNTS = { quests = 5, writs = 0, repgivers = 4, repitems = 2, ["books-here"] = 3, ["books-all"] = 3 }

local function Like(base, extra)
    local out = {}
    for k, v in pairs(base) do out[k] = v end
    for k, v in pairs(extra) do out[k] = v end
    return out
end

local typical = { legs = TYPICAL, done = { [1] = true, [2] = true }, arrow = 3, counts = COUNTS }

return {
    none = { legs = {}, counts = COUNTS_NONE },
    typical = typical,
    full = { legs = Full(), counts = COUNTS, leftOut = 6, arrow = 1 },
    one = { legs = { TYPICAL[4] }, counts = COUNTS, arrow = 1 },
    paused = Like(typical, { paused = true }),
    finished = { legs = {}, counts = { quests = 0, writs = 0, repgivers = 0, repitems = 0, ["books-here"] = 0, ["books-all"] = 0 }, finished = true },
    off = Like(typical, { off = { repgivers = true } }),
    notReady = { legs = {}, counts = {}, notReady = true },
    combat = Like(typical, { combat = true }),
    mixed = { legs = Full(), done = { [1] = true, [2] = true }, arrow = 3, counts = COUNTS },
    untimed = Like(typical, { legs = Untimed() }),
    long = { legs = Long(), counts = COUNTS, arrow = 1 },
    reloaded = { legs = { unpack(TYPICAL, 3) }, first = 3, counts = COUNTS, arrow = 1 },
    capOne = { legs = Full(), counts = COUNTS, leftOut = 1, arrow = 1 },
}
