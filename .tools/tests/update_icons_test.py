import importlib
import importlib.util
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
icons = importlib.import_module('klhdata.icons')
fetch = importlib.import_module('klhdata.iconfetch')
questions = importlib.import_module('klhdata.questions')
lists = importlib.import_module('klhdata.iconlists')
report = importlib.import_module('klhdata.report')

REAL_ONE = lists.one
LISTFILE = "53;interface/icons/inv_misc_questionmark.blp\n"


class IconsTest(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.root = pathlib.Path(d.name)
        (self.root / "Data").mkdir()
        self.names([1, 2, 3])
        self.tags([3])
        self.qfile = self.root / "open-questions.json"
        self.qfile.write_text("[]\n")
        self.blp = self.root / "fixture.blp"
        self.blp.write_bytes(b"BLP2" + b"\x01" * 16)
        cache = tempfile.TemporaryDirectory()
        self.addCleanup(cache.cleanup)
        self.cache = pathlib.Path(cache.name)
        self.calls = []
        self.failing = set()
        self.casc_calls = []
        self.casc_result = {1: self.blp, 2: None}
        self.download_ok = True
        self.lists = {"1.60.1.71542": {1, 2}, "12.1.7.71586": {1}}
        patches = [
            mock.patch.dict(os.environ, {"XDG_CACHE_HOME": cache.name}),
            mock.patch.object(icons.paths, "REPO", self.root),
            mock.patch.object(questions, "FILE", self.qfile),
            mock.patch.object(icons.builds, "installed", side_effect=self.installed),
            mock.patch.object(icons.builds, "load_sources", return_value={}),
            mock.patch.object(lists, "one", side_effect=self.one),
            mock.patch.object(icons.proc, "step", side_effect=self.step),
            mock.patch.object(icons.compare, "changes", return_value=[]),
            mock.patch.object(fetch, "download", side_effect=self.download),
            mock.patch.object(fetch, "MIN_SIZE", 10),
            mock.patch.object(fetch.wago, "casc", side_effect=self.casc),
        ]
        for p in patches:
            p.start()
            self.addCleanup(p.stop)

    def installed(self, product, *a):
        return {"wowf": "1.60.1.71542", "wow": "12.1.7.71586"}[product]

    def one(self, build):
        return set(self.lists[build]), "ManifestInterfaceData"

    def names(self, ids):
        body = "".join('[%d]="icon %d",' % (i, i) for i in ids)
        (self.root / "Data" / "IconNames.lua").write_text("ns.IconNames = {\n%s\n}\n" % body)

    def tags(self, ids):
        body = "".join('[%d]="tag",' % i for i in ids)
        (self.root / "Data" / "IconVisualTags.lua").write_text("ns.IconVisualTags = {\n%s\n}\n" % body)

    def step(self, group, name, argv, **kw):
        self.calls.append((name, argv))
        ok = name not in self.failing
        group.check(name, ok, "")
        return ok

    def download(self, url, dest):
        if not self.download_ok:
            raise OSError("offline")
        pathlib.Path(dest).write_text(LISTFILE)

    def casc(self, i, **kw):
        self.casc_calls.append(i)
        result = self.casc_result.get(i, FileNotFoundError)
        if result is FileNotFoundError:
            raise FileNotFoundError(str(i))
        return result

    def run_group(self, **flags):
        rep = report.Report(self.root / "report")
        icons.run(rep, types.SimpleNamespace(**flags))
        return rep.groups["icons"]

    def stored(self):
        return json.loads(self.qfile.read_text())

    def test_decodable_goes_to_extra_and_encrypted_to_question(self):
        g = self.run_group()
        self.assertFalse(g.failed)
        extra = json.loads((self.cache / "klh" / "icon-visual" / "extra.json").read_text())
        self.assertEqual(len(extra), 1)
        self.assertEqual(list(extra.values())[0]["members"], [["wowf", 1], ["wow", 1]])
        self.assertEqual([c[0] for c in self.calls],
                         ["icon catalog", "icon extraction", "icon extraction (wago.tools files)"])
        self.assertIn("--extra", self.calls[-1][1])
        (item,) = self.stored()
        self.assertEqual((item["id"], item["group"], item["ids"]), ("icons-encrypted", "icons", [2]))
        self.assertEqual(item["subject"], "Encrypted icons")
        self.assertTrue(item["tried"][0].startswith("wago.tools casc "))
        self.assertEqual([i["id"] for i in g.items], ["icons-encrypted"])

    def test_nothing_untagged_makes_no_sheet_and_clears_question(self):
        self.tags([1, 2, 3])
        self.qfile.write_text(json.dumps([{
            "id": "icons-encrypted", "group": "icons", "kind": "research", "subject": "Encrypted icons",
            "ids": [2], "question": "q", "tried": ["x"], "hint": "h"}]))
        g = self.run_group()
        self.assertEqual(self.casc_calls, [])
        self.assertEqual(self.stored(), [])
        self.assertEqual(g.items, [])
        self.assertEqual([c[0] for c in self.calls], ["icon catalog", "icon extraction"])

    def test_other_groups_questions_are_kept(self):
        other = {"id": "x", "group": "quests", "kind": "decision", "subject": "s", "ids": [],
                 "question": "q", "tried": [], "hint": ""}
        self.qfile.write_text(json.dumps([other]))
        self.run_group()
        self.assertEqual([i["id"] for i in self.stored()], ["icons-encrypted", "x"])

    def test_decodable_id_leaves_the_question(self):
        self.run_group()
        self.casc_result = {2: self.blp}
        self.run_group()
        self.assertEqual(self.stored(), [])

    def test_tried_date_is_kept_while_ids_stay_the_same(self):
        self.run_group()
        first = self.stored()
        first[0]["tried"] = ["wago.tools casc 2020-01-01"]
        self.qfile.write_text(json.dumps(first))
        self.run_group()
        self.assertEqual(self.stored()[0]["tried"], ["wago.tools casc 2020-01-01"])

    def test_locally_extracted_id_is_not_fetched(self):
        local = self.cache / "klh" / "icon-visual" / "wowf"
        local.mkdir(parents=True)
        (local / "1.bin").write_bytes(b"BLP2x")
        self.run_group()
        self.assertEqual(self.casc_calls, [2])

    def test_missing_on_wago_is_not_a_question(self):
        self.casc_result = {1: FileNotFoundError, 2: None}
        g = self.run_group()
        self.assertEqual(self.stored()[0]["ids"], [2])
        note = [c for c in g.checks if c["name"] == "wago.tools fallback"][0]
        self.assertIn("1 not on wago.tools", note["tail"])

    def test_ids_no_installed_build_lists_are_not_fetched(self):
        self.names([1, 2, 3, 4])
        g = self.run_group()
        self.assertEqual(sorted(self.casc_calls), [1, 2])
        note = [c for c in g.checks if c["name"] == "wago.tools fallback"][0]
        self.assertIn("1 listfile-only icons not fetched", note["tail"])
        self.assertEqual(self.stored()[0]["ids"], [2])

    def test_id_only_in_spellmisc_is_fetched_with_that_builds_label(self):
        tables = {"1.60.1.71542": {"ManifestInterfaceData": "ID,FilePath,FileName\n2,Interface\\Icons\\,B.blp\n"},
                  "12.1.7.71586": {"SpellMisc": "ID,SpellIconFileDataID\n9,1\n"}}

        def table(build, name, **kw):
            if name not in tables[build]:
                raise FileNotFoundError(name)
            path = self.root / ("%s-%s.csv" % (build, name))
            path.write_text(tables[build][name])
            return path

        with mock.patch.object(lists.wago, "table", side_effect=table):
            with mock.patch.object(lists, "one", side_effect=REAL_ONE):
                self.run_group()
        extra = json.loads((self.cache / "klh" / "icon-visual" / "extra.json").read_text())
        self.assertEqual(list(extra.values())[0]["members"], [["wow", 1]])
        self.assertEqual(self.stored()[0]["ids"], [2])

    def test_server_error_on_a_table_skips_fallback_and_keeps_the_question(self):
        before = [{"id": "icons-encrypted", "group": "icons", "kind": "research",
                   "subject": "Encrypted icons", "ids": [2], "question": "q", "tried": ["x"],
                   "hint": "h"}]
        self.qfile.write_text(json.dumps(before))
        raw = self.qfile.read_text()

        def table(build, name, **kw):
            if name == "Item":
                raise RuntimeError("HTTP 503")
            raise FileNotFoundError(name)

        with mock.patch.object(lists.wago, "table", side_effect=table), \
                mock.patch.object(lists, "one", side_effect=REAL_ONE):
            g = self.run_group()
        self.assertTrue(g.failed)
        self.assertIn("HTTP 503", [c for c in g.checks if c["name"] == "icon lists"][0]["tail"])
        self.assertEqual(self.casc_calls, [])
        self.assertEqual(self.qfile.read_text(), raw)
        self.assertEqual(g.skips[-1]["step"], "wago.tools fallback")
        self.assertEqual([i["id"] for i in g.items], ["icons-encrypted"])

    def test_retail_only_icon_is_labelled_wow(self):
        self.lists["12.1.7.71586"] = {1, 2}
        self.lists["1.60.1.71542"] = {2}
        self.casc_result = {1: self.blp, 2: None}
        self.run_group()
        extra = json.loads((self.cache / "klh" / "icon-visual" / "extra.json").read_text())
        self.assertEqual(list(extra.values())[0]["members"], [["wow", 1]])

    def test_extra_build_runs_only_when_the_files_changed(self):
        self.run_group()
        self.calls.clear()
        g = self.run_group()
        self.assertEqual([c[0] for c in self.calls], ["icon catalog"])
        self.assertIn({"step": "icon extraction (wago.tools files)", "reason": "files unchanged"}, g.skips)
        self.names([1, 2, 3, 4])
        self.lists["1.60.1.71542"] = {1, 2, 4}
        self.casc_result[4] = self.blp
        self.run_group()
        self.assertIn("icon extraction (wago.tools files)", [c[0] for c in self.calls])

    def test_encrypted_ids_are_requested_last(self):
        self.qfile.write_text(json.dumps([{
            "id": "icons-encrypted", "group": "icons", "kind": "research", "subject": "Encrypted icons",
            "ids": [1], "question": "q", "tried": ["x"], "hint": "h"}]))
        self.casc_result = {1: None, 2: self.blp}
        with mock.patch.object(fetch, "MAX_CASC", 1):
            self.run_group()
        self.assertEqual(self.casc_calls, [2])
        self.assertEqual(self.stored()[0]["ids"], [1])

    def test_missing_ids_expire_and_bad_files_count_as_empty(self):
        key = "a|b"
        lists.remember_missing(key, [5], now=1000)
        self.assertEqual(lists.known_missing(key, now=1000 + 3600), {5})
        self.assertEqual(lists.known_missing(key, now=1000 + 8 * 86400), set())
        self.assertEqual(lists.known_missing("other", now=1000), set())
        for bad in ('{"key": "a|b"}', '{"key": "a|b", "ids": [1]}', '[]', 'x'):
            lists._file().write_text(bad)
            self.assertEqual(lists.known_missing(key, now=1000), set())

    def test_missing_ids_are_not_asked_again_for_the_same_build(self):
        self.casc_result = {1: FileNotFoundError, 2: None}
        self.run_group()
        self.casc_calls.clear()
        self.run_group()
        self.assertEqual(self.casc_calls, [2])

    def test_request_bound_is_reported_and_keeps_old_ids(self):
        self.qfile.write_text(json.dumps([{
            "id": "icons-encrypted", "group": "icons", "kind": "research", "subject": "Encrypted icons",
            "ids": [2], "question": "q", "tried": ["x"], "hint": "h"}]))
        with mock.patch.object(fetch, "MAX_CASC", 1):
            g = self.run_group()
        self.assertEqual(self.casc_calls, [1])
        self.assertEqual(self.stored()[0]["ids"], [2])
        note = [c for c in g.checks if c["name"] == "wago.tools fallback"][0]
        self.assertTrue(note["ok"])
        self.assertIn("stopped at 1 requests, 1 ids left", note["tail"])

    def test_rate_limit_fails_the_check_and_keeps_question(self):
        self.qfile.write_text(json.dumps([{
            "id": "icons-encrypted", "group": "icons", "kind": "research", "subject": "Encrypted icons",
            "ids": [2], "question": "q", "tried": ["x"], "hint": "h"}]))
        with mock.patch.object(fetch.wago, "casc", side_effect=fetch.wago.RateLimited("u")):
            g = self.run_group()
        self.assertTrue(g.failed)
        self.assertEqual(self.stored()[0]["ids"], [2])

    def test_extraction_is_skipped_while_inputs_are_unchanged(self):
        self.tags([1, 2, 3])
        self.run_group()
        self.calls.clear()
        g = self.run_group()
        self.assertEqual([c[0] for c in self.calls], ["icon catalog"])
        self.assertEqual(g.skips, [{"step": "icon extraction", "reason": "inputs unchanged"}])
        self.run_group(force=True)
        self.assertIn("icon extraction", [c[0] for c in self.calls])

    def test_sheets_become_research_items(self):
        work = self.cache / "klh" / "icon-visual" / "work"
        work.mkdir(parents=True)
        (work / "sheets.json").write_text(json.dumps({"0001": ["h1", "h2"]}))
        (work / "groups.json").write_text(json.dumps({
            "h1": {"path": "p", "members": [["wowf", 7], ["wow", 7]]},
            "h2": {"path": "q", "members": [["wowf", 5]]}}))
        self.tags([1, 2, 3])
        g = self.run_group()
        (item,) = g.items
        self.assertEqual((item["id"], item["subject"], item["ids"]),
                         ("icons-sheet-0001", "Tag icon sheet", [5, 7]))
        self.assertTrue(item["hint"].endswith("sheets/0001.png"))

    def test_failed_download_uses_the_older_copy(self):
        self.run_group()
        self.download_ok = False
        g = self.run_group()
        note = [c for c in g.checks if c["name"] == "listfile"][0]
        self.assertTrue(note["ok"])
        self.assertIn("older copy", note["tail"])

    def test_failed_download_without_copy_fails(self):
        self.download_ok = False
        g = self.run_group()
        self.assertTrue(g.failed)
        self.assertEqual(self.calls, [])

    def test_implausible_download_is_not_kept(self):
        with mock.patch.object(fetch, "MIN_SIZE", 10000):
            g = self.run_group()
        self.assertTrue(g.failed)
        self.assertEqual(list((self.cache / "klh" / "listfile").iterdir()), [])

    def test_failed_catalog_stops(self):
        self.failing = {"icon catalog"}
        g = self.run_group()
        self.assertTrue(g.failed)
        self.assertEqual(self.casc_calls, [])

    def test_changes_are_reported_when_a_later_step_fails(self):
        change = {"path": icons.NAMES, "added": 4, "removed": 0, "header_only": False}
        self.failing = {"icon extraction"}
        with mock.patch.object(icons.compare, "changes", return_value=[change]):
            g = self.run_group()
        self.assertTrue(g.failed)
        self.assertEqual(g.changes, [change])

    def test_dry_run_changes_nothing(self):
        g = self.run_group(dry_run=True)
        self.assertEqual(len(g.skips), len(icons.STEPS))
        self.assertEqual((self.calls, self.casc_calls), ([], []))
        self.assertEqual(self.stored(), [])
        self.assertFalse((self.cache / "klh" / "listfile").exists())

    def test_merge_runs_merge_script_and_reports_the_tag_file(self):
        journal = self.root / "tags.jsonl"
        journal.write_text("{}\n")
        with mock.patch.object(icons.compare, "changes",
                               return_value=[{"path": icons.TAGS, "added": 2, "removed": 0,
                                              "header_only": False}]):
            rep = report.Report(self.root / "report")
            icons.run(rep, types.SimpleNamespace(rest=["merge", str(journal)]))
        g = rep.groups["icons"]
        name, argv = self.calls[0]
        self.assertEqual(name, "icon tag merge")
        self.assertEqual(argv[-2:], [str(journal), "--write"])
        self.assertEqual(g.changes[0]["path"], icons.TAGS)

    def test_merge_keeps_the_group_and_drops_only_the_merged_sheets(self):
        rep = report.Report(self.root / "report")
        g = rep.group("icons")
        g.check("icon catalog", True, "")
        g.changed("Data/IconNames.lua", 1, 0, False)
        g.changed(icons.TAGS, 9, 9, False)
        for item_id in ("icons-sheet-0001", "icons-sheet-0002", "icons-encrypted"):
            g.item(id=item_id, group="icons", kind="research", subject="s", ids=[],
                   question="q", tried=[], hint="h")
        journal = self.root / "tags.jsonl"
        journal.write_text(json.dumps({"sheet": "1", "items": [{"n": 1, "tags": ["a"]}]}) + "\n")
        tag_change = [{"path": icons.TAGS, "added": 2, "removed": 0, "header_only": False}]
        for _ in range(2):
            with mock.patch.object(icons.compare, "changes", return_value=tag_change):
                icons.run(rep, types.SimpleNamespace(rest=["merge", str(journal)]))
        g = rep.groups["icons"]
        self.assertEqual([i["id"] for i in g.items], ["icons-sheet-0002", "icons-encrypted"])
        self.assertEqual([c["name"] for c in g.checks], ["icon catalog", "icon tag merge"])
        self.assertEqual([(c["path"], c["added"]) for c in g.changes],
                         [("Data/IconNames.lua", 1), (icons.TAGS, 2)])

    def test_failed_merge_keeps_the_sheet_items(self):
        rep = report.Report(self.root / "report")
        rep.group("icons").item(id="icons-sheet-0001", group="icons", kind="research", subject="s",
                                ids=[], question="q", tried=[], hint="h")
        journal = self.root / "tags.jsonl"
        journal.write_text(json.dumps({"sheet": "0001", "items": []}) + "\n")
        self.failing = {"icon tag merge"}
        icons.run(rep, types.SimpleNamespace(rest=["merge", str(journal)]))
        self.assertEqual([i["id"] for i in rep.groups["icons"].items], ["icons-sheet-0001"])

    def test_merged_sheet_names_match_merge_py(self):
        journal = self.root / "tags.jsonl"
        nested = json.dumps({"sheet": "12", "items": []})
        journal.write_text("\n".join([
            json.dumps({"sheet": "0003", "items": []}),
            json.dumps({"result": [{"sheet": "4", "items": []}]}),
            json.dumps({"text": nested}),
            "not json",
            json.dumps({"sheet": 5, "items": []})]) + "\n")
        self.assertEqual(icons.merged_sheets(journal), {"0003", "0004", "0012"})

    def test_merge_of_a_missing_file_fails_without_running(self):
        rep = report.Report(self.root / "report")
        icons.run(rep, types.SimpleNamespace(rest=["merge", str(self.root / "none.jsonl")]))
        self.assertTrue(rep.groups["icons"].failed)
        self.assertEqual(self.calls, [])


class ListsTest(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.root = pathlib.Path(d.name)

    def table(self, files):
        def fake(build, name, **kw):
            if name not in files:
                raise FileNotFoundError(name)
            path = self.root / (name + ".csv")
            path.write_text(files[name])
            return path
        return mock.patch.object(lists.wago, "table", side_effect=fake)

    def test_union_of_manifest_and_columns(self):
        files = {"ManifestInterfaceData": "ID,FilePath,FileName\n1,Interface\\ICONS\\,A.blp\n"
                 "2,Interface\\AbilitiesFrame\\,B.blp\n3,interface/icons/sub/,C.blp\n",
                 "Item": "ID,IconFileDataID\n1,10\n2,0\n", "SpellMisc": "ID,SpellIconFileDataID\n1,11\n"}
        with self.table(files):
            ids, source = lists.one("b")
        self.assertEqual(ids, {1, 3, 10, 11})
        self.assertIn("ManifestInterfaceData 2", source)
        self.assertIn("SpellMisc.SpellIconFileDataID 1", source)

    def test_missing_tables_contribute_nothing(self):
        with self.table({"Item": "ID,IconFileDataID\n1,10\n"}):
            ids, source = lists.one("b")
        self.assertEqual((ids, source), ({10}, "Item.IconFileDataID 1"))

    def test_unreadable_build_fails_the_check(self):
        group = report.Report(self.root).group("icons")
        with self.table({}):
            self.assertIsNone(lists.listed(group, {"wowf": "b"}))
        self.assertTrue(group.failed)


class BuildExtraTest(unittest.TestCase):
    def test_extra_groups_join_before_sheets(self):
        spec = importlib.util.spec_from_file_location(
            "klh_icon_build", SCRIPTS / "icon-visual" / "build.py")
        build = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(build)
        groups = {"h1": {"path": "a", "members": [["wowf", 1]]}}
        by_id = {1: {"wowf": "h1"}}
        extra = {"k1": {"path": "b", "members": [["wowf", 2]]},
                 "k2": {"path": "c", "members": [["wowf", 3], ["wow", 3]]},
                 "k3": {"path": "d", "members": [["wowf", 4]]}}
        with mock.patch.object(build, "digest", side_effect=lambda p: {"b": "h2", "c": "h1", "d": None}[p]):
            build.add_extra(groups, by_id, extra)
        self.assertEqual(groups["h2"]["members"], [["wowf", 2]])
        self.assertEqual(groups["h1"]["members"], [["wowf", 1], ["wowf", 3], ["wow", 3]])
        self.assertEqual(by_id[3], {"wowf": "h1", "wow": "h1"})
        self.assertNotIn(4, by_id)


if __name__ == "__main__":
    unittest.main()
