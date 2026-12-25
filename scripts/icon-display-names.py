#!/usr/bin/env python3
import argparse
import csv
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from klhdata import iconpack  # noqa: E402

MAX_NAMES = 200
ICON_IDS = 12


def rows(directory, table, *fields):
    with (directory / (table + '.csv')).open(encoding='utf-8-sig', newline='') as source:
        reader = csv.DictReader(source)
        if not reader.fieldnames or not set(fields).issubset(reader.fieldnames):
            raise ValueError(f'{table}: missing columns {fields}')
        for row in reader:
            yield tuple(row[field] for field in fields)


def aliases(directory, name_table, name_field, icon_table, id_field, icon_field):
    names = {int(i): name.strip().lower() for i, name in rows(directory, name_table, 'ID', name_field) if name.strip()}
    result = defaultdict(set)
    matched = set()
    for i, icon in rows(directory, icon_table, id_field, icon_field):
        i, icon = int(i), int(icon)
        if icon > 0 and i in names:
            result[icon].add(names[i])
            matched.add(i)
    print(f'{name_table}: {len(matched)}/{len(names)} named IDs, {len(result)} icons, {sum(map(len, result.values()))} aliases')
    return result


def icon_ids(directory, name_table, name_field, icon_table, id_field, icon_field):
    named = {int(i) for i, name in rows(directory, name_table, 'ID', name_field) if name.strip()}
    result = defaultdict(set)
    for i, icon in rows(directory, icon_table, id_field, icon_field):
        i, icon = int(i), int(icon)
        if icon > 0 and i in named:
            result[icon].add(i)
    return result


def id_list(ids):
    ordered = sorted(ids)
    text = ','.join(str(i) for i in ordered[:ICON_IDS])
    if len(ordered) > ICON_IDS:
        text += ';%d' % len(ordered)
    return text


def id_pair(spells, items):
    return f'{id_list(spells)}|{id_list(items)}'


def generate(directory, build, forever, output, ids_output=None):
    ids_output = ids_output or output.with_name(output.name.replace('IconDisplayNames', 'IconIDs'))
    if Path(ids_output).resolve() == Path(output).resolve():
        raise SystemExit('--ids-output is required when --output is not named IconDisplayNames*.lua')
    items = aliases(directory, 'ItemSparse', 'Display_lang', 'Item', 'ID', 'IconFileDataID')
    spells = aliases(directory, 'SpellName', 'Name_lang', 'SpellMisc', 'SpellID', 'SpellIconFileDataID')
    for icon, names in spells.items():
        items[icon].update(names)
    generic = [icon for icon, names in items.items() if len(names) > MAX_NAMES]
    for icon in generic:
        del items[icon]
    print(f'{build}: dropped {len(generic)} placeholder icons with more than {MAX_NAMES} names')
    print(f'{build}: {len(items)} icons, {sum(map(len, items.values()))} distinct icon/name pairs')
    guard = f'if {"not " if forever else ""}ns.IS_FOREVER then return end'
    iconpack.write(output, {'display': {icon: chr(0).join(sorted(names)) for icon, names in items.items()}},
                   [guard, f'-- Generated from wago.tools DB2 CSV build {build}.'])
    spells = icon_ids(directory, 'SpellName', 'Name_lang', 'SpellMisc', 'SpellID', 'SpellIconFileDataID')
    things = icon_ids(directory, 'ItemSparse', 'Display_lang', 'Item', 'ID', 'IconFileDataID')
    icons = (set(spells) | set(things)) - set(generic)
    print(f'{build}: {len(icons)} icons with spell or item ids, at most {ICON_IDS} each')
    iconpack.write(ids_output,
                   {'ids': {icon: id_pair(spells.get(icon, ()), things.get(icon, ())) for icon in icons}},
                   [guard, f'-- Generated from wago.tools DB2 CSV build {build}: "spell ids|item ids" per icon,'
                    f' the lowest {ICON_IDS} named ones, ";" and the total when there are more.'])

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Generate edition-specific item and spell icon display-name aliases.')
    parser.add_argument('edition', choices=('retail', 'forever'))
    parser.add_argument('build')
    parser.add_argument('csv_dir', type=Path)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--ids-output', type=Path)
    args = parser.parse_args()
    output = args.output or Path('Data/Icons') / ('IconDisplayNames' + args.edition.title() + '.lua')
    ids_output = args.ids_output or (None if args.output else Path('Data/Icons') / ('IconIDs' + args.edition.title() + '.lua'))
    generate(args.csv_dir, args.build, args.edition == 'forever', output, ids_output)
