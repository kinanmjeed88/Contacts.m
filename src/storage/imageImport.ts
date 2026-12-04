import { createAssetRecord } from '../core/factory';
import type { AssetKind, AssetRecord } from '../core/types';
import { sanitizeFilename, sanitizeSvgText, validateImageFile } from '../core/validation';

function readAsDataUrl(blob: Blob): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result));
    reader.onerror = () => reject(new Error('تعذر قراءة الملف من الجهاز.'));
    reader.readAsDataURL(blob);
  });
}

function probeImageDimensions(src: string, timeoutMs = 12_000): Promise<{ width: number; height: number }> {
  return new Promise((resolve, reject) => {
    const img = new Image();
    const timer = setTimeout(() => {
      img.src = '';
      reject(new Error('انتهت مهلة قراءة الصورة.'));
    }, timeoutMs);
    img.onload = () => {
      clearTimeout(timer);
      if (img.naturalWidth > 0 && img.naturalHeight > 0) {
        resolve({ width: img.naturalWidth, height: img.naturalHeight });
      } else {
        reject(new Error('أبعاد الصورة غير صالحة.'));
      }
    };
    img.onerror = () => {
      clearTimeout(timer);
      reject(new Error('تعذر فك ترميز الصورة؛ الملف تالف أو غير مدعوم.'));
    };
    img.src = src;
  });
}

export async function importImageFile(file: File, kind: AssetKind = 'image'): Promise<AssetRecord> {
  const check = await validateImageFile(file);
  if (!check.ok || !check.detectedMime) throw new Error(check.error ?? 'ملف صورة غير صالح.');

  let blob: Blob = file;
  let mime = check.detectedMime;
  if (mime === 'image/svg+xml') {
    const raw = await file.text();
    if (raw.length > 3_000_000) throw new Error('ملف SVG كبير جداً.');
    const clean = sanitizeSvgText(raw);
    blob = new Blob([clean], { type: 'image/svg+xml' });
    mime = 'image/svg+xml';
  }

  const src = await readAsDataUrl(blob);
  const dims = await probeImageDimensions(src);
  return createAssetRecord({
    name: sanitizeFilename(file.name.replace(/\.[^.]+$/, ''), 'صورة مستوردة'),
    kind,
    src,
    widthPx: dims.width,
    heightPx: dims.height,
    mimeType: mime,
    bytes: blob.size,
  });
}
