local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

for _, themed in ipairs({ false, true }) do
    local fx = Build({ atlases = "all", themed = themed })
    local edges = 0
    for _, c in ipairs(fx.win.controls.target.children) do
        if c.kind == "Texture" and c.layer == "BORDER" and c.colorTexture then
            edges = edges + 1
            eq(c.shown, true, "the target keeps its border")
        end
    end
    eq(edges, 4, "the target host draws its own border")
    fx.Done()
end
