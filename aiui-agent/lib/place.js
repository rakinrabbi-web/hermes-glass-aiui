// Place reporting: while any page is open, send a coarse fix to the bridge at most every 5 min.
// Location comes from the phone (glasses have no GPS); accuracy is typically 30-100 m.
import { bridge } from './bridge.js';

const MIN_INTERVAL_MS = 5 * 60 * 1000;
const K_LAST = 'hg.place.last';

export function reportPlaceOnce() {
  const last = Number(localStorage.getItem(K_LAST) || 0);
  if (Date.now() - last < MIN_INTERVAL_MS) return;
  if (!navigator.geolocation) return;
  localStorage.setItem(K_LAST, String(Date.now()));
  navigator.geolocation.getCurrentPosition(
    (pos) => {
      const { latitude, longitude, accuracy } = pos.coords;
      bridge.place({ lat: latitude, lon: longitude, accuracy }).catch(() => {});
    },
    () => {
      /* denied / unavailable / timeout: place engine falls back to HA phone tracker */
    },
    { enableHighAccuracy: false, timeout: 10000, maximumAge: 120000 },
  );
}
