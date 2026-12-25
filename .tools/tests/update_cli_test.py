import importlib
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import types
import unittest
from unittest import mock

SCRIPTS = pathlib.Path(__file__).resolve().parents[2] / 'scripts'
sys.path.insert(0, str(SCRIPTS))
client = importlib.import_module('klhdata.client')
report = importlib.import_module('klhdata.report')
wago = importlib.import_module('klhdata.wago')
builds = importlib.import_module('klhdata.builds')

BUILD_INFO = (
    "Branch!STRING:0|Active!DEC:1|Build Key!HEX:16|CDN Key!HEX:16|Version!STRING:0"
    "|KeyRing!HEX:16|Product!STRING:0\n"
    "us|1|aaaa|bbbb|%s|cccc|wow\n"
    "us|1|dddd|eeee|%s|ffff|wowf\n"
)


def fixture(case, retail="12.1.7.71586", forever="1.60.1.71542"):
    d = tempfile.TemporaryDirectory()
    case.addCleanup(d.cleanup)
    root = pathlib.Path(d.name)
    (root / ".build.info").write_text(BUILD_INFO % (retail, forever))
    toc = root / "_forever_" / "Interface" / "AddOns" / "QuestieDB"
    toc.mkdir(parents=True)
    (toc / "QuestieDB_Forever.toc").write_text("## Version: 1.1.15\n")
    return root


class DetectTest(unittest.TestCase):
    def test_detect_prints_report_with_provenance(self):
        recorded = json.loads((SCRIPTS / "data" / "sources.json").read_text())
        root = fixture(self, recorded["retail"], recorded["forever"])
        cache = tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        env = dict(os.environ, WOW_ROOT=str(root), WOW_DIR=str(root), XDG_CACHE_HOME=cache.name)
        proc = subprocess.run([sys.executable, "-I", str(SCRIPTS / "update.py"), "detect"],
                              env=env, text=True, capture_output=True)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        last = proc.stdout.strip().splitlines()[-1]
        self.assertTrue(last.startswith("report: "))
        data = json.loads((pathlib.Path(last[8:]).parent / "report.json").read_text())
        tails = {c["name"]: c["tail"] for c in data["detect"]["checks"]}
        self.assertIn("forever: " + recorded["forever"], tails["provenance"])
        self.assertIn("questie: 1.1.15", tails["provenance"])
        diff = tails["differences to sources.json"]
        self.assertNotIn("forever:", diff)
        self.assertNotIn("retail:", diff)

    def test_icons_merge_parses_and_fails_on_a_missing_journal(self):
        cache = tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        env = dict(os.environ, XDG_CACHE_HOME=cache.name)
        proc = subprocess.run([sys.executable, "-I", str(SCRIPTS / "update.py"),
                               "icons", "merge", "/nonexistent/tags.jsonl"], env=env, text=True,
                              capture_output=True)
        self.assertEqual(proc.returncode, 1, proc.stderr)
        last = proc.stdout.strip().splitlines()[-1]
        self.assertTrue(last.startswith("report: "))
        data = json.loads((pathlib.Path(last[8:]).parent / "report.json").read_text())
        self.assertFalse(data["icons"]["checks"][0]["ok"])

    def test_stray_argument_is_rejected(self):
        cache = tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        env = dict(os.environ, XDG_CACHE_HOME=cache.name)
        proc = subprocess.run([sys.executable, "-I", str(SCRIPTS / "update.py"), "quests", "foo"],
                              env=env, text=True, capture_output=True)
        self.assertNotEqual(proc.returncode, 0)

    def test_report_append_replaces_group(self):
        cache = tempfile.TemporaryDirectory()
        out = tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        self.addCleanup(out.cleanup)
        env = dict(os.environ, XDG_CACHE_HOME=cache.name)
        pre = report.Report(out.name)
        pre.group("icons").check("stale", False, "old")
        pre.group("other").check("keep", True, "")
        pre.write()
        cmd = [sys.executable, "-I", str(SCRIPTS / "update.py"), "icons", "--dry-run", "--report", out.name]
        for _ in range(2):
            proc = subprocess.run(cmd, env=env, text=True, capture_output=True)
            self.assertEqual(proc.returncode, 0, proc.stdout)
        data = json.loads((pathlib.Path(out.name) / "report.json").read_text())
        self.assertEqual(data["icons"]["checks"], [])
        self.assertEqual(len(data["icons"]["skips"]), 7)
        self.assertEqual(len(data["other"]["checks"]), 1)


class ClientTest(unittest.TestCase):
    def run_client(self, installed, recorded, step_ok=None, dry=False, tables=None, cache=None):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        if cache is None:
            cache = pathlib.Path(d.name) / "cache"
            (cache / "klh" / "foreverdb" / "1.60.1.71542" / "items-detail").mkdir(parents=True)
            (cache / "klh" / "foreverdb" / "current.json").write_text(json.dumps({"build": "1.60.1.71542", "complete": True}))
        rep = report.Report(d.name)
        calls = []

        def step(group, name, argv, **kw):
            calls.append((name, argv))
            ok = step_ok(name) if step_ok else True
            group.check(name, ok, "")
            return ok

        fetched = []

        def fake_tables(build, names, **kw):
            fetched.append(build)
            if tables:
                tables(build)
            return pathlib.Path("/nonexistent/%s" % build)

        sources = dict(recorded, questie="1.1.15")
        with mock.patch.dict(os.environ, {"XDG_CACHE_HOME": str(cache)}), \
                mock.patch.object(client.builds, "installed",
                               side_effect=lambda p, *a: installed[p]), \
                mock.patch.object(client.builds, "load_sources", return_value=sources), \
                mock.patch.object(client.wago, "tables", side_effect=fake_tables), \
                mock.patch.object(client.proc, "step", side_effect=step), \
                mock.patch.object(client.compare, "changes", return_value=[]):
            client.run(rep, types.SimpleNamespace(dry_run=dry))
        return rep.groups["client"], calls, fetched

    def test_runs_five_steps_in_order(self):
        g, calls, fetched = self.run_client(
            {"wowf": "1.60.1.71542", "wow": "12.1.7.71586"},
            {"forever": "1.60.1.71542", "retail": "12.1.7.71586"})
        self.assertEqual([c[0] for c in calls], [
            "recipes", "taxi", "icon names forever", "icon names retail", "icon search lower"])
        self.assertEqual(fetched, ["1.60.1.71542", "12.1.7.71586"])
        self.assertFalse(g.failed)
        self.assertEqual(g.used, {"forever": "1.60.1.71542", "retail": "12.1.7.71586"})

    def test_recipes_read_the_foreverdb_items_of_its_own_build(self):
        cache = tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        installed = {"wowf": "1.60.1.71542", "wow": "12.1.7.71586"}
        recorded = {"forever": "1.60.1.71542", "retail": "12.1.7.71586"}
        root = pathlib.Path(cache.name) / "klh" / "foreverdb"
        g, calls, _ = self.run_client(installed, recorded, cache=cache.name)
        self.assertNotIn("--items", calls[0][1], "no ForeverDB cache")
        self.assertTrue(g.failed, "and the report says so")
        items = root / "1.60.1.71346" / "items-detail"
        items.mkdir(parents=True)
        (root / "current.json").write_text(json.dumps({"build": "1.60.1.71346", "complete": True}))
        g, calls, _ = self.run_client(installed, recorded, cache=cache.name)
        self.assertEqual(calls[0][1][-2:], ["--items", str(items)], "ForeverDB's build, not the client's")
        self.assertFalse(g.failed)

    def test_stops_after_failing_step(self):
        g, calls, _ = self.run_client(
            {"wowf": "1.60.1.71542", "wow": "12.1.7.71586"},
            {"forever": "1.60.1.71542", "retail": "12.1.7.71586"},
            step_ok=lambda n: n != "taxi")
        self.assertEqual([c[0] for c in calls], ["recipes", "taxi"])
        self.assertTrue(g.failed)
        self.assertEqual(g.used, {})

    def test_older_installed_build_uses_recorded(self):
        g, calls, fetched = self.run_client(
            {"wowf": "1.60.1.71542", "wow": "12.1.7.71423"},
            {"forever": "1.60.1.71542", "retail": "12.1.7.71586"})
        self.assertEqual(fetched, ["1.60.1.71542", "12.1.7.71586"])
        retail = dict(calls)["icon names retail"]
        self.assertIn("12.1.7.71586", retail)
        note = [c for c in g.checks if c["name"] == "retail build"]
        self.assertTrue(note and note[0]["ok"] and "71423" in note[0]["tail"])

    def test_newer_installed_build_is_used(self):
        _, _, fetched = self.run_client(
            {"wowf": "1.60.1.71600", "wow": "12.1.7.71586"},
            {"forever": "1.60.1.71542", "retail": "12.1.7.71586"})
        self.assertEqual(fetched[0], "1.60.1.71600")

    def test_missing_build_on_wago_fails(self):
        def boom(build):
            raise FileNotFoundError("x")
        g, calls, _ = self.run_client(
            {"wowf": "1.60.1.71542", "wow": "12.1.7.71586"},
            {"forever": "1.60.1.71542", "retail": "12.1.7.71586"}, tables=boom)
        self.assertEqual(calls, [])
        self.assertTrue(g.failed)
        self.assertIn("wago.tools has no tables for build 1.60.1.71542", g.checks[-1]["tail"])

    def test_oserror_on_download_is_a_failed_check(self):
        def boom(build):
            raise OSError("disk full")
        g, calls, _ = self.run_client(
            {"wowf": "1.60.1.71542", "wow": "12.1.7.71586"},
            {"forever": "1.60.1.71542", "retail": "12.1.7.71586"}, tables=boom)
        self.assertEqual(calls, [])
        self.assertIn("disk full", g.checks[-1]["tail"])

    def test_dry_run_runs_nothing(self):
        g, calls, fetched = self.run_client(
            {"wowf": "1.60.1.71542", "wow": "12.1.7.71586"},
            {"forever": "1.60.1.71542", "retail": "12.1.7.71586"}, dry=True)
        self.assertEqual((calls, fetched), ([], []))
        self.assertEqual(g.changes, [])
        self.assertEqual(len(g.skips), 5)


if __name__ == "__main__":
    unittest.main()
