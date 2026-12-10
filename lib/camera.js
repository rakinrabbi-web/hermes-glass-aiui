// One-shot camera capture for Look and Pair.
// Proven path (Rokid scanner sample, flaibot hermes-bot pairing): the page renders a <camera>
// element and calls wx.media.createCameraContext().takePhoto() from an interactive call site
// (temple tap = Enter). The result is { data: ArrayBuffer, mimeType } and is WebP on RV101.
// We try to shrink to ~1024px JPEG on-glasses (createImageBitmap + createImageBlob, both documented
// in the AIUI canvas/window references); if the host can't, the WebP goes up as-is (bridge accepts it).
import wx from 'wx';
import BarcodeDetector from 'barcode';
import { decodeWebP } from './webp.js';

const TARGET_WIDTH = 1024;

export function cameraContext(page) {
  if (!page.cameraCtx) page.cameraCtx = wx.media.createCameraContext();
  if (!page.cameraCtx) throw new Error('camera-unavailable');
  return page.cameraCtx;
}

export async function takeRawPhoto(page) {
  const photo = await cameraContext(page).takePhoto({ quality: 'high' });
  if (!photo || !photo.data) throw new Error('camera-empty');
  return photo; // { data: ArrayBuffer, mimeType }
}

async function shrink(blob) {
  let bitmap = null;
  try {
    bitmap = await createImageBitmap(blob, { resizeWidth: TARGET_WIDTH, resizeQuality: 'medium' });
    return await createImageBlob(bitmap, { type: 'image/jpeg', quality: 0.7 });
  } catch (e) {
    return blob; // UNVERIFIED on device: WebP decode via createImageBitmap
  } finally {
    if (bitmap) bitmap.close();
  }
}

// Photo as an upload-ready Blob for /look.
export async function capturePhoto(page) {
  const photo = await takeRawPhoto(page);
  const blob = new Blob([photo.data], { type: photo.mimeType || 'image/webp' });
  return shrink(blob);
}

// Read QR codes from one photo (pairing). Returns an array of raw strings.
export async function scanCodes(page) {
  const photo = await takeRawPhoto(page);
  if (!String(photo.mimeType || '').toLowerCase().includes('webp')) {
    throw new Error(`unsupported-photo-format ${photo.mimeType || ''}`);
  }
  const img = await decodeWebP(photo.data, { output: 'gray' });
  const codes = await new BarcodeDetector().detect({ data: img.gray, width: img.width, height: img.height });
  return (codes || []).map((c) => String(c.rawValue || '')).filter(Boolean);
}
