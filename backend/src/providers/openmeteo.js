import { makeWind } from '../normalize.js';
import { ProviderError, defaultFetch } from './errors.js';

/**
 * Open-Meteo forecast API, "current" block (15-minutely model data; interpolated from hourly in Asia).
 * Free API is non-commercial only; pass apiKey to use the commercial customer endpoint.
 * `model` selects one model (e.g. "ecmwf_ifs"); omitted or "best_match" uses Open-Meteo's default blend.
 */
export function createOpenMeteoProvider({ fetchFn = defaultFetch, model, apiKey } = {}) {
  const selectedModel = model && model !== 'best_match' ? model : null;
  return {
    name: selectedModel ? `openmeteo:${selectedModel}` : 'openmeteo',
    isConfigured: () => true,
    async getWind(lat, lon) {
      const url = new URL('/v1/forecast', apiKey ? 'https://customer-api.open-meteo.com' : 'https://api.open-meteo.com');
      url.searchParams.set('latitude', String(lat));
      url.searchParams.set('longitude', String(lon));
      url.searchParams.set('current', 'wind_speed_10m,wind_direction_10m,wind_gusts_10m');
      url.searchParams.set('wind_speed_unit', 'kmh');
      url.searchParams.set('timeformat', 'unixtime');
      if (selectedModel) url.searchParams.set('models', selectedModel);
      if (apiKey) url.searchParams.set('apikey', apiKey);

      const res = await fetchFn(url.toString());
      if (!res.ok) throw new ProviderError('openmeteo', `HTTP ${res.status}`, res.status);
      const body = await res.json();
      const current = body && body.current;
      if (!current) throw new ProviderError('openmeteo', 'response has no current block');
      try {
        return makeWind({
          src: 'openmeteo',
          t: current.time,
          dir: current.wind_direction_10m,
          spd: current.wind_speed_10m,
          gst: current.wind_gusts_10m,
          attr: 'Open-Meteo (CC BY 4.0)',
        });
      } catch (err) {
        throw new ProviderError('openmeteo', err.message);
      }
    },
  };
}
