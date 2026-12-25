#!/usr/bin/env python3
"""Writes Features/CraftDemand/Data/Recipes.lua from SkillLineAbility.csv, SpellReagents.csv, SpellEffect.csv, SpellName.csv,
SpellCooldowns.csv, SpellCategories.csv, ItemEffect.csv, ItemXItemEffect.csv and ItemSparse.csv in <csv-dir>, the wago.tools exports of that build
(https://wago.tools/db2/<Table>/csv?build=<build>).
"""
import argparse
import csv
import importlib.util
import sys
from pathlib import Path

PROFESSIONS = {
    171: "Alchemy", 164: "Blacksmithing", 185: "Cooking", 333: "Enchanting", 202: "Engineering",
    129: "First Aid", 165: "Leatherworking", 186: "Mining", 197: "Tailoring",
}
CREATE_ITEM = 24
LEARN_SPELL = 36
ON_LEARN = 6
COOLDOWN_MS = 3600000
REAGENT_SLOTS = 8
COMMON = 1
UNSELLABLE = (1, 4)
PICKED_UP_TEXT = "Binds when picked up"


def read(folder, table):
    with open(Path(folder) / f"{table}.csv", newline="", encoding="utf-8") as handle:
        return list(csv.DictReader(handle))


def outputs(effects):
    found = {}
    for row in sorted(effects, key=lambda r: (int(r["SpellID"]), int(r["EffectIndex"]))):
        spell, item = int(row["SpellID"]), int(row["EffectItemType"])
        if int(row["Effect"]) != CREATE_ITEM or item <= 0 or int(row["DifficultyID"]) != 0 or spell in found:
            continue
        found[spell] = (item, max(1, int(round(float(row["EffectBasePointsF"])))))
    return found


def reagents(rows):
    found = {}
    for row in rows:
        pairs = []
        for slot in range(REAGENT_SLOTS):
            item, count = int(row[f"Reagent_{slot}"]), int(row[f"ReagentCount_{slot}"])
            if item > 0 and count > 0:
                pairs.append((item, count))
        if pairs:
            found.setdefault(int(row["SpellID"]), pairs)
    return found


def cooldowns(rows):
    found = {}
    for row in rows:
        longest = max(int(row["RecoveryTime"]), int(row["CategoryRecoveryTime"]))
        if longest >= COOLDOWN_MS:
            found[int(row["SpellID"])] = max(found.get(int(row["SpellID"]), 0), longest // 1000)
    return found


def categories(rows):
    return {int(row["SpellID"]): int(row["Category"]) for row in rows
            if int(row["DifficultyID"]) == 0 and int(row["Category"]) > 0}


def teachers(folder, effects):
    effect_of = {int(row["ID"]): (int(row["SpellID"]), int(row["TriggerType"])) for row in read(folder, "ItemEffect")}
    items, found = {}, {}
    for row in read(folder, "ItemXItemEffect"):
        spell, trigger = effect_of.get(int(row["ItemEffectID"]), (0, 0))
        if spell > 0:
            items.setdefault(spell, set()).add(int(row["ItemID"]))
            if trigger == ON_LEARN:
                found.setdefault(spell, set()).add(int(row["ItemID"]))
    for row in effects:
        taught, by = int(row["EffectTriggerSpell"]), int(row["SpellID"])
        if int(row["Effect"]) == LEARN_SPELL and taught > 0 and by in items:
            found.setdefault(taught, set()).update(items[by])
    return found


def load_sibling(name):
    spec = importlib.util.spec_from_file_location(name, Path(__file__).resolve().with_name(name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def foreverdb_bonding(folder):
    if folder is None:
        return {}, set()
    found, missing = load_sibling("foreverdb").item_bondings(folder)
    return {item: text == PICKED_UP_TEXT or 'quest' in str(text).lower() for item, text in found.items()}, missing


def binding(folder, bonding):
    return {**bonding, **{int(row["ID"]): int(row["Bonding"]) in UNSELLABLE for row in read(folder, "ItemSparse")}}


def materials(rows):
    return {reagent for row in rows for reagent, _ in row[5]}


def recipes(folder, bonding, bound=None):
    effects = read(folder, "SpellEffect")
    made, needs, taught = outputs(effects), reagents(read(folder, "SpellReagents")), teachers(folder, effects)
    slow, shared = cooldowns(read(folder, "SpellCooldowns")), categories(read(folder, "SpellCategories"))
    names = {int(row["ID"]): row["Name_lang"] for row in read(folder, "SpellName")}
    sparse = read(folder, "ItemSparse")
    quality = {int(row["ID"]): int(row["OverallQualityID"]) for row in sparse}
    bound = binding(folder, bonding) if bound is None else bound
    found = {}
    for row in read(folder, "SkillLineAbility"):
        line, spell = int(row["SkillLine"]), int(row["Spell"])
        if line not in PROFESSIONS or spell in found or spell not in made or spell not in needs:
            continue
        name = names.get(spell, "").strip()
        if not name:
            continue
        found[spell] = (spell, line, made[spell][0], made[spell][1], name, needs[spell], slow.get(spell),
                        sorted(taught.get(spell, ())), shared.get(spell) if spell in slow else None, quality.get(made[spell][0]),
                        bound.get(made[spell][0]))
    return [found[spell] for spell in sorted(found)]


def quote(text):
    if not text.isascii():
        raise SystemExit(f"non-ASCII recipe name: {text!r}")
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def render(build, rows, farmed=()):
    lines = [
        "local _, ns = ...",
        "",
        f"-- Generated by scripts/recipes-data.py from build {build} (wago.tools DB2 CSVs); never edit by hand.",
        "-- list row: { spell, profession, item, quantity, name, { reagent, count, ... }, cooldown seconds, teach = { teaching item, ... }, group = cooldown category, q = item quality when not common, bop = true when the item binds on pickup or is a quest item }",
        "-- bound: materials that bind on pickup or are quest items, so they have no price",
        "ns.Data = ns.Data or {}",
        "ns.Data.Recipes = {",
        "    professions = {",
    ]
    lines += [f"        [{line}] = {quote(name)}," for line, name in sorted(PROFESSIONS.items(), key=lambda p: p[1])]
    lines += ["    },", "    bound = {"]
    lines += [f"        [{item}] = true," for item in sorted(farmed)]
    lines += ["    },", "    list = {"]
    for spell, line, item, quantity, name, pairs, slow, taught, group, quality, bop in rows:
        flat = ", ".join(f"{reagent}, {count}" for reagent, count in pairs)
        tail = f", {slow}" if slow else ""
        if taught:
            tail += ", teach = { " + ", ".join(str(item) for item in taught) + " }"
        if group:
            tail += f", group = {group}"
        if quality is not None and quality != COMMON:
            tail += f", q = {quality}"
        if bop:
            tail += ", bop = true"
        lines.append(f"        {{ {spell}, {line}, {item}, {quantity}, {quote(name)}, {{ {flat} }}{tail} }},")
    lines += [
        "    },",
        "    byItem = {},",
        "}",
        "",
        "for index, row in ipairs(ns.Data.Recipes.list) do",
        "    local made = ns.Data.Recipes.byItem[row[3]]",
        "    if not made then",
        "        made = {}",
        "        ns.Data.Recipes.byItem[row[3]] = made",
        "    end",
        "    made[#made + 1] = index",
        "end",
        "",
    ]
    return "\n".join(lines)


def main(argv):
    ap = argparse.ArgumentParser(prog="recipes-data.py", description=__doc__)
    ap.add_argument("build")
    ap.add_argument("csv_dir")
    ap.add_argument("--items", help="ForeverDB item records (foreverdb.py fetch-items) for made items without an ItemSparse row")
    ap.add_argument("--unknown", action="store_true", help="print the made items still without a binding instead of writing")
    args = ap.parse_args(argv[1:])
    bonding, missing = foreverdb_bonding(args.items)
    bound = binding(args.csv_dir, bonding)
    rows = recipes(args.csv_dir, bonding, bound)
    used = materials(rows)
    if args.unknown:
        for item in sorted(({row[2] for row in rows} | used) - set(bound) - set(missing)):
            print(item)
        return 0
    target = Path(__file__).resolve().parent.parent / "Features" / "CraftDemand" / "Data" / "Recipes.lua"
    farmed = {item for item in used if bound.get(item)}
    target.write_text(render(args.build, rows, farmed), encoding="ascii")
    unrated = sum(1 for row in rows if row[9] is None)
    unbound = sum(1 for row in rows if row[10] is None)
    loose = len(used - set(bound))
    print(f"wrote {target.name}: {len(rows)} recipes, {unrated} without an item quality, {unbound} without a binding, "
          f"{len(farmed)} bound materials, {loose} materials without a binding")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
