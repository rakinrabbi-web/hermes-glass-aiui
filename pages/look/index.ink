<script def>
{
  "navigationBarTitleText": "Look",
  "description": "Takes one photo of what the user is looking at and asks Hermes about it. Modes: describe (what is this), read (read text), translate (translate signs/menus to English), identify (name a product, plant or dish), remember (remember where an object is), enrol (teach Hermes this room).",
  "schema": {
    "data": {
      "type": "object",
      "properties": {
        "mode": { "type": "string", "enum": ["describe", "read", "translate", "identify", "remember"], "description": "What to do with the photo." },
        "q": { "type": "string", "description": "The user's question about what they see, word for word. Optional." }
      }
    }
  }
}
</script>

<script setup>
import { bridge, errorLine } from '../../lib/bridge.js';
import { capturePhoto } from '../../lib/camera.js';
import { speakThen } from '../../lib/speak.js';

const MODES = ['describe', 'read', 'translate', 'identify', 'remember'];
const LABEL = {
  describe: 'WHAT IS THIS',
  read: 'READ',
  translate: 'TRANSLATE',
  identify: 'IDENTIFY',
  remember: 'REMEMBER',
};

export default {
  data: {
    state: 'aim', // aim | capturing | thinking | answer | error
    mode: 'describe',
    modeLabel: LABEL.describe,
    title: '',
    lines: [],
    error: '',
  },

  onLoad(query) {
    const mode = query && MODES.includes(query.mode) ? query.mode : 'describe';
    this.question = query && typeof query.q === 'string' ? query.q : '';
    this.setData({ mode, modeLabel: LABEL[mode] });
  },

  onUnload() {
    if (this.stopSpeech) this.stopSpeech();
    this.cameraCtx = null;
  },

  onKeyDown(event) {
    if (event.code === 'Enter') this.shoot();
    else if (event.code === 'ArrowDown' || event.code === 'ArrowUp') this.cycleMode(event.code === 'ArrowDown' ? 1 : -1);
  },

  onKeyUp(event) {
    if (['Enter', 'ArrowUp', 'ArrowDown'].includes(event.code)) event.preventDefault();
  },

  cycleMode(step) {
    if (this.data.state === 'capturing' || this.data.state === 'thinking') return;
    const i = (MODES.indexOf(this.data.mode) + step + MODES.length) % MODES.length;
    this.setData({ mode: MODES[i], modeLabel: LABEL[MODES[i]], state: 'aim' });
  },

  async shoot() {
    if (this.data.state === 'capturing' || this.data.state === 'thinking') return;
    if (this.stopSpeech) this.stopSpeech();
    this.setData({ state: 'capturing', error: '' });
    let blob;
    try {
      blob = await capturePhoto(this);
    } catch (e) {
      this.setData({ state: 'error', error: 'Camera unavailable. Tap to retry.' });
      return;
    }
    this.setData({ state: 'thinking' });
    const res = await bridge.look(blob, this.data.mode, this.question);
    if (!res.ok) {
      const msg = res.data && res.data.title ? res.data.title : errorLine(res.error);
      this.setData({ state: 'error', error: msg });
      return;
    }
    const a = res.data;
    this.setData({
      state: 'answer',
      title: a.title || '',
      lines: (a.lines || []).map((t, i) => ({ id: `l${i}`, t })),
    });
    if (a.speak) this.stopSpeech = speakThen(a.speak, () => {});
    this.question = '';
  },
};
</script>

<page>
  <view class="hg-page">
    <camera class="cam"></camera>
    <view class="top">
      <text class="hg-chip">{{modeLabel}}</text>
      <text class="hg-label">SWIPE: MODE   TAP: SHOOT</text>
    </view>

    <view ink:if="{{state === 'aim'}}" class="reticle-wrap">
      <view class="reticle"></view>
    </view>
    <view ink:elif="{{state === 'capturing' || state === 'thinking'}}" class="reticle-wrap">
      <view class="reticle reticle-busy"></view>
      <text class="hg-meta">{{state === 'capturing' ? 'Capturing…' : 'Hermes is looking…'}}</text>
    </view>
    <view ink:elif="{{state === 'answer'}}" class="answer">
      <text class="hg-display" ink:if="{{title}}">{{title}}</text>
      <view class="hg-rule"></view>
      <text ink:for="{{lines}}" ink:key="id" class="hg-body">{{item.t}}</text>
      <text class="hg-meta">Tap for another look</text>
    </view>
    <view ink:else class="answer">
      <text class="hg-error">{{error}}</text>
    </view>
  </view>
</page>

<style>
@import "/app.wxss";

/* The display is see-through: no preview is needed, the world is the viewfinder.
   The <camera> node is kept tiny and dark because takePhoto() needs it on the page. */
.cam {
  position: absolute;
  left: 0;
  top: 0;
  width: 2px;
  height: 2px;
  opacity: 0;
}
.top {
  display: flex;
  flex-direction: row;
  justify-content: space-between;
  align-items: center;
}
.reticle-wrap {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 12px;
}
.reticle {
  width: 160px;
  height: 120px;
  border: 1px solid rgba(64, 255, 94, 0.48);
  border-radius: 2px;
}
.reticle-busy {
  border-color: #40ff5e;
  animation: pulse 1200ms ease-in-out infinite;
}
@keyframes pulse {
  0% { opacity: 1; }
  50% { opacity: 0.4; }
  100% { opacity: 1; }
}
.answer {
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin-top: 12px;
}
</style>
