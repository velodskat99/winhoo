import { handleRequest } from './handler.js';
import { MemoryCache, EdgeCache, TieredCache } from './cache.js';
import { createWeatherKitProvider } from './providers/weatherkit.js';
import { createOpenMeteoProvider } from './providers/openmeteo.js';
import { createCwaClient } from './providers/cwa.js';
import { runComparison, createKvSink } from './compare.js';
import { epochNow } from './providers/errors.js';

// Per-isolate state: survives across requests while Cloudflare keeps the isolate warm.
const memoryCache = new MemoryCache(epochNow);
const providerCache = new Map();

const csv = (value, fallback) => String(value ?? fallback).split(',').map((s) => s.trim()).filter(Boolean);
const positiveInt = (value, fallback) => {
  const n = Number.parseInt(value, 10);
  return Number.isFinite(n) && n > 0 ? n : fallback;
};

function memoized(key, factory) {
  if (!providerCache.has(key)) providerCache.set(key, factory());
  return providerCache.get(key);
}

function weatherKit(env) {
  const config = {
    teamId: env.WEATHERKIT_TEAM_ID,
    serviceId: env.WEATHERKIT_SERVICE_ID,
    keyId: env.WEATHERKIT_KEY_ID,
    privateKeyPem: env.WEATHERKIT_PRIVATE_KEY,
  };
  // The provider keeps its signed token between requests, so reuse one instance per configuration.
  return memoized(`weatherkit|${config.teamId}|${config.serviceId}|${config.keyId}|${config.privateKeyPem}`, () => createWeatherKitProvider(config));
}

function openMeteo(env, model) {
  return memoized(`openmeteo|${model}|${env.OPENMETEO_API_KEY || ''}`, () => createOpenMeteoProvider({ model, apiKey: env.OPENMETEO_API_KEY }));
}

export function buildDeps(env) {
  const factories = {
    weatherkit: () => weatherKit(env),
    openmeteo: () => openMeteo(env, env.OPENMETEO_MODEL),
  };
  const providers = csv(env.PROVIDER_ORDER, 'weatherkit,openmeteo').filter((name) => factories[name]).map((name) => factories[name]());

  const edge = globalThis.caches && globalThis.caches.default;
  const cache = edge ? new TieredCache([memoryCache, new EdgeCache(edge, epochNow)]) : memoryCache;

  const sink = env.COMPARE_KV ? createKvSink(env.COMPARE_KV) : null;
  const stationIds = csv(env.COMPARE_STATIONS, '');
  const comparison = stationIds.length && env.CWA_API_KEY && sink
    ? {
      stationIds,
      sink,
      now: epochNow,
      log: console,
      cwa: createCwaClient({ apiKey: env.CWA_API_KEY, dataset: env.CWA_DATASET || 'O-A0003-001' }),
      providers: [weatherKit(env), ...csv(env.COMPARE_OPENMETEO_MODELS, 'best_match').map((m) => openMeteo(env, m))],
    }
    : null;

  return {
    providers,
    cache,
    now: epochNow,
    appKey: env.APP_KEY || null,
    adminToken: env.ADMIN_TOKEN || null,
    sink,
    comparison,
    ttlSeconds: positiveInt(env.CACHE_TTL_SECONDS, 600),
    staleSeconds: positiveInt(env.STALE_SECONDS, 7200),
    gridStep: 0.02,
    log: console,
  };
}

export default {
  async fetch(request, env) {
    return handleRequest(request, buildDeps(env));
  },
  async scheduled(event, env, ctx) {
    const deps = buildDeps(env);
    if (deps.comparison) ctx.waitUntil(runComparison(deps.comparison));
  },
};
