return function(W)
    local HUB = assert(loadfile(".tools/tests/hub_walk_lists.lua"))()
    return {
        controls = W.Allow(HUB.Join({
            { "bookRow", "book row, 36 px" },
            { "twoLineRow", "reward summary row, 36 px" },
            { "zoneHeader", "continent header, Layout.HEADER_H" },
        }, HUB.controls)),
        blanks = W.Allow({}),
        meaning = W.Allow({
            { "done:bookRow.icon", "a handed-in book" },
            { "done:twoLineRow.icon", "a claimed reward" },
            { "done:zoneHeader.status", "a continent with every book handed in" },
            { "done:lines[].doneIcon", "a rail count whose section is complete (Books)" },
        }),
    }
end
