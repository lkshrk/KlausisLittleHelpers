import shutil
import subprocess
import tempfile
from pathlib import Path

from klhdata import paths

from . import gitx, plan as plans

TAIL = 20
LIBS = "Libs"


def _git(args, cwd, env=None):
    p = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, env=paths.git_env(env))
    return p.returncode, (p.stdout + p.stderr).strip()


def _tail(text):
    return "\n".join(text.split("\n")[-TAIL:])


def _staged(cwd):
    code, _ = _git(["diff", "--cached", "--quiet"], cwd)
    return code != 0


def ignored_libs(cwd):
    out = gitx.run(["ls-files", "-o", "-i", "--exclude-standard", "--directory", "--", LIBS + "/"], cwd)
    return [x.rstrip("/") for x in out.split("\n") if x.endswith("/")]


def libs_problems(plan, cwd):
    try:
        tracked = gitx.run(["ls-tree", "--name-only", plan["head"], LIBS], cwd)
    except gitx.GitError:
        return []
    if tracked and not ignored_libs(cwd):
        return ["%s/ has no fetched libraries; run scripts/libs.sh first" % LIBS]
    return []


def _copy_libs(dirs, cwd, wt):
    for d in dirs:
        shutil.copytree(Path(cwd) / d, wt / d, symlinks=True)


def _leaked(sha, dirs, wt):
    if not dirs:
        return []
    names = gitx.run(["ls-tree", "--name-only", sha, "--", *dirs], wt)
    return [x for x in names.split("\n") if x]


def _topic(t, wt, msgfile, cwd):
    for sha in t["commits"]:
        code, out = _git(["cherry-pick", "-n", sha], wt)
        if code != 0:
            _git(["cherry-pick", "--abort"], wt)
            _git(["reset", "-q", "--hard"], wt)
            return "commit %s does not apply: %s" % (sha[:8], _tail(out))
    if not _staged(wt):
        return "empty topic: %s" % t["subject"]
    msgfile.write_text(plans.message(t), encoding="utf-8")
    who = gitx.author(t["commits"][-1], cwd)
    env = {"GIT_AUTHOR_NAME": who["name"], "GIT_AUTHOR_EMAIL": who["email"], "GIT_AUTHOR_DATE": who["date"]}
    code, out = _git(["commit", "-q", "-F", str(msgfile)], wt, env)
    if code != 0:
        _git(["reset", "-q", "--hard"], wt)
        return "commit failed: %s" % _tail(out)
    return None


COPIED_CONFIG = r"^(user\..*|gpg\..*|commit\.gpgsign)$"


def _config_file(cwd):
    return Path(gitx.run(["rev-parse", "--path-format=absolute", "--git-common-dir"], cwd)) / "config"


def _clone(cwd, base, dest):
    hooks = gitx.run(["rev-parse", "--path-format=absolute", "--git-path", "hooks"], cwd)
    code, out = _git(["config", "-z", "--get-regexp", COPIED_CONFIG], cwd)
    pairs = [(x.split("\n", 1) + ["true"])[:2] for x in out.split("\0") if x] if code == 0 else []
    gitx.run(["clone", "-q", "--shared", "--no-checkout", str(Path(cwd).resolve()), str(dest)], cwd)
    gitx.run(["remote", "remove", "origin"], dest)
    gitx.run(["config", "core.hooksPath", hooks], dest)
    for key, value in pairs:
        gitx.run(["config", "--add", key, value], dest)
    gitx.run(["checkout", "-q", "--detach", base], dest)


def _build(plan, cwd, tmp, res):
    topics = plans.ordered(plan, cwd)
    libs = ignored_libs(cwd)
    wt = tmp / "clone"
    _clone(cwd, gitx.run(["rev-parse", plan["base"] + "^{commit}"], cwd), wt)
    _copy_libs(libs, cwd, wt)
    for t in topics:
        err = _topic(t, wt, tmp / "message.txt", cwd)
        leaked = [] if err else _leaked("HEAD", libs, wt)
        if leaked:
            err = "commit would add ignored libraries: %s" % ", ".join(leaked)
        res["topics"].append({"subject": t["subject"], "ok": err is None, "error": err})
        if err:
            res["error"] = "topic %s failed" % t["subject"]
            return
    head = gitx.head(wt)
    gitx.run(["fetch", "-q", "--no-tags", str(wt), "HEAD"], cwd)
    if gitx.run(["rev-parse", "FETCH_HEAD"], cwd) != head:
        raise gitx.GitError("fetching the new history back did not bring %s" % head[:8])
    res["head"] = head
    res["tree_match"] = gitx.tree(head, cwd) == gitx.tree(plan["head"], cwd)
    if not res["tree_match"]:
        res["error"] = "the new tree differs from %s" % plan["head"][:8]
    res["ok"] = res["tree_match"]


def build(plan, cwd):
    res = {"ok": False, "head": None, "topics": [], "tree_match": False, "error": None}
    config = _config_file(cwd)
    before = config.read_bytes()
    tmp = Path(tempfile.mkdtemp(prefix="klh-squash-"))
    try:
        _build(plan, cwd, tmp, res)
    except (gitx.GitError, KeyError, ValueError, OSError) as e:
        res["ok"] = False
        res["error"] = str(e)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
        if config.read_bytes() != before:
            config.write_bytes(before)
            res["ok"] = False
            res["error"] = "%s changed during the build (a hook or another session); restored it, do not apply" % config
    return res


def backup_name(plan, cwd):
    return "backup/pre-release-%s-%s" % (plan["base"], gitx.run(["rev-parse", plan["head"]], cwd)[:7])


def problems(plan, cwd):
    return plans.problems(plan, cwd) + libs_problems(plan, cwd)


def refusals(plan, cwd):
    found = problems(plan, cwd)
    try:
        name = backup_name(plan, cwd)
    except gitx.GitError as e:
        return found + [str(e)]
    if gitx.ref_exists("refs/heads/" + name, cwd):
        found.append("backup branch %s already exists" % name)
    return found


def recheck(plan, cwd):
    return plans.problems(plan, cwd)


def _move(plan, res, cwd):
    found = recheck(plan, cwd)
    if found:
        res["ok"] = False
        res["error"] = "nothing moved: " + "; ".join(found)
        return
    old = plan["head"]
    try:
        gitx.run(["update-ref", "-m", "release squash", "refs/heads/" + plan["branch"], res["head"], old], cwd)
    except gitx.GitError as e:
        res["ok"] = False
        res["error"] = "nothing moved: %s moved during the build (%s)" % (plan["branch"], e)
        return
    name = backup_name(plan, cwd)
    try:
        gitx.run(["branch", name, old], cwd)
        res["backup"] = name
        gitx.run(["reset", "-q"], cwd)
    except gitx.GitError as e:
        res["ok"] = False
        res["error"] = "the branch moved, but %s; the old head is %s" % (e, old)
        return
    if not gitx.clean(cwd) or gitx.tree("HEAD", cwd) != gitx.tree(old, cwd):
        res["ok"] = False
        res["error"] = "the branch moved but the tree is not %s; restore it from %s" % (gitx.tree(old, cwd)[:8], name)


def apply(plan, cwd):
    found = refusals(plan, cwd)
    if found:
        return {"ok": False, "head": None, "topics": [], "tree_match": False, "error": "nothing moved: " + "; ".join(found)}
    res = build(plan, cwd)
    if not res["ok"]:
        res["error"] = "nothing moved: " + (res["error"] or "the build failed")
        return res
    _move(plan, res, cwd)
    if res.get("backup"):
        res["commits"] = gitx.commits(plan["base"], "HEAD", cwd)
    return res
