import { signES256JWT } from '../jwt.js';
import { makeWind } from '../normalize.js';
import { ProviderError, defaultFetch, epochNow } from './errors.js';

const TOKEN_LIFETIME_SECONDS = 1800;
const TOKEN_RENEW_MARGIN_SECONDS = 60;

/**
 * Apple WeatherKit REST API (the service behind Apple Weather).
 * Field names follow open-source models of the REST response: currentWeather.windSpeed and
 * windGust in km/h, windDirection in degrees (direction the wind comes from), asOf ISO time.
 * Verify against a real response once the Apple Developer account is set up.
 */
export function createWeatherKitProvider({
  teamId, serviceId, keyId, privateKeyPem, fetchFn = defaultFetch, now = epochNow, language = 'en',
}) {
  let token = null;
  let tokenExp = 0;

  async function bearerToken() {
    const issuedAt = now();
    if (token && issuedAt < tokenExp - TOKEN_RENEW_MARGIN_SECONDS) return token;
    const exp = issuedAt + TOKEN_LIFETIME_SECONDS;
    token = await signES256JWT({
      header: { alg: 'ES256', kid: keyId, id: `${teamId}.${serviceId}` },
      payload: { iss: teamId, iat: issuedAt, exp, sub: serviceId },
      privateKeyPem,
    });
    tokenExp = exp;
    return token;
  }

  return {
    name: 'weatherkit',
    isConfigured: () => Boolean(teamId && serviceId && keyId && privateKeyPem),
    async getWind(lat, lon) {
      const url = `https://weatherkit.apple.com/api/v1/weather/${language}/${lat}/${lon}?dataSets=currentWeather`;
      const res = await fetchFn(url, { headers: { Authorization: `Bearer ${await bearerToken()}` } });
      if (!res.ok) throw new ProviderError('weatherkit', `HTTP ${res.status}`, res.status);
      const body = await res.json();
      const current = body && body.currentWeather;
      if (!current || current.windSpeed === undefined) {
        throw new ProviderError('weatherkit', 'response has no currentWeather.windSpeed');
      }
      const asOf = Date.parse(current.asOf) / 1000;
      try {
        return makeWind({
          src: 'apple',
          t: Number.isFinite(asOf) ? asOf : now(),
          dir: current.windDirection,
          spd: current.windSpeed,
          gst: current.windGust,
          attr: 'Apple Weather',
        });
      } catch (err) {
        throw new ProviderError('weatherkit', err.message);
      }
    },
  };
}
