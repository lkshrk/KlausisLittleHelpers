import copy
import importlib.util
import pathlib
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / 'scripts' / 'rep-rewards.py'
spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
rewards = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rewards)


def evidence(value, era, source, verified=True, basis='undiscounted'):
    return {'value': value, 'era': era, 'source': source, 'verified': verified, 'basis': basis}


def price(*components, quantity=1):
    return {'components': list(components), 'quantity': quantity}


class PriceMergeTest(unittest.TestCase):
    def test_forever_supersedes_classic_and_conflicts_are_reported_both_ways(self):
        classic = evidence(price({'kind': 'money', 'amount': 100}, quantity=5), 'classic', 'classic vendor')
        forever = evidence(price({'kind': 'item', 'id': 42, 'amount': 3}), 'forever', 'forever vendor')
        for old, new, expected in ((classic, forever, forever), (forever, classic, forever)):
            records, conflicts = rewards.merge_evidence({(1, 2): {'price': old}}, {(1, 2): {'price': new}})
            self.assertEqual(records[(1, 2)]['price'], expected)
            self.assertEqual(conflicts, [{'key': (1, 2), 'field': 'price', 'existing': old, 'incoming': new}])

    def test_unverified_or_unknown_basis_does_not_override_classic(self):
        old = evidence(price({'kind': 'money', 'amount': 10}), 'classic', 'old')
        for new in (evidence(price(), 'forever', 'new', verified=False), evidence(price(), 'forever', 'new', basis='unknown')):
            records, conflicts = rewards.merge_evidence({(1, 2): {'price': old}}, {(1, 2): {'price': new}})
            self.assertEqual(records[(1, 2)]['price'], old)
            self.assertEqual(len(conflicts), 1)

    def test_matching_verified_evidence_upgrades_unverified_nonmanual(self):
        value = price({'kind': 'money', 'amount': 10})
        for era in ('forever', 'classic'):
            old = evidence(value, era, 'old', verified=False)
            new = evidence(value, era, 'new')
            records, conflicts = rewards.merge_evidence({(1, 2): {'price': old}}, {(1, 2): {'price': new}})
            self.assertEqual(records[(1, 2)]['price'], new)
            self.assertEqual(conflicts, [])
        old = evidence(value, 'manual', 'hand', verified=False)
        records, _ = rewards.merge_evidence({(1, 2): {'price': old}}, {(1, 2): {'price': evidence(value, 'forever', 'new')}})
        self.assertEqual(records[(1, 2)]['price'], old)

    def test_inserted_and_replaced_components_are_canonical(self):
        money, item = {'kind': 'money', 'amount': 4}, {'kind': 'item', 'id': 3, 'amount': 2}
        incoming = evidence(price(money, item), 'forever', 'new')
        for existing in ({}, {(1, 2): {'price': evidence(price(money), 'classic', 'old')}}):
            records, _ = rewards.merge_evidence(existing, {(1, 2): {'price': incoming}})
            self.assertEqual(records[(1, 2)]['price']['value']['components'], [item, money])
            self.assertEqual(incoming['value']['components'], [money, item])

    def test_unknown_basis_is_not_a_conflict_with_the_same_value(self):
        value = price({'kind': 'money', 'amount': 10})
        for old_basis, new_basis in (('unknown', 'undiscounted'), ('undiscounted', 'unknown')):
            old = evidence(value, 'manual', 'hand', verified=False, basis=old_basis)
            records, conflicts = rewards.merge_evidence({(1, 2): {'price': old}}, {(1, 2): {'price': evidence(value, 'forever', 'new', basis=new_basis)}})
            self.assertEqual((records[(1, 2)]['price'], conflicts), (old, []))
        old = evidence(value, 'forever', 'old', basis='discounted')
        _, conflicts = rewards.merge_evidence({(1, 2): {'price': old}}, {(1, 2): {'price': evidence(value, 'forever', 'new')}})
        self.assertEqual(len(conflicts), 1)

    def test_known_basis_upgrades_unknown_in_the_same_era(self):
        value = price({'kind': 'money', 'amount': 10})
        old = evidence(value, 'forever', 'old', basis='unknown')
        new = evidence(value, 'forever', 'new')
        records, conflicts = rewards.merge_evidence({(1, 2): {'price': old}}, {(1, 2): {'price': new}})
        self.assertEqual((records[(1, 2)]['price'], conflicts), (new, []))
        records, _ = rewards.merge_evidence({(1, 2): {'price': old}}, {(1, 2): {'price': evidence(value, 'forever', 'new', verified=False)}})
        self.assertEqual(records[(1, 2)]['price'], old)

    def test_standing_precedence_and_conflicts(self):
        old = evidence(5, 'classic', 'old', basis='not_applicable')
        new = evidence(6, 'forever', 'new', basis='not_applicable')
        for first, second, expected in ((old, new, new), (new, old, new)):
            records, conflicts = rewards.merge_evidence({(1, 2): {'standing': first}}, {(1, 2): {'standing': second}})
            self.assertEqual(records[(1, 2)]['standing'], expected)
            self.assertEqual(conflicts, [{'key': (1, 2), 'field': 'standing', 'existing': first, 'incoming': second}])
        manual = evidence(5, 'manual', 'hand', basis='not_applicable')
        records, conflicts = rewards.merge_evidence({(1, 2): {'standing': manual}}, {(1, 2): {'standing': new}})
        self.assertEqual(records[(1, 2)]['standing'], manual)
        self.assertEqual(len(conflicts), 1)

    def test_components_are_order_independent(self):
        money, item = {'kind': 'money', 'amount': 4}, {'kind': 'item', 'id': 3, 'amount': 2}
        old = evidence(price(money, item, quantity=5), 'manual', 'old')
        new = evidence(price(item, money, quantity=5), 'forever', 'new')
        records, conflicts = rewards.merge_evidence({(1, 2): {'price': old}}, {(1, 2): {'price': new}})
        expected = copy.deepcopy(old)
        expected['value']['components'] = [item, money]
        self.assertEqual(records[(1, 2)]['price'], expected)
        self.assertEqual(conflicts, [])

    def test_unknown_is_not_free_and_manual_is_preserved(self):
        for old in (evidence(None, 'unknown', 'old', verified=False, basis='unknown'), evidence(price(), 'manual', 'old')):
            new = evidence(price({'kind': 'money', 'amount': 10}), 'forever', 'new')
            records, conflicts = rewards.merge_evidence({(1, 2): {'price': old}}, {(1, 2): {'price': new}})
            self.assertEqual(records[(1, 2)]['price'], old)
            self.assertEqual(conflicts[0]['existing'], old)
            self.assertEqual(conflicts[0]['incoming'], new)

    def test_fields_and_inputs_are_isolated(self):
        standing = evidence(6, 'manual', 'hand', basis='not_applicable')
        offer = evidence(price({'kind': 'money', 'amount': 4}, quantity=5), 'forever', 'vendor')
        existing, incoming = {(1, 2): {'standing': standing}}, {(1, 2): {'price': offer}}
        snapshots = copy.deepcopy((existing, incoming))
        records, conflicts = rewards.merge_evidence(existing, incoming)
        records[(1, 2)]['price']['value']['components'][0]['amount'] = 99
        self.assertEqual((existing, incoming), snapshots)
        self.assertEqual(conflicts, [])

    def test_malformed_inputs_are_rejected(self):
        valid = evidence(price(), 'forever', 'vendor')
        bad_values = [None, [], {(True, 2): {'price': valid}}, {(1, 2): None}, {(1, 2): {'price': None}}, {(1, 2): {'price': {**valid, 'era': []}}}, {(1, 2): {'price': {**valid, 'verified': 1}}}, {(1, 2): {'price': {**valid, 'basis': []}}}, {(1, 2): {'price': evidence(None, 'forever', 'vendor')}}, {(1, 2): {'price': evidence(price({'kind': 'money', 'amount': 0}), 'forever', 'vendor')}}, {(1, 2): {'price': evidence(price({'kind': 'item', 'id': 0, 'amount': 1}), 'forever', 'vendor')}}, {(1, 2): {'price': evidence(price(quantity=0), 'forever', 'vendor')}}]
        for bad in bad_values:
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                rewards.merge_evidence({}, bad)



class PersistenceTest(unittest.TestCase):
    def test_restart_precedence_and_existing_cost_preservation(self):
        catalog = '''local _, ns = ...
ns.Data = {}
ns.Data.RepRewards = { [1] = { [5] = { 2, 3 } } }
ns.Data.RepRewardCosts = { [1] = { [2] = { { kind = "money", amount = 9 } } } }
'''
        classic = evidence(price({'kind': 'money', 'amount': 10}, quantity=5), 'classic', 'fixture classic')
        forever = evidence(price({'kind': 'item', 'id': 42, 'amount': 3}), 'forever', 'fixture forever')
        first, conflicts = rewards.update_catalog_evidence(catalog, {(1, 2): {'price': classic}, (1, 3): {'price': classic}})
        self.assertEqual(len(conflicts), 1)
        second, conflicts = rewards.update_catalog_evidence(first, {(1, 3): {'price': forever}})
        self.assertEqual(len(conflicts), 1)
        records = rewards.catalog_evidence(second)
        self.assertEqual(records[(1, 2)]['price']['value']['components'][0]['amount'], 9)
        self.assertEqual(records[(1, 3)]['price'], forever)
        self.assertEqual(rewards.update_catalog_evidence(second, {(1, 3): {'price': forever}})[0], second)

    def test_stale_base_or_damaged_provenance_is_rejected(self):
        catalog = 'local _, ns = ...\nns.Data = {}\nns.Data.RepRewards = { [1] = { [5] = { 2 } } }\nns.Data.RepRewardCosts = {}\n'
        updated, _ = rewards.update_catalog_evidence(catalog, {(1, 2): {'price': evidence(price({'kind': 'money', 'amount': 4}), 'classic', 'fixture')}})
        with self.assertRaises(ValueError):
            rewards.update_catalog_evidence(updated.replace('[5] = { 2 }', '[6] = { 2 }'), {})
        with self.assertRaises(ValueError):
            rewards.update_catalog_evidence(updated.replace('KLH_EVIDENCE_END', 'BROKEN'), {})

    def test_existing_catalog_additions_retain_persisted_evidence(self):
        base = 'local _, ns = ...\nns.Data = {}\nns.Data.RepRewards = { [1] = { [5] = { 2 } } }\nns.Data.RepRewardCosts = {}\n'
        offer = evidence(price({'kind': 'money', 'amount': 10}), 'classic', 'fixture')
        first, _ = rewards.update_catalog_evidence(base, {(1, 2): {'price': offer}})
        changed = rewards.merge_catalog_with_evidence(first, {1: {5: [3]}})
        self.assertEqual(rewards.catalog_evidence(changed)[(1, 2)]['price'], offer)
        self.assertEqual(rewards.catalog_evidence(changed)[(1, 3)]['standing']['value'], 5)

    def test_cli_applies_reviewed_fixture_across_processes(self):
        import json
        import subprocess
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory)
            catalog = path / 'Rewards.lua'
            catalog.write_text('local _, ns = ...\nns.Data = {}\nns.Data.RepRewards = { [529] = { [5] = { 2 } } }\nns.Data.RepRewardCosts = {}\n')
            fixture = path / 'evidence.json'
            offer = evidence(price({'kind': 'money', 'amount': 10}, quantity=5), 'classic', 'fixture vendor')
            fixture.write_text(json.dumps([{'faction': 529, 'item': 2, 'fields': {'price': offer}}]))
            cmd = ['python3', '-I', str(SCRIPT), '--catalog', str(catalog), '--evidence', str(fixture), '--evidence-only']
            result = subprocess.run(cmd, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            original = catalog.read_text()
            self.assertEqual(rewards.catalog_evidence(original)[(529, 2)]['price'], offer)
            result = subprocess.run(cmd, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(catalog.read_text(), original)

    def test_interrupted_and_stale_writes_leave_catalog_intact(self):
        import tempfile
        from unittest import mock
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory) / 'Rewards.lua'
            path.write_text('original')
            with mock.patch.object(rewards.os, 'replace', side_effect=OSError('interrupted')):
                with self.assertRaises(OSError):
                    rewards.write_catalog(path, 'original', 'updated')
            self.assertEqual(path.read_text(), 'original')
            self.assertEqual(sorted(p.name for p in path.parent.iterdir()), ['.Rewards.lua.lock', 'Rewards.lua'])
            path.write_text('editor change')
            with self.assertRaises(ValueError):
                rewards.write_catalog(path, 'original', 'updated')
            self.assertEqual(path.read_text(), 'editor change')

    def test_argent_classic_fallback_prices_are_confirmed_by_foreverdb(self):
        catalog = (SCRIPT.parents[1] / 'Features/RepFinder/Data/Rewards.lua').read_text()
        records = rewards.catalog_evidence(catalog)
        for item in (13724, 13810, 13813, 13482, 19216, 19328, 19442, 19205, 19217, 19329):
            entry = records[(529, item)]['price']
            self.assertEqual((entry['era'], entry['basis'], entry['verified'], entry['source']), ('forever', 'undiscounted', True, 'ForeverDB.net (build 1.60.1.71139), https://foreverdb.net'))
        self.assertEqual(records[(529, 13724)]['price']['value'], price({'kind': 'money', 'amount': 6000}, quantity=5))

    def test_source_addition_preserves_attribution(self):
        base = 'local _, ns = ...\nns.Data = {}\nns.Data.RepRewards = { [1] = { [5] = { 2 } } }\nns.Data.RepRewardCosts = {}\n'
        changed = rewards.merge_catalog_with_evidence(base, {1: {5: [3]}}, source='fixture source', era='forever')
        record = rewards.catalog_evidence(changed)[(1, 3)]['standing']
        self.assertEqual((record['source'], record['era']), ('fixture source', 'forever'))

    def test_lua_evaluation_has_timeout(self):
        import subprocess
        from unittest import mock
        with mock.patch.object(rewards.subprocess, 'run', side_effect=subprocess.TimeoutExpired('lua', 1)):
            with self.assertRaises(ValueError):
                rewards.catalog_evidence('catalog')

    def test_cli_rejects_damaged_provenance_without_candidates(self):
        import subprocess
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory) / 'Rewards.lua'
            path.write_text('local _, ns = ...\nns.Data = {}\nns.Data.RepRewards = {}\nns.Data.RepRewardCosts = {}\n-- KLH_EVIDENCE_BEGIN broken\n')
            result = subprocess.run(['python3', '-I', str(SCRIPT), '--catalog', str(path), '--source', 'forg', '--faction', '529', '--dry-run'], capture_output=True, text=True)
            self.assertEqual(result.returncode, 1, result.stderr)

    def test_currency_costs_round_trip(self):
        base = '''local _, ns = ...
ns.Data = {}
ns.Data.RepRewards = { [1] = { [6] = { 2, 3 } } }
ns.Data.RepRewardCosts = { [1] = { [2] = { { kind = "currency", id = 3402, amount = 1200 } } } }
'''
        favor = evidence(price({'kind': 'currency', 'id': 3402, 'amount': 15}), 'forever', 'fixture')
        updated, conflicts = rewards.update_catalog_evidence(base, {(1, 3): {'price': favor}})
        self.assertEqual(conflicts, [])
        records = rewards.catalog_evidence(updated)
        self.assertEqual(records[(1, 2)]['price']['value']['components'], [{'kind': 'currency', 'id': 3402, 'amount': 1200}])
        self.assertEqual(records[(1, 3)]['price'], favor)
        self.assertIn('{ kind = "currency", id = 3402, amount = 15 }', updated)
        with self.assertRaises(ValueError):
            rewards.merge_evidence({}, {(1, 2): {'price': evidence(price({'kind': 'currency', 'amount': 1}), 'forever', 'fixture')}})

    def test_source_of_hand_price_is_recorded_without_redefining_it(self):
        base = 'local _, ns = ...\nns.Data = {}\nns.Data.RepRewards = { [1] = { [5] = { 2 } } }\nns.Data.RepRewardCosts = { [1] = { [2] = { { kind = "money", amount = 9 } } } }\n'
        records = rewards.runtime_evidence(base)
        records[(1, 2)]['price'].update(era='forever', source='fixture vendor', verified=True)
        updated = rewards.render_evidence(base, rewards.runtime_evidence(base), records)
        self.assertNotIn('RepRewardCosts[1][2] =', updated.split(rewards.EVIDENCE_BEGIN, 1)[1])
        self.assertEqual(rewards.catalog_evidence(updated)[(1, 2)]['price']['source'], 'fixture vendor')
        self.assertEqual(rewards.update_catalog_evidence(updated, {})[0], updated)

    def test_cost_guard_is_written_once_per_faction(self):
        base = 'local _, ns = ...\nns.Data = {}\nns.Data.RepRewards = { [1] = { [5] = { 2, 3 } }, [4] = { [5] = { 6 } } }\nns.Data.RepRewardCosts = {}\n'
        money = lambda n: evidence(price({'kind': 'money', 'amount': n}), 'forever', 'fixture')
        updated, _ = rewards.update_catalog_evidence(base, {(1, 2): {'price': money(5)}, (1, 3): {'price': money(7)}, (4, 6): {'price': money(9)}})
        block = updated.split(rewards.EVIDENCE_BEGIN, 1)[1]
        self.assertEqual(block.count('ns.Data.RepRewardCosts[1] = ns.Data.RepRewardCosts[1] or {}'), 1)
        self.assertEqual(block.count('ns.Data.RepRewardCosts[4] = ns.Data.RepRewardCosts[4] or {}'), 1)
        for line in ('ns.Data.RepRewardCosts[1][2] = { { kind = "money", amount = 5 }', 'ns.Data.RepRewardCosts[1][3] = { { kind = "money", amount = 7 }',
                     'ns.Data.RepRewardCosts[4][6] = { { kind = "money", amount = 9 }'):
            self.assertIn(line, block)
        self.assertEqual(rewards.update_catalog_evidence(updated, {})[0], updated)

    def test_damaged_begin_marker_rejected(self):
        base = 'local _, ns = ...\nns.Data = {}\nns.Data.RepRewards = { [1] = { [5] = { 2 } } }\nns.Data.RepRewardCosts = {}\n'
        updated, _ = rewards.update_catalog_evidence(base, {})
        with self.assertRaises(ValueError):
            rewards.catalog_evidence(updated.replace('KLH_EVIDENCE_BEGIN', 'KLH_EVIDENCE_BROKEN'))

    def test_batch_addition_keeps_each_source(self):
        base = 'local _, ns = ...\nns.Data = {}\nns.Data.RepRewards = { [1] = { [5] = { 2 } } }\nns.Data.RepRewardCosts = {}\n'
        changed = rewards.merge_catalog_with_evidence(base, {1: {5: [3, 4]}}, attribution={(1, 3): ('forg', 'forever'), (1, 4): ('kb', 'unknown')})
        records = rewards.catalog_evidence(changed)
        self.assertEqual(records[(1, 3)]['standing']['source'], 'forg')
        self.assertEqual(records[(1, 4)]['standing']['source'], 'kb')

    def test_overlapping_sources_are_retained(self):
        sources = {(1, 3): ('kb', 'unknown')}
        rewards.record_attribution(sources, (1, 3), 'forg', 'forever')
        self.assertEqual(sources[(1, 3)], ('forg; kb', 'forever'))

    def test_existing_sourced_addition_gains_corroboration(self):
        base = 'local _, ns = ...\nns.Data = {}\nns.Data.RepRewards = { [1] = { [5] = { 2 } } }\nns.Data.RepRewardCosts = {}\n'
        first = rewards.merge_catalog_with_evidence(base, {1: {5: [3]}}, source='kb', era='unknown')
        second = rewards.merge_catalog_with_evidence(first, {1: {5: [3]}}, attribution={(1, 3): ('forg; kb', 'forever')})
        self.assertEqual(rewards.catalog_evidence(second)[(1, 3)]['standing']['source'], 'forg; kb')

if __name__ == '__main__':
    unittest.main()
