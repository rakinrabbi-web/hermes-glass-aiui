<script def>
{ "widget": { "family": "1x2" } }
</script>

<script setup>
// Persistent 1x2 "Hermes Today" widget: one bright line (what's next), one quiet line (context),
// a right-hand badge ('!' when something is urgent, else the place short name).
// Refreshes every 60 s only while attached; shows the cached copy (and its age) when offline.
import { bridge, pairing, ago } from '../../lib/bridge.js';

const REFRESH_MS = 60 * 1000;

export default {
  data: {
    big: 'Hermes',
    small: 'Pair in the Hermes app',
    badge: '',
    urgent: false,
    stale: false,
  },

  onCreate() {
    this.timer = null;
  },

  onAttach() {
    this.refresh();
    if (!this.timer) this.timer = setInterval(() => this.refresh(), REFRESH_MS);
  },

  onDetach() {
    if (this.timer) {
      clearInterval(this.timer);
      this.timer = null;
    }
  },

  onDestroy() {
    this.onDetach();
  },

  async refresh() {
    if (!pairing().paired) return;
    const res = await bridge.widget();
    const d = res.ok ? res.data : res.cached;
    if (!d || !d.widget) return;
    const w = d.widget;
    this.setData({
      big: w.big,
      small: res.ok ? w.small : `${w.small} · ${ago(res.cachedAt)}`,
      badge: w.badge || (d.cards ? String(d.cards) : ''),
      urgent: Boolean(w.urgent),
      stale: !res.ok,
    });
  },
};
</script>

<widget>
  <view class="w">
    <view class="{{urgent ? 'rail rail-urgent' : 'rail'}}"></view>
    <view class="text">
      <text class="big">{{big}}</text>
      <text class="{{stale ? 'small small-stale' : 'small'}}">{{small}}</text>
    </view>
    <text class="badge" ink:if="{{badge}}">{{badge}}</text>
  </view>
</widget>

<style>
.w {
  width: 100%;
  height: 100%;
  box-sizing: border-box;
  display: flex;
  flex-direction: row;
  align-items: center;
  gap: 10px;
  padding: 8px 12px;
  background-color: #000000;
  border: 1px solid rgba(64, 255, 94, 0.24);
  border-radius: 6px;
}
.rail {
  width: 2px;
  height: 60%;
  background-color: rgba(64, 255, 94, 0.48);
}
.rail-urgent {
  background-color: #40ff5e;
  animation: breathe 4000ms ease-in-out infinite;
}
@keyframes breathe {
  0% { opacity: 1; }
  50% { opacity: 0.35; }
  100% { opacity: 1; }
}
.text {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 4px;
}
.big {
  font-size: 18px;
  font-weight: 500;
  color: #40ff5e;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.small {
  font-size: 12px;
  color: rgba(64, 255, 94, 0.72);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.small-stale {
  color: rgba(64, 255, 94, 0.48);
}
.badge {
  min-width: 22px;
  padding: 2px 6px;
  border: 1px solid rgba(64, 255, 94, 0.48);
  border-radius: 4px;
  font-family: monospace;
  font-size: 11px;
  color: rgba(64, 255, 94, 0.72);
  text-align: center;
}
</style>
