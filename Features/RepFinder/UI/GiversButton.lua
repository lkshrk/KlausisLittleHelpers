local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local WIDTH = 185
local ADD, REMOVE = "Add givers to route", "Remove givers from route"
local NO_PLANNER = "Needs the Turn-in Route, which needs Questie."
local SWITCHED_OFF = "Rep givers are switched off on the Route page."

local function Chosen(id)
    for _, other in ipairs(R.RouteFactions()) do
        if other == id then return true end
    end
    return false
end

local function Plan(fm)
    local id = fm.faction.id
    if Chosen(id) then return "remove", "Takes this faction's givers off the route." end
    local RP = ns.RoutePlanner
    if not (RP and RP.Ready()) then return "blocked", NO_PLANNER end
    if ns.RouteMix and not ns.RouteMix.Enabled("repgivers") then return "blocked", SWITCHED_OFF end
    local stops, unlocated = R.GiverPlan(fm)
    if #stops == 0 then return "blocked", unlocated > 0 and "No map location known." or "No quests to pick up now." end
    return "add", #stops .. " " .. R.UI.Plural(#stops, "giver", "givers") .. " to route"
end

function R.UI.GiversButton(parent, handlers)
    local b
    b = R.UI.Style.Button(parent, { text = ADD, width = WIDTH, template = "UIMenuButtonStretchTemplate",
        tooltip = function(self)
            if not self.fm then return nil end
            local lines = { { left = self.title, gold = true }, { left = self.detail, grey = true } }
            if self.state == "remove" and ns.RouteMix and not ns.RouteMix.Enabled("repgivers") then
                lines[#lines + 1] = { left = SWITCHED_OFF, grey = true }
            end
            if self.state == "add" and InCombatLockdown() then lines[#lines + 1] = { left = "Runs after combat.", grey = true } end
            return lines
        end,
        onClick = function(self)
            if self.state == "add" or self.state == "remove" then R.UI.Call(handlers, "onGivers", self.fm, self.state == "remove") end
        end })
    local label = b:GetFontString()
    if label then label:SetWordWrap(false) end

    function b:Refresh(fm)
        self.fm = fm
        local noQuests = fm and fm.faction.noQuests
        self:SetShown(fm ~= nil and not noQuests)
        if not fm or noQuests then return end
        self.state, self.detail = Plan(fm)
        self.title = self.state == "remove" and REMOVE or ADD
        self:SetText(self.title)
        self:SetActive(self.state ~= "blocked")
    end

    return b
end
