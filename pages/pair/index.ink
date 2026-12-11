<script def>
{
  "navigationBarTitleText": "Pair",
  "description": "Pairs these glasses with the owner's Hermes bridge by scanning the setup QR shown by `python3 -m hermes_glass pair` on the Hermes host."
}
</script>

<script setup>
// QR pairing, after flaibot/rokid-glasses-bots (MIT) - with one change: the QR carries a one-time
// 6-digit code (5 min TTL), not a long-lived key. The glasses redeem it for a scoped device token.
// QR payload: {"hg":1,"u":"http://hermes-host.example:8650","c":"123456"}
import wx from 'wx';
import { bridge, savePairing, pairing } from '../../lib/bridge.js';
import { scanCodes, cameraContext } from '../../lib/camera.js';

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

export default {
  data: {
    state: 'scan', // scan | decoding | redeeming | done | error
    error: '',
    already: false,
  },

  onLoad() {
    this.setData({ already: pairing().paired });
    // Start the camera as soon as the page opens (as hermes-bot does); creating it inside the tap
    // handler left takePhoto() hanging on "Reading code".
    try { cameraContext(this); } catch (e) { /* retried on tap */ }
  },

  onUnload() {
    this.cameraCtx = null;
  },

  onKeyDown(event) {
    if (event.code === 'Enter' && (this.data.state === 'scan' || this.data.state === 'error')) this.scan();
  },

  onKeyUp(event) {
    if (event.code === 'Enter') event.preventDefault();
  },

  async scan() {
    this.setData({ state: 'decoding', error: '' });
    let codes = [];
    try {
      codes = await Promise.race([
        scanCodes(this),
        new Promise((_, rej) => setTimeout(() => rej(new Error('timeout')), 20000)),
      ]);
    } catch (e) {
      this.cameraCtx = null;
      try { cameraContext(this); } catch (e2) { /* ignore */ }
      this.setData({ state: 'error', error: e && e.message === 'timeout' ? 'Camera timed out. Tap to retry.' : 'Could not read the camera. Tap to retry.' });
      return;
    }
    const target = codes.map(parsePayload).find(Boolean);
    if (!target) {
      this.setData({ state: 'error', error: codes.length ? 'Not a Hermes Glass code.' : 'No QR found. Move closer, tap again.' });
      return;
    }
    this.setData({ state: 'redeeming' });
    const res = await bridge.pair(target.url, target.code);
    if (!res.ok || !res.data || !res.data.token) {
      this.setData({ state: 'error', error: res.status === 403 ? 'Code expired. Run pair again.' : 'Bridge unreachable. Glasses Wi-Fi off? Tailscale on?' });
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
      <text class="hg-body" ink:if="{{state === 'scan'}}">Look at the QR on the Hermes host, then tap.</text>
      <text class="hg-meta" ink:if="{{state === 'scan' && already}}">Already paired. Scanning again replaces it.</text>
      <text class="hg-meta" ink:if="{{state === 'decoding'}}">Reading code…</text>
      <text class="hg-meta" ink:if="{{state === 'redeeming'}}">Talking to the bridge…</text>
      <text class="hg-display" ink:if="{{state === 'done'}}">Paired</text>
      <text class="hg-error" ink:if="{{state === 'error'}}">{{error}}</text>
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
.frame {
  width: 120px;
  height: 120px;
  border: 1px dashed rgba(64, 255, 94, 0.72);
  border-radius: 2px;
}
</style>
