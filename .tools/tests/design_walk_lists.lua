return function(W)
    return {
        controls = W.Allow({
            { "bookRow", "book row, 36 px" },
            { "zoneHeader", "continent header, Layout.HEADER_H" },
            { "close", "the window close button: Blizzard's close template, or EUI's 24 px close glyph while skinned" },
        }),
        highlights = W.Allow({}),
        alphas = W.Allow({ { "skinned:panelColour", "EUI's panel colour carries its own alpha (the facade's 0.9): title bar and hint tile" } }),
        blanks = W.Allow({}),
        meaning = W.Allow({
            { "done:bookRow.icon", "a handed-in book" },
            { "done:header.countIcon", "the header's handed-in count" },
            { "done:zoneHeader.status", "a continent with every book handed in" },
        }),
    }
end
