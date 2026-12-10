<script def>
{
  "navigationBarTitleText": "Hermes card",
  "description": "Shows one proactive card from Hermes (opened from a Hermes notification), or the list of open cards when no id is given.",
  "schema": {
    "data": {
      "type": "object",
      "properties": {
        "id": { "type": "string", "description": "Card id from the notification. Empty shows all open cards." }
      }
    }
  }
}
</script>

<script setup>
import { bridge, errorLine } from '../../lib/bridge.js';
import { speakThen } from '../../lib/speak.js';

export default {
  data: {
    mode: 'loading', // loading | card | list | empty | error
    kindLabel: '',
    title: '',
    lines: [],
    list: [],
    index: 0,
    total: 0,
    error: '',
  },

  onLoad(query) {
    this.cardId = query && typeof query.id === 'string' ? query.id : '';
    this.cards = [];
  },

  async onShow() {
    if (this.cardId) {
      const res = await bridge.card(this.cardId);
      const c = res.ok ? res.data : res.cached;
      if (!c) {
        this.setData({ mode: 'error', error: errorLine(res.error) });
        return;
      }
      this.cards = [c];
      this.show(0, true);
      return;
    }
    const res = await bridge.cards();
    const data = res.ok ? res.data : res.cached;
    this.cards = (data && data.cards) || [];
    if (!this.cards.length) {
      this.setData({ mode: 'empty' });
      return;
    }
    this.show(0, false);
  },

  onUnload() {
    if (this.stopSpeech) this.stopSpeech();
  },

  show(i, speak) {
    const c = this.cards[i];
    this.setData({
      mode: 'card',
      kindLabel: `${(c.kind || 'note').toUpperCase()}${c.level >= 3 ? '  !' : ''}`,
      title: c.title,
      lines: (c.lines || []).map((t, k) => ({ id: `l${k}`, t })),
      index: i + 1,
      total: this.cards.length,
    });
    if (speak && c.speak) this.stopSpeech = speakThen(c.speak, () => {});
  },

  onKeyDown(event) {
    if (this.data.mode !== 'card') return;
    if (event.code === 'ArrowDown' && this.data.index < this.data.total) this.show(this.data.index, false);
    else if (event.code === 'ArrowUp' && this.data.index > 1) this.show(this.data.index - 2, false);
    else if (event.code === 'Enter') this.done();
  },

  onKeyUp(event) {
    if (['Enter', 'ArrowUp', 'ArrowDown'].includes(event.code)) event.preventDefault();
  },

  async done() {
    const c = this.cards[this.data.index - 1];
    if (!c) return;
    await bridge.ack(c.id);
    this.cards.splice(this.data.index - 1, 1);
    if (!this.cards.length) this.setData({ mode: 'empty' });
    else this.show(Math.min(this.data.index - 1, this.cards.length - 1), false);
  },
};
</script>

<page>
  <view class="hg-page">
    <view ink:if="{{mode === 'card'}}" class="card">
      <view class="head">
        <text class="hg-chip">{{kindLabel}}</text>
        <text class="hg-label">{{index}} / {{total}}</text>
      </view>
      <text class="hg-display">{{title}}</text>
      <view class="hg-rule"></view>
      <text ink:for="{{lines}}" ink:key="id" class="hg-body">{{item.t}}</text>
      <text class="hg-meta hint">Tap: done   Swipe: next</text>
    </view>
    <view ink:elif="{{mode === 'empty'}}" class="center">
      <text class="hg-display">All clear</text>
      <text class="hg-meta">No open cards from Hermes.</text>
    </view>
    <view ink:elif="{{mode === 'error'}}" class="center">
      <text class="hg-error">{{error}}</text>
    </view>
    <view ink:else class="center">
      <text class="hg-meta">Opening card…</text>
    </view>
  </view>
</page>

<style>
@import "/app.wxss";

.card {
  display: flex;
  flex-direction: column;
  gap: 6px;
}
.head {
  display: flex;
  flex-direction: row;
  justify-content: space-between;
  align-items: center;
}
.hint {
  margin-top: 12px;
}
.center {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 8px;
}
</style>
