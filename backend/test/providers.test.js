import { test } from 'node:test';
import assert from 'node:assert/strict';
import { makeKeyPair, b64urlToBytes, decodeJwtPart, fakeFetch } from './helpers.js';
import { signES256JWT } from '../src/jwt.js';
import { createWeatherKitProvider } from '../src/providers/weatherkit.js';
import { createOpenMeteoProvider } from '../src/providers/openmeteo.js';
import { parseCwaStations, createCwaClient } from '../src/providers/cwa.js';
import { ProviderError } from '../src/providers/errors.js';

const WK_FIXTURE = {
  currentWeather: {
    name: 'CurrentWeather',
    metadata: {
      attributionURL: 'https://developer.apple.com/weatherkit/data-source-attribution/',
      expireTime: '2026-12-02T04:10:00Z',
      latitude: 24.8,
      longitude: 120.98,
      readTime: '2026-12-02T04:05:00Z',
      units: 'm',
      version: 1,
    },
    asOf: '2026-12-02T04:05:00Z',
    temperature: 21.3,
    windDirection: 252,
    windGust: 31.4,
    windSpeed: 18.7,
  },
};

async function wkConfig(overrides = {}) {
  const { privateKeyPem, publicKey } = await makeKeyPair();
  return {
    publicKey,
    config: {
      teamId: 'TEAMID1234',
      serviceId: 'com.example.wind',
      keyId: 'KEYID12345',
      privateKeyPem,
      now: () => 1764648000,
      ...overrides,
    },
  };
}

test('signES256JWT produces a token that verifies with the public key', async () => {
  const { privateKeyPem, publicKey } = await makeKeyPair();
  const header = { alg: 'ES256', kid: 'KEYID12345', id: 'TEAMID1234.com.example.wind' };
  const payload = { iss: 'TEAMID1234', iat: 1000, exp: 2800, sub: 'com.example.wind' };
  const token = await signES256JWT({ header, payload, privateKeyPem });
  const [h, p, s] = token.split('.');
  assert.deepEqual(decodeJwtPart(h), header);
  assert.deepEqual(decodeJwtPart(p), payload);
  const ok = await crypto.subtle.verify(
    { name: 'ECDSA', hash: 'SHA-256' }, publicKey, b64urlToBytes(s), new TextEncoder().encode(`${h}.${p}`),
  );
  assert.equal(ok, true);
});

test('WeatherKit provider calls the currentWeather endpoint with a bearer token', async () => {
  const { config } = await wkConfig();
  const fetchFn = fakeFetch(() => ({ body: WK_FIXTURE }));
  const provider = createWeatherKitProvider({ ...config, fetchFn });
  await provider.getWind(24.8, 120.98);
  const { url, init } = fetchFn.calls[0];
  assert.equal(url, 'https://weatherkit.apple.com/api/v1/weather/en/24.8/120.98?dataSets=currentWeather');
  const auth = init.headers.Authorization;
  assert.match(auth, /^Bearer [\w-]+\.[\w-]+\.[\w-]+$/);
  const [h, p] = auth.slice('Bearer '.length).split('.');
  assert.deepEqual(decodeJwtPart(h), { alg: 'ES256', kid: 'KEYID12345', id: 'TEAMID1234.com.example.wind' });
  assert.deepEqual(decodeJwtPart(p), { iss: 'TEAMID1234', iat: 1764648000, exp: 1764649800, sub: 'com.example.wind' });
});

test('WeatherKit provider normalizes currentWeather into the v1 record', async () => {
  const { config } = await wkConfig();
  const provider = createWeatherKitProvider({ ...config, fetchFn: fakeFetch(() => ({ body: WK_FIXTURE })) });
  const wind = await provider.getWind(24.8, 120.98);
  assert.deepEqual(wind, {
    v: 1, src: 'apple', t: Date.parse('2026-12-02T04:05:00Z') / 1000, dir: 252, spd: 18.7, gst: 31.4,
    exp: null, attr: 'Apple Weather', stale: false,
  });
});

test('WeatherKit provider reuses its token until 60 s before expiry', async () => {
  let now = 1764648000;
  const { config } = await wkConfig({ now: () => now });
  const fetchFn = fakeFetch(() => ({ body: WK_FIXTURE }));
  const provider = createWeatherKitProvider({ ...config, fetchFn });
  await provider.getWind(24.8, 120.98);
  now += 1700;
  await provider.getWind(24.8, 120.98);
  now += 100;
  await provider.getWind(24.8, 120.98);
  const tokens = fetchFn.calls.map((c) => c.init.headers.Authorization);
  assert.equal(tokens[0], tokens[1]);
  assert.notEqual(tokens[1], tokens[2]);
});

test('WeatherKit provider raises ProviderError on HTTP errors and missing data', async () => {
  const { config } = await wkConfig();
  const failing = createWeatherKitProvider({ ...config, fetchFn: fakeFetch(() => ({ status: 401, body: { reason: 'NOT_ENABLED' } })) });
  await assert.rejects(failing.getWind(24.8, 120.98), ProviderError);
  const empty = createWeatherKitProvider({ ...config, fetchFn: fakeFetch(() => ({ body: {} })) });
  await assert.rejects(empty.getWind(24.8, 120.98), ProviderError);
});

test('WeatherKit provider reports isConfigured=false without credentials', () => {
  const provider = createWeatherKitProvider({ teamId: 'T', serviceId: 'S', keyId: '', privateKeyPem: '', fetchFn: fakeFetch(() => ({})) });
  assert.equal(provider.isConfigured(), false);
});

const OM_FIXTURE = {
  latitude: 24.8,
  longitude: 120.98,
  current_units: { time: 'unixtime', wind_speed_10m: 'km/h' },
  current: { time: 1764648000, interval: 900, wind_speed_10m: 12.3, wind_direction_10m: 245, wind_gusts_10m: 25.6 },
};

test('Open-Meteo provider builds the free-API URL by default', async () => {
  const fetchFn = fakeFetch(() => ({ body: OM_FIXTURE }));
  await createOpenMeteoProvider({ fetchFn }).getWind(24.8, 120.98);
  const url = new URL(fetchFn.calls[0].url);
  assert.equal(url.origin + url.pathname, 'https://api.open-meteo.com/v1/forecast');
  assert.equal(url.searchParams.get('latitude'), '24.8');
  assert.equal(url.searchParams.get('longitude'), '120.98');
  assert.equal(url.searchParams.get('current'), 'wind_speed_10m,wind_direction_10m,wind_gusts_10m');
  assert.equal(url.searchParams.get('wind_speed_unit'), 'kmh');
  assert.equal(url.searchParams.get('timeformat'), 'unixtime');
  assert.equal(url.searchParams.has('models'), false);
  assert.equal(url.searchParams.has('apikey'), false);
});

test('Open-Meteo provider uses the customer host, API key and model when configured', async () => {
  const fetchFn = fakeFetch(() => ({ body: OM_FIXTURE }));
  const provider = createOpenMeteoProvider({ fetchFn, apiKey: 'k123', model: 'ecmwf_ifs' });
  assert.equal(provider.name, 'openmeteo:ecmwf_ifs');
  await provider.getWind(24.8, 120.98);
  const url = new URL(fetchFn.calls[0].url);
  assert.equal(url.host, 'customer-api.open-meteo.com');
  assert.equal(url.searchParams.get('apikey'), 'k123');
  assert.equal(url.searchParams.get('models'), 'ecmwf_ifs');
  const bestMatch = createOpenMeteoProvider({ fetchFn, model: 'best_match' });
  assert.equal(bestMatch.name, 'openmeteo');
});

test('Open-Meteo provider normalizes the current block', async () => {
  const wind = await createOpenMeteoProvider({ fetchFn: fakeFetch(() => ({ body: OM_FIXTURE })) }).getWind(24.8, 120.98);
  assert.deepEqual(wind, {
    v: 1, src: 'openmeteo', t: 1764648000, dir: 245, spd: 12.3, gst: 25.6, exp: null, attr: 'Open-Meteo (CC BY 4.0)', stale: false,
  });
});

test('Open-Meteo provider raises ProviderError on HTTP errors', async () => {
  const provider = createOpenMeteoProvider({ fetchFn: fakeFetch(() => ({ status: 429, body: { reason: 'limit' } })) });
  await assert.rejects(provider.getWind(24.8, 120.98), ProviderError);
});

const CWA_FIXTURE = {
  success: 'true',
  records: {
    Station: [
      {
        StationName: '測站甲',
        StationId: '467571',
        ObsTime: { DateTime: '2026-12-02T12:00:00+08:00' },
        GeoInfo: {
          Coordinates: [
            { CoordinateName: 'TWD67', StationLatitude: 24.83, StationLongitude: 121.0 },
            { CoordinateName: 'WGS84', StationLatitude: 24.828, StationLongitude: 121.014 },
          ],
        },
        WeatherElement: { WindDirection: 40, WindSpeed: 5.2, GustInfo: { PeakGustSpeed: 9.1 } },
      },
      {
        StationName: '測站乙',
        StationId: 'C0D660',
        ObsTime: { DateTime: '2026-12-02T12:00:00+08:00' },
        GeoInfo: { Coordinates: [{ CoordinateName: 'WGS84', StationLatitude: '24.75', StationLongitude: '121.1' }] },
        WeatherElement: { WindDirection: -99, WindSpeed: '-99', GustInfo: { PeakGustSpeed: -99 } },
      },
    ],
  },
};

test('parseCwaStations converts m/s to km/h, prefers WGS84 and maps -99 to null', () => {
  assert.deepEqual(parseCwaStations(CWA_FIXTURE), [
    { id: '467571', name: '測站甲', lat: 24.828, lon: 121.014, t: Date.parse('2026-12-02T04:00:00Z') / 1000, dir: 40, spd: 18.7, gst: 32.8 },
    { id: 'C0D660', name: '測站乙', lat: 24.75, lon: 121.1, t: Date.parse('2026-12-02T04:00:00Z') / 1000, dir: null, spd: null, gst: null },
  ]);
});

test('CWA client requests the dataset with the key and station filter', async () => {
  const fetchFn = fakeFetch(() => ({ body: CWA_FIXTURE }));
  const stations = await createCwaClient({ apiKey: 'CWA-KEY', fetchFn }).getStations(['467571', 'C0D660']);
  const url = new URL(fetchFn.calls[0].url);
  assert.equal(url.origin + url.pathname, 'https://opendata.cwa.gov.tw/api/v1/rest/datastore/O-A0003-001');
  assert.equal(url.searchParams.get('Authorization'), 'CWA-KEY');
  assert.equal(url.searchParams.get('StationId'), '467571,C0D660');
  assert.equal(url.searchParams.get('format'), 'JSON');
  assert.equal(stations.length, 2);
});
