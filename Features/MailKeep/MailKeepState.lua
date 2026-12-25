local _, ns = ...

local K = {}
ns.MailKeep = K

local L = ns.MailKeepLogic

K.KINDS = {
    sender = { list = "senders", title = "Senders", word = "sender" },
    subject = { list = "subjects", exact = false, mode = "contains", title = "Subjects", word = "subject" },
    exact = { list = "subjects", exact = true, mode = "exact", title = "Subjects (exact)", word = "exact subject" },
}

local normalised

local function Senders(list)
    local out = {}
    for _, entry in ipairs(list) do L.Add(out, entry) end
    return out
end

local function Subjects(list, exact)
    local out = {}
    for _, entry in ipairs(list) do
        if type(entry) == "table" then
            L.Add(out, entry.text, entry.exact == true)
        else
            L.Add(out, entry, false)
        end
    end
    for _, text in ipairs(type(exact) == "table" and exact or {}) do L.Add(out, text, true) end
    return out
end

local function Normalise(store)
    store.senders = Senders(type(store.senders) == "table" and store.senders or {})
    store.subjects = Subjects(type(store.subjects) == "table" and store.subjects or {}, store.exact)
    store.exact = nil
    if type(store.on) ~= "boolean" then store.on = true end
    normalised = store
end

function K.Store()
    local global = ns.GetDB().global
    local store = global.MailKeep
    if type(store) ~= "table" then
        store = {}
        global.MailKeep = store
    end
    if store ~= normalised then Normalise(store) end
    return store
end

function K.On()
    return K.Store().on
end

function K.SetOn(on)
    K.Store().on = on and true or false
end

local function Kind(kind)
    local spec = K.KINDS[kind]
    if not spec then error("MailKeep: unknown list kind " .. tostring(kind), 3) end
    return spec, K.Store()[spec.list]
end

function K.List(kind)
    local spec, list = Kind(kind)
    local copy = {}
    for _, entry in ipairs(list) do
        if spec.exact == nil then
            copy[#copy + 1] = entry
        elseif entry.exact == spec.exact then
            copy[#copy + 1] = entry.text
        end
    end
    return copy
end

function K.Add(kind, text)
    local spec, list = Kind(kind)
    local added = L.Add(list, text, spec.exact)
    if added and K.Hook then K.Hook() end
    return added
end

function K.Remove(kind, text)
    local spec, list = Kind(kind)
    return L.Remove(list, text, spec.exact)
end

function K.SetMode(text, exact)
    return L.SetMode(K.Store().subjects, text, exact == true)
end

function K.Keep(sender, subject)
    local store = K.Store()
    if not store.on then return false end
    local realm = _G.GetNormalizedRealmName and ns.Plain.Text(_G.GetNormalizedRealmName())
    return L.SenderMatch(store.senders, sender, realm) or L.SubjectKeep(store.subjects, subject)
end
