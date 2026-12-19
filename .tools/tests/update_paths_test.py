import importlib.util
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / 'scripts' / 'klhdata' / 'paths.py'


def load():
    spec = importlib.util.spec_from_file_location('klh_paths', SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


P = load()
Path = pathlib.Path
ROOT = "/g/World of Warcraft"


class PathsTest(unittest.TestCase):
    def test_root_from_root(self):
        self.assertEqual(P.game_root({"WOW_DIR": ROOT}), Path(ROOT))

    def test_root_from_flavor(self):
        for tail in ("/_forever_", "/_retail_", "/_forever_/"):
            self.assertEqual(P.game_root({"WOW_DIR": ROOT + tail}), Path(ROOT))

    def test_wow_root_wins(self):
        self.assertEqual(P.game_root({"WOW_ROOT": "/a", "WOW_DIR": "/b"}), Path("/a"))

    def test_default(self):
        self.assertEqual(P.game_root({}), Path("/mnt/stuff/Games/World of Warcraft"))

    def test_flavor(self):
        self.assertEqual(P.flavor("wowf", {"WOW_DIR": "/g/_forever_"}), Path("/g/_forever_"))
        self.assertEqual(P.flavor("wow", {"WOW_DIR": "/g"}), Path("/g/_retail_"))
        with self.assertRaises(ValueError):
            P.flavor("nope", {})

    def test_addons_and_toc(self):
        env = {"WOW_DIR": "/g"}
        self.assertEqual(P.addons("wowf", env), Path("/g/_forever_/Interface/AddOns"))
        self.assertEqual(P.questie_toc(env), Path("/g/_forever_/Interface/AddOns/QuestieDB/QuestieDB_Forever.toc"))

    def test_cache_respects_xdg(self):
        with tempfile.TemporaryDirectory() as tmp:
            old = os.environ.get("XDG_CACHE_HOME")
            os.environ["XDG_CACHE_HOME"] = tmp
            try:
                got = P.cache("x")
            finally:
                if old is None:
                    del os.environ["XDG_CACHE_HOME"]
                else:
                    os.environ["XDG_CACHE_HOME"] = old
            self.assertEqual(got, Path(tmp) / "klh" / "x")
            self.assertFalse(got.exists())

    def test_importing_the_scripts_creates_no_cache(self):
        repo = SCRIPT.parents[2]
        code = ("import importlib.util, sys\n"
                "sys.path.insert(0, %r)\n"
                "import tools\n"
                "s = importlib.util.spec_from_file_location('b', %r)\n"
                "m = importlib.util.module_from_spec(s)\n"
                "s.loader.exec_module(m)\n"
                % (str(repo / 'scripts' / 'terrain'), str(repo / 'scripts' / 'icon-visual' / 'build.py')))
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_CACHE_HOME=tmp)
            run = subprocess.run([sys.executable, "-I", "-c", code], env=env,
                                 capture_output=True, text=True)
            self.assertEqual(run.returncode, 0, run.stderr)
            self.assertEqual(list(pathlib.Path(tmp).iterdir()), [])


if __name__ == '__main__':
    unittest.main()
