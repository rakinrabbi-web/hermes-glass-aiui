<script def>
{
  "navigationBarTitleText": "Hermes",
  "description": "the owner's day at a glance from Hermes: the next event, what is due, open cards and where he is. Open when the user asks what is next, what is on today, or opens Hermes."
}
</script>

<script setup>
import wx from 'wx';
import { bridge, pairing, errorLine, ago } from '../../lib/bridge.js';
import { reportPlaceOnce } from '../../lib/place.js';

const REFRESH_MS = 60 * 1000;
const ACTIONS = ['goAsk', 'goLook', 'goFind', 'goCards'];
// Close the app after this long without input so the display can sleep (Today stays in the widgets).
const IDLE_EXIT_MS = 30 * 1000;

export default {
  data: {
    state: 'loading', // loading | ready | stale | unpaired
    date: '',
    clock: '',
    placeLabel: '',
    headline: '',
    events: [],
    tasksLine: '',
    dueLine: '',
    cardCount: 0,
    note: '',
    sel: 0, // focused action: temple/ring swipe moves it, tap opens it
  },

  onLoad() {
    if (!pairing().paired) {
      this.setData({ state: 'unpaired', note: errorLine('not-paired') });
      // No tapping needed: go straight to pairing (it listens for the code by itself).
      setTimeout(() => wx.redirectTo({ url: '/pages/pair/index' }), 400);
    }
  },

  onShow() {
    if (!pairing().paired) return;
    this.refresh();
    reportPlaceOnce();
    if (!this.timer) this.timer = setInterval(() => this.refresh(), REFRESH_MS);
    this.poke();
  },

  poke() {
    if (this.idle) clearTimeout(this.idle);
    this.idle = setTimeout(() => {
      try { wx.exitMiniProgram(); } catch (e) { /* host may not support it */ }
    }, IDLE_EXIT_MS);
  },

  onHide() {
    if (this.idle) {
      clearTimeout(this.idle);
      this.idle = null;
    }
    if (this.timer) {
      clearInterval(this.timer);
      this.timer = null;
    }
  },

  onUnload() {
    this.onHide();
  },

  async refresh() {
    const res = await bridge.today();
    const t = res.ok ? res.data : res.cached;
    if (!t) {
      this.setData({ state: res.error === 'not-paired' ? 'unpaired' : 'stale', note: errorLine(res.error) });
      return;
    }
    const events = (t.events || []).slice(0, 4).map((e, i) => ({
      id: `e${i}`,
      time: e.time,
      title: e.title,
      where: e.where || '',
      isNext: Boolean(t.next && e.id === t.next.id),
    }));
    const due = (t.due || [])[0];
    this.setData({
      state: res.ok ? 'ready' : 'stale',
      date: t.date,
      clock: t.clock,
      placeLabel: t.place && t.place.label ? t.place.label : '',
      headline: t.headline,
      events,
      tasksLine: `${t.tasks.open} open${t.tasks.due ? ` · ${t.tasks.due} due` : ''}`,
      dueLine: due ? `${due.who ? `${due.who}: ` : ''}${due.title} · ${due.when}` : '',
      cardCount: t.cards || 0,
      note: res.ok ? '' : `${errorLine(res.error)} ${ago(res.cachedAt)}`,
    });
  },

  // Temple touchpad and ring arrive as key events; <button> focus isn't reachable by them,
  // so the home screen keeps its own selection (pattern from hermes-bot's menus).
  onKeyDown(event) {
    this.poke();
    if (this.data.state === 'unpaired') {
      if (event.code === 'Enter') this.goPair();
      return;
    }
    const n = ACTIONS.length;
    if (event.code === 'ArrowDown' || event.code === 'ArrowRight') this.setData({ sel: (this.data.sel + 1) % n });
    else if (event.code === 'ArrowUp' || event.code === 'ArrowLeft') this.setData({ sel: (this.data.sel + n - 1) % n });
    else if (event.code === 'Enter') this[ACTIONS[this.data.sel]]();
  },

  onKeyUp(event) {
    if (['Enter', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(event.code)) event.preventDefault();
  },

  goAsk() {
    wx.navigateTo({ url: '/pages/voice/index' });
  },
  goLook() {
    wx.navigateTo({ url: '/pages/look/index?mode=describe' });
  },
  goFind() {
    wx.navigateTo({ url: '/pages/find/index' });
  },
  goCards() {
    wx.navigateTo({ url: '/pages/card/index' });
  },
  goPair() {
    wx.navigateTo({ url: '/pages/pair/index' });
  },
};
</script>

<page>
  <view class="hg-page">
    <view class="top">
      <text class="hg-label">{{date}}  {{clock}}</text>
      <text class="hg-label" ink:if="{{placeLabel}}">{{placeLabel}}</text>
    </view>

    <view ink:if="{{state === 'unpaired'}}" class="center">
      <text class="hg-display">Hermes Glass</text>
      <text class="hg-body">Pair once with the Hermes host to begin.</text>
      <button class="hg-btn" bindtap="goPair">PAIR</button>
    </view>

    <view ink:elif="{{state === 'loading'}}" class="center">
      <text class="hg-meta">Reaching Hermes…</text>
    </view>

    <view ink:else class="body">
      <text class="hg-display headline">{{headline}}</text>
      <view class="hg-rule"></view>
      <view ink:for="{{events}}" ink:key="id" class="row">
        <text class="{{item.isNext ? 'hg-data' : 'time'}}">{{item.time}}</text>
        <text class="{{item.isNext ? 'title-next' : 'title'}}">{{item.title}}</text>
        <text class="hg-meta where">{{item.where}}</text>
      </view>
      <text ink:if="{{events.length === 0}}" class="hg-meta">Nothing else booked today.</text>
      <view class="hg-rule"></view>
      <view class="row">
        <text class="hg-label">TASKS</text>
        <text class="hg-body">{{tasksLine}}</text>
      </view>
      <view class="row" ink:if="{{dueLine}}">
        <text class="hg-label">DUE</text>
        <text class="hg-body">{{dueLine}}</text>
      </view>
      <text class="hg-error" ink:if="{{note}}">{{note}}</text>
      <view class="actions">
        <button class="{{sel === 0 ? 'hg-btn on' : 'hg-btn'}}" bindtap="goAsk">ASK</button>
        <button class="{{sel === 1 ? 'hg-btn on' : 'hg-btn'}}" bindtap="goLook">LOOK</button>
        <button class="{{sel === 2 ? 'hg-btn on' : 'hg-btn'}}" bindtap="goFind">FIND</button>
        <button class="{{sel === 3 ? 'hg-btn on' : 'hg-btn'}}" bindtap="goCards">CARDS {{cardCount}}</button>
      </view>
      <text class="hg-meta">swipe to choose · tap to open · closes after 30 s · v1.0.8</text>
    </view>
  </view>
</page>

<style>
@import "/app.wxss";

.top {
  display: flex;
  flex-direction: row;
  justify-content: space-between;
  margin-bottom: 8px;
}
.center {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 12px;
}
.body {
  display: flex;
  flex-direction: column;
}
.headline {
  margin-top: 4px;
}
.row {
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 8px;
  min-height: 24px;
}
.time {
  font-family: monospace;
  font-size: 13px;
  color: rgba(64, 255, 94, 0.48);
  width: 52px;
}
.title {
  flex: 1;
  font-size: 14px;
  color: rgba(64, 255, 94, 0.72);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.title-next {
  flex: 1;
  font-size: 14px;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
  color: #40ff5e;
}
.where {
  max-width: 120px;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.on {
  border-color: #40ff5e;
  background-color: rgba(64, 255, 94, 0.16);
  color: #40ff5e;
}
.actions {
  display: flex;
  flex-direction: row;
  gap: 8px;
  margin-top: 12px;
}
</style>
