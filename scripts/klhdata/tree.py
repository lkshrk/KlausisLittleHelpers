"""Whether the working tree holds changes a group run would mix with its own."""
import subprocess

from . import paths


class GitFailed(Exception):
    pass


def dirty(root=None):
    """`git status --porcelain` lines; gitignored files never count."""
    try:
        done = subprocess.run(["git", "status", "--porcelain", "--untracked-files=all"],
                              cwd=root or paths.REPO, capture_output=True, text=True,
                              errors="replace", env=paths.git_env())
    except OSError as e:
        raise GitFailed(str(e))
    if done.returncode != 0:
        lines = done.stderr.strip().splitlines()
        raise GitFailed(lines[-1] if lines else "git status exited %d" % done.returncode)
    out = done.stdout
    return [line for line in out.splitlines() if line.strip()]
