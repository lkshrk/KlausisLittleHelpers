local _, ns = ...

local L = {}
ns.MailKeepLogic = L

local function Shift(offset)
    return function(lead, tail) return lead .. string.char(tail:byte() + offset) end
end

-- string.lower only folds ASCII; this also folds Latin-1 letters and Cyrillic in UTF-8.
function L.Lower(text)
    return (text:lower()
        :gsub("(\195)([\128-\150\152-\158])", Shift(32))
        :gsub("\208([\144-\159])", function(c) return "\208" .. string.char(c:byte() + 32) end)
        :gsub("\208([\160-\175])", function(c) return "\209" .. string.char(c:byte() - 32) end)
        :gsub("\208([\128-\143])", function(c) return "\209" .. string.char(c:byte() + 16) end))
end

local function Bare(name)
    local base, realm = name:match("^([^%-]+)%-(.+)$")
    if not base then return name end
    return base .. "-" .. realm:gsub("[%s']", "")
end

function L.SenderMatch(list, sender, realm)
    if type(list) ~= "table" or type(sender) ~= "string" or sender == "" then return false end
    local s = L.Lower(Bare(sender))
    local home = type(realm) == "string" and realm ~= "" and ("-" .. L.Lower(realm:gsub("[%s']", ""))) or nil
    for _, entry in ipairs(list) do
        local e = L.Lower(Bare(entry))
        if e ~= "" then
            if s == e then return true end
            if not e:find("-", 1, true) and s:sub(1, #e + 1) == e .. "-" then return true end
            if home and not s:find("-", 1, true) and e == s .. home then return true end
        end
    end
    return false
end

function L.SubjectKeep(list, subject)
    if type(list) ~= "table" or type(subject) ~= "string" then return false end
    local s, whole
    for _, entry in ipairs(list) do
        local e = L.Lower(entry.text)
        if e ~= "" then
            if entry.exact then
                whole = whole or L.Lower(ns.Trim(subject))
                if whole == e then return true end
            else
                s = s or L.Lower(subject)
                if s:find(e, 1, true) then return true end
            end
        end
    end
    return false
end

local function Text(entry)
    return type(entry) == "table" and entry.text or entry
end

local function IndexOf(list, text, exact)
    local key = L.Lower(ns.Trim(text))
    if key == "" then return nil end
    for i, entry in ipairs(list) do
        if L.Lower(Text(entry)) == key and (exact == nil or (entry.exact == true) == exact) then return i end
    end
end

function L.Add(list, text, exact)
    local clean = ns.Trim(text)
    if clean == "" or IndexOf(list, clean, exact) then return false end
    list[#list + 1] = exact == nil and clean or { text = clean, exact = exact }
    return true
end

function L.Remove(list, text, exact)
    local i = IndexOf(list, text, exact)
    if not i then return false end
    table.remove(list, i)
    return true
end

function L.SetMode(list, text, exact)
    local i = IndexOf(list, text, not exact)
    if not i or IndexOf(list, text, exact) then return false end
    list[i].exact = exact
    return true
end
