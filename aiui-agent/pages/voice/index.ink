<script def>
{
  "navigationBarTitleText": "Ask Hermes",
  "description": "Talk to the owner's own Hermes agent (calendar, tasks, home, mail, memory, tools). Use for anything the user asks Hermes to do or answer.",
  "schema": {
    "data": {
      "type": "object",
      "properties": {
        "prompt": {
          "type": "string",
          "description": "The user's request for Hermes, copied word for word. Leave empty if the user only asked to open Hermes."
        }
      }
    }
  }
}
</script>

<script setup>
// Push-to-talk / keep-talking loop, modelled on flaibot/rokid-glasses-bots hermes-bot (MIT):
// listen across pauses -> /ask via the bridge -> show + speak -> listen again until silence.
// Difference: the glasses hold only a scoped bridge device token, never the Hermes API key.
import { bridge, errorLine } from '../../lib/bridge.js';
import { listen } from '../../lib/listen.js';
import { speakThen } from '../../lib/speak.js';

export default {
  data: {
    state: 'idle', // idle | listening | thinking | answer | error
    heard: '',
    title: '',
    lines: [],
    error: '',
    keepTalking: true,
  },

  onLoad(query) {
    this.pendingPrompt = query && typeof query.prompt === 'string' ? query.prompt.trim() : '';
  },

  onShow() {
    if (this.pendingPrompt) {
      const p = this.pendingPrompt;
      this.pendingPrompt = '';
      this.send(p);
    } else if (this.data.state === 'idle') {
      this.startListening();
    }
  },

  onHide() {
    this.stopAll();
  },

  onUnload() {
    this.stopAll();
  },

  stopAll() {
    if (this.listener) {
      this.listener.abort();
      this.listener = null;
    }
    if (this.stopSpeech) {
      this.stopSpeech();
      this.stopSpeech = null;
    }
  },

  // Temple tap: talk now / send now / interrupt the spoken reply and talk.
  onKeyDown(event) {
    if (event.code !== 'Enter') return;
    if (this.data.state === 'listening' && this.listener) this.listener.stop();
    else if (this.data.state !== 'thinking') this.startListening();
  },

  onKeyUp(event) {
    if (event.code === 'Enter') event.preventDefault();
  },

  startListening() {
    this.stopAll();
    this.setData({ state: 'listening', heard: '', error: '' });
    this.listener = listen({
      onText: (t) => this.setData({ heard: t }),
      onDone: (t) => {
        this.listener = null;
        if (t) this.send(t);
        else this.setData({ state: this.data.title ? 'answer' : 'idle' });
      },
      onError: (m) => {
        this.listener = null;
        this.setData({ state: 'error', error: m || 'Mic error' });
      },
    });
  },

  async send(text) {
    this.setData({ state: 'thinking', heard: text });
    const res = await bridge.ask(text);
    if (!res.ok) {
      this.setData({ state: 'error', error: res.data && res.data.title ? res.data.title : errorLine(res.error) });
      return;
    }
    const a = res.data;
    this.setData({
      state: 'answer',
      title: a.title || '',
      lines: (a.lines || []).map((t, i) => ({ id: `l${i}`, t })),
    });
    if (a.speak) {
      this.stopSpeech = speakThen(a.speak, () => {
        this.stopSpeech = null;
        if (this.data.keepTalking && this.data.state === 'answer') this.startListening();
      });
    }
  },
};
</script>

<page>
  <view class="hg-page">
    <view class="top">
      <text class="hg-label">HERMES</text>
      <text class="hg-chip">{{state === 'listening' ? 'LISTENING' : state === 'thinking' ? 'THINKING' : 'TAP TO TALK'}}</text>
    </view>
    <text class="heard" ink:if="{{heard}}">› {{heard}}</text>
    <view ink:if="{{state === 'answer'}}" class="answer">
      <text class="hg-display" ink:if="{{title}}">{{title}}</text>
      <text ink:for="{{lines}}" ink:key="id" class="hg-body">{{item.t}}</text>
    </view>
    <view ink:elif="{{state === 'thinking'}}" class="answer">
      <view class="scan"></view>
    </view>
    <view ink:elif="{{state === 'error'}}" class="answer">
      <text class="hg-error">{{error}}</text>
    </view>
  </view>
</page>

<style>
@import "/app.wxss";

.top {
  display: flex;
  flex-direction: row;
  justify-content: space-between;
  align-items: center;
}
.heard {
  margin-top: 8px;
  font-size: 13px;
  color: rgba(64, 255, 94, 0.48);
}
.answer {
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin-top: 12px;
}
/* loading: a short line scanning left to right (spec: "short line scan", not a spinner) */
.scan {
  width: 48px;
  height: 1px;
  background-color: #40ff5e;
  animation: sweep 1400ms ease-in-out infinite;
}
@keyframes sweep {
  0% { transform: translateX(0px); }
  50% { transform: translateX(380px); }
  100% { transform: translateX(0px); }
}
</style>
