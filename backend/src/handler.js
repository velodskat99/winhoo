import { parseLatLon, roundTo, gridKey } from './geo.js';

const JSON_HEADERS = { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' };
const STALE_RETRY_SECONDS = 300;

function json(status, body) {
  return new Response(JSON.stringify(body), { status, headers: JSON_HEADERS });
}

const withExpiry = (wind, exp, stale) => ({ ...wind, exp, stale });

/**
 * deps: { providers, cache, now, appKey?, adminToken?, sink?, ttlSeconds, staleSeconds, gridStep, log }
 * Raw request coordinates are only used to pick a grid cell; providers, cache keys and logs never see them.
 */
export async function handleRequest(request, deps) {
  if (request.method !== 'GET') return json(405, { v: 1, error: 'method not allowed' });
  const url = new URL(request.url);
  switch (url.pathname) {
    case '/v1/wind':
      return windRoute(request, url, deps);
    case '/v1/health':
      return json(200, { ok: true, providers: deps.providers.filter((p) => p.isConfigured()).map((p) => p.name) });
    case '/v1/compare/export':
      return exportRoute(request, deps);
    default:
      return json(404, { v: 1, error: 'not found' });
  }
}

async function windRoute(request, url, deps) {
  if (deps.appKey && request.headers.get('X-App-Key') !== deps.appKey) {
    return json(401, { v: 1, error: 'invalid app key' });
  }
  const coords = parseLatLon(url.searchParams);
  if (coords.error) return json(400, { v: 1, error: coords.error });

  const step = deps.gridStep;
  const lat = roundTo(coords.lat, step);
  const lon = roundTo(coords.lon, step);
  const key = `wind:v1:${gridKey(lat, lon, step)}`;
  const now = deps.now();

  const cached = await deps.cache.get(key);
  if (cached && now - cached.storedAt < deps.ttlSeconds) {
    return json(200, withExpiry(cached.value, cached.storedAt + deps.ttlSeconds, false));
  }

  for (const provider of deps.providers) {
    if (!provider.isConfigured()) continue;
    try {
      const wind = await provider.getWind(lat, lon);
      await deps.cache.put(key, wind, deps.staleSeconds, now);
      return json(200, withExpiry(wind, now + deps.ttlSeconds, false));
    } catch (err) {
      deps.log.warn(`provider ${provider.name} failed: ${err.message}`);
    }
  }

  if (cached && now - cached.storedAt < deps.staleSeconds) {
    return json(200, withExpiry(cached.value, now + Math.min(deps.ttlSeconds, STALE_RETRY_SECONDS), true));
  }
  return json(503, { v: 1, error: 'no weather provider available' });
}

async function exportRoute(request, deps) {
  if (!deps.sink || !deps.adminToken) return json(404, { v: 1, error: 'comparison mode is not configured' });
  if (request.headers.get('Authorization') !== `Bearer ${deps.adminToken}`) {
    return json(401, { v: 1, error: 'unauthorized' });
  }
  const records = await deps.sink.list();
  return new Response(records.map((r) => `${JSON.stringify(r)}\n`).join(''), {
    status: 200,
    headers: { 'Content-Type': 'application/x-ndjson; charset=utf-8', 'Cache-Control': 'no-store' },
  });
}
