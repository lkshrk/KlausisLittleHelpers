import importlib
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
MERGE = ROOT / "scripts" / "icon-visual" / "merge.py"
sys.path.insert(0, str(ROOT / "scripts"))
fingerprint = importlib.import_module("klhdata.fingerprint")
SHEETS = {"0001": ["h1", "h2"], "0002": ["h3"]}


def sheet(name, *numbers, tags=("tree", "green"), run=None):
    if run is None:
        run = fingerprint.sheet(SHEETS.get(name.zfill(4), []))
    line = {"sheet": name, "run": run, "items": [{"n": n, "tags": list(tags)} for n in numbers]}
    if run is False:
        del line["run"]
    return json.dumps(line)


class MergeScriptTest(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.root = pathlib.Path(d.name)
        work = self.root / "klh" / "icon-visual" / "work"
        work.mkdir(parents=True)
        (work / "sheets.json").write_text(json.dumps(SHEETS))
        groups = {h: {"members": [["wow", i]]} for i, h in enumerate(("h1", "h2", "h3"), 10)}
        (work / "groups.json").write_text(json.dumps(groups))
        (work / "conflicts.json").write_text("[]")

    def merge(self, *lines, flags=("--fresh",)):
        journal = self.root / "tags.jsonl"
        journal.write_text("\n".join(lines) + "\n")
        env = dict(os.environ, XDG_CACHE_HOME=str(self.root))
        proc = subprocess.run([sys.executable, "-I", str(MERGE), str(journal)] + list(flags),
                              env=env, text=True, capture_output=True)
        return proc.returncode, proc.stdout + proc.stderr

    def test_tags_written_for_another_extraction_are_refused(self):
        code, out = self.merge(sheet("1", 1, 2, run="0123456789"), sheet("2", 1, run=False))
        self.assertEqual(code, 1)
        self.assertIn("merged \n", out)
        self.assertIn("bad 0001: written for another extraction", out)
        self.assertIn("bad 0002: written for another extraction", out)

    def test_fresh_never_writes(self):
        code, out = self.merge(sheet("1", 1, 2), flags=("--fresh", "--write"))
        self.assertEqual(code, 2)
        self.assertIn("--fresh", out)
        self.assertNotIn("merged", out)

    def test_complete_sheets_merge_and_a_left_out_sheet_is_no_error(self):
        code, out = self.merge(sheet("1", 1, 2))
        self.assertEqual(code, 0, out)
        self.assertIn("merged 0001\n", out)
        self.assertIn("left out 0002", out)

    def test_short_sheet_fails_and_is_not_merged(self):
        code, out = self.merge(sheet("1", 1), sheet("2", 1))
        self.assertEqual(code, 1)
        self.assertIn("merged 0002\n", out)
        self.assertIn("bad 0001: numbers missing: 2", out)

    def test_out_of_range_duplicate_and_empty_tags_fail(self):
        for line, words in ((sheet("1", 1, 2, 3), "number 3 is not 1 to 2"),
                            (sheet("1", 1, 1, 2), "number 1 twice"),
                            (sheet("1", 1, 2, tags=("!!",)), "number 1 has no tags")):
            code, out = self.merge(line)
            self.assertEqual(code, 1, out)
            self.assertIn(words, out)
            self.assertIn("merged \n", out)

    def test_unparsed_line_fails_but_good_sheets_merge(self):
        code, out = self.merge(sheet("1", 1, 2), "not json")
        self.assertEqual(code, 1)
        self.assertIn("merged 0001\n", out)
        self.assertIn("unparsed line 2: not JSON", out)

    def test_sheet_twice_and_unknown_sheet_fail(self):
        code, out = self.merge(sheet("1", 1, 2), sheet("1", 1, 2), sheet("9", 1))
        self.assertEqual(code, 1)
        self.assertIn("bad 0001: the sheet is in the file more than once", out)
        self.assertIn("bad 0009: no such sheet", out)

    def test_nested_sheets_are_read(self):
        code, out = self.merge(json.dumps({"result": [json.loads(sheet("2", 1))]}),
                               json.dumps({"text": sheet("1", 1, 2)}))
        self.assertEqual(code, 0, out)
        self.assertIn("merged 0001 0002\n", out)


if __name__ == "__main__":
    unittest.main()
