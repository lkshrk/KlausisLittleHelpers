import importlib
import json
import pathlib
import subprocess
import sys
import tempfile
import types
import unittest
from unittest import mock

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
settled = importlib.import_module('klhdata.settled')
liveness = importlib.import_module('klhdata.liveness')
repitems = importlib.import_module('klhdata.repitems')
quests = importlib.import_module('klhdata.quests')
reputation = importlib.import_module('klhdata.reputation')
report = importlib.import_module('klhdata.report')
sys.path.insert(0, str(ROOT / '.tools' / 'tests'))
import update_reputation_test as reptest  # noqa: E402


class Isolated(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.file = pathlib.Path(d.name) / "settled.json"
        p = mock.patch.object(settled, "FILE", self.file)
        p.start()
        self.addCleanup(p.stop)


class SettledFileTest(Isolated):
    def test_committed_list_is_valid(self):
        p = mock.patch.object(settled, "FILE", ROOT / "scripts" / "data" / "settled.json")
        with p:
            self.assertIsInstance(settled.load(), dict)

    def test_missing_file_is_empty(self):
        self.assertEqual(settled.ids("handin"), set())

    def test_add_sorts_replaces_and_dates(self):
        settled.add("handin", ["30", "10"], "left without a count", "docs x", "2026-12-19")
        settled.add("handin", ["10"], "still left", "docs y", "2026-12-20")
        data = json.loads(self.file.read_text())
        self.assertEqual([(e["id"], e["source"]) for e in data["handin"]],
                         [(10, "docs y"), (30, "docs x")])
        self.assertEqual(settled.ids("handin"), {10, 30})

    def test_repeated_ids_are_one_row(self):
        self.assertEqual(settled.add("handin", ["5", "5"], "v", "s", "2026-12-19"), [5])
        self.assertEqual([e["id"] for e in json.loads(self.file.read_text())["handin"]], [5])
        row = {"id": 5, "verdict": "v", "source": "s", "date": "2026-12-19"}
        with self.assertRaisesRegex(ValueError, "more than once"):
            settled.validate({"handin": [row, dict(row)]})

    def test_date_must_be_a_real_day(self):
        for day in ("2026-13-45", "2026-02-30", "19.12.2026"):
            with self.assertRaises(ValueError, msg=day):
                settled.add("handin", ["1"], "v", "s", day)
        self.file.write_text('{"handin": [{"id": 1, "verdict": "v", "source": "s", "date": "2026-13-45"}]}')
        with self.assertRaises(ValueError):
            settled.load()

    def test_malformed_list_fails_the_settled_list_check_of_quests_and_reputation(self):
        self.file.write_text("{not json")
        for mod in (quests, reputation):
            rep = report.Report(self.file.parent / "out")
            with mock.patch.object(mod.builds, "installed", return_value="1.60.1.71542"), \
                    mock.patch.object(mod.builds, "load_sources", return_value={}), \
                    mock.patch.object(mod.builds, "questie_version", return_value="1.1.16"), \
                    mock.patch.object(mod.paths, "questie_toc", return_value=self.file.parent / "x.toc"), \
                    mock.patch.object(mod.questions, "load", return_value=[]), \
                    mock.patch.object(mod.compare, "changes", return_value=[]):
                mod.run(rep, types.SimpleNamespace(dry_run=False))
            g = rep.groups[mod.__name__.split(".")[-1]]
            self.assertEqual([(c["name"], c["ok"]) for c in g.checks], [("settled list", False)], mod)

    def test_ids_are_checked_per_kind(self):
        for kind, bad in (("handin", "x1"), ("maps", "1234"), ("books", "x"), ("nope", "1")):
            with self.assertRaises(ValueError, msg=kind):
                settled.add(kind, [bad], "v", "s")
        self.assertEqual(settled.add("maps", ["Npc:12"], "v", "s"), ["npc:12"])

    def test_bad_entries_are_refused(self):
        for text in ('[]', '{"handin": [{"id": 1}]}',
                     '{"handin": [{"id": "1", "verdict": "v", "source": "s", "date": "2026-12-19"}]}',
                     '{"handin": [{"id": 1, "verdict": "", "source": "s", "date": "2026-12-19"}]}',
                     '{"handin": [{"id": 1, "verdict": "v", "source": "s", "date": "today"}]}'):
            self.file.write_text(text)
            with self.assertRaises(ValueError, msg=text):
                settled.load()


class ReadersTest(Isolated):
    def test_liveness_leaves_out_settled_quests(self):
        settled.add("liveness", ["1"], "live: Wowhead Forever quest page", "wowhead 2026-12-19")
        att = types.SimpleNamespace(ensure=mock.Mock(return_value=(pathlib.Path("/x"), "abc")),
                                    last_error=None, find_quests=mock.Mock(return_value={}),
                                    missing_quests=mock.Mock(return_value=set()), AttStale=RuntimeError)
        group = report.Group("reputation")
        with mock.patch.object(liveness, "att", att):
            liveness.run(group, {529: [1, 2], 530: [1]}, {}, [])
        self.assertEqual([(i["id"], i["ids"]) for i in group.items], [("liveness-529", [2])])

    def test_hand_ins_leave_out_settled_quests(self):
        settled.add("handin", ["1"], "left without a count", "docs/rep-tracker-turnins.md")
        reader = reptest.FakeReader({
            1: {"rep": [[529, 10]], "flags": 1, "obj": {3: [[101, "b", 0]]}},
            2: {"rep": [[529, 10]], "flags": 1, "obj": {3: [[201, "c", 0]]}}})
        group = report.Group("reputation")
        repitems.hand_ins(group, reader, {529: [1, 2]}, {}, {})
        self.assertEqual([(i["id"], i["ids"]) for i in group.items], [("handin-529", [2])])

    def test_unlisted_leaves_out_settled_factions(self):
        settled.add("faction", ["2719"], "not added: no live quests", "docs/rep-finder-gates.md")
        group = report.Group("reputation")
        repitems.unlisted(group, [{"id": 2719, "name": "a", "parent": 0},
                                  {"id": 2720, "name": "b", "parent": 0}])
        self.assertEqual([i["id"] for i in group.items], ["faction-2720"])

    def test_books_leave_out_settled_lines(self):
        lines = ["10 Secrets of the Dreamers: map point differs", "34 Magma or Lava?: npc differs"]
        settled.add("books", [quests.book_id(lines[0])], "recorded dispute", "docs/books.md#Disputes")
        done = subprocess.CompletedProcess([], 1, "\n".join(lines) + "\n")
        group = report.Group("quests")
        with mock.patch.object(quests.subprocess, "run", return_value=done):
            quests.books(group, "x.toc")
        self.assertEqual([i["question"] for i in group.items], [lines[1]])
        self.assertIn("1 settled lines left out", group.checks[0]["tail"])


if __name__ == "__main__":
    unittest.main()
