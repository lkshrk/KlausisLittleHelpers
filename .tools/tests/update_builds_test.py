import importlib
import json
import os
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / 'scripts'))
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import release_kit  # noqa: E402
builds = importlib.import_module('klhdata.builds')
fingerprint = importlib.import_module('klhdata.fingerprint')
compare = importlib.import_module('klhdata.compare')

BUILD_INFO = (
    "Branch!STRING:0|Active!DEC:1|Build Key!HEX:16|CDN Key!HEX:16|Version!STRING:0"
    "|KeyRing!HEX:16|Product!STRING:0\n"
    "us|1|aaaa|bbbb|12.1.7.71586|cccc|wow\n"
    "us|1|dddd|eeee|1.60.1.71542|ffff|wowf\n"
)


def tmp(case):
    d = tempfile.TemporaryDirectory()
    case.addCleanup(d.cleanup)
    return pathlib.Path(d.name)


class BuildsTest(unittest.TestCase):
    def test_installed(self):
        f = tmp(self) / ".build.info"
        f.write_text(BUILD_INFO)
        self.assertEqual(builds.installed("wowf", f), "1.60.1.71542")
        self.assertEqual(builds.installed("wow", f), "12.1.7.71586")
        with self.assertRaises(ValueError):
            builds.installed("nope", f)

    def test_questie_version(self):
        f = tmp(self) / "q.toc"
        f.write_text("## Title: x\n## Version: 1.1.15\n## Notes: y\n")
        self.assertEqual(builds.questie_version(f), "1.1.15")

    def test_foreverdb_build(self):
        old = os.environ.get("XDG_CACHE_HOME")
        os.environ["XDG_CACHE_HOME"] = str(tmp(self))
        self.addCleanup(lambda: os.environ.pop("XDG_CACHE_HOME") if old is None
                        else os.environ.__setitem__("XDG_CACHE_HOME", old))
        self.assertIsNone(builds.foreverdb_build())
        marker = pathlib.Path(os.environ["XDG_CACHE_HOME"]) / "klh" / "foreverdb" / "current.json"
        marker.parent.mkdir(parents=True, exist_ok=True)
        marker.write_text(json.dumps({"build": "1.60.1.71346", "complete": False}))
        self.assertIsNone(builds.foreverdb_build())
        marker.write_text(json.dumps({"build": "1.60.1.71346", "complete": True}))
        self.assertEqual(builds.foreverdb_build(), "1.60.1.71346")


class ProvenanceTest(unittest.TestCase):
    def test_provenance_and_sources(self):
        root, cache = tmp(self), tmp(self)
        saved = {k: os.environ.get(k) for k in ("WOW_ROOT", "WOW_DIR", "XDG_CACHE_HOME")}
        self.addCleanup(lambda: [os.environ.pop(k, None) if v is None
                                 else os.environ.__setitem__(k, v) for k, v in saved.items()])
        os.environ["WOW_ROOT"] = str(root)
        os.environ.pop("WOW_DIR", None)
        os.environ["XDG_CACHE_HOME"] = str(cache)
        (root / ".build.info").write_text(BUILD_INFO)
        toc = root / "_forever_" / "Interface" / "AddOns" / "QuestieDB" / "QuestieDB_Forever.toc"
        toc.parent.mkdir(parents=True)
        toc.write_text("## Version: 1.1.15\n")
        marker = cache / "klh" / "foreverdb" / "current.json"
        marker.parent.mkdir(parents=True)
        marker.write_text(json.dumps({"build": "1.60.1.71346", "complete": True}))
        self.assertEqual(builds.provenance(), {
            "forever": "1.60.1.71542", "retail": "12.1.7.71586", "questie": "1.1.15",
            "foreverdb": "1.60.1.71346", "att": None})
        old = builds.SOURCES
        builds.SOURCES = root / "sources.json"
        self.addCleanup(setattr, builds, "SOURCES", old)
        data = {"forever": "1", "att": None}
        builds.save_sources(data)
        self.assertEqual(builds.load_sources(), data)


class FingerprintTest(unittest.TestCase):
    def test_digest_and_due(self):
        d = tmp(self)
        a, b = d / "a.txt", d / "b.txt"
        a.write_bytes(b"one")
        b.write_bytes(b"two")
        first = fingerprint.digest([a, b])
        self.assertEqual(first, fingerprint.digest([b, a]))
        a.write_bytes(b"uno")
        self.assertNotEqual(first, fingerprint.digest([a, b]))
        self.assertNotEqual(first, fingerprint.digest([b, a], ["x"]))

    def test_missing_file(self):
        d = tmp(self)
        a = d / "a.txt"
        a.write_bytes(b"one")
        gone = d / "gone.txt"
        first = fingerprint.digest([a, gone])
        gone.write_bytes(b"x")
        self.assertNotEqual(first, fingerprint.digest([a, gone]))

    def test_due_mark(self):
        old = os.environ.get("XDG_CACHE_HOME")
        os.environ["XDG_CACHE_HOME"] = str(tmp(self))
        self.addCleanup(lambda: os.environ.pop("XDG_CACHE_HOME") if old is None
                        else os.environ.__setitem__("XDG_CACHE_HOME", old))
        self.assertTrue(fingerprint.due("s", "abc"))
        fingerprint.mark("s", "abc")
        self.assertFalse(fingerprint.due("s", "abc"))
        self.assertTrue(fingerprint.due("s", "abd"))
        self.assertTrue(fingerprint.due("other", "abc"))


def git(root, *args):
    release_kit.git(root, *args)


class CompareTest(unittest.TestCase):
    def test_changes(self):
        root = tmp(self)
        git(root, "init", "-q")
        git(root, "config", "user.name", "t")
        git(root, "config", "user.email", "t@example.com")
        git(root, "config", "commit.gpgsign", "false")
        (root / "h.lua").write_text("-- Generated by x.py from build 1\nlocal a = 1\n")
        (root / "d.lua").write_text("-- Generated by x.py from build 1\nlocal a = 1\n")
        git(root, "add", "-A")
        git(root, "commit", "-q", "-m", "init")
        (root / "h.lua").write_text("-- Generated by x.py from build 2\nlocal a = 1\n")
        (root / "d.lua").write_text("-- Generated by x.py from build 1\nlocal a = 2\n")
        (root / "n.lua").write_text("-- Generated by x.py from build 2\n")
        got = {c["path"]: c for c in
               compare.changes(["h.lua", "d.lua", "n.lua", "same.lua"], root)}
        self.assertTrue(got["h.lua"]["header_only"])
        self.assertEqual((got["h.lua"]["added"], got["h.lua"]["removed"]), (1, 1))
        self.assertFalse(got["d.lua"]["header_only"])
        self.assertEqual(got["n.lua"]["added"], 1)
        self.assertEqual(got["n.lua"]["removed"], 0)
        self.assertTrue(got["n.lua"]["header_only"])
        self.assertNotIn("same.lua", got)

    def test_removed_comment_line_is_data(self):
        root = tmp(self)
        git(root, "init", "-q")
        git(root, "config", "user.name", "t")
        git(root, "config", "user.email", "t@example.com")
        git(root, "config", "commit.gpgsign", "false")
        (root / "c.lua").write_text("-- Generated by x.py from build 1\n-- note\nlocal a = 1\n")
        (root / "e.lua").write_text("")
        git(root, "add", "-A")
        git(root, "commit", "-q", "-m", "init")
        (root / "c.lua").write_text("-- Generated by x.py from build 2\nlocal a = 1\n")
        (root / "u.lua").write_text("")
        got = {c["path"]: c for c in compare.changes(["c.lua", "e.lua", "u.lua"], root)}
        self.assertFalse(got["c.lua"]["header_only"])
        self.assertFalse(got["u.lua"]["header_only"])
        self.assertNotIn("e.lua", got)


if __name__ == "__main__":
    unittest.main()
