import importlib
import pathlib
import re
import tempfile
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
questions = importlib.import_module('klhdata.questions')
report = importlib.import_module('klhdata.report')

GROUPS = ("reputation", "quests", "maps", "icons", "client")


def read_docs():
    return {p.relative_to(ROOT).as_posix(): p.read_text()
            for p in sorted((ROOT / "docs").rglob("*.md"))
            if "superpowers" not in p.relative_to(ROOT).parts}


def headings(text):
    return {m.group(1).strip() for m in re.finditer(r"^#+ +(.+)$", text, re.M)}


def problems(items, docs):
    out = []
    ids = [i["id"] for i in items]
    for dup in sorted({n for n in ids if ids.count(n) > 1}):
        out.append("id %s is listed more than once" % dup)
    if ids != sorted(ids):
        out.append("open-questions.json is not sorted by id")
    for item in items:
        try:
            report.validate(item)
        except ValueError as err:
            out.append("%s: %s" % (item.get("id"), err))
            continue
        if item["group"] not in GROUPS:
            out.append("%s: unknown group %r" % (item["id"], item["group"]))
        path, _, heading = item["hint"].partition("#")
        if path not in docs:
            out.append("%s: hint names %s, which is not a doc" % (item["id"], path))
        elif heading not in headings(docs[path]):
            out.append("%s: %s has no heading %r" % (item["id"], path, heading))
    return out


def entry(**over):
    base = dict(id="a-b", group="reputation", kind="research", subject="s", ids=[1],
                question="q", tried=["t"], hint="docs/x.md#Head")
    base.update(over)
    return base


DOCS = {"docs/x.md": "# Head\n\nOpen thing.\n"}


class OpenQuestionsTest(unittest.TestCase):
    def test_stored_list_is_valid(self):
        self.assertEqual(problems(questions.load(), read_docs()), [])

    def test_seeded_entry_is_clean(self):
        self.assertEqual(problems([entry()], DOCS), [])

    def test_missing_file_is_empty(self):
        old = questions.FILE
        with tempfile.TemporaryDirectory() as d:
            questions.FILE = pathlib.Path(d) / "none.json"
            try:
                self.assertEqual(questions.load(), [])
            finally:
                questions.FILE = old

    def test_bad_hint(self):
        self.assertIn("not a doc", problems([entry(hint="docs/y.md#Head")], DOCS)[0])
        self.assertIn("no heading", problems([entry(hint="docs/x.md#Nope")], DOCS)[0])

    def test_duplicate_unsorted_and_keys(self):
        self.assertIn("more than once", problems([entry(), entry()], DOCS)[0])
        got = problems([entry(id="b-b"), entry(id="a-b")], DOCS)
        self.assertTrue(any("not sorted" in g for g in got))
        self.assertTrue(any("item keys" in g for g in problems([{"id": "a-b"}], DOCS)))
        self.assertTrue(any("unknown group" in g for g in problems([entry(group="x")], DOCS)))


if __name__ == '__main__':
    unittest.main()
