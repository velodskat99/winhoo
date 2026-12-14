/**
 * All caches share one async interface:
 *   get(key) -> { value, storedAt } | null
 *   put(key, value, retainSeconds, storedAt = now())
 * Freshness (TTL vs stale window) is decided by the caller from `storedAt`.
 */

export class MemoryCache {
  constructor(now) {
    this.now = now;
    this.entries = new Map();
  }

  async get(key) {
    const entry = this.entries.get(key);
    if (!entry) return null;
    if (this.now() > entry.expiresAt) {
      this.entries.delete(key);
      return null;
    }
    return { value: entry.value, storedAt: entry.storedAt };
  }

  async put(key, value, retainSeconds, storedAt = this.now()) {
    this.entries.set(key, { value, storedAt, expiresAt: storedAt + retainSeconds });
  }

  async putEntry(key, entry, retainSeconds) {
    this.entries.set(key, { value: entry.value, storedAt: entry.storedAt, expiresAt: entry.storedAt + retainSeconds });
  }
}

/** Cloudflare Workers Cache API (per data centre). No-op on hosts where the Cache API is unavailable. */
export class EdgeCache {
  constructor(cacheStorage, now, retainSecondsForRefill = 7200) {
    this.cache = cacheStorage;
    this.now = now;
    this.retainSecondsForRefill = retainSecondsForRefill;
  }

  keyUrl(key) {
    return `https://cache.wind-streaks.invalid/${encodeURIComponent(key)}`;
  }

  async get(key) {
    const res = await this.cache.match(this.keyUrl(key));
    if (!res) return null;
    const body = await res.json();
    return { value: body.value, storedAt: body.storedAt };
  }

  async put(key, value, retainSeconds, storedAt = this.now()) {
    await this.putEntry(key, { value, storedAt }, retainSeconds);
  }

  async putEntry(key, entry, retainSeconds) {
    const res = new Response(JSON.stringify(entry), {
      headers: { 'Content-Type': 'application/json', 'Cache-Control': `max-age=${retainSeconds}` },
    });
    await this.cache.put(this.keyUrl(key), res);
  }
}

/** Reads fastest-first; on a lower-tier hit, refills the faster tiers with the original storedAt. */
export class TieredCache {
  constructor(tiers, refillRetainSeconds = 7200) {
    this.tiers = tiers;
    this.refillRetainSeconds = refillRetainSeconds;
  }

  async get(key) {
    for (let i = 0; i < this.tiers.length; i++) {
      const hit = await this.tiers[i].get(key);
      if (hit) {
        for (let j = 0; j < i; j++) {
          await this.tiers[j].putEntry(key, hit, this.refillRetainSeconds);
        }
        return hit;
      }
    }
    return null;
  }

  async put(key, value, retainSeconds, storedAt) {
    for (const tier of this.tiers) {
      await tier.put(key, value, retainSeconds, storedAt);
    }
  }
}
