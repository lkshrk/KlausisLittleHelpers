import http.client
import json
import math
import time
from email.utils import parsedate_to_datetime
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import HTTPRedirectHandler, Request, build_opener

BASE = 'https://foreverdb.net/api/v1/'
AGENT = 'klh-foreverdb/1'
INTERVAL = 2.0
RETRIES = 5
MAX_WAIT = 300
SERVER_ERRORS = (500, 502, 503, 504)
SERVER_WAITS = (5, 15, 30)


class ApiError(Exception):
    pass


class QuotaExhausted(ApiError):
    pass


class NotFound(ApiError):
    pass


class ServerError(ApiError):
    pass


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise ApiError('redirect refused')


def real_http(url, headers):
    try:
        with build_opener(NoRedirect).open(Request(url, headers=headers), timeout=30) as response:
            return response.status, {k.lower(): v for k, v in response.headers.items()}, response.read()
    except HTTPError as error:
        return error.code, {k.lower(): v for k, v in error.headers.items()}, error.read()


def retry_delay(value, now):
    too_long = ApiError('rate limited, retry later')
    try:
        delay = max(1, math.ceil(float(value)))
    except OverflowError:
        raise too_long
    except (TypeError, ValueError):
        try:
            delay = max(1, math.ceil(parsedate_to_datetime(value).timestamp() - now))
        except OverflowError:
            raise too_long
        except (TypeError, ValueError, IndexError):
            return 5
    if delay > MAX_WAIT:
        raise too_long
    return delay


class Client:
    def __init__(self, key, cache, http=real_http, sleep=time.sleep, interval=INTERVAL, clock=time.monotonic, now=time.time):
        self.key, self.cache, self.http, self.sleep, self.interval = key, Path(cache), http, sleep, interval
        self.clock, self.now = clock, now
        self.last = None

    def scrub(self, text):
        return str(text).replace(self.key, '***')

    def get(self, path, params=None):
        url = BASE + path + ('?' + urlencode(params) if params else '')
        headers = {'X-API-Key': self.key, 'User-Agent': AGENT, 'Accept': 'application/json'}
        limited = server = 0
        while limited < RETRIES:
            if self.last is not None:
                wait = self.interval - (self.clock() - self.last)
                if wait > 0:
                    self.sleep(wait)
            self.last = self.clock()
            try:
                status, response, body = self.http(url, headers)
            except ApiError:
                raise
            except (OSError, http.client.HTTPException) as error:
                raise ApiError(self.scrub('network error on %s: %s %s' % (path, type(error).__name__, error))[:200])
            if 300 <= status < 400:
                raise ApiError('redirect refused')
            if status == 429:
                self.sleep(retry_delay(response.get('retry-after'), self.now()))
                limited += 1
                continue
            if status == 404:
                raise NotFound('not found: ' + path)
            if status == 402:
                raise QuotaExhausted('daily quota used up')
            if status in SERVER_ERRORS and server < len(SERVER_WAITS):
                self.sleep(SERVER_WAITS[server])
                server += 1
                continue
            if status != 200:
                code = ''
                try:
                    code = json.loads(body)['error']['code']
                except (ValueError, KeyError, TypeError):
                    pass
                message = self.scrub('HTTP %d on %s %s' % (status, path, code)).strip()[:200]
                raise (ServerError if status in SERVER_ERRORS else ApiError)(message)
            try:
                reply = json.loads(body)
            except ValueError:
                raise ApiError('invalid JSON on ' + path)
            if not isinstance(reply, dict):
                raise ApiError('unexpected reply on ' + path)
            return reply
        raise ApiError('still rate limited on ' + path)
