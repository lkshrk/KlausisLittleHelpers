import copy
import hashlib
import json
import subprocess

STANDING_IDS = (5, 6, 7, 8)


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
                if basis != 'not_applicable' or type(value) is not int or value not in STANDING_IDS:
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
                if not isinstance(component, dict) or not isinstance(component.get('kind'), str) or component['kind'] not in {'money', 'item', 'currency'}:
                    raise ValueError('invalid price component')
                kind = component['kind']
                keys = {'kind', 'amount'} if kind == 'money' else {'kind', 'id', 'amount'}
                if 'base' in component and (kind != 'money' or component['base'] is not True):
                    raise ValueError('invalid price component')
                if set(component) - {'base'} != keys or not positive(component['amount']) or (kind != 'money' and not positive(component['id'])):
                    raise ValueError('invalid price component')
                identity = (kind, component.get('id'))
                if identity in seen:
                    raise ValueError('duplicate price component')
                seen.add(identity)


def based(evidence):
    return any(c.get('base') for c in ((evidence or {}).get('value') or {}).get('components', []))


def merge_evidence(existing, incoming):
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
                    return (value['quantity'], sorted((c['kind'], c.get('id', 0), c['amount']) for c in value['components']))
                return value
            if field == 'price' and based(current) != based(candidate):
                if based(current):
                    target[field] = canonical(candidate, field)
                continue
            bases = {current['basis'], candidate['basis']}
            different = comparable(current) != comparable(candidate) or (len(bases) > 1 and 'unknown' not in bases)
            if different:
                conflicts.append({'key': key, 'field': field, 'existing': copy.deepcopy(current), 'incoming': copy.deepcopy(candidate)})
            same_era = not different and current['era'] == candidate['era'] and current['era'] in {'classic', 'forever'}
            if ((same_era and not current['verified'] and candidate['verified'])
                    or (same_era and current['basis'] == 'unknown' and candidate['basis'] != 'unknown' and candidate['verified'] >= current['verified'])
                    or (current['era'] == 'classic' and candidate['era'] == 'forever'
                        and current['verified'] and candidate['verified']
                        and (field != 'price' or (current['basis'] in {'unknown', 'undiscounted'} and candidate['basis'] == 'undiscounted')))):
                target[field] = canonical(candidate, field)
    return result, conflicts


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
    for _, part in ipairs(cost) do print("C", faction, item, part.kind, part.id or 0, part.amount, part.base and 1 or 0) end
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
            if parts[3] != 'money':
                component['id'] = int(parts[4])
            if len(parts) > 6 and parts[6] == '1':
                component['base'] = True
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
    saved = {'base': hashlib.sha256(base.encode()).hexdigest(), 'records': [
        {'faction': key[0], 'item': key[1], 'fields': fields} for key, fields in sorted(records.items())]}
    lines = [EVIDENCE_BEGIN + json.dumps(saved, sort_keys=True, separators=(',', ':')) + '\n']
    guarded = set()
    for (faction, item), fields in sorted(records.items()):
        if (fields.get('standing') or {}).get('value') != (baseline.get((faction, item), {}).get('standing') or {}).get('value'):
            raise ValueError('standing updates are not supported')
        price = fields.get('price')
        old = baseline.get((faction, item), {}).get('price')
        if price is None or price['value'] is None or (old and price['value'] == old['value']):
            continue
        value = price['value']
        parts = []
        for part in value['components']:
            attrs = 'kind = "' + part['kind'] + '", '
            if part['kind'] != 'money':
                attrs += 'id = ' + str(part['id']) + ', '
            parts.append('{ ' + attrs + 'amount = ' + str(part['amount']) + (', base = true' if part.get('base') else '') + ' }')
        parts.append('quantity = ' + str(value['quantity']))
        if faction not in guarded:
            guarded.add(faction)
            lines.append('ns.Data.RepRewardCosts[' + str(faction) + '] = ns.Data.RepRewardCosts[' + str(faction) + '] or {}\n')
        lines.append('ns.Data.RepRewardCosts[' + str(faction) + '][' + str(item) + '] = { ' + ', '.join(parts) + ' }\n')
    return base + ''.join(lines) + EVIDENCE_END
