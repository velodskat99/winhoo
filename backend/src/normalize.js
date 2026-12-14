import { normDeg } from './geo.js';

export class InvalidWindData extends Error {
  constructor(message) {
    super(message);
    this.name = 'InvalidWindData';
  }
}

function toNumberOrNull(value) {
  if (value === null || value === undefined || value === '') return null;
  const n = Number(value);
  return Number.isFinite(n) ? n : null;
}

const round1 = (n) => Math.round(n * 10) / 10;

/**
 * Build a v1 wind record. Speeds are km/h, direction is degrees the wind comes FROM,
 * times are UTC epoch seconds. `exp` and `stale` are set by the handler.
 */
export function makeWind({ src, t, dir, spd, gst, attr }) {
  const speed = toNumberOrNull(spd);
  if (speed === null || speed < 0) {
    throw new InvalidWindData(`invalid wind speed from ${src}: ${spd}`);
  }
  const direction = toNumberOrNull(dir);
  const gust = toNumberOrNull(gst);
  return {
    v: 1,
    src,
    t: Math.round(Number(t)),
    dir: direction === null ? null : Math.round(normDeg(direction)) % 360,
    spd: round1(speed),
    gst: gust === null || gust < 0 ? null : round1(gust),
    exp: null,
    attr,
    stale: false,
  };
}
