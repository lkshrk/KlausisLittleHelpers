import contextlib
import importlib.util
import io
import json
import pathlib
import tempfile
import unittest
from unittest.mock import patch

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / 'scripts' / 'rep-rewards.py'
BUILD = '9.9.9.1'
FOREVERDB = 'ForeverDB.net (build 9.9.9.1), https://foreverdb.net'
ITEMSPARSE = 'https://wago.tools/db2/ItemSparse?build=9.9.9.1'


def load():
    spec = importlib.util.spec_from_file_location('rewards_sources_test', SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def offer(item, price=0, costs=(), stack=1, seen=True):
    return {'itemId': item, 'price': price, 'stack': stack, 'seenInForever': seen, 'classicData': False,
            'costs': [{'type': kind, 'id': ident, 'amount': amount, 'name': 'x'} for kind, ident, amount in costs]}


def write_cache(root, vendors, favor_vendors, complete=True):
    (root / BUILD / 'vendors').mkdir(parents=True)
    (root / BUILD / 'merchants-favor').mkdir(parents=True)
    (root / 'current.json').write_text(json.dumps({'build': BUILD, 'complete': complete}))
    (root / BUILD / 'vendors' / '0000000.json').write_text(json.dumps({'data': vendors}))
    (root / BUILD / 'merchants-favor' / '0000000.json').write_text(json.dumps({'data': {'vendors': favor_vendors}}))


def vendor(ident, sells, discount=None, seen=True):
    return {'id': ident, 'name': 'Vendor %d' % ident, 'seenInForever': seen, 'sells': sells,
            'reputationFaction': {'id': discount, 'name': 'x'} if discount else None}


ITEMSPARSE_CSV = ('ID,Display_lang,MinFactionID,MinReputation,BuyPrice\n'
                  '1001,Known,2827,4,500\n'
                  '1002,Gated,2827,5,700\n'
                  '1004,Unsold,2827,6,900\n'
                  '1005,Other,72,4,100\n')


class Fixture:
    def __init__(self, catalog, vendors=(), favor=(), itemsparse=ITEMSPARSE_CSV, cache=True):
        self.directory = tempfile.TemporaryDirectory()
        root = pathlib.Path(self.directory.name)
        self.catalog = root / 'Rewards.lua'
        self.catalog.write_text(catalog)
        self.cache = root / 'cache'
        self.cache.mkdir()
        if cache:
            write_cache(self.cache, list(vendors), list(favor))
        self.itemsparse = root / 'ItemSparse.csv'
        self.itemsparse.write_text(itemsparse)

    def run(self, module, *extra, sources=('foreverdb', 'client')):
        argv = ['rep-rewards.py', '--catalog', str(self.catalog), '--foreverdb-cache', str(self.cache), '--itemsparse', str(self.itemsparse)]
        for source in sources:
            argv += ['--source', source]
        out, err = io.StringIO(), io.StringIO()
        with patch('sys.argv', argv + list(extra)), contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = module.main()
        return code, out.getvalue(), err.getvalue()

    def run_script(self, *extra):
        import subprocess
        argv = ['python3', '-I', str(SCRIPT), '--catalog', str(self.catalog), '--foreverdb-cache', str(self.cache), '--itemsparse', str(self.itemsparse)]
        return subprocess.run(argv + list(extra), capture_output=True, text=True)


BASE = '''local _, ns = ...
ns.Data = {}
ns.Data.RepRewards = {
    [2827] = {
        [5] = { 1001 },
    },
    [2586] = {
        [6] = { 2001 },
    },
}
ns.Data.RepRewardCosts = {}
'''


class FixtureTest(unittest.TestCase):
    def fixture(self, *args, **kwargs):
        fixture = Fixture(*args, **kwargs)
        self.addCleanup(fixture.directory.cleanup)
        return fixture


class ForeverDBPriceTest(FixtureTest):
    def test_vendor_and_favor_prices_land_with_foreverdb_provenance(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, price=500)])],
                          favor=[{'npcId': 2, 'name': 'Supply Officer', 'faction': 'Alliance', 'sells': [{'itemId': 2001, 'favor': 90, 'reputation': None}]}])
        code, out, _ = fixture.run(module)
        self.assertEqual(code, 0, out)
        text = fixture.catalog.read_text()
        self.assertIn('ns.Data.RepRewardCosts[2827][1001] = { { kind = "money", amount = 500 }, quantity = 1 }', text)
        self.assertIn('ns.Data.RepRewardCosts[2586][2001] = { { kind = "currency", id = 3402, amount = 90 }, quantity = 1 }', text)
        records = module.catalog_evidence(text)
        money, favor = records[(2827, 1001)]['price'], records[(2586, 2001)]['price']
        self.assertEqual((money['source'], money['era'], money['verified'], money['basis']), (FOREVERDB, 'forever', True, 'undiscounted'))
        self.assertEqual((favor['source'], favor['era'], favor['verified'], favor['basis']), (FOREVERDB, 'forever', True, 'unknown'))
        self.assertIn('Prices added: 2', out)
        code, out, _ = fixture.run(module)
        self.assertEqual(fixture.catalog.read_text(), text)
        self.assertIn('Prices added: 0', out)

    def test_vendor_currency_and_item_costs_and_unseen_offers(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, price=10, costs=[('item', 263439, 5)], stack=5, seen=False)]),
                                         vendor(3, [offer(2001, costs=[('currency', 3402, 90)])])])
        fixture.run(module)
        records = module.catalog_evidence(fixture.catalog.read_text())
        price = records[(2827, 1001)]['price']
        self.assertEqual(price['value'], {'components': [{'kind': 'item', 'id': 263439, 'amount': 5}, {'kind': 'money', 'amount': 10}], 'quantity': 5})
        self.assertEqual((price['verified'], price['basis']), (False, 'unknown'))
        self.assertEqual(records[(2586, 2001)]['price']['value']['components'], [{'kind': 'currency', 'id': 3402, 'amount': 90}])

    def test_differing_price_aborts_without_writing(self):
        module = load()
        catalog = BASE.replace('ns.Data.RepRewardCosts = {}', 'ns.Data.RepRewardCosts = { [2827] = { [1001] = { { kind = "money", amount = 400 } } } }')
        fixture = self.fixture(catalog, vendors=[vendor(1, [offer(1001, price=500)])])
        with self.assertRaises(ValueError):
            fixture.run(module)
        self.assertEqual(fixture.catalog.read_text(), catalog)

    def test_evidence_only_preserves_unselected_and_excluded_rewards(self):
        module = load()
        fixture = self.fixture(BASE.replace('[6] = { 2001 }', '[6] = { 22310, 2001 }'))
        evidence_file = fixture.cache / 'evidence.json'
        evidence_file.write_text('[]')
        before = fixture.catalog.read_text()
        with patch.object(module, 'fetch', side_effect=AssertionError('unexpected fetch')):
            code, out, _ = fixture.run(module, '--evidence-only', '--evidence', str(evidence_file), '--faction', '2827')
        self.assertEqual(code, 0, out)
        self.assertEqual(fixture.catalog.read_text().split('-- KLH_EVIDENCE_BEGIN')[0].rstrip(), before.rstrip())
        evidence_file.write_text(json.dumps([{'faction': 2586, 'item': 2001, 'fields': {}}]))
        with self.assertRaisesRegex(ValueError, 'evidence faction not selected'):
            fixture.run(module, '--evidence-only', '--evidence', str(evidence_file), '--faction', '2827')

    def test_ascii_check_handles_empty_list_and_grep_errors(self):
        import subprocess
        script = SCRIPT.with_name('check.sh').read_text()
        block = script[script.index('if [[ ${#textFiles[@]} -gt 0 ]]; then'):script.index('\nexit "$failed"')]
        for files, grep_status, expected in (('', 2, 0), ('file', 2, 1), ('file', 1, 0), ('file', 0, 1)):
            command = 'failed=0; textFiles=(' + files + '); grep() { return ' + str(grep_status) + '; };\n' + block + '\nexit "$failed"'
            result = subprocess.run(['bash', '-c', command], capture_output=True, text=True, timeout=5)
            self.assertEqual(result.returncode, expected, result.stderr)

    def test_client_only_rejects_classic_and_disagreeing_offers(self):
        module = load()
        for vendors in ([vendor(1, [offer(1001, price=500)], seen=False)],
                        [vendor(1, [offer(1001, price=500)]), vendor(2, [offer(1001, price=450)])]):
            fixture = self.fixture(BASE, vendors=vendors)
            code, out, _ = fixture.run(module, sources=('client',))
            self.assertEqual(code, 0, out)
            self.assertNotIn('price', module.catalog_evidence(fixture.catalog.read_text())[(2827, 1001)])

    def test_new_acquisition_label_is_written_in_same_run(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1002, price=700)])])
        with patch.dict(module.sources_module.REWARD_SOURCES, {(2827, 1002): {'kind': 'drop', 'source': 'https://example.test'}}):
            code, out, _ = fixture.run(module)
        self.assertEqual(code, 0, out)
        self.assertIn('[1002] = { kind = "drop" }', fixture.catalog.read_text())

    def test_faction_exclusions_do_not_touch_other_factions(self):
        module = load()
        catalog = BASE.replace('[6] = { 2001 }', '[6] = { 22310, 2001 }')
        fixture = self.fixture(catalog)
        fixture.run(module, '--faction', '2827', sources=('client',))
        self.assertIn('22310, 2001', fixture.catalog.read_text())

    def test_matching_price_with_unknown_basis_is_no_conflict(self):
        module = load()
        catalog = BASE.replace('ns.Data.RepRewardCosts = {}', 'ns.Data.RepRewardCosts = { [2827] = { [1001] = { { kind = "money", amount = 500 } } } }')
        fixture = self.fixture(catalog, vendors=[vendor(1, [offer(1001, price=500)])])
        code, out, _ = fixture.run(module, '--dry-run')
        self.assertEqual(code, 0, out)
        self.assertIn('conflicts: 0', out)

    def test_disagreeing_offers_are_reported_not_used(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, price=500)]), vendor(2, [offer(1001, price=450)])])
        _, out, _ = fixture.run(module)
        self.assertIn('ForeverDB offers disagree: 1001', out)
        self.assertNotIn('(2827, 1001)', str({k: v for k, v in module.catalog_evidence(fixture.catalog.read_text()).items() if 'price' in v}))

    def test_missing_or_incomplete_cache_skips_with_hint(self):
        module = load()
        for complete in (None, False):
            fixture = self.fixture(BASE, cache=False)
            if complete is False:
                write_cache(fixture.cache, [], [], complete=False)
            code, out, err = fixture.run(module, '--dry-run')
            self.assertEqual(code, 2)
            self.assertIn('scripts/foreverdb.py fetch', err)
            self.assertIn('Added: 0', out)


    def test_later_run_upgrades_an_unknown_basis(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, price=500)])])
        fixture.run(module, sources=('foreverdb',))
        self.assertEqual(module.catalog_evidence(fixture.catalog.read_text())[(2827, 1001)]['price']['basis'], 'unknown')
        code, out, _ = fixture.run(module)
        self.assertEqual(code, 0, out)
        self.assertEqual(module.catalog_evidence(fixture.catalog.read_text())[(2827, 1001)]['price']['basis'], 'undiscounted')
        self.assertIn('provenance updated: 1', out)

    def test_discount_vendor_price_below_buy_price_is_recorded_discounted(self):
        module = load()
        for discount, amount, basis in ((529, 400, 'discounted'), (529, 500, 'undiscounted'), (None, 400, 'unknown')):
            fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, price=amount)], discount=discount)])
            fixture.run(module)
            price = module.catalog_evidence(fixture.catalog.read_text())[(2827, 1001)]['price']
            self.assertEqual((price['value']['components'][0]['amount'], price['basis']), (amount, basis))

    def test_faction_lines_count_prices(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, price=500)])])
        _, out, _ = fixture.run(module, '--dry-run')
        self.assertIn('Powderfuse: added 0; unchanged 1; not in Forever 0; vendor not in Forever 0; conflicts 0; 1 standing candidates; prices from ForeverDB 1\n', out)
        self.assertIn('Azeroth Commerce Authority: added 0; unchanged 0; not in Forever 0; vendor not in Forever 0; conflicts 0; 0 standing candidates; standing source missing; no ForeverDB price\n', out)

    def test_conflict_count_is_reported(self):
        catalog = BASE.replace('ns.Data.RepRewardCosts = {}', 'ns.Data.RepRewardCosts = { [2827] = { [1001] = { { kind = "money", amount = 1 } } }, [2586] = { [2001] = { { kind = "money", amount = 1 } } } }')
        fixture = self.fixture(catalog, vendors=[vendor(1, [offer(1001, price=500), offer(2001, price=90)])])
        result = fixture.run_script()
        self.assertEqual(result.returncode, 1)
        self.assertIn('conflicts: 2;', result.stderr)
        self.assertIn('catalog update failed: 2 conflicts', result.stderr)

    def test_malformed_record_fails_cleanly(self):
        for vendors in (['not a vendor'], [vendor(1, ['not an offer'])], [vendor(1, [dict(offer(1001, price=5), costs=['x'])])]):
            fixture = self.fixture(BASE, vendors=vendors)
            result = fixture.run_script('--dry-run')
            self.assertEqual(result.returncode, 1)
            self.assertIn('catalog update failed: malformed ForeverDB record', result.stderr)
            self.assertNotIn('Traceback', result.stderr)


class ClientStandingTest(FixtureTest):
    def test_itemsparse_row_sets_standing_for_a_sold_item(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, price=500), offer(1002, price=700)])])
        code, out, _ = fixture.run(module)
        self.assertEqual(code, 0, out)
        text = fixture.catalog.read_text()
        self.assertRegex(text, r'\[6\] = \{ 1002 \}')
        standing = module.catalog_evidence(text)[(2827, 1002)]['standing']
        self.assertEqual((standing['value'], standing['source'], standing['era'], standing['verified']), (6, ITEMSPARSE, 'forever', True))
        self.assertNotIn('1005', text)

    def test_unsold_gate_and_unknown_vendor_item_are_reported_not_added(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, price=500), offer(1003, price=10)])])
        _, out, _ = fixture.run(module)
        text = fixture.catalog.read_text()
        self.assertNotIn('1003', text.split('KLH_EVIDENCE_BEGIN')[0])
        self.assertNotIn('1004', text)
        self.assertIn('vendor items without a standing: 1003', out)
        self.assertRegex(out, r'client gates without a Forever seller: 1002 1004')

    def test_candidates_are_only_sold_by_faction_vendors(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, price=500), offer(1003, price=10), offer(159, price=5), offer(272078, price=5)]),
                                              vendor(2, [offer(159, price=5)])])
        _, out, _ = fixture.run(module, '--dry-run')
        self.assertRegex(out, r'vendor items without a standing: 1003\n')

    def test_client_standing_conflict_aborts(self):
        module = load()
        fixture = self.fixture(BASE, itemsparse=ITEMSPARSE_CSV.replace('1001,Known,2827,4', '1001,Known,2827,6'))
        with self.assertRaises(ValueError):
            fixture.run(module, sources=('client',))
        self.assertEqual(fixture.catalog.read_text(), BASE)

    def test_itemsparse_is_fetched_for_the_build(self):
        module = load()
        fixture = self.fixture(BASE)
        argv = ['rep-rewards.py', '--catalog', str(fixture.catalog), '--foreverdb-cache', str(fixture.cache), '--source', 'client', '--dry-run']
        with patch.object(module, 'fetch', return_value=ITEMSPARSE_CSV) as fetch, patch('sys.argv', argv), contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()) as err:
            module.main()
        self.assertEqual(err.getvalue().count('cache missing'), 1)
        self.assertEqual(fetch.call_args[0][0], 'https://wago.tools/db2/ItemSparse/csv?build=9.9.9.1')

    def test_kb_only_run_reads_forever_sales_from_the_cache(self):
        module = load()
        meta = json.dumps({'game': 'World of Warcraft: Forever', 'counts': {'items': 2, 'item_sources': 2}})
        items = 'id,required_reputation,buy_price_copper\n17051,Thorium Brotherhood - Friendly,1\n17018,Thorium Brotherhood - Friendly,1\n'
        item_sources = 'item_id,kind,source_id\n17051,vendor,12944\n17018,vendor,12944\n'
        for cache in (True, False):
            fixture = self.fixture(BASE, vendors=[vendor(1, [offer(17051, price=70000)])], cache=cache)
            with patch.object(module, 'fetch', side_effect=[meta, items, item_sources, meta]):
                code, out, err = fixture.run(module, '--faction', '59', '--dry-run', sources=('kb',))
            if cache:
                self.assertIn('[5] = { 17051 }', out)
                self.assertIn('vendor not in Forever 1;', out)
                self.assertNotIn('cache missing', err)
            else:
                self.assertNotIn('17051 }', out)
                self.assertIn('vendor not in Forever 2;', out)
                self.assertEqual(err.count('cache missing'), 1)

    def test_itemsparse_without_required_columns_is_rejected(self):
        module = load()
        with self.assertRaises(ValueError):
            module.parse_itemsparse('ID,MinFactionID\n1,2\n', {2827: 'Powderfuse'})


BASE_LINE = 'ns.Data.RepRewardCosts[2827][1001] = { { kind = "money", amount = 500, base = true }, quantity = 1 }'
OTHER_SALE = [vendor(9, [offer(9999, price=1)])]


class ClientBasePriceTest(FixtureTest):
    def run_listed(self, fixture, module, listed, *extra, sources=('foreverdb', 'client')):
        with patch.object(module.sources_module, 'CLIENT_PRICE_VENDORS', listed):
            return fixture.run(module, *extra, sources=sources)

    def test_listed_vendor_item_gets_the_client_base_price(self):
        module = load()
        fixture = self.fixture(BASE, vendors=OTHER_SALE)
        code, out, _ = self.run_listed(fixture, module, {1001: 'https://example.test/vendor'})
        self.assertEqual(code, 0, out)
        text = fixture.catalog.read_text()
        self.assertIn(BASE_LINE, text)
        price = module.catalog_evidence(text)[(2827, 1001)]['price']
        self.assertEqual(price['value'], {'components': [{'kind': 'money', 'amount': 500, 'base': True}], 'quantity': 1})
        self.assertEqual((price['era'], price['verified'], price['basis']), ('forever', False, 'undiscounted'))
        self.assertIn(ITEMSPARSE, price['source'])
        self.assertIn('https://example.test/vendor', price['source'])
        self.assertIn('Client base prices: 1', out)
        self.assertIn('client base prices 1', out)
        code, out, _ = self.run_listed(fixture, module, {1001: 'https://example.test/vendor'})
        self.assertEqual(fixture.catalog.read_text(), text)
        self.assertIn('Client base prices: 0', out)

    def test_item_without_vendor_evidence_stays_unknown(self):
        module = load()
        fixture = self.fixture(BASE)
        _, out, _ = self.run_listed(fixture, module, {})
        self.assertNotIn('RepRewardCosts[2827][1001]', fixture.catalog.read_text())
        self.assertIn('Powderfuse: no vendor evidence: 1001', out)

    def test_sourced_price_is_never_overridden(self):
        module = load()
        catalog = BASE.replace('ns.Data.RepRewardCosts = {}', 'ns.Data.RepRewardCosts = { [2827] = { [1001] = { { kind = "money", amount = 400 } } } }')
        fixture = self.fixture(catalog, vendors=OTHER_SALE)
        code, out, _ = self.run_listed(fixture, module, {1001: 'https://example.test/vendor'})
        self.assertEqual(code, 0, out)
        self.assertIn('conflicts: 0', out)
        self.assertEqual(module.catalog_evidence(fixture.catalog.read_text())[(2827, 1001)]['price']['value']['components'], [{'kind': 'money', 'amount': 400}])

    def test_zero_buy_price_is_no_price(self):
        module = load()
        fixture = self.fixture(BASE, itemsparse=ITEMSPARSE_CSV.replace('1001,Known,2827,4,500', '1001,Known,2827,4,0'))
        _, out, _ = self.run_listed(fixture, module, {1001: 'https://example.test/vendor'})
        self.assertNotIn('RepRewardCosts[2827][1001]', fixture.catalog.read_text())
        self.assertIn('Powderfuse: no client buy price: 1001', out)

    def test_currency_vendor_gets_no_base_price(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, costs=[('currency', 3402, 90)])])])
        _, out, _ = self.run_listed(fixture, module, {1001: 'https://example.test/vendor'}, sources=('client',))
        self.assertNotIn('RepRewardCosts[2827][1001]', fixture.catalog.read_text())
        self.assertIn('Powderfuse: sold for a currency or item: 1001', out)

    def test_foreverdb_gold_sale_is_evidence_and_its_price_replaces_the_base_price(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, price=450)])])
        self.run_listed(fixture, module, {}, sources=('client',))
        price = module.catalog_evidence(fixture.catalog.read_text())[(2827, 1001)]['price']
        self.assertEqual(price['value']['components'], [{'kind': 'money', 'amount': 500, 'base': True}])
        self.assertIn(FOREVERDB, price['source'])
        code, out, _ = self.run_listed(fixture, module, {})
        self.assertEqual(code, 0, out)
        text = fixture.catalog.read_text()
        self.assertIn('ns.Data.RepRewardCosts[2827][1001] = { { kind = "money", amount = 450 }, quantity = 1 }', text)
        self.assertEqual(module.catalog_evidence(text)[(2827, 1001)]['price']['source'], FOREVERDB)

    def test_disagreeing_offers_get_no_base_price(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(1, [offer(1001, price=500)]), vendor(2, [offer(1001, price=450)])])
        self.run_listed(fixture, module, {1001: 'https://example.test/vendor'})
        self.assertNotIn('RepRewardCosts[2827][1001]', fixture.catalog.read_text())

    def test_vendor_stack_count_sets_the_quantity(self):
        module = load()
        csv = ITEMSPARSE_CSV.replace('BuyPrice\n', 'BuyPrice,VendorStackCount\n').replace(',500\n', ',500,5\n').replace(',700\n', ',700,1\n').replace(',900\n', ',900,1\n').replace(',100\n', ',100,1\n')
        fixture = self.fixture(BASE, itemsparse=csv)
        self.run_listed(fixture, module, {1001: 'https://example.test/vendor'})
        self.assertIn('ns.Data.RepRewardCosts[2827][1001] = { { kind = "money", amount = 500, base = true }, quantity = 5 }', fixture.catalog.read_text())


EXCLUDED = '''local _, ns = ...
ns.Data = {}
ns.Data.RepRewards = {
    [2827] = {
        [5] = { 1001 },
    },
    [609] = {
        [5] = { 22310, 3001, 22772 },
        [6] = {
            3002, 3003, 3004, 3005, 3006, 3007, 3008, 3009, 3010, 3011,
            22773, 3012,
        },
        [7] = { 22312 },
    },
}
ns.Data.RepRewardCosts = {}
'''


class ExclusionTest(FixtureTest):
    def test_excluded_items_are_dropped_from_the_catalog_and_its_provenance(self):
        module = load()
        fixture = self.fixture(EXCLUDED)
        with patch.object(module, 'NOT_IN_FOREVER', frozenset()):
            fixture.run(module, sources=('client',))
        self.assertIn((609, 22312), module.catalog_evidence(fixture.catalog.read_text()))
        code, out, _ = fixture.run(module, sources=('client',))
        self.assertEqual(code, 0, out)
        text = fixture.catalog.read_text()
        base = text.split('KLH_EVIDENCE_BEGIN')[0]
        for item in ('22310', '22772', '22773', '22312'):
            self.assertNotIn(item, base)
        self.assertIn('[5] = { 3001 }', base)
        self.assertIn('3010, 3011,\n            3012,\n        },', base)
        self.assertNotIn('[7]', base)
        records = module.catalog_evidence(text)
        self.assertNotIn((609, 22312), records)
        self.assertIn((609, 3001), records)
        self.assertIn('Removed: 4', out)
        fixture.run(module, sources=('client',))
        self.assertEqual(fixture.catalog.read_text(), text)

    def test_dry_run_reports_but_keeps_excluded_items(self):
        module = load()
        fixture = self.fixture(EXCLUDED, itemsparse=ITEMSPARSE_CSV + '22310,Herb Bag,609,4,20000\n')
        _, out, _ = fixture.run(module, '--dry-run', sources=('client',))
        self.assertEqual(fixture.catalog.read_text(), EXCLUDED)
        self.assertNotIn('Cenarion Circle: client gates without a Forever seller', out)
        self.assertIn('Removed: 4', out)
        self.assertIn('-        [7] = { 22312 },', out)

    def test_forever_exclusions_are_listed_with_their_rule(self):
        module = load()
        rules = module.sources_module.NO_FOREVER_SOURCE
        self.assertEqual(rules, {22310: 'vendor', 22772: 'vendor', 22773: 'vendor', 22312: 'vendor', 22683: 'vendor', 22774: 'vendor',
                                 22704: 'vendor', 22703: 'vendor', 228982: 'season'})
        self.assertTrue(set(rules) <= module.NOT_IN_FOREVER)
        self.assertTrue(module.sources_module.NO_CLIENT_DATA <= module.NOT_IN_FOREVER)


SOURCED = {
    (2827, 1001): {'kind': 'quest', 'quest': 77, 'name': "Mother's Gift", 'source': 'https://example.test/quest/77'},
    (2586, 2001): {'kind': 'drop', 'source': 'https://example.test/drop'},
    (2827, 9999): {'kind': 'drop', 'source': 'https://example.test/absent'},
}
SOURCES_BLOCK = '''ns.Data.RepRewardSources = {
    [2586] = {
        [2001] = { kind = "drop" },
    },
    [2827] = {
        [1001] = { kind = "quest", quest = 77, name = "Mother's Gift" },
    },
}
'''


class RewardSourceTest(FixtureTest):
    def run_sourced(self, fixture, module, table, *extra, sources=('foreverdb', 'client')):
        with patch.object(module.sources_module, 'REWARD_SOURCES', table):
            return fixture.run(module, *extra, sources=sources)

    def test_sources_table_is_written_for_catalog_items_and_kept_on_rerun(self):
        module = load()
        fixture = self.fixture(BASE, vendors=OTHER_SALE)
        code, out, _ = self.run_sourced(fixture, module, SOURCED)
        self.assertEqual(code, 0, out)
        text = fixture.catalog.read_text()
        self.assertIn(SOURCES_BLOCK, text.split('KLH_EVIDENCE_BEGIN')[0])
        self.assertNotIn('9999', text)
        self.assertIn('Powderfuse: quest reward: 1001', out)
        self.assertIn('Azeroth Commerce Authority: world drop: 2001', out)
        self.assertNotIn('no vendor evidence: 1001', out)
        self.run_sourced(fixture, module, SOURCED)
        self.assertEqual(fixture.catalog.read_text(), text)
        changed = dict(SOURCED)
        del changed[(2586, 2001)]
        self.run_sourced(fixture, module, changed)
        updated = fixture.catalog.read_text()
        self.assertNotIn('[2001] = { kind = "drop" }', updated)
        self.assertIn('[1001] = { kind = "quest", quest = 77, name = "Mother\'s Gift" }', updated)

    def test_source_names_must_be_plain(self):
        module = load()
        for entry in ({'kind': 'quest', 'quest': 1, 'name': 'Bad "name"', 'source': 'x'}, {'kind': 'vendor', 'source': 'x'},
                      {'kind': 'quest', 'name': 'No id', 'source': 'x'}, {'kind': 'drop'}):
            fixture = self.fixture(BASE)
            with self.assertRaises(ValueError):
                self.run_sourced(fixture, module, {(2827, 1001): entry}, sources=('client',))
            self.assertEqual(fixture.catalog.read_text(), BASE)

    def test_bundled_sources(self):
        module = load()
        table = module.sources_module.REWARD_SOURCES
        quests = {key: (entry['quest'], entry['name']) for key, entry in table.items() if entry['kind'] == 'quest'}
        ring = (97235, 'A Ring of Gems')
        ammo, dust = (96414, 'Choice Ammunition'), (96422, 'Dust to Dust')
        hyjal = {(2765, 274389): ammo, (2765, 274390): ammo, (2765, 274391): dust, (2765, 274392): dust, (2765, 274395): dust, (2765, 274400): dust}
        for key, (quest, _) in hyjal.items():
            self.assertEqual(quests.pop(key)[0], quest)
            self.assertEqual(table[key]['profession'], {'id': 202, 'name': 'Engineering'} if quest == 96414 else {'id': 333, 'name': 'Enchanting'})
            self.assertEqual(table[key]['giver'], {'npc': 264797, 'name': 'Aisarra Nightmeadow', 'mapID': 2482, 'x': 0.71, 'y': 0.512, 'zone': 'Mount Hyjal'})
        self.assertEqual(quests, {(2819, 275968): ring, (2819, 275969): ring, (2819, 275970): ring, (2819, 275971): ring,
                                  (2819, 277519): (97266, "First One's Free"), (2798, 276502): (98916, 'Take Full Control'),
                                  (2799, 276504): (98917, 'Darkspear Island Domination'), (576, 21326): (8481, 'The Root of All Evil')})
        self.assertEqual([key for key, entry in table.items() if entry['kind'] == 'drop'], [(529, 12698)])
        self.assertTrue(all(entry['source'].startswith('https://') for entry in table.values()))

    def test_profession_and_giver_are_written_and_checked(self):
        module = load()
        giver = {'npc': 5, 'name': 'Mara', 'mapID': 12, 'x': 0.5, 'y': 0.25, 'zone': 'Far Hills'}
        entry = {'kind': 'quest', 'quest': 77, 'name': 'Gift', 'source': 'x', 'profession': {'id': 333, 'name': 'Enchanting'}, 'giver': giver}
        text = module.sources_module.render_reward_sources({(2827, 1001): entry}, {(2827, 1001)})
        self.assertIn('[1001] = { kind = "quest", quest = 77, name = "Gift", profession = { id = 333, name = "Enchanting" }, '
                      'giver = { npc = 5, name = "Mara", mapID = 12, x = 0.500, y = 0.250, zone = "Far Hills" } },', text)
        for bad in ({'profession': {'id': 0, 'name': 'Enchanting'}}, {'profession': {'id': 333}}, {'giver': dict(giver, x=2.0)},
                    {'giver': dict(giver, name='Bad "name"')}, {'vendor': 1}):
            with self.assertRaises(ValueError):
                module.sources_module.validate_reward_sources({(2827, 1001): dict(entry, **bad)})
        with self.assertRaises(ValueError):
            module.sources_module.validate_reward_sources({(2827, 1001): {'kind': 'drop', 'source': 'x', 'giver': giver}})

    def test_guardians_rewards_have_vendor_evidence(self):
        module = load()
        listed = module.sources_module.CLIENT_PRICE_VENDORS
        for item in (274379, 274025):
            self.assertIn('Rhylin Stonethorn', listed[item])


RACED = {(72, 3001): {'races': ('Human',), 'standing': 8, 'source': 'https://example.org/att-vendor'}}
RACES_BLOCK = '''ns.Data.RepRewardRaces = {
    [72] = {
        [3001] = { "Human" },
    },
}
'''


class RewardRaceTest(FixtureTest):
    def run_raced(self, fixture, module, table, *extra, sources=('races', 'foreverdb')):
        with patch.object(module.sources_module, 'REWARD_RACES', table):
            return fixture.run(module, *extra, sources=sources)

    def test_race_rewards_get_their_standing_price_and_race_table_and_rerun_is_stable(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(9, [offer(3001, price=200000)])])
        code, out, _ = self.run_raced(fixture, module, RACED)
        self.assertEqual(code, 0, out)
        text = fixture.catalog.read_text()
        base, block = text.split('KLH_EVIDENCE_BEGIN')
        self.assertIn('[72] = {\n        [8] = { 3001 },', base)
        self.assertIn(RACES_BLOCK, base)
        self.assertIn('ns.Data.RepRewardCosts[72][3001] = { { kind = "money", amount = 200000 }, quantity = 1 }', block)
        records = module.catalog_evidence(text)
        self.assertEqual(records[(72, 3001)]['standing']['source'], 'https://example.org/att-vendor')
        self.assertEqual(records[(72, 3001)]['standing']['era'], 'forever')
        self.assertIn('Source: https://example.org/att-vendor', out)
        self.run_raced(fixture, module, RACED)
        self.assertEqual(fixture.catalog.read_text(), text)
        self.run_raced(fixture, module, {}, sources=('client',))
        dropped = fixture.catalog.read_text()
        self.assertNotIn('RepRewardRaces', dropped)
        self.assertIn('[8] = { 3001 }', dropped, 'the catalog standing stays without the race entry')

    def test_race_table_follows_the_reward_sources(self):
        module = load()
        fixture = self.fixture(BASE, vendors=[vendor(9, [offer(3001, price=200000)])])
        with patch.object(module.sources_module, 'REWARD_SOURCES', SOURCED):
            code, out, _ = self.run_raced(fixture, module, RACED)
        self.assertEqual(code, 0, out)
        base = fixture.catalog.read_text().split('KLH_EVIDENCE_BEGIN')[0]
        self.assertIn(SOURCES_BLOCK + RACES_BLOCK, base)

    def test_race_standing_conflict_aborts(self):
        module = load()
        catalog = BASE.replace('    [2586] = {', '    [72] = {\n        [5] = { 3001 },\n    },\n    [2586] = {')
        fixture = self.fixture(catalog)
        with self.assertRaises(module.ConflictError):
            self.run_raced(fixture, module, RACED, sources=('races',))
        self.assertEqual(fixture.catalog.read_text(), catalog)

    def test_race_entries_are_checked(self):
        module = load()
        good = RACED[(72, 3001)]
        for bad in ({'races': ['Human']}, {'races': ()}, {'races': ('Undead',)}, {'races': ('Human', 'Human')},
                    {'standing': 9}, {'source': ' '}, {'vendor': 1}):
            with self.assertRaises(ValueError):
                module.sources_module.validate_reward_races({(72, 3001): dict(good, **bad)})
        with self.assertRaises(ValueError):
            module.sources_module.validate_reward_races({(72, 0): good})
        fixture = self.fixture(BASE)
        with self.assertRaises(ValueError):
            self.run_raced(fixture, module, {(72, 3001): dict(good, races=('Elf',))}, sources=('races',))
        self.assertEqual(fixture.catalog.read_text(), BASE)

    def test_bundled_city_mounts(self):
        module = load()
        table = module.sources_module.REWARD_RACES
        self.assertEqual(len(table), 52)
        races = {72: 'Human', 47: 'Dwarf', 54: 'Gnome', 69: 'NightElf', 76: 'Orc', 81: 'Tauren', 68: 'Scourge', 530: 'Troll'}
        counts = {72: 6, 47: 6, 54: 7, 69: 7, 76: 7, 81: 6, 68: 7, 530: 6}
        for (faction, item), entry in table.items():
            self.assertEqual(entry['races'], (races[faction],))
            self.assertEqual(entry['standing'], 8)
            self.assertIn('AllTheThings (commit 844cc6e)', entry['source'])
            self.assertIn('mobalytics.gg/wow-forever/guides/mounts-riding-skill', entry['source'])
        self.assertEqual({f: sum(1 for k in table if k[0] == f) for f in races}, counts)
        self.assertNotIn((72, 2411), table)


if __name__ == '__main__':
    unittest.main()
