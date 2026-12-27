local _, ns = ...

local FF = {}
ns.FarmFishing = FF

local FISHING_SPELLS = {
    [7620] = true, [7731] = true, [7732] = true, [18248] = true,
    [131474] = true, [131476] = true, [131490] = true,
}
FF.EXTRAVAGANZA = "Fishing Extravaganza"
FF.EXTRAVAGANZA_KEY = "fish:Stranglethorn Vale:Fishing Extravaganza"
local STRANGLETHORN = { [1434] = true, [50] = true, [210] = true, [224] = true }
local SUNDAY, START_HOUR, END_HOUR = 1, 14, 16

local bookFishingID

function FF.Profession()
    if not (_G.GetProfessions and _G.GetProfessionInfo) then return end
    local index = select(4, _G.GetProfessions())
    if not index then return end
    return _G.GetProfessionInfo(index)
end

local function BookFishingID()
    if bookFishingID then return bookFishingID end
    local book = _G.C_SpellBook
    local bank = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Player
    if type(book) ~= "table" or type(book.GetSpellBookItemName) ~= "function"
        or type(book.GetSpellBookItemType) ~= "function" or bank == nil then return end
    local name, _, _, _, numSpells, offset = FF.Profession()
    if type(name) ~= "string" or type(numSpells) ~= "number" or type(offset) ~= "number" then return end
    for i = 1, numSpells do
        if book.GetSpellBookItemName(offset + i, bank) == name then
            local _, _, spellID = book.GetSpellBookItemType(offset + i, bank)
            if type(spellID) == "number" then
                bookFishingID = spellID
                return spellID
            end
        end
    end
end

function FF.IsSpell(spellID)
    return FISHING_SPELLS[spellID] == true or spellID == BookFishingID()
end

--- The weekly contest in Stranglethorn, in realm time; retail splits the zone into two maps.
function FF.Extravaganza()
    if not (_G.C_DateAndTime and _G.C_DateAndTime.GetCurrentCalendarTime and _G.C_Map) then return false end
    local date = _G.C_DateAndTime.GetCurrentCalendarTime()
    if not date or date.weekday ~= SUNDAY or date.hour < START_HOUR or date.hour >= END_HOUR then return false end
    local map = ns.Plain.Number(_G.C_Map.GetBestMapForUnit("player"))
    return map ~= nil and STRANGLETHORN[map] == true
end

function FF.Reset()
    bookFishingID = nil
end
