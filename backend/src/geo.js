const EARTH_RADIUS_KM = 6371.0088;

function decimalsFor(step) {
  return Math.max(0, Math.ceil(-Math.log10(step) - 1e-9));
}

export function roundTo(value, step) {
  const decimals = decimalsFor(step);
  return Number((Math.round(value / step) * step).toFixed(decimals));
}

export function gridKey(lat, lon, step = 0.02) {
  const decimals = decimalsFor(step);
  return `${roundTo(lat, step).toFixed(decimals)},${roundTo(lon, step).toFixed(decimals)}`;
}

function parseCoord(raw, limit) {
  if (raw === null || raw.trim() === '') return null;
  const value = Number(raw);
  if (!Number.isFinite(value) || Math.abs(value) > limit) return null;
  return value;
}

export function parseLatLon(searchParams) {
  const lat = parseCoord(searchParams.get('lat'), 90);
  const lon = parseCoord(searchParams.get('lon'), 180);
  if (lat === null || lon === null) {
    return { error: 'lat and lon are required: lat in [-90, 90], lon in [-180, 180]' };
  }
  return { lat, lon };
}

export function normDeg(deg) {
  return ((deg % 360) + 360) % 360;
}

export function circularDiff(a, b) {
  const d = Math.abs(normDeg(a) - normDeg(b));
  return d > 180 ? 360 - d : d;
}

export function distanceKm(lat1, lon1, lat2, lon2) {
  const toRad = (d) => (d * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a = Math.sin(dLat / 2) ** 2 + Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
  return 2 * EARTH_RADIUS_KM * Math.asin(Math.min(1, Math.sqrt(a)));
}
