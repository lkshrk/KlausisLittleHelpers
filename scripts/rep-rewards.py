#!/usr/bin/env python3
import argparse
import difflib
import fcntl
import csv
import io
import json
import os
import tempfile
from html.parser import HTMLParser
from pathlib import Path
import re
import sys
import subprocess
from urllib.request import Request, urlopen

SOURCES = {
    2798: 'https://forg.gg/en/forever/reputations/darkspear-raiders',
    2799: 'https://forg.gg/en/forever/reputations/theramore-expeditionary-force',
}
KB = 'https://gblaku.github.io/wow-forever-kb/api/'
def discover_factions(text):
    marker = 'ns.Data.RepFactions = {'
    if text.count(marker) != 1:
        raise ValueError('missing faction table')
    tokens = re.findall(r'--[^\n]*|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|[{}]|[^\s{},=]+|=', text.split(marker, 1)[1])
    depth, fields, factions = 1, [], {}
    for token in tokens:
        if token.startswith('--'):
            continue
        if token == '{':
            depth += 1
            if depth == 2:
                fields = []
        elif token == '}':
            if depth == 2:
                def field(name):
                    values = [fields[i + 2] for i in range(len(fields) - 2) if fields[i:i + 2] == [name, '=']]
                    if len(values) != 1:
                        raise ValueError('invalid faction ' + name)
                    return values[0]
                raw_id, raw_name = field('id'), field('name')
                if not raw_id.isdigit() or int(raw_id) <= 0 or int(raw_id) in factions:
                    raise ValueError('invalid or duplicate faction id')
                if not raw_name.startswith('"') or not raw_name.endswith('"') or len(raw_name) <= 2:
                    raise ValueError('invalid faction name')
                factions[int(raw_id)] = raw_name[1:-1]
            depth -= 1
            if depth == 0:
                if not factions:
                    raise ValueError('empty faction table')
                return factions
        elif depth == 2:
            fields.append(token)
        elif depth == 1:
            raise ValueError('malformed faction table')
    raise ValueError('unclosed faction table')
STANDINGS = {'friendly': 5, 'honored': 6, 'revered': 7, 'exalted': 8}
# Placeholder rows without ItemSparse data in any Forever client build (wago.tools product wowf).
NOT_IN_FOREVER = frozenset({
    227813, 271907, 271921, 271922, 271924, 271925, 271926, 271928, 271929, 271930, 271932, 271933,
    271934, 271936, 271937, 271938, 271948, 271949, 271950, 271951, 271953, 271954, 271956, 271957,
    271959, 272063, 272076, 272077, 272078, 272079, 272080, 272081, 272082, 272083, 272084, 272085,
    272086, 272087, 272088, 272089, 272090, 272091, 272092, 272093, 272094, 272099, 272100, 272101,
    272102, 272103, 272104, 272106, 272107, 272108, 272957, 272958,
})


class RewardsParser(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.depth = 0
        self.standing = None
        self.items = {}
        self.heading = set()
        self.list_depth = 0
        self.item_depth = 0
        self.lists = {}

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == 'section':
            if self.depth:
                self.depth += 1
            else:
                label = attrs.get('aria-labelledby', '')
                if label.startswith('standing-'):
                    name = label.removeprefix('standing-')
                    if name not in STANDINGS:
                        raise ValueError('unknown standing: ' + name)
                    self.standing = STANDINGS[name]
                    if self.standing in self.items:
                        raise ValueError('duplicate standing section')
                    self.items[self.standing] = set()
                    self.depth = 1
        elif self.depth:
            if tag == 'h3' and attrs.get('id') == 'standing-' + next(k for k, v in STANDINGS.items() if v == self.standing):
                self.heading.add(self.standing)
            elif tag == 'ul':
                self.lists[self.standing] = self.lists.get(self.standing, 0) + 1
                self.list_depth += 1
            elif tag == 'li' and self.list_depth:
                self.item_depth += 1
            elif tag == 'a' and self.item_depth:
                match = re.fullmatch(r'/en/forever/item/([1-9][0-9]*)', attrs.get('href', ''))
                if match:
                    self.items[self.standing].add(int(match.group(1)))

    def handle_endtag(self, tag):
        if self.depth and tag == 'li' and self.item_depth:
            self.item_depth -= 1
        elif self.depth and tag == 'ul' and self.list_depth:
            self.list_depth -= 1
        if tag == 'section' and self.depth:
            self.depth -= 1
            if not self.depth:
                self.standing = None


def parse_rewards(html):
    parser = RewardsParser()
    parser.feed(html)
    if parser.depth or parser.list_depth or parser.item_depth or set(parser.items) != set(STANDINGS.values()) or parser.heading != set(STANDINGS.values()) or any(not ids for ids in parser.items.values()) or any(parser.lists.get(k) != 1 for k in STANDINGS.values()):
        raise ValueError('missing, empty or incomplete standing sections')
    seen = set()
    for ids in parser.items.values():
        if seen.intersection(ids):
            raise ValueError('item appears at multiple standings')
        seen.update(ids)
    return {standing: sorted(ids) for standing, ids in sorted(parser.items.items())}


def parse_kb(items_text, sources_text, meta, factions):
    if meta.get('game') != 'World of Warcraft: Forever':
        raise ValueError('unexpected knowledge base game')
    def rows(text, required, count):
        reader = csv.DictReader(io.StringIO(text.lstrip('\ufeff'), newline=''), strict=True)
        if not reader.fieldnames or len(reader.fieldnames) != len(set(reader.fieldnames)) or not required.issubset(reader.fieldnames):
            raise ValueError('invalid knowledge base headers')
        try:
            result = list(reader)
        except csv.Error as error:
            raise ValueError('invalid knowledge base CSV: ' + str(error)) from error
        if len(result) != count or any(None in row or None in row.values() for row in result):
            raise ValueError('incomplete knowledge base CSV')
        return result
    counts = meta.get('counts', {})
    items = rows(items_text, {'id', 'required_reputation', 'buy_price_copper'}, counts.get('items'))
    sources = rows(sources_text, {'item_id', 'kind', 'source_id'}, counts.get('item_sources'))
    vendor_items = set()
    for row in sources:
        if not row['item_id'].isdigit() or int(row['item_id']) <= 0 or not row['source_id'].isdigit() or (row['kind'] == 'vendor' and int(row['source_id']) <= 0) or not row['kind']:
            raise ValueError('invalid knowledge base source')
        if row['kind'] == 'vendor':
            vendor_items.add(int(row['item_id']))
    names = {name: faction for faction, name in factions.items()}
    result, seen = {}, set()
    for row in items:
        if not row['id'].isdigit() or int(row['id']) <= 0 or int(row['id']) in seen:
            raise ValueError('invalid or duplicate knowledge base item')
        item = int(row['id'])
        seen.add(item)
        name, sep, rank = row['required_reputation'].rpartition(' - ')
        if sep and name in names and rank.lower() in STANDINGS and item in vendor_items:
            result.setdefault(names[name], {}).setdefault(STANDINGS[rank.lower()], []).append(item)
    return {f: {s: sorted(ids) for s, ids in standings.items()} for f, standings in result.items()}

def fetch(url, limit):
    request = Request(url, headers={'User-Agent': 'KLH-reward-catalog/1.0'})
    with urlopen(request, timeout=30) as response:
        data = response.read(limit + 1)
    if len(data) > limit:
        raise ValueError('source response too large')
    return data.decode('utf-8-sig')

def validate_evidence(records):
    def positive(value):
        return type(value) is int and value > 0
    if not isinstance(records, dict):
        raise ValueError('invalid evidence records')
    for key, fields in records.items():
        if not isinstance(key, tuple) or len(key) != 2 or not all(positive(x) for x in key):
            raise ValueError('invalid faction/item key')
        if not isinstance(fields, dict) or not fields or set(fields) - {'standing', 'price'}:
            raise ValueError('invalid evidence fields')
        for field, evidence in fields.items():
            if not isinstance(evidence, dict) or set(evidence) != {'value', 'era', 'source', 'verified', 'basis'}:
                raise ValueError('invalid evidence provenance')
            era, source, verified, basis = (evidence[k] for k in ('era', 'source', 'verified', 'basis'))
            if not isinstance(era, str) or era not in {'forever', 'classic', 'manual', 'unknown'} or not isinstance(source, str) or not source.strip() or type(verified) is not bool or not isinstance(basis, str):
                raise ValueError('invalid evidence provenance')
            value = evidence['value']
            if field == 'standing':
                if basis != 'not_applicable' or type(value) is not int or value not in STANDINGS.values():
                    raise ValueError('invalid standing')
                continue
            if basis not in {'undiscounted', 'discounted', 'unknown'}:
                raise ValueError('invalid price basis')
            if value is None:
                if verified or basis != 'unknown':
                    raise ValueError('invalid unknown price')
                continue
            if not isinstance(value, dict) or set(value) != {'components', 'quantity'} or not positive(value['quantity']) or not isinstance(value['components'], list):
                raise ValueError('invalid price')
            seen = set()
            for component in value['components']:
                if not isinstance(component, dict) or not isinstance(component.get('kind'), str) or component['kind'] not in {'money', 'item'}:
                    raise ValueError('invalid price component')
                kind = component['kind']
                if set(component) != ({'kind', 'amount'} if kind == 'money' else {'kind', 'id', 'amount'}) or not positive(component['amount']) or (kind == 'item' and not positive(component['id'])):
                    raise ValueError('invalid price component')
                identity = (kind, component.get('id'))
                if identity in seen:
                    raise ValueError('duplicate price component')
                seen.add(identity)


def merge_evidence(existing, incoming):
    import copy
    validate_evidence(existing)
    validate_evidence(incoming)
    def canonical(evidence, field):
        value = copy.deepcopy(evidence)
        if field == 'price' and value['value'] is not None:
            value['value']['components'].sort(key=lambda c: (c['kind'], c.get('id', 0)))
        return value
    result = {key: {field: canonical(value, field) for field, value in fields.items()} for key, fields in existing.items()}
    conflicts = []
    for key in sorted(incoming):
        target = result.setdefault(key, {})
        for field, candidate in sorted(incoming[key].items()):
            current = target.get(field)
            if current is None:
                target[field] = canonical(candidate, field)
                continue
            def comparable(evidence):
                value = evidence['value']
                if field == 'price' and value is not None:
                    return (value['quantity'], sorted((c['kind'], c.get('id', 0), c['amount']) for c in value['components']), evidence['basis'])
                return value
            different = comparable(current) != comparable(candidate)
            if different:
                conflicts.append({'key': key, 'field': field, 'existing': copy.deepcopy(current), 'incoming': copy.deepcopy(candidate)})
            if ((not different and current['era'] == candidate['era'] and current['era'] in {'classic', 'forever'}
                    and not current['verified'] and candidate['verified'])
                    or (current['era'] == 'classic' and candidate['era'] == 'forever'
                        and current['verified'] and candidate['verified']
                        and (field != 'price' or (current['basis'] in {'unknown', 'undiscounted'} and candidate['basis'] == 'undiscounted')))):
                target[field] = canonical(candidate, field)
    return result, conflicts


def merge_catalog(catalog, sources, stats=None, integrated=None):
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
                if item in existing and existing[item] != standing:
                    raise ValueError('source conflicts with existing standing for item ' + str(item))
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



EVIDENCE_BEGIN = "\n-- KLH_EVIDENCE_BEGIN "
EVIDENCE_END = "-- KLH_EVIDENCE_END\n"


def runtime_evidence(catalog):
    runner = r'''
local text = io.read("*a")
local env = { pairs = pairs, ns = { Data = {} } }
local fn, err = loadstring(text)
if not fn then error(err) end
setfenv(fn, env)
fn("KLH", {})
local data = env.ns
'''
    runner = runner.replace('fn("KLH", {})\nlocal data = env.ns', 'local ns = env.ns\nfn("KLH", ns)\nlocal data = ns.Data')
    runner += r'''
for faction, ranks in pairs(data.RepRewards) do
  for standing, items in pairs(ranks) do
    for _, item in pairs(items) do print("S", faction, item, standing) end
  end
end
for faction, items in pairs(data.RepRewardCosts or {}) do
  for item, cost in pairs(items) do
    print("P", faction, item, cost.quantity or 1)
    for _, part in ipairs(cost) do print("C", faction, item, part.kind, part.id or 0, part.amount) end
  end
end
'''
    runner = runner.replace('pairs = pairs', 'pairs = pairs, ipairs = ipairs')
    try:
        result = subprocess.run(['lua5.1', '-e', runner], input=catalog, text=True, capture_output=True, timeout=5)
    except subprocess.TimeoutExpired as error:
        raise ValueError('catalog evaluation timed out') from error
    if result.returncode:
        raise ValueError('cannot read catalog: ' + result.stderr.strip())
    records = {}
    for line in result.stdout.splitlines():
        parts = line.split('\t')
        kind, faction, item = parts[:3]
        key = (int(faction), int(item))
        fields = records.setdefault(key, {})
        if kind == 'S':
            if 'standing' in fields:
                raise ValueError('duplicate catalog item')
            fields['standing'] = dict(value=int(parts[3]), era='manual', source='existing catalog', verified=False, basis='not_applicable')
        elif kind == 'P':
            fields['price'] = dict(value=dict(components=[], quantity=int(parts[3])), era='manual', source='existing catalog', verified=False, basis='unknown')
        elif kind == 'C':
            component = dict(kind=parts[3], amount=int(parts[5]))
            if parts[3] == 'item':
                component['id'] = int(parts[4])
            fields['price']['value']['components'].append(component)
        else:
            raise ValueError('invalid catalog output')
    classic = {13724: (6000, 5), 13810: (6000, 5), 13813: (6000, 5), 13482: (15000, 1), 19216: (22000, 1), 19328: (22000, 1), 19442: (100000, 1), 19205: (40000, 1), 19217: (40000, 1), 19329: (40000, 1)}
    for item, (amount, quantity) in classic.items():
        entry = records.get((529, item), {}).get('price')
        expected = {'components': [{'kind': 'money', 'amount': amount}], 'quantity': quantity}
        if entry and entry['value'] == expected:
            entry.update(era='classic', source='https://warcraft.wiki.gg/wiki/Classic_reputation_rewards#Argent_Dawn', verified=True)
    validate_evidence(records)
    return records


def catalog_evidence(catalog):
    if EVIDENCE_BEGIN not in catalog:
        if 'KLH_EVIDENCE_' in catalog:
            raise ValueError('damaged catalog provenance')
        return runtime_evidence(catalog)
    update_catalog_evidence(catalog, {})
    saved = json.loads(catalog.split(EVIDENCE_BEGIN, 1)[1].split('\n', 1)[0])
    return {(entry['faction'], entry['item']): entry['fields'] for entry in saved['records']}


def update_catalog_evidence(catalog, incoming):
    import hashlib
    validate_evidence(incoming)
    if EVIDENCE_BEGIN in catalog:
        base, block = catalog.split(EVIDENCE_BEGIN, 1)
        if not block.endswith(EVIDENCE_END):
            raise ValueError('damaged catalog provenance')
        header, _, _ = block.partition('\n')
        try:
            saved = json.loads(header)
            if saved['base'] != hashlib.sha256(base.encode()).hexdigest():
                raise ValueError('catalog changed outside provenance block')
            persisted = {(entry['faction'], entry['item']): entry['fields'] for entry in saved['records']}
            validate_evidence(persisted)
        except (KeyError, TypeError, json.JSONDecodeError) as error:
            raise ValueError('invalid catalog provenance') from error
        baseline = runtime_evidence(base)
        expected = render_evidence(base, baseline, persisted)
        if expected != catalog:
            raise ValueError('catalog provenance block changed')
    else:
        if 'KLH_EVIDENCE_' in catalog:
            raise ValueError('damaged catalog provenance')
        base = catalog
        baseline = runtime_evidence(base)
        persisted = baseline
    for key in incoming:
        if key not in baseline or 'standing' not in baseline[key]:
            raise ValueError('evidence item missing from catalog: ' + str(key))
    merged, conflicts = merge_evidence(persisted, incoming)
    return render_evidence(base, baseline, merged), conflicts


def render_evidence(base, baseline, records):
    import hashlib
    saved = {'base': hashlib.sha256(base.encode()).hexdigest(), 'records': [
        {'faction': key[0], 'item': key[1], 'fields': fields} for key, fields in sorted(records.items())]}
    lines = [EVIDENCE_BEGIN + json.dumps(saved, sort_keys=True, separators=(',', ':')) + '\n']
    for (faction, item), fields in sorted(records.items()):
        if (fields.get('standing') or {}).get('value') != (baseline.get((faction, item), {}).get('standing') or {}).get('value'):
            raise ValueError('standing updates are not supported')
        price = fields.get('price')
        old = baseline.get((faction, item), {}).get('price')
        if price == old or price is None or price['value'] is None:
            continue
        value = price['value']
        parts = []
        for part in value['components']:
            attrs = 'kind = "' + part['kind'] + '", '
            if part['kind'] == 'item':
                attrs += 'id = ' + str(part['id']) + ', '
            parts.append('{ ' + attrs + 'amount = ' + str(part['amount']) + ' }')
        parts.append('quantity = ' + str(value['quantity']))
        lines.append('ns.Data.RepRewardCosts[' + str(faction) + '] = ns.Data.RepRewardCosts[' + str(faction) + '] or {}\n')
        lines.append('ns.Data.RepRewardCosts[' + str(faction) + '][' + str(item) + '] = { ' + ', '.join(parts) + ' }\n')
    return base + ''.join(lines) + EVIDENCE_END


def merge_catalog_with_evidence(catalog, sources, stats=None, integrated=None, source=None, era='unknown', attribution=None):
    records = catalog_evidence(catalog)
    base = catalog.split(EVIDENCE_BEGIN, 1)[0]
    updated = merge_catalog(base, sources, stats, integrated)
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


def main():
    ap = argparse.ArgumentParser(description='Preview or merge sourced Forever reputation reward additions.')
    ap.add_argument('--source', choices=['all', 'forg', 'kb'], default='all')
    ap.add_argument('--faction', type=int, action='append')
    ap.add_argument('--output', type=Path, help='write candidate to a new file without overwriting')
    ap.add_argument('--dry-run', action='store_true', help='preview without writing')
    ap.add_argument('--catalog', type=Path, default=Path(__file__).resolve().parents[1] / 'Features/RepFinder/Data/Rewards.lua')
    ap.add_argument('--evidence', type=Path, help='reviewed field evidence JSON')
    ap.add_argument('--evidence-only', action='store_true', help='apply reviewed evidence without fetching sources')
    args = ap.parse_args()
    if args.evidence_only and not args.evidence:
        ap.error('--evidence-only requires --evidence')
    original = args.catalog.read_text(encoding='utf-8')
    sources = {}
    attribution = {}
    source_urls = []
    integrated = discover_factions((Path(__file__).resolve().parents[1] / 'Features/RepFinder/Data/Factions.lua').read_text(encoding='utf-8'))
    allowed = integrated
    if args.faction and not set(args.faction).issubset(allowed):
        ap.error('unsupported faction for selected source')
    if not args.evidence_only and args.source in ('kb', 'all'):
        meta = json.loads(fetch(KB + 'meta.json', 100_000))
        items = fetch(KB + 'items.csv', 20_000_000)
        item_sources = fetch(KB + 'item_sources.csv', 20_000_000)
        factions = {k: v for k, v in integrated.items() if not args.faction or k in args.faction}
        sources = parse_kb(items, item_sources, meta, factions)
        if meta != json.loads(fetch(KB + 'meta.json', 100_000)):
            raise ValueError('knowledge base changed during download')
        for faction, standings in sources.items():
            for standing, items in standings.items():
                for item in items:
                    record_attribution(attribution, (faction, item), KB + 'items.csv and item_sources.csv', 'unknown')
        source_urls.append(KB + 'meta.json, items.csv, item_sources.csv')
    for faction in sorted(set(args.faction or SOURCES) & set(SOURCES)) if not args.evidence_only and args.source in ('forg', 'all') else []:
        url = SOURCES[faction]
        parsed = parse_rewards(fetch(url, 4_000_000))
        combined = sources.setdefault(faction, {})
        existing = {item: standing for standing, items in combined.items() for item in items}
        for standing, items in parsed.items():
            for item in items:
                if item in existing and existing[item] != standing:
                    raise ValueError('sources conflict on standing for item ' + str(item))
                record_attribution(attribution, (faction, item), url, 'forever')
                if item not in existing:
                    combined.setdefault(standing, []).append(item)
                    existing[item] = standing
        source_urls.append(url)
    stats = {'added': 0, 'skipped': 0, 'excluded': 0}
    faction_stats = {}
    catalog_evidence(original)
    updated = original
    for faction, standings in sorted(sources.items()):
        counts = {'added': 0, 'skipped': 0, 'excluded': 0}
        updated = merge_catalog_with_evidence(updated, {faction: standings}, counts, integrated, attribution=attribution)
        faction_stats[faction] = counts
        for key in stats:
            stats[key] += counts[key]
    conflicts = []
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
        updated, conflicts = update_catalog_evidence(updated, incoming)
        for conflict in conflicts:
            print('Conflict: ' + json.dumps(conflict, sort_keys=True))
    compiled = subprocess.run(['luac5.1', '-p', '-'], input=updated, text=True, capture_output=True)
    if compiled.returncode:
        raise ValueError('invalid generated Lua: ' + compiled.stderr.strip())
    sys.stdout.writelines(difflib.unified_diff(original.splitlines(True), updated.splitlines(True), fromfile=str(args.catalog), tofile=str(args.catalog) + ' (updated)'))
    if args.output and not args.dry_run:
        with args.output.open('x', encoding='utf-8') as output:
            output.write(updated)
    elif not args.dry_run and updated != original:
        write_catalog(args.catalog, original, updated)
    print('Added: {added}; conflicts: {conflicts}; skipped: {skipped}; not in Forever: {excluded}'.format(conflicts=len(conflicts), **stats))
    for url in source_urls:
        print('Source: ' + url)
    for faction in sorted(args.faction or integrated):
        count = sum(map(len, sources.get(faction, {}).values()))
        counts = faction_stats.get(faction, {'added': 0, 'skipped': 0, 'excluded': 0})
        print(f'{faction} {integrated[faction]}: added {counts["added"]}; unchanged {counts["skipped"]}; not in Forever {counts["excluded"]}; conflicts {sum(c["key"][0] == faction for c in conflicts)}; '
              + f'{count} standing candidates; '
              + ('standing source missing; ' if not count else '')
              + 'purchase source not configured; coverage incomplete')
    return 2 if conflicts or not args.evidence_only else 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, UnicodeError, ValueError) as error:
        print('Added: 0; updated: 0; conflicts: ' + ('1' if 'conflict' in str(error) else '0') + '; skipped: unknown; sources: incomplete', file=sys.stderr)
        print('catalog update failed: ' + str(error), file=sys.stderr)
        sys.exit(1)
