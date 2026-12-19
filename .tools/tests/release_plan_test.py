import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(Path(__file__).resolve().parent))

from klhrelease import gitx, plan  # noqa: E402
from release_kit import Repo  # noqa: E402


def make(repo, topics, **over):
    p = {"base": "0.1.0", "head": repo.git("rev-parse", "HEAD"), "branch": "main", "topics": topics}
    p.update(over)
    return p


def topic(subject, commits, player=True, body="- change"):
    return {"subject": subject, "body": body, "player": player, "commits": commits}


class PlanTest(unittest.TestCase):
    def three(self, repo):
        return [repo.commit("a.txt", "1", "one"), repo.commit("b.txt", "2", "two"), repo.commit("c.txt", "3", "three")]

    def test_last_tag_picks_the_newest_version(self):
        with Repo() as r:
            for t in ("0.2.0", "0.10.0", "v9"):
                r.commit(t + ".txt", t, t)
                r.tag(t)
            self.assertEqual(gitx.last_tag(r.path), "0.10.0")

    def test_good_plan_has_no_problems(self):
        with Repo() as r:
            a, b, c = self.three(r)
            p = make(r, [topic("First", [a[:7], b]), topic("Second", [c])])
            self.assertEqual(plan.problems(p, r.path), [])

    def test_missing_and_duplicate_commits_are_named(self):
        with Repo() as r:
            a, b, c = self.three(r)
            p = make(r, [topic("First", [a, b]), topic("Second", [b])])
            text = "\n".join(plan.problems(p, r.path))
            self.assertIn(c[:8], text)
            self.assertIn(b[:8], text)

    def test_head_moved_is_refused(self):
        with Repo() as r:
            a, b, c = self.three(r)
            p = make(r, [topic("All", [a, b, c])])
            r.commit("d.txt", "4", "four")
            self.assertTrue(any("HEAD moved" in m for m in plan.problems(p, r.path)))

    def test_dirty_tree_is_refused(self):
        with Repo() as r:
            a, b, c = self.three(r)
            p = make(r, [topic("All", [a, b, c])])
            (r.path / "a.txt").write_text("dirty", encoding="utf-8")
            self.assertTrue(any("not clean" in m for m in plan.problems(p, r.path)))

    def test_pushed_commit_is_refused(self):
        with Repo() as r:
            a = r.commit("a.txt", "1", "one")
            r.with_origin()
            self.assertTrue(gitx.ref_exists("refs/remotes/origin/main", r.path))
            b = r.commit("b.txt", "2", "two")
            p = make(r, [topic("All", [a, b])])
            text = "\n".join(plan.problems(p, r.path))
            self.assertIn(a[:8], text)
            self.assertNotIn(b[:8], text)

    def test_merge_in_range_is_refused(self):
        with Repo() as r:
            r.git("checkout", "-q", "-b", "side")
            r.commit("s.txt", "s", "side")
            r.git("checkout", "-q", "main")
            r.commit("m.txt", "m", "main")
            r.git("merge", "-q", "--no-ff", "-m", "merge", "side")
            merge = r.git("rev-parse", "HEAD")
            p = make(r, [topic("All", gitx.commits("0.1.0", "HEAD", r.path))])
            text = "\n".join(plan.problems(p, r.path))
            self.assertIn("merge commit " + merge[:8], text)

    def test_non_ascii_body_is_refused(self):
        with Repo() as r:
            a, b, c = self.three(r)
            p = make(r, [topic("Cafe topic", [a, b, c], body="- caf\u00e9")])
            self.assertTrue(any("Cafe topic" in m and "ASCII" in m for m in plan.problems(p, r.path)))

    def test_ordered_follows_last_commit(self):
        with Repo() as r:
            c1, c2, c3, c4 = [r.commit("f%d.txt" % i, str(i), "c%d" % i) for i in range(4)]
            p = make(r, [topic("A", [c4, c1]), topic("B", [c3, c2])])
            out = plan.ordered(p, r.path)
            self.assertEqual([t["subject"] for t in out], ["B", "A"])
            self.assertEqual(out[1]["commits"], [c1, c4])

    def test_base_is_not_latest_tag(self):
        with Repo() as r:
            a, b, c = self.three(r)
            r.tag("0.2.0")
            p = make(r, [topic("All", [a, b, c])], base="0.1.0")
            self.assertTrue(any("latest release tag" in m for m in plan.problems(p, r.path)))

    def test_newer_tag_on_another_branch_is_ignored(self):
        with Repo() as r:
            r.git("checkout", "-q", "-b", "side")
            r.commit("s.txt", "s", "side")
            r.tag("0.9.0")
            r.git("checkout", "-q", "main")
            self.assertEqual(gitx.last_tag(r.path), "0.1.0")

    def test_branch_mismatch_and_detached_head(self):
        with Repo() as r:
            a, b, c = self.three(r)
            p = make(r, [topic("All", [a, b, c])], branch="other")
            self.assertTrue(any("not on branch other" in m for m in plan.problems(p, r.path)))
            r.git("checkout", "-q", "--detach")
            with self.assertRaises(gitx.GitError):
                gitx.branch(r.path)
            self.assertTrue(any("detached" in m for m in plan.problems(make(r, [topic("All", [a, b, c])]), r.path)))

    def test_subject_and_body_rules(self):
        with Repo() as r:
            a, b, c = self.three(r)
            cases = {"empty subject": topic(" ", [a, b, c]), "longer than 72": topic("x" * 73, [a, b, c]),
                     "empty body": topic("T", [a, b, c], body=" "), "line break": topic("T\nU", [a, b, c]),
                     "no commits": topic("T", []), "bullet lines only": topic("T", [a, b, c], body="- One.\nProse.")}
            for want, t in cases.items():
                with self.subTest(want):
                    self.assertTrue(any(want in m for m in plan.problems(make(r, [t]), r.path)), want)

    def test_commit_outside_range_and_duplicate_in_topic(self):
        with Repo() as r:
            a, b, c = self.three(r)
            start = r.git("rev-parse", "0.1.0")
            text = "\n".join(plan.problems(make(r, [topic("All", [a, b, c, start])]), r.path))
            self.assertIn("outside", text)
            self.assertIn(start[:8], text)
            text = "\n".join(plan.problems(make(r, [topic("All", [a, a, b, c])]), r.path))
            self.assertIn("several topics", text)

    def test_player_must_be_a_bool(self):
        with Repo() as r:
            a, b, c = self.three(r)
            t = topic("All", [a, b, c])
            t["player"] = "yes"
            self.assertTrue(any("All" in m and "player" in m for m in plan.problems(make(r, [t]), r.path)))

    def test_message_without_player_key_is_a_player_topic(self):
        self.assertEqual(plan.message({"subject": "S", "body": "b"}), "S\n\nb\n")

    def test_message_adds_the_skip_trailer_only_for_non_player(self):
        yes = plan.message(topic("S", [], player=True, body="- b\n\n"))
        no = plan.message(topic("S", [], player=False, body="- b"))
        self.assertEqual(yes, "S\n\n- b\n")
        self.assertTrue(no.endswith("\nRelease-Notes: skip\n"))


if __name__ == "__main__":
    unittest.main()
