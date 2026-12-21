import importlib
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / 'scripts'))
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import release_kit  # noqa: E402
att = importlib.import_module('klhdata.att')

DB = pathlib.Path(".contrib/.db/forever")


def tmp(case):
    d = tempfile.TemporaryDirectory()
    case.addCleanup(d.cleanup)
    return pathlib.Path(d.name)


def put(root, rel, text):
    path = root / DB / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    return str(DB / rel)


class FindTest(unittest.TestCase):
    def test_find_and_commented(self):
        root = tmp(self)
        a = put(root, "zones/a.lua", "q(7181),\nq(71810),\n")
        b = put(root, "zones/b.lua", "-- q(7364)\nquest(7181)\n")
        c = put(root, "zones/c.lua", "{ questID = 9001 }\n")
        got = att.find_quests({7181, 7364, 9001, 718}, root)
        self.assertEqual(got, {
            7181: [(a, False), (b, False)], 7364: [(b, True)], 9001: [(c, False)]})

    def test_missing_db_not_a_hit(self):
        root = tmp(self)
        put(root, "00 - Missing DB/MissingQuests.txt", "q(55),\n")
        self.assertEqual(att.find_quests({55}, root), {})

    def test_same_line_comment(self):
        root = tmp(self)
        a = put(root, "zones/a.lua", "q(1), -- q(2)\n")
        self.assertEqual(att.find_quests({1, 2}, root), {1: [(a, False)], 2: [(a, True)]})

    def test_dashes_inside_strings_are_not_comments(self):
        root = tmp(self)
        lines = ['name = "a--b", q(1)', "-- q(2)", "x = 'it''s' -- q(3)", "x = 'it''s', q(4)",
                 'name = "a\\"--b", q(5)', "t = [[a--b]], q(6)", "t = [==[a]]--b]==], q(7)",
                 'name = "a--b" -- q(8)', 'n = "x" q(9) -- "y"']
        a = put(root, "zones/a.lua", "\n".join(lines) + "\n")
        got = att.find_quests(set(range(1, 10)), root)
        self.assertEqual({q: v[0][1] for q, v in got.items()},
                         {1: False, 2: True, 3: True, 4: False, 5: False, 6: False, 7: False,
                          8: True, 9: False})

    def test_block_comments_span_lines(self):
        root = tmp(self)
        lines = ["q(1),", "--[[Commented out until confirmed", "q(2),", "\tq(3), --]]", "q(4),",
                 "--[==[ q(5) ]] q(6) ]==] q(7)", "t = '--[[', q(8)", "--[[ q(9)"]
        put(root, "zones/a.lua", "\n".join(lines) + "\n")
        got = att.find_quests(set(range(1, 10)), root)
        self.assertEqual({q: v[0][1] for q, v in got.items()},
                         {1: False, 2: True, 3: True, 4: False, 5: True, 6: True, 7: False,
                          8: False, 9: True})

    def test_live_in_a_file_is_not_dead_although_listed_missing(self):
        root = tmp(self)
        put(root, "00 - Missing DB/MissingQuests.txt", "q(7649),\nq(7650),\n")
        put(root, "dungeons & raids/dire maul.lua", "q(7649),\n--[[\nq(7651),\n]]\n")
        liveness = importlib.import_module('klhdata.liveness')
        self.assertEqual(liveness.dead({809: [7649, 7650, 7651]}, root), {809: [7650, 7651]})

    def test_missing_file_absent(self):
        self.assertEqual(att.missing_quests(tmp(self)), set())

    def test_empty_ids(self):
        self.assertEqual(att.find_quests(set(), tmp(self)), {})

    def test_missing_quests(self):
        root = tmp(self)
        put(root, "00 - Missing DB/MissingQuests.txt",
            "q(1),\t-- \tCLASSIC:\nq(73),\n-- note\nq(137), -- x\n")
        self.assertEqual(att.missing_quests(root), {1, 73, 137})


class CommitTest(unittest.TestCase):
    def test_commit_none_without_clone(self):
        self.assertIsNone(att.commit(tmp(self)))

    def test_commit_reads_head(self):
        root = tmp(self)
        release_kit.git(root, "init", "-q")
        release_kit.git(root, "-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "--allow-empty", "-m", "x")
        self.assertEqual(len(att.commit(root)), 40)

    def test_failed_pull_keeps_clone_and_sets_last_error(self):
        root = tmp(self)
        old = (att.folder, att.commit, att._git)
        self.addCleanup(lambda: (setattr(att, "folder", old[0]), setattr(att, "commit", old[1]),
                                 setattr(att, "_git", old[2])))
        att.folder = lambda: root
        att.commit = lambda r=None: "abc"

        def bad(*a, **k):
            raise subprocess.CalledProcessError(1, "git", stderr="offline\n")
        att._git = bad
        self.assertEqual(att.ensure(), (root, "abc"))
        self.assertEqual(att.last_error, "offline")
        att._git = lambda *a, **k: ""
        att.ensure()
        self.assertIsNone(att.last_error)

    def test_existing_clone_is_fetched_then_reset(self):
        root = tmp(self)
        old = (att.folder, att.commit, att._git)
        self.addCleanup(lambda: (setattr(att, "folder", old[0]), setattr(att, "commit", old[1]),
                                 setattr(att, "_git", old[2])))
        att.folder = lambda: root
        att.commit = lambda r=None: "abc"
        calls = []
        att._git = lambda r, *a, **k: calls.append(a) or ""
        att.ensure()
        self.assertEqual(calls, [("fetch", "--depth", "1", "origin", "HEAD"),
                                 ("reset", "--hard", "FETCH_HEAD")])

    def test_timeout_stderr_bytes_decoded(self):
        root = tmp(self)
        old = (att.folder, att.commit, att._git)
        self.addCleanup(lambda: (setattr(att, "folder", old[0]), setattr(att, "commit", old[1]),
                                 setattr(att, "_git", old[2])))
        att.folder = lambda: root
        att.commit = lambda r=None: "abc"

        def bad(*a, **k):
            raise subprocess.TimeoutExpired("git", 1, stderr=b"slow\n")
        att._git = bad
        att.ensure()
        self.assertEqual(att.last_error, "slow")
        att._git = lambda *a, **k: (_ for _ in ()).throw(subprocess.TimeoutExpired("git", 1))
        att.ensure()
        self.assertIn("timed out", att.last_error)

    def test_ensure_without_clone_raises(self):
        cache = tmp(self)
        old = os.environ.get("XDG_CACHE_HOME")
        os.environ["XDG_CACHE_HOME"] = str(cache)
        self.addCleanup(lambda: os.environ.pop("XDG_CACHE_HOME") if old is None
                        else os.environ.__setitem__("XDG_CACHE_HOME", old))
        old_url = att.URL
        att.URL = str(cache / "nope")
        self.addCleanup(setattr, att, "URL", old_url)
        with self.assertRaises(att.AttStale):
            att.ensure()


if __name__ == "__main__":
    unittest.main()
