"""Reputation factions: the ones the Rep Finder lists and the client's unlisted ones."""
import csv

from . import paths, questie

FILE = "Features/RepFinder/Data/Factions.lua"


def listed():
    """(ids in file order, notLive quest ranges by faction id, names by faction id) of the Rep Finder."""
    mod = questie.readers()
    rows = mod.faction_table((paths.REPO / FILE).read_text(encoding="utf-8"))
    return ([f["id"] for f in rows], mod.not_live(rows), {f["id"]: f["name"] for f in rows})


def number(value):
    try:
        return int(value)
    except (TypeError, ValueError):
        return 0


def unlisted(faction_csv, listed_ids, questie_rep_factions):
    with open(faction_csv, encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f))
    headers = {number(r.get("ParentFactionID")) for r in rows}
    out = []
    for r in rows:
        fid = number(r.get("ID"))
        if (number(r.get("ReputationIndex")) < 0 or fid in listed_ids
                or fid not in questie_rep_factions or fid in headers):
            continue
        out.append({"id": fid, "name": r.get("Name_lang", ""),
                    "parent": number(r.get("ParentFactionID"))})
    return sorted(out, key=lambda x: x["id"])
