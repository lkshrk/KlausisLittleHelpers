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
factions = importlib.import_module('klhdata.factions')
reputation = importlib.import_module('klhdata.reputation')
repitems = importlib.import_module('klhdata.repitems')
questrep = importlib.import_module('klhdata.questrep')
report = importlib.import_module('klhdata.report')

FACTION_CSV = (
    "ID,Name_lang,ReputationIndex,ParentFactionID\n"
    "529,Argent Dawn,3,0\n"
    "2719,Cenarion Scouts,9,0\n"
    "9999,No Quests,4,0\n"
    "169,Steamwheedle Cartel,5,0\n"
    "21,Booty Bay,8,169\n"
    "77,Not Shown,-1,0\n"
)


class FakeReader:
    def __init__(self, quests):
        self.quests = quests

    def ids(self, kind):
        return sorted(self.quests)

    def raw(self, key):
        parts = key.split("-")
        return "x" if int(parts[1]) in self.quests and int(parts[2]) == 26 else None

    def field(self, kind, quest, index):
        q = self.quests[quest]
        return q.get("rep") if index == 26 else q.get("obj") if index == 10 else None

    def row(self, kind, quest):
        q = self.quests[quest]
        return {24: q.get("flags")}


def tmpdir(case):
    d = tempfile.TemporaryDirectory()
    case.addCleanup(d.cleanup)
    return pathlib.Path(d.name)


class FactionsTest(unittest.TestCase):
    def test_unlisted_with_quests_only(self):
        csv = tmpdir(self) / "Faction.csv"
        csv.write_text(FACTION_CSV)
        got = factions.unlisted(csv, {529}, {529, 2719, 169, 77})
        self.assertEqual(got, [{"id": 2719, "name": "Cenarion Scouts", "parent": 0}])


class ItemsTest(unittest.TestCase):
    def test_hand_ins_need_a_count(self):
        group = report.Group("reputation")
        reader = FakeReader({
            1: {"rep": [[529, 10]], "flags": 1, "obj": {3: [[100, "a", 0], [101, "b", 0]]}},
            2: {"rep": [[529, 10]], "flags": 0, "obj": {3: [[200, "c", 0]]}},
            3: {"rep": [[529, 10]], "flags": 1, "obj": [[], [], [[300, "d"]]]}})
        repitems.hand_ins(group, reader, {529: [1, 2, 3], 530: [1, 3]}, {1: {100}, 3: {300}},
                          {529: "Argent Dawn"})
        self.assertEqual([(i["id"], i["subject"], i["ids"]) for i in group.items],
                         [("handin-529", "Hand-in count missing", [1])])
        self.assertIn("1: 101", group.items[0]["question"])

    def test_hand_ins_leave_out_quests_another_stored_entry_holds(self):
        reader = FakeReader({
            1: {"rep": [[529, 10]], "flags": 1, "obj": {3: [[101, "b", 0]]}},
            2: {"rep": [[529, 10]], "flags": 1, "obj": {3: [[201, "c", 0]]}}})
        own = {"id": "handin-529", "group": "reputation", "ids": [2]}
        other = {"id": "rep-turnin-x", "group": "reputation", "ids": [1]}
        group = report.Group("reputation")
        repitems.hand_ins(group, reader, {529: [1, 2]}, {}, {}, [own, other])
        self.assertEqual([(i["id"], i["ids"]) for i in group.items], [("handin-529", [2])])
        group = report.Group("reputation")
        repitems.hand_ins(group, reader, {529: [1]}, {}, {}, [other])
        self.assertEqual(group.items, [])
        group = report.Group("reputation")
        books = {"id": "books-x", "group": "quests", "ids": [1]}
        repitems.hand_ins(group, reader, {529: [1]}, {}, {}, [books])
        self.assertEqual([i["ids"] for i in group.items], [[1]])

    def test_changes_only_for_listed_factions(self):
        group = report.Group("reputation")
        new = FakeReader({1: {"rep": [[529, 10]]}, 2: {"rep": [[999, 10]]}})
        diff = [{"quest": 1, "field": "races", "old": 1, "new": 2},
                {"quest": 2, "field": "races", "old": 1, "new": 2},
                {"quest": 3, "field": "rep", "old": [[529, 5]], "new": [[529, 9]]}]
        repitems.changes(group, diff, new, None, {529: "Argent Dawn"})
        self.assertEqual([(i["id"], i["subject"]) for i in group.items],
                         [("rep-races-1", "Races changed"), ("rep-rep-3", "Reward changed")])


class RunTest(unittest.TestCase):
    made_diff = None

    def run_group(self, capture, env=None, diff=None, stored=(), changed=(), baked=None):
        out = tmpdir(self)
        if diff is not None:
            (out / "diff.json").write_text(json.dumps(diff))
        csv = out / "Faction.csv"
        csv.write_text(FACTION_CSV)
        rep = report.Report(out)
        reader = FakeReader({1: {"rep": [[529, 10]], "flags": 0}, 2: {"rep": [[2719, 10]], "flags": 0}})
        att = types.SimpleNamespace(
            ensure=mock.Mock(return_value=(out, "abc")), last_error=None,
            find_quests=mock.Mock(return_value={}), missing_quests=mock.Mock(return_value=set()),
            AttStale=RuntimeError)
        calls = []
        env = {k: v for k, v in os.environ.items() if k != "FOREVERDB_API_KEY"} | (env or {})
        made = self.made = []

        def release(report, group, recorded, toc, installed):
            made.append((recorded, installed))
            if self.made_diff is not None:
                (report.root / "diff.json").write_text(json.dumps(self.made_diff))

        def cap(argv, env=None, timeout=None):
            calls.append(argv)
            return capture(argv)

        with mock.patch.dict(os.environ, env, clear=True), \
                mock.patch.object(reputation.builds, "installed", return_value="1.60.1.71542"), \
                mock.patch.object(reputation.builds, "load_sources", return_value={"forever": "1.60.1.71542"}), \
                mock.patch.object(reputation.paths, "questie_toc", return_value=out / "x.toc"), \
                mock.patch.object(reputation.builds, "questie_version", return_value="1.1.16"), \
                mock.patch.object(reputation.quests, "release_diff", side_effect=release), \
                mock.patch.object(reputation.questions, "load", return_value=list(stored)), \
                mock.patch.object(reputation.wago, "table", return_value=csv), \
                mock.patch.object(reputation.questie, "baked",
                                  return_value=baked or (lambda *a: reader)), \
                mock.patch.object(reputation.compare, "changes", return_value=list(changed)), \
                mock.patch.object(reputation.liveness, "att", att), \
                mock.patch.object(reputation.proc, "capture", cap), \
                mock.patch.object(reputation.factions, "listed",
                                  return_value=({529}, {}, {529: "Argent Dawn"})), \
                mock.patch.object(reputation.questrep, "turnin_counts", return_value={}):
            reputation.run(rep, types.SimpleNamespace(dry_run=False))
        return rep.groups["reputation"], calls

    def test_conflict_makes_an_item_and_skips_the_write(self):
        line = 'Conflict: {"key": [529, 12]}\n'
        group, calls = self.run_group(lambda argv: (1, line), diff=[])
        conflicts = [i for i in group.items if i["subject"] == "Reward conflict"]
        self.assertEqual(len(conflicts), 1)
        self.assertEqual(conflicts[0]["ids"], [529, 12])
        self.assertEqual(len(calls), 1)
        self.assertIn("--dry-run", calls[0])
        self.assertTrue(any(s["step"] == "rep rewards" for s in group.skips))
        self.assertEqual([i["ids"] for i in group.items if i["subject"] == "Unlisted faction"], [[2719]])

    def test_clean_preview_writes(self):
        group, calls = self.run_group(lambda argv: (0, "Added: 0\n"), diff=[])
        self.assertEqual(len(calls), 2)
        self.assertNotIn("--dry-run", calls[1])
        preview = next(c for c in group.checks if c["name"] == "rep rewards preview")
        first = preview["tail"].splitlines()[0]
        self.assertTrue(first.startswith("command: ") and "rep-rewards.py" in first, first)
        self.assertNotIn("--dry-run", first)

    def test_no_key_skips_foreverdb_with_the_command(self):
        group, _ = self.run_group(lambda argv: (0, ""), diff=[])
        skip = next(s for s in group.skips if s["step"] == "foreverdb")
        self.assertIn("~/.config/env/bin/vault-env --pairs foreverdb-api-key FOREVERDB_API_KEY",
                      skip["reason"])

    def test_missing_diff_is_made_here(self):
        self.made_diff = []
        group, _ = self.run_group(lambda argv: (0, ""))
        self.assertEqual(self.made, [(None, "1.1.16")])
        names = [c["name"] for c in group.checks]
        self.assertIn("questie diff here", names)
        self.assertIn("questie changes", names)
        self.assertEqual(group.used.get("questie"), "1.1.16")

    def test_failed_release_diff_is_a_skip(self):
        group, _ = self.run_group(lambda argv: (0, ""))
        self.assertTrue(any(s["step"] == "questie changes" and "release diff failed" in s["reason"]
                            for s in group.skips))
        self.assertNotIn("questie", group.used)

    def test_diff_from_the_quests_group_is_read_not_made(self):
        group, _ = self.run_group(lambda argv: (0, ""), diff=[])
        self.assertEqual(self.made, [])
        self.assertEqual(group.used.get("questie"), "1.1.16")
        self.assertEqual(group.used.get("att"), "abc")
        self.assertNotIn("foreverdb", group.used)

    def test_foreverdb_build_is_used_after_a_fetch(self):
        with mock.patch.object(reputation.builds, "foreverdb_build", return_value="1.60.1.71600"):
            group, _ = self.run_group(lambda argv: (0, ""), env={"FOREVERDB_API_KEY": "k"}, diff=[])
        self.assertEqual(group.used.get("foreverdb"), "1.60.1.71600")

    def test_liveness_item_per_faction(self):
        group, _ = self.run_group(lambda argv: (0, ""), diff=[])
        live = [i for i in group.items if i["subject"] == "Quest not in AllTheThings"]
        self.assertEqual([(i["id"], i["ids"], i["tried"]) for i in live],
                         [("liveness-529", [1], ["AllTheThings abc"])])

    def stored(self, key, ids):
        return {"id": key, "group": "reputation", "kind": "research", "subject": "old",
                "ids": ids, "question": "q", "tried": [], "hint": ""}

    def test_fresh_item_merges_into_stored_with_same_id(self):
        group, _ = self.run_group(lambda argv: (0, ""), diff=[],
                                  stored=[dict(self.stored("liveness-529", [99]), tried=["ATT old"])])
        mine = [i for i in group.items if i["id"] == "liveness-529"]
        self.assertEqual([(i["subject"], i["ids"], i["tried"]) for i in mine],
                         [("old", [1, 99], ["ATT old", "AllTheThings abc"])])
        self.assertIn("liveness-529", group.stored)

    def test_stored_item_with_other_id_stays_and_hides_its_ids(self):
        group, _ = self.run_group(lambda argv: (0, ""), diff=[],
                                  stored=[self.stored("other", [1])])
        self.assertEqual([i["id"] for i in group.items], ["other", "faction-2719"])

    def test_written_catalog_is_reported_when_questie_data_fails(self):
        def broken(*a):
            raise OSError("no QuestieDB")
        change = {"path": reputation.FILES[0], "added": 3, "removed": 1, "header_only": False}
        group, _ = self.run_group(lambda argv: (0, ""), diff=[], changed=[change], baked=broken)
        self.assertTrue(group.failed)
        self.assertEqual(group.changes, [change])

    def test_failed_preview_skips_the_write(self):
        group, _ = self.run_group(lambda argv: (2, "no cache"), diff=[])
        self.assertTrue(any(s["step"] == "rep rewards" and "preview failed" in s["reason"]
                            for s in group.skips))


if __name__ == "__main__":
    unittest.main()
