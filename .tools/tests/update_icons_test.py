import importlib
import importlib.util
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
icons = importlib.import_module('klhdata.icons')
fetch = importlib.import_module('klhdata.iconfetch')
iconpack = importlib.import_module('klhdata.iconpack')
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
        self.merge_out = (0, "merged\n")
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
            mock.patch.object(icons.proc, "capture", side_effect=self.capture),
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
        iconpack.write(self.root / "Data" / "IconNames.lua", {"names": {i: "icon %d" % i for i in ids}})

    def tags(self, ids):
        iconpack.write(self.root / "Data" / "IconVisualTags.lua", {"tags": {i: "tag" for i in ids}, "tagsForever": {}})

    def step(self, group, name, argv, **kw):
        self.calls.append((name, argv))
        ok = name not in self.failing
        group.check(name, ok, "")
        return ok

    def capture(self, argv, env=None, timeout=None):
        self.calls.append(("icon tag merge", argv))
        return self.merge_out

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
                         ["icon catalog", "icon tag trim", "icon extraction",
                          "icon extraction (wago.tools files)"])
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
        self.assertEqual([c[0] for c in self.calls], ["icon catalog", "icon tag trim", "icon extraction"])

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

    def test_tried_history_is_kept_when_the_ids_change(self):
        self.qfile.write_text(json.dumps([{
            "id": "icons-encrypted", "group": "icons", "kind": "research", "subject": "Encrypted icons",
            "ids": [2, 9], "question": "q", "tried": ["Wowhead CDN 2026-12-19"], "hint": "h"}]))
        self.run_group()
        (item,) = self.stored()
        self.assertEqual(item["ids"], [2])
        self.assertEqual(item["tried"][0], "Wowhead CDN 2026-12-19")
        self.assertTrue(item["tried"][1].startswith("wago.tools casc "))
        self.assertNotEqual(item["question"], "q")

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

    def test_server_error_on_a_table_skips_the_catalog_and_keeps_the_question(self):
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
        self.assertEqual(g.skips[-1]["step"], "icon catalog")
        self.assertEqual(self.calls, [])
        self.assertEqual([i["id"] for i in g.items], ["icons-encrypted"])

    def test_catalog_is_built_for_both_clients_and_trims_the_tags(self):
        self.run_group()
        (name, argv), (trim, trim_argv) = self.calls[:2]
        self.assertEqual(name, "icon catalog")
        self.assertEqual(argv[-4:], ["--build", "1.60.1.71542", "--build", "12.1.7.71586"])
        self.assertEqual((trim, trim_argv[-1]), ("icon tag trim", "--trim"))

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
        self.assertEqual([c[0] for c in self.calls], ["icon catalog", "icon tag trim"])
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
        self.assertEqual([c[0] for c in self.calls], ["icon catalog", "icon tag trim"])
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
        self.assertIn('"run": "%s"' % icons.fingerprint.sheet(["h1", "h2"]), item["question"])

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
        self.merge_out = (0, "merged 0001\n")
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
        self.assertFalse(g.failed)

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
        journal.write_text("{}\n")
        self.merge_out = (0, "sheets 1 / 2\nmerged 0001\nleft out 0002\n")
        tag_change = [{"path": icons.TAGS, "added": 2, "removed": 0, "header_only": False}]
        for _ in range(2):
            with mock.patch.object(icons.compare, "changes", return_value=tag_change):
                icons.run(rep, types.SimpleNamespace(rest=["merge", str(journal)]))
        g = rep.groups["icons"]
        self.assertEqual([i["id"] for i in g.items], ["icons-sheet-0002", "icons-encrypted"])
        self.assertEqual([c["name"] for c in g.checks], ["icon catalog", "icon tag merge"])
        self.assertEqual([(c["path"], c["added"]) for c in g.changes],
                         [("Data/IconNames.lua", 1), (icons.TAGS, 2)])

    def test_partly_bad_merge_fails_names_the_sheets_and_keeps_their_items(self):
        rep = report.Report(self.root / "report")
        for item_id in ("icons-sheet-0001", "icons-sheet-0002"):
            rep.group("icons").item(id=item_id, group="icons", kind="research", subject="s",
                                    ids=[], question="q", tried=[], hint="h")
        journal = self.root / "tags.jsonl"
        journal.write_text("{}\n")
        self.merge_out = (1, "merged 0001\nleft out\nbad 0002: numbers missing: 3\nunparsed line 4: not JSON\n")
        icons.run(rep, types.SimpleNamespace(rest=["merge", str(journal)]))
        g = rep.groups["icons"]
        self.assertEqual([i["id"] for i in g.items], ["icons-sheet-0002"])
        check = g.checks[-1]
        self.assertFalse(check["ok"])
        self.assertIn("bad 0002: numbers missing: 3", check["tail"])
        self.assertIn("unparsed line 4", check["tail"])

    def test_failed_merge_keeps_the_sheet_items(self):
        rep = report.Report(self.root / "report")
        rep.group("icons").item(id="icons-sheet-0001", group="icons", kind="research", subject="s",
                                ids=[], question="q", tried=[], hint="h")
        journal = self.root / "tags.jsonl"
        journal.write_text(json.dumps({"sheet": "0001", "items": []}) + "\n")
        self.merge_out = (1, "merged\nbad 0001: numbers missing: 1\n")
        icons.run(rep, types.SimpleNamespace(rest=["merge", str(journal)]))
        self.assertEqual([i["id"] for i in rep.groups["icons"].items], ["icons-sheet-0001"])
        self.assertTrue(rep.groups["icons"].failed)

    def test_merged_names_read_the_merged_line_only(self):
        self.assertEqual(icons.merged_names("sheets 2 / 3\nmerged 0003 0004\nleft out 0005\n"),
                         {"0003", "0004"})
        self.assertEqual(icons.merged_names("merged\n"), set())
        self.assertEqual(icons.merged_names("timed out"), set())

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

    def test_appearance_icons_join_the_union(self):
        with self.table({"ItemAppearance": "ID,DefaultIconFileDataID\n1,12\n2,0\n"}):
            ids, source = lists.one("b")
        self.assertEqual(ids, {12})
        self.assertTrue(source.startswith("ItemAppearance.DefaultIconFileDataID 1; not on wago.tools: "), source)

    def test_cached_table_never_downloads_and_a_missing_one_fails(self):
        with mock.patch.dict(os.environ, {"XDG_CACHE_HOME": str(self.root)}):
            folder = self.root / "klh" / "wago" / "b"
            folder.mkdir(parents=True)
            (folder / "Item.csv").write_text("ID,IconFileDataID\n1,10\n")
            self.assertEqual(lists.cached_table("b", "Item"), folder / "Item.csv")
            with self.assertRaises(ValueError):
                lists.one("b", lists.cached_table)

    def test_a_table_wago_tools_lacked_is_skipped_by_the_catalog_too(self):
        with mock.patch.dict(os.environ, {"XDG_CACHE_HOME": str(self.root)}):
            folder = self.root / "klh" / "wago" / "b"
            folder.mkdir(parents=True)
            for name in ("ManifestInterfaceData", "SpellMisc", "ItemAppearance"):
                lists.wago.missing_mark("b", name).write_text("")
            (folder / "Item.csv").write_text("ID,IconFileDataID\n1,10\n")
            self.assertEqual(lists.one("b", lists.cached_table), ({10}, "Item.IconFileDataID 1; not on wago.tools: "
                             "ManifestInterfaceData, SpellMisc.SpellIconFileDataID, ItemAppearance.DefaultIconFileDataID"))

    def test_missing_tables_contribute_nothing(self):
        with self.table({"Item": "ID,IconFileDataID\n1,10\n"}):
            ids, source = lists.one("b")
        self.assertEqual(ids, {10})
        self.assertIn("not on wago.tools: ManifestInterfaceData", source)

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


class CatalogScriptTest(unittest.TestCase):
    def test_only_picker_icons_and_the_question_mark_are_named(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        root = pathlib.Path(d.name)
        tables = {"ManifestInterfaceData": "ID,FilePath,FileName\n1,Interface\\ICONS\\,A.blp\n",
                  "Item": "ID,IconFileDataID\n1,2\n", "SpellMisc": "ID,SpellIconFileDataID\n1,3\n",
                  "ItemAppearance": "ID,DefaultIconFileDataID\n1,4\n"}
        for build, extra in (("a", {}), ("b", {"Item": "ID,IconFileDataID\n1,5\n"})):
            folder = root / "klh" / "wago" / build
            folder.mkdir(parents=True)
            for name, text in dict(tables, **extra).items():
                (folder / (name + ".csv")).write_text(text)
        listfile = root / "listfile.csv"
        listfile.write_text("".join("%d;interface/icons/icon_%d.blp\n" % (i, i)
                                    for i in (1, 2, 3, 4, 5, 6, 134400)))
        out = root / "IconNames.lua"
        argv = [sys.executable, "-I", str(SCRIPTS / "icon-catalog.py"), str(listfile),
                "--build", "a", "--build", "b", "--output", str(out)]
        env = dict(os.environ, XDG_CACHE_HOME=str(root))
        subprocess.run(argv, env=env, check=True, capture_output=True)
        self.assertEqual(sorted(iconpack.read(out)["names"]), [1, 2, 3, 4, 5, 134400])
        (root / "klh" / "wago" / "b" / "ItemAppearance.csv").unlink()
        failed = subprocess.run(argv, env=env, capture_output=True, text=True)
        self.assertNotEqual(failed.returncode, 0)
        self.assertIn("ItemAppearance.csv is not cached", failed.stderr)
        (root / "klh" / "wago" / "b" / "ItemAppearance.404").write_text("")
        subprocess.run(argv, env=env, check=True, capture_output=True)
        self.assertIn(5, iconpack.read(out)["names"])


class MergeTrimTest(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.root = pathlib.Path(d.name)
        spec = importlib.util.spec_from_file_location("klh_icon_merge", SCRIPTS / "icon-visual" / "merge.py")
        self.merge = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(self.merge)
        patches = [mock.patch.object(self.merge, n, self.root / n) for n in ("OUT", "NAMES", "SHELF")]
        for p in patches:
            p.start()
            self.addCleanup(p.stop)
        printing = mock.patch("builtins.print")
        self.print = printing.start()
        self.addCleanup(printing.stop)
        iconpack.write(self.merge.OUT, {"tags": {1: "a", 2: "b"}, "tagsForever": {2: "c"}})

    def listed(self, ids):
        iconpack.write(self.merge.NAMES, {"names": {i: "x" for i in ids}})

    def tags_kept(self):
        packed = iconpack.read(self.merge.OUT)
        kept = {("all", i, t) for i, t in packed["tags"].items()}
        kept |= {("wowf", i, t) for i, t in packed["tagsForever"].items()}
        if self.merge.SHELF.is_file():
            kept |= {(e, int(i), t) for i, e, t in (r.split("\t") for r in self.merge.SHELF.read_text().splitlines())}
        return kept & {("all", 2, "b"), ("wowf", 2, "c")}

    def test_a_run_killed_at_any_write_loses_no_tag(self):
        real = self.merge.paths.write_text
        start = self.merge.OUT.read_text()
        for back in (False, True):
            for stop in range(1, 4):
                self.merge.OUT.write_text(start)
                self.merge.SHELF.unlink(missing_ok=True)
                self.listed([1])
                if back:
                    self.merge.main(["merge.py", "--trim"])
                    self.listed([1, 2])
                calls = []

                def killed(path, text):
                    calls.append(path)
                    if len(calls) == stop:
                        raise KeyboardInterrupt
                    real(path, text)
                with mock.patch.object(self.merge.paths, "write_text", side_effect=killed):
                    try:
                        self.merge.main(["merge.py", "--trim"])
                    except KeyboardInterrupt:
                        pass
                self.assertEqual(self.tags_kept(), {("all", 2, "b"), ("wowf", 2, "c")}, (back, stop))

    def test_trim_back_into_the_file_from_the_shelf_writes_both(self):
        self.listed([1])
        self.merge.main(["merge.py", "--trim"])
        self.listed([1, 2])
        self.merge.main(["merge.py", "--trim"])
        self.assertEqual(self.merge.SHELF.read_text(), "")
        self.assertEqual(list(self.root.glob("*.tmp")), [])

    def test_summary_counts_only_the_ids_written(self):
        self.listed([1, 10])
        work = self.root / "work"
        work.mkdir()
        (work / "sheets.json").write_text(json.dumps({"0001": ["h1"]}))
        (work / "groups.json").write_text(json.dumps({"h1": {"members": [["wow", 10]]}}))
        (work / "conflicts.json").write_text("[]")
        journal = self.root / "tags.jsonl"
        journal.write_text(json.dumps({"sheet": "0001", "run": self.merge.fingerprint.sheet(["h1"]),
                                       "items": [{"n": 1, "tags": ["red"]}]}) + "\n")
        with mock.patch.object(self.merge, "WORK", work):
            self.assertEqual(self.merge.main(["merge.py", str(journal), "--write"]), 0)
        printed = [" ".join(str(a) for a in c.args) for c in self.print.call_args_list]
        self.assertTrue(any(" ids 2 " in " %s " % line and "shelved 2" in line for line in printed), printed)

    def test_unlisted_tags_wait_on_the_shelf_and_come_back(self):
        self.listed([1])
        self.assertEqual(self.merge.main(["merge.py", "--trim"]), 0)
        packed = iconpack.read(self.merge.OUT)
        self.assertNotIn(2, packed["tags"])
        self.assertNotIn(2, packed["tagsForever"])
        self.assertEqual(self.merge.SHELF.read_text(), "2\tall\tb\n2\twowf\tc\n")
        self.listed([1, 2])
        self.merge.main(["merge.py", "--trim"])
        packed = iconpack.read(self.merge.OUT)
        self.assertEqual(packed["tags"][2], "b")
        self.assertEqual(packed["tagsForever"][2], "c")
        self.assertEqual(self.merge.SHELF.read_text(), "")


class IconPackTest(unittest.TestCase):
    def test_entries_come_back_through_the_lua_escapes(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        path = pathlib.Path(d.name) / "Packed.lua"
        tables = {"display": {7: 'a\x00b "q" \\ caf\u00e9', 3: "x=y"}, "empty": {}}
        iconpack.write(path, tables, ["if ns.IS_FOREVER then return end"])
        text = path.read_text(encoding="ascii")
        self.assertEqual(text, 'local _, ns = ...\nif ns.IS_FOREVER then return end\n'
                               'ns.IconPacked = ns.IconPacked or {}\nns.IconPacked.display = "\\\n'
                               '3=x=y\\\n7=a\\000b \\034q\\034 \\092 caf\\195\\169\\\n"\n'
                               'ns.IconPacked.empty = "\\\n"\n')
        self.assertEqual(iconpack.read(path), tables)
        self.assertEqual(list(pathlib.Path(d.name).glob("*.tmp")), [])

    def test_a_newline_in_a_value_is_refused(self):
        with self.assertRaises(ValueError):
            iconpack.text({"names": {1: "a\nb"}})


if __name__ == "__main__":
    unittest.main()
