import importlib
import pathlib
import tempfile
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
questions = importlib.import_module('klhdata.questions')
report = importlib.import_module('klhdata.report')

read_docs = questions.read_docs
problems = questions.problems
update = importlib.import_module('update')


def entry(**over):
    base = dict(id="a-b", group="reputation", kind="research", subject="s", ids=[1],
                question="q", tried=["t"], hint="docs/x.md#Head")
    base.update(over)
    return base


DOCS = {"docs/x.md": "# Head\n\nOpen thing.\n"}


class OpenQuestionsTest(unittest.TestCase):
    def test_stored_list_is_valid(self):
        self.assertEqual(problems(questions.load(), read_docs()), [])

    def test_groups_are_the_update_groups(self):
        self.assertEqual(set(questions.GROUPS), set(update.GROUPS))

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
