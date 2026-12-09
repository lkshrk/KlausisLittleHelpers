import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("curseforge", ROOT / "scripts" / "curseforge.py")
assert spec and spec.loader
cf = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cf)


class ConvertTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        (self.root / "docs").mkdir()

    def tearDown(self):
        self.tmp.cleanup()

    def test_skip_blocks_are_removed(self):
        text = "<!-- curseforge:skip -->\n# Title\n<!-- /curseforge:skip -->\n\nIntro.\n\n<!-- curseforge:skip -->\nDev only.\n<!-- /curseforge:skip -->\n\n## Credits\n"
        self.assertEqual(cf.convert(text, self.root), "Intro.\n\n## Credits\n")

    def test_relative_links_become_github_urls(self):
        text = "[License](LICENSE) [docs](docs/) [a](docs/a.md#part) [web](https://x.org) [top](#credits)"
        self.assertEqual(
            cf.convert(text, self.root),
            "[License](%s/blob/main/LICENSE) [docs](%s/tree/main/docs) "
            "[a](%s/blob/main/docs/a.md#part) [web](https://x.org) [top](#credits)\n" % (cf.REPO, cf.REPO, cf.REPO),
        )

    def test_existing_directory_without_slash_is_a_tree_link(self):
        self.assertEqual(cf.absolute("docs", self.root), cf.REPO + "/tree/main/docs")

    def test_unbalanced_markers_fail(self):
        for text in ("<!-- curseforge:skip -->\nx\n", "x\n<!-- /curseforge:skip -->\n",
                     "<!-- curseforge:skip -->\n<!-- curseforge:skip -->\n<!-- /curseforge:skip -->\n"):
            with self.assertRaises(ValueError):
                cf.convert(text, self.root)

    def test_committed_description_matches_readme(self):
        self.assertEqual(cf.main(["--check"]), 0, "run scripts/curseforge.py")


if __name__ == "__main__":
    unittest.main()
