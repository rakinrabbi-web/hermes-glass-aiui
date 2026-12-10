export default {
  globalData: {
    lastPlacePost: 0,
  },

  onLaunch() {
    console.log('[hermes-glass] launch');
  },

  onShow() {},

  onHide() {},

  onError(message) {
    // Uncaught synchronous errors only; async errors are handled where they happen.
    console.error('[hermes-glass] uncaught', message);
  },
};
