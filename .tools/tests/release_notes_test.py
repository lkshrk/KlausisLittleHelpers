import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(Path(__file__).resolve().parent))

from klhrelease import notes  # noqa: E402
from release_kit import Repo, env  # noqa: E402

SCRIPT = str(ROOT / "scripts" / "release-notes.py")


def script(repo, *args):
    return subprocess.run([sys.executable, "-I", SCRIPT, *args], cwd=repo.path, capture_output=True, text=True, env=env())


class NotesTest(unittest.TestCase):
    def test_render_keeps_player_topics_in_order(self):
        out = notes.render(["Find crafts\n\n- One.\n- Two.\n", "Fix maps\n\n- Three.\n"])
        self.assertEqual(out, "# What's new\n\n## Find crafts\n\n- One.\n- Two.\n\n## Fix maps\n\n- Three.\n")

    def test_skip_trailer_drops_the_topic(self):
        out = notes.render(["Tooling\n\n- Internal.\n\nRelease-Notes: skip\n", "Fix maps\n\n- Three.\n"])
        self.assertNotIn("Tooling", out)
        self.assertIn("## Fix maps", out)

    def test_trailers_are_never_printed(self):
        out = notes.render(["Fix maps\n\n- Three.\n\nSigned-off-by: x\n"])
        self.assertNotIn("Signed-off-by", out)
        self.assertEqual(out, "# What's new\n\n## Fix maps\n\n- Three.\n")

    def test_mixed_final_paragraph_is_body(self):
        out = notes.render(["Fix maps\n\n- Three.\n\nNote: keep this\nmore text\n"])
        self.assertIn("Note: keep this\nmore text", out)

    def test_only_known_trailer_keys_count(self):
        out = notes.render(["Fix maps\n\n- Three.\n\nFixed: the map pins\nNote: x\n"])
        self.assertIn("Fixed: the map pins\nNote: x", out)
        out = notes.render(["Fix maps\n\n- Three.\n\nco-authored-by: a\nChange-Id: I1\nFixes: #2\nAcked-by: b\nReviewed-by: c\n"])
        self.assertEqual(out, "# What's new\n\n## Fix maps\n\n- Three.\n")

    def test_skip_trailer_ignores_whitespace(self):
        self.assertEqual(notes.render(["Tooling\n\nRelease-Notes: skip \n"]), "# What's new\n")

    def test_multi_paragraph_body(self):
        out = notes.render(["Fix maps\n\nFirst.\n\nSecond.\n\nSigned-off-by: x\n"])
        self.assertEqual(out, "# What's new\n\n## Fix maps\n\nFirst.\n\nSecond.\n")

    def test_merge_commits_are_left_out(self):
        with Repo() as r:
            r.git("checkout", "-q", "-b", "side")
            r.commit("s.txt", "1", "Side topic\n\n- S.")
            r.git("checkout", "-q", "main")
            r.commit("m.txt", "1", "Main topic\n\n- M.")
            r.git("merge", "-q", "--no-ff", "-m", "Merge side", "side")
            subjects = [m.split("\n")[0] for m in notes.messages("0.1.0", "HEAD", r.path)]
            self.assertNotIn("Merge side", subjects)
            self.assertEqual(len(subjects), 2)

    def test_no_tag_exits_2(self):
        with Repo() as r:
            r.git("tag", "-d", "0.1.0")
            res = script(r)
            self.assertEqual(res.returncode, 2)
            self.assertFalse((r.path / "CHANGELOG.md").exists())

    def test_no_player_topic(self):
        self.assertEqual(notes.render([]), "# What's new\n")
        self.assertEqual(notes.render(["Tooling\n\nRelease-Notes: skip\n"]), "# What's new\n")

    def test_check_detects_a_stale_file(self):
        with Repo() as r:
            r.commit("a.txt", "1", "Find crafts\n\n- One.")
            self.assertEqual(script(r, "--check").returncode, 1)
            self.assertEqual(script(r).returncode, 0)
            self.assertEqual((r.path / "CHANGELOG.md").read_text(encoding="utf-8"), "# What's new\n\n## Find crafts\n\n- One.\n")
            self.assertEqual(script(r, "--check").returncode, 0)
            r.commit("b.txt", "2", "Fix maps\n\n- Two.")
            res = script(r, "--check")
            self.assertEqual(res.returncode, 1)
            self.assertIn("CHANGELOG.md is stale", res.stdout)


if __name__ == "__main__":
    unittest.main()
