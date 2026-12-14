import { test } from 'node:test';
import assert from 'node:assert/strict';
import { roundTo, gridKey, parseLatLon, circularDiff, distanceKm } from '../src/geo.js';
import { makeWind, InvalidWindData } from '../src/normalize.js';
import { MemoryCache, TieredCache } from '../src/cache.js';

test('roundTo snaps to the nearest grid step without float noise', () => {
  assert.equal(roundTo(24.8049, 0.01), 24.8);
  assert.equal(roundTo(120.9711, 0.02), 120.98);
  assert.equal(roundTo(-33.8688, 0.02), -33.86);
});

test('gridKey formats the rounded cell with two decimals', () => {
  assert.equal(gridKey(24.8049, 120.9711), '24.80,120.98');
  assert.equal(gridKey(-33.8688, -70.6693), '-33.86,-70.66');
});

test('parseLatLon accepts valid coordinates', () => {
  assert.deepEqual(parseLatLon(new URLSearchParams('lat=24.8&lon=120.97')), { lat: 24.8, lon: 120.97 });
});

test('parseLatLon rejects missing, non-numeric and out-of-range values', () => {
  for (const qs of ['', 'lat=24.8', 'lat=abc&lon=1', 'lat=91&lon=0', 'lat=0&lon=181', 'lat=&lon=']) {
    const result = parseLatLon(new URLSearchParams(qs));
    assert.ok(result.error, `expected an error for "${qs}"`);
  }
});

test('circularDiff measures the short way around the compass', () => {
  assert.equal(circularDiff(350, 10), 20);
  assert.equal(circularDiff(10, 350), 20);
  assert.equal(circularDiff(0, 180), 180);
  assert.equal(circularDiff(725, 0), 5);
});

test('distanceKm uses great-circle distance', () => {
  assert.equal(distanceKm(24.8, 120.97, 24.8, 120.97), 0);
  const hsinchuToTaipei = distanceKm(24.8138, 120.9675, 25.033, 121.5654);
  assert.ok(hsinchuToTaipei > 64 && hsinchuToTaipei < 66, `got ${hsinchuToTaipei}`);
});

test('makeWind rounds speed, gust and direction into the v1 contract', () => {
  const w = makeWind({ src: 'apple', t: 1764652800, dir: 250.4, spd: 15.234, gst: 24.06, attr: 'Apple Weather' });
  assert.deepEqual(w, {
    v: 1, src: 'apple', t: 1764652800, dir: 250, spd: 15.2, gst: 24.1, exp: null, attr: 'Apple Weather', stale: false,
  });
});

test('makeWind keeps missing gust and direction as null', () => {
  const w = makeWind({ src: 'openmeteo', t: 1, spd: 0, attr: 'x' });
  assert.equal(w.gst, null);
  assert.equal(w.dir, null);
  assert.equal(w.spd, 0);
});

test('makeWind wraps directions into 0-359', () => {
  assert.equal(makeWind({ src: 's', t: 1, spd: 3, dir: 360, attr: 'x' }).dir, 0);
  assert.equal(makeWind({ src: 's', t: 1, spd: 3, dir: -10, attr: 'x' }).dir, 350);
});

test('makeWind throws InvalidWindData when speed is missing or negative', () => {
  assert.throws(() => makeWind({ src: 's', t: 1, attr: 'x' }), InvalidWindData);
  assert.throws(() => makeWind({ src: 's', t: 1, spd: Number.NaN, attr: 'x' }), InvalidWindData);
  assert.throws(() => makeWind({ src: 's', t: 1, spd: -1, attr: 'x' }), InvalidWindData);
});

test('MemoryCache keeps entries for the retention period only', async () => {
  let now = 1000;
  const cache = new MemoryCache(() => now);
  await cache.put('k', { a: 1 }, 600);
  assert.deepEqual(await cache.get('k'), { value: { a: 1 }, storedAt: 1000 });
  now = 1599;
  assert.ok(await cache.get('k'));
  now = 1601;
  assert.equal(await cache.get('k'), null);
});

test('TieredCache reads through to the slower tier and refills the faster one', async () => {
  let now = 1000;
  const fast = new MemoryCache(() => now);
  const slow = new MemoryCache(() => now);
  await slow.put('k', { a: 2 }, 600);
  const tiered = new TieredCache([fast, slow]);
  assert.deepEqual(await tiered.get('k'), { value: { a: 2 }, storedAt: 1000 });
  assert.deepEqual(await fast.get('k'), { value: { a: 2 }, storedAt: 1000 });
  await tiered.put('n', { b: 3 }, 600);
  assert.ok(await fast.get('n'));
  assert.ok(await slow.get('n'));
});
