import json
import os
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(Path(__file__).resolve().parent))

from klhrelease import gitx, squash  # noqa: E402
from release_kit import QUIET_CONFIG, Repo, env  # noqa: E402

os.environ.update(QUIET_CONFIG)


def make(repo, topics):
    return {"base": "0.1.0", "head": repo.git("rev-parse", "HEAD"), "branch": "main", "topics": topics}


def topic(subject, commits, player=True):
    return {"subject": subject, "body": "- " + subject.lower(), "player": player, "commits": commits}


def worktrees(repo):
    return [x for x in repo.git("worktree", "list", "--porcelain").split("\n") if x.startswith("worktree ")]


def four(repo):
    return [repo.commit("f%d.txt" % i, str(i), "c%d" % i) for i in range(4)]


class SquashTest(unittest.TestCase):
    def test_dry_run_builds_matching_tree_and_leaves_main(self):
        with Repo() as r:
            c = four(r)
            p = make(r, [topic("Alpha", [c[0], c[2]]), topic("Beta", [c[1], c[3]])])
            res = squash.build(p, r.path)
            self.assertTrue(res["ok"], res)
            self.assertTrue(res["tree_match"])
            self.assertEqual([t["ok"] for t in res["topics"]], [True, True])
            self.assertEqual(r.git("rev-parse", "HEAD"), p["head"])
            self.assertEqual(r.git("branch", "--show-current"), "main")
            self.assertEqual(len(worktrees(r)), 1)

    def test_apply_rewrites_history_and_keeps_a_backup(self):
        with Repo() as r:
            c = four(r)
            p = make(r, [topic("Beta", [c[1], c[3]], player=False), topic("Alpha", [c[0], c[2]])])
            old_tree = gitx.tree(p["head"], r.path)
            res = squash.apply(p, r.path)
            self.assertTrue(res["ok"], res)
            self.assertEqual(r.git("rev-list", "--count", "0.1.0..HEAD"), "2")
            self.assertEqual(r.git("log", "--reverse", "--format=%s", "0.1.0..HEAD").split("\n"), ["Alpha", "Beta"])
            self.assertTrue(r.git("log", "-1", "--format=%B", "HEAD").rstrip().endswith("Release-Notes: skip"))
            self.assertNotIn("Release-Notes", r.git("log", "-1", "--format=%B", "HEAD~1"))
            self.assertEqual(gitx.tree("HEAD", r.path), old_tree)
            self.assertEqual(res["backup"], "backup/pre-release-0.1.0-" + p["head"][:7])
            self.assertEqual(r.git("rev-parse", res["backup"]), p["head"])
            self.assertEqual(res["commits"], gitx.commits("0.1.0", "HEAD", r.path))
            self.assertTrue(gitx.clean(r.path))
            self.assertEqual(len(worktrees(r)), 1)

    def test_author_comes_from_the_topics_last_commit(self):
        with Repo() as r:
            a = r.commit("a.txt", "1", "one")
            (r.path / "b.txt").write_text("2", encoding="utf-8")
            r.git("add", "b.txt")
            who = env({"GIT_AUTHOR_DATE": "2026-01-02T03:04:05+00:00", "GIT_AUTHOR_NAME": "Other"})
            subprocess.run(["git", "commit", "-q", "-m", "two"], cwd=r.path, env=who, check=True)
            b = r.git("rev-parse", "HEAD")
            want = r.git("log", "-1", "--format=%aI %an", b)
            self.assertRegex(want, r"^2026-01-02T03:04:05(\+00:00|Z) Other$")
            res = squash.apply(make(r, [topic("All", [a, b])]), r.path)
            self.assertTrue(res["ok"], res)
            self.assertNotEqual(r.git("rev-parse", "HEAD"), b)
            self.assertEqual(r.git("log", "-1", "--format=%aI %an"), want)

    def test_conflicting_order_names_the_topic(self):
        with Repo() as r:
            a1 = r.commit("f.txt", "one\n", "a1")
            b = r.commit("f.txt", "two\n", "b")
            a2 = r.commit("g.txt", "g\n", "a2")
            p = make(r, [topic("Alpha", [a1, a2]), topic("Beta", [b])])
            res = squash.build(p, r.path)
            self.assertFalse(res["ok"])
            self.assertIsNone(res["head"])
            beta = [t for t in res["topics"] if t["subject"] == "Beta"][0]
            self.assertFalse(beta["ok"])
            self.assertIn(b[:8], beta["error"])
            self.assertEqual(len(worktrees(r)), 1)
            self.assertEqual(r.git("rev-parse", "HEAD"), p["head"])
            self.assertTrue(gitx.clean(r.path))

    def test_empty_topic_is_reported(self):
        with Repo() as r:
            a = r.commit("a.txt", "1", "one")
            r.git("revert", "--no-edit", "HEAD")
            b = r.git("rev-parse", "HEAD")
            res = squash.build(make(r, [topic("Undo", [a, b])]), r.path)
            self.assertFalse(res["ok"])
            self.assertEqual(res["topics"][0]["error"], "empty topic: Undo")
            self.assertEqual(len(worktrees(r)), 1)

    def test_failing_hook_stops_and_cleans_up(self):
        with Repo() as r:
            c = four(r)
            hook = r.hooks / "pre-commit"
            hook.write_text("#!/bin/sh\necho 'hook says no'\nexit 1\n", encoding="utf-8")
            hook.chmod(0o755)
            p = make(r, [topic("All", c)])
            res = squash.apply(p, r.path)
            self.assertFalse(res["ok"])
            self.assertIn("hook says no", res["topics"][0]["error"])
            self.assertEqual(len(worktrees(r)), 1)
            self.assertEqual(r.git("branch", "--list", "backup/*"), "")
            self.assertEqual(r.git("rev-parse", "HEAD"), p["head"])

    def test_second_apply_refuses(self):
        with Repo() as r:
            c = four(r)
            p = make(r, [topic("All", c)])
            self.assertTrue(squash.apply(p, r.path)["ok"])
            head = r.git("rev-parse", "HEAD")
            res = squash.apply(p, r.path)
            self.assertFalse(res["ok"])
            self.assertIn("HEAD moved", res["error"])
            self.assertEqual(r.git("rev-parse", "HEAD"), head)

    def test_second_apply_names_the_backup_branch(self):
        with Repo() as r:
            c = four(r)
            p = make(r, [topic("All", c)])
            r.git("branch", squash.backup_name(p, r.path))
            res = squash.apply(p, r.path)
            self.assertFalse(res["ok"])
            self.assertIn(squash.backup_name(p, r.path), res["error"])
            self.assertEqual(r.git("rev-parse", "HEAD"), p["head"])

    def libs_repo(self, r):
        r.commit(".gitignore", "/Libs/*/\n", "ignore libs")
        r.commit("Libs/embeds.xml", "<Ui/>\n", "embeds")
        r.git("tag", "-f", "0.1.0")
        lib = r.path / "Libs" / "Foo" / "x.lua"
        lib.parent.mkdir(parents=True)
        lib.write_text("lib\n", encoding="utf-8")
        hook = r.hooks / "pre-commit"
        hook.write_text("#!/bin/sh\ncat Libs/Foo/x.lua || exit 1\n", encoding="utf-8")
        hook.chmod(0o755)
        return [r.commit("a.lua", "1", "one"), r.commit("b.lua", "2", "two")]

    def test_hooks_see_the_fetched_libs_and_never_commit_them(self):
        with Repo() as r:
            c = self.libs_repo(r)
            p = make(r, [topic("All", c)])
            self.assertEqual(squash.problems(p, r.path), [])
            res = squash.apply(p, r.path)
            self.assertTrue(res["ok"], res)
            self.assertEqual(r.git("ls-tree", "-r", "--name-only", "HEAD", "Libs"), "Libs/embeds.xml")
            self.assertEqual(len(worktrees(r)), 1)
            self.assertTrue(gitx.clean(r.path))

    def test_hook_needing_libs_fails_without_them(self):
        with Repo() as r:
            c = self.libs_repo(r)
            (r.path / "Libs" / "Foo" / "x.lua").unlink()
            (r.path / "Libs" / "Foo").rmdir()
            p = make(r, [topic("All", c)])
            self.assertTrue(any("scripts/libs.sh" in m for m in squash.problems(p, r.path)))
            res = squash.apply(p, r.path)
            self.assertFalse(res["ok"])
            self.assertIn("scripts/libs.sh", res["error"])
            self.assertFalse(squash.build(p, r.path)["ok"])
            self.assertEqual(r.git("rev-parse", "HEAD"), p["head"])

    def test_cli_bad_plan_file(self):
        script = str(ROOT / "scripts" / "release-squash.py")
        with Repo() as r:
            path = Path(r.tmp.name) / "plan.json"
            for text in (None, "{not json", json.dumps({"topics": []})):
                if text is not None:
                    path.write_text(text, encoding="utf-8")
                with self.subTest(text):
                    p = subprocess.run([sys.executable, "-I", script, str(path)], cwd=r.path, env=env(),
                                       capture_output=True, text=True)
                    self.assertEqual(p.returncode, 2, p.stdout + p.stderr)
                    self.assertIn("cannot read plan", p.stdout)
                    self.assertNotIn("Traceback", p.stderr)

    def test_cli_exit_codes(self):
        script = str(ROOT / "scripts" / "release-squash.py")
        with Repo() as r:
            c = four(r)
            path = Path(r.tmp.name) / "plan.json"
            path.write_text(json.dumps(make(r, [topic("All", c[:3])])), encoding="utf-8")
            p = subprocess.run([sys.executable, "-I", script, str(path)], cwd=r.path, env=env(), capture_output=True, text=True)
            self.assertEqual(p.returncode, 2, p.stdout + p.stderr)
            self.assertIn("in no topic", p.stdout)
            path.write_text(json.dumps(make(r, [topic("All", c)])), encoding="utf-8")
            p = subprocess.run([sys.executable, "-I", script, str(path)], cwd=r.path, env=env(), capture_output=True, text=True)
            self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
            self.assertIn("ok All", p.stdout)
            self.assertIn("tree: identical", p.stdout)
            p = subprocess.run([sys.executable, "-I", script, str(path), "--apply"], cwd=r.path, env=env(), capture_output=True, text=True)
            self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
            self.assertIn("backup: backup/pre-release-0.1.0-", p.stdout)
            self.assertIn(r.git("rev-parse", "HEAD"), p.stdout)


if __name__ == "__main__":
    unittest.main()
