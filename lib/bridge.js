// Bridge client for hermes-glass-bridge (tailnet HTTPS).
// No secrets are bundled: the bridge URL and a device token arrive via QR pairing (pages/pair).
// Every call has a timeout and returns a normalised { ok, data, error } so pages never hang.

const K_URL = 'hg.bridge';
const K_TOKEN = 'hg.token';
const K_CACHE = 'hg.cache.';
const DEFAULT_TIMEOUT_MS = 12000;

export function pairing() {
  const url = localStorage.getItem(K_URL);
  const token = localStorage.getItem(K_TOKEN);
  return { url, token, paired: Boolean(url && token) };
}

export function savePairing(url, token) {
  const clean = String(url).replace(/\/+$/, '');
  localStorage.setItem(K_URL, clean);
  localStorage.setItem(K_TOKEN, String(token));
  mirrorToOpfs({ url: clean, token: String(token) });
}

// Agent Workers cannot read localStorage, so mirror pairing into OPFS (best effort).
async function mirrorToOpfs(p) {
  try {
    const root = await navigator.storage.getDirectory();
    const fh = await root.getFileHandle('pairing.json', { create: true });
    const w = await fh.createWritable();
    await w.write(JSON.stringify(p));
    await w.close();
  } catch (e) {
    /* OPFS unavailable: worker warm-up is skipped, nothing else depends on it */
  }
}

export function forgetPairing() {
  localStorage.removeItem(K_URL);
  localStorage.removeItem(K_TOKEN);
}

export function cacheGet(key) {
  const raw = localStorage.getItem(K_CACHE + key);
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch (e) {
    return null;
  }
}

function cachePut(key, data) {
  localStorage.setItem(K_CACHE + key, JSON.stringify({ at: Date.now(), data }));
}

async function call(method, path, { body, contentType, timeoutMs, cacheKey, auth = true, baseUrl } = {}) {
  const p = pairing();
  const base = baseUrl || p.url;
  if (!base || (auth && !p.token)) {
    return { ok: false, error: 'not-paired' };
  }
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs || DEFAULT_TIMEOUT_MS);
  const headers = {};
  if (auth) headers.Authorization = `Bearer ${p.token}`;
  if (body !== undefined) headers['Content-Type'] = contentType || 'application/json';
  try {
    const res = await fetch(base + path, {
      method,
      headers,
      body: body === undefined ? undefined : contentType ? body : JSON.stringify(body),
      signal: controller.signal,
    });
    let data = null;
    try {
      data = await res.json();
    } catch (e) {
      data = null;
    }
    if (!res.ok) {
      if (res.status === 401) return { ok: false, status: 401, error: 'unauthorized', data };
      return { ok: false, status: res.status, error: (data && data.error) || `http-${res.status}`, data };
    }
    if (cacheKey) cachePut(cacheKey, data);
    return { ok: true, data };
  } catch (e) {
    const cached = cacheKey ? cacheGet(cacheKey) : null;
    return {
      ok: false,
      error: e && e.name === 'AbortError' ? 'timeout' : 'offline',
      cached: cached ? cached.data : null,
      cachedAt: cached ? cached.at : null,
    };
  } finally {
    clearTimeout(timer);
  }
}

export const bridge = {
  today: () => call('GET', '/today', { cacheKey: 'today' }),
  widget: () => call('GET', '/widget/today', { cacheKey: 'widget', timeoutMs: 8000 }),
  cards: () => call('GET', '/cards', { cacheKey: 'cards' }),
  card: (id) => call('GET', `/cards/${encodeURIComponent(id)}`, { cacheKey: `card.${id}` }),
  ack: (id) => call('POST', `/cards/${encodeURIComponent(id)}/ack`, { body: {} }),
  ask: (text) => call('POST', '/ask', { body: { text }, timeoutMs: 90000 }),
  find: (q) => call('POST', '/find', { body: { q }, timeoutMs: 15000 }),
  home: () => call('GET', '/home', { cacheKey: 'home' }),
  place: (coords) => call('POST', '/place', { body: coords, timeoutMs: 8000 }),
  look: (blob, mode, q) =>
    call('POST', `/look?mode=${encodeURIComponent(mode)}${q ? `&q=${encodeURIComponent(q)}` : ''}`, {
      body: blob,
      contentType: blob.type || 'image/jpeg',
      timeoutMs: 60000,
    }),
  pair: (baseUrl, code) =>
    call('POST', '/pair', { body: { code, label: 'rokid-glasses' }, auth: false, baseUrl, timeoutMs: 10000 }),
};

// Human, calm error lines for the HUD (never raw stack traces).
export function errorLine(error) {
  switch (error) {
    case 'not-paired':
      return 'Not paired. Open Pair.';
    case 'unauthorized':
      return 'Pairing expired. Pair again.';
    case 'timeout':
      return 'Hermes is slow. Try again.';
    case 'offline':
      return 'No link to Hermes. Showing last known.';
    default:
      return 'Hermes had a problem.';
  }
}

export function ago(ts) {
  if (!ts) return '';
  const m = Math.round((Date.now() - ts) / 60000);
  if (m < 1) return 'just now';
  if (m < 60) return `${m}m ago`;
  return `${Math.round(m / 60)}h ago`;
}
