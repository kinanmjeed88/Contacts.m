import { clamp, pxPerMmAtZoom } from '../core/units';
import type { PageSize } from '../core/types';

export const MIN_ZOOM = 0.1;
export const MAX_ZOOM = 8;
export const ZOOM_STEPS = [0.1, 0.15, 0.25, 0.33, 0.5, 0.67, 0.75, 1, 1.25, 1.5, 2, 3, 4, 6, 8];

export interface ViewportState {
  zoom: number;
  panX: number;
  panY: number;
}

export interface ViewportSize {
  width: number;
  height: number;
}

export function pagePixelSize(page: PageSize, zoom: number): { widthPx: number; heightPx: number } {
  const ppm = pxPerMmAtZoom(zoom);
  return { widthPx: page.widthMm * ppm, heightPx: page.heightMm * ppm };
}

export function fitPageZoom(page: PageSize, viewport: ViewportSize, paddingPx = 56): number {
  const availW = Math.max(50, viewport.width - paddingPx * 2);
  const availH = Math.max(50, viewport.height - paddingPx * 2);
  const zx = availW / pxPerMmAtZoom(page.widthMm);
  const zy = availH / pxPerMmAtZoom(page.heightMm);
  return clamp(Math.min(zx, zy), MIN_ZOOM, MAX_ZOOM);
}

export function fitWidthZoom(page: PageSize, viewport: ViewportSize, paddingPx = 48): number {
  const availW = Math.max(50, viewport.width - paddingPx * 2);
  return clamp(availW / pxPerMmAtZoom(page.widthMm), MIN_ZOOM, MAX_ZOOM);
}

export function centerPagePan(page: PageSize, viewport: ViewportSize, zoom: number, topOffsetPx = 24): { panX: number; panY: number } {
  const { widthPx, heightPx } = pagePixelSize(page, zoom);
  return {
    panX: widthPx + 32 <= viewport.width ? (viewport.width - widthPx) / 2 : 16,
    panY: heightPx + topOffsetPx * 2 <= viewport.height ? (viewport.height - heightPx) / 2 : topOffsetPx,
  };
}

/**
 * Zoom keeping a specific screen-space point (cursor or pinch centroid) stationary.
 * screen = pan + pageMm * ppm(zoom)  =>  pan' = screen - (screen - pan) * (zoom' / zoom)
 */
export function zoomAroundPoint(
  state: ViewportState,
  nextZoomRaw: number,
  screenPoint: { x: number; y: number },
): ViewportState {
  const nextZoom = clamp(nextZoomRaw, MIN_ZOOM, MAX_ZOOM);
  const ratio = nextZoom / state.zoom;
  return {
    zoom: nextZoom,
    panX: screenPoint.x - (screenPoint.x - state.panX) * ratio,
    panY: screenPoint.y - (screenPoint.y - state.panY) * ratio,
  };
}

export function stepZoom(current: number, direction: 1 | -1): number {
  if (direction > 0) {
    return ZOOM_STEPS.find((z) => z > current + 0.005) ?? MAX_ZOOM;
  }
  const rev = [...ZOOM_STEPS].reverse();
  return rev.find((z) => z < current - 0.005) ?? MIN_ZOOM;
}

export function screenToPageMm(
  screenPoint: { x: number; y: number },
  viewport: ViewportState,
): { x: number; y: number } {
  const ppm = pxPerMmAtZoom(viewport.zoom);
  return {
    x: (screenPoint.x - viewport.panX) / ppm,
    y: (screenPoint.y - viewport.panY) / ppm,
  };
}

export function pageMmToScreen(
  pagePoint: { x: number; y: number },
  viewport: ViewportState,
): { x: number; y: number } {
  const ppm = pxPerMmAtZoom(viewport.zoom);
  return {
    x: viewport.panX + pagePoint.x * ppm,
    y: viewport.panY + pagePoint.y * ppm,
  };
}

export function parseZoomInput(text: string): number | null {
  const cleaned = text.trim().replace(/[%٪]/g, '').replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)));
  const n = Number(cleaned);
  if (!Number.isFinite(n) || n <= 0) return null;
  return clamp(n / 100, MIN_ZOOM, MAX_ZOOM);
}
