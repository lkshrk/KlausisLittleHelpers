#!/usr/bin/env python3
import argparse
import csv
from collections import defaultdict
from pathlib import Path

MAX_NAMES = 200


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


def escape(value):
    return ''.join(chr(b) if 32 <= b <= 126 and b not in (34, 92) else f'\\{b:03}' for b in value.encode('utf-8'))


def generate(directory, build, forever, output):
    items = aliases(directory, 'ItemSparse', 'Display_lang', 'Item', 'ID', 'IconFileDataID')
    spells = aliases(directory, 'SpellName', 'Name_lang', 'SpellMisc', 'SpellID', 'SpellIconFileDataID')
    for icon, names in spells.items():
        items[icon].update(names)
    generic = [icon for icon, names in items.items() if len(names) > MAX_NAMES]
    for icon in generic:
        del items[icon]
    print(f'{build}: dropped {len(generic)} placeholder icons with more than {MAX_NAMES} names')
    print(f'{build}: {len(items)} icons, {sum(map(len, items.values()))} distinct icon/name pairs')
    with output.open('w', encoding='ascii') as target:
        target.write(f'local _, ns = ...\nif {"not " if forever else ""}ns.IS_FOREVER then return end\n')
        target.write(f'-- Generated from wago.tools DB2 CSV build {build}.\nns.IconDisplayNames = {{\n')
        for icon, names in sorted(items.items()):
            target.write(f'[{icon}]="{escape(chr(0).join(sorted(names)))}",\n')
        target.write('}\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Generate edition-specific item and spell icon display-name aliases.')
    parser.add_argument('edition', choices=('retail', 'forever'))
    parser.add_argument('build')
    parser.add_argument('csv_dir', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    output = args.output or Path('Data') / ('IconDisplayNames' + args.edition.title() + '.lua')
    generate(args.csv_dir, args.build, args.edition == 'forever', output)
