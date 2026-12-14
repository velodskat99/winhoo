# Wind Streaks Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Garmin Edge data field that shows wind relative to the rider's direction of travel over an Apple-Weather-style streak background, fed by a small backend that can switch weather providers without an app update.

**Architecture:** The device computes heading and draws; a background service polls our backend every 5 min. The backend (Cloudflare Worker, plain ES modules, no dependencies) normalizes WeatherKit / Open-Meteo into one v1 JSON contract, caches by 0.02° grid cell, falls back across providers, and can log a provider-vs-CWA-station comparison on a cron.

**Tech Stack:** Monkey C (Connect IQ SDK 8.x, minApiLevel 3.2.0); JavaScript ES modules on Cloudflare Workers; tests with `node --test` (Node ≥ 20, no npm installs).

**Spec:** `docs/design.md`

> **Update 2026-12-02:** the user chose Open-Meteo only, called directly from the device (`datafield/source/OpenMeteo.mc`). Tasks 1–4 (backend) are built and tested (40/40) but parked; the "Device→backend contract" constraint below is superseded by the payload from `OpenMeteo.toPayload` (`ok, src, t, dir, spd, gst, attr`). Task 7 now only needs a sideload and a ride test.

## Global Constraints

- Device→backend contract v1: `GET /v1/wind?lat=<2dp>&lon=<2dp>` → `{"v":1,"src","t","dir","spd","gst","exp","attr","stale"}`; `dir` = degrees wind comes FROM, `spd`/`gst` = km/h, `t`/`exp` = UTC epoch seconds.
- Device rounds coordinates to 0.01° before sending; backend never logs raw coordinates or IPs.
- Backend cache grid 0.02°, TTL `CACHE_TTL_SECONDS` default 600; stale fallback window 7200 s.
- Provider order from env `PROVIDER_ORDER` (default `weatherkit,openmeteo`); providers missing config are skipped.
- WeatherKit JWT: ES256, header `{alg,kid,id:"TEAM.SERVICE"}`, claims `{iss,iat,exp,sub}`, lifetime 1800 s, reused until 60 s before expiry.
- Device: heading EMA α = 0.3, freeze below 1.39 m/s; classification threshold 0.38 × speed; calm below 1 km/h; stale display after 30 min, ignore after 90 min.
- Streaks: max 90; length `8 + 1.1·kmh` px; step `6 + kmh` px per `onUpdate`; three-segment fade, no alpha.
- Layout: FULL if height ≥ 300, HALF if height ≥ 150, otherwise SMALL.

## Review Focus

1. Rider stops at a light → heading must hold its last value, not spin (device `HeadingFilter` test `freezesBelowMinSpeed`).
2. Phone disconnected for an hour → field shows age and greys out; never shows old data as fresh (`WindState` test `marksStaleAfter30Min`).
3. Wind or heading near 0°/360° → relative angle wraps correctly (`relativeAngleWraps`, backend `circularDiff` tests).
4. Apple token or service failure → Open-Meteo answers; all down → stale cache flagged, else clean 503 JSON (`handler` tests).
5. Missing gust/direction or calm wind in provider JSON → no crash; `gst:null`, kind "calm" (`normalize`, `weatherkit`, `openmeteo` tests).

---

### Task 1: Backend core utilities

**Files:** Create `backend/src/geo.js`, `backend/src/normalize.js`, `backend/src/cache.js`; Test `backend/test/core.test.js`

**Interfaces — Produces:**
- `roundTo(value: number, step: number): number`; `gridKey(lat, lon, step=0.02): string` → `"24.80,120.96"`
- `parseLatLon(searchParams): {lat, lon} | {error}`
- `circularDiff(a: number, b: number): number` (0–180)
- `distanceKm(lat1, lon1, lat2, lon2): number`
- `makeWind({src, t, dir, spd, gst, exp, attr}): WindRecord` — validates, rounds `spd`/`gst` to 0.1, `dir` to integer 0–359, nulls for missing; throws `InvalidWindData` if `spd` missing/NaN
- `class MemoryCache { get(key) → {value, storedAt}|null; put(key, value, ttlSeconds) }` (constructor takes `now()`)

- [ ] Tests: rounding and grid keys (incl. negative coords), lat/lon validation (missing, NaN, out of range), circularDiff(350,10)=20, makeWind with missing gust → `gst:null`, missing speed throws, cache expiry honours injected clock.
- [ ] Implement; `cd backend && npm test` passes.

### Task 2: Provider adapters

**Files:** Create `backend/src/jwt.js`, `backend/src/providers/weatherkit.js`, `backend/src/providers/openmeteo.js`, `backend/src/providers/cwa.js`; Test `backend/test/providers.test.js`

**Interfaces — Consumes:** `makeWind`, `distanceKm`. **Produces:**
- `signES256JWT({header, payload, privateKeyPem}): Promise<string>`
- `createWeatherKitProvider({teamId, serviceId, keyId, privateKeyPem, fetchFn, now}) → {name:"weatherkit", isConfigured(), getWind(lat, lon): Promise<WindRecord>}`
- `createOpenMeteoProvider({fetchFn, model?, apiKey?}) → same shape, name "openmeteo"` (customer host + `apikey` when key set; `models` param when model set and not `best_match`)
- `parseCwaStations(json): Array<{id, name, lat, lon, t, dir, spd, gst}>` (m/s → km/h, sentinel ≤ −90 → null, WGS84 coordinates)
- `createCwaClient({apiKey, fetchFn, dataset="O-A0003-001"}) → {getStations(ids: string[])}`

- [ ] Tests: JWT verifies with the generated public key and has the exact header/claims; token reused until near expiry; WeatherKit URL `https://weatherkit.apple.com/api/v1/weather/en/{lat}/{lon}?dataSets=currentWeather` with `Authorization: Bearer`; fixture normalization (km/h kept, `asOf`→epoch, `metadata.expireTime`→`exp`); non-200 throws `ProviderError`. Open-Meteo URL params and fixture (`timeformat=unixtime`); CWA fixture parsing incl. −99 sentinels.
- [ ] Implement; tests pass.

### Task 3: `/v1/wind` handler and Worker entry

**Files:** Create `backend/src/handler.js`, `backend/src/worker.js`, `backend/wrangler.toml`; Test `backend/test/handler.test.js`

**Interfaces — Consumes:** Tasks 1–2. **Produces:** `handleRequest(request, deps): Promise<Response>` where `deps = {providers, cache, now, appKey?, ttlSeconds, staleSeconds}`; `buildDeps(env, ctx)` in `worker.js`; routes `/v1/wind`, `/v1/health`, `/v1/compare/export`.

- [ ] Tests: 400 on bad coords; 401 when `appKey` set and header wrong; first provider success → cached, second request served from cache without fetch; first provider throws → second used; all throw with stale cache → `stale:true` 200; all throw, no cache → 503 JSON; response never echoes raw coordinates beyond grid.
- [ ] Implement; tests pass.

### Task 4: Comparison mode

**Files:** Create `backend/src/compare.js`, `backend/scripts/compare-report.js`; Test `backend/test/compare.test.js`

**Interfaces — Produces:** `runComparison({stations, cwa, providers, sink, now})`; `summarize(records): Array<{source, n, speedMae, speedBias, dirMae, dirN}>` (direction only when observed speed ≥ 7 km/h); KV sink `put(record)` / `list()`.

- [ ] Tests: summarize on hand-made records (exact MAE/bias, circular direction error across 0°); runComparison records each provider and tolerates one provider failing.
- [ ] Implement; tests pass; `npm run compare-report -- file.jsonl` prints a table.

### Task 5: Data field skeleton and background service

**Files:** Create `datafield/manifest.xml`, `datafield/monkey.jungle`, `datafield/resources/**`, `datafield/source/WindFieldApp.mc`, `datafield/source/WindService.mc`

- [ ] Manifest: type `datafield`, minApiLevel 3.2.0, permissions Background/Communications/Positioning, languages eng/zht, Edge products (verify IDs in SDK Manager).
- [ ] App registers a 5-min temporal event; `onBackgroundData` stores the payload under `"wind"`; service reads `"loc"` and properties, calls the backend, exits with a compact dictionary.
- [ ] Compile (needs SDK + JDK): `monkeyc -f monkey.jungle -d edge1040 -o bin/WindStreaks.prg -y developer_key`.

### Task 6: Data field view

**Files:** Create `datafield/source/WindMath.mc`, `HeadingFilter.mc`, `WindState.mc`, `StreakField.mc`, `WindFieldView.mc`, `datafield/source/tests/WindTests.mc`

- [ ] `(:test)` cases mirroring Review Focus 1–3 and 5; run `monkeyc ... --unit-test` then `monkeydo bin/WindStreaks.prg edge1040 /t`.
- [ ] Simulator check on edge1040 / edge1050 in full, half and small field layouts with simulated GPS movement.

### Task 7: Deploy and on-device check (needs user accounts)

- [ ] `wrangler deploy`, secrets, KV namespace; set `backendUrl` in properties; sideload the `.prg`; ride test.
