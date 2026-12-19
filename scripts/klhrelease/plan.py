import json

from . import gitx

SUBJECT_MAX = 72


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def _short(sha):
    return sha[:8]


def _resolve(sha, cwd):
    return gitx.run(["rev-parse", "--verify", sha + "^{commit}"], cwd)


def _resolved(plan, cwd):
    out = []
    for t in plan["topics"]:
        shas = []
        for c in t["commits"]:
            try:
                shas.append(_resolve(c, cwd))
            except gitx.GitError:
                shas.append(c)
        out.append(shas)
    return out


def problems(plan, cwd):
    found = []
    base, head = plan["base"], plan["head"]
    try:
        if base != gitx.last_tag(cwd):
            found.append("base %s is not the latest release tag" % base)
    except gitx.GitError as e:
        found.append(str(e))
    if head != gitx.head(cwd):
        found.append("HEAD moved since the plan was made")
    try:
        if plan["branch"] != gitx.branch(cwd):
            found.append("not on branch %s" % plan["branch"])
    except gitx.GitError as e:
        found.append(str(e))
    if not gitx.clean(cwd):
        found.append("working tree is not clean")
    try:
        rng = gitx.commits(base, head, cwd)
        merged = gitx.merges(base, head, cwd)
    except gitx.GitError as e:
        found.append("cannot read range %s..%s: %s" % (base, head, e))
        return found
    for sha in merged:
        found.append("merge commit %s in the range" % _short(sha))
    for sha in gitx.pushed(rng, plan["branch"], cwd):
        found.append("commit %s is already pushed" % _short(sha))

    seen = {}
    resolved = _resolved(plan, cwd)
    for t, shas in zip(plan["topics"], resolved):
        for sha in shas:
            seen.setdefault(sha, []).append(t["subject"])
    for sha in rng:
        n = len(seen.get(sha, []))
        if n == 0:
            found.append("commit %s is in no topic" % _short(sha))
        elif n > 1:
            found.append("commit %s is in several topics: %s" % (_short(sha), ", ".join(seen[sha])))
    for sha, subjects in seen.items():
        if sha not in rng:
            found.append("commit %s (topic %s) is outside %s..%s" % (_short(sha), subjects[0], base, head))

    for t in plan["topics"]:
        subject, body = t.get("subject", ""), t.get("body", "")
        if not subject.strip():
            found.append("a topic has an empty subject")
        if "\n" in subject or "\r" in subject:
            found.append("topic %r: subject has a line break" % subject)
        if "player" in t and not isinstance(t["player"], bool):
            found.append("topic %s: player must be true or false" % subject)
        if not t.get("commits"):
            found.append("topic %s has no commits" % subject)
        if len(subject) > SUBJECT_MAX:
            found.append("topic %s: subject is longer than %d characters" % (subject, SUBJECT_MAX))
        if not body.strip():
            found.append("topic %s: empty body" % subject)
        if not (subject + body).isascii():
            found.append("topic %s: subject or body is not ASCII" % subject)
        if t.get("player", True) and any(x.strip() and not x.startswith("- ") for x in body.strip().split("\n")):
            found.append("topic %s: a player body is bullet lines only" % subject)
    return found


def ordered(plan, cwd):
    rng = gitx.commits(plan["base"], plan["head"], cwd)
    pos = {sha: i for i, sha in enumerate(rng)}
    topics = []
    for t, shas in zip(plan["topics"], _resolved(plan, cwd)):
        topics.append({**t, "commits": sorted(shas, key=lambda s: pos[s])})
    return sorted(topics, key=lambda t: pos[t["commits"][-1]])


def message(topic):
    text = topic["subject"] + "\n\n" + topic["body"].rstrip() + "\n"
    if not topic.get("player", True):
        text += "\nRelease-Notes: skip\n"
    return text
