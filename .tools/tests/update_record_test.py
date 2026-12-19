import importlib
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

SCRIPTS = pathlib.Path(__file__).resolve().parents[2] / 'scripts'
sys.path.insert(0, str(SCRIPTS))
record = importlib.import_module('klhdata.record')
report = importlib.import_module('klhdata.report')
builds = importlib.import_module('klhdata.builds')

BEFORE = {"forever": "1.60.1.71542", "retail": "12.1.7.71586", "questie": "1.1.15",
          "foreverdb": "1.60.1.71346", "att": None}


class RecordTest(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.root = pathlib.Path(d.name)
        self.sources = self.root / "sources.json"
        self.sources.write_text(json.dumps(BEFORE))
        p = mock.patch.object(builds, "SOURCES", self.sources)
        p.start()
        self.addCleanup(p.stop)
        self.rep = report.Report(self.root / "report")

    def saved(self):
        return json.loads(self.sources.read_text())

    def worked(self, name, ok=True, **used):
        g = self.rep.group(name)
        g.check("step", ok, "")
        g.used.update(used)
        return g

    def test_client_writes_the_builds_it_used(self):
        self.worked("client", forever="1.60.1.71600", retail="12.1.7.71700")
        self.assertEqual(record.run(self.rep, "client"), 0)
        self.assertEqual(self.saved(), dict(BEFORE, forever="1.60.1.71600", retail="12.1.7.71700"))

    def test_failed_group_is_refused_and_writes_nothing(self):
        self.worked("client", ok=False, forever="1.60.1.71600")
        self.assertEqual(record.run(self.rep, "client"), 1)
        self.assertEqual(self.saved(), BEFORE)
        check = self.rep.groups["record"].checks[-1]
        self.assertFalse(check["ok"])
        self.assertIn("failed checks (step)", check["tail"])

    def test_missing_group_is_refused(self):
        self.assertEqual(record.run(self.rep, "maps"), 1)
        self.assertEqual(self.saved(), BEFORE)

    def test_reputation_writes_foreverdb_att_and_questie(self):
        self.worked("quests", questie="1.1.16")
        self.worked("reputation", foreverdb="1.60.1.71600", att="abc", questie="1.1.16")
        self.assertEqual(record.run(self.rep, "reputation"), 0)
        self.assertEqual(self.saved(), dict(BEFORE, foreverdb="1.60.1.71600", att="abc",
                                            questie="1.1.16"))

    def last_tail(self):
        return self.rep.groups["record"].checks[-1]["tail"]

    def test_quests_never_writes_questie(self):
        self.worked("quests", questie="1.1.16")
        self.worked("reputation", questie="1.1.16")
        self.assertEqual(record.run(self.rep, "quests"), 0)
        self.assertEqual(self.saved(), BEFORE)
        self.assertEqual(self.last_tail(),
                         "nothing to record: questie is recorded with the reputation group")

    def test_reputation_without_a_diff_keeps_questie(self):
        self.worked("quests", questie="1.1.16")
        self.worked("reputation", att="abc")
        self.assertEqual(record.run(self.rep, "reputation"), 0)
        self.assertEqual(self.saved(), dict(BEFORE, att="abc"))

    def test_failed_reputation_keeps_questie(self):
        self.worked("reputation", ok=False, questie="1.1.16")
        self.assertEqual(record.run(self.rep, "reputation"), 1)
        self.assertEqual(self.saved(), BEFORE)

    def test_group_that_noted_nothing_says_which_keys(self):
        self.worked("client")
        self.assertEqual(record.run(self.rep, "client"), 0)
        self.assertEqual(self.last_tail(),
                         "nothing to record: the client group noted none of forever, retail")

    def test_skipped_foreverdb_keeps_the_recorded_build(self):
        self.worked("reputation", att="abc")
        record.run(self.rep, "reputation")
        self.assertEqual(self.saved()["foreverdb"], BEFORE["foreverdb"])

    def test_a_second_record_replaces_the_first_for_that_group(self):
        g = self.worked("client", ok=False, forever="1.60.1.71600")
        record.run(self.rep, "client")
        g.checks = [{"name": "step", "ok": True, "tail": ""}]
        self.worked("maps")
        record.run(self.rep, "maps")
        self.assertEqual(record.run(self.rep, "client"), 0)
        self.assertEqual([(c["name"], c["ok"]) for c in self.rep.groups["record"].checks],
                         [("sources.json maps", True), ("sources.json client", True)])

    def test_sources_are_written_through_a_temp_file(self):
        self.worked("client", forever="1.60.1.71600")
        with mock.patch.object(builds.paths.os, "replace", wraps=builds.paths.os.replace) as rep:
            record.run(self.rep, "client")
        self.assertEqual(rep.call_args[0][1], self.sources)
        self.assertEqual(sorted(p.name for p in self.root.iterdir()), ["sources.json"])

    def test_maps_and_icons_record_nothing(self):
        for name in ("maps", "icons"):
            self.worked(name)
            self.assertEqual(record.run(self.rep, name), 0)
            self.assertEqual(self.last_tail(),
                             "nothing to record: %s owns no key in sources.json" % name)
        self.assertEqual(self.saved(), BEFORE)


class CliTest(unittest.TestCase):
    def run_tool(self, *argv):
        cache = tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        env = dict(os.environ, XDG_CACHE_HOME=cache.name)
        return subprocess.run([sys.executable, "-I", str(SCRIPTS / "update.py")] + list(argv),
                              env=env, text=True, capture_output=True)

    def test_record_needs_a_group_and_a_report(self):
        self.assertEqual(self.run_tool("record", "client").returncode, 2)
        self.assertEqual(self.run_tool("record", "nope", "--report", "/tmp/x").returncode, 2)

    def test_record_of_a_failed_group_exits_1(self):
        out = tempfile.TemporaryDirectory()
        self.addCleanup(out.cleanup)
        pre = report.Report(out.name)
        pre.group("client").check("recipes", False, "boom")
        pre.write()
        proc = self.run_tool("record", "client", "--report", out.name)
        self.assertEqual(proc.returncode, 1, proc.stdout + proc.stderr)
        data = json.loads((pathlib.Path(out.name) / "report.json").read_text())
        self.assertFalse(data["record"]["checks"][0]["ok"])
        self.assertEqual(len(data["client"]["checks"]), 1)

    def test_icons_merge_into_a_report_keeps_the_icons_group(self):
        out = tempfile.TemporaryDirectory()
        self.addCleanup(out.cleanup)
        pre = report.Report(out.name)
        g = pre.group("icons")
        g.check("icon catalog", True, "")
        g.item(id="icons-encrypted", group="icons", kind="research", subject="s", ids=[1],
               question="q", tried=[], hint="h")
        pre.write()
        self.run_tool("icons", "merge", "/nonexistent/tags.jsonl", "--report", out.name)
        data = json.loads((pathlib.Path(out.name) / "report.json").read_text())["icons"]
        self.assertEqual([c["name"] for c in data["checks"]], ["icon catalog", "icon tag merge"])
        self.assertEqual([i["id"] for i in data["items"]], ["icons-encrypted"])


if __name__ == "__main__":
    unittest.main()
