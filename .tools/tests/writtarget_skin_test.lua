local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

local function Edges(host)
    local out = {}
    for _, c in ipairs(host.children) do
        if c.kind == "Texture" and c.layer == "BORDER" and c.colorTexture then out[#out + 1] = c end
    end
    return out
end

do
    local fx = Build({ atlases = "all" })
    local host = fx.win.controls.target
    eq(#Edges(host), 4, "the target host draws its own border")
    for _, e in ipairs(Edges(host)) do eq(e.shown, true, "an unskinned target keeps its border") end
    fx.Done()
end

do
    local fx = Build({ atlases = "all", skinned = true })
    local host = fx.win.controls.target
    eq(#Edges(host), 4)
    for _, e in ipairs(Edges(host)) do eq(e.shown, false, "the EUI button skin replaces the target border") end
    fx.Done()
end
