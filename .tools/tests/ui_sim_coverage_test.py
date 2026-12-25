import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("coverage", ROOT / "scripts" / "ui-sim-coverage.py")
C = importlib.util.module_from_spec(spec)
spec.loader.exec_module(C)

assert C.is_ui("Features/Books/UI/Header.lua", "")
assert C.is_ui("Features/New/New.lua", 'local b = CreateFrame("Button", nil, parent)'), "a file that builds controls is UI wherever it sits"
assert C.is_ui("Features/New/New.lua", "local p = UI.Panel(page, {})"), "so is one built from KLH's own components"
assert C.is_ui("Features/New/New.lua", 'S.Text(row, "body")')
assert not C.is_ui("Features/New/New.lua", "UI.Defer(key, fn) UI.FormatNumber(3)"), "helpers alone are not UI"
assert not C.is_ui("Features/New/New.lua", 'local f = CreateFrame("Frame")'), "an event frame is not UI"

log = "KLHRAN KlausisLittleHelpers/Core/UI/Style.lua:24\nKLHRAN KlausisLittleHelpers_BossNotes/UI/Page.lua:7\n"
assert C.ran(log) == {"Core/UI/Style.lua": {24}, "Features/BossNotes/UI/Page.lua": {7}}, C.ran(log)
assert 24 in C.functions("Core/UI/Style.lua")

gap = {"A.lua": (("forever",), "why")}
assert C.problems({"New.lua": 0.0}, "forever", {}), "a new UI file no test uses must fail"
assert not C.problems({"New.lua": 0.5}, "forever", {})
assert not C.problems({"A.lua": 0.1}, "forever", gap)
assert C.problems({"A.lua": 0.1}, "retail", gap), "an exception counts only for its client"
assert C.problems({"A.lua": 0.9}, "forever", gap), "a covered file must lose its exception"
assert C.problems({}, "forever", gap), "an exception for a missing file must go"
# Lua keeps the last 52 characters of a long path; "Helpers/" must survive for the error filters.
modules = {path.parent for path in C.ROOT.glob("*/*/*.toc")}
long = [path for path in (path.relative_to(C.ROOT) for folder in ("Core", "Data", "Features") for path in (C.ROOT / folder).rglob("*.lua"))
        if len(str(path)) > 52 - len("Helpers/") and not any(C.ROOT / parent in modules for parent in path.parents)]
assert not long, f"paths too long for the simulator's error filters: {long}"

print("ui_sim_coverage_test: ok")
