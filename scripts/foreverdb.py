#!/usr/bin/env python3
import argparse
import importlib.util
import json
import math
import os
import re
import sys
import tempfile
from pathlib import Path
from urllib.parse import parse_qs, urlparse


def load_sibling(name):
    spec = importlib.util.spec_from_file_location(name, Path(__file__).resolve().with_name(name + '.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


client_module = load_sibling('foreverdb_client')
BASE, Client, NoRedirect, retry_delay = client_module.BASE, client_module.Client, client_module.NoRedirect, client_module.retry_delay
ApiError, QuotaExhausted, NotFound, ServerError = client_module.ApiError, client_module.QuotaExhausted, client_module.NotFound, client_module.ServerError
PAGE = 100
HINT = 'FOREVERDB_API_KEY is not set; run: ~/.config/env/bin/vault-env --pairs foreverdb-api-key FOREVERDB_API_KEY -- python3 -I scripts/foreverdb.py ...'
RESOURCES = (('quests', {}), ('vendors', {'full': '1'}))
FAVOR = 'merchants-favor'


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile('w', encoding='utf-8', dir=path.parent, delete=False, suffix='.tmp') as out:
        json.dump(value, out, sort_keys=True)
    os.replace(out.name, path)


def read_json(path):
    try:
        value = json.loads(path.read_text(encoding='utf-8'))
    except (OSError, ValueError):
        raise ApiError('corrupt cache file: %s' % path)
    if not isinstance(value, dict):
        raise ApiError('corrupt cache file: %s' % path)
    return value


def build_of(reply):
    build = (reply.get('meta') or {}).get('build') or (reply.get('data') or {}).get('build')
    if build is None or not re.fullmatch(r'[A-Za-z0-9._-]+', str(build)):
        raise ApiError('no usable build in /meta')
    return str(build)


def counts_of(reply):
    data = reply.get('data') or {}
    try:
        return {name: int(data[name]) for name, _ in RESOURCES}
    except (KeyError, TypeError, ValueError):
        raise ApiError('no usable counts in /meta')


def page_meta(page):
    meta = page.get('meta')
    if meta is None:
        return {}
    if not isinstance(meta, dict):
        raise ApiError('malformed page')
    return meta


def next_offset(meta, offset, rows):
    if not isinstance(meta, dict):
        raise ApiError('malformed page')
    if 'next' in meta:
        value = meta['next']
        if isinstance(value, str):
            query = parse_qs(urlparse(value).query)
            if 'offset' not in query:
                raise ApiError('unusable next link in list reply')
            value = query['offset'][0]
        try:
            return int(value) if value not in (None, False) else None
        except (TypeError, ValueError):
            raise ApiError('unusable next link in list reply')
    if 'total' in meta:
        return offset + rows if offset + rows < int(meta['total']) else None
    return offset + rows if rows >= PAGE else None


def page_file(root, name, offset):
    return root / name / ('%07d.json' % offset)


def get_meta(client):
    try:
        return client.get('meta'), 0
    except QuotaExhausted:
        print('daily quota used up; rerun tomorrow', file=sys.stderr)
        return None, 3
    except ApiError as error:
        print('fetch stopped: ' + str(error), file=sys.stderr)
        return None, 1


def fetch(client, dry_run=False):
    reply, code = get_meta(client)
    if reply is None:
        return code
    root = client.cache / build_of(reply)
    counts = counts_of(reply)
    if dry_run:
        planned = 1 + (not page_file(root, FAVOR, 0).exists())
        for name, _ in RESOURCES:
            planned += sum(not page_file(root, name, i * PAGE).exists() for i in range(math.ceil(counts[name] / PAGE)))
        print('build %s; requests: %d' % (root.name, planned))
        return 0
    fetched = 0
    write_json(client.cache / 'current.json', {'build': root.name, 'complete': False})
    try:
        for name, extra in RESOURCES:
            offset = 0
            while offset is not None:
                path = page_file(root, name, offset)
                fresh = not path.exists()
                page = client.get(name, dict(extra, limit=PAGE, offset=offset)) if fresh else read_json(path)
                meta = page_meta(page)
                if meta.get('build', root.name) != root.name:
                    raise ApiError('build changed during fetch, rerun')
                if fresh:
                    write_json(path, page)
                    fetched += 1
                rows = len(page.get('data') or [])
                following = next_offset(meta, offset, rows)
                if following is not None and following <= offset:
                    raise ApiError('pagination did not advance on ' + name)
                offset = following
        if not page_file(root, FAVOR, 0).exists():
            write_json(page_file(root, FAVOR, 0), client.get(FAVOR))
            fetched += 1
    except QuotaExhausted:
        print('daily quota used up after %d requests; cached pages are kept, rerun tomorrow' % fetched, file=sys.stderr)
        return 3
    except ApiError as error:
        print('fetch stopped: ' + str(error), file=sys.stderr)
        return 1
    write_json(client.cache / 'current.json', {'build': root.name, 'complete': True})
    print('build %s; fetched %d pages' % (root.name, fetched))
    return 0


def fetch_quests(client, ids, dry_run=False):
    reply, code = get_meta(client)
    if reply is None:
        return code
    try:
        root = client.cache / build_of(reply)
    except ApiError as error:
        print('fetch stopped: ' + str(error), file=sys.stderr)
        return 1
    try:
        current = str(read_json(client.cache / 'current.json')['build'])
    except (ApiError, KeyError):
        current = None
    if current is not None and current != root.name:
        print('run fetch first for build %s (the cache holds build %s)' % (root.name, current), file=sys.stderr)
        return 1
    detail = root / 'quests-detail'
    marker = detail / 'missing.json'
    try:
        known_missing = set(read_json(marker).get('missing', [])) if marker.exists() else set()
    except (ApiError, TypeError):
        known_missing = set()
    wanted = list(dict.fromkeys(ids))
    todo = [i for i in wanted if i not in known_missing and not (detail / ('%d.json' % i)).exists()]
    if dry_run:
        print('build %s; requests: %d' % (root.name, 1 + len(todo)))
        return 0
    if current is None:
        write_json(client.cache / 'current.json', {'build': root.name, 'complete': False})
    fetched = 0
    failed = []
    try:
        for quest_id in todo:
            try:
                page = client.get('quests/%d' % quest_id)
            except NotFound:
                known_missing.add(quest_id)
                write_json(marker, {'missing': sorted(known_missing)})
                continue
            except ServerError:
                failed.append(quest_id)
                continue
            if page_meta(page).get('build', root.name) != root.name:
                raise ApiError('build changed during fetch, rerun')
            if not isinstance(page.get('data'), dict) or page['data'].get('id') != quest_id:
                raise ApiError('unexpected record for quest %d' % quest_id)
            write_json(detail / ('%d.json' % quest_id), page)
            fetched += 1
    except QuotaExhausted:
        print('daily quota used up after %d requests; cached records are kept, rerun tomorrow' % fetched, file=sys.stderr)
        return 3
    except ApiError as error:
        print('fetch stopped: ' + str(error), file=sys.stderr)
        return 1
    absent = [i for i in wanted if i in known_missing]
    if absent:
        print('not found: ' + ' '.join(map(str, absent)))
    print('build %s; fetched %d quest records' % (root.name, fetched))
    if failed:
        print('failed: ' + ' '.join(map(str, failed)))
        return 1
    return 0


def cached_build(cache):
    try:
        state = read_json(cache / 'current.json')
        build = str(state['build'])
        complete = state.get('complete') is True
    except (ApiError, KeyError):
        dirs = [d for d in cache.glob('*') if d.is_dir()] if cache.is_dir() else []
        if not dirs:
            raise ApiError('no cache yet; run fetch first')
        build, complete = max(dirs, key=lambda d: max([f.stat().st_mtime for f in d.rglob('*.json')] or [0])).name, False
    return build, complete


def cached_records(cache, name):
    cache = Path(cache)
    build, complete = cached_build(cache)
    if not complete:
        print('note: build %s is incomplete (fetch did not finish)' % build, file=sys.stderr)
    records = {}
    for path in sorted((cache / build / name).glob('*.json')):
        data = read_json(path).get('data') or []
        for record in data if isinstance(data, list) else [data]:
            if name == 'quests' and (not isinstance(record, dict) or 'id' not in record):
                continue
            records[(record['id'] if name == 'quests' else len(records))] = record
    if name == 'quests':
        for path in sorted((cache / build / 'quests-detail').glob('*.json')):
            record = read_json(path).get('data')
            if isinstance(record, dict) and 'id' in record:
                records[record['id']] = record
        yield from (records[k] for k in sorted(records))
    else:
        yield from records.values()


def quest_status(cache, ids):
    found = {r.get('id'): r for r in cached_records(cache, 'quests') if r.get('id') in ids}
    for quest_id in ids:
        record = found.get(quest_id)
        if record is None:
            print('%d\tnot cached' % quest_id)
            continue
        starts, ends = record.get('starts') or {}, record.get('ends') or {}
        fields = [quest_id, record.get('name'), record.get('side'), record.get('knownInForever'), starts.get('type'), starts.get('id'),
                  starts.get('name'), starts.get('source'), starts.get('players'), ends.get('source')]
        print('\t'.join('' if f is None else str(f) for f in fields))


def show(records):
    for record in records:
        print(json.dumps(record, indent=2, sort_keys=True))


def main(argv=None, env=None, cache=None):
    env = os.environ if env is None else env
    if cache is None:
        cache = Path(env.get('XDG_CACHE_HOME') or Path.home() / '.cache') / 'klh' / 'foreverdb'
    ap = argparse.ArgumentParser(description='Cached ForeverDB.net fetch and lookup.')
    sub = ap.add_subparsers(dest='command', required=True)
    fetch_parser = sub.add_parser('fetch', help='fetch what the cache lacks for the current build')
    fetch_parser.add_argument('--dry-run', action='store_true', help='print the planned request count only')
    for name in ('quest', 'vendor'):
        sub.add_parser(name, help='print one cached record').add_argument('id', type=int)
    sub.add_parser('vendors', help='print cached vendors').add_argument('--faction', type=int)
    detail_parser = sub.add_parser('fetch-quests', help='fetch single quest records the list leaves out')
    detail_parser.add_argument('ids', type=int, nargs='+')
    detail_parser.add_argument('--dry-run', action='store_true', help='print the planned request count only')
    sub.add_parser('quest-status', help='print one tab-separated status line per cached quest').add_argument('ids', type=int, nargs='+')
    sub.add_parser('favor', help="print cached Merchant's Favor")
    args = ap.parse_args(argv)
    try:
        if args.command in ('fetch', 'fetch-quests'):
            key = env.get('FOREVERDB_API_KEY')
            if not key:
                print(HINT, file=sys.stderr)
                sys.exit(2)
            if args.command == 'fetch-quests':
                return fetch_quests(Client(key, cache), args.ids, args.dry_run)
            return fetch(Client(key, cache), args.dry_run)
        if args.command == 'quest-status':
            quest_status(cache, args.ids)
            return 0
        name = {'quest': 'quests', 'vendor': 'vendors', 'vendors': 'vendors', 'favor': 'merchants-favor'}[args.command]
        records = cached_records(cache, name)
        if args.command in ('quest', 'vendor'):
            records = (r for r in records if r.get('id') == args.id)
        elif args.command == 'vendors' and args.faction is not None:
            records = (r for r in records if (r.get('reputationFaction') or {}).get('id') == args.faction)
        show(records)
        return 0
    except ApiError as error:
        print(str(error), file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
