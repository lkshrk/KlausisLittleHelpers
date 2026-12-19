import json
import os
import subprocess
import sys
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(Path(__file__).resolve().parent))

from klhrelease import squash  # noqa: E402
from release_kit import QUIET_CONFIG, Repo, env  # noqa: E402

os.environ.update(QUIET_CONFIG)
LEAK = 'd=$(mktemp -d) && cd "$d" && git init -q && git config user.name t && cd / && rm -rf "$d"\n'


def make(repo, commits):
    return {"base": "0.1.0", "head": repo.git("rev-parse", "HEAD"), "branch": "main",
            "topics": [{"subject": "All", "body": "- all", "player": True, "commits": commits}]}


def hook(folder, text):
    folder.mkdir(parents=True, exist_ok=True)
    f = folder / "pre-commit"
    f.write_text("#!/bin/sh\n" + text, encoding="utf-8")
    f.chmod(0o755)


def backups(repo):
    return repo.git("for-each-ref", "--format=%(refname)", "refs/heads/backup")


class SafetyTest(unittest.TestCase):
    def test_a_leaky_test_in_a_topic_cannot_touch_the_repo_config(self):
        with Repo() as r:
            hook(r.hooks, "[ ! -f leak.sh ] || sh leak.sh\n")
            c = [r.commit("leak.sh", LEAK, "leaky test"), r.commit("a.txt", "1", "one")]
            config = (r.path / ".git" / "config").read_bytes()
            res = squash.build(make(r, c), r.path)
            self.assertTrue(res["ok"], res)
            self.assertEqual((r.path / ".git" / "config").read_bytes(), config)

    def test_a_changed_config_is_restored_and_fails_the_build(self):
        with Repo() as r:
            real = r.path / ".git" / "config"
            p = make(r, [r.commit("a.txt", "1", "one")])
            hook(r.hooks, "git config -f '%s' user.name changed\n" % real)
            config = real.read_bytes()
            res = squash.build(p, r.path)
            self.assertFalse(res["ok"])
            self.assertIn("restored", res["error"])
            self.assertIn("another session", res["error"])
            self.assertIn(str(real), res["error"])
            self.assertEqual(real.read_bytes(), config)

    def test_the_clone_gets_the_hooks_folder_and_signing_config(self):
        with Repo() as r:
            out = Path(r.tmp.name) / "seen.txt"
            r.git("config", "--unset", "core.hooksPath")
            r.git("config", "user.signingkey", "key-one")
            r.git("config", "gpg.format", "ssh")
            p = make(r, [r.commit("a.txt", "1", "one")])
            hook(r.path / ".git" / "hooks", "git config user.signingkey > '%s'\ngit config gpg.format >> '%s'\n" % (out, out))
            res = squash.build(p, r.path)
            self.assertTrue(res["ok"], res)
            self.assertEqual(out.read_text(encoding="utf-8"), "key-one\nssh\n")

    def test_a_valueless_boolean_key_is_copied_as_true(self):
        with Repo() as r:
            out = Path(r.tmp.name) / "seen.txt"
            with open(r.path / ".git" / "config", "a", encoding="utf-8") as f:
                f.write("[gpg]\n\tquietflag\n")
            p = make(r, [r.commit("a.txt", "1", "one")])
            hook(r.hooks, "git config --bool gpg.quietflag > '%s'\n" % out)
            res = squash.build(p, r.path)
            self.assertTrue(res["ok"], res)
            self.assertEqual(out.read_text(encoding="utf-8"), "true\n")

    def test_cli_apply_with_a_failing_topic_says_nothing_moved(self):
        script = str(ROOT / "scripts" / "release-squash.py")
        with Repo() as r:
            p = make(r, [r.commit("a.txt", "1", "one")])
            hook(r.hooks, "echo no; exit 1\n")
            path = Path(r.tmp.name) / "plan.json"
            path.write_text(json.dumps(p), encoding="utf-8")
            out = subprocess.run([sys.executable, "-I", script, str(path), "--apply"], cwd=r.path, env=env(),
                                 capture_output=True, text=True)
            self.assertEqual(out.returncode, 1, out.stdout + out.stderr)
            self.assertIn("error: nothing moved: topic All failed", out.stdout)
            self.assertNotIn("backup:", out.stdout)
            self.assertEqual(backups(r), "")
            self.assertEqual(r.git("rev-parse", "HEAD"), p["head"])

    def test_head_moving_during_the_build_refuses(self):
        with Repo() as r:
            p = make(r, [r.commit("a.txt", "1", "one")])
            real = squash.build

            def build(plan, cwd):
                res = real(plan, cwd)
                r.commit("z.txt", "z", "another session")
                return res
            with mock.patch.object(squash, "build", build):
                res = squash.apply(p, r.path)
                moved = r.git("rev-parse", "HEAD")
            self.assertFalse(res["ok"])
            self.assertIn("HEAD moved", res["error"])
            self.assertEqual(r.git("log", "-1", "--format=%s", moved), "another session")
            self.assertEqual(backups(r), "")

    def test_the_move_is_a_compare_and_swap(self):
        with Repo() as r:
            p = make(r, [r.commit("a.txt", "1", "one")])
            real = squash.build

            def build(plan, cwd):
                res = real(plan, cwd)
                r.commit("z.txt", "z", "another session")
                return res
            with mock.patch.object(squash, "build", build), mock.patch.object(squash, "recheck", lambda *a: []):
                res = squash.apply(p, r.path)
            self.assertFalse(res["ok"])
            self.assertIn("moved during the build", res["error"])
            self.assertEqual(r.git("log", "-1", "--format=%s"), "another session")
            self.assertEqual(backups(r), "")

    def test_cli_prints_a_failed_backup_as_one_line(self):
        script = str(ROOT / "scripts" / "release-squash.py")
        with Repo() as r:
            p = make(r, [r.commit("a.txt", "1", "one")])
            r.git("branch", squash.backup_name(p, r.path) + "/x")
            path = Path(r.tmp.name) / "plan.json"
            path.write_text(json.dumps(p), encoding="utf-8")
            out = subprocess.run([sys.executable, "-I", script, str(path), "--apply"], cwd=r.path, env=env(),
                                 capture_output=True, text=True)
            self.assertEqual(out.returncode, 1, out.stdout + out.stderr)
            self.assertNotIn("Traceback", out.stderr)
            errors = [x for x in out.stdout.split("\n") if x.startswith("error:")]
            self.assertEqual(len(errors), 1, out.stdout)
            self.assertIn(p["head"], errors[0])
            self.assertEqual(backups(r), "refs/heads/" + squash.backup_name(p, r.path) + "/x")


if __name__ == "__main__":
    unittest.main()
