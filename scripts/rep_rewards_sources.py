import copy
import csv
import io
import json
import re
from html.parser import HTMLParser
from pathlib import Path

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
NO_CLIENT_DATA = frozenset({
    22687, 22695, 22698, 227813, 271907, 271921, 271922, 271924, 271925, 271926, 271928, 271929, 271930, 271932, 271933,
    271934, 271936, 271937, 271938, 271948, 271949, 271950, 271951, 271953, 271954, 271956, 271957,
    271959, 272063, 272076, 272077, 272078, 272079, 272080, 272081, 272082, 272083, 272084, 272085,
    272086, 272087, 272088, 272089, 272090, 272091, 272092, 272093, 272094, 272099, 272100, 272101,
    272102, 272103, 272104, 272106, 272107, 272108, 272957, 272958,
    20382, 20506, 20507, 20508, 20509, 20510, 20511, 22209, 22214, 22766, 22767, 22768, 22769, 22770, 22771,
})
# Client items with no Forever source, by rule in docs/rep-finder-rewards.md: 'vendor' or 'season' (Season of Discovery).
NO_FOREVER_SOURCE = {
    22310: 'vendor', 22772: 'vendor', 22773: 'vendor', 22312: 'vendor', 22683: 'vendor', 22774: 'vendor',
    22704: 'vendor', 22703: 'vendor', 228982: 'season',
}
NOT_IN_FOREVER = NO_CLIENT_DATA | frozenset(NO_FOREVER_SOURCE)
# Factions whose reward vendor is not in Forever: Rin'wosho (Zul'Gurub rep) and Lokhtos Darkbargainer.
NO_FOREVER_VENDOR = frozenset({59, 270})
# Items a sourced page lists at a Forever gold vendor; unpriced ones get the client BuyPrice.
CLIENT_PRICE_VENDORS = {item: 'https://www.wowhead.com/forever/item=' + str(item) for item in range(275586, 275598)}
RHYLIN = ('Rhylin Stonethorn 255151 (Revered and Exalted gates), AllTheThings Forever database '
          '.contrib/.db/forever/zones/kalimdor/mount hyjal.lua, https://github.com/ATTWoWAddon/AllTheThings; '
          'seen in Forever by ForeverDB.net as the ender of quest 93422, https://foreverdb.net/quest/93422-blackthorne-blackout')
CLIENT_PRICE_VENDORS.update({274379: RHYLIN, 274025: RHYLIN})
WARCRAFTDB_QUEST = 'https://forever.warcraftdb.com/api/data/node/quest/'
HYJAL_GUIDE = 'https://www.wowhead.com/forever/guide/reputation/guardians-of-hyjal-quests-quartermaster-rewards'
AISARRA = {'npc': 264797, 'name': 'Aisarra Nightmeadow', 'mapID': 2482, 'x': 0.710, 'y': 0.512, 'zone': 'Mount Hyjal'}
# Catalog rewards not bought: kind 'quest' (quest id and name) or 'drop' (world drop).
# A quest QuestieDB lacks may carry 'profession' (skill line id, name) and 'giver' (npc, name, mapID, x, y, zone).
REWARD_SOURCES = {
    **{(2819, item): {'kind': 'quest', 'quest': 97235, 'name': 'A Ring of Gems', 'source': WARCRAFTDB_QUEST + '97235'}
       for item in (275968, 275969, 275970, 275971)},
    (2819, 277519): {'kind': 'quest', 'quest': 97266, 'name': "First One's Free", 'source': WARCRAFTDB_QUEST + '97266'},
    (2798, 276502): {'kind': 'quest', 'quest': 98916, 'name': 'Take Full Control', 'source': WARCRAFTDB_QUEST + '98916'},
    (2799, 276504): {'kind': 'quest', 'quest': 98917, 'name': 'Darkspear Island Domination', 'source': WARCRAFTDB_QUEST + '98917'},
    **{(2765, item): {'kind': 'quest', 'quest': 96414, 'name': 'Choice Ammunition', 'source': HYJAL_GUIDE,
                      'profession': {'id': 202, 'name': 'Engineering'}, 'giver': AISARRA} for item in (274389, 274390)},
    **{(2765, item): {'kind': 'quest', 'quest': 96422, 'name': 'Dust to Dust', 'source': HYJAL_GUIDE,
                      'profession': {'id': 333, 'name': 'Enchanting'}, 'giver': AISARRA}
       for item in (274391, 274392, 274395, 274400)},
    (576, 21326): {'kind': 'quest', 'quest': 8481, 'name': 'The Root of All Evil', 'source': WARCRAFTDB_QUEST + '8481'},
    (529, 12698): {'kind': 'drop', 'source': 'https://github.com/ATTWoWAddon/AllTheThings .contrib/.db/forever/world drops/world drops.lua'},
}


ATT_FOREVER = 'https://github.com/ATTWoWAddon/AllTheThings (commit 844cc6e) .contrib/.db/forever/'
MOUNT_RULE = 'https://mobalytics.gg/wow-forever/guides/mounts-riding-skill'
# City mount vendors: the vendor's own race buys at any standing, every other race of the side at Exalted.
RACE_MOUNTS = {
    72: ('Human', 384, 'zones/eastern kingdoms/elwynn forest.lua', (2414, 5655, 5656, 18776, 18777, 18778)),
    47: ('Dwarf', 1261, 'zones/eastern kingdoms/dun morogh.lua', (5864, 5872, 5873, 18785, 18786, 18787)),
    54: ('Gnome', 7955, 'zones/eastern kingdoms/dun morogh.lua', (8563, 8595, 13321, 13322, 18772, 18773, 18774)),
    69: ('NightElf', 4730, 'zones/kalimdor/1 - darnassus.lua', (8629, 8631, 8632, 18766, 18767, 18902, 274706)),
    76: ('Orc', 3362, 'zones/kalimdor/1 - orgrimmar.lua', (1041, 1132, 5665, 5668, 18796, 18797, 18798)),
    81: ('Tauren', 3685, 'zones/kalimdor/mulgore.lua', (15277, 15290, 18793, 18794, 18795, 275993)),
    68: ('Scourge', 4731, 'zones/eastern kingdoms/tirisfal glades.lua', (13331, 13332, 13333, 13334, 18791, 274799, 276063)),
    530: ('Troll', 7952, 'zones/kalimdor/durotar.lua', (8588, 8591, 8592, 18788, 18789, 18790)),
}
RACE_TOKENS = frozenset({'Human', 'Dwarf', 'Gnome', 'NightElf', 'Orc', 'Tauren', 'Scourge', 'Troll'})
# Catalog rewards some races buy below the standing: races (ChrRaces ClientFileString), standing and source.
REWARD_RACES = {
    (faction, item): {'races': (race,), 'standing': STANDINGS['exalted'],
                      'source': ATT_FOREVER + path + ' (vendor ' + str(npc) + ' minReputation Exalted, OnInit clears it for ' + race + '); ' + MOUNT_RULE}
    for faction, (race, npc, path, items) in RACE_MOUNTS.items() for item in items
}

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


FAVOR_CURRENCY = 3402
ITEMSPARSE_CSV = 'https://wago.tools/db2/ItemSparse/csv?build='
ITEMSPARSE_PAGE = 'https://wago.tools/db2/ItemSparse?build='
FOREVERDB_SOURCE = 'ForeverDB.net (build {}), https://foreverdb.net'
FOREVERDB_HINT = 'fetch it with: ~/.config/env/bin/vault-env --pairs foreverdb-api-key FOREVERDB_API_KEY -- python3 -I scripts/foreverdb.py fetch'


def foreverdb_build(foreverdb, cache):
    try:
        return foreverdb.cached_build(Path(cache))
    except foreverdb.ApiError:
        return None, False


def dict_list(value):
    return value is None or (isinstance(value, list) and all(isinstance(entry, dict) for entry in value))


def well_formed(vendors, favor):
    for vendor in vendors:
        if not isinstance(vendor, dict) or not dict_list(vendor.get('sells')):
            return False
        if not all(dict_list(sell.get('costs')) for sell in vendor.get('sells') or []):
            return False
    if not isinstance(favor, dict) or not dict_list(favor.get('vendors')):
        return False
    return all(dict_list(vendor.get('sells')) for vendor in favor.get('vendors') or [])


def read_foreverdb(foreverdb, cache, build, complete):
    if not complete:
        return None
    try:
        vendors = list(foreverdb.cached_records(cache, 'vendors'))
        favor = list(foreverdb.cached_records(cache, 'merchants-favor'))
    except foreverdb.ApiError as error:
        raise ValueError(str(error)) from error
    except (AttributeError, KeyError, TypeError) as error:
        raise ValueError('malformed ForeverDB record') from error
    if not vendors or len(favor) != 1:
        return None
    if not well_formed(vendors, favor[0]):
        raise ValueError('malformed ForeverDB record')
    return build, vendors, favor[0]


def positive(value):
    return type(value) is int and value > 0


def offer_value(sell):
    price = sell.get('price') or 0
    if type(price) is not int or price < 0:
        raise ValueError('invalid ForeverDB price for item ' + str(sell.get('itemId')))
    components = [{'kind': 'money', 'amount': price}] if price else []
    for cost in sell.get('costs') or []:
        if cost.get('type') not in ('currency', 'item') or not positive(cost.get('id')) or not positive(cost.get('amount')):
            raise ValueError('invalid ForeverDB cost for item ' + str(sell.get('itemId')))
        components.append({'kind': cost['type'], 'id': cost['id'], 'amount': cost['amount']})
    if not components:
        return None
    stack = sell.get('stack') or 1
    if not positive(stack):
        raise ValueError('invalid ForeverDB stack for item ' + str(sell.get('itemId')))
    return {'components': sorted(components, key=lambda c: (c['kind'], c.get('id', 0))), 'quantity': stack}


def foreverdb_offers(vendors, favor):
    offers = {}
    for vendor in vendors:
        for sell in vendor.get('sells') or []:
            value = offer_value(sell)
            if value and positive(sell.get('itemId')):
                seen = vendor.get('seenInForever') is True and sell.get('seenInForever') is True and not sell.get('classicData')
                offers.setdefault(sell['itemId'], []).append((value, seen, bool(vendor.get('reputationFaction'))))
    for vendor in favor.get('vendors') or []:
        for sell in vendor.get('sells') or []:
            if not positive(sell.get('itemId')) or not positive(sell.get('favor')):
                raise ValueError("invalid Merchant's Favor offer")
            value = {'components': [{'kind': 'currency', 'id': FAVOR_CURRENCY, 'amount': sell['favor']}], 'quantity': 1}
            offers.setdefault(sell['itemId'], []).append((value, True, False))
    return offers


def foreverdb_prices(offers, keys, buy, build):
    incoming, disagree = {}, set()
    for faction, item in keys:
        found = offers.get(item)
        if not found:
            continue
        chosen = [o for o in found if o[1]] or found
        if len({json.dumps(o[0], sort_keys=True) for o in chosen}) > 1:
            disagree.add(item)
            continue
        value, seen = chosen[0][0], chosen[0][1]
        money = value['components'][0]['amount'] if [c['kind'] for c in value['components']] == ['money'] else None
        basis = 'unknown'
        if money is not None and money == buy.get(item):
            basis = 'undiscounted'
        elif money is not None and buy.get(item) and money < buy[item] and any(o[2] for o in chosen):
            basis = 'discounted'
        incoming[(faction, item)] = {'price': {'value': copy.deepcopy(value), 'era': 'forever', 'source': FOREVERDB_SOURCE.format(build), 'verified': seen, 'basis': basis}}
    return incoming, sorted(disagree)


def vendor_candidates(vendors, favor, known):
    stocks = [{s.get('itemId') for s in v.get('sells') or []} for v in vendors if v.get('seenInForever') is True]
    stocks += [{s.get('itemId') for s in v.get('sells') or []} for v in favor.get('vendors') or []]
    every = set().union(*known.values()) if known else set()
    result = {}
    for faction, items in known.items():
        own = [stock for stock in stocks if items & stock]
        elsewhere = set().union(*(stock for stock in stocks if not items & stock))
        found = set().union(*own) - every - elsewhere - NOT_IN_FOREVER if own else set()
        found = {item for item in found if positive(item)}
        if found:
            result[faction] = sorted(found)
    return result


def parse_itemsparse(text, factions):
    reader = csv.DictReader(io.StringIO(text.lstrip('\ufeff'), newline=''), strict=True)
    columns = ('ID', 'MinFactionID', 'MinReputation', 'BuyPrice')
    if not reader.fieldnames or not set(columns).issubset(reader.fieldnames):
        raise ValueError('invalid ItemSparse headers')
    standings, buy, stacks = {}, {}, {}
    try:
        for row in reader:
            item, faction, rank, price = (int(row[c]) for c in columns)
            if item <= 0 or item in buy:
                raise ValueError('invalid or duplicate ItemSparse item')
            buy[item] = price
            stacks[item] = int(row.get('VendorStackCount') or 1)
            if faction in factions and rank + 1 in STANDINGS.values():
                standings.setdefault(faction, {}).setdefault(rank + 1, []).append(item)
    except (csv.Error, TypeError) as error:
        raise ValueError('invalid ItemSparse CSV: ' + str(error)) from error
    if not buy:
        raise ValueError('empty ItemSparse CSV')
    return standings, buy, stacks


def client_base_prices(keys, buy, stacks, sales, disagree, listed, build, acquired=None):
    incoming, skipped = {}, {}
    source = 'wago.tools ItemSparse BuyPrice (build {0}), ' + ITEMSPARSE_PAGE + '{0}; sold by a vendor: {1}'
    for faction, item in keys:
        found = [offer for offer in sales.get(item, []) if offer[1]]
        if (faction, item) in (acquired or {}):
            skipped.setdefault(ACQUISITION_LABELS[acquired[(faction, item)]['kind']], []).append((faction, item))
        elif any([c['kind'] for c in offer[0]['components']] != ['money'] for offer in found):
            skipped.setdefault('sold for a currency or item', []).append((faction, item))
        elif item in disagree:
            skipped.setdefault('ForeverDB offers disagree', []).append((faction, item))
        elif not buy.get(item):
            skipped.setdefault('no client buy price', []).append((faction, item))
        elif not found and item not in listed:
            skipped.setdefault('no vendor evidence', []).append((faction, item))
        else:
            evidence = FOREVERDB_SOURCE.format(build[1]) if found else listed[item]
            value = {'components': [{'kind': 'money', 'amount': buy[item], 'base': True}], 'quantity': max(1, stacks.get(item, 1))}
            incoming[(faction, item)] = {'price': {'value': value, 'era': 'forever', 'source': source.format(build[0], evidence), 'verified': False, 'basis': 'undiscounted'}}
    return incoming, skipped


ACQUISITION_LABELS = {'quest': 'quest reward', 'drop': 'world drop'}
PLAIN_NAME = re.compile(r"[A-Za-z0-9 ',.:!?()-]+")


def validate_reward_sources(table):
    for key, entry in table.items():
        if not isinstance(key, tuple) or len(key) != 2 or not all(positive(x) for x in key) or not isinstance(entry, dict):
            raise ValueError('invalid reward source key: ' + str(key))
        kind = entry.get('kind')
        fields = {'kind', 'source'} | ({'quest', 'name'} if kind == 'quest' else set())
        extra = {'profession', 'giver'} if kind == 'quest' else set()
        if kind not in ACQUISITION_LABELS or not fields <= set(entry) <= fields | extra or not isinstance(entry['source'], str) or not entry['source'].strip():
            raise ValueError('invalid reward source for item ' + str(key[1]))
        if kind == 'quest' and (not positive(entry['quest']) or not isinstance(entry['name'], str) or not PLAIN_NAME.fullmatch(entry['name'])):
            raise ValueError('invalid quest reward source for item ' + str(key[1]))
        profession, giver = entry.get('profession'), entry.get('giver')
        if profession is not None and not (isinstance(profession, dict) and set(profession) == {'id', 'name'}
                                           and positive(profession['id']) and plain(profession['name'])):
            raise ValueError('invalid profession for item ' + str(key[1]))
        if giver is not None and not (isinstance(giver, dict) and set(giver) == {'npc', 'name', 'mapID', 'x', 'y', 'zone'}
                                      and positive(giver['npc']) and positive(giver['mapID']) and plain(giver['name'])
                                      and plain(giver['zone']) and all(fraction(giver[axis]) for axis in 'xy')):
            raise ValueError('invalid giver for item ' + str(key[1]))


def plain(value):
    return isinstance(value, str) and PLAIN_NAME.fullmatch(value) is not None


def fraction(value):
    return type(value) is float and 0 <= value <= 1


def render_reward_sources(table, present):
    validate_reward_sources(table)
    lines = ['ns.Data.RepRewardSources = {\n']
    for faction in sorted({faction for faction, item in table if (faction, item) in present}):
        lines.append('    [' + str(faction) + '] = {\n')
        for item in sorted(item for f, item in table if f == faction and (f, item) in present):
            entry = table[(faction, item)]
            fields = 'kind = "' + entry['kind'] + '"'
            if entry['kind'] == 'quest':
                fields += ', quest = ' + str(entry['quest']) + ', name = "' + entry['name'] + '"'
                profession, giver = entry.get('profession'), entry.get('giver')
                if profession:
                    fields += ', profession = { id = ' + str(profession['id']) + ', name = "' + profession['name'] + '" }'
                if giver:
                    fields += (', giver = { npc = ' + str(giver['npc']) + ', name = "' + giver['name'] + '", mapID = ' + str(giver['mapID'])
                               + ', x = ' + format(giver['x'], '.3f') + ', y = ' + format(giver['y'], '.3f') + ', zone = "' + giver['zone'] + '" }')
            lines.append('        [' + str(item) + '] = { ' + fields + ' },\n')
        lines.append('    },\n')
    return ''.join(lines) + '}\n'


def validate_reward_races(table):
    for key, entry in table.items():
        if not isinstance(key, tuple) or len(key) != 2 or not all(positive(x) for x in key) or not isinstance(entry, dict):
            raise ValueError('invalid reward race key: ' + str(key))
        races = entry.get('races')
        if (set(entry) != {'races', 'standing', 'source'} or not isinstance(races, tuple) or not races
                or len(set(races)) != len(races) or not set(races) <= RACE_TOKENS
                or entry['standing'] not in STANDINGS.values() or not isinstance(entry['source'], str) or not entry['source'].strip()):
            raise ValueError('invalid reward races for item ' + str(key[1]))


def race_standings(table, factions):
    validate_reward_races(table)
    found = {}
    for (faction, item), entry in table.items():
        if faction in factions:
            found.setdefault(faction, {}).setdefault(entry['source'], {}).setdefault(entry['standing'], []).append(item)
    return found


def render_reward_races(table, present):
    validate_reward_races(table)
    lines = ['ns.Data.RepRewardRaces = {\n']
    for faction in sorted({faction for faction, item in table if (faction, item) in present}):
        lines.append('    [' + str(faction) + '] = {\n')
        for item in sorted(item for f, item in table if f == faction and (f, item) in present):
            races = ', '.join('"' + race + '"' for race in sorted(table[(faction, item)]['races']))
            lines.append('        [' + str(item) + '] = { ' + races + ' },\n')
        lines.append('    },\n')
    return ''.join(lines) + '}\n'
