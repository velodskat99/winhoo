import { circularDiff } from './geo.js';

const DIRECTION_MIN_KMH = 7;
const RECORD_TTL_SECONDS = 60 * 24 * 3600;
const round1 = (n) => Math.round(n * 10) / 10 || 0;

/**
 * Comparison mode: at each CWA station, record the observation next to every provider's value
 * for the station's coordinates. Run on a cron (every 10 minutes) for ~2 weeks, then summarize.
 */
export async function runComparison({ stationIds, cwa, providers, sink, now, log = console }) {
  const stations = await cwa.getStations(stationIds);
  let count = 0;
  for (const station of stations) {
    if (station.lat === null || station.lon === null) continue;
    const preds = {};
    for (const provider of providers) {
      if (!provider.isConfigured()) continue;
      try {
        const wind = await provider.getWind(station.lat, station.lon);
        preds[provider.name] = { t: wind.t, spd: wind.spd, dir: wind.dir, gst: wind.gst };
      } catch (err) {
        preds[provider.name] = null;
        log.warn(`comparison: ${provider.name} failed at station ${station.id}: ${err.message}`);
      }
    }
    await sink.put({
      t: now(),
      station: { id: station.id, name: station.name },
      obs: { t: station.t, spd: station.spd, dir: station.dir, gst: station.gst },
      preds,
    });
    count += 1;
  }
  return count;
}

/** Per source: speed MAE and bias (km/h), and direction MAE (degrees, only when observed wind >= 7 km/h). */
export function summarize(records) {
  const totals = new Map();
  for (const record of records) {
    const obs = record.obs;
    if (!obs || obs.spd === null || obs.spd === undefined) continue;
    for (const [source, pred] of Object.entries(record.preds || {})) {
      if (!pred || pred.spd === null || pred.spd === undefined) continue;
      const t = totals.get(source) || { n: 0, absErr: 0, err: 0, dirN: 0, dirErr: 0 };
      const err = pred.spd - obs.spd;
      t.n += 1;
      t.absErr += Math.abs(err);
      t.err += err;
      if (obs.spd >= DIRECTION_MIN_KMH && obs.dir !== null && obs.dir !== undefined && pred.dir !== null && pred.dir !== undefined) {
        t.dirN += 1;
        t.dirErr += circularDiff(pred.dir, obs.dir);
      }
      totals.set(source, t);
    }
  }
  return [...totals.entries()]
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([source, t]) => ({
      source,
      n: t.n,
      speedMae: round1(t.absErr / t.n),
      speedBias: round1(t.err / t.n),
      dirMae: t.dirN ? round1(t.dirErr / t.dirN) : null,
      dirN: t.dirN,
    }));
}

/** Cloudflare KV-backed record store (free tier: 1,000 writes/day is plenty for a few stations). */
export function createKvSink(kv, { ttlSeconds = RECORD_TTL_SECONDS } = {}) {
  return {
    async put(record) {
      await kv.put(`cmp:${record.t}:${record.station.id}`, JSON.stringify(record), { expirationTtl: ttlSeconds });
    },
    async list() {
      const records = [];
      let cursor;
      do {
        const page = await kv.list({ prefix: 'cmp:', cursor });
        for (const { name } of page.keys) {
          const value = await kv.get(name);
          if (value) records.push(JSON.parse(value));
        }
        cursor = page.list_complete ? undefined : page.cursor;
      } while (cursor);
      return records;
    },
  };
}
