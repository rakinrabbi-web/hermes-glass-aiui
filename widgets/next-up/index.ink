<script def>
{ "widget": { "family": "1x1" } }
</script>

<script setup>
// Persistent 1x1 "Next up": a countdown that ticks locally every 30 s between bridge refreshes
// (every 5 min), so it stays accurate without network chatter.
import { bridge, pairing } from '../../lib/bridge.js';

function fmt(mins) {
  if (mins <= 0) return 'now';
  if (mins < 60) return `${mins}m`;
  const h = Math.floor(mins / 60);
  const m = mins % 60;
  return m ? `${h}h${String(m).padStart(2, '0')}` : `${h}h`;
}

export default {
  data: {
    count: '--',
    label: 'next up',
    time: '',
    soon: false,
  },

  onCreate() {
    this.target = null;
    this.tick = null;
    this.poll = null;
  },

  onAttach() {
    this.refresh();
    if (!this.tick) this.tick = setInterval(() => this.render(), 30 * 1000);
    if (!this.poll) this.poll = setInterval(() => this.refresh(), 5 * 60 * 1000);
  },

  onDetach() {
    if (this.tick) clearInterval(this.tick);
    if (this.poll) clearInterval(this.poll);
    this.tick = null;
    this.poll = null;
  },

  onDestroy() {
    this.onDetach();
  },

  async refresh() {
    if (!pairing().paired) return;
    const res = await bridge.widget();
    const d = res.ok ? res.data : res.cached;
    if (!d) return;
    const n = d.next;
    if (n && typeof n.minutes === 'number') {
      this.target = { at: Date.parse(d.generated) + n.minutes * 60000, title: n.title, time: n.time };
    } else {
      this.target = null;
    }
    this.render();
  },

  render() {
    if (!this.target) {
      this.setData({ count: '--', label: 'nothing next', time: '', soon: false });
      return;
    }
    const mins = Math.round((this.target.at - Date.now()) / 60000);
    this.setData({ count: fmt(mins), label: this.target.title, time: this.target.time, soon: mins <= 15 });
  },
};
</script>

<widget>
  <view class="w">
    <text class="{{soon ? 'count count-soon' : 'count'}}">{{count}}</text>
    <text class="label">{{label}}</text>
    <text class="time" ink:if="{{time}}">{{time}}</text>
  </view>
</widget>

<style>
.w {
  width: 100%;
  height: 100%;
  box-sizing: border-box;
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  justify-content: center;
  gap: 2px;
  padding: 8px 12px;
  background-color: #000000;
  border: 1px solid rgba(64, 255, 94, 0.24);
  border-radius: 6px;
}
.count {
  font-family: monospace;
  font-size: 26px;
  font-weight: 500;
  color: rgba(64, 255, 94, 0.72);
}
.count-soon {
  color: #40ff5e;
}
.label {
  width: 100%;
  font-size: 12px;
  color: rgba(64, 255, 94, 0.72);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.time {
  font-family: monospace;
  font-size: 10px;
  color: rgba(64, 255, 94, 0.48);
}
</style>
