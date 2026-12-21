import contextlib
import importlib
import io
import json
import pathlib
import sys
import tempfile
import unittest
from unittest import mock

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
sys.path.insert(0, str(ROOT / '.tools' / 'tests'))
update = importlib.import_module('update')
questions = importlib.import_module('klhdata.questions')
report = importlib.import_module('klhdata.report')
settled = importlib.import_module('klhdata.settled')
tree = importlib.import_module('klhdata.tree')
release_kit = importlib.import_module('release_kit')


def item(**over):
    base = dict(id="rep-x", group="reputation", kind="research", subject="s", ids=[1],
                question="q", tried=["t"], hint="docs/x.md#Head")
    base.update(over)
    return base


DOCS = {"docs/x.md": "# Head\n"}


class ToolsTest(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.root = pathlib.Path(d.name)
        self.qfile = self.root / "open-questions.json"
        self.qfile.write_text("[]\n")
        for p in (mock.patch.object(questions, "FILE", self.qfile),
                  mock.patch.object(settled, "FILE", self.root / "settled.json"),
                  mock.patch.object(questions, "read_docs", return_value=DOCS)):
            p.start()
            self.addCleanup(p.stop)
        self.dir = self.root / "report"
        rep = report.Report(self.dir)
        g = rep.group("reputation")
        g.item(**item(id="rep-new"))
        g.store(item(id="rep-old"))
        rep.write()
        questions.save([item(id="rep-old")])

    def main(self, *argv, stdin=None):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err), \
                mock.patch.object(sys, "stdin", io.StringIO(stdin or "")):
            try:
                code = update.main(list(argv))
            except SystemExit as e:
                code = e.code
        return code, out.getvalue() + err.getvalue()

    def items(self):
        return {i["id"]: i for i in report.load(self.dir / "report.json").group("reputation").items}

    def write(self, data):
        f = self.root / "item.json"
        f.write_text(json.dumps(data))
        return str(f)

    def test_settle_removes_from_report_and_store(self):
        code, out = self.main("settle", "reputation", "rep-old", "--report", str(self.dir))
        self.assertEqual(code, 0, out)
        self.assertIn("removed from open-questions.json", out)
        self.assertEqual(sorted(self.items()), ["rep-new"])
        self.assertEqual(questions.load(), [])
        self.assertNotIn("rep-old", report.load(self.dir / "report.json").group("reputation").stored)

    def test_settle_of_an_unknown_item_fails(self):
        code, out = self.main("settle", "reputation", "nope", "--report", str(self.dir))
        self.assertEqual(code, 1)
        self.assertIn("no item nope", out)
        self.assertEqual(self.main("settle", "reputation", "rep-new")[0], 2)

    def test_decide_replaces_the_research_item(self):
        decision = item(id="rep-new", kind="decision", question="A or B? Recommended A")
        code, out = self.main("decide", self.write(decision), "--report", str(self.dir))
        self.assertEqual(code, 0, out)
        self.assertEqual(self.items()["rep-new"]["kind"], "decision")
        code, out = self.main("decide", "-", "--report", str(self.dir),
                              stdin=json.dumps(item(id="rep-new")))
        self.assertEqual(code, 1)
        self.assertIn("kind \"decision\"", out)
        code, out = self.main("decide", self.write({"id": "x"}), "--report", str(self.dir))
        self.assertEqual(code, 1)
        self.assertIn("item keys", out)
        code, out = self.main("decide", self.write(item(id="rep-nope", kind="decision")),
                              "--report", str(self.dir))
        self.assertEqual(code, 1)
        self.assertEqual(out.strip().splitlines(), [
            "update.py decide: no item rep-nope in group reputation of %s; a decision replaces "
            "an open item" % self.dir])

    def test_tried_adds_to_store_and_report_once(self):
        for _ in range(2):
            code, out = self.main("tried", "rep-old", "Wowhead Forever 2026-12-19", "--report", str(self.dir))
            self.assertEqual(code, 0, out)
        self.assertEqual(questions.load()[0]["tried"], ["t", "Wowhead Forever 2026-12-19"])
        self.assertEqual(self.items()["rep-old"]["tried"], ["t", "Wowhead Forever 2026-12-19"])
        code, out = self.main("tried", "rep-new", "x 2026-12-19")
        self.assertEqual(code, 1)

    def test_tried_and_store_write_nothing_without_the_report(self):
        before = self.qfile.read_text()
        wrong = str(self.root / "wrong")
        code, out = self.main("tried", "rep-old", "Wowhead 2026-12-19", "--report", wrong)
        self.assertEqual(code, 1)
        self.assertIn("no report", out)
        code, out = self.main("store", self.write(item(id="rep-z")), "--report", wrong)
        self.assertEqual(code, 1)
        self.assertEqual(self.qfile.read_text(), before)

    def test_settle_writes_nothing_on_a_bad_store(self):
        before = (self.dir / "report.json").read_text()
        self.qfile.write_text("{broken")
        code, out = self.main("settle", "reputation", "rep-old", "--report", str(self.dir))
        self.assertEqual(code, 1)
        self.assertEqual((self.dir / "report.json").read_text(), before)

    def test_store_refuses_what_the_stored_list_test_rejects(self):
        for bad, why in ((item(id="rep-z", hint="docs/x.md"), "no heading"),
                         (item(id="rep-z", hint="docs/y.md#Head"), "not a doc"),
                         (item(id="rep-z", group="reputaton"), "unknown group")):
            code, out = self.main("store", self.write(bad))
            self.assertEqual(code, 1, out)
            self.assertIn(why, out)
        self.assertEqual([i["id"] for i in questions.load()], ["rep-old"])

    def test_decide_of_an_unknown_item_exits_1_like_settle(self):
        code, out = self.main("decide", self.write(item(id="rep-nope", kind="decision")),
                              "--report", str(self.dir))
        self.assertEqual(code, 1, out)

    def test_store_and_unstore(self):
        code, out = self.main("store", self.write(item(id="rep-new", ids=[1, 2])), "--report", str(self.dir))
        self.assertEqual(code, 0, out)
        self.assertEqual([i["id"] for i in questions.load()], ["rep-new", "rep-old"])
        self.assertIn("rep-new", report.load(self.dir / "report.json").group("reputation").stored)
        self.assertEqual(self.main("unstore", "rep-new")[0], 0)
        self.assertEqual([i["id"] for i in questions.load()], ["rep-old"])
        self.assertEqual(self.main("unstore", "rep-new")[0], 1)

    def test_settle_known_writes_the_list(self):
        code, out = self.main("settle-known", "handin", "7", "8", "--verdict", "left without a count",
                              "--source", "docs/rep-tracker-turnins.md", "--date", "2026-12-19")
        self.assertEqual(code, 0, out)
        self.assertEqual(settled.ids("handin"), {7, 8})
        code, out = self.main("settle-known", "--verdict", "v", "--source", "s", "faction", "9", "10")
        self.assertEqual(code, 0, out)
        self.assertEqual(settled.ids("faction"), {9, 10})
        self.assertEqual(self.main("settle-known", "handin", "7", "--verdict", "v")[0], 2)
        self.assertEqual(self.main("settle-known", "handin", "x", "--verdict", "v", "--source", "s")[0], 1)

    def test_counts_print_every_counter(self):
        code, out = self.main("counts")
        self.assertEqual(code, 0, out)
        for name in ("recipes", "tagged", "retail icons", "forever icons"):
            self.assertIn(name + ": ", out)

    def test_paths_print_the_toc_listfile_and_effective_builds(self):
        installed = {"wowf": "1.60.1.71542", "wow": "12.1.7.71423"}
        with mock.patch.object(update.tools.builds, "installed", side_effect=lambda p: installed[p]), \
                mock.patch.object(update.tools.builds, "load_sources",
                                  return_value={"forever": "1.60.1.71542", "retail": "12.1.7.71586"}), \
                mock.patch.object(update.tools.paths, "questie_toc", return_value=self.root / "Q.toc"):
            code, out = self.main("paths")
        self.assertEqual(code, 0, out)
        self.assertIn("questie toc: %s (missing)" % (self.root / "Q.toc"), out)
        self.assertIn("listfile: ", out)
        self.assertIn("tooltip cache: %s\n" % update.tools.paths.cache("wowhead-tooltips"), out)
        self.assertIn("forever build: 1.60.1.71542 (installed 1.60.1.71542", out)
        self.assertIn("retail build: 12.1.7.71586 (installed 12.1.7.71423", out)


class DirtyTreeTest(unittest.TestCase):
    def test_dirty_lists_changes_and_skips_ignored_files(self):
        with release_kit.Repo() as repo:
            self.assertEqual(tree.dirty(repo.path), [])
            repo.commit(".gitignore", "local.json\n", "Ignore")
            (repo.path / "local.json").write_text("{}")
            self.assertEqual(tree.dirty(repo.path), [])
            (repo.path / "start.txt").write_text("changed\n")
            (repo.path / "new.txt").write_text("new\n")
            self.assertEqual(sorted(x[3:] for x in tree.dirty(repo.path)), ["new.txt", "start.txt"])

    def run_main(self, *argv, made=False, dirty=(" M Data/x.lua",), wrote=()):
        ran = []
        groups = {name: (lambda r, a, n=name: ran.append(n)) for name in update.GROUPS}
        err = io.StringIO()
        with mock.patch.object(update.tree, "dirty", return_value=list(dirty)), \
                mock.patch.dict(update.GROUPS, groups), \
                mock.patch.object(update, "detect", lambda r, a: ran.append("detect")), \
                mock.patch.object(update.checks, "run", lambda r: ran.append("checks")), \
                tempfile.TemporaryDirectory() as d, \
                contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(err):
            if made or wrote:
                rep = report.Report(d)
                for path in wrote:
                    rep.group("client").changed(path, 1, 1, False)
                rep.write()
            code = update.main(list(argv) + ["--report", d])
        return code, ran, err.getvalue()

    def test_group_runs_refuse_a_dirty_tree(self):
        for argv in (["quests"], ["all"], ["icons"]):
            code, ran, err = self.run_main(*argv)
            self.assertEqual((code, ran), (2, []), argv)
            self.assertIn("1 uncommitted change(s) (first: M Data/x.lua)", err)
            self.assertEqual(len(err.strip().splitlines()), 1)

    def test_git_failure_is_one_line_exit_2(self):
        with tempfile.TemporaryDirectory() as d:
            with self.assertRaises(tree.GitFailed):
                tree.dirty(pathlib.Path(d) / "none")
        boom = mock.patch.object(update.tree, "dirty", side_effect=tree.GitFailed("not a git repository"))
        err = io.StringIO()
        with boom, contextlib.redirect_stderr(err), contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(update.main(["quests"]), 2)
        self.assertEqual(err.getvalue().strip().splitlines(),
                         ["update.py: cannot read the working tree state: not a git repository"])

    def test_client_rerun_into_a_report_is_exempt(self):
        self.assertEqual(self.run_main("client", made=True)[1], ["client"])
        self.assertEqual(self.run_main("client")[:2], (2, []))
        with mock.patch.object(update.tree, "dirty", return_value=[" M x"]), \
                contextlib.redirect_stderr(io.StringIO()):
            self.assertTrue(update.refuses_dirty(update.parse(["client"])))
            self.assertTrue(update.refuses_dirty(update.parse(["quests", "--report", "d"])))

    def test_icons_merge_without_a_file_names_it(self):
        err = io.StringIO()
        with contextlib.redirect_stderr(err), self.assertRaises(SystemExit) as e:
            update.parse(["icons", "merge"])
        self.assertEqual(e.exception.code, 2)
        self.assertIn("icons merge needs the tags file", err.getvalue())

    def test_dry_run_and_allow_dirty_run(self):
        self.assertEqual(self.run_main("quests", "--dry-run")[1], ["quests"])
        self.assertEqual(self.run_main("quests", "--allow-dirty")[1], ["quests"])

    def test_a_run_into_a_report_accepts_the_files_its_groups_wrote(self):
        wrote = ("Data/x.lua", "Data/Space Name.lua")
        dirty = (" M Data/x.lua", ' M "Data/Space Name.lua"')
        self.assertEqual(self.run_main("quests", dirty=dirty, wrote=wrote)[:2], (0, ["quests"]))
        code, ran, err = self.run_main("quests", dirty=dirty + ("?? docs/new.md",), wrote=wrote)
        self.assertEqual((code, ran), (2, []))
        self.assertIn("1 uncommitted change(s) (first: ?? docs/new.md)", err)
        self.assertEqual(self.run_main("all", dirty=dirty, wrote=wrote)[:2], (2, []))
        self.assertEqual(self.run_main("quests", wrote=("Data/y.lua",))[:2], (2, []))
        self.assertEqual(update.status_path("R  old.lua -> Data/new.lua"), "Data/new.lua")

    def test_all_skips_the_named_groups(self):
        code, ran, _ = self.run_main("all", "--skip", "icons", "--skip", "maps", dirty=())
        self.assertEqual(ran, ["detect", "client", "quests", "reputation", "checks"])
        for argv in (["quests", "--skip", "icons"], ["all", "--skip", "nope"]):
            with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as e:
                update.parse(argv)
            self.assertEqual(e.exception.code, 2, argv)

    def test_checks_runs_alone_into_a_report(self):
        self.assertEqual(self.run_main("checks", made=True)[:2], (0, ["checks"]))
        self.assertFalse(update.refuses_dirty(update.parse(["checks", "--report", "d"])))
        err = io.StringIO()
        with contextlib.redirect_stderr(err), self.assertRaises(SystemExit):
            update.parse(["checks"])
        self.assertIn("usage: update.py checks --report DIR", err.getvalue())

    def test_merge_and_record_are_not_group_runs(self):
        self.assertFalse(update.refuses_dirty(update.parse(["icons", "merge", "x.jsonl"])))
        self.assertFalse(update.refuses_dirty(update.parse(["record", "quests", "--report", "d"])))
        self.assertFalse(update.refuses_dirty(update.parse(["detect"])))


if __name__ == "__main__":
    unittest.main()
