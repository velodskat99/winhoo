export class ProviderError extends Error {
  constructor(provider, message, status = null) {
    super(`${provider}: ${message}`);
    this.name = 'ProviderError';
    this.provider = provider;
    this.status = status;
  }
}

export const defaultFetch = (...args) => fetch(...args);
export const epochNow = () => Math.floor(Date.now() / 1000);
