import importlib
import pathlib
import re
import sys
import tempfile
import unittest
from unittest import mock

SCRIPTS = pathlib.Path(__file__).resolve().parents[2] / 'scripts'
sys.path.insert(0, str(SCRIPTS))
checks = importlib.import_module('klhdata.checks')
report = importlib.import_module('klhdata.report')
update = importlib.import_module('update')

PIN = re.search(r"eq\(tagged, (\d+)", (pathlib.Path(__file__).parent / "icon_search_test.lua").read_text()).group(1)
OUT = (
    "FAIL .tools/tests/icon_search_test.lua: visual catalog coverage: 33400 ~= " + PIN + "\n"
    "FAIL .tools/tests/other_test.lua: something: 1 ~= 2\n"
    "2 failure(s), 900 assertions passed\n"
)
PIN_ONLY = (
    "FAIL .tools/tests/icon_search_test.lua: visual catalog coverage: 33400 ~= " + PIN + "\n"
    "1 failure(s), 900 assertions passed\n"
)


def rep():
    d = tempfile.TemporaryDirectory()
    return d, report.Report(d.name)


class ChecksTest(unittest.TestCase):
    def run_checks(self, code, out):
        d, r = rep()
        self.addCleanup(d.cleanup)
        with mock.patch.object(checks.runner, "capture", return_value=(code, out)) as cap:
            checks.run(r)
        self.assertEqual(cap.call_args.kwargs["timeout"], 1800)
        return r.groups["checks"]

    def test_pinned_failure_is_an_item_and_the_other_a_failed_check(self):
        g = self.run_checks(1, OUT)
        self.assertEqual([i["id"] for i in g.items],
                         ["pin-tools-tests-icon-search-test-lua-tagged-icons"])
        self.assertIn(PIN, g.items[0]["question"])
        self.assertIn("33400", g.items[0]["question"])
        failed = [c for c in g.checks if not c["ok"]]
        self.assertEqual(len(failed), 1)
        self.assertIn("other_test.lua", failed[0]["tail"])

    def test_only_a_pin_failing_fails_the_group_and_names_the_pins(self):
        g = self.run_checks(1, PIN_ONLY)
        self.assertEqual(len(g.items), 1)
        self.assertTrue(g.failed)
        self.assertIn("1 count pin(s) differ", g.checks[0]["tail"])

    def test_pin_plus_luacheck_keeps_both(self):
        g = self.run_checks(1, PIN_ONLY + "luacheck: 3 warnings\n")
        self.assertEqual(len(g.items), 1)
        self.assertTrue(g.failed)
        self.assertIn("luacheck", g.checks[0]["tail"])

    def test_a_pin_needs_its_message_too(self):
        g = self.run_checks(1, "FAIL .tools/tests/icon_search_test.lua: other: 1 ~= " + PIN + "\n")
        self.assertEqual(g.items, [])
        self.assertTrue(g.failed)

    def test_failure_without_fail_lines_is_failed(self):
        g = self.run_checks(1, "luacheck: 3 warnings\n")
        self.assertTrue(g.failed)

    def test_clean_run_has_no_items_from_failures(self):
        g = self.run_checks(0, "PASS 5 files\n")
        self.assertFalse(g.failed)

    def test_doc_pins_match_the_data_files(self):
        for pin in checks.PINS:
            if "source" in pin:
                text = (checks.paths.REPO / pin["file"]).read_text()
                self.assertTrue(__import__("re").search(pin["pattern"], text), pin["what"])

    def test_every_pattern_matches_its_file(self):
        for pin in checks.PINS:
            text = (checks.paths.REPO / pin["file"]).read_text()
            self.assertTrue(__import__("re").search(pin["pattern"], text), pin["file"])


class AllTest(unittest.TestCase):
    def run_all(self, boom=None):
        calls = []

        def fake(name):
            def fn(r, a):
                calls.append(name)
                if name == boom:
                    raise RuntimeError("broken " + name)
            return fn

        d, r = rep()
        self.addCleanup(d.cleanup)
        groups = {n: fake(n) for n in update.GROUPS}
        args = mock.Mock(command="all", skip=[])
        with mock.patch.dict(update.GROUPS, groups), \
                mock.patch.object(update, "detect", fake("detect")), \
                mock.patch.object(update.checks, "run", lambda rr: calls.append("checks")):
            update.dispatch(r, args)
        return calls, r

    def test_order(self):
        calls, _ = self.run_all()
        self.assertEqual(calls, ["detect", "client", "quests", "reputation", "maps",
                                 "icons", "checks"])

    def test_a_raising_group_stops_only_itself(self):
        calls, r = self.run_all("quests")
        self.assertEqual(calls[-1], "checks")
        self.assertIn("maps", calls)
        self.assertTrue(r.groups["quests"].failed)
        self.assertIn("broken quests", r.groups["quests"].checks[0]["tail"])

    def test_all_drops_a_stale_record_failure(self):
        d, r = rep()
        self.addCleanup(d.cleanup)
        r.group("record").check("sources.json client", False, "old refusal")
        with mock.patch.dict(update.GROUPS, {n: lambda rr, a: None for n in update.GROUPS}), \
                mock.patch.object(update, "detect", lambda rr, a: None), \
                mock.patch.object(update.checks, "run", lambda rr: None):
            update.dispatch(r, mock.Mock(command="all", skip=[]))
        self.assertNotIn("record", r.groups)

    def test_a_raising_single_group_is_a_failed_check(self):
        d, r = rep()
        self.addCleanup(d.cleanup)
        r.group("maps").check("old", True, "")

        def boom(rr, a):
            rr.group("maps").check("terrain", True, "")
            raise RuntimeError("broken maps")
        with mock.patch.dict(update.GROUPS, {"maps": boom}):
            update.dispatch(r, mock.Mock(command="maps", rest=[]))
        self.assertEqual([c["name"] for c in r.groups["maps"].checks], ["terrain", "group raised"])
        self.assertIn("broken maps", r.groups["maps"].checks[-1]["tail"])

    def test_a_raising_icons_merge_keeps_the_group(self):
        d, r = rep()
        self.addCleanup(d.cleanup)
        r.group("icons").check("icon catalog", True, "")

        def boom(rr, a):
            raise RuntimeError("broken merge")
        with mock.patch.dict(update.GROUPS, {"icons": boom}):
            update.dispatch(r, mock.Mock(command="icons", rest=["merge", "x.jsonl"]))
        self.assertEqual([c["name"] for c in r.groups["icons"].checks],
                         ["icon catalog", "group raised"])


if __name__ == '__main__':
    unittest.main()
