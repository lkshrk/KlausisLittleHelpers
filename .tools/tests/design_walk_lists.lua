return function(W)
    local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
    return {
        controls = W.Allow(HUB.Join({
            { "bookRow", "book row, 36 px" },
            { "twoLineRow", "reward summary row, 36 px" },
            { "zoneHeader", "continent header, Layout.HEADER_H" },
        }, HUB.controls)),
        highlights = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar and hint tile" } }),
        blanks = W.Allow({}),
        meaning = W.Allow({
            { "done:bookRow.icon", "a handed-in book" },
            { "done:twoLineRow.icon", "a claimed reward" },
            { "done:zoneHeader.status", "a continent with every book handed in" },
            { "done:lines[].doneIcon", "a rail count whose section is complete (Books)" },
        }),
    }
end
