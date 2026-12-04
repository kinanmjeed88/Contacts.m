import { resolveProjectAsset } from '../core/validation';
import type { DocumentProject, Page } from '../core/types';
import { mmToPx } from '../core/units';
import { browserImageCache, type ImageResolver } from './imageCache';
import { renderPage, type RenderResult } from './renderer';

export const MAX_EXPORT_PIXELS = 48_000_000; // ~192 MB RGBA upper safety bound
export const MAX_EXPORT_DIMENSION = 16384;

export interface ImageExportOptions {
  dpi: number;
  format: 'png' | 'jpeg';
  jpegQuality?: number;
  backgroundForJpeg?: string;
  images?: ImageResolver;
}

export interface RenderedPageResult {
  canvas: HTMLCanvasElement;
  blob: Blob;
  widthPx: number;
  heightPx: number;
  renderResult: RenderResult;
}

export function computeExportPixelSize(page: Page, dpi: number): { widthPx: number; heightPx: number } {
  if (!Number.isFinite(dpi) || dpi < 36 || dpi > 900) {
    throw new Error('دقة الإخراج يجب أن تكون بين 36 و 900 DPI.');
  }
  const widthPx = Math.round(mmToPx(page.size.widthMm, dpi));
  const heightPx = Math.round(mmToPx(page.size.heightMm, dpi));
  if (widthPx > MAX_EXPORT_DIMENSION || heightPx > MAX_EXPORT_DIMENSION || widthPx * heightPx > MAX_EXPORT_PIXELS) {
    throw new Error(`أبعاد الإخراج (${widthPx}×${heightPx} بكسل) تتجاوز الحد الآمن للذاكرة. قلّل الدقة أو حجم الصفحة.`);
  }
  return { widthPx, heightPx };
}

export function canvasToBlob(canvas: HTMLCanvasElement, format: 'png' | 'jpeg', quality = 0.95): Promise<Blob> {
  return new Promise((resolve, reject) => {
    const mime = format === 'png' ? 'image/png' : 'image/jpeg';
    try {
      canvas.toBlob(
        (blob) => (blob ? resolve(blob) : reject(new Error('فشل ترميز الصورة الناتجة.'))),
        mime,
        format === 'jpeg' ? Math.max(0.3, Math.min(1, quality)) : undefined,
      );
    } catch (err) {
      reject(err instanceof Error ? err : new Error('تعذر إنشاء الصورة (قد تكون الصفحة كبيرة جداً على ذاكرة المتصفح).'));
    }
  });
}

export async function renderPageForExport(
  project: DocumentProject,
  page: Page,
  options: ImageExportOptions,
): Promise<RenderedPageResult> {
  const { widthPx, heightPx } = computeExportPixelSize(page, options.dpi);
  const canvas = document.createElement('canvas');
  canvas.width = widthPx;
  canvas.height = heightPx;
  const ctx = canvas.getContext('2d', { alpha: options.format === 'png' });
  if (!ctx) throw new Error('تعذر تهيئة سياق الرسم ثنائي الأبعاد.');

  const pxPerMm = options.dpi / 25.4;
  const assets: Record<string, NonNullable<ReturnType<typeof resolveProjectAsset>>> = {};
  const neededIds = new Set<string>();
  if (page.backgroundAssetId) neededIds.add(page.backgroundAssetId);
  for (const el of page.elements) {
    if (el.type === 'image' && el.visible && el.includeInExport) neededIds.add(el.assetId);
  }
  const images = options.images ?? browserImageCache;
  await Promise.all(
    [...neededIds].map(async (id) => {
      const asset = resolveProjectAsset(project, id);
      if (!asset) return;
      assets[id] = asset;
      if ('load' in images && typeof (images as unknown as { load: unknown }).load === 'function') {
        await (images as unknown as { load(a: typeof asset): Promise<unknown> }).load(asset);
      }
    }),
  );

  if (options.format === 'jpeg') {
    ctx.fillStyle = options.backgroundForJpeg ?? '#ffffff';
    ctx.fillRect(0, 0, widthPx, heightPx);
  }

  const renderResult = renderPage(ctx, page, { pxPerMm, images, forExport: true, imageSmoothingQuality: 'high' }, assets);
  const blob = await canvasToBlob(canvas, options.format, options.jpegQuality ?? 0.95);
  return { canvas, blob, widthPx, heightPx, renderResult };
}

export async function renderPageToDataUrl(
  project: DocumentProject,
  page: Page,
  dpi: number,
  format: 'png' | 'jpeg' = 'png',
  quality = 0.95,
  images?: ImageResolver,
): Promise<{ dataUrl: string; widthPx: number; heightPx: number; renderResult: RenderResult }> {
  const { widthPx, heightPx } = computeExportPixelSize(page, dpi);
  const canvas = document.createElement('canvas');
  canvas.width = widthPx;
  canvas.height = heightPx;
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('تعذر تهيئة سياق الرسم.');
  const resolver = images ?? browserImageCache;
  const assets: Record<string, NonNullable<ReturnType<typeof resolveProjectAsset>>> = {};
  const ids = new Set<string>();
  if (page.backgroundAssetId) ids.add(page.backgroundAssetId);
  for (const el of page.elements) if (el.type === 'image' && el.visible && el.includeInExport) ids.add(el.assetId);
  await Promise.all(
    [...ids].map(async (id) => {
      const a = resolveProjectAsset(project, id);
      if (!a) return;
      assets[id] = a;
      if ('load' in resolver) await (resolver as unknown as { load(x: typeof a): Promise<unknown> }).load(a);
    }),
  );
  if (format === 'jpeg') {
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(0, 0, widthPx, heightPx);
  }
  const renderResult = renderPage(ctx, page, { pxPerMm: dpi / 25.4, images: resolver, forExport: true }, assets);
  const dataUrl = format === 'jpeg' ? canvas.toDataURL('image/jpeg', quality) : canvas.toDataURL('image/png');
  canvas.width = 0;
  canvas.height = 0;
  return { dataUrl, widthPx, heightPx, renderResult };
}
