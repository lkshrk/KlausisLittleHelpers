import importlib
import json
import os
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / 'scripts'))
report = importlib.import_module('klhdata.report')
run = importlib.import_module('klhdata.run')
questions = importlib.import_module('klhdata.questions')


def item(**over):
    base = dict(id="a", group="g", kind="research", subject="s", ids=[1],
                question="q", tried=["t"], hint="h")
    base.update(over)
    return base


def tmp(case):
    d = tempfile.TemporaryDirectory()
    case.addCleanup(d.cleanup)
    return pathlib.Path(d.name)


class ReportTest(unittest.TestCase):
    def test_new_uses_cache(self):
        old = os.environ.get("XDG_CACHE_HOME")
        os.environ["XDG_CACHE_HOME"] = str(tmp(self))
        self.addCleanup(lambda: os.environ.pop("XDG_CACHE_HOME") if old is None
                        else os.environ.__setitem__("XDG_CACHE_HOME", old))
        rep = report.new()
        self.assertEqual(rep.root.parent.name, "update")
        self.assertRegex(rep.root.name, r"^\d{8}-\d{6}$")
        self.assertFalse(rep.root.exists())

    def test_item_missing_key_wrong_group_duplicate(self):
        g = report.Report(tmp(self)).group("g")
        bad = item()
        del bad["hint"]
        with self.assertRaises(ValueError):
            g.item(**bad)
        with self.assertRaises(ValueError):
            g.item(**item(group="other"))
        g.item(**item(question="one"))
        g.item(**item(question="two"))
        self.assertEqual([i["question"] for i in g.items], ["two"])

    def test_item_field_types(self):
        g = report.Report(tmp(self)).group("g")
        for key in ("id", "group", "subject", "question", "hint"):
            with self.assertRaises(ValueError):
                g.item(**item(**{key: 5}))

    def test_item_after_load(self):
        rep = report.Report(tmp(self))
        rep.group("g").item(**item())
        js, _ = rep.write()
        back = report.load(js)
        back.group("g").item(**item(id="b"))
        back.group("g").item(**item())
        js, _ = back.write()
        self.assertEqual([i["id"] for i in report.load(js).groups["g"].items], ["b", "a"])

    def test_fence_longer_than_tail_ticks(self):
        rep = report.Report(tmp(self))
        rep.group("g").check("c", False, "x ```` y")
        self.assertIn("\n`````\nx ```` y\n`````\n", rep.markdown())

    def test_item_validation(self):
        g = report.Report(tmp(self)).group("g")
        with self.assertRaises(ValueError):
            g.item(**item(extra=1))
        with self.assertRaises(ValueError):
            g.item(**item(kind="maybe"))
        g.item(**item())
        self.assertEqual(len(g.items), 1)

    def test_round_trip(self):
        root = pathlib.Path(tmp(self))
        rep = report.Report(root)
        g = rep.group("g")
        g.changed("Data/X.lua", 3, 1, False)
        g.check("luac", False, "boom")
        g.skipped("fdb", "no key")
        g.item(**item())
        g.used["questie"] = "1.1.16"
        js, md = rep.write()
        back = report.load(js)
        self.assertEqual(back.groups["g"].to_dict(), g.to_dict())
        self.assertTrue(back.groups["g"].failed)
        self.assertIn("- built from questie 1.1.16", md.read_text())
        data = json.loads(js.read_text())
        del data["g"]["used"]
        js.write_text(json.dumps(data))
        self.assertEqual(report.load(js).groups["g"].used, {})

    def test_markdown_order(self):
        rep = report.Report(tmp(self))
        g = rep.group("g")
        g.item(**item(id="d", kind="decision", subject="DEC"))
        g.item(**item(id="r", kind="research", subject="RES"))
        g.check("bad", False, "tail")
        text = rep.markdown()
        self.assertLess(text.index("Failed checks"), text.index("RES"))
        self.assertLess(text.index("RES"), text.index("DEC"))

    def test_passing_check_shows_its_tail(self):
        rep = report.Report(tmp(self))
        g = rep.group("client")
        g.check("forever build", True, "installed 1 is older than the recorded 2; using 2")
        g.check("quiet", True, "")
        text = rep.markdown()
        self.assertIn("- ok forever build\n```\ninstalled 1 is older than the recorded 2; "
                      "using 2\n```\n", text)
        self.assertIn("- ok quiet\n", text)
        self.assertNotIn("- ok quiet\n```", text)


class StoredTest(unittest.TestCase):
    def stored_group(self):
        rep = report.Report(tmp(self))
        g = rep.group("g")
        g.store(item(id="a", ids=[1, 2], question="old q", tried=["first"], hint="docs/x.md#H"))
        return rep, g

    def test_generated_item_with_same_ids_keeps_the_stored_text(self):
        _, g = self.stored_group()
        g.item(**item(id="a", ids=[2, 1], question="new q", tried=["first", "second"], hint="x"))
        self.assertEqual(g.items, [item(id="a", ids=[1, 2], question="old q",
                                        tried=["first", "second"], hint="docs/x.md#H")])

    def test_generated_item_with_other_ids_takes_its_question_and_unions_ids(self):
        _, g = self.stored_group()
        g.item(**item(id="a", ids=[3], question="new q", tried=["second"]))
        self.assertEqual(g.items[0]["question"], "new q")
        self.assertEqual(g.items[0]["ids"], [1, 2, 3])
        self.assertEqual(g.items[0]["tried"], ["first", "second"])
        self.assertEqual(g.items[0]["hint"], "docs/x.md#H")

    def test_unstored_item_is_replaced(self):
        _, g = self.stored_group()
        g.item(**item(id="b", question="one"))
        g.item(**item(id="b", question="two"))
        self.assertEqual([i["question"] for i in g.items if i["id"] == "b"], ["two"])

    def test_stored_ids_survive_the_round_trip_and_get_their_heading(self):
        rep, g = self.stored_group()
        g.item(**item(id="n", subject="NEW"))
        js, md = rep.write()
        back = report.load(js)
        self.assertEqual(back.groups["g"].stored, {"a"})
        got = back.groups["g"].item(**item(id="a", ids=[1, 2], tried=["third"]))
        self.assertEqual(got["tried"], ["first", "third"])
        text = md.read_text()
        self.assertLess(text.index("## Open research"), text.index("NEW"))
        self.assertLess(text.index("NEW"), text.index("## Still open (stored)"))
        self.assertLess(text.index("## Still open (stored)"), text.index("old q"))
        self.assertLess(text.index("old q"), text.index("## Open decision"))

    def test_report_without_stored_key_loads(self):
        rep, _ = self.stored_group()
        js, _ = rep.write()
        data = json.loads(js.read_text())
        del data["g"]["stored"]
        js.write_text(json.dumps(data))
        self.assertEqual(report.load(js).groups["g"].stored, set())


class RunTest(unittest.TestCase):
    def test_step_failure(self):
        g = report.Report(tmp(self)).group("g")
        ok = run.step(g, "x", [sys.executable, "-c", "import sys; print('x'); sys.exit(3)"])
        self.assertFalse(ok)
        self.assertEqual(g.checks[0]["tail"], "x")
        self.assertTrue(run.step(g, "y", [sys.executable, "-c", "pass"]))

    def test_missing_executable(self):
        g = report.Report(tmp(self)).group("g")
        self.assertFalse(run.step(g, "m", ["/nonexistent/klh-tool"]))
        self.assertFalse(g.checks[0]["ok"])
        self.assertIn("klh-tool", g.checks[0]["tail"])

    def test_timeout(self):
        g = report.Report(tmp(self)).group("g")
        self.assertFalse(run.step(g, "t", [sys.executable, "-c", "import time; time.sleep(5)"],
                                  timeout=1))
        self.assertEqual(g.checks[0]["tail"], "timed out after 1 s")

    def test_timeout_keeps_output(self):
        g = report.Report(tmp(self)).group("g")
        code = "import time; print('partial', flush=True); time.sleep(5)"
        self.assertFalse(run.step(g, "t", [sys.executable, "-c", code], timeout=1))
        self.assertEqual(g.checks[0]["tail"], "timed out after 1 s\npartial")


class QuestionsTest(unittest.TestCase):
    def test_save_load_into(self):
        old = questions.FILE
        questions.FILE = tmp(self) / "q.json"
        try:
            questions.save([item(id="b"), item(id="a", group="other")])
            self.assertEqual([i["id"] for i in questions.load()], ["a", "b"])
            g = report.Report(tmp(self)).group("g")
            questions.into(g)
            self.assertEqual([i["id"] for i in g.items], ["b"])
            self.assertEqual(g.stored, {"b"})
            self.assertEqual(sorted(p.name for p in questions.FILE.parent.iterdir()), ["q.json"])
        finally:
            questions.FILE = old

    def test_save_rejects_bad_item(self):
        old = questions.FILE
        questions.FILE = tmp(self) / "q.json"
        self.addCleanup(setattr, questions, "FILE", old)
        for bad in (item(kind="maybe"), item(ids=["1"]), item(tried="x"), item(ids=[True])):
            with self.assertRaises(ValueError):
                questions.save([item(id="ok"), bad])
        self.assertFalse(questions.FILE.exists())


if __name__ == '__main__':
    unittest.main()
