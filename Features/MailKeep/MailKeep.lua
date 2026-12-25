local _, ns = ...

local K = ns.MailKeep

local USAGE = "Usage: /klh mailkeep add|remove sender|subject|subject exact|subject contains <text>, list, on, off"
local SHOWN = { "sender", "subject", "exact" }
local MODES = {}
for kind, spec in pairs(K.KINDS) do
    if spec.mode then MODES[spec.mode] = kind end
end
local commandRegistered = false

local function State()
    ns.Print(K.On() and "Mail Keep is on." or "Mail Keep is off.")
end

local function Show()
    State()
    for _, kind in ipairs(SHOWN) do
        local entries = K.List(kind)
        ns.Print(K.KINDS[kind].title .. ": " .. (#entries > 0 and table.concat(entries, ", ") or "none"))
    end
end

local function Add(kind, clean)
    if not K.Add(kind, clean) then return ns.Print("Mail Keep: " .. clean .. " is already listed.") end
    ns.Print("Mail Keep: added " .. K.KINDS[kind].word .. " " .. clean .. ".")
    ns.NotifyOptionsChanged()
end

local function Remove(kind, clean)
    if not K.Remove(kind, clean) then return ns.Print("Mail Keep: " .. clean .. " is not listed.") end
    ns.Print("Mail Keep: removed " .. K.KINDS[kind].word .. " " .. clean .. ".")
    ns.NotifyOptionsChanged()
end

local function Command(rest)
    local verb, tail = (rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
    verb = verb:lower()
    if verb == "" or verb == "list" then return Show() end
    if verb == "on" or verb == "off" then
        K.SetOn(verb == "on")
        State()
        return ns.NotifyOptionsChanged()
    end
    if verb == "add" or verb == "remove" then
        local kind, text = tail:match("^(%S+)%s*(.-)$")
        kind = kind and kind:lower()
        if kind == "subject" then
            local mode, after = (text or ""):match("^(%S+)%s*(.-)$")
            mode = mode and mode:lower()
            if mode == "exact" then kind, text = "exact", after elseif mode == "contains" then text = after end
        end
        local clean = ns.Trim(text)
        if not K.KINDS[kind] or clean == "" then return ns.Print(USAGE) end
        return (verb == "add" and Add or Remove)(kind, clean)
    end
    ns.Print(USAGE)
end

local function ListOption(order, name, desc, key, kind)
    local option = {
        type = "list", order = order, name = name, desc = desc,
        arg = { feature = "MailKeep", key = key },
        get = function() return K.List(kind) end,
        add = function(_, text) return K.Add(kind, text) end,
        remove = function(_, text) return K.Remove(kind, text) end,
    }
    if kind then return option end
    option.modes = { { value = "contains", text = "Contains" }, { value = "exact", text = "Exact" } }
    option.get = function()
        local out = {}
        for i, entry in ipairs(K.Store().subjects) do
            out[i] = { text = entry.text, mode = entry.exact and "exact" or "contains" }
        end
        return out
    end
    option.add = function(_, text, mode) return MODES[mode] ~= nil and K.Add(MODES[mode], text) end
    option.remove = function(_, text, mode) return MODES[mode] ~= nil and K.Remove(MODES[mode], text) end
    option.setMode = function(_, text, to) return MODES[to] ~= nil and K.SetMode(text, to == "exact") end
    return option
end

ns.RegisterFeature({
    key = "MailKeep",
    title = "Mail Keep",
    intro = {
        text = "Keeps chosen mail in your inbox.",
        icon = "hubMail",
        setup = function()
            local store = ns.MailKeep.Store()
            if #store.senders == 0 and #store.subjects == 0 then return "Set up" end
        end,
        hint = { event = "MAIL_SHOW", text = "Mail Keep can leave chosen mail in your inbox when you open all. Set it up:" },
    },
    description = "Keeps chosen mail out of Open All Mail and TradeSkillMaster's bulk opening.",
    help = "Mail from a listed sender, or with listed text in its subject, stays in your mailbox when you use Open All Mail or"
        .. " TradeSkillMaster's bulk opening. Opening a mail by hand still works. A sender without a realm matches that name on any realm. A subject entry is either Contains (the text anywhere in the subject) or Exact (the whole subject); both ignore case."
        .. " The lists are shared by all your characters. Change them here or with /klh mailkeep.",
    pageTitle = "Mail", pageOrder = 8,
    optional = { "TradeSkillMaster" },
    optionalReason = { TradeSkillMaster = "bulk opening" },
    alwaysOn = true,
    commands = { "mailkeep" },
    enable = function()
        if not commandRegistered then
            commandRegistered = true
            ns.RegisterSlashCommand("mailkeep", Command)
        end
        K.Hook()
    end,
    options = function()
        return {
            on = {
                type = "toggle", order = 1, name = "Keep mail from bulk opening",
                arg = { feature = "MailKeep", key = "on", global = true, default = true },
                desc = "Switch off to let Open All Mail and TradeSkillMaster open every mail again.",
                get = function() return K.On() end,
                set = function(_, v) K.SetOn(v) end,
            },
            senders = ListOption(2, "Keep mail from these senders",
                "A name without a realm matches that character on any realm. Add Name-Realm for one realm only.", "senders", "sender"),
            subjects = ListOption(3, "Keep mail by subject",
                "Contains keeps a mail when its subject contains the text anywhere; Exact only when the whole subject is the text. Both ignore upper and lower case.",
                "subjects"),
        }
    end,
})
