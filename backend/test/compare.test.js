import { test } from 'node:test';
import assert from 'node:assert/strict';
import { summarize, runComparison, createKvSink } from '../src/compare.js';
import { makeWind } from '../src/normalize.js';
import { silentLog } from './helpers.js';

test('summarize computes speed MAE, bias and circular direction error per source', () => {
  const records = [
    { t: 1, station: { id: 'A' }, obs: { spd: 10, dir: 350 }, preds: { apple: { spd: 12, dir: 10 }, openmeteo: { spd: 7, dir: 340 } } },
    { t: 2, station: { id: 'A' }, obs: { spd: 20, dir: 90 }, preds: { apple: { spd: 18, dir: 80 }, openmeteo: { spd: 26, dir: 100 } } },
    { t: 3, station: { id: 'A' }, obs: { spd: 5, dir: 200 }, preds: { apple: { spd: 5, dir: 0 }, openmeteo: null } },
    { t: 4, station: { id: 'A' }, obs: { spd: null, dir: null }, preds: { apple: { spd: 30, dir: 0 } } },
  ];
  assert.deepEqual(summarize(records), [
    { source: 'apple', n: 3, speedMae: 1.3, speedBias: 0, dirMae: 15, dirN: 2 },
    { source: 'openmeteo', n: 2, speedMae: 4.5, speedBias: 1.5, dirMae: 10, dirN: 2 },
  ]);
});

test('runComparison stores one record per station and tolerates a failing provider', async () => {
  const stations = [
    { id: 'S1', name: 'one', lat: 24.8, lon: 120.98, t: 1764648000, dir: 40, spd: 18.7, gst: 30 },
    { id: 'S2', name: 'two', lat: 24.7, lon: 121.1, t: 1764648000, dir: 60, spd: 10, gst: null },
    { id: 'S3', name: 'no-coords', lat: null, lon: null, t: 1764648000, dir: 60, spd: 10, gst: null },
  ];
  const cwa = { async getStations(ids) { assert.deepEqual(ids, ['S1', 'S2', 'S3']); return stations; } };
  const apple = { name: 'weatherkit', isConfigured: () => true, getWind: async () => makeWind({ src: 'apple', t: 1764648000, dir: 45, spd: 20, gst: 31, attr: 'Apple Weather' }) };
  const om = {
    name: 'openmeteo',
    isConfigured: () => true,
    getWind: async (lat) => {
      if (lat === 24.7) throw new Error('down');
      return makeWind({ src: 'openmeteo', t: 1764647100, dir: 30, spd: 15, gst: 25, attr: 'x' });
    },
  };
  const stored = [];
  const sink = { async put(record) { stored.push(record); } };
  const count = await runComparison({ stationIds: ['S1', 'S2', 'S3'], cwa, providers: [apple, om], sink, now: () => 1764648300, log: silentLog });
  assert.equal(count, 2);
  assert.deepEqual(stored[0], {
    t: 1764648300,
    station: { id: 'S1', name: 'one' },
    obs: { t: 1764648000, spd: 18.7, dir: 40, gst: 30 },
    preds: {
      weatherkit: { t: 1764648000, spd: 20, dir: 45, gst: 31 },
      openmeteo: { t: 1764647100, spd: 15, dir: 30, gst: 25 },
    },
  });
  assert.equal(stored[1].preds.openmeteo, null);
});

test('KV sink writes records under the cmp: prefix and lists them back', async () => {
  const store = new Map();
  const kv = {
    async put(key, value, opts) { store.set(key, { value, opts }); },
    async get(key) { return store.has(key) ? store.get(key).value : null; },
    async list({ prefix }) {
      return { keys: [...store.keys()].filter((k) => k.startsWith(prefix)).map((name) => ({ name })), list_complete: true };
    },
  };
  const sink = createKvSink(kv);
  await sink.put({ t: 10, station: { id: 'S1' }, obs: {}, preds: {} });
  assert.deepEqual([...store.keys()], ['cmp:10:S1']);
  assert.equal(store.get('cmp:10:S1').opts.expirationTtl, 60 * 24 * 3600);
  assert.deepEqual(await sink.list(), [{ t: 10, station: { id: 'S1' }, obs: {}, preds: {} }]);
});
