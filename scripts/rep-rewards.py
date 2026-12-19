#!/usr/bin/env python3
import argparse
import difflib
import fcntl
import importlib.util
import json
import os
import tempfile
from pathlib import Path
import re
import sys
import subprocess
from urllib.request import Request, urlopen


def load_sibling(name):
    spec = importlib.util.spec_from_file_location(name, Path(__file__).resolve().with_name(name + '.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


sources_module = load_sibling('rep_rewards_sources')
foreverdb_module = load_sibling('foreverdb')
evidence_module = load_sibling('rep_rewards_evidence')
vendors_module = load_sibling('rep_rewards_vendors')
SOURCES, KB, STANDINGS, NOT_IN_FOREVER = sources_module.SOURCES, sources_module.KB, sources_module.STANDINGS, sources_module.NOT_IN_FOREVER
NO_FOREVER_VENDOR = sources_module.NO_FOREVER_VENDOR
discover_factions, parse_rewards, parse_kb, parse_itemsparse = sources_module.discover_factions, sources_module.parse_rewards, sources_module.parse_kb, sources_module.parse_itemsparse
EVIDENCE_BEGIN, EVIDENCE_END = evidence_module.EVIDENCE_BEGIN, evidence_module.EVIDENCE_END
validate_evidence, merge_evidence, runtime_evidence = evidence_module.validate_evidence, evidence_module.merge_evidence, evidence_module.runtime_evidence
catalog_evidence, update_catalog_evidence, render_evidence = evidence_module.catalog_evidence, evidence_module.update_catalog_evidence, evidence_module.render_evidence


class ConflictError(ValueError):
    def __init__(self, message, count=1):
        super().__init__(message)
        self.count = count


def fetch(url, limit):
    request = Request(url, headers={'User-Agent': 'reward-catalog/1.0'})
    with urlopen(request, timeout=30) as response:
        data = response.read(limit + 1)
    if len(data) > limit:
        raise ValueError('source response too large')
    return data.decode('utf-8-sig')

def merge_catalog(catalog, sources, stats=None, integrated=None, sold=frozenset()):
    marker = 'ns.Data.RepRewards = {'
    if catalog.count(marker) != 1:
        raise ValueError('catalog reward table not found uniquely')
    for faction, standings in sorted(sources.items()):
        start = catalog.index(marker) + len(marker)
        depth, boundary = 1, start
        while boundary < len(catalog) and depth:
            if catalog[boundary] in "'\"" or catalog.startswith('--', boundary) or catalog.startswith('[=[', boundary) or catalog.startswith('[[', boundary):
                raise ValueError('unsupported comment or string in reward table')
            depth += (catalog[boundary] == '{') - (catalog[boundary] == '}')
            boundary += 1
        if depth:
            raise ValueError('unclosed catalog table')
        match = re.search(r'\[' + str(faction) + r'\]\s*=\s*\{', catalog[start:boundary - 1])
        if not match and integrated is not None and faction in integrated:
            body = catalog[start:boundary - 1].rstrip()
            comma = ',' if body and not body.endswith(',') else ''
            catalog = catalog[:start] + body + comma + '\n    [' + str(faction) + '] = {},\n' + catalog[boundary - 1:]
            match = re.search(r'\[' + str(faction) + r'\]\s*=\s*\{', catalog[start:])
        if not match or catalog[start:start + match.start()].count('{') != catalog[start:start + match.start()].count('}'):
            raise ValueError('faction missing from catalog: ' + str(faction))
        begin = start + match.end()
        depth, end = 1, begin
        while end < len(catalog) and depth:
            depth += (catalog[end] == '{') - (catalog[end] == '}')
            end += 1
        if depth:
            raise ValueError('unclosed faction table')
        body = catalog[begin:end - 1]
        row = re.compile(r'\[(\d+)\]\s*=\s*\{\s*([\d,\s]*)\}')
        matches = list(row.finditer(body))
        remainder = row.sub('', body)
        if remainder.strip(' \t\r\n,'):
            raise ValueError('unsupported faction table format')
        current = {}
        for entry in matches:
            standing = int(entry.group(1))
            if standing in current or standing not in STANDINGS.values():
                raise ValueError('invalid or duplicate standing')
            values = [int(x) for x in re.findall(r'\d+', entry.group(2))]
            if len(values) != len(set(values)) or any(x <= 0 for x in values):
                raise ValueError('invalid or duplicate item')
            current[standing] = values
        existing = {item: standing for standing, items in current.items() for item in items}
        if len(existing) != sum(map(len, current.values())):
            raise ValueError('item repeated in catalog')
        additions = {}
        for standing, items in sorted(standings.items()):
            for item in items:
                if item in NOT_IN_FOREVER:
                    if stats is not None:
                        stats['excluded'] = stats.get('excluded', 0) + 1
                    continue
                if faction in NO_FOREVER_VENDOR and item not in sold:
                    if stats is not None:
                        stats['no_vendor'] = stats.get('no_vendor', 0) + 1
                    continue
                if item in existing and existing[item] != standing:
                    raise ConflictError('source conflicts with existing standing for item ' + str(item))
                if item not in existing:
                    additions.setdefault(standing, []).append(item)
                    if stats is not None:
                        stats['added'] += 1
                elif stats is not None:
                    stats['skipped'] += 1
        if not additions:
            continue
        for entry in reversed(matches):
            standing = int(entry.group(1))
            if standing in additions:
                values = current[standing] + sorted(additions.pop(standing))
                body = body[:entry.start()] + '[' + str(standing) + '] = { ' + ', '.join(map(str, values)) + ' }' + body[entry.end():]
        if additions:
            body = body.rstrip()
            if body and not body.endswith(','):
                body += ','
            body += '\n' + ''.join('        [' + str(standing) + '] = { ' + ', '.join(map(str, sorted(items))) + ' },\n' for standing, items in sorted(additions.items())) + '    '
        catalog = catalog[:begin] + body + catalog[end - 1:]
    return catalog


def closing_brace(text, start):
    depth, index = 1, start
    while index < len(text) and depth:
        depth += (text[index] == '{') - (text[index] == '}')
        index += 1
    if depth:
        raise ValueError('unclosed catalog table')
    return index


def reward_rows(items, contents, indent):
    if '\n' not in contents:
        return '{ ' + ', '.join(map(str, items)) + ' }'
    lines = [indent + '    ' + ', '.join(map(str, items[i:i + 10])) + ',\n' for i in range(0, len(items), 10)]
    return '{\n' + ''.join(lines) + indent + '}'


def drop_excluded(catalog, factions=None):
    marker = 'ns.Data.RepRewards = {'
    if catalog.count(marker) != 1:
        raise ValueError('catalog reward table not found uniquely')
    start = catalog.index(marker) + len(marker)
    end = closing_brace(catalog, start) - 1
    table = catalog[start:end]
    def depth(position):
        return table.count('{', 0, position) - table.count('}', 0, position)
    headers = [(m.start(), int(m.group(1))) for m in re.finditer(r'\[(\d+)\]\s*=\s*\{', table) if depth(m.start()) == 0]
    removed, edits = set(), []
    for row in re.finditer(r'\[(\d+)\]\s*=\s*\{([\d,\s]*)\}', table):
        if depth(row.start()) != 1:
            continue
        faction = [ident for position, ident in headers if position < row.start()][-1]
        if factions is not None and faction not in factions:
            continue
        items = [int(x) for x in re.findall(r'\d+', row.group(2))]
        kept = [item for item in items if item not in NOT_IN_FOREVER]
        if kept == items:
            continue
        removed.update((faction, item) for item in items if item in NOT_IN_FOREVER)
        line = table.rfind('\n', 0, row.start()) + 1
        indent = re.match(r'[ \t]*', table[line:]).group(0)
        if kept:
            edits.append((row.start(2) - 1, row.end(), reward_rows(kept, row.group(2), indent)))
            continue
        stop = re.match(r'[ \t]*,?[ \t]*', table[row.end():]).end() + row.end()
        if not table[line:row.start()].strip() and table[stop:stop + 1] == '\n':
            edits.append((line, stop + 1, ''))
        else:
            edits.append((row.start(), stop, ''))
    for begin, finish, text in reversed(edits):
        table = table[:begin] + text + table[finish:]
    return catalog[:start] + table + catalog[end:], removed


def place_reward_sources(catalog, present):
    marker = 'ns.Data.RepRewardSources = {'
    table = sources_module.REWARD_SOURCES
    block = sources_module.render_reward_sources(table, present)
    if catalog.count(marker) > 1:
        raise ValueError('reward source table not unique')
    if marker in catalog:
        begin = catalog.index(marker)
        finish = closing_brace(catalog, begin + len(marker))
        finish += catalog[finish:finish + 1] == '\n'
        return catalog[:begin] + block + catalog[finish:]
    if not any(key in present for key in table):
        return catalog
    rewards = 'ns.Data.RepRewards = {'
    finish = closing_brace(catalog, catalog.index(rewards) + len(rewards))
    finish += catalog[finish:finish + 1] == '\n'
    return catalog[:finish] + block + catalog[finish:]


def place_reward_races(catalog, present):
    marker = 'ns.Data.RepRewardRaces = {'
    table = sources_module.REWARD_RACES
    if catalog.count(marker) > 1:
        raise ValueError('reward race table not unique')
    if marker in catalog:
        begin = catalog.index(marker)
        finish = closing_brace(catalog, begin + len(marker))
        finish += catalog[finish:finish + 1] == '\n'
        catalog = catalog[:begin] + catalog[finish:]
    if not any(key in present for key in table):
        return catalog
    block = sources_module.render_reward_races(table, present)
    after = 'ns.Data.RepRewardSources = {' if 'ns.Data.RepRewardSources = {' in catalog else 'ns.Data.RepRewards = {'
    finish = closing_brace(catalog, catalog.index(after) + len(after))
    finish += catalog[finish:finish + 1] == '\n'
    return catalog[:finish] + block + catalog[finish:]


def prepare_catalog(catalog, factions=None):
    records = catalog_evidence(catalog)
    base = catalog.split(EVIDENCE_BEGIN, 1)[0]
    updated, removed = drop_excluded(base, factions)
    present = {key for key, fields in runtime_evidence(updated).items() if 'standing' in fields}
    updated = place_reward_sources(updated, present)
    updated = place_reward_races(updated, present)
    if updated == base:
        return catalog, removed
    records = {key: fields for key, fields in records.items() if key not in removed}
    return render_evidence(updated, runtime_evidence(updated), records), removed


def write_catalog(path, original, updated):
    path = path.resolve()
    with path.with_name('.' + path.name + '.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        replace_catalog(path, original, updated)


def replace_catalog(path, original, updated):
    if path.read_text(encoding='utf-8') != original:
        raise ValueError('catalog changed during update')
    mode = path.stat().st_mode
    name = None
    try:
        with tempfile.NamedTemporaryFile(mode='w', encoding='utf-8', dir=path.parent, delete=False) as output:
            name = output.name
            output.write(updated)
            output.flush()
            os.fsync(output.fileno())
        os.chmod(name, mode)
        if path.read_text(encoding='utf-8') != original:
            raise ValueError('catalog changed during update')
        os.replace(name, path)
        name = None
    finally:
        if name is not None:
            os.unlink(name)


def merge_catalog_with_evidence(catalog, sources, stats=None, integrated=None, source=None, era='unknown', attribution=None, sold=frozenset()):
    records = catalog_evidence(catalog)
    base = catalog.split(EVIDENCE_BEGIN, 1)[0]
    updated = merge_catalog(base, sources, stats, integrated, sold)
    baseline = runtime_evidence(updated)
    for key, fields in baseline.items():
        origin = (attribution or {}).get(key, (source, era))
        if key not in records and origin[0]:
            fields['standing'].update(source=origin[0], era=origin[1], verified=origin[1] != 'unknown')
        elif key in records and origin[0]:
            current = records[key].get('standing')
            if current and current['era'] != 'manual' and current['value'] == fields['standing']['value']:
                current['source'] = '; '.join(sorted(set(current['source'].split('; ') + origin[0].split('; '))))
                if origin[1] == 'forever':
                    current.update(era='forever', verified=True)
        records.setdefault(key, fields)
    return render_evidence(updated, baseline, records)


def record_attribution(attribution, key, source, era):
    previous = attribution.get(key)
    if previous:
        source = '; '.join(sorted(set(previous[0].split('; ') + [source])))
        if previous[1] == 'forever':
            era = 'forever'
    attribution[key] = (source, era)


def add_standings(sources, attribution, faction, standings, url, era):
    combined = sources.setdefault(faction, {})
    existing = {item: standing for standing, items in combined.items() for item in items}
    for standing, items in standings.items():
        for item in items:
            if item in existing and existing[item] != standing:
                raise ConflictError('sources conflict on standing for item ' + str(item))
            record_attribution(attribution, (faction, item), url, era)
            if item not in existing:
                combined.setdefault(standing, []).append(item)
                existing[item] = standing


def write_vendors(args, vendors, catalog):
    catalog_items = {}
    for faction, item in catalog_evidence(catalog):
        if (faction, item) not in sources_module.REWARD_SOURCES:
            catalog_items.setdefault(faction, set()).add(item)
    root = Path(__file__).resolve().parents[1] / 'Features/RepFinder'
    sides = vendors_module.faction_sides((root / 'Data/Factions.lua').read_text(encoding='utf-8'))
    found = vendors_module.reward_vendors(vendors, catalog_items, sides, vendors_module.MANUAL_VENDORS)
    text = vendors_module.render(found)
    path = args.catalog.resolve().with_name('RewardVendors.lua')
    old = path.read_text(encoding='utf-8') if path.exists() else ''
    sys.stdout.writelines(difflib.unified_diff(old.splitlines(True), text.splitlines(True), fromfile=str(path), tofile=str(path) + ' (updated)'))
    if not args.dry_run and not args.output and text != old:
        path.write_text(text, encoding='utf-8')
    for row in vendors_module.doc_rows(found):
        print('Vendor row: ' + row)
    for faction in sorted(set(catalog_items) - set(found)):
        print('No reward vendor: ' + str(faction))


def comparable_price(fields):
    price = (fields or {}).get('price')
    if not price:
        return None
    value = json.loads(json.dumps(price))
    if value['value']:
        value['value']['components'].sort(key=lambda c: (c['kind'], c.get('id', 0)))
    return value


def main():
    ap = argparse.ArgumentParser(description='Preview or merge sourced Forever reputation reward additions.')
    ap.add_argument('--source', choices=['all', 'forg', 'kb', 'foreverdb', 'client', 'races'], action='append', help='repeatable; default all')
    ap.add_argument('--faction', type=int, action='append')
    ap.add_argument('--output', type=Path, help='write candidate to a new file without overwriting')
    ap.add_argument('--dry-run', action='store_true', help='preview without writing')
    ap.add_argument('--catalog', type=Path, default=Path(__file__).resolve().parents[1] / 'Features/RepFinder/Data/Rewards.lua')
    ap.add_argument('--evidence', type=Path, help='reviewed field evidence JSON')
    ap.add_argument('--evidence-only', action='store_true', help='apply reviewed evidence without fetching sources')
    ap.add_argument('--foreverdb-cache', type=Path, default=Path(os.environ.get('XDG_CACHE_HOME') or Path.home() / '.cache') / 'klh' / 'foreverdb')
    ap.add_argument('--itemsparse', type=Path, help='local wago.tools ItemSparse CSV instead of fetching it')
    ap.add_argument('--client-build', help='client build of the ItemSparse data (default: the ForeverDB cache build)')
    args = ap.parse_args()
    if args.evidence_only and not args.evidence:
        ap.error('--evidence-only requires --evidence')
    selected = set(args.source or ['all'])
    def use(name):
        return not args.evidence_only and ('all' in selected or name in selected)
    original = args.catalog.read_text(encoding='utf-8')
    sources = {}
    attribution = {}
    source_urls = []
    integrated = discover_factions((Path(__file__).resolve().parents[1] / 'Features/RepFinder/Data/Factions.lua').read_text(encoding='utf-8'))
    allowed = integrated
    if args.faction and not set(args.faction).issubset(allowed):
        ap.error('unsupported faction for selected source')
    factions = {k: v for k, v in integrated.items() if not args.faction or k in args.faction}
    if use('kb'):
        meta = json.loads(fetch(KB + 'meta.json', 100_000))
        items = fetch(KB + 'items.csv', 20_000_000)
        item_sources = fetch(KB + 'item_sources.csv', 20_000_000)
        sources = parse_kb(items, item_sources, meta, factions)
        if meta != json.loads(fetch(KB + 'meta.json', 100_000)):
            raise ValueError('knowledge base changed during download')
        for faction, standings in sources.items():
            for standing, items in standings.items():
                for item in items:
                    record_attribution(attribution, (faction, item), KB + 'items.csv and item_sources.csv', 'unknown')
        source_urls.append(KB + 'meta.json, items.csv, item_sources.csv')
    for faction in sorted(set(factions) & set(SOURCES)) if use('forg') else []:
        url = SOURCES[faction]
        add_standings(sources, attribution, faction, parse_rewards(fetch(url, 4_000_000)), url, 'forever')
        source_urls.append(url)
    if use('races'):
        for faction, by_source in sorted(sources_module.race_standings(sources_module.REWARD_RACES, set(factions)).items()):
            for source, standings in sorted(by_source.items()):
                add_standings(sources, attribution, faction, standings, source, 'forever')
                source_urls.append(source)
    build, complete = sources_module.foreverdb_build(foreverdb_module, args.foreverdb_cache)
    cached = sources_module.read_foreverdb(foreverdb_module, args.foreverdb_cache, build, complete)
    missing = 'ForeverDB cache missing or incomplete in ' + str(args.foreverdb_cache) + '; '
    if cached is None and use('foreverdb'):
        print(missing + 'prices skipped; NO_FOREVER_VENDOR items count as unsold; ' + sources_module.FOREVERDB_HINT, file=sys.stderr)
    elif cached is None:
        print(missing + 'NO_FOREVER_VENDOR items count as unsold', file=sys.stderr)
    foreverdb = cached if use('foreverdb') else None
    sales = sources_module.foreverdb_offers(cached[1], cached[2]) if cached else {}
    vendor_sold = {item for item, found in sales.items() if any(offer[1] for offer in found)}
    offers = sales if foreverdb else {}
    sold = vendor_sold if foreverdb else set()
    if foreverdb:
        source_urls.append(sources_module.FOREVERDB_SOURCE.format(foreverdb[0]))
    prepared, removed = (original, set()) if args.evidence_only else prepare_catalog(original, set(factions))
    known = {key for key, fields in catalog_evidence(prepared).items() if 'standing' in fields}
    buy, stacks, unsold = {}, {}, {}
    client_build = args.client_build or build
    if use('client') and not client_build:
        print('ItemSparse skipped: no client build; pass --client-build', file=sys.stderr)
    elif use('client'):
        url = sources_module.ITEMSPARSE_PAGE + client_build
        text = args.itemsparse.read_text(encoding='utf-8') if args.itemsparse else fetch(sources_module.ITEMSPARSE_CSV + client_build, 100_000_000)
        gates, buy, stacks = parse_itemsparse(text, factions)
        for faction, standings in sorted(gates.items()):
            confirmed = {}
            for standing, items in standings.items():
                for item in items:
                    if (faction, item) in known or item in sold:
                        confirmed.setdefault(standing, []).append(item)
                    elif item not in NOT_IN_FOREVER:
                        unsold.setdefault(faction, []).append(item)
            add_standings(sources, attribution, faction, confirmed, url, 'forever')
        source_urls.append(url)
    stats = {'added': 0, 'skipped': 0, 'excluded': 0, 'no_vendor': 0}
    faction_stats = {}
    updated = prepared
    for faction, standings in sorted(sources.items()):
        counts = {'added': 0, 'skipped': 0, 'excluded': 0, 'no_vendor': 0}
        updated = merge_catalog_with_evidence(updated, {faction: standings}, counts, integrated, attribution=attribution, sold=vendor_sold)
        faction_stats[faction] = counts
        for key in stats:
            stats[key] += counts[key]
    if not args.evidence_only:
        updated, _ = prepare_catalog(updated, set(factions))
    conflicts, disagree, candidates, priced = [], [], {}, {}
    prices = {'added': 0, 'updated': 0}
    if foreverdb:
        records = catalog_evidence(updated)
        keys = sorted(key for key, fields in records.items() if 'standing' in fields and key[0] in factions)
        incoming, disagree = sources_module.foreverdb_prices(offers, keys, buy, foreverdb[0])
        updated, conflicts = update_catalog_evidence(updated, incoming)
        for faction, _ in incoming:
            priced[faction] = priced.get(faction, 0) + 1
        after = catalog_evidence(updated)
        prices['added'] = sum('price' not in records[key] for key in incoming)
        prices['updated'] = sum('price' in records[key] and comparable_price(records[key]) != comparable_price(after[key]) for key in incoming)
        standing_items = {}
        for faction, item in after:
            standing_items.setdefault(faction, set()).add(item)
        for faction, items in unsold.items():
            standing_items.setdefault(faction, set()).update(items)
        candidates = sources_module.vendor_candidates(foreverdb[1], foreverdb[2], standing_items)
    base_priced, unpriced = {}, {}
    if buy:
        records = catalog_evidence(updated)
        keys = sorted(key for key, fields in records.items() if 'standing' in fields and 'price' not in fields and key[0] in factions)
        _, all_disagree = sources_module.foreverdb_prices(sales, keys, buy, build) if cached else ({}, [])
        incoming, unpriced = sources_module.client_base_prices(keys, buy, stacks, sales, set(all_disagree), sources_module.CLIENT_PRICE_VENDORS, (client_build, build), sources_module.REWARD_SOURCES)
        updated, more = update_catalog_evidence(updated, incoming)
        conflicts += more
        for faction, _ in incoming:
            base_priced[faction] = base_priced.get(faction, 0) + 1
    if args.evidence:
        entries = json.loads(args.evidence.read_text(encoding='utf-8'))
        if not isinstance(entries, list):
            raise ValueError('invalid evidence list')
        incoming = {}
        for entry in entries:
            if not isinstance(entry, dict) or set(entry) != {'faction', 'item', 'fields'}:
                raise ValueError('invalid evidence entry')
            key = (entry['faction'], entry['item'])
            if key in incoming:
                raise ValueError('duplicate evidence entry')
            if key[0] not in allowed or (args.faction and key[0] not in args.faction):
                raise ValueError('evidence faction not selected')
            incoming[key] = entry['fields']
        updated, more = update_catalog_evidence(updated, incoming)
        conflicts += more
    for conflict in conflicts:
        print('Conflict: ' + json.dumps(conflict, sort_keys=True))
    if conflicts:
        raise ConflictError(str(len(conflicts)) + ' conflicts with the catalog; nothing written', len(conflicts))
    compiled = subprocess.run(['luac5.1', '-p', '-'], input=updated, text=True, capture_output=True)
    if compiled.returncode:
        raise ValueError('invalid generated Lua: ' + compiled.stderr.strip())
    sys.stdout.writelines(difflib.unified_diff(original.splitlines(True), updated.splitlines(True), fromfile=str(args.catalog), tofile=str(args.catalog) + ' (updated)'))
    if args.output and not args.dry_run:
        with args.output.open('x', encoding='utf-8') as output:
            output.write(updated)
    elif not args.dry_run and updated != original:
        write_catalog(args.catalog, original, updated)
    if cached:
        write_vendors(args, cached[1], updated)
    print('Added: {added}; conflicts: {conflicts}; skipped: {skipped}; not in Forever: {excluded}; vendor not in Forever: {no_vendor}'.format(conflicts=len(conflicts), **stats))
    print('Removed: ' + str(len(removed)) + ''.join(' ' + str(item) for _, item in sorted(removed)))
    print('Prices added: {added}; provenance updated: {updated}'.format(**prices))
    if buy:
        print('Client base prices: ' + str(sum(base_priced.values())))
    if disagree:
        print('ForeverDB offers disagree: ' + ' '.join(map(str, disagree)))
    for url in source_urls:
        print('Source: ' + url)
    for faction in sorted(factions):
        count = sum(map(len, sources.get(faction, {}).values()))
        counts = faction_stats.get(faction, {'added': 0, 'skipped': 0, 'excluded': 0, 'no_vendor': 0})
        print(f'{faction} {integrated[faction]}: added {counts["added"]}; unchanged {counts["skipped"]}; not in Forever {counts["excluded"]}; vendor not in Forever {counts["no_vendor"]}; conflicts {sum(c["key"][0] == faction for c in conflicts)}; '
              + f'{count} standing candidates; '
              + ('standing source missing; ' if not count else '')
              + (f'prices from ForeverDB {priced[faction]}' if priced.get(faction) else 'no ForeverDB price' if foreverdb else 'purchase source not configured; coverage incomplete')
              + (f'; client base prices {base_priced[faction]}' if base_priced.get(faction) else ''))
        for reason, keys in sorted(unpriced.items()):
            items = sorted(item for key_faction, item in keys if key_faction == faction)
            if items:
                print(f'{faction} {integrated[faction]}: {reason}: ' + ' '.join(map(str, items)))
        if unsold.get(faction):
            print(f'{faction} {integrated[faction]}: client gates without a Forever seller: ' + ' '.join(map(str, sorted(unsold[faction]))))
        if candidates.get(faction):
            print(f'{faction} {integrated[faction]}: vendor items without a standing: ' + ' '.join(map(str, candidates[faction])))
    return 0 if foreverdb or args.evidence_only or (selected == {'client'} and buy) else 2


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, UnicodeError, ValueError) as error:
        print('Added: 0; updated: 0; conflicts: ' + str(getattr(error, 'count', 0)) + '; skipped: unknown; sources: incomplete', file=sys.stderr)
        print('catalog update failed: ' + str(error), file=sys.stderr)
        sys.exit(1)
