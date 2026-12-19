import os
import subprocess
import tempfile
from pathlib import Path

GIT_REPO_VARS = ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR", "GIT_OBJECT_DIRECTORY",
                 "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_PREFIX")
QUIET_CONFIG = {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_SYSTEM": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}


def env(extra=None):
    out = {k: v for k, v in os.environ.items() if k not in GIT_REPO_VARS}
    out.update(QUIET_CONFIG)
    out.update(extra or {})
    return out


def git(root, *args):
    p = subprocess.run(["git", *args], cwd=root, capture_output=True, text=True, env=env())
    if p.returncode != 0:
        raise RuntimeError("git %s: %s" % (" ".join(args), p.stderr))
    return p.stdout.rstrip("\n")


class Repo:
    def __init__(self):
        self.tmp = tempfile.TemporaryDirectory()
        base = Path(self.tmp.name)
        self.path = base / "repo"
        self.origin = base / "origin.git"
        self.hooks = base / "hooks"
        self.path.mkdir()
        self.hooks.mkdir()
        self.n = 0

    def git(self, *args, cwd=None):
        return git(cwd or self.path, *args)

    def __enter__(self):
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        self.git("config", "core.hooksPath", str(self.hooks))
        self.commit("start.txt", "start\n", "Start")
        self.tag("0.1.0")
        return self

    def __exit__(self, *exc):
        self.tmp.cleanup()

    def commit(self, path, text, msg):
        f = self.path / path
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(text, encoding="utf-8")
        self.git("add", path)
        self.git("commit", "-q", "-m", msg)
        return self.git("rev-parse", "HEAD")

    def tag(self, name):
        self.git("tag", name)

    def with_origin(self):
        self.git("init", "-q", "--bare", "-b", "main", str(self.origin), cwd=self.path.parent)
        self.git("remote", "add", "origin", str(self.origin))
        self.git("push", "-q", "origin", "HEAD")
        return self
