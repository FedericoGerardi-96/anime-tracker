import 'server-only';

export class ProviderRequestError extends Error {
  constructor(public provider: string, public status: number, public retryAfterMs = 0) {
    super(`${provider}: ${status === 429 ? 'límite de solicitudes' : `consulta fallida (${status})`}`);
    this.name = 'ProviderRequestError';
  }
}

type ReadInit = RequestInit & { next?: { revalidate: number } };

// On globalThis because pages and route handlers are bundled with separate module instances.
const shared = globalThis as typeof globalThis & { providerReadsInFlight?: Map<string, Promise<unknown>> };
const inFlight = (shared.providerReadsInFlight ??= new Map());

/**
 * Cacheable reads that overlap share one request: the cache only helps once the first one ends
 * (for example, pressing Enter while the suggestions for the same text are still loading).
 */
export function providerRead<T>(provider: string, operation: string, url: string | URL, init: ReadInit): Promise<T> {
  if (!init.next || (init.body && typeof init.body !== 'string') || new Headers(init.headers).has('authorization')) return readWithRetries<T>(provider, operation, url, init);
  const key = JSON.stringify([provider, init.method ?? 'GET', String(url), init.body ?? null]);
  const current = inFlight.get(key) as Promise<T> | undefined;
  if (current) return current;
  const request = readWithRetries<T>(provider, operation, url, init).finally(() => inFlight.delete(key));
  inFlight.set(key, request);
  return request;
}

// Only use for reads: replaying a mutation after a timeout can duplicate a change.
async function readWithRetries<T>(provider: string, operation: string, url: string | URL, init: ReadInit): Promise<T> {
  const requestId = crypto.randomUUID();
  let skipCache = false;
  for (let attempt = 1; attempt <= 3; attempt++) {
    const started = Date.now();
    let remaining: string | null = null;
    try {
      // Failed responses are not cached; only a malformed 200 needs to bypass the cache.
      const options: RequestInit = skipCache ? { ...init, next: undefined, cache: 'no-store' as const } : init;
      const response: Response = await fetch(url, { ...options, signal: AbortSignal.timeout(7000) });
      remaining = response.headers.get('x-ratelimit-remaining');
      const payload = await response.json().catch(() => null);
      const graphError = payload?.errors?.[0];
      const status = response.ok ? (graphError ? Number(graphError.status) || 400 : payload === null ? 502 : 0) : response.status;
      if (status) {
        skipCache = response.ok;
        const after = response.headers.get('retry-after');
        const reset = Number(response.headers.get('x-ratelimit-reset')) * 1000;
        const wait = after ? (/^\d+$/.test(after) ? Number(after) * 1000 : Date.parse(after) - Date.now()) : reset - Date.now();
        throw new ProviderRequestError(provider, status, status === 429 ? Math.max(1000, Number.isFinite(wait) && wait > 0 ? wait : 60000) : Math.max(0, Number.isFinite(wait) ? wait : 0));
      }
      if (attempt > 1) console.info('[provider-read]', { requestId, provider, operation, attempt, outcome: 'recovered' });
      return payload as T;
    } catch (cause) {
      const error = cause instanceof ProviderRequestError ? cause : new ProviderRequestError(provider, 0);
      const transient = error.status === 0 || error.status === 408 || error.status === 429 || error.status >= 500;
      const delay = Math.max(350 * 2 ** (attempt - 1) + Math.random() * 150, error.retryAfterMs);
      const retry = transient && attempt < 3 && delay <= 2000;
      console.warn('[provider-read]', { requestId, provider, operation, attempt, status: error.status, durationMs: Date.now() - started, remaining, retryAfterMs: error.retryAfterMs, retry, cause: cause instanceof Error ? cause.name : 'unknown' });
      if (!retry) throw error;
      await new Promise(resolve => setTimeout(resolve, delay));
    }
  }
  throw new ProviderRequestError(provider, 0);
}
