import importlib.util
import pathlib
import tempfile
import unittest
from unittest.mock import patch

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / 'scripts' / 'rep-rewards.py'


class CatalogTest(unittest.TestCase):
    def test_discovers_integrated_factions_and_rejects_bad_entries(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        data = 'ns.Data.RepFactions = { { id = 1, name = "One", side = "Alliance" }, { id = 2, name = "New" } }'
        self.assertEqual(module.discover_factions(data), {1: 'One', 2: 'New'})
        with self.assertRaises(ValueError):
            module.discover_factions(data.replace('id = 2', 'id = 1'))
        with self.assertRaises(ValueError):
            module.discover_factions(data.replace('id = 2', 'id = nope'))

    def test_extracts_only_standing_sections_and_sorts(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        html = ''.join('<section aria-labelledby="standing-' + name + '"><h3 id="standing-' + name + '">' + name + '</h3><ul><li><a href="/en/forever/item/' + str(item) + '">x</a></li></ul></section>' for name, item in [('friendly', 5), ('honored', 6), ('revered', 10), ('exalted', 12)])
        self.assertEqual(module.parse_rewards(html), {5: [5], 6: [6], 7: [10], 8: [12]})

    def test_items_missing_from_forever_are_never_added(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        self.assertIn(272078, module.NOT_IN_FOREVER)
        catalog = 'ns.Data.RepRewards = {\n    [2798] = {\n        [5] = { 7 },\n    },\n}\n'
        stats = {'added': 0, 'skipped': 0}
        merged = module.merge_catalog(catalog, {2798: {6: [272078, 9]}}, stats)
        self.assertNotIn('272078', merged)
        self.assertIn('9', merged)
        self.assertEqual(stats['added'], 1)
        self.assertEqual(stats['excluded'], 1)
        shipped = (SCRIPT.parents[1] / 'Features' / 'RepFinder' / 'Data' / 'Rewards.lua').read_text()
        for item in module.NOT_IN_FOREVER:
            self.assertNotRegex(shipped, r'\b' + str(item) + r'\b')

    def test_merge_new_integrated_faction(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        catalog = 'ns.Data.RepRewards = {}'
        merged = module.merge_catalog(catalog, {123: {5: [42]}}, integrated={123: 'New'})
        self.assertIn('[123] = {', merged)
        self.assertIn('[5] = { 42 }', merged)
        self.assertEqual(module.merge_catalog(merged, {123: {5: [42]}}, integrated={123: 'New'}), merged)

    def test_merge_adds_without_losing_existing_data(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        catalog = 'local prices = { forever = 100, classic = 200 }\nns.Data.RepRewards = {\n    [2799] = {\n        [5] = { 7, 9 },\n    },\n    [1] = { [8] = { 3 } },\n}\n'
        result = module.merge_catalog(catalog, {2799: {5: [8, 9], 6: [10]}})
        self.assertIn('[5] = { 7, 9, 8 }', result)
        self.assertIn('[6] = { 10 }', result)
        self.assertIn('local prices = { forever = 100, classic = 200 }', result)
        self.assertIn('[1] = { [8] = { 3 } }', result)
        self.assertEqual(module.merge_catalog(result, {2799: {5: [8, 9], 6: [10]}}), result)
        with self.assertRaises(ValueError):
            module.merge_catalog(catalog, {2799: {6: [7]}})

    def test_merge_supports_missing_final_comma(self):
        import subprocess
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        catalog = 'ns.Data.RepRewards = { [2799] = { [5] = { 7 } } }'
        result = module.merge_catalog(catalog, {2799: {6: [8]}})
        compiled = subprocess.run(['luac5.1', '-p', '-'], input=result, text=True, capture_output=True)
        self.assertEqual(compiled.returncode, 0, compiled.stderr)

    def test_faction_search_cannot_escape_catalog(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with self.assertRaises(ValueError):
            module.merge_catalog('ns.Data.RepRewards = {}\nlocal other = { [2799] = { [5] = { 1 } } }', {2799: {5: [2]}})

    def test_rejects_partial_and_unstructured_source(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with self.assertRaises(ValueError):
            module.parse_rewards('<section aria-labelledby="standing-friendly"><a href="/en/forever/item/5">x</a></section>')

    def test_rejects_lua_comments_and_strings_in_catalog(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with self.assertRaises(ValueError):
            module.merge_catalog('ns.Data.RepRewards = { -- [2799] = { [5] = { 1 } }\n}', {2799: {5: [2]}})

    def test_rejects_multiple_lists_per_standing(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        html = ''.join('<section aria-labelledby="standing-' + name + '"><h3 id="standing-' + name + '">x</h3><ul><li><a href="/en/forever/item/' + str(item) + '">x</a></li></ul>' + ('<ul><li><a href="/en/forever/item/99">other</a></li></ul>' if item == 5 else '') + '</section>' for name, item in [('friendly', 5), ('honored', 6), ('revered', 10), ('exalted', 12)])
        with self.assertRaises(ValueError):
            module.parse_rewards(html)

    def test_stale_catalog_is_not_overwritten(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory) / 'catalog.lua'
            path.write_text('newer')
            with self.assertRaises(ValueError):
                module.write_catalog(path, 'old', 'replacement')
            self.assertEqual(path.read_text(), 'newer')

    def test_malformed_source_does_not_write(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory) / 'catalog.lua'
            path.write_text('unchanged')
            class Response:
                def __enter__(self): return self
                def __exit__(self, *args): pass
                def read(self, size): return b'blocked'
            with patch.object(module, 'urlopen', return_value=Response()), patch('sys.argv', ['script', '--output', str(path), '--faction', '2799', '--catalog', str(path)]):
                with self.assertRaises(ValueError):
                    module.main()
            self.assertEqual(path.read_text(), 'unchanged')

    def test_rejects_empty_or_ambiguous_source(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with self.assertRaises(ValueError):
            module.parse_rewards('<html>blocked</html>')
        with self.assertRaises(ValueError):
            module.parse_rewards('<section aria-labelledby="standing-friendly"><a href="/en/forever/item/1"></a></section><section aria-labelledby="standing-exalted"><a href="/en/forever/item/1"></a></section>')



class KnowledgeBaseTest(unittest.TestCase):
    def test_explicit_reputation_and_vendor_only(self):
        spec = importlib.util.spec_from_file_location('rewards_kb', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        items = '\ufeffid,required_reputation,buy_price_copper\n10,Timbermaw Hold - Friendly,123\n11,Timbermaw Hold - Honored,456\n12,Unknown - Exalted,789\n'
        sources = 'item_id,kind,source_id\n10,vendor,100\n11,quest,0\n12,vendor,102\n'
        meta = {'game': 'World of Warcraft: Forever', 'counts': {'items': 3, 'item_sources': 3}}
        self.assertEqual(module.parse_kb(items, sources, meta, {576: 'Timbermaw Hold'}), {576: {5: [10]}})
        meta['counts']['items'] = 4
        with self.assertRaises(ValueError):
            module.parse_kb(items, sources, meta, {576: 'Timbermaw Hold'})

    def test_malformed_csv_is_reported_as_value_error(self):
        spec = importlib.util.spec_from_file_location('rewards_kb_bad', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        meta = {'game': 'World of Warcraft: Forever', 'counts': {'items': 1, 'item_sources': 0}}
        with self.assertRaises(ValueError):
            module.parse_kb('id,required_reputation,buy_price_copper\n1,"unterminated', 'item_id,kind,source_id\n', meta, {})

    def test_kb_standing_conflict_is_rejected(self):
        spec = importlib.util.spec_from_file_location('rewards_kb_conflict', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with self.assertRaises(ValueError):
            module.merge_catalog('ns.Data.RepRewards = { [576] = { [5] = { 10 } } }', {576: {6: [10]}})

    def test_cli_detects_metadata_race_and_writes_exclusive_candidate(self):
        spec = importlib.util.spec_from_file_location('rewards_kb_cli', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        import contextlib
        import io
        import json
        meta = {'game': 'World of Warcraft: Forever', 'counts': {'items': 1, 'item_sources': 1}}
        items = 'id,required_reputation,buy_price_copper\n10,Timbermaw Hold - Friendly,123\n'
        sources = 'item_id,kind,source_id\n10,vendor,100\n'
        with tempfile.TemporaryDirectory() as tmp:
            catalog = pathlib.Path(tmp) / 'catalog.lua'
            output = pathlib.Path(tmp) / 'candidate.lua'
            original = 'ns.Data.RepRewards = { [576] = { [5] = { 7 } } }\n'
            catalog.write_text(original)
            argv = ['rep-rewards.py', '--source', 'kb', '--faction', '576', '--catalog', str(catalog), '--output', str(output)]
            responses = [json.dumps(meta), items, sources, json.dumps(meta)]
            with patch.object(module, 'fetch', side_effect=responses), patch('sys.argv', argv), contextlib.redirect_stdout(io.StringIO()) as diff, contextlib.redirect_stderr(io.StringIO()):
                module.main()
            self.assertIn('[5] = { 7, 10 }', output.read_text())
            self.assertIn('+', diff.getvalue())
            self.assertEqual(catalog.read_text(), original)
            with patch.object(module, 'fetch', side_effect=responses), patch('sys.argv', argv), contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                with self.assertRaises(FileExistsError):
                    module.main()
            output.unlink()
            changed = dict(meta, generated_utc='different')
            with patch.object(module, 'fetch', side_effect=[json.dumps(meta), items, sources, json.dumps(changed)]), patch('sys.argv', argv), contextlib.redirect_stderr(io.StringIO()):
                with self.assertRaises(ValueError):
                    module.main()
            self.assertFalse(output.exists())

class UpdateCliTest(unittest.TestCase):
    def test_default_updates_catalog_and_summarizes(self):
        import subprocess
        html = ''.join('<section aria-labelledby="standing-' + name + '"><h3 id="standing-' + name + '">x</h3><ul><li><a href="/en/forever/item/' + str(item) + '">x</a></li></ul></section>' for name, item in [('friendly', 5), ('honored', 6), ('revered', 7), ('exalted', 8)])
        with tempfile.TemporaryDirectory() as tmp:
            catalog = pathlib.Path(tmp) / 'catalog.lua'
            catalog.write_text('ns.Data.RepRewards = { [2799] = { [5] = { 9 } } }\nlocal costs = { 123 }\n')
            wrapper = "import runpy,sys,urllib.request,io; urllib.request.urlopen=lambda *a,**k: io.BytesIO(" + repr(html.encode()) + "); sys.argv=" + repr([str(SCRIPT), '--source', 'forg', '--catalog', str(catalog), '--faction', '2799']) + "; runpy.run_path(" + repr(str(SCRIPT)) + ",run_name='__main__')"
            result = subprocess.run(['python3', '-I', '-c', wrapper], text=True, capture_output=True)
            self.assertEqual(result.returncode, 2, result.stderr)
            self.assertIn('2799 Theramore Expeditionary Force: added 4; unchanged 0; not in Forever 0; vendor not in Forever 0; conflicts 0;', result.stdout)
            self.assertIn('[5] = { 9, 5 }', catalog.read_text())
            self.assertIn('local costs = { 123 }', catalog.read_text())
            self.assertIn('Added: 4', result.stdout)
            self.assertIn('Source:', result.stdout)

    def test_invalid_generated_lua_is_not_written(self):
        spec = importlib.util.spec_from_file_location('rewards_invalid', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory() as tmp:
            catalog = pathlib.Path(tmp) / 'catalog.lua'
            original = 'ns.Data.RepRewards = {}\ninvalid lua'
            catalog.write_text(original)
            with patch('sys.argv', ['script', '--source', 'forg', '--catalog', str(catalog), '--faction', '809']):
                with self.assertRaises(ValueError):
                    module.main()
            self.assertEqual(catalog.read_text(), original)

    def test_unmapped_faction_is_reported(self):
        import contextlib
        import io
        spec = importlib.util.spec_from_file_location('rewards_missing', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory() as tmp:
            catalog = pathlib.Path(tmp) / 'catalog.lua'
            catalog.write_text('ns.Data.RepRewards = {}')
            with patch('sys.argv', ['script', '--source', 'forg', '--catalog', str(catalog), '--faction', '809']), contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(module.main(), 2)
            self.assertIn('809', out.getvalue())
            self.assertIn('missing', out.getvalue())

    def test_default_fetches_both_sources_and_merges(self):
        import contextlib
        import io
        import json
        spec = importlib.util.spec_from_file_location('rewards_both', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        meta = {'game': 'World of Warcraft: Forever', 'counts': {'items': 1, 'item_sources': 1}}
        items = 'id,required_reputation,buy_price_copper\n10,Theramore Expeditionary Force - Friendly,123\n'
        sources = 'item_id,kind,source_id\n10,vendor,100\n'
        html = ''.join('<section aria-labelledby="standing-' + name + '"><h3 id="standing-' + name + '">x</h3><ul><li><a href="/en/forever/item/' + str(item) + '">x</a></li></ul></section>' for name, item in [('friendly', 5), ('honored', 6), ('revered', 7), ('exalted', 8)])
        with tempfile.TemporaryDirectory() as tmp:
            catalog = pathlib.Path(tmp) / 'catalog.lua'
            catalog.write_text('ns.Data.RepRewards = { [2799] = { [5] = { 9 } } }')
            with patch.object(module, 'fetch', side_effect=[json.dumps(meta), items, sources, json.dumps(meta), html]), patch('sys.argv', ['script', '--catalog', str(catalog), '--faction', '2799', '--foreverdb-cache', tmp]), contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()) as err:
                module.main()
            self.assertEqual(err.getvalue().count('cache missing'), 1)
            self.assertIn('10', catalog.read_text())
            self.assertIn('5', catalog.read_text())
            self.assertEqual(out.getvalue().count('Source:'), 2)

    def test_concurrent_writer_cannot_replace_catalog(self):
        import fcntl
        spec = importlib.util.spec_from_file_location('rewards_lock', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory() as tmp:
            path = pathlib.Path(tmp) / 'catalog.lua'
            path.write_text('original')
            with path.parent.joinpath('.catalog.lua.lock').open('w') as lock:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                with self.assertRaises(BlockingIOError):
                    module.write_catalog(path, 'original', 'changed')
            self.assertEqual(path.read_text(), 'original')

    def test_atomic_write_rejects_stale_original(self):
        spec = importlib.util.spec_from_file_location('rewards_write', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        with tempfile.TemporaryDirectory() as tmp:
            path = pathlib.Path(tmp) / 'catalog.lua'
            path.write_text('original')
            module.write_catalog(path, 'original', 'updated')
            self.assertEqual(path.read_text(), 'updated')
            with self.assertRaises((ValueError, FileExistsError)):
                module.write_catalog(path, 'original', 'bad')
            self.assertEqual(path.read_text(), 'updated')

    def test_cenarion_items_without_client_data_are_not_in_forever(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        for item in (20382, 20506, 20511, 22209, 22214, 22766, 22771):
            self.assertIn(item, module.NOT_IN_FOREVER)

    def test_factions_without_a_forever_vendor_get_no_rewards(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        self.assertEqual(module.NO_FOREVER_VENDOR, frozenset({59, 270}))
        catalog = 'ns.Data.RepRewards = {\n    [609] = {\n        [5] = { 7 },\n    },\n}\n'
        stats = {'added': 0, 'skipped': 0}
        merged = module.merge_catalog(catalog, {270: {5: [19766]}, 609: {6: [9]}}, stats, integrated={270: 'Zandalar Tribe', 609: 'Cenarion Circle'})
        self.assertNotIn('19766', merged)
        self.assertIn('[6] = { 9 }', merged)
        self.assertEqual(stats['added'], 1)
        self.assertEqual(stats['no_vendor'], 1)
        self.assertNotIn('excluded', stats)

    def test_vendor_skip_lifts_for_items_sold_in_forever(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        catalog = 'ns.Data.RepRewards = {}'
        stats = {'added': 0, 'skipped': 0}
        merged = module.merge_catalog(catalog, {59: {5: [17018, 17051]}}, stats, integrated={59: 'Thorium Brotherhood'}, sold={17051})
        self.assertIn('[5] = { 17051 }', merged)
        self.assertNotIn('17018', merged)
        self.assertEqual(stats['added'], 1)
        self.assertEqual(stats['no_vendor'], 1)

    def test_base_flag_only_on_money_components(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        def record(component):
            return {(1, 2): {'price': {'value': {'components': [component], 'quantity': 1}, 'era': 'forever', 'source': 's', 'verified': False, 'basis': 'undiscounted'}}}
        module.validate_evidence(record({'kind': 'money', 'amount': 5, 'base': True}))
        for bad in ({'kind': 'money', 'amount': 5, 'base': False}, {'kind': 'item', 'id': 3, 'amount': 5, 'base': True}, {'kind': 'money', 'amount': 5, 'base': 1}):
            with self.assertRaises(ValueError):
                module.validate_evidence(record(bad))

    def test_base_price_round_trips_through_the_catalog(self):
        spec = importlib.util.spec_from_file_location('rewards', SCRIPT)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        catalog = 'local _, ns = ...\nns.Data = {}\nns.Data.RepRewards = { [609] = { [5] = { 7 } } }\nns.Data.RepRewardCosts = {}\n'
        price = {'value': {'components': [{'kind': 'money', 'amount': 75000, 'base': True}], 'quantity': 1}, 'era': 'forever', 'source': 's', 'verified': False, 'basis': 'undiscounted'}
        updated, conflicts = module.update_catalog_evidence(catalog, {(609, 7): {'price': price}})
        self.assertEqual(conflicts, [])
        self.assertIn('ns.Data.RepRewardCosts[609][7] = { { kind = "money", amount = 75000, base = true }, quantity = 1 }', updated)
        self.assertEqual(module.runtime_evidence(updated)[(609, 7)]['price']['value'], price['value'])
        sourced = dict(price, value={'components': [{'kind': 'money', 'amount': 70000}], 'quantity': 1}, verified=True, basis='unknown')
        replaced, conflicts = module.update_catalog_evidence(updated, {(609, 7): {'price': sourced}})
        self.assertEqual(conflicts, [])
        self.assertEqual(module.catalog_evidence(replaced)[(609, 7)]['price']['value'], sourced['value'])
        kept, conflicts = module.update_catalog_evidence(replaced, {(609, 7): {'price': price}})
        self.assertEqual(conflicts, [])
        self.assertEqual(module.catalog_evidence(kept)[(609, 7)]['price']['value'], sourced['value'])


if __name__ == '__main__':
    unittest.main()
