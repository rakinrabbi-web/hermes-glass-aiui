<script def>
{ "widget": { "family": "1x2" } }
</script>

<script setup>
// Overlay "card peek": opened with window.open('widgets/card-peek/index?id=<card>', '_widget')
// (e.g. from the Today page when a new card arrives while the agent is open). Shows the title and
// first line for 8 s, then closes itself. Tap opens nothing (overlay widgets cannot route to Pages);
// the full card lives in pages/card/index.
import { bridge } from '../../lib/bridge.js';

const SHOW_MS = 8000;

export default {
  data: {
    title: '',
    line: '',
  },

  onCreate(options) {
    this.cardId = options && options.id ? options.id : '';
    this.closer = null;
  },

  async onAttach() {
    if (!this.cardId) {
      window.close();
      return;
    }
    const res = await bridge.card(this.cardId);
    const c = res.ok ? res.data : res.cached;
    if (!c) {
      window.close();
      return;
    }
    this.setData({ title: c.title, line: (c.lines || [])[0] || '' });
    if (!this.closer) this.closer = setTimeout(() => window.close(), SHOW_MS);
  },

  onDetach() {
    if (this.closer) {
      clearTimeout(this.closer);
      this.closer = null;
    }
  },

  onDestroy() {
    this.onDetach();
  },
};
</script>

<widget>
  <view class="w">
    <text class="mark">HERMES</text>
    <text class="title">{{title}}</text>
    <text class="line" ink:if="{{line}}">{{line}}</text>
  </view>
</widget>

<style>
.w {
  width: 100%;
  height: 100%;
  box-sizing: border-box;
  display: flex;
  flex-direction: column;
  justify-content: center;
  gap: 4px;
  padding: 8px 12px;
  background-color: rgba(64, 255, 94, 0.06);
  border: 1px solid rgba(64, 255, 94, 0.72);
  border-radius: 6px;
}
.mark {
  font-size: 10px;
  font-weight: 500;
  color: rgba(64, 255, 94, 0.48);
}
.title {
  font-size: 16px;
  font-weight: 500;
  color: #40ff5e;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.line {
  font-size: 12px;
  color: rgba(64, 255, 94, 0.72);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
</style>
