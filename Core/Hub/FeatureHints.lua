local _, ns = ...
local Features = ns.HubFeatures

local frame

function Features.InGroupInstance(kinds)
    local _, kind = _G.IsInInstance()
    return kinds[ns.Plain.Text(kind) or ""] == true
end

local function Pending(spec, store)
    local hint = spec.intro and spec.intro.hint
    if hint and not store.hinted[spec.key] and ns.Relevant(spec) and Features.State(spec).group == "needs" then return hint end
end

function Features.OnEvent(event)
    local store = Features.Store()
    for _, key in ipairs(ns.featureOrder) do
        local hint = Pending(ns.features[key], store)
        if hint and hint.event == event and (not hint.when or hint.when()) then
            store.hinted[key] = true
            ns.Print(hint.text .. " /klh features")
            break
        end
    end
    Features.WatchHints()
end

--- Listens only to the events of hints still to come; without any there is no frame. A feature in use needs no hint later.
function Features.WatchHints()
    local store = Features.Store()
    if frame then frame:UnregisterAllEvents() end
    for _, key in ipairs(ns.featureOrder) do
        local spec = ns.features[key]
        if spec.intro and spec.intro.hint and Features.State(spec).group == "ready" then store.hinted[key] = true end
        local hint = Pending(spec, store)
        if hint then
            if not frame then
                frame = CreateFrame("Frame")
                frame:SetScript("OnEvent", function(_, event) ns.Hub.Call(Features.OnEvent, event) end)
            end
            frame:RegisterEvent(hint.event)
        end
    end
end
