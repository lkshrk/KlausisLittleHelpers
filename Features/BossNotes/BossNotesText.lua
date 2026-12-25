local _, ns = ...

local T = {}
ns.BossNotesText = T

T.MARKERS = { "star", "circle", "diamond", "triangle", "moon", "square", "cross", "skull" }

local MARKER = { x = 7 }
for i, name in ipairs(T.MARKERS) do
    MARKER[name], MARKER["rt" .. i] = i, i
end

local function Group(word)
    word = word:lower()
    return tonumber(word:match("^group([1-8])$") or word:match("^g([1-8])$"))
end

--- look: { marker(i), spell(id), item(id), group(n), member(name), stranger(name) }, each returning display text; member returns nil for a stranger.
function T.Render(note, look)
    local text = note:gsub("(%w?)@([^%s@{}|,.;:!?()/'\"]+)", function(before, word)
        if before ~= "" then return nil end
        local group = Group(word)
        if group then return look.group(group) end
        local shown = look.member(word)
        if shown then return shown end
        local first, rest = word:match("^([^%-]+)(%-.*)$")
        shown = first and (Group(first) and look.group(Group(first)) or look.member(first))
        if shown then return shown .. rest end
        return look.stranger(word)
    end)
    return (text:gsub("{([^{}\n]+)}", function(token)
        token = token:lower()
        if MARKER[token] then return look.marker(MARKER[token]) end
        local kind, id = token:match("^(%a+):(%d+)")
        id = tonumber(id)
        if id and id > 0 and id < 2 ^ 31 and (kind == "spell" or kind == "item") then return look[kind](id) end
    end))
end

--- section(id) gives the spell id of an Adventure Guide ability.
function T.FromLink(link, section)
    local item = link:match("|Hitem:(%d+)")
    if item then return "{item:" .. item .. "}" end
    local spell = link:match("|Hspell:(%d+)") or link:match("|Henchant:(%d+)")
    local ability = not spell and tonumber(link:match("|Hjournal:2:(%d+)"))
    spell = spell or ability and section(ability)
    if spell then return "{spell:" .. spell .. "}" end
    return link:match("|h%[(.-)%]|h")
end
