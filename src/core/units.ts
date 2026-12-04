import type { PagePreset, PageSize } from './types';

export const MM_PER_INCH = 25.4;
export const PT_PER_INCH = 72;
export const SCREEN_DPI = 96;

export const PAGE_PRESETS: Record<Exclude<PagePreset, 'Original' | 'Custom'>, { widthMm: number; heightMm: number }> = {
  A4: { widthMm: 210, heightMm: 297 },
  A5: { widthMm: 148, heightMm: 210 },
  Letter: { widthMm: 215.9, heightMm: 279.4 },
  Legal: { widthMm: 215.9, heightMm: 355.6 },
};

export function mmToPx(mm: number, dpi: number = SCREEN_DPI): number {
  return (mm / MM_PER_INCH) * dpi;
}

export function pxToMm(px: number, dpi: number = SCREEN_DPI): number {
  return (px / dpi) * MM_PER_INCH;
}

export function ptToMm(pt: number): number {
  return (pt / PT_PER_INCH) * MM_PER_INCH;
}

export function mmToPt(mm: number): number {
  return (mm / MM_PER_INCH) * PT_PER_INCH;
}

export function ptToPx(pt: number, dpi: number = SCREEN_DPI): number {
  return (pt / PT_PER_INCH) * dpi;
}

/** Pixels per 1mm on a viewport at a given zoom (1 = 100% at 96 CSS DPI). */
export function pxPerMmAtZoom(zoom: number): number {
  return mmToPx(1, SCREEN_DPI) * zoom;
}

export function createPageSize(
  preset: PagePreset = 'A4',
  orientation: 'portrait' | 'landscape' = 'portrait',
  custom?: { widthMm: number; heightMm: number },
): PageSize {
  if (preset === 'Custom' || preset === 'Original') {
    const base = custom ?? PAGE_PRESETS.A4;
    return { preset, widthMm: base.widthMm, heightMm: base.heightMm };
  }
  const base = PAGE_PRESETS[preset];
  return orientation === 'portrait'
    ? { preset, widthMm: base.widthMm, heightMm: base.heightMm }
    : { preset, widthMm: base.heightMm, heightMm: base.widthMm };
}

/** Fit an original scan into an A4 page height keeping its exact aspect ratio. */
export function pageSizeFromPixels(widthPx: number, heightPx: number, matchA4Height = true): PageSize {
  if (matchA4Height) {
    const heightMm = 297;
    return { preset: 'Original', widthMm: (widthPx / heightPx) * heightMm, heightMm };
  }
  // Treat scan at 150 DPI nominal physical size, bounded sensibly
  const widthMm = pxToMm(widthPx, 150);
  return { preset: 'Original', widthMm, heightMm: pxToMm(heightPx, 150) };
}

export function effectiveImageDpi(widthPx: number, heightPx: number, widthMm: number, heightMm: number): number {
  const wDpi = widthPx / (widthMm / MM_PER_INCH);
  const hDpi = heightPx / (heightMm / MM_PER_INCH);
  return Math.min(wDpi, hDpi);
}

export function clamp(value: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, value));
}

export function roundMm(value: number, decimals = 2): number {
  const f = 10 ** decimals;
  return Math.round(value * f) / f;
}
