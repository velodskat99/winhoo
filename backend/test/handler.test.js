import { test } from 'node:test';
import assert from 'node:assert/strict';
import { handleRequest } from '../src/handler.js';
import { buildDeps } from '../src/worker.js';
import { MemoryCache } from '../src/cache.js';
import { makeWind } from '../src/normalize.js';
import { silentLog } from './helpers.js';

function provider(name, impl) {
  const p = {
    name,
    calls: [],
    isConfigured: () => true,
    async getWind(lat, lon) {
      p.calls.push([lat, lon]);
      return impl();
    },
  };
  return p;
}

const okWind = (src) => () => makeWind({
  src, t: 1764648000, dir: 250, spd: 15, gst: 24, attr: src === 'apple' ? 'Apple Weather' : 'Open-Meteo (CC BY 4.0)',
});
const boom = () => {
  throw new Error('provider down');
};

function setup({ providers = [], appKey, adminToken, sink } = {}) {
  const clock = { now: 1764648300 };
  const deps = {
    providers,
    cache: new MemoryCache(() => clock.now),
    now: () => clock.now,
    appKey,
    adminToken,
    sink,
    ttlSeconds: 600,
    staleSeconds: 7200,
    gridStep: 0.02,
    log: silentLog,
  };
  return { deps, clock };
}

const req = (path, init = {}) => new Request(`https://wind.example.dev${path}`, init);

test('returns 400 JSON for invalid coordinates', async () => {
  const { deps } = setup({ providers: [provider('weatherkit', okWind('apple'))] });
  const res = await handleRequest(req('/v1/wind?lat=abc&lon=1'), deps);
  assert.equal(res.status, 400);
  assert.ok((await res.json()).error);
});

test('returns 401 unless the X-App-Key header matches the configured key', async () => {
  const { deps } = setup({ providers: [provider('weatherkit', okWind('apple'))], appKey: 'secret' });
  const path = '/v1/wind?lat=24.8&lon=120.98';
  assert.equal((await handleRequest(req(path), deps)).status, 401);
  assert.equal((await handleRequest(req(path, { headers: { 'X-App-Key': 'wrong' } }), deps)).status, 401);
  assert.equal((await handleRequest(req(path, { headers: { 'X-App-Key': 'secret' } }), deps)).status, 200);
});

test('queries the provider at the grid-cell centre and sets exp from the cache TTL', async () => {
  const apple = provider('weatherkit', okWind('apple'));
  const { deps } = setup({ providers: [apple] });
  const res = await handleRequest(req('/v1/wind?lat=24.8049&lon=120.9711'), deps);
  assert.equal(res.status, 200);
  assert.deepEqual(apple.calls, [[24.8, 120.98]]);
  assert.deepEqual(await res.json(), {
    v: 1, src: 'apple', t: 1764648000, dir: 250, spd: 15, gst: 24, exp: 1764648900, attr: 'Apple Weather', stale: false,
  });
});

test('serves requests in the same cell from cache until the TTL passes', async () => {
  const apple = provider('weatherkit', okWind('apple'));
  const { deps, clock } = setup({ providers: [apple] });
  await handleRequest(req('/v1/wind?lat=24.8049&lon=120.9711'), deps);
  clock.now += 300;
  const cached = await handleRequest(req('/v1/wind?lat=24.799&lon=120.985'), deps);
  assert.equal(apple.calls.length, 1);
  assert.equal((await cached.json()).exp, 1764648900);
  clock.now += 301;
  await handleRequest(req('/v1/wind?lat=24.799&lon=120.985'), deps);
  assert.equal(apple.calls.length, 2);
});

test('cached responses keep the same exp even when the provider call takes time', async () => {
  const { deps, clock } = setup();
  deps.providers = [provider('weatherkit', () => {
    clock.now += 2;
    return okWind('apple')();
  })];
  const first = await (await handleRequest(req('/v1/wind?lat=24.8&lon=120.98'), deps)).json();
  const second = await (await handleRequest(req('/v1/wind?lat=24.8&lon=120.98'), deps)).json();
  assert.equal(second.exp, first.exp);
});

test('falls back to the next provider when the first one fails', async () => {
  const { deps } = setup({ providers: [provider('weatherkit', boom), provider('openmeteo', okWind('openmeteo'))] });
  const res = await handleRequest(req('/v1/wind?lat=24.8&lon=120.98'), deps);
  assert.equal(res.status, 200);
  assert.equal((await res.json()).src, 'openmeteo');
});

test('skips providers that are not configured', async () => {
  const apple = provider('weatherkit', okWind('apple'));
  apple.isConfigured = () => false;
  const { deps } = setup({ providers: [apple, provider('openmeteo', okWind('openmeteo'))] });
  const res = await handleRequest(req('/v1/wind?lat=24.8&lon=120.98'), deps);
  assert.equal((await res.json()).src, 'openmeteo');
  assert.equal(apple.calls.length, 0);
});

test('returns cached data flagged stale when every provider fails', async () => {
  let failing = false;
  const apple = provider('weatherkit', () => (failing ? boom() : okWind('apple')()));
  const { deps, clock } = setup({ providers: [apple] });
  await handleRequest(req('/v1/wind?lat=24.8&lon=120.98'), deps);
  failing = true;
  clock.now += 1800;
  const res = await handleRequest(req('/v1/wind?lat=24.8&lon=120.98'), deps);
  assert.equal(res.status, 200);
  const body = await res.json();
  assert.equal(body.stale, true);
  assert.equal(body.src, 'apple');
});

test('returns 503 JSON when every provider fails and nothing usable is cached', async () => {
  const { deps } = setup({ providers: [provider('weatherkit', boom), provider('openmeteo', boom)] });
  const res = await handleRequest(req('/v1/wind?lat=24.8&lon=120.98'), deps);
  assert.equal(res.status, 503);
  assert.ok((await res.json()).error);
});

test('health lists configured providers only', async () => {
  const off = provider('weatherkit', okWind('apple'));
  off.isConfigured = () => false;
  const { deps } = setup({ providers: [off, provider('openmeteo', okWind('openmeteo'))] });
  const res = await handleRequest(req('/v1/health'), deps);
  assert.deepEqual(await res.json(), { ok: true, providers: ['openmeteo'] });
});

test('unknown routes return 404 and non-GET methods return 405', async () => {
  const { deps } = setup();
  assert.equal((await handleRequest(req('/nope'), deps)).status, 404);
  assert.equal((await handleRequest(req('/v1/wind?lat=1&lon=1', { method: 'POST' }), deps)).status, 405);
});

test('compare export requires the admin token and returns JSON lines', async () => {
  const sink = { async list() { return [{ a: 1 }, { b: 2 }]; } };
  const { deps } = setup({ adminToken: 'adm', sink });
  assert.equal((await handleRequest(req('/v1/compare/export'), deps)).status, 401);
  const res = await handleRequest(req('/v1/compare/export', { headers: { Authorization: 'Bearer adm' } }), deps);
  assert.equal(res.status, 200);
  assert.equal(await res.text(), '{"a":1}\n{"b":2}\n');
});

test('buildDeps orders providers from PROVIDER_ORDER and ignores unknown names', () => {
  const deps = buildDeps({ PROVIDER_ORDER: 'openmeteo, weatherkit, nope', OPENMETEO_MODEL: 'ecmwf_ifs' }, {});
  assert.deepEqual(deps.providers.map((p) => p.name), ['openmeteo:ecmwf_ifs', 'weatherkit']);
  assert.equal(deps.providers[1].isConfigured(), false);
  assert.equal(deps.ttlSeconds, 600);
  assert.equal(deps.comparison, null);
});
