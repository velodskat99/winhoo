import { ProviderError, defaultFetch } from './errors.js';

const CWA_BASE = 'https://opendata.cwa.gov.tw/api/v1/rest/datastore/';

function finite(value) {
  if (value === null || value === undefined || value === '') return null;
  const n = Number(value);
  return Number.isFinite(n) ? n : null;
}

/** CWA marks missing observations with negative sentinels such as -99 / -990. */
function observed(value) {
  const n = finite(value);
  return n === null || n <= -90 ? null : n;
}

const round1 = (n) => Math.round(n * 10) / 10;

/**
 * Parse a CWA observation dataset response (O-A0003-001 10-minute synoptic stations or
 * O-A0001-001 hourly automatic stations, 2024 JSON format). Wind speeds are converted
 * from m/s to km/h. Field names should be checked against a real response.
 */
export function parseCwaStations(json) {
  const stations = (json && json.records && json.records.Station) || [];
  return stations.map((station) => {
    const coords = (station.GeoInfo && station.GeoInfo.Coordinates) || [];
    const wgs84 = coords.find((c) => c.CoordinateName === 'WGS84') || coords[0] || {};
    const element = station.WeatherElement || {};
    const speed = observed(element.WindSpeed);
    const gust = observed(element.GustInfo && element.GustInfo.PeakGustSpeed);
    const direction = observed(element.WindDirection);
    return {
      id: String(station.StationId),
      name: station.StationName,
      lat: finite(wgs84.StationLatitude),
      lon: finite(wgs84.StationLongitude),
      t: Math.round(Date.parse(station.ObsTime && station.ObsTime.DateTime) / 1000),
      dir: direction === null || direction > 360 ? null : Math.round(direction) % 360,
      spd: speed === null ? null : round1(speed * 3.6),
      gst: gust === null ? null : round1(gust * 3.6),
    };
  });
}

export function createCwaClient({ apiKey, fetchFn = defaultFetch, dataset = 'O-A0003-001' }) {
  return {
    isConfigured: () => Boolean(apiKey),
    async getStations(ids) {
      const url = new URL(dataset, CWA_BASE);
      url.searchParams.set('Authorization', apiKey);
      url.searchParams.set('format', 'JSON');
      if (ids && ids.length) url.searchParams.set('StationId', ids.join(','));
      const res = await fetchFn(url.toString());
      if (!res.ok) throw new ProviderError('cwa', `HTTP ${res.status}`, res.status);
      return parseCwaStations(await res.json());
    },
  };
}
