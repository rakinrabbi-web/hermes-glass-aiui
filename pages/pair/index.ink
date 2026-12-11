<script def>
{
  "navigationBarTitleText": "Pair",
  "description": "Pairs these glasses with the owner's Hermes bridge: say the 6-digit code, or look at the setup QR and tap."
}
</script>

<script setup>
// Pairing. Both paths redeem a one-time 6-digit code (5 min TTL) for a scoped device token.
//  1. Voice (starts on open when DEFAULT_BRIDGE is set): say the 6 digits.
//  2. QR (tap): look at {"hg":1,"u":"<bridge url>","c":"123456"} and tap. On-glasses WebP decode
//     can be slow, so it has a timeout.
import wx from 'wx';
import { bridge, savePairing, pairing } from '../../lib/bridge.js';
import { scanCodes, cameraContext } from '../../lib/camera.js';
import { listen } from '../../lib/listen.js';

const VERSION = 'pair v4';
// Set per deployment in Studio only (kept out of the public repo). Empty = voice pairing off.
const DEFAULT_BRIDGE = '';

const WORDS = {
  zero: '0', oh: '0', o: '0', one: '1', won: '1', two: '2', to: '2', too: '2', three: '3', tree: '3',
  four: '4', for: '4', fore: '4', five: '5', six: '6', sex: '6', seven: '7', eight: '8', ate: '8',
  nine: '9', nein: '9',
};

function digitsFrom(text) {
  let out = '';
  for (const tok of String(text || '').toLowerCase().split(/[^a-z0-9]+/)) {
    if (!tok) continue;
    if (/^\d+$/.test(tok)) out += tok;
    else if (WORDS[tok]) out += WORDS[tok];
  }
  return out;
}

function parsePayload(text) {
  try {
    const p = JSON.parse(text);
    if (p && p.hg === 1 && /^https?:\/\//.test(p.u) && /^\d{6}$/.test(String(p.c))) {
      return { url: String(p.u).replace(/\/+$/, ''), code: String(p.c) };
    }
  } catch (e) {
    /* not ours */
  }
  return null;
}

function withTimeout(promise, ms) {
  return Promise.race([promise, new Promise((_, rej) => setTimeout(() => rej(new Error('timeout')), ms))]);
}

export default {
  data: {
    state: 'scan', // scan | listening | decoding | redeeming | done | error
    error: '',
    heard: '',
    already: false,
    version: VERSION,
  },

  onLoad() {
    this.setData({ already: pairing().paired });
    try { cameraContext(this); } catch (e) { /* retried on tap */ }
    if (DEFAULT_BRIDGE) setTimeout(() => this.listenForCode(), 600);
  },

  onUnload() {
    this.unloaded = true;
    this.stopListening();
    this.cameraCtx = null;
  },

  stopListening() {
    if (this.listener) {
      const l = this.listener;
      this.listener = null;
      try { l.abort(); } catch (e) { /* ignore */ }
    }
  },

  listenForCode(keepHeard) {
    if (!DEFAULT_BRIDGE || this.data.state === 'redeeming' || this.data.state === 'done' || this.unloaded) return;
    this.stopListening();
    this.setData(keepHeard ? { state: 'listening', error: '' } : { state: 'listening', heard: '', error: '' });
    this.listener = listen({
      onText: (t) => {
        const d = digitsFrom(t);
        this.setData({ heard: d });
        if (d.length >= 6 && this.listener) {
          this.stopListening();
          this.redeem({ url: DEFAULT_BRIDGE, code: d.slice(0, 6) });
        }
      },
      onDone: (t) => {
        if (!this.listener) return;
        this.listener = null;
        const d = digitsFrom(t);
        if (d.length >= 6) return this.redeem({ url: DEFAULT_BRIDGE, code: d.slice(0, 6) });
        // Hands-free: keep listening (no tap or remote needed).
        this.tries = (this.tries || 0) + 1;
        if (this.tries < 12) {
          this.setData({ state: 'listening', heard: d ? `heard ${d} - say all 6` : '' });
          setTimeout(() => this.listenForCode(true), 400);
          return;
        }
        this.setData({ state: 'error', error: 'No code heard. Reopen Hermes Glass to try again.' });
      },
      onError: (m) => {
        this.listener = null;
        this.micErrors = (this.micErrors || 0) + 1;
        if (this.micErrors < 4) { setTimeout(() => this.listenForCode(true), 1500); return; }
        // Mic unavailable: fall back to scanning the QR automatically.
        this.scan();
      },
    }, { pauseMs: 2500 });
  },

  onKeyDown(event) {
    const s = this.data.state;
    if (event.code === 'Enter' && (s === 'scan' || s === 'error' || s === 'listening')) this.scan();
    else if ((event.code === 'ArrowUp' || event.code === 'ArrowDown') && (s === 'scan' || s === 'error')) this.listenForCode();
  },

  onKeyUp(event) {
    if (event.code === 'Enter') event.preventDefault();
  },

  async scan() {
    this.stopListening();
    this.setData({ state: 'decoding', error: '' });
    let codes = [];
    try {
      codes = await withTimeout(scanCodes(this), 20000);
    } catch (e) {
      this.cameraCtx = null;
      try { cameraContext(this); } catch (e2) { /* ignore */ }
      const why = e && e.message === 'timeout' ? 'Camera timed out.' : 'Camera error (' + ((e && e.message) || '?') + ').';
      this.setData({ state: 'error', error: why + (DEFAULT_BRIDGE ? ' Swipe and say the code.' : ' Tap to retry.') });
      return;
    }
    const target = codes.map(parsePayload).find(Boolean);
    if (!target) {
      this.setData({ state: 'error', error: codes.length ? 'Not a Hermes Glass code.' : 'No QR found. Move closer, tap again.' });
      return;
    }
    this.redeem(target);
  },

  async redeem(target) {
    this.setData({ state: 'redeeming', error: '' });
    const res = await bridge.pair(target.url, target.code);
    if (!res.ok || !res.data || !res.data.token) {
      this.setData({ state: 'error', error: res.status === 403 ? `Code ${target.code} expired or wrong. Ask Hermes for a new one, then say it.` : 'Bridge unreachable. Is Tailscale on the phone?' });
      if (DEFAULT_BRIDGE) setTimeout(() => { this.tries = 0; this.listenForCode(); }, 4000);
      return;
    }
    savePairing(target.url, res.data.token);
    this.setData({ state: 'done' });
    setTimeout(() => wx.redirectTo({ url: '/pages/home/index' }), 1200);
  },
};
</script>

<page>
  <view class="hg-page">
    <text class="hg-label">PAIR WITH HERMES</text>
    <view class="center">
      <camera class="cam"></camera>
      <text class="hg-body" ink:if="{{state === 'listening'}}">Say the 6-digit code</text>
      <text class="hg-display" ink:if="{{state === 'listening' && heard}}">{{heard}}</text>
      <text class="hg-meta" ink:if="{{state === 'listening'}}">just say it - no tapping needed</text>
      <text class="hg-body" ink:if="{{state === 'scan'}}">Look at the QR, then tap.</text>
      <text class="hg-meta" ink:if="{{(state === 'scan' || state === 'listening') && already}}">Already paired. Pairing again replaces it.</text>
      <text class="hg-meta" ink:if="{{state === 'decoding'}}">Reading QR… (up to 20 s)</text>
      <text class="hg-meta" ink:if="{{state === 'redeeming'}}">Talking to the bridge…</text>
      <text class="hg-display" ink:if="{{state === 'done'}}">Paired</text>
      <text class="hg-error" ink:if="{{state === 'error'}}">{{error}}</text>
      <text class="hg-meta">{{version}}</text>
    </view>
  </view>
</page>

<style>
@import "/app.wxss";

/* visible preview while pairing helps aim at the QR (as in hermes-bot's scanner) */
.cam {
  width: 200px;
  height: 150px;
  border: 1px solid rgba(64, 255, 94, 0.24);
  border-radius: 2px;
  overflow: hidden;
}
.center {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 10px;
}
</style>
