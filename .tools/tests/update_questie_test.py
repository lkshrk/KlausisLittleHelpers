import importlib
import io
import json
import os
import pathlib
import sys
import tempfile
import unittest
import zipfile
from unittest import mock

SCRIPTS = pathlib.Path(__file__).resolve().parents[2] / 'scripts'
sys.path.insert(0, str(SCRIPTS))
questie = importlib.import_module('klhdata.questie')
quests = importlib.import_module('klhdata.quests')
report = importlib.import_module('klhdata.report')
questions = importlib.import_module('klhdata.questions')


class Stub:
    def __init__(self, rows):
        self.rows = rows

    def ids(self, kind):
        return sorted(self.rows)

    def field(self, kind, qid, index):
        return self.rows[qid].get(index)


def reader_for(sets):
    return lambda toc, kinds: Stub(sets[pathlib.Path(toc).parent.name])


class DiffTest(unittest.TestCase):
    def test_changes(self):
        sets = {
            "a": {1: {26: [[529, 250]]}, 2: {}, 3: {2: [10]}},
            "b": {1: {26: [[529, 350]]}, 2: {19: [2827, 3000]}, 4: {}},
        }
        got = questie.diff("a", "b", reader_for(sets))
        self.assertEqual(got, [
            {"quest": 4, "field": "added", "old": None, "new": None},
            {"quest": 3, "field": "removed", "old": None, "new": None},
            {"quest": 1, "field": "rep", "old": [[529, 250]], "new": [[529, 350]]},
            {"quest": 2, "field": "minRep", "old": None, "new": [2827, 3000]},
        ])
        self.assertIn("4 quest changes", questie.summary(got))

    def test_identical(self):
        sets = {"a": {1: {26: [1]}}, "b": {1: {26: [1]}}}
        self.assertEqual(questie.diff("a", "b", reader_for(sets)), [])
        self.assertEqual(questie.summary([]), "no quest changes")


def make_zip(names):
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        for n in names:
            z.writestr(n, "## Version: 9.9.9\n## X-Quest-1-S: abc\n")
    return buf.getvalue()


class SnapshotTest(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.tmp = pathlib.Path(d.name)
        patch = mock.patch.dict(os.environ, {"XDG_CACHE_HOME": str(self.tmp / "cache")})
        patch.start()
        self.addCleanup(patch.stop)
        self.toc = self.tmp / "QuestieDB_Forever.toc"
        self.toc.write_text("## Version: 1.1.15\n## X-Quest-1-S: abc\n")

    def test_copies_installed(self):
        got = questie.snapshot("1.1.15", self.toc, fetch=mock.Mock(side_effect=AssertionError))
        self.assertTrue((got / questie.TOC).is_file())
        self.assertEqual(questie.snapshot("1.1.15", self.toc), got)

    def test_downloads_other_version(self):
        body = make_zip(["QuestieDB/", "QuestieDB/QuestieDB_Forever.toc"])
        fetch = mock.Mock(return_value=body)
        got = questie.snapshot("1.1.14", self.toc, fetch=fetch)
        self.assertIn("v1.1.14/QuestieDB-1.1.14-Forever.zip", fetch.call_args[0][0])
        self.assertIn("X-Quest-1", (got / questie.TOC).read_text())
        self.assertEqual(sorted(p.name for p in got.parent.iterdir()), ["1.1.14"])

    def test_refuses_unsafe_and_bad_zips(self):
        for names in (["../evil.lua", "QuestieDB/QuestieDB_Forever.toc"], ["/abs/x", "a/QuestieDB_Forever.toc"],
                      ["README.md"]):
            with self.assertRaises(questie.SnapshotError):
                questie.snapshot("2.0.0", self.toc, fetch=lambda u, n=names: make_zip(n))
        with self.assertRaises(questie.SnapshotError):
            questie.snapshot("2.0.1", self.toc, fetch=lambda u: b"not a zip")
        self.assertFalse(any((self.tmp / "cache" / "klh" / "questie" / v / questie.TOC).exists()
                             for v in ("2.0.0", "2.0.1")))

    def test_invalid_version_refused(self):
        for v in ("../x", "1.2/3", "", "1..2", None):
            with self.assertRaises(questie.SnapshotError):
                questie.snapshot(v, self.toc, fetch=lambda u: b"")

    def test_oversize_zip_refused(self):
        with mock.patch.object(questie, "MAX_BYTES", 10):
            with self.assertRaises(questie.SnapshotError):
                questie.snapshot("4.0.0", self.toc, fetch=lambda u: make_zip(["a/QuestieDB_Forever.toc"]))

    def test_missing_reader_spec(self):
        with mock.patch.object(questie.importlib.util, "spec_from_file_location", return_value=None):
            with self.assertRaises(questie.SnapshotError):
                questie.baked()

    def test_download_error_propagates(self):
        def fail(url):
            raise questie.SnapshotError("404")
        with self.assertRaises(questie.SnapshotError):
            questie.snapshot("3.0.0", self.toc, fetch=fail)


class QuestsTest(unittest.TestCase):
    def test_books_classification(self):
        self.assertEqual(quests.classify(0, ""), [])
        self.assertEqual(quests.classify(1, "5 Book: item 2 starts nothing\n"), ["5 Book: item 2 starts nothing"])
        self.assertIsNone(quests.classify(1, "Traceback (most recent call last):\n  boom\nKeyError\n"))
        self.assertIsNone(quests.classify(1, ""))
        self.assertIsNone(quests.classify(1, "data file: no list table in the data file\n"))
        self.assertIsNone(quests.classify(1, "5 Book: item 2 starts nothing\nstray line\n"))
        self.assertIsNone(quests.classify(2, "usage"))

    def test_book_ids_are_stable(self):
        a = quests.book_id("5 Book: item 2 starts nothing")
        self.assertEqual(a, quests.book_id("5 Book: item 2 starts nothing"))
        self.assertNotEqual(a, quests.book_id("5 Book: item 3 starts nothing"))

    def test_writ_items(self):
        text = ('ns.Data.Writs = {\n'
                '    { tier = "a", name = "One", questID = 11, npcID = 5, npc = "X" },\n'
                '    { tier = "a", writID = 3, name = "Two", questID = 12, itemID = 4 },\n'
                '    { tier = "a", name = "Object", questID = 13, npc = "An Old Tombstone", x = 49.9, y = 77.5 },\n'
                '    { tier = "a", name = "Unplaced", questID = 14, npc = "Somebody" },\n}\n')
        self.assertEqual(quests.writ_items(text), [(12, "Two"), (14, "Unplaced")])

    def test_group_items(self):
        rep = report.Report(tempfile.mkdtemp())
        group = rep.group("quests")
        with mock.patch.object(quests.subprocess, "run", return_value=mock.Mock(
                returncode=1, stdout="7 Tome: item 9 starts nothing\n")):
            quests.books(group, "x.toc")
        self.assertTrue(group.checks[0]["ok"])
        self.assertEqual(group.items[0]["ids"], [7])
        self.assertEqual(group.items[0]["subject"], "Library book differs from QuestieDB")

    def test_stored_book_dispute_is_merged_not_new(self):
        line = "7 Tome: item 9 starts nothing"
        group = report.Report(tempfile.mkdtemp()).group("quests")
        group.store({"id": quests.book_id(line), "group": "quests", "kind": "research",
                     "subject": "Disputed book", "ids": [7], "question": "kept",
                     "tried": ["scripts/books-check.py", "Wowhead 2026-12-01"],
                     "hint": "docs/books.md#Disputes"})
        with mock.patch.object(quests.subprocess, "run", return_value=mock.Mock(
                returncode=1, stdout=line + "\n")):
            quests.books(group, "x.toc")
        self.assertEqual(len(group.items), 1)
        self.assertEqual((group.items[0]["question"], group.items[0]["tried"]),
                         ("kept", ["scripts/books-check.py", "Wowhead 2026-12-01"]))
        self.assertEqual(group.stored, {quests.book_id(line)})

    def run_group(self, stored):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        qfile = pathlib.Path(d.name) / "open-questions.json"
        qfile.write_text(json.dumps(stored))
        rep = report.Report(d.name)
        with mock.patch.object(questions, "FILE", qfile), \
                mock.patch.object(quests.paths, "questie_toc", return_value=pathlib.Path("x.toc")), \
                mock.patch.object(quests.builds, "load_sources", return_value={"questie": "1.1.15"}), \
                mock.patch.object(quests.builds, "questie_version", return_value="1.1.16"), \
                mock.patch.object(quests.builds, "installed", return_value="1.60.1.71542"):
            quests.run(rep, mock.Mock(dry_run=True))
        return rep

    def test_changes_are_reported_when_the_release_diff_raises(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        qfile = pathlib.Path(d.name) / "open-questions.json"
        qfile.write_text("[]")
        rep = report.Report(d.name)
        change = {"path": "Data/Writs.lua", "added": 1, "removed": 1, "header_only": False}
        with mock.patch.object(questions, "FILE", qfile), \
                mock.patch.object(quests.paths, "questie_toc", return_value=pathlib.Path("x.toc")), \
                mock.patch.object(quests.builds, "load_sources", return_value={}), \
                mock.patch.object(quests.builds, "questie_version", return_value="1.1.16"), \
                mock.patch.object(quests.builds, "installed", return_value="1.60.1.71542"), \
                mock.patch.object(quests, "release_diff", side_effect=OSError("no zip")), \
                mock.patch.object(quests.compare, "changes", return_value=[change]):
            with self.assertRaises(OSError):
                quests.run(rep, mock.Mock(dry_run=False))
        self.assertEqual(rep.groups["quests"].changes, [change])

    def test_stored_questions_reach_the_report(self):
        item = {"id": "quests-x", "group": "quests", "kind": "research", "subject": "s",
                "ids": [], "question": "q", "tried": [], "hint": "h"}
        rep = self.run_group([item, dict(item, id="rep-y", group="reputation")])
        self.assertEqual([i["id"] for i in rep.groups["quests"].items], ["quests-x"])

    def test_release_diff_records_the_version_it_diffed_to(self):
        rep = report.Report(tempfile.mkdtemp())
        group = rep.group("quests")
        with mock.patch.object(quests.questie, "snapshot", return_value="s"), \
                mock.patch.object(quests.questie, "diff", return_value=[]), \
                mock.patch.object(quests.questie, "summary", return_value="none"):
            quests.release_diff(rep, group, "1.1.15", "x.toc", "1.1.16")
        self.assertEqual(group.used, {"questie": "1.1.16"})
        self.assertTrue((rep.root / "diff.json").is_file())
        failed = rep.group("other")
        quests.release_diff(rep, failed, None, "x.toc", "1.1.16")
        self.assertEqual(failed.used, {})


if __name__ == "__main__":
    unittest.main()
