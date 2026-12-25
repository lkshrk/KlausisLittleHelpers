import contextlib
import importlib.util
import io
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("lint", ROOT / "scripts" / "ui-sim-lint.py")
L = importlib.util.module_from_spec(spec)
spec.loader.exec_module(L)


def frame(name="KLHHubWindow"):
    return ["1", "0", "0", "F", "Frame", "0", "0", "900", "500", "1", name]


def text(words, x=20, y=400, width=200, needs=100, alpha=1):
    return ["0", "1", "0", "T", "LEFT", x, y, width, 12, alpha, words, min(needs, width), needs, 12, 12]


def texture(name, x=20, y=300, width=20, height=20, alpha=1):
    return ["0", "1", "0", "X", "ARTWORK", x, y, width, height, alpha, name]


def problems(*rows, extra="", picture=True):
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / "page.log"
        lines = ["x [FontString] a text=\"" + "\\t".join(str(cell) for cell in row) + "\" font=" for row in (frame(), *rows)]
        path.write_text("\n".join(lines) + "\n" + extra)
        if picture:
            path.with_suffix(".png").write_bytes(b"")
        return L.store_problems(path)


def finds(what, *rows, **more):
    found = problems(*rows, **more)
    assert any(what in problem for problem in found), (what, found)


good = (text("Flask of the Titans"), texture("134414"))
assert problems(*good) == [], problems(*good)
finds("cut-off text", text("A very long name", width=60, needs=120))
finds("squashed text", text("A wrapped line", width=8, needs=240))
finds("text overlap", text("One"), text("Two", x=40))
finds("outside the window", text("Lost", x=950))
finds("two parallel lines", texture("line", y=300, width=200, height=1), texture("line", y=305, width=200, height=1))
finds("missing icon", texture("134400"))
finds("missing icon", texture("Interface\\\\Icons\\\\INV_Misc_QuestionMark"))
finds("placeholder text", text("Unknown"))
finds("placeholder text", text("Sail to ?"))
finds("placeholder text", text("Item 13510"))
finds("items.lua: 13510", texture("134400"), extra="KLHITEM 13510\n")
assert problems(*good, extra="KLHITEM 13510\n") == [], "an item that is not drawn does not count"
finds("error in the log", *good, extra="Lua error: ...KlausisLittleHelpers/Core/UI.lua:5: broken\n")
finds("error in the log", *good, extra="Lua error: (string):298: attempt to index a nil value\n")
finds("no picture", *good, picture=False)
assert problems(texture("134400", alpha=0), text("Unknown", alpha=0)) == [], "hidden parts do not count"
assert problems(*good, extra="Lua error: .../AddOns/Blizzard_X/SecureHelper.lua:74: assertion failed!\n") == [], "Blizzard's own errors do not count"
finds("another window is on the picture: Setup", *good, extra="KLHFOREIGN Setup\n")

finds("error in the log", *good, extra="KLHERROR .../Helpers/Core/UI.lua:1: late\n")
with tempfile.TemporaryDirectory() as folder:
    bad, fine = Path(folder) / "bad.log", Path(folder) / "fine.log"
    line = "x [FontString] a text=\"" + "\\t".join(str(cell) for cell in frame()) + "\" font=\n"
    bad.write_text(line + "KLHFOREIGN Other\n")
    fine.write_text(line)
    for log in (bad, fine):
        log.with_suffix(".png").write_bytes(b"")
    with contextlib.redirect_stdout(io.StringIO()):
        assert L.main(["--strict", str(fine)]) == 0, "a clean picture passes"
        assert L.main(["--strict", str(fine), str(bad)]) == 1, "one finding fails the strict run"
        assert L.main([str(bad)]) == 0, "without --strict it only reports"

print("ui_sim_lint_test: ok")
