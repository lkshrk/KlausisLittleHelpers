import importlib
import json
import os
import pathlib
import sys
import tempfile
import types
import unittest
from unittest import mock

SCRIPTS = pathlib.Path(__file__).resolve().parents[2] / 'scripts'
sys.path.insert(0, str(SCRIPTS))
maps = importlib.import_module('klhdata.maps')
report = importlib.import_module('klhdata.report')
questions = importlib.import_module('klhdata.questions')
run = importlib.import_module('klhdata.run')
settled = importlib.import_module('klhdata.settled')

AUDIT = (
    "2641 spawns\nzone\tspawns\n\n%s\nzone\tat\tcoarse cells\tspawns\trebound\tplaces\tnames\tids\n"
    "Mulgore\t32, 41\t38\t1\t1\t1\tSeer Wiserunner\tNpc:10\n"
    "Mulgore\t58, 27\t106\t2\t1\t1\tTwizwick; Bob\tNpc:11,Object:12\n"
    "Orgrimmar\t46, 51\t32\t11\t11\t11\tKor'ghan\tNpc:13\n" % maps.UNREACHED
)


class MapsTest(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.root = pathlib.Path(d.name)
        for name in ("scripts/terrain/terrain.py", "scripts/terrain/cities.py",
                     "scripts/terrain/cityheights.py", "scripts/terrain/cityfloor.py",
                     "scripts/rep_quests_readers.py", "Data/ZoneGates.lua",
                     "Data/TaxiPaths.lua", "Data/Teleports.lua", "Data/Maps/Terrain.lua"):
            f = self.root / name
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_text("x")
        self.toc = self.root / "QuestieDB_Forever.toc"
        self.toc.write_text("toc")
        cache = tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        self.calls = []
        self.saves = {}
        self.failing = set()
        self.qfile = self.root / "open-questions.json"
        self.qfile.write_text("[]\n")
        patches = [
            mock.patch.dict(os.environ, {"XDG_CACHE_HOME": cache.name}),
            mock.patch.object(questions, "FILE", self.qfile),
            mock.patch.object(settled, "FILE", self.root / "settled.json"),
            mock.patch.object(maps.paths, "REPO", self.root),
            mock.patch.object(maps.paths, "questie_toc", return_value=self.toc),
            mock.patch.object(maps.builds, "installed", return_value="1.60.1.71542"),
            mock.patch.object(maps.proc, "step", side_effect=self.step),
            mock.patch.object(maps.proc, "capture", return_value=(0, AUDIT)),
            mock.patch.object(maps.compare, "changes", return_value=[]),
        ]
        for p in patches:
            p.start()
            self.addCleanup(p.stop)

    def step(self, group, name, argv, **kw):
        self.calls.append(name)
        self.saves[name] = kw.get("save")
        ok = name not in self.failing
        group.check(name, ok, "")
        return ok

    def run_group(self, **flags):
        rep = report.Report(str(self.root / "out"))
        maps.run(rep, types.SimpleNamespace(**dict(dict(dry_run=False, force=False), **flags)))
        return rep.groups["maps"]

    def test_first_run_runs_both_then_second_skips_both(self):
        self.run_group()
        self.assertEqual(self.calls, ["terrain", "cities"])
        g = self.run_group()
        self.assertEqual(self.calls, ["terrain", "cities"])
        self.assertEqual([s["step"] for s in g.skips], ["terrain", "cities"])

    def test_force_reruns(self):
        self.run_group()
        self.run_group(force=True)
        self.assertEqual(self.calls, ["terrain", "cities"] * 2)

    def test_teleports_change_makes_terrain_due_again(self):
        self.run_group()
        (self.root / "Data" / "Teleports.lua").write_text("changed")
        self.run_group()
        self.assertEqual(self.calls[2], "terrain")

    def test_failed_terrain_is_not_marked_and_skips_cities(self):
        self.failing.add("terrain")
        g = self.run_group()
        self.assertEqual(self.calls, ["terrain"])
        self.assertTrue(g.failed)
        self.assertIn("cities", [s["step"] for s in g.skips])
        self.failing.clear()
        self.run_group()
        self.assertEqual(self.calls, ["terrain", "terrain", "cities"])

    def test_changes_are_reported_when_the_inputs_fail(self):
        change = {"path": "Data/Maps/Terrain.lua", "added": 1, "removed": 1, "header_only": False}
        with mock.patch.object(maps.compare, "changes", return_value=[change]), \
                mock.patch.object(maps.builds, "installed", side_effect=OSError("no client")):
            g = self.run_group()
        self.assertTrue(g.failed)
        self.assertEqual(g.changes, [change])

    def test_failed_cities_is_rerun(self):
        self.failing.add("cities")
        self.run_group()
        self.failing.clear()
        self.run_group()
        self.assertEqual(self.calls, ["terrain", "cities", "cities"])

    def test_unreached_lines_become_one_item_per_zone(self):
        g = self.run_group()
        items = {i["id"]: i for i in g.items}
        self.assertEqual(sorted(items), ["terrain-unreached-mulgore", "terrain-unreached-orgrimmar"])
        mulgore = items["terrain-unreached-mulgore"]
        self.assertEqual(mulgore["subject"], maps.SUBJECT)
        self.assertEqual(mulgore["hint"], "docs/terrain-routing.md")
        self.assertIn("3 quest starter or finisher spawns", mulgore["question"])
        self.assertIn("Bob", mulgore["question"])
        self.assertEqual(mulgore["ids"], [10, 11, 12])
        self.assertIn("npc:11, object:12", mulgore["question"])

    def test_taxi_header_change_keeps_terrain_skipped_but_a_body_change_reruns(self):
        taxi = self.root / "Data" / "TaxiPaths.lua"
        taxi.write_text("local _, ns = ...\n-- Generated by scripts/taxi-data.py from build 1.60.1.1: x\nT = 1\n")
        self.run_group()
        taxi.write_text("local _, ns = ...\n-- Generated by scripts/taxi-data.py from build 1.60.1.2: x\nT = 1\n")
        self.run_group()
        self.assertEqual(self.calls, ["terrain", "cities"])
        taxi.write_text("local _, ns = ...\n-- Generated by scripts/taxi-data.py from build 1.60.1.2: x\nT = 2\n")
        self.run_group()
        self.assertEqual(self.calls[2:], ["terrain"])

    def test_terrain_header_change_keeps_cities_skipped(self):
        terrain = self.root / "Data" / "Maps" / "Terrain.lua"
        terrain.write_text("-- Generated by scripts/terrain/terrain.py from build 1.60.1.1; x\nns.Terrain = {}\n")
        self.run_group()
        terrain.write_text("-- Generated by scripts/terrain/terrain.py from build 1.60.1.2; x\nns.Terrain = {}\n")
        self.run_group()
        self.assertEqual(self.calls, ["terrain", "cities"])
        terrain.write_text("-- Generated by scripts/terrain/terrain.py from build 1.60.1.2; x\nns.Terrain = {1}\n")
        self.run_group()
        self.assertEqual(self.calls[2:], ["cities"])

    def test_settled_spawns_leave_their_rows_out(self):
        settled.add("maps", ["npc:10", "npc:13"], "a real spawn inside a building", "audit 2026-12-19")
        settled.add("maps", ["npc:11"], "only one of the row's spawns", "audit 2026-12-19")
        g = self.run_group()
        items = {i["id"]: i for i in g.items}
        self.assertEqual(sorted(items), ["terrain-unreached-mulgore"])
        self.assertEqual(items["terrain-unreached-mulgore"]["ids"], [12])
        self.assertNotIn("npc:11", items["terrain-unreached-mulgore"]["question"])

    def test_unreadable_settled_list_fails_the_group(self):
        (self.root / "settled.json").write_text("{\"maps\": [{\"id\": 1}]}")
        g = self.run_group()
        self.assertEqual([(c["name"], c["ok"]) for c in g.checks], [("settled list", False)])
        self.assertEqual(self.calls, [])

    def test_cities_inputs_make_cities_due(self):
        for name in ("Data/ZoneGates.lua", "scripts/rep_quests_readers.py"):
            self.run_group()
            self.calls.clear()
            (self.root / name).write_text("changed " + name)
            self.run_group()
            self.assertEqual(self.calls, ["cities"], name)

    def test_stored_questions_reach_the_report(self):
        stored = {"id": "maps-doors", "group": "maps", "kind": "research", "subject": "s",
                  "ids": [], "question": "q", "tried": ["t"], "hint": "h"}
        other = dict(stored, id="rep-x", group="reputation")
        self.qfile.write_text(json.dumps([stored, other]))
        g = self.run_group()
        ids = [i["id"] for i in g.items]
        self.assertIn("maps-doors", ids)
        self.assertNotIn("rep-x", ids)
        self.assertIn("terrain-unreached-mulgore", ids)

    def test_terrain_output_is_saved_beside_the_report(self):
        self.run_group()
        self.assertEqual(self.saves["terrain"], self.root / "out" / "terrain-report.txt")
        self.assertIsNone(self.saves["cities"])

    def test_dry_run_runs_nothing(self):
        rep = report.Report(str(self.root / "out"))
        maps.run(rep, types.SimpleNamespace(dry_run=True, force=False))
        self.assertEqual(self.calls, [])
        self.assertEqual(len(rep.groups["maps"].skips), 3)


class StepSaveTest(unittest.TestCase):
    def test_save_keeps_the_whole_output_and_names_it(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        out = pathlib.Path(d.name) / "r" / "terrain-report.txt"
        lines = "\n".join("line %d" % i for i in range(100))
        g = report.Report(d.name).group("maps")
        with mock.patch.object(run, "capture", return_value=(0, lines)):
            self.assertTrue(run.step(g, "terrain", ["x"], save=out))
        self.assertEqual(out.read_text(), lines)
        tail = g.checks[0]["tail"]
        self.assertTrue(tail.startswith("full output: %s\n" % out))
        self.assertNotIn("line 0\n", tail)
        self.assertIn("line 99", tail)


if __name__ == "__main__":
    unittest.main()
