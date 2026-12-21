import contextlib
import email.utils
import http.client
import importlib.util
import io
import json
import os
import pathlib
import tempfile
import unittest
import urllib.error
import urllib.request

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / 'scripts' / 'foreverdb.py'
KEY = 'fake-key-0123456789'


def load():
    spec = importlib.util.spec_from_file_location('foreverdb', SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


FIXTURES = json.loads((pathlib.Path(__file__).parent / 'foreverdb_fixtures.json').read_text())


def quest_row(i):
    return dict(FIXTURES['quests'][i % 3], id=i)


def vendor_row(i):
    return dict(FIXTURES['vendor'], id=i, reputationFaction={'id': 72 if i % 2 else 99, 'name': 'X'})


def asked(fake):
    return [c[0].rsplit('/', 1)[1] for c in fake.calls]


class Fake:
    def __init__(self, module, build='1.60.1.71139', quests=250, vendors=120, script=None):
        self.module = module
        self.build = build
        self.sizes = {'quests': quests, 'vendors': vendors}
        self.calls = []
        self.sleeps = []
        self.script = script or {}
        self.missing = set()

    def http(self, url, headers):
        self.calls.append((url, dict(headers)))
        path, _, query = url.partition('?')
        path = path.removeprefix(self.module.BASE)
        params = dict(p.split('=') for p in query.split('&')) if query else {}
        queued = self.script.get(len(self.calls))
        if queued:
            return queued
        meta = {'build': self.build}
        if path == 'meta':
            data = {'build': self.build, 'quests': str(self.sizes['quests']), 'vendors': str(self.sizes['vendors']), 'items': 5}
            return 200, {}, json.dumps({'data': data, 'meta': meta}).encode()
        if path == 'merchants-favor':
            return 200, {}, json.dumps({'data': {'tiers': [1, 2]}, 'meta': meta}).encode()
        if path.startswith('quests/'):
            quest_id = int(path.split('/')[1])
            if quest_id in self.missing:
                return 404, {}, b'{"error":{"code":"not_found"}}'
            return 200, {}, json.dumps({'data': dict(quest_row(quest_id), name='Detail %d' % quest_id), 'meta': meta}).encode()
        if path.startswith('items/'):
            item_id = int(path.split('/')[1])
            if item_id in self.missing:
                return 404, {}, b'{"error":{"code":"not_found"}}'
            bonding = 'Binds when picked up' if item_id % 2 else 'Binds when equipped'
            return 200, {}, json.dumps({'data': {'id': item_id, 'name': 'Item %d' % item_id, 'bonding': bonding}, 'meta': meta}).encode()
        total = self.sizes[path]
        offset, limit = int(params['offset']), int(params['limit'])
        make = quest_row if path == 'quests' else vendor_row
        rows = [make(i) for i in range(offset, min(offset + limit, total))]
        nxt = '/api/v1/%s?limit=%d&offset=%d' % (path, limit, offset + limit) if offset + limit < total else None
        return 200, {}, json.dumps({'data': rows, 'meta': dict(meta, total=total, limit=limit, offset=offset, next=nxt)}).encode()

    def client(self, cache):
        return self.module.Client(KEY, cache, http=self.http, sleep=self.sleeps.append)


class ForeverDbTest(unittest.TestCase):
    def setUp(self):
        self.module = load()
        self.tmp = tempfile.TemporaryDirectory()
        self.cache = pathlib.Path(self.tmp.name)
        self.addCleanup(self.tmp.cleanup)

    def run_fetch(self, fake, dry_run=False):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = self.module.fetch(fake.client(self.cache), dry_run)
        return code, out.getvalue(), err.getvalue()

    def test_pagination_follows_meta_next(self):
        fake = Fake(self.module)
        code, _, _ = self.run_fetch(fake)
        self.assertEqual(code, 0)
        urls = [c[0] for c in fake.calls]
        self.assertEqual(sum('quests?' in u for u in urls), 3)
        self.assertEqual(sum('vendors?' in u for u in urls), 2)
        self.assertTrue(any('offset=200' in u for u in urls))
        self.assertTrue(all('full=1' in u for u in urls if 'vendors?' in u))

    def test_headers_carry_key_and_agent(self):
        fake = Fake(self.module)
        self.run_fetch(fake)
        headers = fake.calls[0][1]
        self.assertEqual(headers['X-API-Key'], KEY)
        self.assertTrue(headers['User-Agent'].startswith('klh-foreverdb/'))

    def test_cache_hit_makes_only_the_meta_request(self):
        fake = Fake(self.module)
        self.run_fetch(fake)
        fake.calls.clear()
        self.run_fetch(fake)
        self.assertEqual(len(fake.calls), 1)
        self.assertTrue(fake.calls[0][0].endswith('/meta'))

    def test_new_build_refetches(self):
        fake = Fake(self.module)
        self.run_fetch(fake)
        fake.calls.clear()
        fake.build = '1.60.2.1'
        self.run_fetch(fake)
        self.assertGreater(len(fake.calls), 5)
        self.assertTrue((self.cache / '1.60.1.71139').is_dir())
        self.assertTrue((self.cache / '1.60.2.1').is_dir())

    def test_429_waits_retry_after_then_retries(self):
        fake = Fake(self.module, script={2: (429, {'retry-after': '7'}, b'{}')})
        code, _, _ = self.run_fetch(fake)
        self.assertEqual(code, 0)
        self.assertIn(7, fake.sleeps)
        urls = [c[0] for c in fake.calls]
        self.assertEqual(urls[1], urls[2])

    def test_402_stops_cleanly_and_keeps_fetched_pages(self):
        fake = Fake(self.module, script={4: (402, {}, json.dumps({'error': {'code': 'subscription_required'}}).encode())})
        code, _, err = self.run_fetch(fake)
        self.assertEqual(code, 3)
        self.assertIn('quota', err.lower())
        files = list((self.cache / '1.60.1.71139').rglob('*.json'))
        self.assertEqual(len(files), 2)
        fake.script.clear()
        fake.calls.clear()
        self.run_fetch(fake)
        quest_urls = [c[0] for c in fake.calls if 'quests?' in c[0]]
        self.assertEqual(len(quest_urls), 1)
        self.assertIn('offset=200', quest_urls[0])

    def test_key_never_leaks(self):
        body = json.dumps({'error': {'code': KEY, 'message': 'key ' + KEY + ' rejected'}}).encode()
        fake = Fake(self.module, script={1: (401, {}, body)})
        client = fake.client(self.cache)
        with self.assertRaises(self.module.ApiError) as raised:
            client.get('meta')
        self.assertNotIn(KEY, str(raised.exception))
        self.assertEqual(client.scrub('a ' + KEY + ' b'), 'a *** b')
        fake = Fake(self.module)
        code, out, err = self.run_fetch(fake)
        self.assertNotIn(KEY, out + err)
        for path in self.cache.rglob('*'):
            if path.is_file():
                self.assertNotIn(KEY, path.read_text())

    def test_network_errors_become_api_errors_and_cache_stays_resumable(self):
        def broken(url, headers):
            raise urllib.error.URLError('reset ' + KEY)
        client = self.module.Client(KEY, self.cache, http=broken, sleep=lambda s: None)
        with self.assertRaises(self.module.ApiError) as raised:
            client.get('meta')
        self.assertNotIn(KEY, str(raised.exception))
        for error in (TimeoutError('slow'), http.client.IncompleteRead(b'x')):
            def fail(url, headers, error=error):
                raise error
            with self.assertRaises(self.module.ApiError):
                self.module.Client(KEY, self.cache, http=fail, sleep=lambda s: None).get('meta')
        fake = Fake(self.module)
        real = fake.http
        state = {'n': 0}
        def flaky(url, headers):
            state['n'] += 1
            if state['n'] == 4:
                raise urllib.error.URLError('down ' + KEY)
            return real(url, headers)
        client = self.module.Client(KEY, self.cache, http=flaky, sleep=lambda s: None)
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = self.module.fetch(client)
        self.assertEqual(code, 1)
        self.assertNotIn(KEY, err.getvalue())
        self.assertNotIn('Traceback', err.getvalue())
        state['n'] = 100
        self.assertEqual(self.run_fetch(Fake(self.module))[0], 0)

    def test_redirects_are_refused(self):
        fake = Fake(self.module, script={1: (302, {'location': 'http://evil.example/'}, b'')})
        with self.assertRaises(self.module.ApiError):
            fake.client(self.cache).get('meta')
        self.assertEqual(len(fake.calls), 1)
        handler = self.module.NoRedirect()
        with self.assertRaises(self.module.ApiError):
            handler.redirect_request(urllib.request.Request('https://foreverdb.net/x'), None, 301, 'Moved', {}, 'http://evil.example/')

    def test_request_spacing_includes_retries(self):
        clock = {'t': 0.0}
        stamps = []
        fake = Fake(self.module, script={2: (429, {'retry-after': '1'}, b'{}')})
        real = fake.http
        def timed(url, headers):
            stamps.append(clock['t'])
            return real(url, headers)
        def sleep(seconds):
            clock['t'] += seconds
        client = self.module.Client(KEY, self.cache, http=timed, sleep=sleep, clock=lambda: clock['t'])
        self.module.fetch(client)
        self.assertGreater(len(stamps), 5)
        gaps = [b - a for a, b in zip(stamps, stamps[1:])]
        self.assertTrue(all(g >= 2.0 - 1e-9 for g in gaps), gaps)

    def test_build_change_mid_fetch_raises(self):
        fake = Fake(self.module)
        real = fake.http
        def shifting(url, headers):
            if 'offset=100' in url:
                fake.build = '1.61.0.1'
            return real(url, headers)
        client = self.module.Client(KEY, self.cache, http=shifting, sleep=lambda s: None)
        code, err = None, io.StringIO()
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(err):
            code = self.module.fetch(client)
        self.assertEqual(code, 1)
        self.assertIn('build changed during fetch', err.getvalue())

    def test_lookup_after_402_uses_the_incomplete_newer_build(self):
        fake = Fake(self.module)
        self.run_fetch(fake)
        fake = Fake(self.module, build='1.61.0.1', script={4: (402, {}, b'{}')})
        self.assertEqual(self.run_fetch(fake)[0], 3)
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            self.module.main(['quest', '5'], {}, self.cache)
        self.assertIn('incomplete', err.getvalue())
        self.assertIn('"id": 5', out.getvalue())

    def test_lookup_after_402_on_first_fetch_still_works(self):
        fake = Fake(self.module, script={4: (402, {}, b'{}')})
        self.assertEqual(self.run_fetch(fake)[0], 3)
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            self.module.main(['quest', '5'], {}, self.cache)
        self.assertNotIn('no cache yet', err.getvalue())
        self.assertIn('"id": 5', out.getvalue())

    def test_next_link_without_offset_raises(self):
        with self.assertRaises(self.module.ApiError):
            self.module.next_offset({'next': '/api/v1/quests?limit=100'}, 0, 100)
        self.assertEqual(self.module.next_offset({'next': '/api/v1/quests?limit=100&offset=100'}, 0, 100), 100)
        self.assertIsNone(self.module.next_offset({'next': None}, 0, 100))

    def test_retry_after_accepts_http_dates(self):
        self.assertEqual(self.module.retry_delay('7', 0), 7)
        now = email.utils.parsedate_to_datetime('Sat, 05 Dec 2026 10:00:00 GMT').timestamp()
        self.assertEqual(self.module.retry_delay('Sat, 05 Dec 2026 10:00:30 GMT', now), 30)
        self.assertEqual(self.module.retry_delay('garbage', now), 5)

    def test_non_object_reply_and_corrupt_cache_raise_api_error(self):
        fake = Fake(self.module, script={1: (200, {}, b'[1, 2]')})
        with self.assertRaises(self.module.ApiError):
            fake.client(self.cache).get('meta')
        self.run_fetch(Fake(self.module))
        page = next((self.cache / '1.60.1.71139' / 'quests').glob('*.json'))
        page.write_text('{broken')
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            self.assertEqual(self.module.main(['quest', '5'], {}, self.cache), 1)
        self.assertIn(str(page), err.getvalue())
        self.assertEqual(self.run_fetch(Fake(self.module))[0], 1)

    def test_dry_run_counts_pages_without_fetching(self):
        fake = Fake(self.module)
        code, out, _ = self.run_fetch(fake, dry_run=True)
        self.assertEqual(code, 0)
        self.assertEqual(len(fake.calls), 1)
        self.assertIn('requests: 7', out)
        self.assertEqual(list(self.cache.rglob('*.json')), [])

    def test_dry_run_counts_only_missing_pages(self):
        fake = Fake(self.module)
        self.run_fetch(fake)
        code, out, _ = self.run_fetch(fake, dry_run=True)
        self.assertIn('requests: 1', out)

    def test_missing_key_exits_with_vault_hint(self):
        env = {k: v for k, v in os.environ.items() if k != 'FOREVERDB_API_KEY'}
        err = io.StringIO()
        with contextlib.redirect_stderr(err), self.assertRaises(SystemExit) as raised:
            self.module.main(['fetch'], env, self.cache)
        self.assertNotEqual(raised.exception.code, 0)
        self.assertIn('vault-env --pairs foreverdb-api-key FOREVERDB_API_KEY --', err.getvalue())

    def test_print_commands_read_the_cache(self):
        fake = Fake(self.module)
        self.run_fetch(fake)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.module.main(['quest', '5'], {}, self.cache)
            self.module.main(['vendor', '9'], {}, self.cache)
            self.module.main(['favor'], {}, self.cache)
        text = out.getvalue()
        self.assertIn('"id": 5', text)
        self.assertIn('"id": 9', text)
        self.assertIn('"tiers"', text)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.module.main(['vendors', '--faction', '72'], {}, self.cache)
        self.assertIn('"id": 3', out.getvalue())
        self.assertNotIn('"id": 2,', out.getvalue())

    def test_quest_status_prints_tab_separated_lines(self):
        fake = Fake(self.module)
        self.run_fetch(fake)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.module.main(['quest-status', '0', '2', '9999'], {}, self.cache)
        lines = [line.split('\t') for line in out.getvalue().splitlines()]
        self.assertEqual(len(lines), 3)
        first = FIXTURES['quests'][0]
        self.assertEqual(lines[0][:4], ['0', first['name'], first['side'], 'True'])
        self.assertEqual(lines[0][4:8], [first['starts']['type'], str(first['starts']['id']), first['starts']['name'], first['starts']['source']])
        self.assertEqual(lines[0][-1], first['ends']['source'])
        self.assertEqual(lines[1][0], '2')
        self.assertEqual(lines[2], ['9999', 'not cached'])

    def test_fixtures_hold_no_client_value(self):
        self.assertNotIn('"client"', json.dumps(FIXTURES))

    def test_wrong_build_page_is_not_cached(self):
        fake = Fake(self.module)
        real = fake.http
        def shifting(url, headers):
            if 'offset=100' in url:
                fake.build = '1.61.0.1'
            return real(url, headers)
        client = self.module.Client(KEY, self.cache, http=shifting, sleep=lambda s: None)
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(self.module.fetch(client), 1)
        names = sorted(p.name for p in (self.cache / '1.60.1.71139' / 'quests').glob('*.json'))
        self.assertEqual(names, ['0000000.json'])

    def test_non_dict_meta_is_handled(self):
        with self.assertRaises(self.module.ApiError):
            self.module.next_offset([], 0, 100)
        self.assertEqual(self.module.page_meta({'data': []}), {})
        with self.assertRaises(self.module.ApiError):
            self.module.page_meta({'meta': 'x'})
        real = Fake(self.module).http
        def bad(url, headers):
            status, h, body = real(url, headers)
            reply = json.loads(body)
            if 'quests?' in url:
                reply['meta'] = 'oops'
            return status, h, json.dumps(reply).encode()
        client = self.module.Client(KEY, self.cache, http=bad, sleep=lambda s: None)
        err = io.StringIO()
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(err):
            self.assertEqual(self.module.fetch(client), 1)
        self.assertIn('malformed page', err.getvalue())

    def test_retry_after_is_capped(self):
        for value in ('inf', '1e400', '100000'):
            with self.assertRaises(self.module.ApiError) as raised:
                self.module.retry_delay(value, 0)
            self.assertIn('rate limited, retry later', str(raised.exception))
        self.assertEqual(self.module.retry_delay('300', 0), 300)
        with self.assertRaises(self.module.ApiError):
            self.module.retry_delay('Sat, 05 Dec 2027 10:00:00 GMT', 0)
        fake = Fake(self.module, script={1: (429, {'retry-after': 'inf'}, b'{}')})
        with self.assertRaises(self.module.ApiError):
            fake.client(self.cache).get('meta')
        self.assertEqual(fake.sleeps, [])

    def run_ids(self, fake, ids, dry_run=False):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = self.module.fetch_quests(fake.client(self.cache), ids, dry_run)
        return code, out.getvalue(), err.getvalue()

    def test_fetch_quests_caches_details_and_skips_cached(self):
        fake = Fake(self.module)
        code, out, _ = self.run_ids(fake, [94316, 81730])
        self.assertEqual(code, 0)
        root = self.cache / '1.60.1.71139' / 'quests-detail'
        self.assertEqual(sorted(p.name for p in root.glob('*.json')), ['81730.json', '94316.json'])
        urls = [c[0] for c in fake.calls]
        self.assertTrue(urls[0].endswith('/meta'))
        self.assertTrue(urls[1].endswith('/quests/94316'))
        fake.calls.clear()
        self.run_ids(fake, [94316, 81730, 96027])
        self.assertEqual(asked(fake), ['meta', '96027'])

    def test_fetch_quests_dry_run_counts(self):
        fake = Fake(self.module)
        self.run_ids(fake, [1])
        fake.calls.clear()
        code, out, _ = self.run_ids(fake, [1, 2, 3], dry_run=True)
        self.assertIn('requests: 3', out)
        self.assertEqual(len(fake.calls), 1)
        self.assertFalse((self.cache / '1.60.1.71139' / 'quests-detail' / '2.json').exists())

    def test_detail_record_wins_over_list_record(self):
        fake = Fake(self.module)
        self.run_fetch(fake)
        self.run_ids(fake, [5, 99999])
        records = {r['id']: r for r in self.module.cached_records(self.cache, 'quests')}
        self.assertEqual(records[5]['name'], 'Detail 5')
        self.assertNotEqual(records[6]['name'], 'Detail 6')
        self.assertIn(99999, records)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.module.main(['quest-status', '5', '99999'], {}, self.cache)
        self.assertIn('Detail 5', out.getvalue())
        self.assertIn('Detail 99999', out.getvalue())

    def test_fetch_quests_works_without_a_list_fetch(self):
        fake = Fake(self.module)
        self.run_ids(fake, [7])
        state = json.loads((self.cache / 'current.json').read_text())
        self.assertEqual(state, {'build': '1.60.1.71139', 'complete': False})
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            self.module.main(['quest-status', '7'], {}, self.cache)
        self.assertIn('Detail 7', out.getvalue())
        self.assertIn('incomplete', err.getvalue())

    def test_fetch_quests_refuses_a_new_build_until_the_list_is_fetched(self):
        self.run_fetch(Fake(self.module))
        fake = Fake(self.module, build='1.61.0.1')
        code, out, err = self.run_ids(fake, [1])
        self.assertEqual(code, 1)
        self.assertIn('run fetch first for build 1.61.0.1', err)
        self.assertEqual(len(fake.calls), 1)
        self.assertFalse((self.cache / '1.61.0.1').exists())
        self.assertEqual(json.loads((self.cache / 'current.json').read_text())['build'], '1.60.1.71139')

    def test_fetch_quests_remembers_not_found_ids(self):
        fake = Fake(self.module)
        fake.missing = {2}
        self.run_ids(fake, [1, 2, 3])
        fake.calls.clear()
        code, out, _ = self.run_ids(fake, [1, 2, 3])
        self.assertEqual(len(fake.calls), 1)
        self.assertIn('not found: 2', out)
        code, out, _ = self.run_ids(fake, [1, 2, 3, 4], dry_run=True)
        self.assertIn('requests: 2', out)
        records = {r['id'] for r in self.module.cached_records(self.cache, 'quests')}
        self.assertEqual(records, {1, 3})

    def test_records_without_an_id_are_skipped(self):
        self.run_fetch(Fake(self.module))
        page = self.cache / '1.60.1.71139' / 'quests' / '0000000.json'
        data = json.loads(page.read_text())
        data['data'].append({'name': 'no id'})
        page.write_text(json.dumps(data))
        ids = [r['id'] for r in self.module.cached_records(self.cache, 'quests')]
        self.assertEqual(ids, sorted(ids))
        self.assertEqual(len(ids), 250)

    def test_402_on_the_meta_call_exits_3(self):
        fake = Fake(self.module, script={1: (402, {}, b'{}')})
        code, _, err = self.run_fetch(fake)
        self.assertEqual(code, 3)
        self.assertIn('quota', err.lower())
        fake = Fake(self.module, script={1: (402, {}, b'{}')})
        code, _, err = self.run_ids(fake, [1])
        self.assertEqual(code, 3)
        self.assertIn('quota', err.lower())

    def test_fetch_quests_404_is_reported_and_others_continue(self):
        fake = Fake(self.module)
        fake.missing = {2}
        code, out, err = self.run_ids(fake, [1, 2, 3])
        self.assertEqual(code, 0)
        self.assertIn('not found: 2', out)
        names = sorted(p.name for p in (self.cache / '1.60.1.71139' / 'quests-detail').glob('*.json'))
        self.assertEqual(names, ['1.json', '3.json', 'missing.json'])

    def test_fetch_quests_rejects_wrong_build_and_wrong_id(self):
        fake = Fake(self.module)
        real = fake.http
        def shifting(url, headers):
            if url.endswith('/quests/2'):
                fake.build = '1.61.0.1'
            return real(url, headers)
        client = self.module.Client(KEY, self.cache, http=shifting, sleep=lambda s: None)
        err = io.StringIO()
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(err):
            self.assertEqual(self.module.fetch_quests(client, [1, 2]), 1)
        self.assertIn('build changed during fetch', err.getvalue())
        self.assertFalse((self.cache / '1.60.1.71139' / 'quests-detail' / '2.json').exists())
        fake = Fake(self.module)
        real2 = fake.http
        def wrong_id(url, headers):
            status, h, body = real2(url, headers)
            if url.endswith('/quests/4'):
                reply = json.loads(body)
                reply['data']['id'] = 5
                body = json.dumps(reply).encode()
            return status, h, body
        client = self.module.Client(KEY, self.cache, http=wrong_id, sleep=lambda s: None)
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(self.module.fetch_quests(client, [4]), 1)
        self.assertFalse((self.cache / '1.60.1.71139' / 'quests-detail' / '4.json').exists())

    def test_fetch_quests_402_keeps_what_was_fetched(self):
        fake = Fake(self.module, script={3: (402, {}, b'{}')})
        code, _, err = self.run_ids(fake, [1, 2, 3])
        self.assertEqual(code, 3)
        self.assertIn('quota', err.lower())
        self.assertEqual(len(list((self.cache / '1.60.1.71139' / 'quests-detail').glob('*.json'))), 1)

    def test_server_error_retries_with_waits_then_succeeds(self):
        fake = Fake(self.module, script={1: (502, {}, b'{}'), 2: (503, {}, b'{}')})
        reply = fake.client(self.cache).get('meta')
        self.assertEqual(reply['meta']['build'], fake.build)
        self.assertEqual([w for w in fake.sleeps if w >= 5], [5, 15])
        self.assertEqual(len(fake.calls), 3)

    def test_four_server_errors_raise(self):
        fake = Fake(self.module, script={i: (502, {}, b'{}') for i in range(1, 5)})
        with self.assertRaises(self.module.ServerError):
            fake.client(self.cache).get('meta')
        self.assertEqual([w for w in fake.sleeps if w >= 5], [5, 15, 30])
        self.assertEqual(len(fake.calls), 4)

    def test_fetch_quests_continues_past_a_persistent_server_error(self):
        fake = Fake(self.module)
        real = fake.http
        def flaky(url, headers):
            if url.endswith('/quests/2'):
                fake.calls.append((url, dict(headers)))
                return 502, {}, b'{}'
            return real(url, headers)
        fake.http = flaky
        code, out, _ = self.run_ids(fake, [1, 2, 3])
        self.assertEqual(code, 1)
        self.assertIn('failed: 2', out)
        detail = self.cache / '1.60.1.71139' / 'quests-detail'
        self.assertEqual(sorted(p.name for p in detail.glob('*.json')), ['1.json', '3.json'])
        fake.http = real
        fake.calls.clear()
        code, out, _ = self.run_ids(fake, [1, 2, 3])
        self.assertEqual(code, 0)
        self.assertEqual(asked(fake), ['meta', '2'])

    def test_fetch_quests_needs_the_key(self):
        err = io.StringIO()
        with contextlib.redirect_stderr(err), self.assertRaises(SystemExit) as raised:
            self.module.main(['fetch-quests', '1'], {}, self.cache)
        self.assertEqual(raised.exception.code, 2)
        self.assertIn('vault-env --pairs foreverdb-api-key FOREVERDB_API_KEY --', err.getvalue())


    def run_items(self, fake, ids, dry_run=False):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = self.module.fetch_items(fake.client(self.cache), ids, dry_run)
        return code, out.getvalue(), err.getvalue()

    def test_fetch_items_caches_details_and_skips_cached(self):
        fake = Fake(self.module)
        fake.missing.add(9)
        code, out, _ = self.run_items(fake, [3, 4, 9])
        self.assertEqual(code, 0)
        root = self.cache / '1.60.1.71139' / 'items-detail'
        self.assertEqual(sorted(p.name for p in root.glob('*.json')), ['3.json', '4.json', 'missing.json'])
        self.assertIn('not found: 9', out)
        self.assertTrue(fake.calls[1][0].endswith('/items/3'))
        fake.calls.clear()
        self.run_items(fake, [3, 4, 9, 5])
        self.assertEqual(asked(fake), ['meta', '5'], 'cached and known missing ids are not asked again')
        self.assertFalse((self.cache / '1.60.1.71139' / 'quests-detail').exists(), 'items never land among quests')

    def test_fetch_items_dry_run_counts(self):
        fake = Fake(self.module)
        self.run_items(fake, [1])
        fake.calls.clear()
        code, out, _ = self.run_items(fake, [1, 2, 3], dry_run=True)
        self.assertEqual(code, 0)
        self.assertIn('requests: 3', out)
        self.assertEqual(len(fake.calls), 1)

    def test_item_bonding_reads_the_cache(self):
        fake = Fake(self.module)
        fake.missing.add(9)
        self.run_items(fake, [3, 4, 9])
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(self.module.main(['item-bonding', '3', '4', '9', '8'], {}, self.cache), 0)
        self.assertEqual(out.getvalue(), '3\tBinds when picked up\n4\tBinds when equipped\n9\tnot found\n8\tnot cached\n')

    def test_fetch_items_needs_the_key(self):
        err = io.StringIO()
        with contextlib.redirect_stderr(err), self.assertRaises(SystemExit) as stop:
            self.module.main(['fetch-items', '3'], {}, self.cache)
        self.assertEqual(stop.exception.code, 2)
        self.assertIn('FOREVERDB_API_KEY', err.getvalue())

    def test_a_damaged_item_file_is_skipped_and_fetched_again(self):
        fake = Fake(self.module)
        self.run_items(fake, [3, 4])
        root = self.cache / '1.60.1.71139' / 'items-detail'
        (root / '3.json').write_text('{"data": ')
        found, missing = self.module.item_bondings(root)
        self.assertEqual(found, {4: 'Binds when equipped'}, 'the damaged record reads as not cached')
        fake.calls.clear()
        self.run_items(fake, [3, 4])
        self.assertEqual(asked(fake), ['meta', '3'])
        self.assertEqual(self.module.item_bondings(root)[0][3], 'Binds when picked up')

if __name__ == '__main__':
    unittest.main()
