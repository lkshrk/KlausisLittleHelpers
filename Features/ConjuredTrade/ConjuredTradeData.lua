local _, ns = ...

-- IDs from wago.tools Forever 1.60.1.71542 (SpellName, SpellEffect, ItemSparse; healthstone spells use a script effect, so their items follow rank order).
ns.ConjuredTradeData = {
    DEFAULTS = { water = 1, food = 1 },
    MESSAGES = {
        none = {
            class = "Conjured Trade is for warlocks and mages.",
            spell = "You don't know the conjure spell yet.",
            empty = "Set water or food above 0 in the Conjured Trade options.",
        },
        far = "Too far away to trade.",
        holding = "Put down the item on your cursor first.",
        nospace = "Not enough free trade slots.",
        combat = "Can't conjure in combat.",
        outOf = "Out of %s: press the key to conjure.",
        missing = {
            water = "You don't know Conjure Water yet, so trades carry food only.",
            food = "You don't know Conjure Food yet, so trades carry water only.",
        },
    },
    WARLOCK = {
        healthstone = { ranks = {
            { spell = 6201, items = { 5512, 19004, 19005 } },
            { spell = 6202, items = { 5511, 19006, 19007 } },
            { spell = 5699, items = { 5509, 19008, 19009 } },
            { spell = 11729, items = { 5510, 19010, 19011 } },
            { spell = 11730, items = { 9421, 19012, 19013 } },
        } },
    },
    MAGE = {
        water = { ranks = {
            { spell = 5504, items = { 5350 } },
            { spell = 5505, items = { 2288 } },
            { spell = 5506, items = { 2136 } },
            { spell = 6127, items = { 3772 } },
            { spell = 10138, items = { 8077 } },
            { spell = 10139, items = { 8078 } },
            { spell = 10140, items = { 8079 } },
        } },
        food = { ranks = {
            { spell = 587, items = { 5349 } },
            { spell = 597, items = { 1113 } },
            { spell = 990, items = { 1114 } },
            { spell = 6129, items = { 1487 } },
            { spell = 10144, items = { 8075 } },
            { spell = 10145, items = { 8076 } },
            { spell = 28612, items = { 22895 } },
        } },
    },
}
