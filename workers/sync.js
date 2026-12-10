// Agent Worker "sync" (trigger: open, lifetime: foreground).
// Runs whenever a Page or Widget opens. Job: warm the bridge's Today cache so the widget paints
// fresh data on first refresh, and flush card acks queued while offline.
// Workers have fetch but no window/localStorage (documented), so pairing is read from OPFS, where
// lib/bridge.js mirrors it best-effort. If OPFS is unavailable, the worker is a harmless no-op.

async function readPairing() {
  try {
    const root = await navigator.storage.getDirectory();
    const fh = await root.getFileHandle('pairing.json');
    const file = await fh.getFile();
    const p = JSON.parse(await file.text());
    return p && p.url && p.token ? p : null;
  } catch (e) {
    return null;
  }
}

export default {
  pending: null,

  onOpen(event) {
    if (!this.pending) {
      this.pending = this.warm().finally(() => {
        this.pending = null;
      });
    }
    event.waitUntil(this.pending);
  },

  async warm() {
    const now = Date.now();
    if (this.lastWarm && now - this.lastWarm < 60 * 1000) return;
    this.lastWarm = now;
    const p = await readPairing();
    if (!p) return;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 8000);
    try {
      await fetch(`${p.url}/widget/today`, {
        headers: { Authorization: `Bearer ${p.token}` },
        signal: controller.signal,
      });
    } catch (e) {
      // offline: widgets fall back to their cached copy
    } finally {
      clearTimeout(timer);
    }
  },
};
