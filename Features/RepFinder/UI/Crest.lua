local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local SIZE, ICON = 60, 40
local FILL_ATLAS = "ui-journeys-renown-radial-fill"
local SECONDS = 100
local GREY = 0.5

local function ShowPercent(cd, frac)
    if type(_G.CooldownFrame_SetDisplayAsPercentage) == "function" then
        _G.CooldownFrame_SetDisplayAsPercentage(cd, frac)
    else
        cd:Pause()
        cd:SetCooldown((_G.GetTime and _G.GetTime() or 0) - SECONDS * frac, SECONDS)
    end
end

local function Mask(crest)
    if not (crest.CreateMaskTexture and crest.icon.AddMaskTexture) then return end
    local mask = crest:CreateMaskTexture()
    mask:SetAllPoints(crest.icon)
    if UI.Textures.Apply(mask, "circleMask") then crest.icon:AddMaskTexture(mask) end
    crest.mask = mask
end

function R.UI.Crest(parent)
    local crest = CreateFrame("Frame", nil, parent)
    crest:SetSize(SIZE, SIZE)
    crest.icon = crest:CreateTexture(nil, "OVERLAY")
    crest.icon:SetDrawLayer("OVERLAY", 0)
    crest.icon:SetSize(ICON, ICON)
    crest.icon:SetPoint("CENTER", crest, "CENTER", 0, 0)
    UI.Textures.CropIcon(crest.icon)
    Mask(crest)
    crest.ring = crest:CreateTexture(nil, "OVERLAY")
    crest.ring:SetDrawLayer("OVERLAY", 1)
    crest.ring:SetSize(SIZE, SIZE)
    crest.ring:SetPoint("CENTER", crest, "CENTER", 0, 0)
    crest.ring:SetShown(UI.Textures.Apply(crest.ring, "renownRing"))
    crest.swipe = CreateFrame("Cooldown", nil, crest)
    crest.swipe:SetAllPoints()
    crest.swipe:SetFrameLevel(crest:GetFrameLevel() + 5)
    crest.swipe:SetReverse(true)
    crest.swipe:SetHideCountdownNumbers(true)
    crest.swipe:SetRotation(math.pi)
    crest.swipe:SetDrawEdge(false)
    crest.swipe:SetDrawBling(false)

    function crest:Set(icon, frac, r, g, b, completed)
        self.icon:SetTexture(icon)
        self.frac = math.max(0, math.min(1, tonumber(frac) or 0))
        local api = _G.C_Texture
        local info = api and api.GetAtlasInfo and api.GetAtlasInfo(FILL_ATLAS)
        local file = info and (info.file or info.filename)
        self.swipe:SetShown(file ~= nil)
        if not file then return end
        self.swipe:SetSwipeTexture(file)
        self.swipe:SetSwipeColor(completed and GREY or r, completed and GREY or g, completed and GREY or b, 1)
        self.swipe:SetTexCoordRange({ x = info.leftTexCoord, y = info.topTexCoord }, { x = info.rightTexCoord, y = info.bottomTexCoord })
        ShowPercent(self.swipe, self.frac)
    end

    return crest
end
