local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

for _, skinned in ipairs({ false, true }) do
    local fx = Build({ atlases = "all", skinned = skinned })
    local c, P = fx.win.controls, fx.P
    eq(c.rep.template, "UIMenuButtonStretchTemplate", "the Rep control is a stretch button")
    eq(c.favor.template, "UIMenuButtonStretchTemplate", "so is Favor")
    eq(fx.ns.UI.IsSkinnedTab(c.rep), false, "neither is an EUI tab")
    eq(c.rep.pressed, true, "the current mode shows pressed")
    eq(c.favor.pressed, false)
    fx.env.Fire(c.favor, "OnClick")
    eq(P.state.mode, "favor", "a click switches the mode")
    eq(c.favor.pressed, true, "pressed follows the mode")
    eq(c.rep.pressed, false)
    eq(c.arrow:IsShown(), false, "the standing arrow belongs to Rep only")
    fx.env.Fire(c.rep, "OnClick")
    eq(c.rep.pressed, true); eq(c.favor.pressed, false)
    eq(c.arrow:IsShown(), true)
    fx.Done()
end
