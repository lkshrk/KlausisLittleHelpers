import os
import subprocess
import tempfile

SCRIPT = os.path.abspath("scripts/release.sh")
for key in [key for key in os.environ if key.startswith("GIT_")]:
    del os.environ[key]


def git(cwd, *args):
    return subprocess.run(["git", *args], check=True, cwd=cwd, capture_output=True, text=True).stdout.strip()


def release(answers, arg="patch"):
    """Runs the script against a local origin; answers are what the fake gh says, one per poll."""
    with tempfile.TemporaryDirectory() as root:
        origin, work, tools = (os.path.join(root, name) for name in ("origin", "work", "tools"))
        os.mkdir(tools)
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", origin], check=True)
        subprocess.run(["git", "clone", "-q", origin, work], check=True, capture_output=True)
        for key, value in (("user.name", "t"), ("user.email", "t@example.invalid"), ("commit.gpgsign", "false"),
                           ("tag.gpgsign", "false"), ("core.hooksPath", "/dev/null")):
            git(work, "config", key, value)
        git(work, "checkout", "-q", "-B", "main")
        git(work, "commit", "-q", "--allow-empty", "-m", "one")
        git(work, "tag", "1.2.3")
        git(work, "push", "-q", "origin", "main", "1.2.3")
        git(work, "commit", "-q", "--allow-empty", "-m", "two")
        says = os.path.join(root, "says")
        with open(says, "w", encoding="utf-8") as handle:
            handle.write("\n".join(answers) + "\n")
        with open(os.path.join(tools, "gh"), "w", encoding="utf-8") as handle:
            handle.write(f'#!/bin/bash\ngit --git-dir="{origin}" tag -l >> "{root}/tags-seen"\nhead -1 "{says}"\nsed -i 1d "{says}"\n')
        os.chmod(os.path.join(tools, "gh"), 0o755)
        env = {**os.environ, "PATH": tools + ":" + os.environ["PATH"], "KLH_CI_POLL": "0"}
        run = subprocess.run(["bash", SCRIPT, arg], cwd=work, env=env, input="y\n", capture_output=True, text=True, timeout=60)
        with open(os.path.join(root, "tags-seen"), encoding="utf-8") as handle:
            seen = set(handle.read().split())
        head = git(work, "rev-parse", "HEAD")
        assert git(origin, "rev-parse", "main") == head, "the branch is pushed"
        assert seen == {"1.2.3"}, "no new tag while CI runs"
        tags = git(origin, "tag", "-l").split()
        if "1.2.4" in tags:
            assert git(origin, "rev-parse", "1.2.4^{commit}") == head
        assert tags == git(work, "tag", "-l").split(), "no tag is left behind locally"
        return run, tags


ran, found = release(["", "in_progress  7", "completed success 7"])
assert ran.returncode == 0 and found == ["1.2.3", "1.2.4"], (ran, found)

ran, found = release(["in_progress  7", "completed failure 7"])
assert ran.returncode == 1 and found == ["1.2.3"], (ran, found)
assert "nothing was tagged" in ran.stderr and "gh run rerun 7 --failed" in ran.stderr, ran.stderr

print("release_script_test: ok")
