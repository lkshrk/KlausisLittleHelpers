"""Write what a worked group was built from into scripts/data/sources.json."""
from . import builds

OWN = {"client": ("forever", "retail"), "reputation": ("foreverdb", "att", "questie")}
WHY = {"quests": "questie is recorded with the reputation group",
       "maps": "maps owns no key in sources.json",
       "icons": "icons owns no key in sources.json"}


def values(rep, name):
    group = rep.groups[name]
    return {k: group.used[k] for k in OWN.get(name, ()) if group.used.get(k)}


def run(rep, name):
    """Exit code: 1 when the group is missing or failed, else 0."""
    out = rep.group("record")
    check = "sources.json " + name
    out.checks = [c for c in out.checks if c["name"] != check]
    group = rep.groups.get(name)
    if group is None:
        out.check(check, False, "the report has no %s group; run it first" % name)
        return 1
    if group.failed:
        bad = ", ".join(c["name"] for c in group.checks if not c["ok"])
        out.check(check, False, "not recorded: %s has failed checks (%s)" % (name, bad))
        return 1
    found = values(rep, name)
    if not found:
        why = WHY.get(name) or "the %s group noted none of %s" % (name, ", ".join(OWN[name]))
        out.check(check, True, "nothing to record: %s" % why)
        return 0
    data = builds.load_sources()
    data.update(found)
    builds.save_sources(data)
    out.check(check, True, ", ".join("%s %s" % kv for kv in sorted(found.items())))
    return 0
