<script def>
{
  "navigationBarTitleText": "Find",
  "description": "Answers 'where did I leave my X' from Hermes object memory (things the user asked Hermes to remember with Look).",
  "schema": {
    "data": {
      "type": "object",
      "properties": {
        "q": { "type": "string", "description": "The object the user is looking for, e.g. 'keys' or 'black charger'." }
      }
    }
  }
}
</script>

<script setup>
import wx from 'wx';
import { bridge, errorLine } from '../../lib/bridge.js';
import { listen } from '../../lib/listen.js';
import { speakThen } from '../../lib/speak.js';

export default {
  data: {
    state: 'idle', // idle | listening | searching | found | missing | error
    heard: '',
    title: '',
    lines: [],
    error: '',
  },

  onLoad(query) {
    this.initial = query && typeof query.q === 'string' ? query.q.trim() : '';
  },

  onShow() {
    if (this.initial) {
      const q = this.initial;
      this.initial = '';
      this.search(q);
    }
  },

  onUnload() {
    if (this.listener) this.listener.abort();
    if (this.stopSpeech) this.stopSpeech();
  },

  onKeyDown(event) {
    if (event.code !== 'Enter') return;
    if (this.data.state === 'listening' && this.listener) this.listener.stop();
    else if (this.data.state === 'missing') wx.redirectTo({ url: '/pages/look/index?mode=remember' });
    else this.startListening();
  },

  onKeyUp(event) {
    if (event.code === 'Enter') event.preventDefault();
  },

  startListening() {
    if (this.stopSpeech) this.stopSpeech();
    this.setData({ state: 'listening', heard: '', error: '' });
    this.listener = listen(
      {
        onText: (t) => this.setData({ heard: t }),
        onDone: (t) => {
          this.listener = null;
          if (t) this.search(t);
          else this.setData({ state: 'idle' });
        },
        onError: (m) => {
          this.listener = null;
          this.setData({ state: 'error', error: m || 'Mic error' });
        },
      },
      { pauseMs: 1500 },
    );
  },

  async search(q) {
    this.setData({ state: 'searching', heard: q });
    const res = await bridge.find(q);
    if (!res.ok) {
      this.setData({ state: 'error', error: errorLine(res.error) });
      return;
    }
    const a = res.data;
    this.setData({
      state: a.found ? 'found' : 'missing',
      title: a.title,
      lines: (a.lines || []).map((t, i) => ({ id: `l${i}`, t })),
    });
    if (a.speak) this.stopSpeech = speakThen(a.speak, () => {});
  },
};
</script>

<page>
  <view class="hg-page">
    <text class="hg-label">FIND</text>
    <view ink:if="{{state === 'idle'}}" class="center">
      <text class="hg-display">What are you looking for?</text>
      <text class="hg-meta">Tap, then say it: "my keys"</text>
    </view>
    <view ink:elif="{{state === 'listening' || state === 'searching'}}" class="center">
      <text class="hg-body">{{heard || 'Listening…'}}</text>
      <text class="hg-meta">{{state === 'searching' ? 'Searching memory…' : 'Tap when done'}}</text>
    </view>
    <view ink:elif="{{state === 'found' || state === 'missing'}}" class="answer">
      <view class="head">
        <text class="hg-chip">{{state === 'found' ? 'SEEN' : 'NO SIGHTING'}}</text>
      </view>
      <text class="hg-display">{{title}}</text>
      <view class="hg-rule"></view>
      <text ink:for="{{lines}}" ink:key="id" class="hg-body">{{item.t}}</text>
      <text class="hg-meta" ink:if="{{state === 'missing'}}">Tap to remember something now</text>
    </view>
    <view ink:else class="center">
      <text class="hg-error">{{error}}</text>
    </view>
  </view>
</page>

<style>
@import "/app.wxss";

.center {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 8px;
}
.answer {
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin-top: 8px;
}
.head {
  display: flex;
  flex-direction: row;
}
</style>
