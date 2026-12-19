import re
import subprocess

from klhdata import paths


class GitError(Exception):
    pass


def run(args, cwd, env=None):
    p = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, env=paths.git_env(env))
    if p.returncode != 0:
        raise GitError(p.stderr.strip() or "git %s failed" % " ".join(args))
    out = p.stdout
    return out[:-1] if out.endswith("\n") else out


def _lines(out):
    return [x for x in out.split("\n") if x]


def last_tag(cwd):
    tags = [t for t in _lines(run(["tag", "--merged", "HEAD", "--sort=-version:refname"], cwd)) if re.fullmatch(r"\d+\.\d+\.\d+", t)]
    if not tags:
        raise GitError("no release tag found")
    return tags[0]


def commits(base, head, cwd):
    return _lines(run(["rev-list", "--reverse", "%s..%s" % (base, head)], cwd))


def merges(base, head, cwd):
    return _lines(run(["rev-list", "--reverse", "--merges", "%s..%s" % (base, head)], cwd))


def ref_exists(ref, cwd):
    try:
        run(["rev-parse", "--verify", "--quiet", ref + "^{commit}"], cwd)
        return True
    except GitError:
        return False


def pushed(shas, branch, cwd):
    ref = "refs/remotes/origin/" + branch
    if not ref_exists(ref, cwd):
        return []
    out = []
    for sha in shas:
        try:
            run(["merge-base", "--is-ancestor", sha, ref], cwd)
            out.append(sha)
        except GitError:
            pass
    return out


def clean(cwd):
    return run(["status", "--porcelain"], cwd) == ""


def tree(rev, cwd):
    return run(["rev-parse", rev + "^{tree}"], cwd)


def head(cwd):
    return run(["rev-parse", "HEAD"], cwd)


def branch(cwd):
    name = run(["branch", "--show-current"], cwd)
    if not name:
        raise GitError("HEAD is detached")
    return name


def author(sha, cwd):
    name, email, date = run(["show", "-s", "--format=%an%n%ae%n%aI", sha], cwd).split("\n")
    return {"name": name, "email": email, "date": date}
